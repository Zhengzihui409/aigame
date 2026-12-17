extends SceneTree
## 整章路线只经过玩家能发出的指令。另用可控的小规模遭遇覆盖精确的同拍边界。
const Campaign = preload("res://army/sim/army_campaign.gd")
const City = Campaign.City
const Battle = Campaign.Battle
const Forge = Campaign.Forge
const Units = Campaign.Units
const Waves = Campaign.Waves
const Chapters = Campaign.Chapters
const C = Campaign.C
const Profile = preload("res://army/sim/army_profile.gd")
const Store = preload("res://army/sim/army_store.gd")
const V08 = preload("res://army/tests/v08_fixture.gd")
const V09 = preload("res://army/tests/v09_fixture.gd")
const FOG := "fog_valley"
const A := ["n0","n1a","n2a","n3"]
const B := ["n0","n1b","n2b","n3"]
const CHOICES := ["","relic","event","enemy_choice","relic","event","relic","event","relic",""]
var slot := "v10_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0
var wins := 0
var resumes := 0
var profile := Profile.new()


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
	var snapshot := c.snapshot()
	var copy := Campaign.new()
	if not Store.save(snapshot, slot):
		check(false, "save %d %s" % [c.d.wave_index,c.d.phase])
		return c
	var read := Store.load_run(slot)
	check(read.ok and not read.recovered and copy.restore(read.snapshot), "read primary slot")
	if copy.battle:
		check(copy.battle.paused and copy.battle.state_hash() == c.battle.state_hash(), "paused with exact combat hash")
		copy.battle.paused = false
	check(copy.snapshot() == snapshot, "cold restore unchanged " + c.d.phase)
	resumes += 1
	return copy


func _plans() -> void:
	for rules in [8,9]:
		var old := Chapters.generate_map(FOG,1214,rules)
		check(hash(old) == 327946822 and old.total_waves == 8, "published map hash v%d" % rules)
	for seed_value in range(1,33):
		var map := Chapters.generate_map(FOG,seed_value)
		check(map.total_waves == 10 and map.total_stages == 4 and map.nodes.size() == 6, "ten waves")
		for id in map.nodes:
			var node: Dictionary = map.nodes[id]
			check(node.wave_count == [2,3,3,2][node.depth] and node.wave_count == node.wave_seeds.size()
				and node.stage_boss == Chapters.STAGE_BOSS.get(id,"") and
				node.blueprint_reward == ("furnace" if node.depth == 1 else ""), "node " + id)
			for i in range(1,node.wave_count+1):
				var wave := Waves.chapter_wave(FOG,id,i,seed_value)
				var moon := Waves.chapter_wave(FOG,id,i,seed_value,10,"blood_moon")
				check(wave.wave_index == [0,2,5,8][node.depth]+i and wave.stage_wave == i and
					wave.stage_waves == node.wave_count and wave.enemy_seed == node.wave_seeds[i-1] and
					moon.threat_budget == ceili(wave.threat_budget * 1.2), "position and budget")
				for plan in [wave, moon]:
					var last := [-1,-1]
					var spent := 0
					var bosses := 0
					var valid := true
					for row in plan.plan:
						valid = valid and row.count > 0 and row.plan_tick > last[row.lane] and row.plan_tick < plan.time_limit_ticks
						last[row.lane] = row.plan_tick
						spent += Waves.THREAT[row.kind] * row.count
						if row.kind in Units.BOSSES:
							bosses += row.count
							valid = valid and row.kind == node.stage_boss and row.kind == plan.boss_kind and row.lane == plan.boss_lane
					check(valid and last.min() >= 0 and spent == plan.threat_spent and spent <= plan.threat_budget and
						bosses == int(plan.wave_index in [5,8,10]), "ordered two-lane plan " + plan.stage_wave_key)
	var trial := City.initial_state("default","warden",true,"blood_moon")
	check(trial.buildings.hall.income == 19 and City.confirm_build(trial,0,"mine").after.income == 10 and
		trial.income == 29 and City.valid(trial), "blood moon income includes mine")
	var c := Campaign.new()
	var original := c.snapshot()
	check(not c.start(1214,"default",FOG,"warden",true,"bad") and original == c.snapshot(), "unknown difficulty refused")


