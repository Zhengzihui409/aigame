extends SceneTree
## 固定步实战、独立测试槽。连同战局和档案的二进制读写一起验证。
const C = preload("res://army/data/config.gd")
const Chapters = preload("res://army/data/chapters.gd")
const Waves = preload("res://army/data/waves.gd")
const Units = preload("res://army/data/units.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const City = preload("res://army/sim/army_city.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Profile = preload("res://army/sim/army_profile.gd")
const Store = preload("res://army/sim/army_store.gd")
const Legacy = preload("res://army/tests/v08_fixture.gd")
const FOG := "fog_valley"
const SEED := 1214
const A := ["n0","n1a","n2a","n3"]
const B := ["n0","n1b","n2b","n3"]
var slot := "v08_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0
var resumes := 0
var wins := 0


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
	var before := c.snapshot()
	var clone := Campaign.new()
	check(Store.save(before, slot), "save " + before.phase)
	var read := Store.load_run(slot)
	check(read.ok and not read.recovered and clone.restore(read.snapshot), "load " + before.phase)
	if clone.battle:
		check(clone.battle.paused and clone.battle.state_hash() == c.battle.state_hash(), "paused at same step")
		clone.battle.paused = false
	check(before == clone.snapshot() and c.available_next_nodes() == clone.available_next_nodes(),
		"unchanged route, city, draft, migration and logs " + before.phase)
	resumes += 1
	return clone


func _profile_copy(profile: Profile) -> Profile:
	var copy := Profile.new()
	check(profile.save(slot) and copy.load_profile(slot).ok and copy.d == profile.d, "profile round trip")
	return copy


func _world() -> void:
	var c := Campaign.new()
	var original := c.snapshot()
	check(c.d.mode == Campaign.CLASSIC and c.d.wave.stage_wave_key == "classic:1", "classic by default")
	check(Chapters.WORLD_CHAPTERS.size() == 5 and Chapters.WORLD_CHAPTERS[FOG].name == "雾谷" and
		Profile.initial_data().unlocked_chapters == [FOG] and Chapters.WORLD_EDGES.size() == 6, "world")
	for id in ["corrupted_forest","bone_wastes","molten_abyss","sky_sanctuary","unknown"]:
		check(not Chapters.playable(id) and Chapters.generate_map(id, SEED).is_empty() and
			Campaign.start_chapter(id) == null and not c.start(SEED, "default", id) and c.snapshot() == original,
			"no empty entry or overwrite " + id)
	check(c.start(SEED, "wolf_pack", FOG) and c.d.city.cards.has("w1") and c.d.current_node == "n0" and
		c.d.visited_nodes == ["n0"] and c.d.stage_index == 1 and c.d.stage_wave == 1 and c.d.wave_index == 1,
		"chapter restart and alternate starter")
	check(c.restore(Legacy.chapter(SEED)), "V0.8 fixed world fixture")
	var map := Chapters.generate_map(FOG, SEED, 8)
	check(map == c.d.chapter_map and map != Chapters.generate_map(FOG, SEED + 1, 8) and
		map.nodes.size() == 6 and map.total_stages == 4 and map.total_waves == 8, "seeded map")
	var routes := []
	for first in map.nodes.n0.next:
		for second in map.nodes[first].next:
			check(map.nodes[second].next == ["n3"], "joins king")
			routes.append(["n0",first,second,"n3"])
	check(routes == [A, ["n0","n1a","n2b","n3"], ["n0","n1b","n2a","n3"], B], "four connected routes")
	var seeds := []
	for id in map.nodes:
		var node: Dictionary = map.nodes[id]
		check(node.wave_count == 2 and node.is_boss_node == (id == "n3") and node.threats.size() == 2 and
			node.organs.size() == 2, "node metadata " + id)
		for i in [1,2]:
			var wave := Waves.chapter_wave(FOG, id, i, SEED, 8)
			check(wave == Waves.chapter_wave(FOG, id, i, SEED, 8) and wave.enemy_seed == node.wave_seeds[i-1] and
				wave.enemy_seed not in seeds and wave.stage_wave_key == "%s:%d" % [id, i] and
				wave.node_name == node.name and wave.theme == node.theme and wave.stage_wave == i and
				wave.stage_index == node.depth + 1 and wave.stage_waves == 2 and wave.total_stages == 4, "wave " + id)
			seeds.append(wave.enemy_seed)
			var last := [-1,-1]
			var total := 0
			for row in wave.plan:
				check(row.plan_tick > last[row.lane] and row.plan_tick < wave.time_limit_ticks and
					row.due_tick == row.plan_tick and row.count > 0 and Units.DEFS.has(row.kind), "ordered batch " + id)
				last[row.lane] = row.plan_tick
				total += row.count
			check(total == wave.enemy_count and last.min() >= 0, "wave total and lanes")
	check(Waves.chapter_wave(FOG, "n0", 3, SEED).is_empty() and Waves.chapter_wave("unknown","n0",1,SEED).is_empty()
		and Waves.chapter_wave(FOG, "bad", 1, SEED).is_empty(), "invalid scout")
	check(c.start(SEED, "default") and c.d.mode == Campaign.CLASSIC and c.d.visited_nodes.is_empty(), "return to classic")


func _play(c: Campaign) -> Dictionary:
	if c.d.phase == Campaign.PREP:
		check(c.start_battle(), "deploy")
	var b := c.battle
	var web := false
	var poison := false
	for i in 3600:
		if b.d.result != "":
			break
		for event in b.step():
			if event.type == "web_root":
				for unit in b.d.units:
					if unit.uid == event.uid and unit.enemy:
						web = true
			if event.type == "poison_tick":
				poison = true
	var seen := {}
	for batch in b.d.batches:
		if batch.source == "enemy":
			seen[batch.kind] = seen.get(batch.kind, 0) + batch.count
	var r := b.battle_summary()
	check(c.commit_battle_result() and not c.commit_battle_result(), "one wave commit")
	if c.d.wave.theme == "spider_nest":
		check(web and poison and "venom_sac" not in r.organ_triggers, "enemy web and poison, no player credit")
	var kills := {}
	for enemy in r.defeated:
		kills[enemy.kind] = kills.get(enemy.kind, 0) + 1
	if r.boss_dead:
		kills.boss_monarch = 1
	check(r.kills + r.withdrawn + r.cancelled_enemies == r.plan_total, "no phantom enemies")
	return {"seen":seen, "kills":kills}


func _migrate(c: Campaign, target: String) -> Campaign:
	var before := c.snapshot()
	var choices := c.available_next_nodes()
	check(c.d.phase == Campaign.MAP and choices == c.d.chapter_map.nodes[c.d.current_node].next and
		target in choices and c.d.reward.is_empty() and c.d.history.back().has("reward_receipt"), "settled map")
	check(not c.finish_reward(true) and not c.start_battle() and not c.choose_unit("").ok and
		not c.preview_node("n0").ok and not c.choose_node("n0").ok and not c.choose_node("unknown").ok and
		not City.confirm_build(c.d.city, 1, "altar").ok and c.snapshot() == before, "no stale actions")
	if c.d.stage_index == 1:
		check(not c.choose_node("n3").ok and not c.choose_node("n2a").ok, "no skipping nodes")
		var bad := c.snapshot()
		bad.chapter_map.nodes.n0.next.append("n3")
		check(not c.restore(bad) and c.snapshot() == before, "reject changed map without mutating original")
		bad = c.snapshot()
		bad.history.back().erase("reward_receipt")
		check(not c.restore(bad), "map requires the final reward receipt")
		var other := Campaign.new()
		check(other.restore(before) and other.choose_node("n1a" if target == "n1b" else "n1b").ok, "fork from map")
		var replay := Campaign.new()
		check(replay.restore(before) and replay.choose_node(target).ok, "replay from map")
		var draft := replay._lock_reward([])
		var loot := replay._lock_reward([{"kind":"wolf","uid":1}])
		check(loot.choices == draft.choices and loot == replay._lock_reward([{"kind":"wolf","uid":1}]),
			"remains do not advance draft or organ streams")
		for domain in ["enemy", "draft", "remains", "r3_1"]:
			check(other._stream(domain).seed != replay._stream(domain).seed, "separate branches " + domain)
		other.start_battle()
		replay.start_battle()
		bad = replay.snapshot()
		bad.battle.battle.wave = other.battle.d.wave
		check(not c.restore(bad) and c.snapshot() == before, "reject battle from same wave on another branch")
	c = _resume(c)
	check(c.available_next_nodes() == choices and c.snapshot() == before, "cold map")
	var preview := c.preview_node(target)
	var city: Dictionary = c.d.city.duplicate(true)
	check(preview.ok and preview.node.id == target and preview.migration.gate_before == city.gate_hp and
		preview.migration.repair == ceili((800 - city.gate_hp) * 0.30) and preview.migration.gold == city.gold and
		preview.migration.mana == city.mana and c.snapshot() == before, "pure repair quote")
	city.phase = "prep"
	city.gate_hp += preview.migration.repair
	check(c.choose_node(target) == preview and c.d.last_migration == preview.migration and c.d.city == city and
		c.d.wave.theme == preview.node.theme and c.d.phase == Campaign.PREP and c.d.current_node == target and
		c.d.stage_wave == 1 and c.d.stage_index == before.stage_index + 1 and c.d.wave_index == before.wave_index + 1
		and c.d.visited_nodes == before.visited_nodes + [target], "only gate and route change")
	var arrived := c.snapshot()
	c = _resume(c)
	check(c.available_next_nodes().is_empty() and not c.preview_node(target).ok and not c.choose_node(target).ok and
		not c.finish_reward(true) and c.snapshot() == arrived, "no second repair or claim after reload")
	var altered := c.snapshot()
	altered.visited_nodes[0] = "n3"
	check(not c.restore(altered) and c.snapshot() == arrived, "reject illegal route")
	altered = c.snapshot()
	altered.last_migration.repair += 1
	check(not c.restore(altered) and c.snapshot() == arrived, "reject incorrect migration repair")
	altered = c.snapshot()
	altered.meta_log.seen_waves[-1] = "n0:1"
	check(not c.restore(altered) and c.snapshot() == arrived, "reject duplicate local-wave cursor")
	return c


func _migration() -> void:
	var c := Campaign.new()
	check(c.restore(Legacy.chapter(SEED)), "V0.8 fixed migration fixture")
	check(City.confirm_build(c.d.city, 0, "mine").ok and City.confirm_build(c.d.city, 2, "morgue").ok, "mine and morgue")
	_play(c)
	var recruit := c.choose_unit("archer")
	var first: String = c.d.reward.remains[0].id
	check(recruit.ok and c.confirm_remains(first, "store").ok, "store first remains")
	c = _resume(c)
	check(not c.confirm_remains(first, "store").ok and not c.choose_unit("archer").ok and not c.finish_reward(),
		"retain partial reward state")
	check(c.confirm_remains(c.d.reward.remains[0].id, "extract").ok and c.finish_reward(), "keep loose organ")
	check(City.confirm_upgrade(c.d.city, "barrack_0").ok and c.confirm_fusion("s1", recruit.card_id).ok and
		Forge.set_main_lane(c.d.city, 0, 1), "level two grafted camp on lower lane")
	_play(c)
	check(c.d.history.back().gate_damage_by_lane == [80,0] and c.d.city.gate_hp == 720, "real undefended upper lane")
	check(c.finish_reward(true), "claim and open map")
	var quote := Campaign.new()
	check(quote.restore(c.snapshot()), "separate quote fixture")
	for pair in [[600,60],[799,1],[800,0],[601,60]]:
		quote.d.city.gate_hp = pair[0]
		check(quote.preview_node("n1a").migration.repair == pair[1], "repair rounding " + str(pair))
	c = _migrate(c, "n1b")
	var city: Dictionary = c.d.city
	check(city.buildings.barrack_0.level == 2 and city.plots == ["plot_0","","plot_2"] and
		city.buildings.plot_0.kind == "mine" and city.buildings.plot_2.kind == "morgue" and
		city.barracks[0].lane == 1 and city.cards[city.barracks[0].card_id].grafts.has("keen_eye") and
		city.morgue.size() == 1 and city.morgue[0].id == first and city.materials.size() == 1 and
		city.gate_hp == 744 and city.mana == city.mana_cap, "entire working city and capped mana")
	print("MIGRATION ", c.d.last_migration, " plots=", city.plots, " cards=", city.cards.keys(),
		" materials=", city.materials.size(), " stored=", city.morgue.size())
	var same_seed := Campaign.new()
	check(same_seed.restore(Legacy.chapter(SEED)), "fresh V0.8")
	check(same_seed.d.run_id != c.d.run_id and same_seed.d.chapter_map == c.d.chapter_map and
		same_seed.d.city == City.initial_state("default", "warden_classic") and same_seed.d.last_migration.is_empty(), "fresh replay")


func _loss(c: Campaign, timeout: bool) -> void:
	var p := Profile.new()
	if not timeout:
		for i in 2:
			Forge.assign(c.d.city, i, "")
	check(c.start_battle(), "loss deployment")
	if timeout:
		for lane in 2:
			c.battle.set_lane_command(lane, Battle.HOLD)
	_play(c)
	var r: Dictionary = c.d.history.back()
	check(c.d.phase == Campaign.CAMPAIGN_LOSS and c.d.reward.is_empty() and c.available_next_nodes().is_empty() and
		r.gold_income == 0 and not c.finish_reward(true), "loss goes directly to terminal")
	check((r.result == Battle.DEFEAT_TIMEOUT and r.tick == 1500 and r.gate_hp > 0) if timeout else
		(r.result == Battle.DEFEAT and r.gate_hp == 0), "loss condition")
	var first := p.settle_campaign(_resume(c).d)
	check(first.record.stages_cleared == ("2/4" if timeout else "0/4") and first.record.outcome == "loss" and
		p.settle_campaign(c.d).already_settled and p.d.runs.size() == 1 and "wolf_pack" not in p.d.unlocked_starters,
		"loss once, only fully cleared nodes")
	print("LOSS ",r.stage_wave_key," ",r.result," ticks=",r.tick," cleared=",first.record.stages_cleared)


func _route(route: Array) -> void:
	var c := Campaign.new()
	check(c.restore(Legacy.chapter(SEED)), "V0.8 fixed loot and pressure fixture")
	var p := Profile.new()
	var keys := []
	var pools := {}
	var ledger := {}
	check(City.confirm_build(c.d.city, 0, "mine").ok, "route mine")
	for i in 8:
		var stage := floori(i / 2.0)
		var number: int = i % 2 + 1
		var key := "%s:%d" % [route[stage], number]
		keys.append(key)
		var w: Dictionary = c.d.wave
		check(w.stage_wave_key == key and c.d.wave_index == i + 1 and w.wave_index == i + 1 and
			c.d.stage_wave == number and c.d.stage_index == stage + 1 and c.d.current_node == route[stage],
			"global and local progression " + key)
		if key == "n2a:2":
			check(w.wave_type == "timed_siege" and w.time_limit_ticks == 75 * C.TICK_HZ and
				w.objective == "destroy_fortress", "siege brief")
			var timeout := Campaign.new()
			check(timeout.restore(c.snapshot()), "fork for timeout")
			_loss(timeout, true)
		check(c.start_battle() and not c.choose_node("n3").ok, "start once without map access")
		for step in 100:
			c.battle.step()
		c = _resume(c)
		var counts := _play(c)
		var r: Dictionary = c.d.history.back()
		check(r.result.begins_with("VICTORY") and r.stage_wave_key == key and r.node_id == w.node_id and
			r.node_name == w.node_name and r.theme == w.theme and r.stage_index == w.stage_index and
			r.stage_wave == w.stage_wave and r.total_stages == 4 and r.stage_waves == 2, "history " + key)
		if not r.result.begins_with("VICTORY"):
			return
		check(c.d.meta_log.seen_waves == keys and c.d.meta_log.enemy_waves[key] == counts, "actual counts " + key)
		if w.node_id == "n1a":
			check(counts.seen.has_all(["wolf","archer"]) and "enemy_spider" not in counts.seen, "wolf assault")
		if w.node_id == "n1b":
			check(counts.seen.has_all(["enemy_spider","bone_guard"]) and "wolf" not in counts.seen, "web assault")
		if w.node_id == "n2b":
			check(w.wave_type == "normal" and counts.seen.enemy_brute >= 3 and counts.seen.bone_guard >= 24,
				"dense crypt wave")
		if key == "n2a:2":
			check(r.result == Battle.VICTORY_SIEGE and r.tick <= 1500 and r.camp_hp == 0, "fortress destroyed")
		for kind in counts.seen:
			var entry: Dictionary = ledger.get_or_add(kind, {"seen":0,"kills":0})
			entry.seen += counts.seen[kind]
			entry.kills += counts.kills.get(kind, 0)
		check(p.sync_campaign_progress(c.d).changed and p.d.pending[c.d.run_id].seen_waves == keys and
			p.d.discoveries.enemies == ledger, "all wave discoveries " + key)
		var prior := p.d.duplicate(true)
		check(not p.sync_campaign_progress(c.d).changed and p.d == prior and p.d.runs.is_empty() and
			"wolf_pack" not in p.d.unlocked_starters and "fog_clear" not in p.d.medals, "sync without settlement")
		print("ROUTE ",route[1]," ",key," ",r.result," ticks=",r.tick," kills=",r.kills," gate=",r.gate_hp,
			" gold=",c.d.city.gold," mana=",c.d.city.mana," drops=",c.d.reward.get("remains",[]).map(func(m):return m.kind))
		if i == 7:
			check(w.wave_type == "boss_hunt" and w.objective == "kill_monarch" and r.boss_dead and
				r.result == Battle.VICTORY_BOSS and c.d.phase == Campaign.CAMPAIGN_WIN and c.d.reward.is_empty()
				and c.available_next_nodes().is_empty() and not c.finish_reward(true), "boss ends chapter")
			break
		check(c.d.phase == Campaign.REWARD and not c.finish_reward() and p.settle_campaign(c.d).is_empty(),
			"nonterminal reward")
		c = _resume(c)
		for item in c.d.reward.remains:
			check({"uid":item.uid,"kind":item.kind} in r.defeated and item.pool == Units.REMAINS[item.kind][1],
				"only real kills produce their own loot")
			pools[item.kind] = item.pool
		var pick: String = "archer" if i == 0 else c.d.reward.choices[0]
		var id: String = c.choose_unit(pick).card_id
		var last: Dictionary = c.d.last_migration.duplicate()
		check(c.finish_reward(true) and not c.finish_reward(true), "reward once")
		if number == 1:
			check(c.d.phase == Campaign.PREP and c.d.current_node == route[stage] and c.d.last_migration == last and
				c.d.city.gate_hp == r.gate_hp, "stationary between waves")
		else:
			check(p.settle_campaign(c.d).is_empty() and p.d.runs.is_empty(), "no record between stages")
			p.sync_campaign_progress(c.d) # 先入账刚招募的兵种，再比较迁城前后的发现。
			p = _profile_copy(p)
			c = _migrate(c, route[stage+1])
			check(not p.sync_campaign_progress(c.d).changed and p.d.discoveries.enemies == ledger, "no double sync on arrival")
		if i < 2:
			check(City.confirm_build(c.d.city,i+1,"barrack").ok and Forge.assign(c.d.city,i+2,id) and
				Forge.set_main_lane(c.d.city,i+2,1-i), "expand both lanes")
		elif i < 6:
			check(City.confirm_upgrade(c.d.city,"barrack_%d" % (i-2)).ok, "upgrade")
	if route == A:
		check(pools.wolf == ["wolf_fang","leech_fang"] and pools.armored == ["iron_plate","thorn_shell"] and
			"enemy_spider" not in pools, "gorge and fortress loot")
	else:
		check(pools.enemy_spider == ["web_silk","venom_sac"] and pools.enemy_brute == ["giant_heart","leech_fang"]
			and "wolf" not in pools, "nest and crypt loot")
	c = _resume(c)
	var result := p.settle_campaign(c.d)
	var record: Dictionary = result.record
	check(record.mode == Campaign.CHAPTER and record.route == route and record.chapter_id == FOG and
		record.stages_cleared == "4/4" and record.waves_cleared == 8 and record.kills == c.d.report.kills and
		p.d.pending.is_empty() and p.d.stats.total_runs == 1 and p.d.stats.best_wave == 8, "chapter record")
	check(result.new_unlocks == ["wolf_pack"] and "fog_clear" in result.new_medals and
		"flawless_gate" in result.new_medals and p.d.discoveries.enemies == ledger, "terminal grants")
	p = _profile_copy(p)
	var frozen := p.d.duplicate(true)
	var again := p.settle_campaign(c.d)
	check(p.chapter_clears(FOG)==1,"chapter victories persist exactly once")
	var archived := Profile.new()
	archived.d = p.d.duplicate(true)
	archived.d.runs.clear()
	check(archived.chapter_clears(FOG)==1,"clears survive monument eviction")
	check(again.already_settled and again.record == record and not p.sync_campaign_progress(c.d).changed and p.d == frozen,
		"settlement idempotent after cold start")
	wins += 1
	print("WIN ", route, " ticks=",record.total_ticks," kills=",record.kills," ledger=",ledger)


func _legacy() -> void:
	var c := Campaign.new(452413987)
	var p := Profile.new()
	for i in range(1,6):
		_play(c)
		check(c.d.history.back().stage_wave_key == "classic:%d" % i, "classic position")
		if i < 5:
			c.finish_reward(true)
		if i == 1:
			p.sync_campaign_progress(c.d)
			p.d.pending[c.d.run_id].seen_waves = [1]
			p = _profile_copy(p)
			var old := c.snapshot()
			for field in ["mode","chapter_id","chapter_map","visited_nodes","current_node","stage_wave","stage_index","last_migration"]:
				old.erase(field)
			old.wave = Waves.fog_wave(2, old.run_seed)
			for field in Waves.stage_info("classic", 1):
				old.history[0].erase(field)
			old.history[0].erase("reward_receipt")
			var copy := Campaign.new(SEED, "default", FOG)
			check(Store.save(old, slot) and copy.restore(Store.load_run(slot).snapshot) and copy.d.mode == Campaign.CLASSIC and
				copy.d.history[0].stage_wave_key == "classic:1" and copy.d.city == c.d.city and copy.d.run_id == c.d.run_id,
				"schema 2 no mode")
			c = copy
			var prior := p.d.duplicate(true)
			check(not p.sync_campaign_progress(c.d).changed and p.d == prior, "integer pending matches old wave")
			var as_string := c.snapshot()
			as_string.meta_log.seen_waves = ["classic:1"]
			as_string.meta_log.enemy_waves = {"classic:1":c.d.meta_log.enemy_waves[1]}
			check(Campaign.new().restore(as_string) and not p.sync_campaign_progress(as_string).changed and p.d == prior,
				"integer pending matches string key")
	var record: Dictionary = p.settle_campaign(c.d).record
	check(record.stages_cleared == "5/5" and record.kills == 90 and record.mode == Campaign.CLASSIC and
		record.route.is_empty() and record.chapter_id == "", "legacy five waves")
	for field in ["mode","chapter_id","route","stages_cleared"]:
		p.d.runs[0].erase(field)
	var reread := Profile.new()
	check(p.save(slot) and reread.load_profile(slot).ok and reread.d.runs[0] == record and
		reread.settle_campaign(c.d).already_settled and reread.d.stats.total_runs == 1, "schema 1 no route")
	print("LEGACY schema 2 + 1 seed=", c.d.run_seed, " kills=",record.kills, " waves=",record.stages_cleared)


func _initialize() -> void:
	var log_capture := TestLog.new()
	OS.add_logger(log_capture)
	_world()
	_migration()
	_loss(Campaign.new(SEED, "default", FOG), false)
	_route(A)
	_route(B)
	_legacy()
	OS.remove_logger(log_capture)
	check(log_capture.problems == 0 and wins == 2, "both routes finished without errors or warnings")
	for prefix in [Profile.PREFIX, Store.PREFIX]:
		for suffix in ["",".tmp",".bak",".bad"]:
			var path: String = prefix + slot + ".save" + suffix
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	print("ARMY_V08 checks=", checks, " failures=", failures, " wins=", wins, " resumes=", resumes)
	quit(int(failures > 0))
