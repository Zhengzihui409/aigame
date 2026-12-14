extends RefCounted
## One battle, independent of rendering. Distance is measured outwards from the fire.
enum Phase { READY, PLAY, WON, LOST }
const HZ := 20
const STEP := 1.0 / HZ
const DEFAULT_SEED := 1214
const FIRE_MAX := 100
const Cards = preload("res://data/cards.gd")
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
	var id: int
	var lane: int
	var slot: int
	var hp := Cards.TOWER_HP
	var next_attack := 0

class Unit:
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
	var dist: float
	var previous: float
	var swing := -100
	var hurt := -100
	var born: int
	var next_attack: int

	func _init(number: int, side: int, code: String, now: int) -> void:
		id = number
		lane = side
		born = now
		next_attack = now
		heavy = code == "B"
		match code:
			"g":
				kind = "guard"
				max_hp = 60
				speed = 175.0
				damage = 14
				period = 19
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
		hp = max_hp
		dist = 85.0 if code == "g" else REACH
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

func start(value: int = DEFAULT_SEED) -> void:
	phase = Phase.PLAY
	paused = false
	holding = false
	tick = 0
	fire = FIRE_MAX
	mana = Cards.INITIAL_MANA
	_shuffle.seed = value
	deck.assign(range(Cards.PACK.size()))
	discard.clear()
	damaged.clear()
	stationed.clear()
	towers.clear()
	hand.clear()
	for i in Cards.INITIAL_HAND:
		_draw_card()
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
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	for w in PATTERNS.size():
		for lane in 2:
			var row: String = PATTERNS[w][lane]
			for offset in row.length():
				if row[offset] == ".":
					continue
				var jitter := rng.randi_range(0, 5) if offset > 0 else 0
				arrivals.append({"at": (int(WAVE_START[w]) + offset) * HZ + jitter, "lane": lane, "code": row[offset]})
	arrivals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.at < b.at or (a.at == b.at and a.lane < b.lane))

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

func count_at(side: int, kind: String) -> int:
	var count := 0
	for id in stationed:
		if stationed[id] == side and Cards.PACK[id] == kind:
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
	var kind: String = Cards.PACK[id]
	if deploy and kind == Cards.PULSE:
		return "法术无法驻城"
	if mana < Cards.cost(deploy):
		return "灵力不足"
	if deploy:
		if kind == Cards.TOWER and count_at(side, kind) >= Cards.TOWER_LIMIT:
			return "箭塔已满"
		if kind == Cards.GUARD and count_at(side, kind) > 0:
			return "已有驻守"
	elif kind == Cards.GUARD:
		for u in units:
			if u.lane == side and u.expires > 0:
				return "已在增援"
		for order in _commands:
			if order.side == side and not order.deploy and Cards.PACK[order.id] == Cards.GUARD:
				return "已在增援"
	elif enemy_count(side) == 0:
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

func _spawn(side: int, code: String, card := -1, expires := -1) -> void:
	_id += 1
	var u := Unit.new(_id, side, code, tick)
	u.card = card
	u.expires = expires
	if code == "g":
		for other in units:
			if other.lane == side and other.kind == "guard":
				u.dist = minf(u.dist, maxf(0.0, other.dist - 48.0))
		u.previous = u.dist
	units.append(u)
	events.append({"type": "summon" if code == "g" else "spawn", "unit": u})

func _execute(id: int, side: int, deploy: bool) -> void:
	var kind: String = Cards.PACK[id]
	if kind == Cards.GUARD:
		_spawn(side, "g", id if deploy else -1, -1 if deploy else tick + Cards.RESCUE_SECONDS * HZ)
	elif deploy:
		var tower := Tower.new()
		tower.id = id
		tower.lane = side
		for other in towers:
			if other.lane == side and other.slot == 0:
				tower.slot = 1
		towers.append(tower)
		events.append({"type": "build", "tower": tower})
	else:
		var pulse := kind == Cards.PULSE
		events.append({"type": "burst" if pulse else "volley", "side": side})
		for u in units:
			if u.lane != side or u.kind == "guard":
				continue
			u.hp -= Cards.PULSE_DAMAGE if pulse else Cards.VOLLEY_DAMAGE
			u.hurt = tick
			if pulse:
				u.dist = minf(REACH, u.dist + Cards.KNOCKBACK)
				u.next_attack = maxi(u.next_attack, tick + 8)
			else:
				events.append({"type": "arrow", "unit": u, "tower": null})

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

