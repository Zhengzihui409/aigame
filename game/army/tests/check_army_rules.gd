extends SceneTree
const C = preload("res://army/data/config.gd")
const U = preload("res://army/data/units.gd")
const F = preload("res://army/sim/army_forge.gd")
const B = preload("res://army/sim/army_battle.gd")
const Store = preload("res://army/sim/army_store.gd")
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func count(events: Array, type: String) -> int:
	var n := 0
	for e in events:
		if e.type == type:
			n += 1
	return n


func advance(b: B, ticks: int) -> void:
	for i in ticks:
		b.step()


# 隔离试验，一批敌人仍待发，避免触发清场。
func quiet() -> B:
	var b := B.new()
	b.d.wave.plan = [b.d.wave.plan.back()]
	for slot in b.d.city.barracks:
		slot.next_tick = C.WINDOW
	return b


func _forge() -> void:
	var s := F.initial_state()
	var original := s.duplicate(true)
	var forward := F.preview_fusion(s, "s1", "p2")
	var reverse := F.preview_fusion(s, "p2", "s1")
	check(forward.ok and reverse.ok and s == original, "swap and cancel are pure")
	check(forward.before.batch == 2 and forward.before.interval_sec == 6 and forward.before.cost == 10,
		"skeleton baseline")
	check(forward.after.name == "缠丝骷髅" and forward.after.batch == 2 and forward.after.cost == 13 and
		forward.after.interval_ticks == 150 and forward.empty_slot == 1 and forward.lost.id == "p2",
		"preview sacrifice, empty slot and overload")
	check(reverse.after.name == "白骨蜘蛛" and reverse.after.batch == 1 and reverse.empty_slot == 0,
		"reverse preserves spider")
	check(not F.fuse(s, "s1", "s1").ok and not F.fuse(s, "s1", "missing").ok and s == original,
		"invalid identity is atomic")
	var id: String = F.fuse(s, "s1", "p2").product.id
	check(s.cards.size() == 1 and F.slot_of(s, id) == 0 and s.barracks[1].card_id == "" and
		not F.fuse(s, "s1", "p2").ok, "replace exactly once")
	s.materials = {"f": {"organ": "wolf_fang", "source": "wolf"},
		"w": {"organ": "bat_wing", "source": "bat"}, "x": {"organ": "web_silk", "source": "other"}}
	s.mana_cap = 18
	s.mana = 18
	id = F.fuse(s, id, "f").product.id
	id = F.fuse(s, id, "w").product.id
	var card := U.resolve_card(s.cards[id], s.mana_cap)
	check(card.load == 4 and card.interval_ticks == 210 and card.cost == 19 and card.over_mana_cap and
		card.speed > C.STATS.skeleton[3], "multi graft, cap and speed")
	check(not B.new(s).issue_summon(id, 1, 95).ok, "over-cap rejection")
	original = s.duplicate(true)
	check(not F.fuse(s, id, "x").ok and not F.detach(s, id, "bone_marrow").ok and
		not F.fuse(s, "x", id).ok and s == original, "duplicate, native and invalid base")
	s.mana = 0
	check(not F.detach(s, id, "web_silk").ok and s.cards[id].grafts.has("web_silk"), "insufficient funds")
	s.mana = 18
	var part := F.detach(s, id, "web_silk")
	check(part.ok and s.mana == 18 - C.REMOVE_COST and part.after.load == 3 and
		s.materials[part.id].source == "p2", "paid detach")
	s.cards.other = U.card("other", "spider")
	s.cards.other.grafts.wolf_fang = "wolf2"
	check(F.assign(s, 1, "other") and F.assign(s, 0, "") and F.set_main_lane(s, 1, 0), "reassign")
	original = s.duplicate(true)
	check(F.preview_fusion(s, id, "other").conflicts == ["wolf_fang"] and
		not F.fuse(s, id, "other").ok and s == original, "explicit conflict confirmation")
	var merged := F.fuse(s, id, "other", true)
	check(merged.ok and merged.after.load == 4 and merged.after.sources.wolf_fang == "wolf" and
		F.slot_of(s, merged.product.id) == -1 and s.barracks[1].card_id == "", "inherit into inventory")
	check(F.assign(s, 0, merged.product.id) and F.assign(s, 1, merged.product.id) and
		s.barracks[0].card_id == "", "one location only")
	s.phase = "battle"
	check(not F.assign(s, 0, "") and not F.set_main_lane(s, 1, 0) and
		not F.fuse(s, merged.product.id, "x").ok, "combat locks forge")


