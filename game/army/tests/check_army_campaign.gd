extends SceneTree
const Campaign = preload("res://army/sim/army_campaign.gd")
const City = preload("res://army/sim/army_city.gd")
const F = preload("res://army/sim/army_forge.gd")
const B = preload("res://army/sim/army_battle.gd")
const U = preload("res://army/data/units.gd")
const C = preload("res://army/data/config.gd")
const Store = preload("res://army/sim/army_store.gd")
var failures := 0
var checks := 0
var slot := "campaign_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func round_trip(c: Campaign) -> Campaign:
	var data := c.snapshot()
	var clone := Campaign.new()
	check(Store.save(data, slot), "save " + c.d.phase)
	var read := Store.load_run(slot)
	check(read.ok and clone.restore(read.snapshot), "restore " + c.d.phase)
	if c.battle:
		check(clone.battle.paused and c.battle.state_hash() == clone.battle.state_hash(), "restore paused")
		clone.battle.paused = false
	check(clone.snapshot() == data, "round trip " + c.d.phase)
	return clone


func route(a: bool) -> void:
	var tag := "A" if a else "B"
	var c := Campaign.new()
	var stored := ""
	var additions := []
	if a:
		check(City.confirm_build(c.d.city,0,"mine").ok, "mine")
	else:
		check(City.confirm_build(c.d.city,0,"altar").ok and City.confirm_build(c.d.city,1,"morgue").ok, "altar and morgue")
	for wave in range(1,6):
		var s: Dictionary = c.d.city
		if a:
			if wave == 2:
				check(City.confirm_build(s,1,"barrack").ok and F.assign(s,2,additions.pop_front()), "third slot")
				check(F.set_main_lane(s,2,1), "third lane")
			if wave >= 2:
				for id in additions:
					check(F.fuse(s,s.barracks[2].card_id,id).ok, "graft " + id)
				additions.clear()
				if wave == 3:
					check(City.confirm_upgrade(s,"barrack_2").ok, "third upgrade")
				if wave == 4:
					check(City.confirm_upgrade(s,"hall").ok, "income upgrade")
		else:
			if wave == 2:
				check(City.confirm_upgrade(s,"plot_0").ok, "altar upgrade")
			if wave == 3:
				var revived := c.confirm_remains(stored,"revive")
				check(revived.ok and F.assign(s,1,revived.card_id) and s.morgue.is_empty(), "delayed revival")
			if wave >= 4:
				check(City.confirm_upgrade(s,"barrack_0").ok, "top upgrade")
		c = round_trip(c)
		check(c.start_battle() and not c.start_battle() and not c.commit_battle_result(), "battle guards")
		var b := c.battle
		var summons := 0
		for tick in 3200:
			if b.d.result != "":
				break
			if not a and tick % 100 == 0 and b.issue_summon("s1", (summons % 2), 220).ok:
				summons += 1
			if tick == 1:
				var clone := round_trip(c)
				check(clone.battle.step() == b.step() and b.state_hash() == clone.battle.state_hash(), "replay")
			else:
				b.step()
		var r := b.battle_summary()
		var gold: int = c.d.city.gold
		var income: int = c.d.city.income
		check(c.commit_battle_result() and not c.commit_battle_result(), "settle exactly once")
		print("ROUTE ",tag," W",wave," ",r.result," ticks=",r.tick," kills=",r.kills," gate=",r.gate_hp,
			" gold=",c.d.city.gold," mana=",r.mana," spent=",r.mana_spent," recovered=",r.recycle.get("received",0),
			" drops=",c.d.reward.get("remains",[]).size())
		check(r.kills + r.cancelled_enemies + r.withdrawn == r.plan_total, "enemy ledger")
		check(r.result.begins_with("VICTORY") and (a or summons >= 2), "route " + tag + str(wave))
		if not r.result.begins_with("VICTORY"):
			return
		check(c.d.city.gold == gold + (income if wave < 5 else 0), "gold once")
		if wave == 5:
			break
		c = round_trip(c)
		check(not c.commit_battle_result() and not c.finish_reward(), "no double claim")
		var reward: Dictionary = c.d.reward
		var choices: Array = reward.choices
		check(choices.size() == 3 and choices[0] != choices[1] and choices[2] not in choices.slice(0,2), "unique choices")
		var pick: String = choices[0]
		if a and wave == 1:
			pick = "brute"
		elif a:
			var card := U.resolve_card(c.d.city.cards[c.d.city.barracks[2].card_id])
			for choice in choices:
				if U.DEFS[choice].native not in card.organs:
					pick = choice
					break
		var selected := c.choose_unit(pick)
		check(selected.ok and not c.choose_unit(pick).ok, "draft locked")
		if a:
			additions.append(selected.card_id)
		for item in reward.remains.duplicate():
			check({"uid":item.uid,"kind":item.kind} in r.defeated, "only actual kills")
			var action := "abandon"
			if wave == 1:
				action = "extract" if a else "store"
			var receipt := c.confirm_remains(item.id,action)
			check(receipt.ok and not c.confirm_remains(item.id,action).ok, "remains once")
			if action == "extract":
				additions.append(receipt.material_id)
			elif action == "store":
				stored = item.id
		c = round_trip(c)
		var prev: Dictionary = c.d.city.duplicate(true)
		prev.phase = "prep"
		check(c.finish_reward() and c.d.wave.wave_index == wave+1 and c.d.city == prev, "inheritance")
	var report: Dictionary = c.d.report
	check(c.d.phase == Campaign.CAMPAIGN_WIN and report.waves.size() == 5, "complete")
	if a:
		check(report.lineup[2].card.load >= 4, "heavily grafted")
	print("FINAL ",tag," ticks=",report.total_ticks," kills=",report.kills," organs=",report.organ_triggers)
	for row in report.lineup:
		print(tag," ",row.instance_id," ",row.card.name," ",row.card.organs)
	check(not round_trip(c).commit_battle_result(), "end locked")


