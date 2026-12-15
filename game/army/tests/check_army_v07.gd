extends SceneTree
## 三条路径共用同一独立档案槽。战斗按固定步推进，测试不读写默认档。
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const Starters = preload("res://army/data/starters.gd")
const City = preload("res://army/sim/army_city.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const Profile = preload("res://army/sim/army_profile.gd")
const Store = preload("res://army/sim/army_store.gd")

var slot := "v07_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var profile := Profile.new()
var failures := 0
var checks := 0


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


func _fight(c: Campaign) -> void:
	if c.d.phase == Campaign.PREP:
		check(c.start_battle(), "enter battle")
	for i in 3200:
		if c.battle.d.result != "":
			break
		c.battle.step()
	check(c.commit_battle_result() and not c.commit_battle_result(), "commit exactly once")


func _lose(c: Campaign) -> void:
	for i in c.d.city.barracks.size():
		check(Forge.assign(c.d.city, i, ""), "unassign before defeat")
	_fight(c)
	check(c.d.phase == Campaign.CAMPAIGN_LOSS and c.d.city.gate_hp == 0, "undefended gate fell")


func _resume(c: Campaign) -> Campaign:
	var state := c.snapshot()
	var clone := Campaign.new()
	check(Store.save(state, slot), "store campaign " + c.d.phase)
	var saved := Store.load_run(slot)
	check(saved.ok and clone.restore(saved.snapshot), "restore " + c.d.phase)
	if c.battle:
		check(clone.battle.paused and clone.battle.state_hash() == c.battle.state_hash(), "battle restored paused")
		clone.battle.paused = false
	check(clone.snapshot() == state, "unchanged state including draft, receipts, seed and id")
	return clone


func _cold_start() -> void:
	var before := profile.d.duplicate(true)
	check(profile.save(slot), "write independent profile")
	profile = Profile.new()
	var loaded := profile.load_profile(slot)
	check(loaded.ok and not loaded.recovered and loaded.data == before and profile.d == before, "profile cold start")


func _settle_three(c: Campaign) -> Dictionary:
	var previous: int = profile.d.stats.total_runs
	var first := profile.settle_campaign(c.d)
	var frozen := profile.d.duplicate(true)
	var second := profile.settle_campaign(c.d)
	var third := profile.settle_campaign(c.d)
	check(not first.already_settled and second.already_settled and third == second, "repeat settlement flags")
	var expected := first.duplicate(true)
	expected.already_settled = true
	check(expected == second and profile.d == frozen, "no duplicate medals, unlocks, enemies or stats")
	check(profile.d.runs.size() == previous + 1 and profile.d.stats.total_runs == previous + 1 and
		profile.d.stats.wins + profile.d.stats.losses == previous + 1, "one new monument entry")
	check(not profile.sync_campaign_progress(c.d).changed and profile.d == frozen, "late sync after settlement")
	check(first.record == profile.d.runs.front() and first.record.kills == c.d.report.kills and
		first.record.total_ticks == c.d.report.total_ticks and first.record.gate_hp == c.d.city.gate_hp,
		"record agrees with campaign")
	return first


func _lost_creation() -> void:
	var c := Campaign.new()
	check(profile.load_profile(slot).reason == "missing" and profile.d == Profile.initial_data(), "missing archive")
	check(not profile.has_starter_choice() and not profile.select_starter("archer_vanguard") and
		not profile.select_starter("unknown"), "locked choices hidden")
	check(profile.d.discoveries.units == ["skeleton","spider"] and
		profile.d.discoveries.organs == ["bone_marrow","web_silk"], "starter discoveries")
	check(profile.settle_campaign(c.d).is_empty() and profile.d.runs.is_empty(), "no premature settlement")
	check(not profile.sync_campaign_progress(c.d).changed and profile.d == Profile.initial_data(),
		"default prep does not allocate empty progress")
	_fight(c)
	var delta := profile.sync_campaign_progress(c.d)
	check("bone_guard" in delta.new_enemies and "archer" not in profile.d.discoveries.units, "enemy is not a recruit")
	var first_wave: Dictionary = c.d.history[0]
	var seen := 0
	for count in c.d.meta_log.enemy_seen.values():
		seen += count
	check(seen == first_wave.kills + first_wave.withdrawn and seen < first_wave.plan_total, "exclude unspawned enemies")
	var recruit := c.choose_unit("archer")
	check(recruit.ok and profile.sync_campaign_progress(c.d).new_units == ["archer"], "draft archer")
	var extracted := c.confirm_remains(c.d.reward.remains[0].id, "extract")
	check(extracted.ok and profile.sync_campaign_progress(c.d).new_organs == [extracted.organ], "extract organ")
	check(c.finish_reward(), "finish draft")
	var preview := Forge.preview_fusion(c.d.city, recruit.card_id, "p2")
	c.record_forge_result(preview)
	check(preview.ok and not profile.sync_campaign_progress(c.d).changed and
		c.d.meta_log.created.is_empty() and profile.d.creations.is_empty(), "cancel preview leaves no record")
	check(not c.confirm_fusion(recruit.card_id, "missing").ok and c.d.meta_log.created.is_empty(), "failed fusion ignored")
	var made := c.confirm_fusion(recruit.card_id, "p2")
	c.record_forge_result(made)
	var stale := c.snapshot()
	delta = profile.sync_campaign_progress(c.d)
	var key := "archer|web_silk"
	check(made.ok and delta.new_creations == [key] and c.d.meta_log.created.size() == 1, "confirmed creation once")
	check(profile.d.creations[key].first_wave == 2 and profile.d.creations[key].first_run_id == c.d.run_id and
		profile.d.creations[key].first_seed == c.d.run_seed and profile.d.creations[key].native == "keen_eye" and
		profile.d.creations[key].grafts_list == ["web_silk"], "first discovery provenance")
	_cold_start()
	var frozen := profile.d.duplicate(true)
	check(not profile.sync_campaign_progress(stale).changed and profile.d == frozen and
		stale.meta_log.profile_receipt == c.d.meta_log.profile_receipt, "stale campaign receipt repaired without replay")
	check(Forge.detach(c.d.city, made.product.id, "web_silk").ok and
		c.d.meta_log.created[0].organs == ["keen_eye","web_silk"], "detach does not edit original")
	_lose(c)
	var settled := _settle_three(c)
	check(settled.new_creations == [key] and settled.new_unlocks.is_empty() and
		settled.new_medals == ["first_graft","archer_fusion"], "loss retains discoveries without a wave unlock")
	_cold_start()
	check(profile.d.runs[0].outcome == "loss" and profile.d.runs[0].waves_cleared == 1 and
		profile.d.stats.losses == 1 and profile.d.stats.wins == 0 and profile.d.stats.total_creations == 1 and
		profile.d.creations[key].created_count == 1, "loss and creation survive restart")
	var view := profile.codex_summary()
	check(view.units.size() == 9 and view.organs.size() == 13 and view.enemies.size() == 13, "whole codex")
	var archer: Dictionary = view.units.filter(func(u): return u.kind == "archer")[0]
	var guard: Dictionary = view.enemies.filter(func(u): return u.kind == "bone_guard")[0]
	var boss: Dictionary = view.enemies.back()
	check(archer.discovered and archer.native == "keen_eye" and archer.hp > 0 and
		extracted.organ in profile.d.discoveries.organs and guard.discovered and guard.kills > 0 and
		guard.seen >= guard.kills and extracted.organ in guard.pool, "codex stats, organs and actual enemy kills")
	check(not boss.discovered and not boss.has("name"), "boss silhouette")
	print("PATH1 loss W", c.d.wave_index, " first=", key, " enemies=", profile.d.discoveries.enemies)


func _resume_and_unlock() -> void:
	var c := Campaign.new()
	# 正式招募始于第一波战后。仅此路径预置一张闲置骨弓，首波出兵、战斗和奖励全走真实流程。
	var id := c._add_card("archer")
	var made := Forge.fuse(c.d.city, id, "p2")
	c.record_forge_result(made)
	check(made.ok and Forge.assign(c.d.city, 1, made.product.id), "deploy grafted archer")
	check(c.start_battle() and c.battle.confirm_build(0, "barrack").ok, "battle construction")
	for tick in 151:
		c.battle.step()
	c = _resume(c)
	_fight(c)
	check(c.d.phase == Campaign.REWARD and c.d.meta_log.archer_fused_cleared and
		c.d.meta_log.in_battle_built_barrack, "first wave archer survives and barrack built")
	c = _resume(c)
	var delta := profile.sync_campaign_progress(c.d)
	check(delta.new_unlocks == ["archer_vanguard"] and delta.new_medals == ["third_barrack"] and
		profile.has_starter_choice() and profile.d.creations["archer|web_silk"].created_count == 2,
		"same creation in another run counted once, first wave unlocks starter")
	var frozen := profile.d.duplicate(true)
	check(not profile.sync_campaign_progress(c.d).changed and profile.d == frozen, "repeat wave sync is inert")
	check(c.choose_unit(c.d.reward.choices[0]).ok, "pick once")
	c = _resume(c)
	check(not c.choose_unit("").ok and c.finish_reward(true), "locked reward unchanged")
	check(Forge.detach(c.d.city, made.product.id, "web_silk").ok and not c.d.city.materials.is_empty(), "carry material")
	_lose(c)
	var settled := _settle_three(c)
	check(settled.new_unlocks == ["archer_vanguard"] and settled.new_medals == ["third_barrack"] and
		settled.new_creations.is_empty() and settled.record.new_unlocks == c.d.meta_log.profile_receipt.new_unlocks,
		"wave unlock included in final report even after later defeat")
	_cold_start()
	c = _resume(c)
	frozen = profile.d.duplicate(true)
	check(profile.settle_campaign(c.d).record == settled.record and profile.d == frozen, "reopen report after cold start")
	print("PATH2 repeated settlement runs=", profile.d.runs.size(), " new=", settled.new_unlocks)


func _new_and_retry() -> void:
	check(profile.select_starter("archer_vanguard") and profile.select_starter("default") and
		profile.select_starter("archer_vanguard"), "default still selectable")
	_cold_start()
	var c := Campaign.new()
	var old_seed: int = profile.d.runs.front().seed
	c.start(Campaign.pick_random_seed(old_seed), profile.d.selected_starter)
	var city: Dictionary = c.d.city
	var reference := City.initial_state()
	check(c.d.run_seed != old_seed and c.d.starter_id == "archer_vanguard" and city.cards.s1.kind == "skeleton" and
		city.cards.a2.kind == "archer" and city.barracks[0].card_id == "s1" and city.barracks[1].card_id == "a2",
		"new seed and new lineup")
	check(City.valid(city) and city.gold == 20 and city.mana == 35 and city.gate_hp == 800 and
		city.buildings == reference.buildings and city.unlocked_pool == reference.unlocked_pool and
		city.plots == reference.plots and city.next_id == 3 and city.cards.size() == 2 and
		city.cards.a2.grafts.is_empty() and city.cards.s1.grafts.is_empty() and city.materials.is_empty() and
		city.morgue.is_empty() and c.d.meta_log.created.is_empty(), "fresh city without bonuses or inherited goods")
	var start := c.snapshot()
	_fight(c)
	var draft: Dictionary = c.d.reward.duplicate(true)
	check(not c.d.meta_log.archer_fused_cleared and c.finish_reward(true), "plain archer not a creation")
	_lose(c)
	var first := _settle_three(c)
	check(profile.select_starter("default"), "different selected option before retry")
	c.start(first.record.seed, first.record.starter_id)
	check(c.d.run_id != start.run_id and c.d.city == start.city and c.d.wave == start.wave and
		c.d.starter_id == start.starter_id and c.d.run_seed == start.run_seed, "retry keeps original start only")
	_fight(c)
	check(c.d.reward == draft and c.finish_reward(true), "same seed replays same candidates")
	_lose(c)
	var second := _settle_three(c)
	check(first.record.run_id != second.record.run_id and first.record.seed == second.record.seed and
		profile.d.runs[0] == second.record and profile.d.runs[1] == first.record, "retry has a separate result")
	print("PATH3 retry seed=", c.d.run_seed, " starter=", c.d.starter_id, " losses=", profile.d.stats.losses)


func _fog_clear() -> void:
	var c := Campaign.new()
	check(City.confirm_build(c.d.city, 0, "mine").ok, "fog mine")
	var additions := []
	for wave in range(1, 6):
		var city: Dictionary = c.d.city
		if wave == 2:
			check(City.confirm_build(city, 1, "barrack").ok and Forge.assign(city, 2, additions.pop_front()) and
				Forge.set_main_lane(city, 2, 1), "third barrack before battle")
		for id in additions:
			check(c.confirm_fusion(city.barracks[2].card_id, id).ok, "graft on brute")
		additions.clear()
		if wave == 3:
			check(City.confirm_upgrade(city, "barrack_2").ok, "upgrade barrack")
		if wave == 4:
			check(City.confirm_upgrade(city, "hall").ok, "upgrade hall")
		_fight(c)
		check(c.d.history.back().result.begins_with("VICTORY"), "fog victory " + str(wave))
		if wave == 5:
			break
		var pick := "brute"
		if wave > 1:
			var card := Units.resolve_card(c.d.city.cards[c.d.city.barracks[2].card_id])
			for kind in c.d.reward.choices:
				if Units.DEFS[kind].native not in card.organs:
					pick = kind
					break
		additions.append(c.choose_unit(pick).card_id)
		if wave == 1:
			for item in c.d.reward.remains.duplicate():
				additions.append(c.confirm_remains(item.id, "extract").material_id)
		check(c.finish_reward(true), "fog reward")
	check(c.d.phase == Campaign.CAMPAIGN_WIN and not c.d.meta_log.in_battle_built_barrack and
		c.d.meta_log.seen_waves == [1,2,3,4,5], "five committed waves")
	var settled := _settle_three(c)
	check(settled.new_unlocks == ["wolf_pack"] and "fog_clear" in settled.new_medals and
		"flawless_gate" in settled.new_medals and "collector_3" in settled.new_medals and
		settled.record.lineup.size() == 3 and settled.record.lineup[2].organs.size() >= 4 and
		settled.new_creations.size() == c.d.meta_log.created.size(), "five waves, medals, full lineup and all generations")
	check(profile.d.stats.wins == 1 and profile.d.stats.best_wave == 5 and
		profile.d.medals.size() == Starters.MEDALS.size(), "cumulative medals and best wave")
	var total := 0
	for enemy in profile.d.discoveries.enemies.values():
		total += enemy.kills
	check(total == profile.d.stats.total_kills and profile.d.discoveries.enemies.boss_monarch == {"seen":1,"kills":1}
		and profile.codex_summary().enemies[Units.ENEMIES.find("boss_monarch")].pool.is_empty(), "boss included once without remains")
	check(profile.select_starter("wolf_pack"), "select wolves")
	var wolf := Campaign.new(1214, profile.d.selected_starter)
	check(City.valid(wolf.d.city) and wolf.d.city.cards.w1.kind == "wolf" and wolf.d.city.cards.p2.kind == "spider"
		and wolf.d.city.gold == 20 and wolf.d.city.mana == 35 and wolf.d.city.gate_hp == 800, "wolf starter")
	_cold_start()
	print("FOG_CLEAR wins=", profile.d.stats.wins, " kills=", settled.record.kills, " medals=", profile.d.medals)


func _creation_identity() -> void:
	var p := Profile.new()
	var key := "archer|bat_wing,web_silk"
	check(Profile.creation_key("archer", ["keen_eye"]) == "" and Profile.creation_key("archer", []) == "" and
		Profile.creation_key("unknown", ["web_silk"]) == "", "native alone cannot create a recipe")
	check(Profile.creation_key("archer", ["web_silk","bat_wing","keen_eye","web_silk"]) == key and
		Profile.creation_key("archer", {"bat_wing":"a","web_silk":"b"}) == key, "stable set identity")
	var first := Units.card("c3", "archer")
	first.grafts = {"web_silk":"p2", "bat_wing":"c4"}
	var second := Units.card("c8", "archer")
	second.grafts = {"bat_wing":"c6", "web_silk":"p2"}
	check(not p.record_creation(Units.resolve_card(Units.card("a2", "archer")), "r1", 33, 1) and
		p.record_creation(Units.resolve_card(first), "r1", 33, 1) and
		not p.record_creation(Units.resolve_card(second), "r1", 33, 2), "reversed order counts another confirmation")
	check(p.d.creations.size() == 1 and p.d.creations[key].first_wave == 1 and
		p.d.creations[key].created_count == 2 and p.d.stats.total_creations == 2 and
		"bat_wing" in p.d.discoveries.organs and "archer" in p.d.discoveries.units, "first provenance stays")
	var c := Campaign.new()
	var made := c.confirm_fusion(c._add_card("archer"), "p2")
	check(c.confirm_fusion("s1", made.product.id).ok and not c.d.city.cards.has(made.product.id), "consume as donor")
	var delta := p.sync_campaign_progress(c.d)
	check(delta.new_creations == ["archer|web_silk", "skeleton|keen_eye,web_silk"] and
		not p.sync_campaign_progress(c.d).changed, "all confirmed generations survive until delayed sync")


func _archer_conditions() -> void:
	for mode in ["idle", "queued", "loss", "switched"]:
		var c := Campaign.new()
		var made := c.confirm_fusion(c._add_card("archer"), "p2")
		var other := c._add_card("wolf")
		if mode in ["loss","switched"]:
			Forge.assign(c.d.city, 1, made.product.id)
		c.start_battle()
		var b := c.battle
		b.step()
		if mode == "queued":
			check(b.confirm_assign_barrack(0, made.product.id).ok, "queue after first batch")
		if mode == "switched":
			check(b.confirm_assign_barrack(1, other).ok, "queue replacement")
			for i in 200:
				if b.d.city.barracks[1].card_id == other:
					break
				b.step()
			check(b.d.city.barracks[1].card_id == other, "archer already replaced")
		if mode == "loss":
			b.d.city.gate_hp = 0
		else:
			b.d.camp_hp = 0
		_fight(c)
		var p := Profile.new()
		p.sync_campaign_progress(c.d)
		check(c.d.meta_log.archer_fused_cleared == (mode == "switched") and
			p.has_starter_choice() == (mode == "switched"), "wave participation " + mode)


func _legacy() -> void:
	var c := Campaign.new()
	c.start_battle()
	for i in 37:
		c.battle.step()
	for phase in ["battle","reward"]:
		var old := c.snapshot()
		for field in ["run_id","starter_id","meta_log"]:
			old.erase(field)
		var original := old.duplicate(true)
		check(Store.save(old, slot), "write schema 2 fixture " + phase)
		var read := Store.load_run(slot)
		var a := Campaign.new()
		var b := Campaign.new()
		check(read.ok and a.restore(read.snapshot) and b.restore(old) and a.d.run_id == b.d.run_id and
			not a.d.run_id.is_empty() and a.d.starter_id == "default" and a.d.meta_log.created.is_empty() and
			old == original and read.snapshot == original, "deterministic migration leaves original untouched")
		check(a.d.reward == c.d.reward and a.d.city == c.d.city and a.d.history == c.d.history, "legacy city and reward")
		if phase == "battle":
			check(a.battle.paused and a.battle.state_hash() == c.battle.state_hash(), "legacy mid-battle simulation")
			_fight(c)
		else:
			var p := Profile.new()
			check(p.sync_campaign_progress(a.d).changed and not p.sync_campaign_progress(b.d).changed,
				"known historical kills backfilled once")
	var broken := c.snapshot()
	broken.meta_log.created = [false]
	check(not Campaign.new().restore(broken), "reject malformed telemetry")
	broken = c.snapshot()
	broken.meta_log.enemy_waves[1].kills.bone_guard = 9999
	check(not Campaign.new().restore(broken), "reject impossible wave counts")
	broken = c.snapshot()
	broken.meta_log.enemy_seen.clear()
	check(not Campaign.new().restore(broken), "reject inconsistent totals")


func _retention() -> void:
	var p := Profile.new()
	var c := Campaign.new()
	c.confirm_fusion("s1", "p2")
	var oldest := {}
	var first := {}
	for i in range(Profile.MAX_RUNS + 1):
		c.start_battle()
		c.d.city.gate_hp = 0
		c.battle.step()
		c.commit_battle_result()
		var state := c.snapshot()
		var summary := p.settle_campaign(c.d)
		if i == 0:
			oldest = state
			first = summary.record
		c.start()
	check(p.d.runs.size() == 30 and p.d.stats.losses == 31 and p.d.settled_runs.size() == 31 and
		p.d.runs.back().run_id != oldest.run_id, "history cap independent of settlement ledger")
	check(p.save(slot + "_limit") and p.load_profile(slot + "_limit").ok, "read capped record")
	var frozen := p.d.duplicate(true)
	var replay := p.settle_campaign(oldest)
	check(replay.already_settled and replay.record == first and p.d == frozen, "expired monument entry remains settled")


func _storage() -> void:
	var path := Profile.PREFIX + slot + ".save"
	var campaign_path := Store.PREFIX + slot + ".save"
	var campaign_bytes := FileAccess.get_file_as_bytes(campaign_path)
	var original := profile.d.duplicate(true)
	check(not profile.save("../bad") and profile.load_profile("../bad").reason == "invalid_slot", "slot isolation")
	check(profile.select_starter("default") and profile.save(slot), "rotate profile backup")
	var bytes := FileAccess.get_file_as_bytes(path)
	bytes[0] ^= 1
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var p := Profile.new()
	var loaded := p.load_profile(slot)
	check(loaded.ok and loaded.recovered and p.d == original and FileAccess.get_file_as_bytes(path + ".bad") == bytes,
		"checksum failure recovers backup and preserves bad bytes")
	loaded = p.load_profile(slot)
	check(loaded.ok and not loaded.recovered and loaded.data == original and p.save(slot), "repaired primary is readable")
	for version in [0, Profile.SCHEMA_VERSION + 1]:
		var incompatible := original.duplicate(true)
		incompatible.schema_version = version
		var payload := var_to_bytes(incompatible)
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(payload)
		var foreign := ctx.finish() + payload
		file = FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(foreign)
		file.close()
		var backup := FileAccess.get_file_as_bytes(path + ".bak")
		loaded = p.load_profile(slot)
		check(not loaded.ok and loaded.reason == "incompatible" and not loaded.recovered and not p.save(slot) and
			FileAccess.get_file_as_bytes(path) == foreign and FileAccess.get_file_as_bytes(path + ".bak") == backup and
			p.d == original, "unknown version protected despite valid backup " + str(version))
	check(FileAccess.get_file_as_bytes(campaign_path) == campaign_bytes, "profile never modifies campaign file")
	var large := Profile.PREFIX + slot + "_size.save"
	file = FileAccess.open(large, FileAccess.WRITE)
	check(file.resize(Profile.MAX_BYTES + 1) == OK, "oversize fixture")
	file.close()
	check(p.load_profile(slot + "_size").reason == "corrupt", "refuse files over 16 MiB")
	print("STORAGE backup, bad bytes, incompatible schemas, size cap and isolated campaign passed")


func _initialize() -> void:
	var captured := TestLog.new()
	OS.add_logger(captured)
	_lost_creation()
	_resume_and_unlock()
	_new_and_retry()
	_fog_clear()
	_creation_identity()
	_archer_conditions()
	_legacy()
	_retention()
	_storage()
	for base in [Profile.PREFIX + slot, Store.PREFIX + slot, Profile.PREFIX + slot + "_limit", Profile.PREFIX + slot + "_size"]:
		for suffix in ["",".tmp",".bak",".bad"]:
			var path: String = base + ".save" + suffix
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	OS.remove_logger(captured)
	check(captured.problems == 0, "no script errors or warnings")
	print("ARMY_V07 checks=", checks, " failures=", failures)
	quit(int(failures > 0))
