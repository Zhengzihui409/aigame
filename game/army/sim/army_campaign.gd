extends RefCounted
## d 为远征状态。战中 d.city 与 battle.d.city 共用，快照在模拟步边界取得。
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const Waves = preload("res://army/data/waves.gd")
const City = preload("res://army/sim/army_city.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const PREP := "PREP"
const BATTLE := "BATTLE"
const REWARD := "REWARD"
const CAMPAIGN_WIN := "CAMPAIGN_WIN"
const CAMPAIGN_LOSS := "CAMPAIGN_LOSS"
const VERSION := 2

var d: Dictionary
var battle: Battle


static func pick_random_seed(exclude_seed: int = -1) -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var value := rng.randi_range(1, 2147483647)
	while value == exclude_seed:
		value = rng.randi_range(1, 2147483647)
	return value


func _init(run_seed: int = C.DEFAULT_SEED) -> void:
	start(run_seed)


func start(run_seed: int = C.DEFAULT_SEED) -> void:
	battle = null
	d = {"schema_version":VERSION, "phase":PREP, "run_seed":run_seed, "wave_index":1,
		"wave":Waves.fog_wave(1, run_seed), "city":City.initial_state(), "reward":{},
		"history":[], "report":{}}


func start_battle() -> bool:
	if d.phase != PREP:
		return false
	battle = Battle.new(d.city, d.wave)
	d.city = battle.d.city
	d.phase = BATTLE
	return true


# 各波各用途单独派生，不依赖全局随机状态和玩家处理遗骸的顺序。
func _stream(domain: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([d.run_seed, d.wave_index, domain])
	return rng


func _lock_reward(defeated: Array) -> Dictionary:
	var owned := []
	for card in d.city.cards.values():
		owned.append(card.kind)
	var fresh := []
	var known := []
	for kind in d.city.unlocked_pool.units:
		if kind in owned:
			known.append(kind)
		else:
			fresh.append(kind)
	var choices := []
	var draft := _stream("draft")
	for pool in [fresh, known]:
		while not pool.is_empty() and choices.size() < C.CHOICES:
			choices.append(pool.pop_at(draft.randi_range(0, pool.size() - 1)))
	var remains := []
	var candidates := defeated.duplicate(true)
	var rng := _stream("remains")
	var count := mini(candidates.size(), rng.randi_range(0, C.REMAINS_MAX))
	for i in count:
		var enemy: Dictionary = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		var def: Array = Units.REMAINS[enemy.kind]
		var id := "r%d_%d" % [d.wave_index, enemy.uid]
		var pool: Array = def[1].filter(func(o): return o in d.city.unlocked_pool.organs)
		remains.append({"id":id, "wave_index":d.wave_index, "uid":enemy.uid, "kind":enemy.kind,
			"revive_kind":def[0], "pool":pool, "roll":_stream(id).randi_range(0, pool.size() - 1)})
	return {"choices":choices, "picked":"", "remains":remains, "receipts":[]}


func commit_battle_result() -> bool:
	if d.phase != BATTLE or battle.d.result == "" or d.history.size() != d.wave_index - 1:
		return false
	var r := battle.battle_summary()
	d.city = battle.d.city.duplicate(true)
	battle = null
	for b in d.city.barracks:
		if b.pending_card_id != "":
			b.card_id = b.pending_card_id
			b.pending_card_id = ""
		b.next_tick = 0
		b.erase("cycle_ticks")
	r.gold_income = 0
	d.history.append(r)
	if r.result in [Battle.DEFEAT, Battle.DEFEAT_TIMEOUT] or d.wave_index == Waves.NAMES.size():
		d.phase = CAMPAIGN_LOSS if r.result in [Battle.DEFEAT, Battle.DEFEAT_TIMEOUT] else CAMPAIGN_WIN
		d.report = campaign_summary()
	else:
		r.gold_income = d.city.income
		d.city.gold += r.gold_income
		d.reward = _lock_reward(r.defeated)
		d.phase = REWARD
		d.city.phase = "reward"
	return true


func _add_card(kind: String) -> String:
	var id := "c%d" % d.city.next_id
	d.city.next_id += 1
	d.city.cards[id] = Units.card(id, kind)
	return id


func choose_unit(kind: String) -> Dictionary:
	if d.phase != REWARD or d.reward.picked != "" or (kind != "" and kind not in d.reward.choices):
		return {"ok":false, "reason":"无法选择"}
	d.reward.picked = kind if kind != "" else "skip"
	return {"ok":true, "reason":"", "card_id":_add_card(kind) if kind != "" else ""}


func preview_remains(id: String, action: String) -> Dictionary:
	if d.phase not in [REWARD, PREP] or action not in ["revive","extract","store","abandon"]:
		return {"ok":false, "reason":"操作无效"}
	var source: Array = d.reward.remains if d.phase == REWARD else d.city.morgue
	for item in source:
		if item.id != id:
			continue
		if action == "store" and (d.phase == PREP or d.city.morgue.size() >= d.city.morgue_capacity):
			return {"ok":false, "reason":"无法寄存"}
		var cost: int = {"revive":C.REVIVE, "extract":C.EXTRACT}.get(action, 0)
		var ok: bool = d.city.mana >= cost
		return {"ok":ok, "reason":"" if ok else "灵力不足", "id":id, "action":action,
			"cost":cost, "gold_gain":C.ABANDON if action == "abandon" else 0,
			"revive_kind":item.revive_kind, "pool":item.pool.duplicate()}
	return {"ok":false, "reason":"遗骸不存在"}


func confirm_remains(id: String, action: String) -> Dictionary:
	var p := preview_remains(id, action)
	if not p.ok:
		return p
	var source: Array = d.reward.remains if d.phase == REWARD else d.city.morgue
	var index := source.find_custom(func(item): return item.id == id)
	var item: Dictionary = source.pop_at(index)
	d.city.mana -= p.cost
	d.city.gold += p.gold_gain
	match action:
		"revive":
			p.card_id = _add_card(item.revive_kind)
		"extract":
			p.material_id = "m%d" % d.city.next_id
			d.city.next_id += 1
			p.organ = item.pool[item.roll]
			d.city.materials[p.material_id] = {"organ":p.organ, "source":id}
		"store":
			d.city.morgue.append(item)
	if d.phase == REWARD:
		d.reward.receipts.append(p.duplicate(true))
	return p


func finish_reward(skip_remaining := false) -> bool:
	if d.phase != REWARD:
		return false
	if skip_remaining:
		if d.reward.picked == "":
			choose_unit("")
		for item in d.reward.remains.duplicate():
			confirm_remains(item.id, "abandon")
	if d.reward.picked == "" or not d.reward.remains.is_empty():
		return false
	d.reward = {}
	d.wave_index += 1
	d.wave = Waves.fog_wave(d.wave_index, d.run_seed)
	d.phase = PREP
	d.city.phase = "prep"
	return true


func campaign_summary() -> Dictionary:
	var summary := {"phase":d.phase, "run_seed":d.run_seed, "waves":d.history.duplicate(true),
		"total_ticks":0, "kills":0, "organ_triggers":{}, "organ_amounts":{},
		"city":d.city.duplicate(true), "lineup":[]}
	for r in d.history:
		summary.total_ticks += r.tick
		summary.kills += r.kills
		for field in ["organ_triggers","organ_amounts"]:
			for key in r[field]:
				summary[field][key] = summary[field].get(key, 0) + r[field][key]
	for b in d.city.barracks:
		var card := {} if b.card_id == "" else Units.resolve_card(d.city.cards[b.card_id], d.city.mana_cap)
		summary.lineup.append({"instance_id":b.instance_id, "lane":b.lane, "card":card})
	return summary


func snapshot() -> Dictionary:
	var data := d.duplicate(true)
	if d.phase == BATTLE:
		data.battle = battle.snapshot()
	return data


func ui_state() -> Dictionary:
	var view := d.duplicate(true)
	for item in view.city.morgue:
		item.erase("roll")
	for item in view.reward.get("remains", []):
		item.erase("roll")
	if battle != null:
		view.battle = battle.ui_state()
		view.battle.city.morgue = view.city.morgue
	return view


func restore(data: Dictionary) -> bool:
	if data.get("schema_version") != VERSION or not data.has_all(d.keys()):
		return false
	if data.phase not in [PREP, BATTLE, REWARD, CAMPAIGN_WIN, CAMPAIGN_LOSS]:
		return false
	if not data.wave_index is int or data.wave_index < 1 or data.wave_index > Waves.NAMES.size():
		return false
	if not data.run_seed is int or not data.wave is Dictionary or data.wave != Waves.fog_wave(data.wave_index, data.run_seed):
		return false
	if not data.history is Array or data.history.size() != data.wave_index - int(data.phase in [PREP,BATTLE]):
		return false
	if not data.city is Dictionary or not City.valid(data.city):
		return false
	if data.phase == REWARD and data.wave_index == Waves.NAMES.size():
		return false
	if data.phase == CAMPAIGN_WIN and data.wave_index != Waves.NAMES.size():
		return false
	if data.phase != BATTLE and data.city.phase != {PREP:"prep", REWARD:"reward"}.get(data.phase, "end"):
		return false
	if not data.reward is Dictionary or not data.report is Dictionary:
		return false
	if data.phase == REWARD and not data.reward.has_all(["choices","picked","remains","receipts"]):
		return false
	if data.phase == REWARD:
		if not data.reward.remains is Array or not data.reward.choices is Array or data.reward.choices.size() != C.CHOICES:
			return false
		for item in data.reward.remains:
			if not City.valid_remains(item):
				return false
	var next := data.duplicate(true)
	City.normalize_slots(next.city)
	var restored: Battle
	if data.phase == BATTLE:
		restored = Battle.new()
		if not data.get("battle") is Dictionary or not restored.restore(data.battle):
			return false
		if restored.d.city != next.city or restored.d.wave.wave_index != data.wave_index:
			return false
		next.city = restored.d.city
	d = next
	d.erase("battle")
	battle = restored
	return true