func _summons() -> void:
	var prep := F.initial_state()
	var id: String = F.fuse(prep, "s1", "p2").product.id
	prep.mana = 13
	var b := B.new(prep)
	b.paused = true
	check(b.issue_summon(id, 1, 95).ok and not b.issue_summon(id, 1, 220).ok,
		"vacant lane and exact funds")
	check(b.d.city.mana == 13 and b.d.reserved == 13 and b.step().is_empty() and b.d.tick == 0,
		"paused reservation")
	b.paused = false
	var events := b.step()
	check(count(events, "summon_start") == 1 and count(events, "summon_land") == 1 and
		b.d.report.auto_batches == 1 and b.d.lanes[1].count == 2 and b.d.lanes[0].count == 2,
		"same tick free and active, empty slot silent")
	check(b.d.city.mana == 0 and b.d.reserved == 0 and b.d.city.gold == prep.gold and
		b.d.city.barracks[0].next_tick == 150, "only active billed")
	advance(b, 149)
	check(b.d.report.auto_batches == 1, "no premature production")
	b.step()
	check(b.d.report.auto_batches == 2, "overloaded timer")
	b = quiet()
	b._produce("s1", 0, 730, "auto")
	b._update_lines()
	check(b.preview_summon("s1", 0, 220).channel_ticks == 0 and
		b.preview_summon("s1", 0, 560).channel_ticks == 40 and
		b.preview_summon("s1", 0, 561).channel_ticks == 80, "three ranges")
	check(not b.preview_summon("s1", 1, 221).ok and not b.preview_summon("s1", 0, 94).ok and
		not b.preview_summon("s1", 0, 800).ok and not b.preview_summon("bad", 0, 100).ok and
		not b.set_lane_hold_x(1, 225) and b.set_lane_hold_x(0, 650), "independent flag and control")
	b.issue_summon("p2", 0, 400)
	b.issue_summon("s1", 0, 600)
	advance(b, 40)
	check(b.d.reserved == 20 and count(b.step(), "summon_land") == 1, "mid channel")
	advance(b, 39)
	check(b.d.reserved == 10 and count(b.step(), "summon_land") == 1, "far channel")
	b.d.city.mana = b.d.city.mana_cap
	b.issue_summon("s1", 0, 650)
	b._batch(U.stats("bone_guard"), 0, 350, "enemy", 1)
	events = b.step()
	check(count(events, "summon_cancel") == 1 and b.d.orders.back().reason == "失去控制" and
		b.d.reserved == 0 and b.d.city.mana == b.d.city.mana_cap and b.d.lanes[0].control_x < 350,
		"enemy cuts ground, release once")
	check(count(b.step(), "summon_cancel") == 0, "no duplicate release")