func _choice(c: Campaign, pick: String) -> void:
	var offer := c.extra_choice()
	check(offer.kind == CHOICES[c.d.wave_index-1] and offer.resolved == (offer.kind == ""), "one scheduled choice")
	match offer.kind:
		"relic":
			check(offer.options.size() == 3 and c.choose_relic(offer.options[0]).ok, "relic draft")
		"event":
			if "take" in offer.options:
				var gift := c.resolve_event("take")
				check(gift.ok and c.d.city.materials[gift.material_id].organ == offer.organ and not c.resolve_event("take").ok, "supply once")
			else:
				check(c.resolve_event("skip").ok, "decline event")
		"enemy_choice":
			var standard: Dictionary = offer.options[0]
			var elite: Dictionary = offer.options[1]
			check(offer.wave_index == 4 and standard.option_id == "standard" and elite.option_id == "elite" and
				standard.wave == c.d.wave and standard.bounty_gold == 0 and not standard.guaranteed_remains and
				elite.bounty_gold == 6 and elite.guaranteed_remains and elite.threat_budget == ceili(standard.threat_budget * 1.2)
				and elite.template_id != standard.template_id and elite.counts.size() == 2 and
				elite.counts.has_all(Waves.ELITE_WEIGHTS[c.d.current_node].keys()), "transparent dossiers")
			var before := c.snapshot()
			offer.options.clear()
			check(not c.choose_enemy("unknown").ok and before == c.snapshot(), "no mutation or reroll")
			for option in ["standard","","deploy"]:
				var copy := Campaign.new()
				check(copy.restore(before), "fork dossier")
				if option == "deploy":
					check(copy.start_battle() and copy.d.roguelike.choice.result.skipped and copy.battle.d.wave == standard.wave,
						"implicit skip")
				else:
					check(copy.choose_enemy(option).ok and not copy.choose_enemy("elite").ok, "cannot switch")
				check(_resume(copy).d.wave == standard.wave, "standard or skipped")
			var bad := before.duplicate(true)
			bad.roguelike.choice.options[1].bounty_gold += 1
			bad.city.roguelike = bad.roguelike
			check(not Campaign.new().restore(bad), "reject modified preview")
			var fork := Campaign.new()
			check(fork.restore(before) and fork.choose_enemy("elite").ok and fork.start_battle(), "fork elite encounter")
			fork.battle.d.camp_hp = 0
			fork.battle.step()
			check(fork.commit_battle_result() and fork.d.history.back().kills == 0 and fork.d.history.back().bounty_gold == 6
				and fork.d.reward.remains[0].uid == 0 and fork.d.reward.remains[0].kind in elite.counts, "zero-kill contract reward")
			check(fork.restore(before) and fork.choose_enemy("elite").ok and fork.start_battle(), "fork elite loss")
			fork.d.city.gate_hp = 0
			fork.battle.step()
			check(fork.commit_battle_result() and fork.d.history.back().gold_income == 0 and fork.d.history.back().bounty_gold == 0
				and fork.d.reward.is_empty() and _resume(fork).d.phase == Campaign.CAMPAIGN_LOSS, "no bounty for defeat")
			check(c.choose_enemy(pick).ok and c.d.wave == (elite.wave if pick == "elite" else standard.wave)
				and not c.choose_enemy("").ok, "lock and update scout")


func _recruit(c: Campaign) -> String:
	var choices: Array = c.d.reward.choices
	if c.d.wave_index > 5:
		for kind in choices:
			if kind not in profile.d.discoveries.units:
				return c.choose_unit(kind).card_id
	for kind in ["archer","skeleton","wolf","bat","spider"]:
		if kind in choices:
			return c.choose_unit(kind).card_id
	return c.choose_unit(choices[0]).card_id


func _prepare(c: Campaign, n: int, card_id: String) -> void:
	var s: Dictionary = c.d.city
	if n <= 2:
		if n == 2:
			check(City.confirm_build(s,1,"barrack").ok, "fourth barrack")
		check(Forge.assign(s,n+1,card_id) and Forge.set_main_lane(s,n+1,2-n), "reinforce both lanes")
	elif n <= 5:
		# 每营只添一个器官。优先弓手，以实战解锁下局起手。
		for kind in ["archer","skeleton","wolf","spider","bat"]:
			var index: int = s.barracks.find_custom(func(b): return s.cards[b.card_id].kind == kind and \
				s.cards[b.card_id].grafts.is_empty() and s.cards[card_id].kind != kind)
			if index >= 0:
				check(c.confirm_fusion(s.barracks[index].card_id,card_id).ok, "graft recruited ally")
				break
	if n == 5:
		check(City.confirm_build(s,2,"furnace").ok and s.furnace_mana == 1 and s.furnace_cap == 12, "construct unlocked furnace")
	elif n in [6,7]:
		check(City.confirm_upgrade(s,"plot_2").ok and s.furnace_mana == n-4, "furnace upgrades")
	elif n > 2:
		City.confirm_upgrade(s,"barrack_%d" % ((n-3)%4))
	while City.preview_repair(s).ok:
		City.confirm_repair(s)


