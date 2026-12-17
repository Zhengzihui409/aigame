extends "res://army/tests/check_supply.gd"
const T = Battle.Tactics
const Waves = Campaign.Waves


func _game(lord: String) -> Campaign:
	var c := Campaign.new(1214,"default","fog_valley",lord)
	check(c.start_battle(),"start "+lord)
	for i in 60:
		c.battle.step()
	return c


func _warden() -> void:
	var c := _game("warden")
	var b := c.battle
	var ally := Battle.Flags.unit(b.d,1)
	var lane: int = ally.lane
	var t := {"lane":lane,"x":ally.x}
	var before := b.state_hash()
	check(T.preview(b.d,t).ok and b.state_hash()==before,"read-only preview")
	check(not b.issue_skill({"lane":1,"x":NAN}) and not b.issue_skill({"lane":lane,"x":750.0}),"invalid position")
	check(b.issue_skill(t) and not b.issue_skill(t),"once pending")
	var mana: int = b.d.city.mana
	c = reload_run(c)
	b = c.battle
	var tick: int = b.d.tick
	check(b.step().is_empty() and b.d.tick==tick and not b.d.skill.used,"paused pending")
	b.paused = false
	var ev := b.step()
	check(b.d.skill.used and b.d.skill.until==tick+80 and b.d.city.mana==mana and ev.any(func(e):return e.type=="lord_skill"),"commit free")
	ally = Battle.Flags.unit(b.d,1)
	var hits := {}
	check(b._hit(ally,50,hits)==30 and hits[1]==30,"inside barrier")
	var far := ally.duplicate()
	far.x += 112
	check(b._hit(far,50,{})==50,"outside")
	var foe := Units.stats("bone_guard")
	foe.merge({"uid":-1,"lane":lane,"frost_until":0})
	b._building_hit(foe,"gate")
	check(b.d.city.gate_hp==C.GATE_HP-foe.damage,"gate unprotected")
	ally.stable_ticks_left = 0
	ally.age = ally.stable_ticks+19
	b._decay(ally)
	check(ally.current_max_hp<ally.initial_max_hp,"still decays")
	c = reload_run(c)
	b = c.battle
	check(b.d.skill.used and not b.issue_skill(t),"used restored")
	b.paused = false
	while b.d.tick<tick+80 and not b.d.result:
		b.step()
	check(not T.protected(b.d,ally) and not b.issue_skill(t),"expiry no reset")
	var bad := b.snapshot()
	bad.battle.skill.used = false
	check(not Battle.new().restore(bad),"reject reset")
	c = _game("warden")
	b = c.battle
	b.d.lanes[0].control_x = 440.0
	check(b.issue_skill({"lane":0,"x":400.0}),"valid initially")
	b.d.lanes[0].control_x = 220.0
	check(b.step().any(func(e):return e.type=="skill_lost") and not b.d.skill.used,"control lost")


func _team(lord: String) -> void:
	var c := _game(lord)
	var b := c.battle
	var a := Battle.Flags.unit(b.d,1)
	var f: int = a.flag
	var t := {"flag":f}
	check(b.issue_skill(t),"team order")
	for u in b.d.units:
		if u.get("flag")==f:
			u.joining = true
	check(b.step().any(func(e):return e.type=="skill_lost") and not b.d.skill.used,"empty target")
	a.joining = false
	a.hp = 40
	a.current_max_hp = 100
	a.ready_tick = b.d.tick+12
	a.root_until = b.d.tick+2
	var x: float = a.x
	var tick: int = b.d.tick
	var age: int = a.age
	var stable: int = a.stable_ticks_left
	check(b.issue_skill(t),"retry")
	var friend := b._spawn(Units.stats("skeleton"),a.lane,a.x,false,a.batch_id)
	friend.flag = f
	friend.hp = 5
	var child := b._spawn(Units.stats("bone_thrall"),a.lane,a.x,false,a.batch_id,a.uid)
	child.flag = f
	child.hp = 5
	var event: Dictionary = b.step().filter(func(e):return e.type=="lord_skill").front()
	check(friend.uid in event.ids and a.uid in event.ids,"membership at step")
	var late := b._spawn(Units.stats("skeleton"),a.lane,a.x,false,a.batch_id)
	late.flag = f
	late.hp = 5
	b.step()
	check(not late.has("horn_until") and not late.has("stitch_until") and late.hp==5,"no retroactive gains")
	check(a.x==x and a.ready_tick==tick+12,"root and cooldown intact")
	if lord=="stitcher":
		check(a.age==age and a.stable_ticks_left==stable and a.hp==60 and a.current_max_hp==100 and child.hp==5 and child.uid not in event.ids,"heal and freeze")
		check(friend.hp==30,"second heal")
	else:
		check(b._cooldown(a)==15 and a.cooldown==18,"attack frequency")
		b.step()
		check(is_equal_approx(a.x-x,a.speed*C.STEP*1.35),"speed")
		var guard := b._spawn(Units.stats("armored"),a.lane,a.x+17,true,1)
		var rear := b._spawn(Units.stats("archer"),a.lane,a.x+110,true,1)
		a.temporary = {"command":"FOCUS","target":rear.uid,"lane":a.lane,"hold_x":rear.x}
		b.step()
		check(a.target==guard.uid and a.x<=guard.x-15,"horn blocked")
		a.erase("temporary")
		b.d.units.erase(guard)
		b.d.units.erase(rear)
	c = reload_run(c)
	b = c.battle
	b.paused = false
	a = Battle.Flags.unit(b.d,1)
	check(b.d.skill.used and b.d.skill.until==tick+100 and not b.issue_skill(t),"consumed persists")
	if lord=="stitcher":
		for k in 98:
			b.step()
		check(a.age==age and a.stable_ticks_left==stable,"freeze 100 steps")
		b.step()
		check(a.age==age+1,"resumes")


