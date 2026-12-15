extends RefCounted
## d 为远征状态。战中 d.city 与 battle.d.city 共用，快照在模拟步边界取得。
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")
const Starters = preload("res://army/data/starters.gd")
const Waves = preload("res://army/data/waves.gd")
const Chapters = preload("res://army/data/chapters.gd")
const City = preload("res://army/sim/army_city.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Lords = preload("res://army/data/lords.gd")
const Relics = preload("res://army/data/relics.gd")
const Rogue = preload("res://army/sim/army_roguelike.gd")
const PREP := "PREP"
const BATTLE := "BATTLE"
const REWARD := "REWARD"
const MAP := "MAP"
const CLASSIC := "classic_5"
const CHAPTER := "chapter"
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


func _init(run_seed: int = C.DEFAULT_SEED, starter_id := "default", chapter_id := "",
		lord_id := Lords.DEFAULT, enable_roguelike: Variant = null) -> void:
	start(run_seed, starter_id, chapter_id, lord_id, enable_roguelike)


static func start_chapter(chapter_id: String, run_seed: int = C.DEFAULT_SEED, starter_id := "default",
		lord_id := Lords.DEFAULT, enable_roguelike: Variant = null) -> RefCounted:
	return new(run_seed, starter_id, chapter_id, lord_id, enable_roguelike) if Chapters.playable(chapter_id) else null


static func _empty_log() -> Dictionary:
	return {"created":[], "seen_waves":[], "enemy_waves":{}, "enemy_seen":{}, "enemy_kills":{},
		"archer_fused_cleared":false, "in_battle_built_barrack":false, "profile_receipt":{}}


static func _wave_for(state: Dictionary) -> Dictionary:
	if state.mode == CHAPTER:
		return Waves.chapter_wave(state.chapter_id, state.current_node, state.stage_wave, state.run_seed,
			state.rules_version == 8)
	var wave := Waves.fog_wave(state.wave_index, state.run_seed)
	wave.merge(Waves.stage_info("classic", state.wave_index))
	return wave


static func _classic_position(wave_index: int) -> Dictionary:
	return {"mode":CLASSIC, "chapter_id":"", "chapter_map":{}, "current_node":"classic",
		"visited_nodes":[], "stage_index":1, "stage_wave":wave_index, "last_migration":{}}


func start(run_seed: int = C.DEFAULT_SEED, starter_id := "default", chapter_id := "",
		lord_id := Lords.DEFAULT, enable_roguelike: Variant = null) -> bool:
	if chapter_id != "" and not Chapters.playable(chapter_id):
		return false
	if not Lords.DEFS.has(lord_id) or (enable_roguelike != null and not enable_roguelike is bool):
		return false
	battle = null
	if not Starters.DEF.has(starter_id):
		starter_id = "default"
	# 远征身份独立于玩法随机流。同种子重试也有新的结算凭据。
	var run_id := "r_" + Crypto.new().generate_random_bytes(16).hex_encode()
	d = {"schema_version":VERSION, "phase":PREP, "run_seed":run_seed, "wave_index":1,
		"run_id":run_id, "starter_id":starter_id, "meta_log":_empty_log(),
		"rules_version":9, "lord_id":lord_id,
		"city":City.initial_state(starter_id, lord_id, chapter_id != ""), "reward":{},
		"history":[], "report":{}}
	if chapter_id == "":
		d.merge(_classic_position(1))
	else:
		var chapter_map := Chapters.generate_map(chapter_id, run_seed)
		d.merge({"mode":CHAPTER, "chapter_id":chapter_id, "chapter_map":chapter_map,
			"current_node":chapter_map.start_node, "visited_nodes":[chapter_map.start_node],
			"stage_index":1, "stage_wave":1, "last_migration":{}})
	Rogue.bind(d, Rogue.initial(d.mode == CHAPTER if enable_roguelike == null else enable_roguelike))
	d.wave = _wave_for(d)
	return true


func extra_choice() -> Dictionary:
	return Rogue.public_choice(d.roguelike.choice) if d.phase == PREP else Rogue.empty_choice()


func choose_relic(relic_id: String) -> Dictionary:
	return Rogue.choose_relic(d, relic_id)


func preview_event(option_id: String, target_id := "") -> Dictionary:
	return Rogue.preview_event(d, option_id, target_id)


func resolve_event(option_id: String, target_id := "") -> Dictionary:
	return Rogue.resolve_event(d, option_id, target_id)


func preview_opening() -> Dictionary:
	return Rogue.preview_opening(d.city, d.wave) if d.phase == PREP else {}


func confirm_fusion(base_id: String, mat_id: String, discard_conflicts := false) -> Dictionary:
	var result := Forge.fuse(d.city, base_id, mat_id, discard_conflicts)
	record_forge_result(result)
	return result


func record_forge_result(fuse_result: Dictionary) -> void:
	# 预览也有 after 和 product。只有已落库的新实例才是一次确认。
	if d.phase != PREP or not fuse_result.get("ok", false) or not fuse_result.has_all(["before","after","product"]):
		return
	var product: Dictionary = fuse_result.product
	if product.grafts.is_empty() or d.city.cards.get(product.id) != product:
		return
	for entry in d.meta_log.created:
		if entry.id == product.id:
			return
	var card: Dictionary = fuse_result.after.duplicate(true)
	card.wave_index = d.wave_index
	d.meta_log.created.append(card)


func start_battle() -> bool:
	if d.get("phase") != PREP:
		return false
	battle = Battle.new(d.city, d.wave)
	d.city = battle.d.city
	Rogue.bind(d, battle.d.roguelike)
	d.phase = BATTLE
	return true


# 各波各用途单独派生，不依赖全局随机状态和玩家处理遗骸的顺序。
func _stream(domain: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	if d.mode == CHAPTER:
		rng.seed = Chapters.wave_seed(d.run_seed, d.current_node, d.stage_wave, domain)
	else:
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


static func _add_counts(total: Dictionary, counts: Dictionary) -> void:
	for kind in counts:
		total[kind] = total.get(kind, 0) + counts[kind]


static func _log_wave(meta: Dictionary, report: Dictionary, seen: Dictionary) -> void:
	# 经典战局保留 V0.7 整数索引。章节只按节点与关内波号记账。
	var wave = report.wave_index if report.get("node_id", "classic") == "classic" else report.stage_wave_key
	if wave in meta.seen_waves:
		return
	var kills := {}
	for enemy in report.defeated:
		kills[enemy.kind] = kills.get(enemy.kind, 0) + 1
	if report.boss_dead:
		kills.boss_monarch = 1
	# 旧战报没有出兵明细，只能确认被击败的敌人确实登场过。
	for kind in kills:
		seen[kind] = maxi(seen.get(kind, 0), kills[kind])
	meta.seen_waves.append(wave)
	meta.enemy_waves[wave] = {"seen":seen, "kills":kills}
	_add_counts(meta.enemy_seen, seen)
	_add_counts(meta.enemy_kills, kills)


func _fused_archer(id: String) -> bool:
	var card: Dictionary = d.city.cards.get(id, {})
	return card.get("kind") == "archer" and not card.grafts.is_empty()


func _record_battle(report: Dictionary) -> void:
	var seen := {}
	var archer := false
	for batch in battle.d.batches:
		if batch.source == "enemy":
			seen[batch.kind] = seen.get(batch.kind, 0) + batch.count
		elif _fused_archer(batch.card_id):
			archer = true # 已经出战后换产仍算。未生效的预约不算。
	for slot in d.city.barracks:
		if _fused_archer(slot.card_id):
			archer = true
	if archer and report.result.begins_with("VICTORY"):
		d.meta_log.archer_fused_cleared = true
	for action in battle.d.inputs:
		if action.type == "city_build" and action.kind == "barrack":
			d.meta_log.in_battle_built_barrack = true
	_log_wave(d.meta_log, report, seen)


func commit_battle_result() -> bool:
	if d.phase != BATTLE or battle.d.result == "" or d.history.size() != d.wave_index - 1:
		return false
	var r := battle.battle_summary()
	r.merge(Waves.stage_info(d.current_node, d.wave_index if d.mode == CLASSIC else d.stage_wave))
	_record_battle(r)
	d.city = battle.d.city.duplicate(true)
	Rogue.bind(d, d.city.get("roguelike", d.roguelike))
	battle = null
	for b in d.city.barracks:
		if b.pending_card_id != "":
			b.card_id = b.pending_card_id
			b.pending_card_id = ""
		b.next_tick = 0
		b.erase("cycle_ticks")
	var lost: bool = r.result in [Battle.DEFEAT, Battle.DEFEAT_TIMEOUT]
	var income: int = 0 if lost or _last_wave(d) else d.city.income
	r.gold_income = Rogue.settle(d, r, not lost, income)
	d.city.gold += r.gold_income
	d.history.append(r)
	if lost or _last_wave(d):
		d.phase = CAMPAIGN_LOSS if lost else CAMPAIGN_WIN
		d.report = campaign_summary()
	else:
		d.reward = _lock_reward(r.defeated)
		d.phase = REWARD
		d.city.phase = "reward"
	return true


static func _last_wave(state: Dictionary) -> bool:
	if state.mode == CLASSIC:
		return state.wave_index == Waves.NAMES.size()
	return state.chapter_map.nodes[state.current_node].is_boss_node and state.stage_wave == state.wave.stage_waves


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
		var discount := 0
		if action == "revive" and d.phase == PREP and item.get("stored_wave", item.wave_index) < d.wave_index - 1:
			discount = Relics.discount(d.city, "vigil_candle", cost, C.EXTRACT + 1)
			cost -= discount
		var ok: bool = d.city.mana >= cost
		return {"ok":ok, "reason":"" if ok else "灵力不足", "id":id, "action":action,
			"cost":cost, "discount":discount, "gold_gain":C.ABANDON if action == "abandon" else 0,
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
			Relics.spend_discount(d.city, "vigil_candle", p.discount)
		"extract":
			p.material_id = "m%d" % d.city.next_id
			d.city.next_id += 1
			p.organ = item.pool[item.roll]
			d.city.materials[p.material_id] = {"organ":p.organ, "source":id}
		"store":
			item.stored_wave = d.wave_index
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
	d.history.back().reward_receipt = {"picked":d.reward.picked, "receipts":d.reward.receipts.duplicate(true)}
	d.reward = {}
	if d.mode == CHAPTER and d.stage_wave == d.wave.stage_waves:
		d.phase = MAP
		d.city.phase = "map"
	else:
		d.stage_wave += 1
		_advance_wave()
	return true


func _advance_wave() -> void:
	d.wave_index += 1
	d.wave = _wave_for(d)
	d.phase = PREP
	d.city.phase = "prep"
	Rogue.prepare(d, _stream("relic"), _stream("event"))


func available_next_nodes() -> Array:
	if d.get("phase") != MAP:
		return []
	return d.chapter_map.nodes[d.current_node].next.duplicate()


static func _migration_repair(hp: int, lord_id: String) -> int:
	return ceili((C.GATE_HP - hp) * Lords.traits(lord_id).get("migration_ratio", C.MIGRATION_REPAIR_RATIO))


func preview_node(node_id: String) -> Dictionary:
	if node_id not in available_next_nodes():
		return {"ok":false, "reason":"关卡不可达"}
	var city: Dictionary = d.city
	var repair := _migration_repair(city.gate_hp, d.lord_id)
	var migration := {"from_node":d.current_node, "to_node":node_id, "gate_before":city.gate_hp,
		"repair":repair, "gate_after":city.gate_hp + repair, "gold":city.gold, "mana":city.mana}
	var node: Dictionary = d.chapter_map.nodes[node_id]
	var waves := []
	for index in range(1, node.wave_count + 1):
		waves.append(Waves.chapter_wave(d.chapter_id, node_id, index, d.run_seed, d.rules_version == 8))
	return {"ok":true, "reason":"", "node":node.duplicate(true), "migration":migration, "waves":waves}


func choose_node(node_id: String) -> Dictionary:
	var choice := preview_node(node_id)
	if not choice.ok:
		return choice
	# 原城随行，所有消费和回收在本关结清。迁城只改变门血和位置。
	d.last_migration = choice.migration.duplicate()
	d.city.gate_hp = d.last_migration.gate_after
	d.current_node = node_id
	d.visited_nodes.append(node_id)
	d.stage_index += 1
	d.stage_wave = 1
	_advance_wave()
	return choice


static func route_summary(state: Dictionary) -> Dictionary:
	var chapter: bool = state.get("mode", CLASSIC) == CHAPTER
	var cleared := 0
	for row in state.history:
		if row.result.begins_with("VICTORY") and (not chapter or row.stage_wave == row.stage_waves):
			cleared += 1
	var total: int = state.chapter_map.total_stages if chapter else Waves.NAMES.size()
	return {"chapter_id":state.get("chapter_id",""), "mode":state.get("mode", CLASSIC),
		"route":state.get("visited_nodes", []).duplicate(),
		"stages_cleared":"%d/%d" % [cleared, total]}


func campaign_summary() -> Dictionary:
	var summary := {"phase":d.phase, "run_seed":d.run_seed, "lord_id":d.lord_id, "waves":d.history.duplicate(true),
		"total_ticks":0, "kills":0, "organ_triggers":{}, "organ_amounts":{},
		"city":d.city.duplicate(true), "lineup":[]}
	summary.merge(route_summary(d))
	for r in d.history:
		summary.total_ticks += r.tick
		summary.kills += r.kills
		for field in ["organ_triggers","organ_amounts"]:
			for key in r[field]:
				summary[field][key] = summary[field].get(key, 0) + r[field][key]
	for b in d.city.barracks:
		var card := {} if b.card_id == "" else City.resolve_card(d.city, d.city.cards[b.card_id])
		summary.lineup.append({"instance_id":b.instance_id, "lane":b.lane, "card":card})
	return summary


func snapshot() -> Dictionary:
	var data := d.duplicate(true)
	if d.phase == BATTLE:
		data.battle = battle.snapshot()
	return data


func ui_state() -> Dictionary:
	var view := d.duplicate(true)
	Rogue.redact(view)
	for item in view.city.morgue:
		item.erase("roll")
	for item in view.reward.get("remains", []):
		item.erase("roll")
	if battle != null:
		view.battle = battle.ui_state()
		view.battle.city.morgue = view.city.morgue
	return view


static func _valid_enemy_counts(counts: Variant) -> bool:
	if not counts is Dictionary:
		return false
	for kind in counts:
		if kind != "boss_monarch" and not Units.REMAINS.has(kind):
			return false
		if not counts[kind] is int or counts[kind] < 0:
			return false
	return true


static func _restore_meta(next: Dictionary) -> bool:
	if not next.run_id is String or next.run_id.is_empty():
		return false
	if not Starters.DEF.has(next.get_or_add("starter_id", "default")):
		return false
	if not next.has("meta_log"):
		next.meta_log = _empty_log()
		for report in next.history:
			if not report is Dictionary or not report.get("wave_index") is int \
					or not report.get("defeated") is Array or not report.get("boss_dead") is bool:
				return false
			for enemy in report.defeated:
				if not enemy is Dictionary or not Units.REMAINS.has(enemy.get("kind")):
					return false
			_log_wave(next.meta_log, report, {})
	var meta = next.meta_log
	if not meta is Dictionary:
		return false
	var defaults := _empty_log()
	for key in defaults:
		if typeof(meta.get(key)) != typeof(defaults[key]):
			return false
	var ids := []
	for card in meta.created:
		if not card is Dictionary or not card.get("id") is String or card.id.is_empty() or card.id in ids \
				or card.get("kind") not in Units.PLAYABLE or not card.get("name") is String \
				or not card.get("wave_index") is int or card.wave_index < 1 or card.wave_index > next.wave_index \
				or not card.get("organs") is Array or card.organs.size() < 2 or not Organs.DEFS.has_all(card.organs) \
				or card.organs[0] != Units.DEFS[card.kind].native:
			return false
		ids.append(card.id)
	var seen := {}
	var kills := {}
	if meta.enemy_waves.size() != meta.seen_waves.size() or meta.seen_waves.size() != next.history.size():
		return false
	for i in meta.seen_waves.size():
		var wave = meta.seen_waves[i]
		if wave is int:
			if next.mode != CLASSIC or wave != i + 1:
				return false
		elif not wave is String or wave != next.history[i].stage_wave_key:
			return false
		var counts = meta.enemy_waves.get(wave)
		if not counts is Dictionary \
				or not _valid_enemy_counts(counts.get("seen")) or not _valid_enemy_counts(counts.get("kills")):
			return false
		for kind in counts.kills:
			if counts.kills[kind] > counts.seen.get(kind, 0):
				return false
		_add_counts(seen, counts.seen)
		_add_counts(kills, counts.kills)
	return seen == meta.enemy_seen and kills == meta.enemy_kills


# 先在副本上核对路线与阶段。读档不会经过领奖或迁城逻辑。
static func _restore_position(state: Dictionary) -> bool:
	if not state.get("mode", CLASSIC) is String:
		return false
	if state.get("mode", CLASSIC) == CLASSIC:
		if state.wave_index > Waves.NAMES.size() or state.phase == MAP:
			return false
		var expected := _classic_position(state.wave_index)
		if not state.has("mode"):
			state.merge(expected)
			state.wave.merge(Waves.stage_info("classic", state.wave_index))
		for field in expected:
			if state.get(field) != expected[field]:
				return false
	elif state.mode == CHAPTER:
		if not state.has_all(["run_id","starter_id","meta_log","current_node","chapter_map"]) \
				or not state.get("chapter_id") is String or not Chapters.playable(state.chapter_id) \
				or not state.get("visited_nodes") is Array or not state.get("stage_index") is int \
				or not state.get("stage_wave") is int or not state.get("last_migration") is Dictionary:
			return false
		var map := Chapters.generate_map(state.chapter_id, state.run_seed)
		if not state.chapter_map is Dictionary or state.chapter_map != map or state.stage_index != state.visited_nodes.size() \
				or state.stage_index < 1 or state.stage_index > map.total_stages \
				or not state.current_node is String or not state.visited_nodes.back() is String \
				or state.current_node != state.visited_nodes.back():
			return false
		var allowed := [map.start_node]
		for id in state.visited_nodes:
			if id not in allowed:
				return false
			allowed = map.nodes[id].next
		if state.phase == MAP and (allowed.is_empty() or state.stage_wave != map.nodes[state.current_node].wave_count):
			return false
		var migration: Dictionary = state.last_migration
		if state.stage_index == 1:
			if not migration.is_empty():
				return false
		elif migration.get("from_node") != state.visited_nodes[-2] or migration.get("to_node") != state.current_node \
				or not migration.get("gate_before") is int or migration.gate_before < 1 or migration.gate_before > C.GATE_HP \
				or migration.get("repair") != _migration_repair(migration.gate_before, state.lord_id) \
				or migration.get("gate_after") != migration.gate_before + migration.repair \
				or not migration.get("gold") is int or not migration.get("mana") is int:
			return false
	else:
		return false
	var wave := _wave_for(state)
	if wave.is_empty() or state.wave != wave or wave.wave_index != state.wave_index:
		return false
	if state.phase == REWARD and _last_wave(state):
		return false
	return state.phase != CAMPAIGN_WIN or _last_wave(state)


static func _restore_history(state: Dictionary, legacy: bool) -> bool:
	for i in state.history.size():
		var row = state.history[i]
		if not row is Dictionary or not row.get("wave_index") is int or row.wave_index != i + 1 or not row.get("result") is String:
			return false
		var node := "classic"
		var number: int = i + 1
		if state.mode == CHAPTER:
			node = state.visited_nodes[floori(float(i) / Chapters.WAVES_PER_STAGE)]
			number = i % Chapters.WAVES_PER_STAGE + 1
			var claimed: bool = i + 1 < state.wave_index or state.phase == MAP
			if row.has("reward_receipt") != claimed:
				return false
		var info := Waves.stage_info(node, number)
		if legacy:
			row.merge(info)
		for field in info:
			if typeof(row.get(field)) != typeof(info[field]) or row[field] != info[field]:
				return false
		if state.phase == CAMPAIGN_LOSS and i + 1 == state.wave_index:
			if row.result not in [Battle.DEFEAT, Battle.DEFEAT_TIMEOUT]:
				return false
		elif row.result not in [Battle.VICTORY_DEFEND, Battle.VICTORY_BREACH, Battle.VICTORY_BOSS, Battle.VICTORY_SIEGE]:
			return false
	if state.phase in [CAMPAIGN_WIN, CAMPAIGN_LOSS]:
		if legacy:
			state.report.waves = state.history.duplicate(true)
			state.report.merge(route_summary(state))
		if state.report.get("waves") != state.history:
			return false
		var summary := route_summary(state)
		for field in summary:
			if state.report.get(field) != summary[field]:
				return false
	return true


static func _valid_reward(state: Dictionary) -> bool:
	var reward: Dictionary = state.reward
	if state.phase != REWARD:
		return reward.is_empty()
	if not reward.get("choices") is Array or reward.choices.size() != C.CHOICES \
			or not reward.get("remains") is Array or not reward.get("receipts") is Array \
			or (reward.get("picked") not in ["","skip"] and reward.get("picked") not in reward.choices):
		return false
	for kind in reward.choices:
		if kind not in Units.PLAYABLE or reward.choices.count(kind) != 1:
			return false
	var used := []
	for receipt in reward.receipts:
		if not receipt is Dictionary or not receipt.get("id") is String or receipt.id in used:
			return false
		used.append(receipt.id)
	for item in reward.remains:
		if not City.valid_remains(item) or item.wave_index != state.wave_index or item.id in used:
			return false
		used.append(item.id)
	return used.size() <= C.REMAINS_MAX


func restore(data: Dictionary) -> bool:
	if data.get("schema_version") != VERSION or not data.has_all(["phase","run_seed","wave_index",
			"wave","city","reward","history","report"]):
		return false
	if data.phase not in [PREP, BATTLE, REWARD, MAP, CAMPAIGN_WIN, CAMPAIGN_LOSS]:
		return false
	if not data.wave_index is int or data.wave_index < 1 or not data.run_seed is int or not data.wave is Dictionary:
		return false
	if not data.history is Array or data.history.size() != data.wave_index - int(data.phase in [PREP,BATTLE]):
		return false
	if not data.city is Dictionary or not City.valid(data.city):
		return false
	if data.phase != BATTLE and data.city.phase != {PREP:"prep", REWARD:"reward", MAP:"map"}.get(data.phase, "end"):
		return false
	if not data.reward is Dictionary or not data.report is Dictionary or not _valid_reward(data):
		return false
	var next := data.duplicate(true)
	City.normalize_slots(next.city)
	# 旧远征从原波表和内容池继续，避免下一次开战、地图迁移或补发选择时改写旧结果。
	next.get_or_add("rules_version", 8)
	next.get_or_add("lord_id", next.city.lord_id)
	next.get_or_add("roguelike", Rogue.initial(false))
	if next.rules_version not in [8,9] or next.lord_id != next.city.lord_id or not _restore_position(next):
		return false
	if not Rogue.valid(next):
		return false
	Rogue.bind(next, next.roguelike)
	var restored: Battle
	if data.phase == BATTLE:
		restored = Battle.new()
		if not data.get("battle") is Dictionary or not restored.restore(data.battle):
			return false
		if not data.has("mode"):
			restored.d.wave.merge(Waves.stage_info("classic", data.wave_index))
		if restored.d.city != next.city or restored.d.roguelike != next.roguelike or not _matches_scout(restored.d.wave, next.wave):
			return false
		next.city = restored.d.city
		Rogue.bind(next, restored.d.roguelike)
	if not next.has("run_id"):
		# 用旧档原始战报计算身份，避免补充位置字段后旧局再次结算。
		var tick: int = restored.d.tick if restored else 0
		var original_city: Dictionary = data.city.duplicate(true)
		for b in original_city.barracks:
			b.get_or_add("pending_card_id", "")
		var identity := [next.run_seed, next.phase, next.wave_index, tick, next.history, original_city]
		next.run_id = "legacy_" + JSON.stringify(identity).sha256_text()
	if not _restore_history(next, not data.has("mode")) or not _restore_meta(next):
		return false
	d = next
	d.erase("battle")
	battle = restored
	return true


static func _matches_scout(active: Dictionary, scout: Dictionary) -> bool:
	# 同一全章波号也可能来自不同岔路。只允许执行时间与取消状态偏离侦察表。
	if active.plan.size() != scout.plan.size():
		return false
	for field in scout:
		if field != "plan" and active.get(field) != scout[field]:
			return false
	for i in scout.plan.size():
		var batch = active.plan[i]
		if not batch is Dictionary or not batch.get("due_tick") is int or not batch.get("actual_tick") is int \
				or not batch.get("cancelled") is bool:
			return false
		for field in ["id","kind","lane","count","plan_tick"]:
			if batch.get(field) != scout.plan[i][field]:
				return false
	return true
