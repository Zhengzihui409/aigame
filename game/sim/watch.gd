extends RefCounted
## One battle, independent of rendering. Distance is measured outwards from the fire.
enum Phase { READY, PLAY, WON, LOST, PREP }
const HZ := 20
const STEP := 1.0 / HZ
const DEFAULT_SEED := 1214
const FIRE_MAX := 100
const Cards = preload("res://data/cards.gd")
const Effects = preload("res://sim/abilities.gd")
const Journey = preload("res://data/campaign.gd")
const Raids = preload("res://data/raids.gd")
const REPAIR_COST := 2
const NIGHT_LIMIT := 2
const DRAW_TICKS := Cards.DRAW_SECONDS * HZ
const MANA_TICKS := Cards.MANA_SECONDS * HZ
const REACH := 600.0
const LINE := 251.0
const GATE := 73.0
const WAVE_START := [0, 20, 40]
# Arrival offsets in seconds, west and east. A capital letter marks a heavy bone.
const PATTERNS := [
	["b.b..s.b..b.s", "...s.s.b..s..b"],
	["..b.s.b..B..ss", "s.sb..b.s..s.b"],
	["B.sb.s.b.s..B.ss", ".ss.b.B..ss.b..B"]
]

class Tower:
	var secondary := ""
	var strikes := 0
	var next_gold := 0
	var ability := ""
	var id: int
	var lane: int
	var slot: int
	var hp := Cards.TOWER_HP
	var next_attack := 0

class Unit:
	var secondary := ""
	var origin := -1
	var boss := false
	var stage := 1
	var cast_end := 0
	var cast_hp := 0
	var next_cast := 0
	var root_until := 0
	var burn_left := 0
	var burn_next := 0
	var next_heal := 0
	var role: String
	var ability := ""
	var slow_until := 0
	var next_shot := 0
	var code: String
	var card := -1
	var expires := -1
	var id: int
	var lane: int
	var kind: String
	var hp: int
	var max_hp: int
	var speed: float
	var damage: int
	var period: int
	var heavy := false
	var invited := false
	var dist: float
	var previous: float
	var swing := -100
	var hurt := -100
	var born: int
	var next_attack: int

	func _init(number: int, side: int, unit_code: String, now: int) -> void:
		code = unit_code
		id = number
		lane = side
		born = now
		next_attack = now
		heavy = code in ["B","h","K"]
		boss = code == "K"
		match code:
			"g":
				kind = "guard"
				max_hp = 60
				speed = 175.0
				damage = 14
				period = Cards.GUARD_PERIOD
			"a":
				kind = "guard"
				max_hp = 46
				speed = 235.0
				damage = 11
				period = Cards.SPIDER_PERIOD
			"h":
				kind = "guard"
				max_hp = 95
				speed = 125.0
				damage = 20
				period = Cards.ARMOR_PERIOD
			"f":
				kind = "guard"
				max_hp = 52
				speed = 270.0
				damage = 13
				period = Cards.WOLF_PERIOD
			"w":
				kind = "wolf"
				max_hp = 31
				speed = 106.0
				damage = 12
				period = 13
			"m","r":
				kind = "guard"
				max_hp = 54 if code=="m" else 44
				speed = 165.0 if code=="m" else 270.0
				damage = 10 if code=="m" else 15
				period = Cards.period(Cards.HEALER if code=="m" else Cards.RAVEN)
			"K":
				kind = "bone"
				max_hp = Journey.BOSS_HP
				speed = 27.0
				damage = 24
				period = 28
				next_cast = born + 3*HZ
			"s":
				kind = "spider"
				max_hp = 21
				speed = 89.0
				damage = 8
				period = 14
			_:
				kind = "bone"
				max_hp = 66 if heavy else 34
				speed = 41.0 if heavy else 56.0
				damage = 21 if heavy else 13
				period = 23
		role = "raven" if code == "r" else "wolf" if code == "f" else "spider" if code == "a" else kind
		hp = max_hp
		dist = 85.0 if kind == "guard" else REACH
		previous = dist

var phase := Phase.READY
var paused := false
var holding := false
var tick := 0
var fire := FIRE_MAX
var mana := Cards.INITIAL_MANA
var hand: Array[int] = []
var deck: Array[int] = []
var discard: Array[int] = []
var damaged: Array[int] = []  # Subset of discard.
var stationed: Dictionary[int, int] = {}  # Card ID to lane, including orders awaiting execution.
var towers: Array[Tower] = []
var _shuffle := RandomNumberGenerator.new()
var kills := 0
var breaches := 0
var wave := 0
var run_seed := DEFAULT_SEED
var units: Array[Unit] = []
var events: Array[Dictionary] = []
var arrivals: Array[Dictionary] = []
var cursor := 0
var _id := 0
var _commands: Array[Dictionary] = []
var cards: Dictionary[int, Dictionary] = {}
var _next_card := 0
var night := 1
var offer_id := -1
var offer_side := 0
var gold := 0
var materials: Array[int] = []
var _claim_action := ""
var _claim_card := -1

var _journey := Journey.new()
var is_campaign: bool:
	get: return _journey.enabled
var chosen_card: String:
	get: return _journey.chosen_card
var chosen_relic: String:
	get: return _journey.chosen_relic
var relics: Array[String]:
	get: return _journey.relics

func campaign(value := DEFAULT_SEED) -> void:
	start(value)
	phase = Phase.PREP
	_journey.enabled = true
	arrivals = Journey.schedule(value,night,HZ)

func night_limit() -> int:
	return Journey.NIGHTS if is_campaign else NIGHT_LIMIT

func is_final() -> bool:
	return night == night_limit()

func wave_starts() -> Array:
	return Journey.WAVES[night-1] if is_campaign else WAVE_START

func can_invite() -> bool:
	return not is_campaign or night in [3,4]

