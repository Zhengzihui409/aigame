extends SceneTree
## 移动亡灵城规则回归。第 t 步的事件由进入时 d.tick == t 的 step() 返回。
const Campaign = preload("res://army/sim/army_campaign.gd")
const City = preload("res://army/sim/army_city.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const U = preload("res://army/data/units.gd")
const C = preload("res://army/data/config.gd")
const Store = preload("res://army/sim/army_store.gd")

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func advance(b: Battle, tick: int) -> void:
	while b.d.tick < tick and not b.paused and b.d.result == "":
		b.step()


func batches(b: Battle, id: String, source := "auto") -> Array:
	return b.d.batches.filter(func(row): return row.source == source and row.card_id == id)


func recorded(b: Battle, type: String) -> bool:
	return b.d.inputs.back().type == type and b.events.back().type == type \
		and b.d.inputs.back().tick == b.d.tick and b.events.back().tick == b.d.tick


func _rescue() -> void:
	var run := Campaign.new()
	var archer := ""
	for wave in [1, 2]:
		run.start_battle()
		advance(run.battle, 2400)
		check(run.commit_battle_result() and run.d.phase == Campaign.REWARD, "reach reward %d" % wave)
		if wave == 1:
			archer = run.choose_unit("archer").card_id
		check(run.finish_reward(true), "next wave")
	run.start_battle()
	var b := run.battle
	b.set_lane_command(1, Battle.HOLD)
	advance(b, 602)
	var gold: int = b.d.city.gold
	var slots: Array = b.d.city.barracks
	var before := b.state_hash()
	check(b.ui_state().idle_cards == [archer] and b.preview_build(1, "barrack").cost == 20 and
		b.state_hash() == before, "idle reward card, pure quote")
	var built := b.confirm_build(1, "barrack")
	check(built.ok and recorded(b, "city_build") and b.state_hash() != before and
		b.d.city.gold == gold - 20 and slots.size() == 3 and slots[2] == {"instance_id":"barrack_2",
		"lane":0, "card_id":"", "pending_card_id":"", "next_tick":0}, "construct empty third barrack")
	var empty: Dictionary = b.ui_state().city.barracks[2]
	check(empty.progress == 0.0 and empty.interval_ticks == 0 and empty.card.is_empty(), "idle production")
	before = b.state_hash()
	var preview := b.preview_assign_barrack(2, archer, 1)
	check(not b.confirm_build(1, "mine").ok and preview.ok and preview.mode == "immediate" and
		preview.eta_ticks == 120 and preview.eta_sec == 6.0 and preview.due_tick == 722 and
		b.state_hash() == before, "one full cycle, rejects occupied plot")
	check(b.confirm_assign_barrack(2, archer, 1) == preview and recorded(b, "barrack_assign") and
		b.idle_cards().is_empty() and slots[2].lane == 1 and slots[2].next_tick == 722, "assign lower")
	check(slots[0].next_tick == 720 and slots[1].next_tick == 720 and
		b.ui_state().lanes[1].danger.level == 0, "initial clocks and safe lower")
	advance(b, 700)
	var v := b.ui_state()
	var danger: Dictionary = v.lanes[1].danger
	check(danger.level >= 1 and danger.closest_enemy_x <= C.MID_END and danger.enemy_count == 5 and
		batches(b, archer).is_empty(), "wolves warn before new batch")
	check(v.city.barracks[2].remaining_ticks == 22 and is_equal_approx(v.city.barracks[2].progress, 98.0/120),
		"actual progress")
	advance(b, 722)
	check(batches(b, archer).is_empty() and batches(b, "s1").back().tick == 720 and
		batches(b, "p2").back().tick == 720, "no instant batch, existing clocks continue")
	b.step()
	var rows := batches(b, archer)
	check(rows.size() == 1 and rows[0].tick == 722 and rows[0].lane == 1 and rows[0].x == C.GATE_X and
		rows[0].count == 2 and slots[2].next_tick == 842, "first pair departs lower gate exactly on time")
	advance(b, 2400)
	check(b.d.result.begins_with("VICTORY"), "rescue victory")
	before = b.state_hash()
	check(not b.preview_build(0,"mine").ok and not b.confirm_build(0,"mine").ok and
		not b.preview_upgrade("hall").ok and not b.confirm_upgrade("hall").ok and
		not b.preview_repair().ok and not b.confirm_repair().ok and not b.set_barrack_lane(2,0) and
		not b.preview_assign_barrack(0,archer).ok and not b.confirm_assign_barrack(0,archer).ok and
		b.state_hash() == before, "closed wave rejects edits")
	check(run.commit_battle_result() and not run.commit_battle_result(), "commit once")
	var s: Dictionary = run.d.city
	check(s.plots[1] == built.after.instance_id and s.buildings.barrack_2 == built.after and
		s.barracks[2].card_id == archer and s.barracks[2].lane == 1 and s.barracks[2].next_tick == 0 and
		s.gate_hp == b.d.city.gate_hp and s.gold == gold - 20 + s.income, "inherit third barrack and ledger")
	print("RESCUE W3 build=602 warning@700=",danger," first=",rows[0]," end=",b.d.tick,
		" gold=",gold," - 20 + ",s.income," = ",s.gold)


func _production() -> void:
	var run := Campaign.new()
	run.d.city.gold = 120
	run.d.city.cards.z = U.card("z","archer")
	run.d.city.cards.a = U.card("a","bat")
	run.d.city.cards.z.grafts.web_silk = "fixture"
	run.start_battle()
	var b := run.battle
	advance(b, 60)
	var slot: Dictionary = b.d.city.barracks[0]
	var before := b.state_hash()
	check(b.idle_cards() == ["a","z"] and b.preview_upgrade("barrack_0").cost == 14 and
		b.state_hash() == before, "sorted inventory and pure upgrade")
	check(b.confirm_upgrade("barrack_0").ok and recorded(b,"city_upgrade") and slot.next_tick == 120 and
		b.barrack_interval_ticks(0) == 106, "upgrade only changes next cycle")
	var view: Dictionary = b.ui_state().city.barracks[0]
	check(view.interval_ticks == 106 and is_equal_approx(view.interval_sec,5.3) and
		view.remaining_ticks == 60 and view.progress == 0.5, "ongoing progress preserved")
	advance(b,121)
	check(batches(b,"s1").back().tick == 120 and slot.next_tick == 226, "next cycle shortened")
	check(b.set_barrack_lane(0,1) and recorded(b,"barrack_lane") and slot.lane == 1 and
		b.d.units[0].lane == 0, "veterans stay on original lane")
	before = b.state_hash()
	check(not b.set_barrack_lane(-1,1) and not b.set_barrack_lane(0,2) and
		not b.confirm_assign_barrack(0,"p2").ok and not b.confirm_assign_barrack(0,"").ok and
		not b.confirm_assign_barrack(2,"z").ok and not b.confirm_assign_barrack(0,"z",2).ok and
		not b.confirm_assign_barrack(0,"bad").ok and b.state_hash() == before, "invalid edits are atomic")
	var p := b.confirm_assign_barrack(0,"z")
	check(p.ok and p.mode == "queued" and p.switch_tick == 226 and p.next_interval_ticks == 132 and
		recorded(b,"barrack_queue") and slot.next_tick == 226 and slot.card_id == "s1" and
		b.idle_cards() == ["a"], "reserve overloaded card")
	before = b.state_hash()
	view = b.ui_state().city.barracks[0]
	view.card.name = "changed"
	check(view.pending_card.id == "z" and not b.confirm_assign_barrack(1,"z").ok and
		not b.preview_summon("z",0,120).ok and b.state_hash() == before, "exclusive reservation and detached UI")
	check(b.confirm_assign_barrack(0,"").ok and recorded(b,"barrack_cancel") and slot.pending_card_id == "" and
		slot.card_id == "s1" and slot.next_tick == 226 and b.idle_cards() == ["a","z"], "cancel reservation only")
	check(b.confirm_assign_barrack(0,"z",1).ok, "queue again")
	advance(b,226)
	b.step()
	check(batches(b,"s1").back().tick == 226 and batches(b,"s1").back().lane == 1 and
		slot.card_id == "z" and slot.pending_card_id == "" and slot.next_tick == 358 and
		b.idle_cards() == ["a","s1"] and batches(b,"z").is_empty(), "finish old batch then switch")
	advance(b,359)
	check(batches(b,"z").size() == 1 and batches(b,"z")[0].tick == 358, "new card uses upgraded rate")
	check(b.confirm_assign_barrack(0,"a",0).ok, "pending at boundary")
	b.d.camp_hp = 0
	b.step()
	check(slot.pending_card_id == "a" and not b.confirm_assign_barrack(0,"").ok, "cannot cancel after victory")
	var restored := Campaign.new()
	check(restored.restore(run.snapshot()) and restored.commit_battle_result() and restored.finish_reward(true),
		"restore uncommitted win")
	var carried: Dictionary = restored.d.city.barracks[0]
	check(carried.card_id == "a" and carried.pending_card_id == "" and carried.next_tick == 0 and
		carried.lane == 0 and restored.d.city.buildings.barrack_0.level == 2, "pending settles across waves")
	restored.start_battle()
	restored.battle.step()
	check(batches(restored.battle,"a").front().tick == 0, "next wave ordinary opening batch")


func _window() -> void:
	var s := City.initial_state()
	s.gold = 100
	s.cards.a = U.card("a","archer")
	s.cards.z = U.card("z","bat")
	var b := Battle.new(s)
	advance(b,30)
	check(b.confirm_upgrade("barrack_0").ok and b.confirm_upgrade("barrack_0").ok and
		b.barrack_interval_ticks(0) == 94 and b.ui_state().city.barracks[0].progress == 0.25,
		"two upgrades retain original progress")
	var copy := Battle.new()
	check(copy.restore(b.snapshot()) and copy.ui_state().city.barracks[0].progress == 0.25,
		"mid-cycle upgrade persists")
	check(b.confirm_build(0,"barrack").ok and b.confirm_upgrade("barrack_2").ok and
		b.confirm_assign_barrack(2,"a").due_tick == 136, "first cycle uses actual barrack level")
	b.d.wave.time_limit_ticks = 136
	advance(b,130)
	check(b.confirm_assign_barrack(1,"z").ok, "reserve before close")
	advance(b,250)
	check(not b.ui_state().window_open and batches(b,"a").is_empty() and batches(b,"s1").size() == 2 and
		b.d.city.barracks[1].pending_card_id == "z", "no new batches or switch during cleanup")


func _resume() -> void:
	var run := Campaign.new()
	var s: Dictionary = run.d.city
	s.cards.z = U.card("z","archer")
	s.cards.z.grafts.web_silk = "fixture"
	s.cards.a = U.card("a","bat")
	run.start_battle()
	var b := run.battle
	advance(b,110)
	check(b.confirm_build(0,"barrack").ok and b.confirm_assign_barrack(2,"a",1).ok and
		b.confirm_assign_barrack(0,"z").ok and not b.confirm_upgrade("hall").ok, "construct, fill and reserve")
	var order := b.issue_summon("s1",0,240.0)
	check(order.ok and order.due_tick == 150 and order.cost == 10 and b.d.reserved == 10, "old summon in flight")
	var slot := "v06_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var copy := Campaign.new()
	var snap := run.snapshot()
	check(Store.save(snap, slot), "schema 2 save")
	var read := Store.load_run(slot)
	check(read.ok and copy.restore(read.snapshot) and copy.battle.paused and
		copy.battle.state_hash() == b.state_hash(), "restore paused with identical hash")
	DirAccess.remove_absolute(Store.PREFIX + slot + ".save")
	var clone := copy.battle
	check(clone.step().is_empty() and clone.d.tick == 110, "paused input preserved")
	clone.paused = false
	var same := true
	var builds := 0
	for i in range(110,271):
		var events := b.step()
		for e in events:
			if e.type == "city_build":
				builds += 1
		if clone.step() != events or clone.state_hash() != b.state_hash():
			same = false
			break
	check(same and builds == 1 and copy.d.city.gold == 0 and copy.d.city.barracks.size() == 3,
		"identical per-step replay, charged once")
	var landed := batches(clone,"s1","active")
	check(landed.size() == 1 and landed[0].tick == 150 and landed[0].cost == 10 and
		clone.d.orders[0].status == "landed" and clone.d.report.mana_spent == 10 and clone.d.reserved == 0 and
		U.resolve_card(copy.d.city.cards.z).cost == 13, "pre-switch order lands once at original price")
	check(batches(clone,"s1").size() == 2 and batches(clone,"s1").back().tick == 120 and
		batches(clone,"z").size() == 1 and batches(clone,"z").front().tick == 270 and
		batches(clone,"a").size() == 1 and batches(clone,"a").front().tick == 230, "no duplicate batches")
	print("RESTORE ticks=110..270 identical=",same," builds=",builds," order=",landed)
	for id in ["missing","s1","p2","z",123]:
		var bad := snap.duplicate(true)
		for city in [bad.city,bad.battle.battle.city]:
			city.barracks[1].pending_card_id = id
		check(not City.valid(bad.city) and not Battle.new().restore(bad.battle) and
			not Campaign.new().restore(bad), "reject invalid reservation " + str(id))
	var mismatch := snap.duplicate(true)
	mismatch.city.barracks[0].pending_card_id = ""
	check(not Campaign.new().restore(mismatch), "reject inconsistent campaign and battle")


func _legacy() -> void:
	var run := Campaign.new()
	var prep := run.snapshot()
	for slot in prep.city.barracks:
		slot.erase("pending_card_id")
	check(City.valid(prep.city) and run.restore(prep) and run.d.city.barracks[0].pending_card_id == "" and
		not prep.city.barracks[0].has("pending_card_id"), "prep schema 2 read without rewriting source")
	run.start_battle()
	advance(run.battle,70)
	var old := run.snapshot()
	for city in [old.city, old.battle.battle.city]:
		for slot in city.barracks:
			slot.erase("pending_card_id")
	var copy := Campaign.new()
	var single := Battle.new()
	check(copy.restore(old) and single.restore(old.battle) and copy.d.city.barracks[0].pending_card_id == "" and
		single.d.city.barracks[1].pending_card_id == "", "both legacy battle copies normalize")
	single.paused = false
	copy.battle.paused = false
	advance(single,121)
	advance(run.battle,121)
	advance(copy.battle,121)
	check(single.state_hash() == run.battle.state_hash() and single.state_hash() == copy.battle.state_hash(),
		"legacy clocks and hashes preserved")


func _economy() -> void:
	var run := Campaign.new()
	var s: Dictionary = run.d.city
	s.gold = 200
	s.gate_hp -= 47
	s.cards.s1.grafts.bat_wing = "fixture"
	City.confirm_build(s,2,"morgue")
	s.morgue.append({"id":"r","uid":1,"kind":"wolf","revive_kind":"wolf","pool":["wolf_fang"],"roll":0,"wave_index":1})
	check(run.preview_remains("r","revive").ok and Forge.preview_detach(s,"s1","bat_wing").ok,
		"valid prep ingredients")
	run.start_battle()
	var b := run.battle
	s = run.d.city
	var before := b.state_hash()
	check(not Forge.preview_fusion(s,"s1","p2").ok and not Forge.fuse(s,"s1","p2").ok and
		not Forge.preview_detach(s,"s1","bat_wing").ok and not Forge.detach(s,"s1","bat_wing").ok and
		not Forge.assign(s,0,"") and not Forge.set_main_lane(s,0,1) and
		not run.preview_remains("r","revive").ok and not run.confirm_remains("r","revive").ok and
		b.state_hash() == before, "combat locks workshop and morgue")
	check(b.preview_repair().cost == 3 and b.state_hash() == before and b.confirm_repair().repair == 47 and
		recorded(b,"city_repair") and s.gate_hp == C.GATE_HP and not b.confirm_repair().ok and s.gold == 189,
		"proportional repair once")
	advance(b,11)
	check(b.d.regen == 1000 and b.confirm_build(0,"altar").ok and s.regen_pct == 120 and
		s.mana_cap == 70 and b.d.regen == 1000, "altar starts now")
	b.step()
	check(b.d.regen == 1120 and b.confirm_upgrade("plot_0").ok and s.mana_cap == 80 and
		s.regen_pct == 140 and b.d.regen == 1120 and s.mana == C.START_MANA, "no backfill")
	b.step()
	check(b.d.regen == 1260, "upgraded regen immediate")
	check(b.confirm_build(1,"mine").ok and b.confirm_upgrade("plot_1").ok and b.confirm_upgrade("hall").ok and
		s.income == 39 and s.gold == 189 - 12 - 15 - 12 - 16 - 20, "income not granted early")
	var gold: int = s.gold
	b.d.camp_hp = 0
	b.step()
	check(run.commit_battle_result() and not run.commit_battle_result() and run.d.city.gold == gold + 39 and
		run.d.city.gate_hp == C.GATE_HP and not City.confirm_upgrade(run.d.city,"hall").ok, "income once at commit")


func _danger_and_clock() -> void:
	var b := Battle.new()
	b.step()
	b.d.units.clear()
	b._update_lines()
	var v := b.ui_state()
	check(v.lanes[0].danger == {"level":0,"closest_enemy_x":C.MAP_WIDTH,"enemy_count":0}, "empty lane")
	var enemy := b._spawn(U.stats("wolf"),1,C.DANGER_APPROACH_X,true,0)
	b._update_lines()
	check(b.ui_state().lanes[1].danger.level == 1, "outnumbered early warning")
	b._produce("s1",1,100,"auto")
	b._update_lines()
	check(b.ui_state().lanes[1].danger.level == 0, "early warning needs disadvantage")
	enemy.x = C.MID_END
	check(b.ui_state().lanes[1].danger.level == 1, "warning boundary")
	enemy.x = C.NEAR_END + 40
	check(b.ui_state().lanes[1].danger.level == 2, "critical boundary")
	b._building_hit(enemy,"gate")
	b.d.units.clear()
	b._update_lines()
	advance(b,61)
	v = b.ui_state()
	check(v.lanes[1].danger.level == 2 and v.lanes[0].danger.level == 0, "hit memory local through 60 steps")
	b.step()
	check(b.ui_state().lanes[1].danger.level == 0, "hit expires")
	for row in [[2,true,true,0],[1,true,false,20],[2,true,false,20],[1,false,false,80],[2,false,false,160],
			[0,false,false,80],[3,false,false,160]]:
		var speed := Battle.effective_speed(row[0],row[1],row[2])
		var sim := Battle.new()
		advance(sim,roundi(4.0 * speed / C.STEP))
		check(sim.d.tick == row[3], "four seconds at " + str(row))


func _review() -> void:
	var s := City.initial_state()
	City.confirm_upgrade(s,"barrack_0")
	var p := Forge.preview_fusion(s,"s1","p2")
	check(p.before.interval_ticks == 106 and p.after.interval_ticks == 132 and
		is_equal_approx(p.before.interval_sec,5.30) and is_equal_approx(p.after.interval_sec,6.60),
		"level two workshop timing")
	Forge.fuse(s,"s1","p2")
	var b := Battle.new(s)
	b.step()
	check(b.d.city.barracks[0].next_tick == p.after.interval_ticks, "preview matches dispatch")
	var run := Campaign.new()
	check(run.d.run_seed == 1214, "default seed")
	var last := 1214
	var valid := true
	for i in 32:
		var value := Campaign.pick_random_seed(last)
		if value <= 0 or value == last:
			valid = false
		last = value
	check(valid, "random new run excludes last seed")
	run.start(last)
	var retry := Campaign.new(last).snapshot()
	var original := run.snapshot()
	check(original.run_id != retry.run_id, "same-seed retry has distinct identity")
	original.erase("run_id")
	retry.erase("run_id")
	check(run.d.run_seed == last and original == retry, "same-seed retry")
	run.start()
	check(run.d.run_seed == 1214, "default start unchanged")


func _initialize() -> void:
	_rescue()
	_production()
	_window()
	_resume()
	_legacy()
	_economy()
	_danger_and_clock()
	_review()
	print("ARMY_V06 checks=",checks," failures=",failures)
	quit(int(failures > 0))