func _on_battle_step(_c: Campaign, _tick: int) -> void:
	pass


func _route(path: Array, seed_value: int, diff: String, pick: String, rules := 10) -> void:
	var c: Campaign = Campaign.start_chapter(FOG,seed_value,profile.d.selected_starter,profile.d.selected_lord,true,diff,rules)
	var first: Dictionary = c.d.wave.duplicate(true)
	check(c.d.rules_version == rules and c.d.difficulty == diff, "chapter entry")
	check(City.preview_build(c.d.city,2,"furnace") == {"ok":false,"reason":"需先取得蓝图"}, "blueprint required")
	var enrage := 0
	for n in range(1,11):
		c = _resume(c)
		var wave: Dictionary = c.d.wave
		check(c.d.wave_index == n and wave.wave_index == n and c.d.stage_wave == wave.stage_wave and
			c.d.current_node == path[c.d.stage_index-1], "stage cursor")
		_choice(c,pick)
		if n == 4:
			c = _resume(c)
		profile.sync_campaign_progress(c.d)
		if rules >= C.SUPPLY_RULES:
			for i in c.d.city.barracks.size():
				var lane: int = wave.boss_lane if wave.boss_lane >= 0 and i != 1 else i%2
				Forge.set_main_lane(c.d.city,i,lane)
		check(c.start_battle(), "start battle")
		if n == 1:
			check(c.battle.confirm_build(0,"barrack").ok, "build during battle")
		var guard_count := 0
		var reinforcements := 0
		for tick in 4000:
			if c.battle.d.result != "":
				break
			if rules == 10 and n in [8,10] and tick >= 80 and tick % 60 == 20:
				var s: Dictionary = c.d.city
				var index: int = s.barracks.find_custom(func(b): return s.cards[b.card_id].kind == "archer")
				var id: String = s.barracks[index if index >= 0 else 1].card_id
				if c.battle.issue_summon(id, wave.boss_lane, C.NEAR_END).ok:
					reinforcements += 1
			_on_battle_step(c,tick)
			for event in c.battle.step():
				if event.type == "boss_enrage":
					enrage += 1
				elif event.type == "boss_summon":
					guard_count += event.uids.size()
			if tick == 300:
				c = _resume(c)
		if c.battle.d.result == "":
			check(false, "unresolved " + wave.stage_wave_key)
			return
		var gold: int = c.d.city.gold
		check(c.commit_battle_result() and not c.commit_battle_result(), "exactly one settlement")
		var r: Dictionary = c.d.history.back()
		print("ROUTE ",path[1]," ",diff," ",n," ",r.stage_wave_key," ",r.template_id," ",r.result,
			" tick=",r.tick," kills=",r.kills," gate=",r.gate_hp," gold=",c.d.city.gold," mana=",r.mana,
			" summons=",reinforcements," guards=",guard_count," furnace=",r.furnace_mana_gained," trophy=",r.stage_trophy_gold," bounty=",r.bounty_gold)
		check(r.result.begins_with("VICTORY") and r.plan_total == r.kills + r.withdrawn + r.cancelled_enemies
			and c.d.city.gold == gold + r.gold_income, "native ledger and payout")
		if c.d.phase == Campaign.CAMPAIGN_LOSS:
			return
		check(r.stage_trophy_gold == {5:8,8:10}.get(n,0) and r.bounty_gold == (6 if n == 4 and pick == "elite" else 0)
			and r.gold_income == r.roguelike.income_after + r.stage_trophy_gold + r.bounty_gold and
			r.blueprint_unlocked == ("furnace" if n == 5 else "") and c.d.city.blueprints == (["furnace"] if n >= 5 else []), "stage prizes")
		if n in [5,8,10]:
			check(r.result == Battle.VICTORY_BOSS and r.boss_dead and c.d.meta_log.enemy_seen[r.boss_kind] == 1 and
				c.d.meta_log.enemy_kills[r.boss_kind] == 1, "target and boss counted once")
		elif n == 7:
			check(r.result == (Battle.VICTORY_HOLD if path == B else Battle.VICTORY_SIEGE), "branch objective")
		c = _resume(c)
		if n == 10:
			break
		if n in [5,8]:
			var invalid := c.snapshot()
			invalid.city.blueprints.clear()
			check(not Campaign.new().restore(invalid), "lost blueprint rejected")
			invalid = c.snapshot()
			invalid.history.back().stage_trophy_gold += 1
			check(not Campaign.new().restore(invalid), "changed payout rejected")
			var trophy: Dictionary = c.d.reward.remains[0]
			check(trophy.kind == Chapters.STAGE_BOSS[c.d.current_node] and trophy.revive_kind == Units.REMAINS[trophy.kind][0]
				and trophy.pool == Units.REMAINS[trophy.kind][1] and trophy.pool.size() == 3 and
				c.preview_remains(trophy.id,"revive").revive_kind == trophy.revive_kind, "exclusive remains")
		if n == 4 and pick == "elite":
			check(not c.d.reward.remains.is_empty() and c.d.reward.remains[0].kind in Waves.ELITE_WEIGHTS[c.d.current_node]
				and c.d.reward.remains[0].uid > 0, "elite kill drops")
		var card_id := _recruit(c)
		if not c.d.reward.remains.is_empty():
			c.confirm_remains(c.d.reward.remains[0].id,"extract")
		check(c.finish_reward(true), "reward")
		if n in [2,5,8]:
			c = _resume(c)
			var id: String = path[c.d.stage_index]
			var quote := c.preview_node(id)
			check(quote.waves.size() == quote.node.wave_count and c.choose_node(id).ok and c.d.wave == quote.waves[0], "full route preview")
		_prepare(c,n,card_id)
	check(c.d.phase == Campaign.CAMPAIGN_WIN and c.d.roguelike.relics.size() == 4 and c.d.roguelike.seen_events.size() == 3
		and c.d.report.stages_cleared == "4/4" and c.d.report.route == path and enrage == 1, "finished chapter and enrage")
	var receipt := profile.settle_campaign(c.d)
	check(receipt.record.rules_version == rules and receipt.record.difficulty == diff and receipt.record.bosses_defeated.size() == 3 and receipt.record.furnace_built and
		profile.settle_campaign(c.d).already_settled and receipt.new_difficulties == (["blood_moon"] if wins == 0 else []), "profile receipt")
	wins += 1
	print("WIN ",path," seed=",seed_value," ", diff," ticks=", c.d.report.total_ticks," kills=",c.d.report.kills,
		" events=",c.d.roguelike.seen_events," relics=",c.d.roguelike.relics," medals=",receipt.new_medals)
	var key: String = c.d.run_id
	check(c.retry() and c.d.rules_version == rules and key != c.d.run_id and c.d.wave == first and c.d.run_seed == seed_value and c.d.difficulty == diff
		and c.d.starter_id == receipt.record.starter_id and c.d.lord_id == receipt.record.lord_id and c.d.city.blueprints.is_empty(), "fresh same-seed retry")