func can_mutate() -> bool:
	return "mutate" in relics and not _journey.mutated

func history() -> Array[Dictionary]:
	return _journey.reports.duplicate(true)

func _night_report() -> Dictionary:
	return {"night":night,"fire":fire,"kills":kills,"breaches":breaches,"tick":tick,
		"offer_id":offer_id,"offer_side":offer_side,"interrupts":_journey.interrupts}

func acquired_cards() -> Array[String]:
	var result := _journey.choices.duplicate()
	if chosen_card!="":
		result.append(chosen_card)
	return result

func can_fuse() -> bool:
	return not is_campaign or night>=2

func lord_name() -> String:
	return "守烬领主"

func boss_name() -> String:
	return Journey.BOSS_NAME

func _boss() -> Unit:
	for u in units:
		if u.boss:
			return u
	return null

func boss_status() -> Dictionary:
	if not is_campaign or not is_final():
		return {}
	var king := _boss()
	var at: int = wave_starts()[2]
	if not king and tick>at*HZ:
		return {}
	return {"name":boss_name(),"side":Journey.boss_side(run_seed),"time":at,"alive":king!=null,
		"hp":king.hp if king else Journey.BOSS_HP,"max_hp":Journey.BOSS_HP,
		"stage":king.stage if king else 1,"casting":king!=null and king.cast_end>0,
		"left":ceili(maxi(0,king.cast_end-tick)*STEP) if king else 0,
		"counter":"震荡、缚影、临时援军或打出 %d 伤害" % Journey.BOSS_BREAK}

func card_choices() -> Array[String]:
	if not is_campaign or is_final() or phase!=Phase.WON:
		return []
	return Journey.card_draft(run_seed,night,_journey.choices)

func relic_choices() -> Array[String]:
	if not is_campaign or is_final() or phase!=Phase.WON:
		return []
	return Journey.relic_draft(run_seed,night,relics.slice(0,night-1))

func pick_card(body: String) -> bool:
	if not chosen_card.is_empty() or body not in card_choices():
		return false
	_journey.chosen_card = body
	_journey.card_id = _add_card(body)
	deck.push_front(_journey.card_id)
	return true

func pick_relic(key: String) -> bool:
	if not chosen_relic.is_empty() or key not in relic_choices():
		return false
	_journey.chosen_relic = key
	relics.append(key)
	return true

func relic_info(key: String) -> Dictionary:
	return Journey.RELICS.get(key,{}).duplicate()

func repair_cost() -> int:
	return 0 if "kit" in relics and not _journey.repaired else REPAIR_COST

func _add_card(body: String, ability := "", secondary := "") -> int:
	var id := _next_card
	_next_card += 1
	cards[id] = {"kind":body,"ability":ability,"secondary":secondary}
	return id

func kind(id: int) -> String:
	return cards[id].kind if cards.has(id) else ""

func trait_of(id: int) -> String:
	return cards[id].ability if cards.has(id) else ""

func second_of(id: int) -> String:
	return cards[id].secondary if cards.has(id) else ""

func card_name(id: int) -> String:
	if id in materials:
		return Raids.MATERIAL_NAMES[kind(id)]
	return str(Cards.PREFIX.get(second_of(id),"")) + Cards.title(kind(id),trait_of(id))

func description(id: int, deploy: bool) -> String:
	var body := kind(id)
	var ability := trait_of(id)
	if ability.is_empty():
		return Cards.description(body,deploy)
	if body not in [Cards.TOWER,Cards.SPIDER,Cards.ARMOR,Cards.WOLF,Cards.GUARD] or not second_of(id).is_empty():
		return Cards.description(body,deploy)
	var action := "自动射击" if deploy else "全路齐射"
	if Cards.is_fighter(body):
		action = "驻守" if deploy else "增援 %d 秒" % Cards.RESCUE_SECONDS
	match ability:
		Cards.PULSE: return action + " · 延迟出手"
		Cards.ARMOR: return action + " · 穿甲"
		Cards.WOLF: return action + " · 追击"
		Cards.SPIDER: return action + " · 减速 %d 秒" % Cards.WEB_SECONDS
		Cards.TOWER: return action + (" · 额外远射" if Cards.is_fighter(body) else " · 双箭")
		Cards.GUARD: return action + " · 伤害 +%d" % Cards.GUARD_BONUS
		_: return action + " · " + str(Cards.PREFIX[ability])

func prepare(value: int = DEFAULT_SEED) -> void:
	start(value)
	phase = Phase.PREP
	for i in 2:
		deck.insert(i,_add_card(Cards.SPIDER))

func begin_night() -> bool:
	if phase != Phase.PREP:
		return false
	Raids.merge(arrivals,offer_id,offer_side,HZ)
	if offer_id>=0 and "bounty" in relics:
		mana += 1
	phase = Phase.PLAY
	holding = false
	paused = false
	return true

func offers() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id in Raids.GROUPS.size():
		rows.append(Raids.info(id,HZ))
	return rows

func choose_offer(id: int, side := 0) -> bool:
	if phase != Phase.PREP or not Raids.valid(id,side) or (id>=0 and not can_invite()):
		return false
	offer_id = id
	offer_side = side if id >= 0 else 0
	return true

func loot() -> Dictionary:
	if phase != Phase.WON or offer_id < 0:
		return {}
	var result := Raids.info(offer_id,HZ)
	result.claimed = not _claim_action.is_empty()
	result.action = _claim_action
	result.card = _claim_card
	return result

func claim(id: int, action: String) -> bool:
	var reward := loot()
	if reward.is_empty() or id != offer_id or reward.claimed or action not in Raids.ACTIONS:
		return false
	if action == "sell":
		gold += reward.gold
	else:
		_claim_card = _add_card(reward.kind)
		if is_campaign:
			_journey.loot_history.append(reward.kind)
		if action == "extract":
			materials.append(_claim_card)
		else:
			deck.push_front(_claim_card)
	_claim_action = action
	return true

