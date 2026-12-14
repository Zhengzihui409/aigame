extends RefCounted
## One battle, independent of rendering. Distance is measured outwards from the fire.
enum Phase { READY, PLAY, WON, LOST }
const HZ := 20
const STEP := 1.0 / HZ
const DEFAULT_SEED := 1214
const FIRE_MAX := 100
const MAX_STOCK := 3
const GUARD_LIMIT := 2
const CHARGE_TICKS := 6 * HZ
const BURST_TICKS := 14 * HZ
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

class Unit:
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
var tick := 0
var fire := FIRE_MAX
var stock := 2
var charging := 0
var burst_left := 0
var kills := 0
var breaches := 0
var wave := 0
var run_seed := DEFAULT_SEED
var units: Array[Unit] = []
var events: Array[Dictionary] = []
var arrivals: Array[Dictionary] = []
var cursor := 0
var _id := 0
var _commands: Array[int] = []

func start(value: int = DEFAULT_SEED) -> void:
	phase = Phase.PLAY
	paused = false
	tick = 0
	fire = FIRE_MAX
	stock = 2
	charging = 0
	burst_left = 0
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

func guard_count(side: int) -> int:
	var count := _commands.count(side)
	for u in units:
		if u.lane == side and u.kind == "guard":
			count += 1
	return count

func set_paused(value: bool) -> void:
	if phase == Phase.PLAY:
		paused = value

func call_guard(side: int) -> bool:
	if phase != Phase.PLAY or side not in [0, 1] or stock <= 0 or guard_count(side) >= GUARD_LIMIT:
		return false
	stock -= 1
	_commands.append(side)
	return true

func burst() -> bool:
	if phase != Phase.PLAY or burst_left > 0:
		return false
	for u in units:
		if u.kind != "guard":
			_commands.append(2)
			burst_left = BURST_TICKS
			return true
	return false

func _spawn(side: int, code: String) -> void:
	_id += 1
	var u := Unit.new(_id, side, code, tick)
	if code == "g":
		for other in units:
			if other.lane == side and other.kind == "guard":
				u.dist = minf(u.dist, maxf(0.0, other.dist - 48.0))
		u.previous = u.dist
	units.append(u)
	events.append({"type": "summon" if code == "g" else "spawn", "unit": u})

func _pulse() -> void:
	events.append({"type": "burst"})
	for u in units:
		if u.kind == "guard":
			continue
		u.hp -= 24
		u.hurt = tick
		u.dist = minf(REACH, u.dist + 100.0)
		u.next_attack = maxi(u.next_attack, tick + 8)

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
		for g in guards:
			if foes[0].dist - g.dist <= (76.0 if g == guards[0] else 110.0):
				_strike(g, foes[0], damage)

func step() -> void:
	events.clear()
	if paused or phase != Phase.PLAY:
		return
	for u in units:
		u.previous = u.dist
	while wave < WAVE_START.size() and tick >= int(WAVE_START[wave]) * HZ:
		wave += 1
		events.append({"type": "wave"})
	while cursor < arrivals.size() and int(arrivals[cursor].at) <= tick:
		var arrival := arrivals[cursor]
		_spawn(arrival.lane, arrival.code)
		cursor += 1
	for command in _commands:
		if command == 2:
			_pulse()
		else:
			_spawn(command, "g")
	_commands.clear()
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
			events.append({"type":"kill", "unit":u})
			units.remove_at(i)
		elif u.kind != "guard" and u.dist <= GATE:
			var loss := 28 if u.heavy else (12 if u.kind == "spider" else 18)
			fire = maxi(0, fire - loss)
			breaches += 1
			events.append({"type":"breach", "unit":u, "loss":loss})
			units.remove_at(i)
	if stock < MAX_STOCK:
		charging += 1
		if charging >= CHARGE_TICKS:
			stock += 1
			charging = 0
	burst_left = maxi(0, burst_left - 1)
	tick += 1
	if fire <= 0:
		phase = Phase.LOST
	elif cursor == arrivals.size() and kills + breaches == arrivals.size():
		phase = Phase.WON

func snapshot() -> Array:
	var state := [run_seed, tick, phase, paused, fire, stock, charging, burst_left, kills, breaches, wave, cursor, _id, _commands.duplicate()]
	for u in units:
		state.append([u.id, u.kind, u.lane, u.hp, u.dist, u.previous, u.next_attack, u.swing, u.hurt, u.born, u.heavy])
	return state