func _isolated(wave: Dictionary) -> Battle:
	var city := City.initial_state()
	for slot_index in 2:
		Forge.assign(city,slot_index,"")
	var b := Battle.new(city,wave)
	b.d.wave.plan.clear()
	return b


func _find(events: Array, type: String) -> Dictionary:
	for event in events:
		if event.type == type:
			return event
	return {}


func _boss_mechanics() -> void:
	for id in ["n1a","n1b","n2a","n2b","n3"]:
		var wave := Waves.chapter_wave(FOG,id,2 if id == "n3" else 3,1214,10,"blood_moon")
		var b := _isolated(wave)
		var kind: String = wave.boss_kind
		check(wave.boss_name == Units.DEFS[kind].name and wave.objective == ("kill_monarch" if id == "n3" else "kill_boss"),
			"boss intel " + kind)
		b.d.wave.plan = wave.plan.filter(func(row): return row.kind == kind)
		b.d.tick = 12*C.TICK_HZ
		b.step()
		var boss: Dictionary = b.d.units[0]
		check(boss.is_boss and boss.kind == kind and boss.hp == ceili(C.STATS[kind][0]*1.2), "boss health " + kind)
		var lane: int = boss.lane
		if id == "n3":
			_enrage(b,boss)
			continue
		if id == "n2a":
			check(boss.organs == ["iron_plate","thorn_shell"], "colossus defenses")
			var due: int = boss.slam_tick
			b.d.tick = due - 24
			var warning := _find(b.step(),"boss_warning")
			check(warning.due_tick == due and warning.radius == C.SLAM_RADIUS and warning.uid == boss.uid, "1.2 second warning")
			var ally := b._spawn(Units.stats("iron_guard"),lane,boss.x,false,0)
			b.d.tick = due
			var slam := _find(b.step(),"boss_slam")
			check(slam.x == warning.x and slam.y == warning.y and ally.uid in slam.targets and slam.amount == C.SLAM_DAMAGE,
				"hit at announced position")
			continue
		if id == "n1b":
			var ally := b._spawn(Units.stats("iron_guard"),lane,boss.x-120,false,0)
			var events := b.step()
			check(_find(events,"web_root").target == ally.uid and _find(events,"poison_apply").target == ally.uid
				and boss.reach > C.MELEE, "poison and web on ranged strike")
		if id == "n1a":
			check(boss.speed >= 100 and boss.reach == C.MELEE and "wolf_fang" in boss.organs, "wolf bite")
		var wounded := []
		if id == "n2b":
			check(boss.organs == ["soul_siphon","frost_touch"], "lich abilities")
			for i in 2:
				var soldier := b._spawn(Units.stats("bone_guard"),lane,boss.x,true,0)
				soldier.hp = 1
				wounded.append(soldier)
		var period := (11 if id == "n1b" else 10) * C.TICK_HZ
		var guard: String = {"n1a":"wolf","n1b":"enemy_spider","n2b":"bone_guard"}[id]
		for call_index in range(1,5):
			b.d.tick = 12*C.TICK_HZ + call_index*period - 1
			check(_find(b.step(),"boss_summon").is_empty(), "no early guards")
			var events := b.step()
			var summon := _find(events,"boss_summon")
			if call_index == 4:
				check(summon.is_empty() and boss.calls == 3, "summon limit")
				break
			check(summon.kind == guard and summon.uids.size() == 2 and summon.uid == boss.uid, "timed guards " + kind)
			if id == "n2b" and call_index == 1:
				check(wounded[0].hp == 37 and wounded[1].hp == 37 and _find(events,"siphon_heal").amount == 36, "area healing")
			var damage := {}
			for unit in b.d.units:
				if unit.uid in summon.uids:
					check(unit.is_summoned_minion and unit.parent_uid == boss.uid, "summon attribution")
					damage[unit.uid] = unit.hp
			b._casualties(damage)
			check(b.d.report.kills == 0 and b.d.report.kill_mana == 0 and b.d.report.defeated.is_empty(), "no guard farming")
	var other := _isolated(Waves.chapter_wave(FOG,"n1a",3,1214))
	var wrong := other._spawn(Units.stats("boss_monarch"),0,700,true,0)
	other._casualties({wrong.uid:wrong.hp})
	other.step()
	check(not other.d.report.boss_dead and other.d.result == "", "wrong boss cannot complete objective")
	for legacy in [Waves.fog_wave(5), Waves.chapter_wave(FOG,"n3",2,1214,8), Waves.chapter_wave(FOG,"n3",2,1214,9)]:
		var b := _isolated(legacy)
		var king := b._spawn(Units.stats("boss_monarch"),0,700,true,0)
		king.hp = 1
		b.step()
		check(not king.has("enraged") and b.d.units.size() == 1 and king.cooldown == 28, "legacy monarch")