func ready_next() -> bool:
	if is_campaign and (chosen_card.is_empty() or chosen_relic.is_empty()):
		return false
	return phase == Phase.WON and not is_final() and (offer_id == -1 or not _claim_action.is_empty())

func advance_night() -> bool:
	if not ready_next():
		return false
	var earned := [_claim_card if _claim_action=="revive" else -1,_journey.card_id,_journey.spider_id]
	if is_campaign:
		_journey.next_night()
	night += 1
	_reset_night(run_seed)
	phase = Phase.PREP
	# Only permanent garrisons remain. Start with fresh combat timers and
	# healthy troops. Damage to a building persists until a paid repair.
	for tower in towers:
		tower.next_attack = 0
		tower.strikes = 0
		tower.next_gold = 9*HZ
	for id in stationed:
		if Cards.is_fighter(kind(id)):
			_execute(id,stationed[id],true)
	events.clear()
	hand.clear()
	deck.clear()
	discard.assign(damaged)
	for priority in earned:
		if priority>=0:
			deck.append(priority)
	for id in cards:
		if id not in earned and id not in stationed and id not in materials and id not in damaged:
			deck.append(id)
	for i in Cards.INITIAL_HAND:
		_draw_card()
	return true

func _return_to_hand(id: int) -> void:
	hand.push_front(id)
	if hand.size() > Cards.INITIAL_HAND:
		deck.push_front(hand.pop_back())

func needs_repair(id: int) -> bool:
	if id in damaged:
		return true
	for tower in towers:
		if tower.id == id:
			return tower.hp < Cards.TOWER_HP
	return false

func repair(id: int) -> bool:
	if phase != Phase.PREP or gold < repair_cost() or not needs_repair(id):
		return false
	gold -= repair_cost()
	if "kit" in relics:
		_journey.repaired = true
	if id in damaged:
		damaged.erase(id)
		discard.erase(id)
		_return_to_hand(id)
	else:
		for tower in towers:
			if tower.id == id:
				tower.hp = Cards.TOWER_HP
	return true

func recall(id: int) -> bool:
	if phase != Phase.PREP or id not in stationed or needs_repair(id):
		return false
	stationed.erase(id)
	for i in towers.size():
		if towers[i].id == id:
			towers.remove_at(i)
			break
	for i in units.size():
		if units[i].card == id:
			units.remove_at(i)
			break
	_return_to_hand(id)
	return true

func preview(base: int, material: int) -> Dictionary:
	var body := kind(base)
	var ability := kind(material)
	var extra := trait_of(base) != ""
	var result := {"previous":"","ok":false, "reason":"", "base":base, "material":material, "name":"",
		"kind":body, "trait":ability, "slot":"", "period":"", "effect":"", "deploy":"", "tactic":""}
	if phase != Phase.PREP:
		result.reason = "仅可在战前合成"
	elif not can_fuse():
		result.reason = "第二夜解锁合成"
	elif base == material:
		result.reason = "请选择两张不同的牌"
	elif base in damaged or material in damaged:
		result.reason = "损坏牌须先修复"
	elif base in materials:
		result.reason = "提取的能力只能作副材"
	elif material in stationed:
		result.reason = "驻城牌只能作主体"
	elif (base not in hand and base not in deck and base not in stationed) or (material not in hand and material not in deck and material not in materials):
		result.reason = "卡牌已不在可用区域"
	elif trait_of(material)!="" or second_of(base)!="" or (extra and not can_mutate()):
		result.reason = "成品已封口"
	elif extra and ability == trait_of(base):
		result.reason = "请选不同的能力"
	elif not Cards.is_building(body) and not Cards.is_fighter(body):
		result.reason = "法术只能作材料"
	elif not Cards.PREFIX.has(ability):
		result.reason = "无法转移能力"
	else:
		result.ok = true
		result.name = Cards.title(body,ability)
		if extra:
			result.name = str(Cards.PREFIX[ability]) + card_name(base)
			result.previous = Cards.effect(body,trait_of(base),HZ)
		result.slot = "塔位" if Cards.is_building(body) else "驻军位"
		result.period = "冷却 2 秒" if body==Cards.BELL else "%.2f 秒" % (Cards.period(body)*STEP)
		result.effect = Cards.effect(body,ability,HZ)
		result.deploy = Cards.description(body,true)
		result.tactic = Cards.description(body,false)
	return result

func fuse(base: int, material: int) -> int:
	var plan := preview(base,material)
	if not plan.ok:
		return -1
	var extra: bool = plan.previous!=""
	var id := _add_card(plan.kind,trait_of(base) if extra else plan["trait"],plan["trait"] if extra else "")
	if extra:
		_journey.mutated = true
	for consumed in [base,material]:
		hand.erase(consumed)
		deck.erase(consumed)
		materials.erase(consumed)
		cards.erase(consumed)
	if base in stationed:
		stationed[id] = stationed[base]
		stationed.erase(base)
		for tower in towers:
			if tower.id == base:
				tower.id = id
				tower.ability = trait_of(id)
				tower.secondary = second_of(id)
		for u in units:
			if u.card == base:
				u.card = id
				u.ability = trait_of(id)
				u.secondary = second_of(id)
				u.origin = id
	else:
		_return_to_hand(id)
	while hand.size() < Cards.INITIAL_HAND and not deck.is_empty():
		_draw_card()
	return id