func _economy() -> void:
	var s := City.initial_state()
	check(s.gold == 20 and s.gate_hp == 800 and s.mana == 35 and s.mana_cap == 60 and
		s.plots == ["","",""] and s.blueprints.is_empty() and s.unlocked_pool.units.size() == 7, "start")
	s.gate_hp = 753
	var before := s.duplicate(true)
	var fix := City.preview_repair(s)
	check(City.preview_build(s,0,"barrack").ok and City.preview_upgrade(s,"hall").ok and
		fix.cost == 3 and fix.gold_after == 17 and before == s, "pure preview")
	check(not City.confirm_build(s,3,"mine").ok and not City.confirm_build(s,-1,"mine").ok and
		not City.confirm_build(s,1,"hall").ok and not City.confirm_upgrade(s,"invalid").ok and s == before, "invalid")
	check(City.confirm_build(s,0,"barrack").ok and s.gold == 0, "last coin")
	before = s.duplicate(true)
	check(not City.confirm_repair(s).ok and not City.confirm_build(s,1,"mine").ok and
		not City.confirm_upgrade(s,"hall").ok and s == before, "no credit")
	s.gold = 300
	check(City.confirm_repair(s).ok and s.gate_hp == 800 and s.gold == 297 and
		not City.confirm_repair(s).ok, "repair once")
	check(City.confirm_build(s,1,"barrack").ok and not City.confirm_build(s,1,"mine").ok, "occupied")
	s.cards.b = U.card("b","bat")
	s.cards.g = U.card("g","iron_guard")
	check(F.assign(s,2,"b") and F.assign(s,3,"g") and F.set_main_lane(s,3,1), "fourth slot")
	check(City.confirm_upgrade(s,"barrack_3").ok and City.confirm_upgrade(s,"barrack_3").ok and
		s.barracks[3].lane == 1 and s.barracks[3].card_id == "g", "keep lane and card")
	before = s.duplicate(true)
	check(not City.confirm_upgrade(s,"barrack_3").ok and s == before, "max level")
	var b := B.new(s)
	check(b.issue_summon("g",0,120).ok and b.issue_summon("b",1,120).ok, "extra active")
	b.step()
	check(b.d.report.auto_batches == 4 and b.d.city.barracks[3].next_tick == 94 and
		b.d.city.barracks[2].next_tick == 120, "extra auto")
	check(City.confirm_build(s,2,"altar").ok and City.confirm_upgrade(s,"plot_2").ok and
		City.confirm_upgrade(s,"plot_2").ok and s.mana_cap == 90 and s.regen_pct == 165, "altar 3")
	b = B.new(s)
	for i in 26:
		b.step()
	check(b.d.city.mana == 36, "natural regen accelerated")
	b.d.city.mana = 90
	for i in 30:
		b.step()
	check(b.d.regen == 0 and b.d.city.mana == 90, "no regen buffer at cap")
	s = City.initial_state()
	var base := "s1"
	for organ in ["leech_fang","venom_sac","iron_plate"]:
		s.materials.m = {"source":"fixture","organ":organ}
		var p := F.fuse(s,base,"m")
		base = p.product.id
		check(p.after.cost == p.before.cost + 3 and p.after.interval_ticks == p.before.interval_ticks + 30,
			"progressive overload")
	for organ in ["leech_fang","venom_sac","iron_plate"]:
		check(F.detach(s,base,organ).ok, "paid removal")
	check(U.resolve_card(s.cards[base]).cost == 10 and s.mana == 23 and s.materials.size() == 3, "restored")