func _enrage(b: Battle, king: Dictionary) -> void:
	king.hp = ceili(king.initial_max_hp * 0.5) + 1
	b.step()
	check(not king.enraged, "king above half")
	b.events = []
	b._casualties({king.uid:1})
	var event := _find(b.events,"boss_enrage")
	check(king.enraged and event.uid == king.uid and event.lane == king.lane and event.x == king.x and event.y == king.y
		and king.cooldown == 21 and king.slam_tick == b.d.tick + 75, "enrage at exactly half")
	for lane in 2:
		var guards: Array = b.d.units.filter(func(u): return u.kind == "bone_guard" and u.lane == lane and u.is_summoned_minion)
		check(guards.size() == 2, "two guards per lane")
	var cold := Battle.new()
	check(cold.restore(b.snapshot()) and cold.state_hash() == b.state_hash(), "resume angry king")
	cold.paused = false
	cold.d.tick = king.slam_tick
	var events := cold.step()
	check(_find(events,"boss_enrage").is_empty() and cold.d.units.size() == 5 and
		_find(events,"boss_slam").radius > C.SLAM_RADIUS and cold.d.units[0].slam_tick == king.slam_tick + 75,
		"enrage once with shorter slam period")


func _hold() -> void:
	var wave := Waves.chapter_wave(FOG,"n2b",2,1214)
	check(wave.name == "永夜死守" and wave.objective == "hold_gate" and wave.wave_type == "timed_hold" and
		wave.camp_invulnerable and wave.time_limit_ticks == 1100 and wave.plan.back().plan_tick == 960 and
		wave.scout == "55 秒内守住城门，撑过双路亡灵猛攻。", "timed hold intel")
	var b := _isolated(wave)
	b.d.lanes[0].post_hp = 0
	b._batch(Units.stats("wolf"),0,C.CAMP_X,"auto",1)
	b.step()
	check(b.d.camp_hp == wave.camp_hp and _find(b.events,"camp_hit").is_empty(), "cannot damage sanctuary")
	b.d.camp_hp = 0
	for i in range(1,1099):
		b.step()
	check(b.d.result == "" and b.d.tick == 1099, "no breach or early clear")
	b.step()
	check(b.d.result == Battle.VICTORY_HOLD and b.d.tick == 1100, "55 second victory")
	for tick in [50,1099]:
		b = _isolated(wave)
		b.d.tick = tick
		b.d.city.gate_hp = 1
		b._spawn(Units.stats("bone_guard"),1,C.GATE_X,true,0)
		b.step()
		check(b.d.city.gate_hp == 0 and b.d.result == Battle.DEFEAT, "gate takes precedence")