func _reset_night(value: int) -> void:
	offer_id = -1
	offer_side = 0
	_claim_action = ""
	_claim_card = -1
	paused = false
	holding = false
	tick = 0
	fire = FIRE_MAX
	mana = Cards.INITIAL_MANA
	_shuffle.seed = value
	kills = 0
	breaches = 0
	wave = 1
	run_seed = value
	_id = 0
	cursor = 0
	units.clear()
	events.clear()
	_commands.clear()
	arrivals.clear()
	if is_campaign:
		arrivals = Journey.schedule(value,night,HZ)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	for w in PATTERNS.size():
		for lane in 2:
			var row: String = PATTERNS[w][lane]
			for offset in row.length():
				if row[offset] == ".":
					continue
				var jitter := rng.randi_range(0, 5) if offset > 0 else 0
				arrivals.append({"at": (int(WAVE_START[w]) + offset) * HZ + jitter, "lane": lane, "code": row[offset],"invited":false})
	arrivals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.at < b.at or (a.at == b.at and a.lane < b.lane))

func start(value: int = DEFAULT_SEED) -> void:
	_journey = Journey.new()
	_reset_night(value)
	phase = Phase.PLAY
	night = 1
	gold = 0
	materials.clear()
	cards.clear()
	deck.clear()
	_next_card = 0
	for body in Cards.PACK:
		deck.append(_add_card(body))
	discard.clear()
	damaged.clear()
	stationed.clear()
	towers.clear()
	hand.clear()
	for i in Cards.INITIAL_HAND:
		_draw_card()

func _draw_card() -> void:
	if hand.size() >= Cards.HAND_MAX:
		return
	if deck.is_empty():
		for id in discard:
			if id not in damaged:
				deck.append(id)
		discard.assign(damaged)
		for i in range(deck.size() - 1, 0, -1):
			var j := _shuffle.randi_range(0, i)
			var tmp := deck[i]
			deck[i] = deck[j]
			deck[j] = tmp
	if not deck.is_empty():
		hand.append(deck.pop_front())

func count_at(side: int, body: String) -> int:
	var count := 0
	for id in stationed:
		if stationed[id] == side and (kind(id) == body or (body == Cards.GUARD and Cards.is_fighter(kind(id)))
			or (body == Cards.TOWER and Cards.is_building(kind(id)))):
			count += 1
	return count

func enemy_count(side: int) -> int:
	var count := 0
	for u in units:
		if u.lane == side and u.kind != "guard":
			count += 1
	return count

func set_paused(value: bool) -> void:
	if phase == Phase.PLAY:
		paused = value

func issue(id: int, side: int, deploy: bool) -> String:
	if phase != Phase.PLAY or side not in [0, 1] or id not in hand:
		return "无效目标"
	var body := kind(id)
	if deploy and Cards.is_spell(body):
		return "法术无法驻城"
	if mana < Cards.cost(deploy):
		return "灵力不足"
	if deploy:
		if Cards.is_building(body) and count_at(side,Cards.TOWER) >= Cards.TOWER_LIMIT:
			return "箭塔已满"
		if Cards.is_fighter(body) and count_at(side,Cards.GUARD) > 0:
			return "已有驻守"
	elif Cards.is_fighter(body):
		for u in units:
			if u.lane == side and u.expires > 0:
				return "已在增援"
		for order in _commands:
			if order.side == side and not order.deploy and Cards.is_fighter(kind(order.id)):
				return "已在增援"
	elif body != Cards.HEAL and enemy_count(side) == 0:
		return "此路无敌军"
	return ""

func play(id: int, side: int, deploy: bool) -> bool:
	if issue(id, side, deploy) != "":
		return false
	hand.erase(id)
	mana -= Cards.cost(deploy)
	if deploy:
		stationed[id] = side
	else:
		discard.append(id)
	_commands.append({"id": id, "side": side, "deploy": deploy})
	return true

func _spawn(side: int, code: String, card := -1, expires := -1, ability := "", invited := false) -> void:
	_id += 1
	var u := Unit.new(_id, side, code, tick)
	u.card = card
	u.expires = expires
	u.invited = invited
	u.ability = ability
	if u.kind == "guard":
		for other in units:
			if other.lane == side and other.kind == "guard":
				u.dist = minf(u.dist, maxf(0.0, other.dist - 48.0))
		u.previous = u.dist
	units.append(u)
	events.append({"type": "summon" if u.kind == "guard" else "spawn", "unit": u})

func _fighter(id: int, side: int, deploy: bool) -> void:
	_spawn(side,Cards.FIGHTER_CODES[kind(id)],id if deploy else -1,
		-1 if deploy else tick+Cards.RESCUE_SECONDS*HZ,trait_of(id))
	var unit := units.back() as Unit
	unit.origin = id
	unit.secondary = second_of(id)

func _execute(id: int, side: int, deploy: bool) -> void:
	var body := kind(id)
	var ability := trait_of(id)
	if Cards.is_fighter(body):
		_fighter(id,side,deploy)
		if not deploy and "echo" in relics and not _journey.echoed:
			_journey.echoed = true
			var reserved := units.any(func(u: Unit) -> bool: return u.lane!=side and u.expires>0)
			reserved = reserved or _commands.any(func(o: Dictionary) -> bool:
				return o.side!=side and not o.deploy and Cards.is_fighter(kind(o.id)))
			if not reserved:
				_fighter(id,1-side,false)
				events.append({"type":"echo","side":1-side})
	elif deploy:
		var tower := Tower.new()
		tower.id = id
		tower.ability = ability
		tower.secondary = second_of(id)
		tower.next_gold = tick+9*HZ
		tower.lane = side
		for other in towers:
			if other.lane == side and other.slot == 0:
				tower.slot = 1
		towers.append(tower)
		events.append({"type": "build", "tower": tower})
	else:
		Effects.tactic(self,id,side)
	if not deploy:
		if "notes" in relics and _journey.notes_used<3:
			_journey.notes_used+=1
			_draw_card()
		if Cards.is_fighter(body) or body in [Cards.BIND,Cards.PULSE]:
			var king := _boss()
			if king and king.cast_end>0 and king.lane==side:
				_interrupt(king)

