extends SceneTree
const B = preload("res://army/sim/army_battle.gd")
const C = preload("res://army/data/config.gd")
const F = preload("res://army/sim/army_forge.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func run(formation: String, rescue: String, path: String) -> Dictionary:
	var prep := F.initial_state()
	var id := "s1"
	if formation != "split":
		var base := "s1" if formation == "web" else "p2"
		var p := F.fuse(prep, base, "p2" if base == "s1" else "s1")
		id = p.product.id
		F.set_main_lane(prep, p.base_slot, 0)
	var b := B.new(prep)
	var moved := 0
	var arrived := 0
	var wolves := 0
	var roots := 0
	var children := 0
	var front := 0
	var first_arrival := -1.0
	var wolf_gate := 0
	b.set_lane_command(1, B.HOLD)
	while b.d.result == "" and b.d.tick < 110 * C.TICK_HZ:
		var tick: int = b.d.tick
		if path == "hold" and tick == 35 * C.TICK_HZ:
			b.set_lane_command(0, B.HOLD)
		if tick == 29 * C.TICK_HZ and rescue == "bridge":
			var p := b.issue_transfer(0, "half")
			check(p.ok, "transfer " + formation + path)
			moved = p.get("count", 0)
		if tick in [24 * C.TICK_HZ, 30 * C.TICK_HZ, 36 * C.TICK_HZ] and rescue == "mana":
			check(b.issue_summon(id, 1, 220).ok, "summon " + formation + path)
		if tick == 35 * C.TICK_HZ:
			front = roundi(b.d.lanes[0].front_x)
		for event in b.step():
			match event.type:
				"kill":
					if event.kind == "wolf":
						wolves += 1
				"gate_hit":
					if event.kind == "wolf":
						wolf_gate += event.amount
				"transfer_arrive":
					arrived += 1
					if first_arrival < 0:
						first_arrival = tick * C.STEP
				"web_root":
					roots += 1
				"split_spawn":
					children += 1
	var r := b.battle_summary()
	check(r.result != "", "timeout " + formation + rescue + path)
	check(r.kills + r.withdrawn + r.cancelled_enemies == r.plan_total, "enemy conservation")
	print("|%s|%s|%s|%s|%.2f|%d|%d|%d|%d/%d|%d|%d|%d|%d/%d|%.2f|%d|%d|%d|" % [
		formation, rescue, path, r.result, r.tick * C.STEP, front, r.gate_hp, r.camp_hp,
		wolves, wolf_gate, r.kills, r.cancelled_enemies, r.withdrawn, moved, arrived, first_arrival,
		r.mana_spent, roots, children])
	r.front = front
	r.wolves = wolves
	r.wolf_gate = wolf_gate
	r.arrived = arrived
	r.roots = roots
	r.children = children
	check(moved == arrived, "all locked units arrived in this scenario")
	check(b.d.units.is_empty() and b.d.reserved == 0, "closed battlefield")
	if path == "attack":
		check(r.result == B.VICTORY_BREACH and r.tick < C.WINDOW and r.cancelled_enemies > 0,
			"breach before window " + formation + rescue)
	elif (formation == "split" and rescue != "none") or (formation == "web" and rescue == "mana"):
		check(r.result == B.VICTORY_DEFEND and r.kills == r.plan_total and r.tick >= C.WINDOW,
			"defend full wave " + formation + rescue)
	else:
		check(r.result == B.DEFEAT and r.gate_hp == 0, "uncovered tail " + formation + rescue)
	return r


func _initialize() -> void:
	var rows := {}
	for path in ["attack", "hold"]:
		rows[path] = {}
		for formation in ["split", "web", "bone"]:
			rows[path][formation] = {}
			for rescue in ["none", "bridge", "mana"]:
				rows[path][formation][rescue] = run(formation, rescue, path)
	var attack: Dictionary = rows.attack
	var split: Dictionary = attack.split
	check(split.none.gate_hp >= 500 and split.none.gate_hp <= 700 and
		split.none.wolf_gate == C.GATE_HP - split.none.gate_hp, "split takes visible wolf damage")
	check(split.bridge.gate_hp == C.GATE_HP and split.bridge.arrived == 4 and
		split.bridge.tick > split.none.tick and split.bridge.mana_spent == 0, "free rescue costs time")
	check(split.mana.gate_hp == C.GATE_HP and split.mana.tick == split.none.tick and
		split.mana.mana_spent == 30, "paid rescue keeps pressure")
	check(attack.bone.none.tick + C.TICK_HZ < attack.web.none.tick, "bone rush beats web")
	check(attack.split.none.front > attack.web.none.front + 50 and
		attack.web.none.front > attack.bone.none.front + 50, "three distinct fronts")
	check(attack.web.bridge.gate_hp > attack.web.none.gate_hp + 200 and
		attack.web.bridge.wolves >= 5 and attack.web.none.roots > 0, "web intercepts after crossing")
	check(attack.bone.bridge.arrived == 1 and attack.bone.bridge.gate_hp < attack.bone.none.gate_hp and
		attack.bone.none.children > 0, "splitting alone cannot cover the vacant lane")
	for key in ["web", "bone"]:
		var a: Dictionary = attack[key]
		check(a.none.gate_hp < C.GATE_HP / 2.0 and a.none.wolf_gate > 200, "exposed gate " + key)
		check(a.bridge.arrived > 0 and a.bridge.mana_spent == 0 and
			a.bridge.tick > a.none.tick + 3 * C.TICK_HZ, "transfer tradeoff " + key)
		check(a.mana.gate_hp > a.none.gate_hp + 300 and a.mana.tick == a.none.tick and
			a.mana.front == a.none.front and a.mana.mana_spent == 39, "paid rescue " + key)
		check(rows.hold[key].none.result == B.DEFEAT, "abandoned lane falls " + key)
	print("ARMY_MATRIX failures=", failures)
	quit(1 if failures else 0)