func _enemies() -> void:
	var c := _game("warden")
	var b := c.battle
	var d := b.d
	d.units.clear()
	var front := b._spawn(Units.stats("armored"),0,480.0,true,1)
	var rear := b._spawn(Units.stats("archer"),0,562.0,true,2)
	b._combat()
	check(rear.cover==front.uid and is_equal_approx(rear.x,562.0),"shield line")
	d.units.erase(front)
	b._combat()
	check(not rear.has("cover") and rear.x<562,"resume")
	d.units.clear()
	var wolf := b._spawn(Units.stats("wolf"),1,770.0,true,1)
	var exposed := b._spawn(Units.stats("archer"),1,240.0,false,2)
	b._combat()
	check(wolf.prey==exposed.uid and wolf.windup==d.tick+40 and wolf.x==770,"crouch before pounce")
	d.tick += 40
	b._combat()
	check(wolf.x<770 and wolf.target==exposed.uid,"cut")
	var guard := b._spawn(Units.stats("skeleton"),1,wolf.x-20,false,2)
	b._combat()
	check(not wolf.has("prey") and wolf.target==guard.uid and wolf.x>guard.x,"intercept")
	var wave := Waves.chapter_wave("fog_valley","n1a",1,1184898622,13)
	check(wave.template_id=="feint_strike","feint")
	b = Battle.new(c.d.city,wave)
	d = b.d
	var raid := T.flank(d.wave)
	var due: int = raid.plan_tick
	for i in 70:
		b._suppress(raid.lane)
	check(raid.due_tick==due+70 and T.forecast(d.wave,0).row.due_tick==due+70 and wave.plan[raid.id].due_tick==due,"dynamic countdown")
	d.tick = raid.due_tick-C.SCOUT_LEAD
	var notices := 0
	var copy := Battle.new()
	for k in C.SCOUT_LEAD+2:
		for e in b.step():
			notices += int(e.type=="raid_warning")
		if k==4:
			check(copy.restore(b.snapshot()),"warning saved")
			copy.paused = false
		elif k>4:
			copy.step()
	check(notices==1 and raid.actual_tick==due+70 and copy.state_hash()==b.state_hash(),"warning once and on-time")
	var batch: Dictionary = d.batches.filter(func(r):return r.get("plan_id")==raid.id).front()
	check(batch.kind==raid.kind and batch.count==raid.count and batch.lane==raid.lane,"raid locked")
	print("FLANK ",raid," warning count=",notices)
	for seed_value in [1184898622,1214,11,49]:
		for node in ["n0","n1a","n1b","n2a","n2b","n3"]:
			for diff in ["normal","blood_moon"]:
				for n in [1,2,3]:
					for choice in ["standard","elite"]:
						var w := Waves.chapter_wave("fog_valley",node,n,seed_value,13,diff,choice)
						if not w:
							continue
						var cost := 0
						for r in w.plan:
							cost += Waves.THREAT[r.kind]*r.count
						check(cost==w.threat_spent and cost<=w.threat_budget,"locked budget")
						if node!="n0":
							check(w.plan==Waves.chapter_wave("fog_valley",node,n,seed_value,12,diff,choice).plan,"same plan")
						else:
							check(w.template_id in ["iron_wall","bone_tide"],"single tactic")


func _compare_teams() -> void:
	for lord in ["stitcher","harbinger"]:
		var c := Campaign.new(1184898622,"default","fog_valley",lord)
		check(c.start_battle(),"start comparison")
		var initial := c.battle.snapshot()
		for when in [-1,60,205,320]:
			var b := Battle.new()
			check(b.restore(initial),"same opening")
			b.paused = false
			var losses := 0
			var affected := 0
			var healed := 0
			var first_hit := -1
			for k in 3000:
				if b.d.result:
					break
				if k==when:
					check(b.issue_skill({"flag":1}),"live upper army")
				for e in b.step():
					if e.type=="kill" and not e.enemy:
						losses += 1
					elif e.type=="lord_skill":
						affected = e.ids.size()
						healed = e.restored
					elif first_hit<0 and e.type=="hit" and e.uid==1:
						first_hit = k
			check(b.d.result!="" and (affected>0)==(when>=0),"team effect")
			print("TEAM ",lord," cast=",when," members=",affected," heal=",healed," first_hit=",first_hit,
				" losses=",losses," tick=",b.d.tick," gate=",b.d.city.gate_hp," ",b.d.result)


func _initialize() -> void:
	_warden()
	_team("stitcher")
	_team("harbinger")
	_enemies()
	_compare_teams()
	for version in [8,9,10,11,12]:
		var c := Campaign.new(1214,"default","fog_valley","warden",true,"normal",version)
		c.start_battle()
		check(not c.battle.d.has("skill") and not c.battle.issue_skill({"lane":0,"x":150.0}),"legacy")
	print("TACTICS checks=",checks," failures=",failures)
	quit(int(failures>0))