func _interrupt(king: Unit) -> void:
	_journey.interrupts+=1
	king.cast_end = 0
	king.next_cast = tick + (6 if king.stage==1 else 4)*HZ
	events.append({"type":"boss_interrupt","side":king.lane})

func _boss_tick(king: Unit) -> void:
	if king.hp*2<=king.max_hp and king.stage==1:
		king.stage=2
		king.next_cast=mini(king.next_cast,tick+HZ)
		events.append({"type":"boss_rage","side":king.lane})
	if king.cast_end>0:
		if king.cast_hp-king.hp>=Journey.BOSS_BREAK:
			_interrupt(king)
		elif tick+1>=king.cast_end:
			var loss := 20 if king.stage==1 else 32
			fire=maxi(0,fire-loss)
			king.cast_end=0
			king.next_cast=tick+(6 if king.stage==1 else 4)*HZ
			events.append({"type":"boss_hit","side":king.lane,"loss":loss})
	elif tick>=king.next_cast:
		king.cast_end=tick+1+Journey.BOSS_CAST*HZ
		king.cast_hp=king.hp
		events.append({"type":"boss_warn","side":king.lane})

func _damage_towers(side: int) -> void:
	for i in range(towers.size() - 1, -1, -1):
		var tower := towers[i]
		if tower.lane != side:
			continue
		tower.hp -= 1
		if tower.hp == 0:
			stationed.erase(tower.id)
			discard.append(tower.id)
			damaged.append(tower.id)
			towers.remove_at(i)
			events.append({"type": "ruin", "tower": tower})

# The same single-hit modifier is used by ranged, melee and one-shot attacks.
# An inherited bow on a moving unit has its own timer instead of replacing melee.
func _on_hit(ability: String, target: Unit, before_move := false) -> int:
	match ability:
		Cards.SPIDER:
			target.slow_until = maxi(target.slow_until,tick + Cards.WEB_SECONDS * HZ + (0 if before_move else 1))
			events.append({"type":"web","unit":target})
		Cards.ARMOR:
			return Cards.ARMOR_BONUS if target.heavy else 0
		Cards.WOLF:
			return Cards.WOLF_BONUS if target.hp*2 <= target.max_hp else 0
		Cards.GUARD:
			return Cards.GUARD_BONUS
		Cards.PULSE:
			target.next_attack = maxi(tick,target.next_attack) + Cards.STAGGER_STEPS
		Cards.TOWER:
			return Cards.TOWER_DAMAGE
	return 0

func _strike(attacker: Unit, target: Unit, damage: Dictionary) -> void:
	if tick < attacker.next_attack:
		return
	attacker.swing = tick
	attacker.next_attack = tick + attacker.period
	if attacker.kind=="guard":
		Effects.traits(self,attacker.origin,target,damage)
		if attacker.code=="r":
			events.append({"type":"arrow","unit":target,"tower":null,"source":attacker})
	Effects.add(damage,target,attacker.damage)

func _advance_lane(side: int, damage: Dictionary) -> void:
	var guards: Array[Unit] = []
	var foes: Array[Unit] = []
	for u in units:
		if u.lane != side or u.hp <= 0:
			continue
		if u.kind == "guard":
			guards.append(u)
		else:
			foes.append(u)
	foes.sort_custom(func(a: Unit, b: Unit) -> bool:
		return a.dist < b.dist or (a.dist == b.dist and a.id < b.id))
	# The senior guard holds the front. A reserve attacks from slightly behind.
	for index in guards.size():
		var g := guards[index]
		var limit := LINE
		if not foes.is_empty():
			limit = minf(limit, foes[0].dist - 56.0)
		if index > 0:
			limit = guards[0].dist - 48.0
		g.dist = move_toward(g.dist, maxf(0, limit), g.speed * STEP)
		if index > 0:
			g.dist = minf(g.dist, maxf(0, limit))
	var stop := GATE if guards.is_empty() else guards[0].dist + 56.0
	for foe in foes:
		# Only a fire pulse can knock back enemies, never a late reinforcement.
		var rate := Cards.WEB_SPEED if tick < foe.slow_until else 1.0
		if tick<foe.root_until:
			rate = 0
		elif foe.stage==2:
			rate *= 1.35
		foe.dist = minf(foe.dist, maxf(stop, foe.dist - foe.speed * rate * STEP))
		if not guards.is_empty() and foe.dist <= guards[0].dist + 58.0:
			_strike(foe, guards[0], damage)
		stop = foe.dist + 54.0
	for tower in towers:
		if tower.lane!=side:
			continue
		var body := kind(tower.id)
		if body==Cards.MINT and tick>=tower.next_gold:
			tower.next_gold=tick+9*HZ
			gold+=1
			events.append({"type":"restore","side":side})
		if body==Cards.BELL or tick<tower.next_attack or foes.is_empty():
			continue
		if body in [Cards.TOWER,Cards.MINT] and foes[0].dist>Cards.TOWER_RANGE:
			continue
		Effects.fire(self,tower,foes,damage)
	for g in guards:
		if g.code=="m" and tick>=g.next_heal:
			g.next_heal=tick+2*HZ
			Effects.heal(self,side,10)
		if not foes.is_empty():
			if (g.ability==Cards.TOWER or g.secondary==Cards.TOWER) and tick>=g.next_shot and foes[0].dist-g.dist<=Cards.RANGED_REACH:
				g.next_shot = tick + Cards.TOWER_PERIOD
				damage[foes[0].id] = int(damage.get(foes[0].id, 0)) + Cards.TOWER_DAMAGE
				events.append({"type": "arrow", "unit": foes[0], "tower":null, "source":g})
			if g.code=="r":
				_strike(g,foes.back(),damage)
			elif foes[0].dist - g.dist <= (76.0 if g == guards[0] else 110.0):
				_strike(g, foes[0], damage)