func _furnace() -> void:
	var s := City.initial_state()
	s.gold = 150
	check(not City.confirm_build(s,0,"furnace").ok and s.gold == 150, "no blueprint no payment")
	s.blueprints.append("furnace")
	check(City.confirm_build(s,0,"furnace").cost == 18 and City.confirm_upgrade(s,"plot_0").cost == 22
		and City.confirm_upgrade(s,"plot_0").cost == 26 and not City.confirm_upgrade(s,"plot_0").ok, "furnace prices")
	var b := Battle.new(s, Waves.chapter_wave(FOG,"n2b",1,1214))
	check(b.confirm_build(1,"furnace").ok and b.d.city.furnace_cap == 40 and b.d.city.furnace_mana == 4, "stacked combat build")
	b.d.city.mana = 0
	var fading := b._spawn(Units.stats("spider"),0,100,false,0)
	fading.current_max_hp = 0
	var child := b._spawn(Units.stats("bone_thrall"),0,100,false,0)
	b._casualties({child.uid:100})
	check(b.d.furnace_mana_gained == 0 and b.d.city.mana == 0 and _find(b.events,"despawn").uid == fading.uid, "decay and minions")
	for i in 11:
		b.events = []
		var u := b._spawn(Units.stats("spider"),1,221,false,0)
		b._casualties({u.uid:100})
		var event := _find(b.events,"furnace_distill")
		if i < 10:
			check(event.amount == 4 and event.x == u.x and event.y == u.y and event.lane == 1, "return event")
		else:
			check(event.is_empty(), "no zero gain event")
	check(b.d.furnace_mana_gained == 40 and b.d.city.mana == 40, "per-wave cap")
	b._batch(Units.resolve_card(Units.card("fixture","skeleton")),0,C.GATE_X,"auto",2)
	b._finish(Battle.VICTORY_DEFEND)
	check(b.d.furnace_mana_gained == 40 and b.d.city.mana == 40 + b.d.report.recycle.received, "recycle only")
	b = Battle.new(s, Waves.chapter_wave(FOG,"n2b",1,1214))
	b.d.city.mana = b.d.city.mana_cap - 1
	var u := b._spawn(Units.stats("spider"),0,220,false,0)
	b._casualties({u.uid:100})
	check(b.d.city.mana == b.d.city.mana_cap and b.d.furnace_mana_gained == 1 and
		_find(b.events,"furnace_distill").amount == 1, "storage cap and actual gain")
	b.d.city.mana = 0
	b._batch(Units.resolve_card(Units.card("fixture","skeleton")),0,C.GATE_X,"auto",2)
	b._finish(Battle.VICTORY_DEFEND)
	check(b.d.furnace_mana_gained == 1 and b.d.city.mana == b.d.report.recycle.received, "uncapped recycle does not distill")


