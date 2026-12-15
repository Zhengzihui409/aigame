extends SceneTree
## 军团 V0.9。短场景隔离触发边界，末尾用两条真实远征检查整局衔接。
const Campaign = preload("res://army/sim/army_campaign.gd")
const City = preload("res://army/sim/army_city.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Profile = preload("res://army/sim/army_profile.gd")
const Store = preload("res://army/sim/army_store.gd")
const Rogue = preload("res://army/sim/army_roguelike.gd")
const V09 = preload("res://army/tests/v09_fixture.gd")
const Legacy = preload("res://army/tests/v08_fixture.gd")
const R = preload("res://army/data/relics.gd")
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const Waves = preload("res://army/data/waves.gd")
const Chapters = preload("res://army/data/chapters.gd")
const FOG := "fog_valley"
var slot := "v09_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0
var resumes := 0
var routes := 0


class TestLog extends Logger:
	var problems := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		problems += 1


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _resume(c: Campaign) -> Campaign:
	var snap := c.snapshot()
	var result := Campaign.new()
	check(Store.save(snap, slot), "write " + c.d.phase)
	var read := Store.load_run(slot)
	check(read.ok and result.restore(read.snapshot), "read " + c.d.phase)
	if result.battle:
		check(result.battle.paused and c.battle.state_hash() == result.battle.state_hash(), "same simulation step")
		result.battle.paused = c.battle.paused
	check(var_to_bytes(snap) == var_to_bytes(result.snapshot()), "binary identity " + c.d.phase)
	resumes += 1
	return result


func _new(lord := "warden") -> Campaign:
	return V09.campaign(1214, lord)


func _unit(b: Battle, kind: String, lane: int, x: float, enemy := false, graft := "") -> Dictionary:
	var card := Units.card("fixture", kind)
	if graft != "":
		card.grafts[graft] = "fixture"
	var stats := Units.stats(kind) if enemy else Units.resolve_card(card)
	b._batch(stats, lane, x, "enemy" if enemy else "auto", 1)
	var u: Dictionary = b.d.units.back()
	u.y = C.LANE_Y[lane]
	return u


func _event(b: Battle, type: String) -> Dictionary:
	for event in b.events:
		if event.type == type:
			return event
	return {}


func _organs() -> void:
	var necro := Units.resolve_card(Units.card("n","necromancer"))
	var wraith := Units.resolve_card(Units.card("w","wraith"))
	check([necro.batch,necro.capacity,necro.hp,necro.damage,necro.cooldown,necro.speed,necro.reach,necro.stable_ticks] ==
		[1,2,78,18,24,36.0,175.0,680] and necro.organs == ["soul_siphon"], "necromancer definition")
	check([wraith.batch,wraith.capacity,wraith.hp,wraith.damage,wraith.cooldown,wraith.speed,wraith.reach,wraith.stable_ticks] ==
		[2,1,54,15,16,92.0,38.0,520] and wraith.organs == ["frost_touch"], "wraith definition")
	for side in [false,true]:
		var b := Battle.new()
		var mage := _unit(b, "enemy_mage" if side else "necromancer", 0, 300, side)
		var ally := _unit(b, "armored" if side else "skeleton", 0, 460, side)
		ally.current_max_hp = 60
		ally.hp = 30
		var other := _unit(b, "armored" if side else "skeleton", 0, 310, side)
		other.hp = other.current_max_hp - 5
		_unit(b, "wolf", 1, 300, side).hp = 1
		_unit(b, "wolf", 0, 461, side).hp = 1
		var foe := _unit(b, "skeleton" if side else "armored", 0, 430, not side)
		for i in 2:
			b._strike(mage, foe, {})
		check(ally.hp == 30 and mage.siphon_hits == 2, "siphon waits")
		b._strike(mage, foe, {})
		var gain := 14 if side else 18
		var event := _event(b, "siphon_heal")
		check(ally.hp == 30 + gain and event.uid == mage.uid and event.target == ally.uid and
			event.amount == gain and other.hp == other.current_max_hp - 5, "lowest in lane and radius")
		check(b.d.report.organ_triggers.get("soul_siphon", 0) == int(not side) and
			b.d.report.organ_amounts.get("soul_siphon", 0) == (0 if side else 18), "friendly heal credit")
		other.hp = other.current_max_hp
		ally.hp = 58
		for i in 3:
			b._strike(mage, foe, {})
		check(ally.hp == 60 and ally.current_max_hp == 60 and mage.siphon_hits == 0, "decayed ceiling")
		b = Battle.new()
		var w := _unit(b, "enemy_wraith" if side else "wraith", 0, 350, side)
		foe = _unit(b, "skeleton" if side else "armored", 0, 370, not side)
		b._strike(w, foe, {})
		b._strike(foe, w, {})
		check(foe.frost_until == 50 and _event(b, "frost_apply").target == foe.uid and
			foe.ready_tick == ceili(foe.cooldown * 1.2), "frost duration and attack interval")
		foe.x = 520
		b._combat()
		check(is_equal_approx(absf(foe.x - 520), foe.speed * C.STEP * 0.65), "frost movement")
		b.d.tick = 50
		var before: float = foe.x
		b._combat()
		check(is_equal_approx(absf(foe.x - before), foe.speed * C.STEP) and b._cooldown(foe) == foe.cooldown and
			b.d.report.organ_triggers.get("frost_touch",0) == int(not side), "frost expires, player credit")
	check(Units.REMAINS.enemy_mage == ["necromancer",["soul_siphon","volatile_core"]] and
		Units.REMAINS.enemy_wraith == ["wraith",["frost_touch","volatile_core"]], "revival and extraction")
	var actual := Battle.new()
	var caster := _unit(actual, "necromancer", 0, 300)
	var wounded := _unit(actual, "skeleton", 0, 160)
	wounded.hp = 61
	_unit(actual, "enemy_brute", 0, 450, true)
	for i in 48:
		actual.step()
	check(caster.siphon_hits == 2 and wounded.hp == 61, "fixed step 48 before third attack")
	actual.step()
	check(wounded.hp == 79 and _event(actual,"siphon_heal").amount == 18, "actual third attack at tick 48")
	var blast := Battle.new()
	var prior := _unit(blast, "bone_guard", 0, 330, true)
	prior.hp = 42
	var bomb := _unit(blast, "wraith", 0, 400, false, "volatile_core")
	var near := _unit(blast, "armored", 0, 401, true)
	var far := _unit(blast, "bone_guard", 0, 471, true)
	blast._casualties({bomb.uid:54})
	var boom := _event(blast, "volatile_blast")
	check(boom.targets == [prior.uid, near.uid] and boom.radius == 70 and boom.amount == 42 and
		near.hp == 143 and far.hp == 65 and blast.d.report.kills == 1 and
		blast.d.report.organ_amounts.volatile_core == 84 and blast.d.report.organ_triggers.volatile_core == 1,
		"combat death blast before enemy retirement")
	for recycle in [true,false]:
		blast = Battle.new()
		bomb = _unit(blast, "wraith", 0, 400, false, "volatile_core")
		near = _unit(blast, "bone_guard", 0, 410, true)
		if recycle:
			blast._finish(Battle.VICTORY_BREACH)
		else:
			bomb.stable_ticks_left = 0
			bomb.age = bomb.stable_ticks + 10 * C.TICK_HZ - 1
			blast._casualties({})
		check(_event(blast, "volatile_blast").is_empty() and near.hp == 65 and
			not _event(blast, "recycle" if recycle else "despawn").is_empty(), "quiet non-combat exit")
	print("ORGANS siphon=18/14 cap=60 frost=50 blast=42x2")


func _waves() -> void:
	var templates := {}
	for id in Chapters.FOG_NODES:
		var encountered := {}
		var hashes := {}
		for seed_value in range(1,33):
			var prior := ""
			for index in [1,2]:
				var wave := Waves.chapter_wave(FOG, id, index, seed_value, 9)
				var copy := Waves.chapter_wave(FOG, id, index, seed_value, 9)
				check(hash(wave) == hash(copy) and wave == copy and wave.enemy_seed ==
					Chapters.wave_seed(seed_value, id, index, "enemy"), "seeded plan " + id)
				check(wave.template_id != prior and wave.template_name == Waves.TEMPLATES[wave.template_id].name,
					"no repeated local template")
				prior = wave.template_id
				templates[prior] = true
				if index == 1:
					hashes[hash(wave.plan)] = true
					encountered[prior] = true
				var points := 0
				var count := 0
				var boss := 0
				var last := [-1,-1]
				var valid := true
				for row in wave.plan:
					if row.kind == "boss_monarch":
						boss += row.count
						valid = valid and row.lane == wave.boss_lane and row.plan_tick == 240
					else:
						valid = valid and row.kind in Waves.THEMES[id].weights
					valid = valid and row.plan_tick > last[row.lane] and row.count > 0 and row.plan_tick < wave.time_limit_ticks
					last[row.lane] = row.plan_tick
					points += row.count * Waves.THREAT[row.kind]
					count += row.count
				check(valid and last.min() >= 0 and points == wave.threat_spent and points <= wave.threat_budget and
					count == wave.enemy_count and boss == int(id == "n3" and index == 2) and
					(wave.wave_type == "timed_siege") == (id == "n2a" and index == 2), "lanes and budget " + id)
		check(hashes.size() > 10 and encountered.size() >= 2, "real variation " + id)
	check(templates.size() == 4, "all tactics")
	var c := _new()
	var w: Dictionary = c.d.wave.duplicate(true)
	var off := V09.campaign(1214,"warden",false)
	check(off.d.wave == w and c._lock_reward([]) == off._lock_reward([]), "independent reward and enemy streams")
	check(c.confirm_fusion("s1","p2").ok and c.d.wave == w and c.start_battle() and c.battle.d.wave == w, "no counterdraft")
	c = _resume(c)
	var b := c.battle
	b.d.city.gate_hp = 50000
	for lane in 2:
		b.set_lane_command(lane, Battle.RETREAT)
	for i in w.time_limit_ticks:
		b.step()
	for row in b.d.wave.plan:
		var matches: Array = b.d.batches.filter(func(item): return item.plan_id == row.id)
		check(matches.size() == 1 and matches[0].tick == row.plan_tick and matches[0].lane == row.lane and
			matches[0].count == row.count and matches[0].kind == row.kind, "actual batch equals scout")
	print("WAVES 32 seeds x 12 stages ", templates.keys(), " seed=1214 hash=",hash(w.plan))


func _win(c: Campaign) -> void:
	if c.d.phase == Campaign.PREP:
		check(c.start_battle(), "deploy")
	c.battle.d.camp_hp = 0
	c.battle.step()
	check(c.commit_battle_result() and not c.commit_battle_result(), "breach settled once")


func _map(c: Campaign) -> void:
	for i in 2:
		_win(c)
		check(c.finish_reward(true), "reward to map")
	check(c.d.phase == Campaign.MAP, "first fork")


func _lords() -> void:
	var c := _new()
	var city: Dictionary = c.d.city
	city.gate_hp = 550
	check(City.preview_repair(city).repair == 125 and City.confirm_repair(city).cost == 6 and city.gate_hp == 675,
		"warden repair")
	_map(c)
	check(c.preview_node("n1a").migration.repair == 50 and c.choose_node("n1a").ok and c.d.city.gate_hp == 725,
		"warden migration 40%")
	_resume(c)
	c = _new("stitcher")
	city = c.d.city
	var graft := c.confirm_fusion("s1","p2")
	check(city.gold == 16 and graft.after.interval_ticks == 150 and graft.after.cost == 12 and
		Forge.preview_detach(city, graft.product.id,"web_silk").cost == 3, "stitcher cost")
	check(c.start_battle() and c.battle.issue_summon(graft.product.id,1,120).cost == 12, "cost on actual order")
	_resume(c)
	c = _new("harbinger")
	city = c.d.city
	city.gold = 100
	check(city.mana_cap == 75 and city.regen_pct == 115 and city.income == 14 and
		City.confirm_upgrade(city,"hall").after.income == 22 and City.confirm_upgrade(city,"hall").after.income == 32,
		"harbinger levels")
	c.start_battle()
	for i in 35:
		c.battle.step()
	check(c.d.city.mana == 35, "no early regen")
	c.battle.step()
	check(c.d.city.mana == 36, "15% faster regen")
	_resume(c)
	var p := Profile.new()
	check(not p.select_lord("stitcher") and p.d.unlocked_lords == ["warden"], "default lord")
	for graft_id in ["web_silk","web_silk","keen_eye"]:
		var card := Units.card("id" + str(p.d.stats.total_creations), "skeleton")
		card.grafts[graft_id] = "fixture"
		p.record_creation(Units.resolve_card(card), "r", 1, 1)
		check(p.select_lord("stitcher") == (graft_id == "keen_eye"), "unique creation unlock")
	var clone := Profile.new()
	check(p.save(slot) and clone.load_profile(slot).ok and clone.d.selected_lord == "stitcher" and
		not clone.select_lord("harbinger"), "persist lord selection")
	var atlas := p.codex_summary()
	check(atlas.units.size() == 9 and atlas.organs.size() == 13 and atlas.enemies.size() == 13, "codex 35")
	print("LORDS repair=125 migration=50/125 stitcher=16/3/12 harbinger=75/115/14,22,32")


func _owned(ids: Array, lord := "warden") -> Campaign:
	var c := _new(lord)
	c.d.roguelike.relics.append_array(ids)
	return c


func _drum() -> void:
	var c := _owned(["empty_coffin_drum"])
	check(c.preview_opening().advance_ticks == 0, "two camps no drum")
	Forge.assign(c.d.city,1,"")
	check(c.preview_opening().advance_ticks == 0, "native only no drum")
	c.d.city.cards.s1 = Units.card("s1","necromancer")
	c.d.city.cards.s1.grafts.web_silk = "fixture"
	check(c.preview_opening().advance_ticks == 40 and Rogue.drum_advance(25,40) == 5 and
		Rogue.drum_advance(15,40) == 0 and Rogue.drum_advance(40,40) == 0, "second batch clamp")
	c.start_battle()
	c.battle.step()
	c = _resume(c)
	for i in 360:
		c.battle.step()
	var times := []
	for batch in c.battle.d.batches:
		if batch.source == "auto":
			times.append(batch.tick)
	check(times == [0,80,240,360], "drum moves only second")
	print("DRUM ", times)


func _discounts() -> void:
	for lord in ["warden","stitcher"]:
		var c := _owned(["stitch_needle"], lord)
		var s: Dictionary = c.d.city
		s.cards.s1.grafts = {"web_silk":"fixture","keen_eye":"fixture"}
		var cost := 2 if lord == "warden" else 1
		s.mana = cost - 1
		check(not Forge.detach(s,"s1","web_silk").ok and not Forge.detach(s,"s1","bone_marrow").ok and
			c.d.roguelike.prep_used.is_empty(), "no needle on failed action")
		s.mana = 20
		check(Forge.preview_detach(s,"s1","web_silk").cost == cost and c.d.roguelike.prep_used.is_empty() and
			Forge.detach(s,"s1","web_silk").ok and s.mana == 20 - cost, "needle first")
		c = _resume(c)
		check(Forge.preview_detach(c.d.city,"s1","keen_eye").cost == cost + 2, "needle consumed once")
		_win(c)
		c.finish_reward(true)
		check(Forge.detach(c.d.city,"s1","keen_eye").cost == cost, "needle refreshed")
	var c := _owned(["blank_deed"])
	var s: Dictionary = c.d.city
	s.gold = 100
	City.confirm_build(s,0,"mine")
	check(City.preview_upgrade(s,"plot_0").cost == 16, "no earlier opening")
	c.start_battle()
	check(c.battle.confirm_build(1,"altar").ok and c.battle.confirm_build(2,"barrack").ok, "fill during battle")
	_win(c)
	c.finish_reward(true)
	s = c.d.city
	s.gold = 13
	check(not City.confirm_upgrade(s,"plot_0").ok and c.d.roguelike.prep_used.is_empty(), "no money no use")
	s.gold = 60
	check(City.preview_upgrade(s,"hall").cost == 20 and City.preview_upgrade(s,"barrack_0").cost == 14 and
		City.preview_upgrade(s,"plot_0").cost == 14 and City.confirm_upgrade(s,"plot_0").ok and s.gold == 46 and
		City.preview_upgrade(s,"plot_1").cost == 15, "deed opening vacant only, first ordinary upgrade")
	_win(c)
	c.finish_reward(true)
	c.choose_node("n1a")
	check(City.preview_upgrade(c.d.city,"plot_1").cost == 15, "full at last opening")
	c = _owned(["vigil_candle"])
	c.d.city.gold = 100
	City.confirm_build(c.d.city,0,"morgue")
	City.confirm_upgrade(c.d.city,"plot_0")
	c.start_battle()
	for i in 2:
		var dead := _unit(c.battle,"wolf",1,700,true)
		c.battle._casualties({dead.uid:999})
	_win(c)
	var id: String = c.d.reward.remains[0].id
	var second: String = c.d.reward.remains[1].id
	check(c.preview_remains(id,"revive").cost == 18 and c.confirm_remains(id,"store").ok and
		c.confirm_remains(second,"store").ok and c.d.city.morgue.front().stored_wave == 1, "store markers")
	c.finish_reward(true)
	check(c.preview_remains(id,"revive").cost == 18, "no immediate candle")
	_win(c)
	c.finish_reward(true)
	c.choose_node("n1b")
	c = _resume(c)
	c.d.city.mana = 14
	check(not c.confirm_remains(id,"revive").ok and c.d.roguelike.prep_used.is_empty(), "cannot spend when short")
	c.d.city.mana = 35
	check(c.preview_remains(id,"extract").cost == 8 and c.preview_remains(id,"revive").cost == 15 and
		c.confirm_remains(id,"revive").ok and c.d.city.mana == 20 and c.preview_remains(second,"revive").cost == 18,
		"old corpse first revival only")
	print("DISCOUNTS detach=2,1 deed=16->14 candle=18->15")


func _tactics() -> void:
	var c := _owned(["soul_bell","lantern_path"])
	c.start_battle()
	var b := c.battle
	check(not b.issue_transfer(0,"all").ok and b.d.roguelike.battle_used.is_empty(), "empty transfer")
	var u := _unit(b,"skeleton",0,500)
	u.speed = 35.0
	var uid: int = u.uid
	check(b.preview_transfer(0,"all").eta_sec == 4.0 and b.issue_transfer(0,"all").uids == [uid],
		"bell ETA 210/52.5")
	check(not b.issue_summon("s1",1,640).ok and b.issue_summon("s1",1,115).channel_ticks == 0,
		"illegal or instant does not use lamp")
	b.d.lanes[0].control_x = 650
	b.d.lanes[1].control_x = 650
	check(b.preview_summon("s1",0,620).channel_ticks == 80 and b.preview_summon("s1",1,620).channel_ticks == 60,
		"lamp preview")
	var order := b.issue_summon("s1",1,620)
	check(order.channel_ticks == 60 and order.base_channel_ticks == 80 and b.d.reserved == 20 and
		b.preview_summon("s1",1,620).channel_ticks == 80, "reserved once")
	c = _resume(c)
	b = c.battle
	b.d.lanes[1].control_x = 220
	b.step()
	b.d.lanes[1].control_x = 650
	check(b.d.orders.back().status == "cancelled" and b.d.reserved == 0 and b.d.city.mana == 25 and
		b.preview_summon("s1",1,620).channel_ticks == 80, "refund does not refresh lamp")
	for i in 78:
		b.step()
	u = b.d.units[0]
	check(u.uid == uid and u.to_lane == 1, "still crossing at 79")
	b.step()
	check(u.to_lane == -1 and u.lane == 1 and u.y == C.LANE_Y[1], "arrive at 80")
	var second := b.issue_transfer(1,"third")
	check(second.uids == [uid] and not second.soul_bell and second.eta_sec == 6.0, "return at base speed")
	b.step()
	check(u.y == C.LANE_Y[1] - 1.75, "second transfer unaffected")
	print("TACTICS bridge=80/120 lamp=80->60, refunded and consumed")


func _offer(id: String) -> Campaign:
	var c := _new()
	if id != "fog_lantern":
		Forge.set_main_lane(c.d.city, 1, 0)
	_map(c)
	var s: Dictionary = c.d.city
	s.gold = 0
	match id:
		"gatekeeper_bet": s.gold = 40
		"mine_iou": s.gold = 3
		"blind_bonesmith":
			s.materials = {"m3":{"organ":"web_silk","source":"fixture"},
				"m4":{"organ":"keen_eye","source":"fixture"},"m5":{"organ":"giant_heart","source":"elite"}}
			s.next_id = 6
	c.choose_node("n1a")
	check(c.extra_choice().get("event_id") == id and c.d.roguelike.seen_events == [id], "locked event " + id)
	return _resume(c)


func _events() -> void:
	var c := _offer("fog_lantern")
	var before := c.snapshot()
	check(c.preview_event("lower").lane == 1 and not c.preview_event("bet").ok and c.snapshot() == before,
		"pure event preview")
	check(c.resolve_event("upper").ok and not c.resolve_event("lower").ok and c.preview_opening().lineup[1].speed == 0.75,
		"choose once")
	c.start_battle()
	var b := c.battle
	b.issue_summon("s1",0,100)
	b.step()
	var bright: Dictionary = b.d.units[2]
	var dark: Dictionary = b.d.units[4]
	check(is_equal_approx(bright.x, C.GATE_X + bright.speed * C.STEP * 1.5) and
		is_equal_approx(dark.x, C.GATE_X + dark.speed * C.STEP * 0.75) and
		bright.fog_until == 120 and not b.d.units[0].has("fog_until"), "light dark and active")
	var enemy := _unit(b,"wolf",1,dark.x+10,true)
	b.step()
	check(not dark.has("fog_until") and enemy.hp < 68, "first engagement ends light")
	check(b.issue_transfer(0,"all").ok and not bright.has("fog_until"), "dispatch ends light")
	c = _offer("fog_lantern")
	c.resolve_event("lower")
	Forge.set_main_lane(c.d.city,0,1)
	check(c.preview_opening().lineup[0].speed == 1.5, "reassign after choosing a lane")
	c.start_battle()
	b = c.battle
	for i in 121:
		b.step()
	check(not b.d.units.any(func(u): return u.has("fog_until")), "expires by tick 120, second batch unaffected")
	c = _offer("blind_bonesmith")
	var choice := c.extra_choice()
	check(not choice.has("hidden") and not c.ui_state().city.roguelike.choice.has("hidden") and
		choice.targets.keys() == ["m3","m4"] and "web_silk" not in choice.targets.m3.candidates and
		"giant_heart" not in choice.targets.m3.candidates and choice.targets.m3.candidates.size() >= 2,
		"ordinary loose organs, no result leak")
	var expected: String = c.d.roguelike.choice.hidden.m3
	var corrupt := c.snapshot()
	corrupt.roguelike.choice.hidden.m3 = "web_silk"
	corrupt.city.roguelike.choice.hidden.m3 = "web_silk"
	check(not c.restore(corrupt) and c.d.roguelike.choice.hidden.m3 == expected, "reject invalid result without replacing run")
	c = _resume(c)
	var mana: int = c.d.city.mana
	c.d.city.mana = 1
	check(not c.resolve_event("trade","m3").ok and c.extra_choice() == choice, "recheck mana")
	c.d.city.mana = mana
	check(not c.resolve_event("trade","m5").ok and c.preview_event("trade","m3").mana_cost == 2 and
		not c.preview_event("trade","m3").has("organ"), "no elite exchange")
	var result := c.resolve_event("trade","m3")
	check(result.organ == expected and c.d.city.materials[result.material_id].organ == expected and
		not c.d.city.materials.has("m3") and c.d.city.mana == mana - 2, "locked exchange")
	c = _resume(c)
	check(not c.resolve_event("trade","m4").ok and not c.resolve_event("skip").ok, "no double exchange")
	c = _offer("mine_iou")
	c.d.city.gold = 40
	check(not c.resolve_event("borrow").ok and c.d.city.gold == 40 and not c.extra_choice().resolved,
		"an advance needs an unaffordable project")
	c.d.city.gold = 3
	check(c.preview_event("borrow").projects.front().kind == "morgue" and c.preview_event("borrow").fixed_after == 8,
		"advance enables construction")
	check(c.resolve_event("borrow").ok and c.d.city.gold == 9 and not c.resolve_event("borrow").ok, "advance once")
	c = _resume(c)
	_win(c)
	var receipt: Dictionary = c.d.history.back()
	check(c.d.city.gold == 17 and receipt.gold_income == 8 and receipt.roguelike.mine_iou == -8 and
		c.d.roguelike.pending.is_empty(), "debt only against fixed income")
	c.finish_reward(true)
	var gold: int = c.d.city.gold
	_win(c)
	check(c.d.city.gold == gold + 16 and c.d.history.back().roguelike.mine_iou == 0, "no second debt")
	for damaged in [true,false]:
		c = _offer("gatekeeper_bet")
		check(c.resolve_event("bet").ok and c.d.city.gold == 36 and not c.resolve_event("bet").ok, "stake 4")
		c.start_battle()
		b = c.battle
		if damaged:
			_unit(b,"wolf",1,C.GATE_X,true)
			b.step()
			check(c.d.roguelike.gate_damaged and b.confirm_repair().ok and b.d.city.gate_hp == 800, "real hit repaired")
		c = _resume(c)
		gold = c.d.city.gold
		c.battle.d.camp_hp = 0
		c.battle.step()
		c = _resume(c)
		check(c.commit_battle_result(), "commit bet after resume")
		var payout := 0 if damaged else 7
		receipt = c.d.history.back()
		check(c.d.city.gold == gold + 16 + payout and receipt.roguelike.gatekeeper_bet == payout and
			receipt.roguelike.gate_damaged == damaged and receipt.roguelike.effect.stake == 4 and
			not _resume(c).commit_battle_result(), "one payout, damaged=" + str(damaged))
	c = _offer("gatekeeper_bet")
	c.d.city.gold = 3
	check(not c.resolve_event("bet").ok and c.d.city.gold == 3 and not c.extra_choice().resolved, "stake requires funds")
	c.d.city.gold = 40
	check(c.resolve_event("skip").ok and c.d.city.gold == 40 and not c.resolve_event("bet").ok, "explicit skip")
	c = _offer("mine_iou")
	c.resolve_event("borrow")
	c.start_battle()
	c.d.city.gate_hp = 0
	c.battle.step()
	check(c.commit_battle_result() and c.d.history.back().gold_income == 0 and c.d.roguelike.pending.is_empty(),
		"no debt after loss")
	print("EVENTS both lanes, locked trade=",expected," bet=+3/-4 loan=-2")


func _legacy() -> void:
	var c := Campaign.new()
	var old := Legacy.chapter(1214)
	var original := var_to_bytes(old)
	check(c.restore(old) and c.d.rules_version == 8 and not c.d.roguelike.enabled and
		old.wave == c.d.wave and original == var_to_bytes(old), "original V0.8 unchanged")
	_win(c)
	c.finish_reward(true)
	check(c.d.wave == Waves.chapter_wave(FOG,"n0",2,1214,true) and
		c.extra_choice().kind == "" and c.d.city.unlocked_pool.units.size() == 7, "old wave table continues")
	c.start_battle()
	c.battle.step()
	old = c.snapshot()
	for part in [old,old.battle.battle]:
		part.erase("roguelike")
		part.city.erase("lord_id")
	for key in ["rules_version","lord_id"]:
		old.erase(key)
	for u in old.battle.battle.units:
		u.erase("frost_until")
		u.erase("siphon_hits")
	check(c.restore(old) and c.battle.paused, "old battle restores paused")
	c = _resume(c)
	c.battle.paused = false
	c.battle.step()
	check(c.battle.d.tick == 2, "old units advance")
	var profile := Profile.new()
	var data := Profile.initial_data()
	data.erase("selected_lord")
	for absent in [false,true]:
		if absent:
			data.erase("unlocked_lords")
		else:
			data.unlocked_lords = []
		var bytes := var_to_bytes(data)
		var f := FileAccess.open(Profile.PREFIX + slot + ".save", FileAccess.WRITE)
		f.store_buffer(Profile.Storage._digest(bytes))
		f.store_buffer(bytes)
		f.close()
		check(profile.load_profile(slot).ok and profile.d.selected_lord == "warden" and
			profile.d.unlocked_lords == ["warden"] and profile.save(slot), "schema 1 lord defaults")
	print("LEGACY V0.8 and schema 1 loaded, no reroll")


func _choices() -> void:
	var c := _new()
	check(c.d.roguelike.enabled and not Campaign.new().d.roguelike.enabled and
		Campaign.new(1214,"default","","warden",true).d.roguelike.enabled, "explicit and default flags")
	check(City.confirm_build(c.d.city, 0, "mine").ok and not Rogue.can_offer(c.d,"stitch_needle") and
		not Rogue.can_offer(c.d,"vigil_candle"), "unusable relics excluded")
	_win(c)
	c.finish_reward(true)
	var offer := c.extra_choice()
	check(offer.kind == "relic" and offer.options.size() == 3 and offer.options[0] == "empty_coffin_drum" and
		offer.options[1] in ["soul_bell","lantern_path"] and offer.options[2] == "blank_deed", "one per category")
	var before := c.snapshot()
	offer.options.clear()
	check(not c.choose_relic("stitch_needle").ok and before == c.snapshot(), "immutable options")
	c = _resume(c)
	check(c.choose_relic("").ok and c.extra_choice().resolved and not c.choose_relic("blank_deed").ok and
		c.d.roguelike.relics.is_empty(), "skip once")
	c.d.roguelike.relics = ["soul_bell","empty_coffin_drum","lantern_path","stitch_needle"]
	check(not Rogue.can_offer(c.d,"blank_deed"), "four relic limit")
	c = _new()
	check(Forge.assign(c.d.city,1,""), "single lane before entering map")
	_map(c)
	c.d.city.gold = 0
	c.choose_node("n1b")
	check(c.extra_choice().kind == "" and c.d.roguelike.seen_events.is_empty(), "no eligible event")
	c.start()
	check(c.d.roguelike == Rogue.initial(false), "restart clears run effects")


func _route(path: Array) -> void:
	var c := _new()
	City.confirm_build(c.d.city, 0,"mine")
	var events := []
	for i in 8:
		var offer := c.extra_choice()
		check(c.d.wave_index == i + 1 and c.d.wave.has("template_name"), "progression")
		if i in [1,3,5]:
			check(offer.kind == "relic" and not offer.resolved and not offer.options.is_empty(), "scheduled relic")
			c = _resume(c)
			var pick: String = offer.options.back()
			check(c.choose_relic(pick).ok and pick in c.d.roguelike.relics and not c.choose_relic(pick).ok, "one relic")
		elif offer.kind == "event":
			check(i in [2,4,6] and offer.event_id not in events and c.resolve_event("skip").ok, "once per event")
			events.append(offer.event_id)
		else:
			check(offer.kind == "" and i not in [1,3,5], "no extra before king")
		check(c.start_battle(), "route deploy")
		for tick in 3600:
			if c.battle.d.result != "":
				break
			c.battle.step()
		check(c.commit_battle_result(), "route settle")
		var r: Dictionary = c.d.history.back()
		print("ROUTE ", path[0]," ",r.stage_wave_key," ",r.template_id," ",r.result," tick=",r.tick,
			" kills=",r.kills," gate=",r.gate_hp," gold=",c.d.city.gold," mana=",c.d.city.mana)
		check(r.result.begins_with("VICTORY") and r.plan_total == r.kills + r.withdrawn + r.cancelled_enemies, "actual enemy ledger")
		if c.d.phase != Campaign.REWARD:
			break
		var picked: String = "archer" if i == 0 else c.d.reward.choices.front()
		var card: String = c.choose_unit(picked).card_id
		c.finish_reward(true)
		if c.d.phase == Campaign.MAP:
			var node: String = path[c.d.stage_index - 1]
			var scout := c.preview_node(node)
			check(c.choose_node(node).ok and c.d.wave == scout.waves[0], "next chapter node and locked scout")
		if i < 2:
			check(City.confirm_build(c.d.city, i+1,"barrack").ok and Forge.assign(c.d.city,i+2,card) and
				Forge.set_main_lane(c.d.city,i+2,1-i), "expand lanes")
		elif i < 6:
			City.confirm_upgrade(c.d.city,"barrack_%d" % (i-2))
	check(c.d.phase == Campaign.CAMPAIGN_WIN and c.d.history.size() == 8 and c.d.roguelike.relics.size() == 3 and
		c.d.roguelike.seen_events == events and events.size() >= 2, "full chapter")
	c = _resume(c)
	var p := Profile.new()
	var settled := p.settle_campaign(c.d)
	check(settled.new_lords == ["harbinger"] and p.select_lord("harbinger") and settled.record.lord_id == "warden" and
		p.settle_campaign(c.d).already_settled and p.d.runs.size() == 1, "clear unlock and lord record")
	if c.d.phase == Campaign.CAMPAIGN_WIN:
		routes += 1


func _initialize() -> void:
	var logger := TestLog.new()
	OS.add_logger(logger)
	_organs()
	_waves()
	_lords()
	_drum()
	_discounts()
	_tactics()
	_events()
	_legacy()
	_choices()
	_route(["n1a","n2a","n3"])
	_route(["n1b","n2b","n3"])
	OS.remove_logger(logger)
	check(logger.problems == 0 and routes == 2, "no warnings or script errors")
	for prefix in [Profile.PREFIX, Store.PREFIX]:
		for suffix in ["",".tmp",".bak",".bad"]:
			var path: String = prefix + slot + ".save" + suffix
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	print("ARMY_V09 checks=",checks," failures=",failures," wins=",routes," resumes=",resumes)
	quit(int(failures > 0))