func step() -> void:
	events.clear()
	if paused or holding or phase != Phase.PLAY:
		return
	for u in units:
		u.previous = u.dist
		if u.burn_left>0 and tick>=u.burn_next:
			u.burn_left-=1
			u.burn_next=tick+HZ
			u.hp-=3
			u.hurt=tick
	for i in range(units.size() - 1, -1, -1):
		if units[i].expires == tick:
			events.append({"type": "depart", "unit": units.pop_at(i)})
	for order in _commands:
		_execute(order.id, order.side, order.deploy)
	_commands.clear()
	var starts := wave_starts()
	while wave < starts.size() and tick >= int(starts[wave]) * HZ:
		wave += 1
		events.append({"type": "wave"})
	while cursor < arrivals.size() and int(arrivals[cursor].at) <= tick:
		var arrival := arrivals[cursor]
		var invited: bool = arrival.get("invited",false)
		if invited and tick == Raids.GROUPS[offer_id].time * HZ:
			events.append({"type":"invitation","side":offer_side,"offer_id":offer_id})
		_spawn(arrival.lane, arrival.code, -1, -1, "", invited)
		if "hourglass" in relics and tick<int(starts[wave-1])*HZ+4*HZ:
			units.back().slow_until=tick+4*HZ
		cursor += 1
	var damage := {}
	for side in 2:
		_advance_lane(side, damage)
	if is_campaign:
		Effects.bells(self,damage)
	for i in range(units.size() - 1, -1, -1):
		var u := units[i]
		if damage.has(u.id):
			u.hp -= int(damage[u.id])
			u.hurt = tick
			events.append({"type":"hit", "unit":u})
		if u.hp <= 0:
			if u.kind != "guard":
				kills += 1
				if u.boss:
					events.append({"type":"boss_down","side":u.lane})
				if is_campaign and u.heavy and not _journey.lord_used:
					_journey.lord_used=true
					mana=mini(Cards.MANA_MAX,mana+2)
					events.append({"type":"lord","side":u.lane})
			elif u.card >= 0:
				stationed.erase(u.card)
				discard.append(u.card)
			events.append({"type":"kill", "unit":u})
			units.remove_at(i)
		elif u.kind != "guard" and u.dist <= GATE:
			var loss := 28 if u.heavy else (12 if u.kind == "spider" else 18)
			if not u.boss and "lantern" in relics and not _journey.shielded:
				_journey.shielded=true
				mana=mini(Cards.MANA_MAX,mana+1)
				loss=0
				events.append({"type":"restore","side":u.lane})
			if u.boss:
				loss=fire
			fire = maxi(0, fire - loss)
			breaches += 1
			if loss>0:
				_damage_towers(u.lane)
			events.append({"type":"breach", "unit":u, "loss":loss})
			units.remove_at(i)
		elif u.boss:
			_boss_tick(u)
	tick += 1
	if tick % MANA_TICKS == 0:
		mana = mini(Cards.MANA_MAX, mana + 1)
	if tick % DRAW_TICKS == 0:
		_draw_card()
	if fire <= 0:
		phase = Phase.LOST
	elif cursor == arrivals.size() and kills + breaches == arrivals.size():
		phase = Phase.WON
		if is_campaign:
			_journey.reports.append(_night_report())
			gold += 2 + (4 if "bounty" in relics and offer_id>=0 else 0)
			if night==1:
				_journey.spider_id=_add_card(Cards.SPIDER)
				deck.push_front(_journey.spider_id)

# Snapshot schema names are explicit. Never load a property named by a save file.
const SAVE_VERSION := 3
const CONTENT_VERSION := "0.5.0"
const COUNTERS := ["phase","tick","fire","mana","kills","breaches","wave","run_seed","cursor","_id","_next_card",
	"night","gold","offer_id","offer_side","_claim_card"]
const CARD_ZONES := ["deck","hand","discard","damaged","materials"]
const UNIT_FIELDS := ["id","lane","code","born","card","expires","hp","dist","previous","swing","hurt",
	"next_attack","ability","slow_until","next_shot","invited","secondary","origin","stage","cast_end","cast_hp",
	"next_cast","root_until","burn_left","burn_next","next_heal"]
const TOWER_FIELDS := ["id","lane","slot","hp","next_attack","ability","secondary","strikes","next_gold"]

static func _record(obj: Object, fields: Array) -> Dictionary:
	var result := {}
	for field in fields:
		result[field] = obj.get(field)
	return result

func dump_state() -> Dictionary:
	var data := _record(self,COUNTERS)
	data.version = SAVE_VERSION
	data.content = CONTENT_VERSION
	data.journey = _journey.save()
	data.claim_action = _claim_action
	data.shuffle = _shuffle.state
	data.cards = cards.duplicate(true)
	data.stationed = stationed.duplicate()
	data.commands = _commands.duplicate(true)
	data.arrivals = arrivals.duplicate(true)
	for key in CARD_ZONES:
		data[key] = get(key).duplicate()
	data.units = []
	data.towers = []
	for u in units:
		data.units.append(_record(u,UNIT_FIELDS))
	for tower in towers:
		data.towers.append(_record(tower,TOWER_FIELDS))
	return data

func snapshot() -> Array:
	return [dump_state(),paused,holding]