func _collection() -> void:
	var found := profile.atlas_counts()
	print("DISCOVERED after 3 runs ",found," ",profile.d.discoveries.units)
	check(found.total == 35 and found.enemies == 13 and profile.d.medals.size() == 8
		and profile.d.medals.all(func(id): return Campaign.Starters.medals().has(id)), "eight medals and all actual enemies")
	for kind in Units.BOSSES:
		var counts: Dictionary = profile.d.discoveries.enemies[kind]
		check(counts.seen == counts.kills and counts.kills == (3 if kind == "boss_monarch" else (1 if kind in
			["boss_alpha_wolf","boss_iron_colossus"] else 2)), "no duplicate boss " + kind)
	check(profile.atlas_counts() == {"units":9,"organs":13,"enemies":13,"discovered":35,"total":35}, "all 35 items")
	var copy := Profile.new()
	check(profile.save(slot) and copy.load_profile(slot).ok and copy.d == profile.d and
		copy.d.selected_difficulty == "blood_moon" and copy.chapter_clears(FOG) == 3, "persistent trial and discoveries")
	var atlas := copy.codex_summary()
	for group in atlas.values():
		for item in group:
			check(item.discovered and item.has("name"), "every entry readable")
	print("PROFILE ",copy.atlas_counts()," medals=",copy.d.medals)