func _transfers() -> void:
	var b := quiet()
	check(not b.preview_transfer(0, "third").ok, "empty transfer")
	for x in [300, 460, 540, 600, 100, 200, 700]:
		b._spawn(U.stats("skeleton"), 0, x, false, 0)
	var p := b.preview_transfer(0, "third")
	check(p.uids == [2, 3] and p.left == 5 and b.preview_transfer(0, "all").count == 7,
		"stable ties and floor")
	p = b.issue_transfer(0, "half")
	check(p.uids == [2, 3, 4] and p.left == 4 and b.d.lanes[0].count == 4 and b.d.lanes[1].count == 0,
		"distance to nearest connector edge, in transit excluded")
	check(b.preview_transfer(0, "all").uids.size() == 4 and not b.preview_transfer(0, "bad").ok,
		"no double dispatch")
	var u: Dictionary = b.d.units[1]
	var y: float = u.y
	u.ready_tick = 99
	b.set_lane_command(0, B.RETREAT)
	b.set_lane_command(1, B.HOLD)
	advance(b, 20)
	check(u.x == 460 and u.y > y and u.y < C.LANE_Y[1] and u.age == 20 and u.ready_tick == 99,
		"actual crossing ages without resetting cooldown")
	b.paused = true
	var h := b.state_hash()
	advance(b, 20)
	check(h == b.state_hash(), "frozen crossing")
	b.paused = false
	b.set_lane_command(1, B.RETREAT)
	var arrivals := 0
	for i in 120:
		arrivals += count(b.step(), "transfer_arrive")
	check(arrivals == 3 and u.lane == 1 and u.to_lane == -1 and u.x < 460 and
		b.d.city.barracks[0].lane == 0 and b.d.city.mana == C.START_MANA + 3, "latest command, no cost")
	b = quiet()
	u = b._spawn(U.resolve_card(b.d.city.cards.s1), 0, 455, false, 0)
	u.root_until = 5
	check(not b.issue_transfer(0, "all").ok, "immobilized excluded")
	u.root_until = 0
	check(b.issue_transfer(0, "third").count == 1, "minimum one")
	b._spawn(U.stats("wolf"), 0, 455, true, 0)
	var events := b.step()
	check(count(events, "hit") == 2 and u.hp < u.initial_max_hp and u.to_lane == 1, "self defense")
	b._casualties({u.uid: 999})
	check(count(b.events, "split_spawn") == 2 and b.d.units.size() == 3, "transit death")
	advance(b, 110)
	check(b.d.lanes[1].count == 0, "no replacements")

func _combat() -> void:
	var b := quiet()
	b._batch(U.stats("skeleton"), 0, 300, "auto", 8)
	b._batch(U.stats("armored"), 0, 301, "enemy", 1)
	var events := b.step()
	check(count(events, "hit") == C.FRONT_WIDTH + 1 and b.d.units[7].queue == 4,
		"four melee positions and queue")
	b._casualties({1: 999})
	advance(b, 2)
	check(b.d.units[3].queue == 0, "queue fills vacancy")
	b = quiet()
	var card := U.card("test", "skeleton")
	card.grafts = {"web_silk": "p2", "wolf_fang": "wolf"}
	var u := b._spawn(U.resolve_card(card), 0, 340, false, 0)
	var v := b._spawn(U.stats("armored"), 0, 340, true, 0)
	v.hp = 60
	events = b.step()
	check(count(events, "web_root") == 1 and v.root_until == C.ROOT and v.slow_until == C.ROOT + C.SLOW and
		v.hp == 60 - ceili(u.damage * C.FANG_DAMAGE), "first hit root, slow and low hp damage")
	advance(b, u.cooldown - 1)
	check(count(b.step(), "web_root") == 0, "web once")
	b = quiet()
	b._produce("s1", 0, 100, "auto")
	u = b.d.units[0]
	v = b.d.units[1]
	b.set_lane_command(0, B.RETREAT)
	advance(b, u.stable_ticks + C.TICK_HZ - 1)
	check(u.hp == u.initial_max_hp and u.stable_ticks_left == 0, "first decay boundary")
	b.step()
	check(u.current_max_hp == ceili(u.initial_max_hp * 0.9) and u.hp == u.current_max_hp,
		"decay clamps hp")
	u.hp = 1
	check(b.heal(u.uid, 999) == u.current_max_hp - 1 and u.hp < u.initial_max_hp, "healing ceiling")
	advance(b, 9 * C.TICK_HZ - 1)
	u.hp = 0
	events = b.step()
	check(count(events, "kill") == 1 and count(events, "despawn") == 1 and
		count(events, "split_spawn") == 2 and v.current_max_hp == 0, "death precedes decay")
	check(b.d.units.size() == 2 and b.d.units[0].age == 0 and b.d.units[0].is_summoned_minion and
		b.d.units[0].organs.is_empty(), "no immediate child action")
	for child in b.d.units:
		child.hp = 0
	events = b.step()
	check(count(events, "split_spawn") == 0 and b.d.units.is_empty() and b.d.report.kill_mana == 0,
		"no recursive split or kill credit")