func _reward_edges() -> void:
	var c := Campaign.new(1218)
	check(City.confirm_build(c.d.city,0,"morgue").ok and F.set_main_lane(c.d.city,1,0), "setup")
	c.start_battle()
	var b := c.battle
	b._batch(U.stats("wolf"),1,C.GATE_X,"enemy",1)
	b.step()
	b._casualties({b.d.units[0].uid:999})
	b.d.camp_hp = 0
	b.step()
	var ended := round_trip(c)
	check(c.commit_battle_result() and ended.commit_battle_result() and ended.snapshot() == c.snapshot(),
		"end before claim saved")
	check(c.d.city.gate_hp == 787 and c.d.history[0].defeated.size() == 1 and
		c.d.reward.remains.size() == 1 and c.d.reward.remains[0].kind == "wolf", "actual kill only")
	var id: String = c.d.reward.remains[0].id
	check(not c.ui_state().reward.remains[0].has("roll"), "hide random result")
	check(c.confirm_remains(id,"extract") == ended.confirm_remains(id,"extract") and
		c.d.city.materials == ended.d.city.materials, "same locked organ")
	var mana: int = c.d.city.mana
	check(c.choose_unit("").ok and c.finish_reward() and c.d.city.mana == mana and
		c.d.city.gold == 28 and c.d.city.gate_hp == 787 and c.d.city.barracks[1].lane == 0, "worn gate persists")
	check(City.confirm_repair(c.d.city).ok and c.d.city.gold == 27 and c.d.city.gate_hp == 800, "repair after win")
	c.start(1218)
	City.confirm_build(c.d.city,0,"morgue")
	c.start_battle()
	for i in 2000:
		if c.battle.d.result != "":
			break
		c.battle.step()
	c.commit_battle_result()
	check(c.d.reward.remains.size() == 2, "two remains")
	var first: String = c.d.reward.remains[0].id
	var second: String = c.d.reward.remains[1].id
	check(c.confirm_remains(first,"store").ok and not c.confirm_remains(second,"store").ok, "morgue full")
	var copy := round_trip(c)
	check(copy.confirm_remains(second,"revive").ok and copy.d.city.cards.size() == 3, "immediate revive")
	c.d.city.mana = 0
	var before := c.snapshot()
	check(not c.confirm_remains(second,"extract").ok and not c.confirm_remains(second,"revive").ok and
		c.snapshot() == before, "poor player keeps remains")
	check(c.finish_reward(true) and c.d.city.gold == 32 and c.d.city.morgue.size() == 1 and
		c.confirm_remains(first,"abandon").ok and c.d.city.gold == 36, "skip and later abandon")
	check(B.Waves.fog_wave(5,1214).boss_lane == 0 and B.Waves.fog_wave(5,1215).boss_lane == 1,
		"scouted lane from independent stream")
	var sample := Campaign.new()
	var draft := sample._lock_reward([])
	var other := sample._lock_reward([{"kind":"wolf","uid":1}])
	check(draft.choices == other.choices and draft.remains.is_empty() and
		"skeleton" not in draft.choices and "spider" not in draft.choices, "draft stream independence")


func _special() -> void:
	for win in [false,true]:
		var c := Campaign.new()
		c.d.wave_index = 4
		c.d.wave = B.Waves.fog_wave(4)
		for i in 3:
			c.d.history.append(B.new().battle_summary())
		c.start_battle()
		var b := c.battle
		b.d.tick = 1499
		b.d.wave.plan.clear()
		b.d.camp_hp = 1
		if win:
			b.d.lanes[0].post_hp = 0
			b._produce("s1",0,C.CAMP_X,"auto")
		b.step()
		check(c.commit_battle_result() and c.d.history.back().result == (B.VICTORY_SIEGE if win else B.DEFEAT_TIMEOUT),
			"deadline campaign")
		if not win:
			check(c.d.phase == Campaign.CAMPAIGN_LOSS and c.d.city.gold == 20 and
				c.d.reward.is_empty() and c.d.report.waves.size() == 4, "loss no income")
			continue
		c.finish_reward(true)
		c.start_battle()
		c.battle.d.camp_hp = 0
		c.battle.d.lanes[0].post_hp = 0
		c.battle.step()
		check(not c.commit_battle_result() and c.d.phase == Campaign.BATTLE, "boss required")
		c.battle.d.city.gate_hp = 0
		c.battle.step()
		check(c.commit_battle_result() and c.d.phase == Campaign.CAMPAIGN_LOSS, "loss final wave")


func _storage() -> void:
	var c := Campaign.new()
	var data := c.snapshot()
	data.city.gold = -1
	check(not c.restore(data) and not Store.save(data,slot), "reject negative resources")
	var path := Store.PREFIX + slot + ".save"
	var old := var_to_bytes({"schema_version":1,"snapshot":B.new().snapshot()})
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_buffer(Store._digest(old))
	f.store_buffer(old)
	f.close()
	var original := FileAccess.get_file_as_bytes(path)
	check(Store.load_run(slot).reason == "incompatible" and not Store.save(c.snapshot(),slot) and
		FileAccess.get_file_as_bytes(path) == original and FileAccess.get_file_as_bytes(path+".incompatible.bak") == original,
		"v1 protected and backed up")


func _initialize() -> void:
	_economy()
	_reward_edges()
	_special()
	route(true)
	route(false)
	_storage()
	for suffix in ["",".tmp",".bak",".bad",".incompatible.bak"]:
		var path: String = Store.PREFIX + slot + ".save" + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("ARMY_CAMPAIGN checks=",checks," failures=",failures)
	quit(int(failures > 0))