func _published_data(version: int, prefix: String) -> bool:
	# 可选的原引擎实档来自隔离归档，永不覆盖原槽位。无实档时同样跑已发布哈希和逐波时刻。
	var source := OS.get_environment("ARMY_V10_LEGACY_DIR")
	if source.is_empty():
		return false
	var file := prefix.trim_prefix("user://") + "old%d.save" % version
	var bytes := FileAccess.get_file_as_bytes(source.path_join(file))
	check(not bytes.is_empty(), "historical bytes " + file)
	var f := FileAccess.open(prefix + slot + ".save", FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return true


func _old_profile(version: int, run: Dictionary) -> void:
	var original := Profile.new()
	if not run.is_empty():
		original.settle_campaign(run)
	var archive := original.d.duplicate(true)
	for key in ["unlocked_difficulties","selected_difficulty"]:
		archive.erase(key)
	if version < 9:
		archive.erase("selected_lord")
		archive.unlocked_lords = []
	for record in archive.runs:
		for key in ["difficulty","new_difficulties","bosses_defeated","furnace_built"]:
			record.erase(key)
		if version < 9:
			record.erase("lord_id")
			record.erase("new_lords")
	var path := Profile.PREFIX + slot + ".save"
	if not _published_data(version,Profile.PREFIX):
		var f := FileAccess.open(path,FileAccess.WRITE)
		var bytes := var_to_bytes(archive)
		f.store_buffer(Profile.Storage._digest(bytes))
		f.store_buffer(bytes)
		f.close()
	var digest := FileAccess.get_sha256(path)
	var p := Profile.new()
	var read := p.load_profile(slot)
	check(read.ok and not read.recovered and FileAccess.get_sha256(path) == digest, "non-destructive schema 1 load")
	check(p.d.selected_difficulty == "normal" and p.select_difficulty("blood_moon") == (version >= 8)
		and p.d.stats.wins == int(version >= 8), "only a chapter win unlocks blood moon")
	if version >= 8:
		var record: Dictionary = p.d.runs[0]
		check(record.route == A and record.outcome == "win" and record.difficulty == "normal" and
			record.new_difficulties.is_empty() and record.waves_cleared == 8 and record.bosses_defeated == ["boss_monarch"],
			"old victory retained")
		if record.run_id == run.run_id:
			check(p.settle_campaign(run).already_settled and p.d.stats.wins == 1, "old receipt idempotent")
	var copy := Profile.new()
	check(p.save(slot) and copy.load_profile(slot).ok and p.d == copy.d, "migrated profile round trip")


func _legacy(version: int) -> void:
	var old := V08.chapter(1214) if version == 8 else V09.chapter(1214)
	var identity := old.duplicate(true)
	identity.erase("run_id")
	check(hash(identity) == (28031215 if version == 8 else 1129664442), "published schema 2 initial v%d" % version)
	var c := Campaign.new()
	var path := Store.PREFIX + slot + ".save"
	if not _published_data(version, Store.PREFIX):
		check(Store.save(old,slot), "fixture saved")
	var digest := FileAccess.get_sha256(path)
	var read := Store.load_run(slot)
	check(read.ok and not read.recovered and c.restore(read.snapshot) and FileAccess.get_sha256(path) == digest,
		"load intact old slot")
	check(c.d.rules_version == version and c.d.chapter_map.total_waves == 8, "legacy version and length")
	var expected := [570,605,648,750,644,658,840,534] if version == 8 else [642,603,528,554,632,626,771,665]
	if c.d.phase == Campaign.BATTLE:
		check(c.battle.paused and c.battle.d.tick == 130, "historical checkpoint")
		if version == 9:
			check(c.battle.state_hash() == "693f647dd4d0871bea17a3f1464a751ea602ea0de4a38dc789f193c8c279ebe2", "V0.9 combat hash")
		c.battle.paused = false
	else:
		City.confirm_build(c.d.city,0,"mine")
	for i in 8:
		if c.d.phase == Campaign.PREP:
			if c.extra_choice().kind == "relic":
				c.choose_relic(c.extra_choice().options[0])
			check(c.start_battle(), "legacy start")
		c = _resume(c)
		for tick in 3600:
			if c.battle.d.result != "":
				break
			c.battle.step()
		check(c.commit_battle_result() and c.d.history.back().tick == expected[i] and c.d.history.back().result.begins_with("VICTORY"),
			"exact v%d published tick %d" % [version,expected[i]])
		if c.d.phase != Campaign.REWARD:
			break
		var card: String = c.choose_unit("archer" if i == 0 else c.d.reward.choices.front()).card_id
		c.finish_reward(true)
		if c.d.phase == Campaign.MAP:
			c.choose_node(A[c.d.stage_index])
		if i < 2:
			check(City.confirm_build(c.d.city,i+1,"barrack").ok and Forge.assign(c.d.city,i+2,card)
				and Forge.set_main_lane(c.d.city,i+2,1-i), "legacy add barracks")
		elif i < 6:
			City.confirm_upgrade(c.d.city,"barrack_%d" % (i-2))
	check(c.d.phase == Campaign.CAMPAIGN_WIN and c.d.history.size() == 8 and c.d.city.blueprints.is_empty(), "legacy victory")
	c = _resume(c)
	var p := Profile.new()
	check(p.settle_campaign(c.d).new_difficulties == ["blood_moon"] and p.settle_campaign(c.d).already_settled and
		p.d.stats.wins == 1 and "stage_hunter" not in p.d.medals, "legacy win unlocks once")
	_old_profile(version,c.d)
	print("LEGACY v",version," archive=",not OS.get_environment("ARMY_V10_LEGACY_DIR").is_empty()," ticks=",expected," win and profile migration")


func _initialize() -> void:
	var logger := TestLog.new()
	OS.add_logger(logger)
	_plans()
	_boss_mechanics()
	_hold()
	_furnace()
	check(profile.d.unlocked_difficulties == ["normal"] and not profile.select_difficulty("blood_moon"), "locked difficulty")
	_route(A,1184898622,"normal","elite")
	_route(B,1214,"normal","elite")
	check(profile.select_lord("harbinger") and profile.select_starter("archer_vanguard") and profile.select_difficulty("blood_moon"), "select trial")
	_route(B,1214,"blood_moon","standard")
	_collection()
	_old_profile(7,{})
	_legacy(8)
	_legacy(9)
	OS.remove_logger(logger)
	check(logger.problems == 0 and wins == 3, "no warnings or script errors")
	for prefix in [Profile.PREFIX,Store.PREFIX]:
		for suffix in ["",".tmp",".bak",".bad"]:
			var path: String = prefix + slot + ".save" + suffix
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	print("ARMY_V10 checks=",checks," failures=",failures," wins=",wins," resumes=",resumes)
	quit(int(failures > 0))