func _tail() -> void:
	var b := B.new()
	b.d.wave.plan = b.d.wave.plan.slice(-3)
	b.d.city.barracks[0].next_tick = C.WINDOW
	b.d.city.barracks[1].next_tick = C.WINDOW
	var plan: Array = b.d.wave.plan
	var attacker := b._spawn(U.stats("skeleton"), 1, C.BARRACKS_X, false, 0)
	attacker.damage = 0
	advance(b, C.SUPPRESS_LIMIT + 5)
	check(plan[0].due_tick == plan[0].plan_tick + C.SUPPRESS_LIMIT and
		plan[1].due_tick == plan[1].plan_tick and plan[2].due_tick == plan[2].plan_tick + C.SUPPRESS_LIMIT,
		"pressure cap and other lane independent")
	check(plan[2].due_tick - plan[0].due_tick == plan[2].plan_tick - plan[0].plan_tick,
		"spacing preserved")
	b.set_lane_command(1, B.HOLD)
	b.d.tick = plan[1].due_tick
	advance(b, plan[0].due_tick - b.d.tick + 1)
	check(plan[0].actual_tick == plan[0].due_tick and plan[1].actual_tick == plan[1].plan_tick,
		"due batches dispatched once")
	b.d.units.clear()
	b.d.tick = C.WINDOW - 1
	b._produce("s1", 0, 700, "auto")
	b._update_lines()
	b.issue_summon("s1", 0, 600)
	b.step()
	check(b.d.result == "" and b.pending_count() == 1, "empty field cannot win")
	var mana: int = b.d.city.mana
	check(count(b.step(), "summon_cancel") == 1 and b.d.reserved == 0 and
		not b.issue_summon("s1", 0, 100).ok and b.set_lane_command(0, B.RETREAT),
		"window ends, pending cancelled, commands live")
	advance(b, plan[2].due_tick - b.d.tick)
	check(b.d.city.mana == mana and b.d.report.auto_batches == 1 and plan[2].actual_tick == -1,
		"tail without regen or production")
	b.step()
	check(plan[2].actual_tick == 70 * C.TICK_HZ and b.pending_count() == 0 and b.d.result == "",
		"last delayed batch must be defeated")
	b.d.camp_hp = 0
	b.step()
	check(b.d.result == "", "too late for breach")


func _settlement() -> void:
	var b := quiet()
	b.d.camp_hp = 1
	b.d.city.gate_hp = 1
	b.d.lanes[0].post_hp = 0
	b._produce("s1", 0, C.CAMP_X, "auto")
	b._batch(U.stats("wolf"), 1, C.GATE_X, "enemy", 1)
	b.step()
	check(b.d.result == B.DEFEAT and b.d.camp_hp == 0 and b.d.report.recycle.is_empty(),
		"simultaneous gate loss takes priority")
	for balance in [0, C.MANA_CAP - 2, C.MANA_CAP]:
		b = quiet()
		b.d.city.mana = balance
		for i in 8:
			b._produce("p2", 0, 500, "active")
		# Fixed half-health fixture even when the live card has odd maximum hp.
		b.d.units[0].initial_max_hp = 60
		b.d.units[0].hp = 30
		b.d.units[0].current_max_hp = 30
		b.issue_transfer(0, "half")
		b._spawn(U.stats("bone_thrall"), 0, 150, false, 0)
		b._batch(U.stats("wolf"), 1, 800, "enemy", 1)
		b.d.camp_hp = 0
		var events := b.step()
		var r: Dictionary = b.d.report.recycle
		check(b.d.result == B.VICTORY_BREACH and r.eligible == 8 and r.theoretical == 7.5 and
			r.cap_loss == 1.5 and r.received == mini(6, C.MANA_CAP - balance) and
			r.overflow == 6 - r.received, "reference hp and both caps")
		check(b.d.units.is_empty() and b.d.report.kills == 0 and b.d.report.withdrawn == 1 and
			b.d.report.cancelled_enemies == 3 and count(events, "wave_end") == 1 and
			count(events, "split_spawn") == 0, "withdraw without death")
		var copy := B.new()
		check(copy.restore(b.snapshot()), "end restored")
		copy.paused = false
		check(copy.step().is_empty() and copy.state_hash() == b.state_hash(), "recycle idempotent")
	b = quiet()
	b.d.city.mana = 0
	b._produce("s1", 0, 250, "auto")
	b._produce("s1", 0, 250, "auto")
	b.d.units.pop_back()
	b.d.camp_hp = 0
	b.step()
	check(b.d.report.recycle.theoretical == 1.5 and b.d.report.recycle.received == 1,
		"original batch denominator and floor once")