func _strike(attacker: Unit, target: Unit, damage: Dictionary) -> void:
	if tick < attacker.next_attack:
		return
	attacker.swing = tick
	attacker.next_attack = tick + attacker.period
	damage[target.id] = int(damage.get(target.id, 0)) + attacker.damage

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
		foe.dist = minf(foe.dist, maxf(stop, foe.dist - foe.speed * STEP))
		if not guards.is_empty() and foe.dist <= guards[0].dist + 58.0:
			_strike(foe, guards[0], damage)
		stop = foe.dist + 54.0
	if not foes.is_empty():
		for tower in towers:
			if tower.lane == side and tick >= tower.next_attack and foes[0].dist <= Cards.TOWER_RANGE:
				tower.next_attack = tick + Cards.TOWER_PERIOD
				damage[foes[0].id] = int(damage.get(foes[0].id, 0)) + Cards.TOWER_DAMAGE
				events.append({"type": "arrow", "unit": foes[0], "tower": tower})
		for g in guards:
			if foes[0].dist - g.dist <= (76.0 if g == guards[0] else 110.0):
				_strike(g, foes[0], damage)

func step() -> void:
	events.clear()
	if paused or holding or phase != Phase.PLAY:
		return
	for u in units:
		u.previous = u.dist
	for i in range(units.size() - 1, -1, -1):
		if units[i].expires == tick:
			events.append({"type": "depart", "unit": units.pop_at(i)})
	for order in _commands:
		_execute(order.id, order.side, order.deploy)
	_commands.clear()
	while wave < WAVE_START.size() and tick >= int(WAVE_START[wave]) * HZ:
		wave += 1
		events.append({"type": "wave"})
	while cursor < arrivals.size() and int(arrivals[cursor].at) <= tick:
		var arrival := arrivals[cursor]
		_spawn(arrival.lane, arrival.code)
		cursor += 1
	var damage := {}
	for side in 2:
		_advance_lane(side, damage)
	for i in range(units.size() - 1, -1, -1):
		var u := units[i]
		if damage.has(u.id):
			u.hp -= int(damage[u.id])
			u.hurt = tick
			events.append({"type":"hit", "unit":u})
		if u.hp <= 0:
			if u.kind != "guard":
				kills += 1
			elif u.card >= 0:
				stationed.erase(u.card)
				discard.append(u.card)
			events.append({"type":"kill", "unit":u})
			units.remove_at(i)
		elif u.kind != "guard" and u.dist <= GATE:
			var loss := 28 if u.heavy else (12 if u.kind == "spider" else 18)
			fire = maxi(0, fire - loss)
			breaches += 1
			_damage_towers(u.lane)
			events.append({"type":"breach", "unit":u, "loss":loss})
			units.remove_at(i)
	tick += 1
	if tick % MANA_TICKS == 0:
		mana = mini(Cards.MANA_MAX, mana + 1)
	if tick % DRAW_TICKS == 0:
		_draw_card()
	if fire <= 0:
		phase = Phase.LOST
	elif cursor == arrivals.size() and kills + breaches == arrivals.size():
		phase = Phase.WON

func snapshot() -> Array:
	var state := [run_seed, tick, phase, paused, holding, fire, mana, kills, breaches, wave, cursor, _id,
		_commands.duplicate(true), hand.duplicate(), deck.duplicate(), discard.duplicate(),
		damaged.duplicate(), stationed.duplicate(), _shuffle.state]
	for tower in towers:
		state.append([tower.id, tower.lane, tower.slot, tower.hp, tower.next_attack])
	for u in units:
		state.append([u.id, u.kind, u.lane, u.hp, u.dist, u.previous, u.next_attack, u.swing, u.hurt, u.born, u.heavy, u.card, u.expires])
	return state