func restore_state(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	# Decode in isolation. Invalid saves must not even partially reset a running game.
	var candidate: RefCounted = get_script().new()
	if not candidate._decode(raw):
		return false
	for key in COUNTERS + CARD_ZONES + ["cards","stationed","_commands","arrivals","units","towers","_shuffle","_claim_action","_journey"]:
		set(key,candidate.get(key))
	paused = phase == Phase.PLAY
	holding = false
	events.clear()
	return true

static func _valid_record(row: Variant, fields: Array, sample: Object) -> bool:
	if not row is Dictionary or row.size() != fields.size():
		return false
	for field in fields:
		if typeof(row.get(field)) != typeof(sample.get(field)):
			return false
	return true

func _decode(data: Dictionary) -> bool:
	if not data.get("version") is int or not data.get("content") is String or not data.get("night") is int:
		return false
	if data.version != SAVE_VERSION or data.content != CONTENT_VERSION or data.night < 1 or data.night > Journey.NIGHTS:
		return false
	for key in COUNTERS + ["shuffle"]:
		if not data.get(key) is int:
			return false
	for key in CARD_ZONES + ["units","towers","commands","arrivals"]:
		if not data.get(key) is Array or data[key].size() > 256:
			return false
	if not data.get("cards") is Dictionary or not data.get("stationed") is Dictionary:
		return false
	start(data.run_seed)
	if data.phase not in [Phase.PLAY,Phase.WON,Phase.LOST,Phase.PREP]:
		return false
	for key in COUNTERS:
		set(key,data[key])
	if not Raids.valid(offer_id,offer_side) or gold < 0 or not data.get("claim_action") is String:
		return false
	if not _journey.read(data.get("journey"),run_seed,night,phase==Phase.WON,HZ):
		return false
	if _journey.interrupts<0 or _journey.interrupts>tick/(4*HZ) or (_journey.interrupts>0 and night!=Journey.NIGHTS):
		return false
	if is_campaign and phase==Phase.WON and _journey.reports.back()!=_night_report():
		return false
	if night>night_limit() or (not can_invite() and offer_id!=-1):
		return false
	if is_campaign:
		arrivals = Journey.schedule(run_seed,night,HZ)
	_claim_action = data.claim_action
	if phase != Phase.PREP:
		Raids.merge(arrivals,offer_id,offer_side,HZ)
	if data.arrivals != arrivals:
		return false
	if tick < 0 or tick > 100000 or fire < 0 or fire > FIRE_MAX or mana < 0 or mana > Cards.MANA_MAX:
		return false
	var starts := wave_starts()
	if wave < 1 or wave > starts.size() or cursor < 0 or cursor > arrivals.size():
		return false
	if kills < 0 or kills > cursor or breaches < 0 or breaches > cursor or _id < cursor or _id > 100000:
		return false
	if (wave > 1 and starts[wave-1]*HZ >= tick) or (wave < starts.size() and starts[wave]*HZ < tick):
		return false
	if (cursor > 0 and arrivals[cursor-1].at >= tick) or (cursor < arrivals.size() and arrivals[cursor].at < tick):
		return false
	if phase == Phase.PREP and (tick != 0 or not data.commands.is_empty()):
		return false
	if (phase == Phase.LOST) != (fire == 0) or (phase == Phase.WON) != (fire > 0 and kills+breaches == arrivals.size()):
		return false
	if phase != Phase.PLAY and not data.commands.is_empty():
		return false
	_shuffle.state = data.shuffle
	if not _decode_cards(data):
		return false
	if is_campaign:
		if not _journey.valid_inventory(cards,night,phase==Phase.WON,_next_card,_claim_card>=0):
			return false
		if _claim_card>=0 and _journey.loot_history.back()!=kind(_claim_card):
			return false
		if not chosen_card.is_empty() and (_journey.card_id not in deck or kind(_journey.card_id)!=chosen_card):
			return false
		if _journey.spider_id>=0 and (_journey.spider_id not in deck or kind(_journey.spider_id)!=Cards.SPIDER):
			return false
		if _claim_card>=0 and _claim_card in [_journey.card_id,_journey.spider_id]:
			return false
		for token in _journey.first_hits:
			var expected := Cards.MINT if token%2==0 else Cards.HEAL
			if token<0 or expected not in [trait_of(token/2),second_of(token/2)]:
				return false
	if not Raids.valid_claim(offer_id,_claim_action,_claim_card,phase==Phase.WON,cards,materials,deck):
		return false
	var pending := stationed.duplicate()
	var rescues := []
	if not _decode_units(data.units,pending,rescues) or not _decode_towers(data.towers,pending):
		return false
	return _decode_commands(data.commands,pending,rescues) and pending.is_empty()

func _decode_cards(data: Dictionary) -> bool:
	if data.cards.is_empty() or data.cards.size() > 128 or _next_card < data.cards.size() or _next_card > 100000:
		return false
	cards.clear()
	var modified := 0
	for id in data.cards:
		var row: Variant = data.cards[id]
		if not id is int or id < 0 or id >= _next_card or not row is Dictionary:
			return false
		if not row.get("kind") is String or not Cards.NAMES.has(row.kind) or not row.get("ability") is String:
			return false
		if not row.ability.is_empty() and (not Cards.PREFIX.has(row.ability) or Cards.is_spell(row.kind)):
			return false
		if not row.get("secondary") is String:
			return false
		if not row.secondary.is_empty():
			modified+=1
			if not Cards.PREFIX.has(row.secondary) or row.ability in ["",row.secondary]:
				return false
		cards[id] = {"kind":row.kind,"ability":row.ability,"secondary":row.secondary}
	if modified!=int(_journey.mutated):
		return false
	var remaining := cards.duplicate()
	for zone in CARD_ZONES:
		var ids: Array = get(zone)
		ids.clear()
		for id in data[zone]:
			if not id is int or not cards.has(id):
				return false
			if zone == "materials" and (not Raids.MATERIAL_NAMES.has(kind(id)) or not trait_of(id).is_empty()):
				return false
			if zone == "damaged":
				if id not in discard or id in damaged or not Cards.is_building(kind(id)):
					return false
			elif not remaining.erase(id):
				return false
			ids.append(id)
	for id in data.stationed:
		var lane: Variant = data.stationed[id]
		if not id is int or not remaining.erase(id) or not lane is int or lane not in [0,1] or Cards.is_spell(kind(id)):
			return false
		stationed[id] = lane
	for side in 2:
		if count_at(side,Cards.TOWER) > Cards.TOWER_LIMIT or count_at(side,Cards.GUARD) > 1:
			return false
	return remaining.is_empty() and hand.size() <= Cards.HAND_MAX

func _decode_units(rows: Array, pending: Dictionary, rescues: Array) -> bool:
	var sample := Unit.new(0,0,"b",0)
	var last_id := 0
	var enemies := 0
	var remaining := arrivals.slice(0,cursor)
	for row in rows:
		if not _valid_record(row,UNIT_FIELDS,sample):
			return false
		if row.code not in ["a","g","B","b","s","w","f","h","K","m","r"] or row.lane not in [0,1] or row.id <= last_id or row.id > _id:
			return false
		var u := Unit.new(row.id,row.lane,row.code,row.born)
		for key in UNIT_FIELDS:
			u.set(key,row[key])
		if u.hp <= 0 or u.hp > u.max_hp or u.born < 0 or u.born > tick:
			return false
		for d: float in [u.dist,u.previous]:
			if not is_finite(d) or d < 0 or d > REACH:
				return false
		for t: int in [u.next_attack,u.next_shot,u.slow_until]:
			if t < 0 or t > tick + 10000:
				return false
		if u.swing < -100 or u.hurt < -100 or u.swing > tick or u.hurt > tick:
			return false
		if u.root_until<0 or u.root_until>tick+4*HZ or u.burn_left<0 or u.burn_left>3:
			return false
		if u.burn_next<0 or u.burn_next>tick+HZ or u.next_heal<0 or u.next_heal>tick+2*HZ:
			return false
		if u.boss:
			if not is_campaign or not is_final() or u.stage!=(2 if u.hp*2<=u.max_hp else 1):
				return false
			if u.next_cast<0 or u.next_cast>tick+6*HZ or u.cast_hp<0 or u.cast_hp>u.max_hp:
				return false
			if u.cast_end!=0 and (u.cast_end<=tick or u.cast_end>tick+Journey.BOSS_CAST*HZ or u.cast_hp<u.hp):
				return false
		elif u.stage!=1 or u.next_cast!=0 or u.cast_end!=0 or u.cast_hp!=0:
			return false
		if u.slow_until > tick + 4*HZ or u.next_shot > tick + Cards.TOWER_PERIOD:
			return false
		if u.invited and (u.kind == "guard" or offer_id < 0 or u.lane != offer_side or u.code != Raids.GROUPS[offer_id].code):
			return false
		if u.kind=="guard" and (not cards.has(u.origin) or Cards.FIGHTER_CODES.get(kind(u.origin))!=u.code
				or u.ability!=trait_of(u.origin) or u.secondary!=second_of(u.origin)):
			return false
		if u.kind != "guard":
			var source := {"at":u.born,"lane":u.lane,"code":u.code,"invited":u.invited}
			if source not in remaining:
				return false
			remaining.erase(source)
			if u.card!=-1 or u.origin!=-1 or u.expires!=-1 or u.ability!="" or u.secondary!="":
				return false
			enemies += 1
		elif u.expires >= 0:
			if u.card != -1 or u.lane in rescues or u.expires < tick or u.expires != u.born + Cards.RESCUE_SECONDS * HZ:
				return false
			if not u.ability.is_empty() and not Cards.PREFIX.has(u.ability):
				return false
			rescues.append(u.lane)
		elif u.expires!=-1 or pending.get(u.card,-1)!=u.lane or u.origin!=u.card:
			return false
		else:
			pending.erase(u.card)
		last_id = u.id
		units.append(u)
	return enemies + kills + breaches == cursor

func _decode_towers(rows: Array, pending: Dictionary) -> bool:
	var occupied := []
	var sample := Tower.new()
	for row in rows:
		if not _valid_record(row,TOWER_FIELDS,sample):
			return false
		if row.lane not in [0,1] or row.slot not in [0,1] or row.hp < 1 or row.hp > Cards.TOWER_HP:
			return false
		if row.next_attack < 0 or row.next_attack > tick + Cards.period(kind(row.id)):
			return false
		if row.strikes<0 or row.strikes>tick or row.next_gold<0 or row.next_gold>tick+9*HZ:
			return false
		if pending.get(row.id,-1)!=row.lane or not Cards.is_building(kind(row.id)) or trait_of(row.id)!=row.ability or second_of(row.id)!=row.secondary:
			return false
		var place := Vector2i(row.lane,row.slot)
		if place in occupied:
			return false
		occupied.append(place)
		pending.erase(row.id)
		var tower := Tower.new()
		for key in TOWER_FIELDS:
			tower.set(key,row[key])
		towers.append(tower)
	return true

func _decode_commands(rows: Array, pending: Dictionary, rescues: Array) -> bool:
	var seen := []
	var spent := 0
	for row in rows:
		if not row is Dictionary or not row.get("id") is int or not row.get("side") is int or not row.get("deploy") is bool:
			return false
		if row.id in seen or row.side not in [0,1]:
			return false
		if row.deploy:
			if pending.get(row.id,-1) != row.side:
				return false
			pending.erase(row.id)
		elif row.id not in discard or row.id in damaged:
			return false
		elif Cards.is_fighter(kind(row.id)):
			if row.side in rescues:
				return false
			rescues.append(row.side)
		elif kind(row.id)!=Cards.HEAL and enemy_count(row.side)==0:
			return false
		seen.append(row.id)
		spent += Cards.cost(row.deploy)
		_commands.append({"id":row.id,"side":row.side,"deploy":row.deploy})
	return spent + mana <= Cards.MANA_MAX