func _save() -> void:
	var b := B.new()
	advance(b, 180)
	var view := b.ui_state()
	view.city.mana = 0
	view.units.clear()
	check(b.d.city.mana > 0 and not b.d.units.is_empty(), "view isolation")
	check(b.issue_summon("p2", 0, 260).ok and b.issue_transfer(1, "half").ok, "pending replay setup")
	var slot := "test_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := Store.PREFIX + slot + ".save"
	var before := b.state_hash()
	check(not Store.save(b.snapshot(), "../bad") and Store.save(b.snapshot(), slot), "isolated snapshot")
	var saved := Store.load_run(slot)
	var copy := B.new()
	check(saved.ok and copy.restore(saved.snapshot) and copy.paused and copy.state_hash() == before,
		"lossless save, restore paused")
	copy.paused = false
	var identical := true
	for i in 120:
		if copy.step() != b.step() or copy.state_hash() != b.state_hash():
			identical = false
			break
	check(identical, "per-tick hash and event replay")
	check(Store.save(b.snapshot(), slot), "rotate valid")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	var recovered := Store.load_run(slot)
	check(recovered.ok and recovered.recovered and copy.restore(recovered.snapshot) and
		copy.state_hash() == before, "backup fallback")
	check(Store.save(b.snapshot(), slot) and Store.load_run(slot).ok, "replace corrupt preserving backup")
	var incompatible := var_to_bytes({"schema_version": 999, "snapshot": b.snapshot()})
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(Store._digest(incompatible))
	f.store_buffer(incompatible)
	f.close()
	check(Store.load_run(slot).reason == "incompatible" and not Store.save(b.snapshot(), slot),
		"preserve incompatible")
	for suffix in ["", ".bak", ".bad", ".tmp", ".incompatible.bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func _organs() -> void:
	var b := quiet()
	var card := U.card("test", "iron_guard")
	card.grafts = {"thorn_shell":"a", "venom_sac":"b", "leech_fang":"c", "bat_wing":"d",
		"giant_heart":"e"}
	var resolved := U.resolve_card(card)
	var raw := U.stats("iron_guard")
	check(resolved.speed == raw.speed * 1.25 and resolved.hp == 343 and
		resolved.stable_ticks == raw.stable_ticks + 160, "wing and heart")
	var archer := U.resolve_card(U.card("a","archer"))
	check(archer.cooldown == 20 and archer.reach == 190 and archer.stable_ticks > 0, "keen eye")
	var u := b._spawn(resolved, 0, 300, false, 0)
	u.current_max_hp = 100
	u.hp = 98
	var v := b._spawn(U.stats("armored"), 0, 300, true, 0)
	v.organs = ["thorn_shell"]
	var events := b.step()
	check(count(events,"thorn_reflect") == 2 and count(events,"leech_heal") == 1 and
		u.hp == 100 - 15 - 6 and v.hp == 185 - 24 - 4, "plate, nonrecursive thorns and leech cap")
	check(b.d.report.organ_amounts.leech_fang == 2 and b.d.report.organ_amounts.iron_plate == 5,
		"effective healing and mitigation")
	v.ready_tick = 200
	u.ready_tick = 10
	advance(b, 10)
	u.ready_tick = 200
	advance(b, 9)
	check(count(b.step(), "poison_tick") == 1 and v.poison_until == 70, "refresh preserves cadence")
	advance(b, 60)
	check(b.battle_summary().organ_triggers.venom_sac == 3 and v.hp == 185 - 48 - 4 - 21,
		"poison expires after three ticks")
	b = quiet()
	u = b._spawn(resolved, 0, 300, false, 0)
	b._spawn(U.stats("archer"), 0, 390, true, 0)
	check(count(b.step(), "thorn_reflect") == 0, "ranged immune to thorns")


func _objectives() -> void:
	for outcome in [B.DEFEAT_TIMEOUT, B.VICTORY_SIEGE, B.DEFEAT]:
		var b := B.new(F.initial_state(), B.Waves.fog_wave(4))
		b.d.wave.plan.clear()
		b.d.city.barracks.clear()
		b.d.tick = 1498
		b.step()
		check(b.d.result == "", "clearing siege enemies insufficient")
		if outcome != B.DEFEAT_TIMEOUT:
			b.d.lanes[0].post_hp = 0
			b.d.camp_hp = 1
			b._produce("s1", 0, C.CAMP_X, "active")
		if outcome == B.DEFEAT:
			b.d.city.gate_hp = 1
			b._batch(U.stats("wolf"), 1, C.GATE_X, "enemy", 1)
		b.step()
		check(b.d.result == outcome and b.d.tick == 1500, "deadline priority " + outcome)
		if outcome != B.VICTORY_SIEGE:
			check(b.d.report.recycle.is_empty(), "no defeat recycle")
	var hunt := B.new(F.initial_state(), B.Waves.fog_wave(5))
	hunt.d.city.barracks.clear()
	hunt.d.camp_hp = 0
	hunt.d.lanes[0].post_hp = 0
	hunt._suppress(0)
	advance(hunt, 240)
	check(hunt.d.result == "", "broken buildings do not skip monarch")
	hunt.step()
	var boss: Dictionary = hunt.d.units.back()
	check(boss.is_boss and boss.kind == "boss_monarch", "monarch punctual")
	hunt.d.units = [boss]
	boss.speed = 0
	boss.ready_tick = 999
	hunt._produce("s1", 0, boss.x, "auto")
	for u in hunt.d.units:
		u.ready_tick = 999
	advance(hunt, 79)
	check(count(hunt.step(), "boss_warning") == 1, "one second warning")
	advance(hunt, 19)
	check(count(hunt.step(), "boss_slam") == 1 and hunt.d.units[1].hp == 81 and
		hunt.d.units[2].hp == 81, "slam area")
	boss.hp = 0
	hunt.step()
	check(hunt.d.result == B.VICTORY_BOSS, "monarch dead")
	var b := quiet()
	b._produce("s1", 0, 400, "auto")
	b.issue_transfer(0,"half")
	b.d.units[1].engaged = true
	var p := b.preview_transfer(0,"all")
	check(not p.ok and p.lane_total == 2 and p.eligible_count == 0 and p.blocked_count == 2,
		"engaged and in transit")
	b.d.units[1].engaged = false
	p = b.preview_transfer(0,"all")
	check(p.ok and p.eligible_count == 1 and p.blocked_count == 1, "eligible denominator")
	b._batch(U.stats("wolf"), 0, C.GATE_X, "enemy", 1)
	b._batch(U.stats("armored"), 1, C.GATE_X, "enemy", 1)
	b.d.city.gate_hp = 19
	b.step()
	var r := b.battle_summary()
	check(r.first_gate_hit_tick == 0 and r.gate_damage_by_lane == [13,6] and
		r.gate_damage_by_kind == {"wolf":13,"armored":6}, "gate ledger excludes overkill")


func _initialize() -> void:
	_organs()
	_objectives()
	var b := B.new()
	b.set_lane_command(1, B.HOLD)
	var damage := 0
	for i in C.WINDOW:
		for event in b.step():
			if event.type == "gate_hit":
				check(event.kind == "wolf" and event.lane == 1, "lower wolf pressure only")
				damage += event.amount
		if b.d.result != "":
			break
	check(b.d.result == B.VICTORY_BREACH and damage == 0 and
		b.d.city.gate_hp == C.GATE_HP - damage, "split no rescue gate ledger")
	_forge()
	_summons()
	_transfers()
	_combat()
	_tail()
	_settlement()
	_save()
	print("ARMY_RULES checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
