extends "res://army/tests/check_supply.gd"
const Flags = preload("res://army/sim/army_flags.gd")
const Supply = preload("res://army/sim/army_supply.gd")


static func bridge_fixture(c: Campaign) -> void:
	var s: Dictionary = c.d.city
	s.cards.s1.grafts.web_silk = "p2"
	s.cards.a = Units.card("a","archer")
	s.cards.g = Units.card("g","iron_guard")
	for camp in s.barracks:
		camp.policy = "stop"
	c.start_battle()
	var b := c.battle
	Flags.deploy(b.d.city,1,0,470.0)
	b._depart_batch("s1",0,470.0,"auto",6,"barrack_0",1)
	b._depart_batch("a",0,416.0,"auto",3,"barrack_1",1)
	b._depart_batch("g",0,650.0,"auto",1,"barrack_1",1)
	b._batch(Units.stats("armored"),0,667.0,"enemy",1)
	Flags.issue(b,0,[10],"ATTACK",0,650.0)
	b.step()


func bridge() -> void:
	var c := Campaign.new(1214,"default","fog_valley")
	bridge_fixture(c)
	var b := c.battle
	var d: Dictionary = b.d
	var ids := [1,2,3,4,7]
	var guard := Flags.unit(d,10)
	check(guard.engaged,"guard engaged")
	check(not Flags.regroup(b,[1,10]).ok and d.city.flags.size()==2,"atomic rejection")
	var before := b.state_hash()
	var preview := Flags.preview(b,0,ids,"MOVE",1,560.0)
	check(preview.ok and preview.crossing==ids and preview.left==5 and before==b.state_hash(),"cancel pure")
	check(not Flags.preview(b,0,ids,"HOLD",1,660.0).ok,"uncontrolled")
	var f := Flags.regroup(b,ids)
	check(f.ok and Flags.get_flag(d.city,f.id).goal.values()==[4,1],"4+1")
	check(Flags.issue(b,f.id,[],"MOVE",1,560.0).ok,"order")
	check(guard.engaged and guard.to_lane<0 and guard.target==11,"guard stays")
	check(Flags.members(d,1)==[5,6,8,9,10],"leave 2+2+guard")
	check(not Flags.regroup(b,ids,2).ok,"no reassignment crossing")
	for i in 12:
		b.step()
	check(Flags.unit(d,1).y>C.LANE_Y[0] and Flags.unit(d,1).y<C.LANE_Y[1],"crossing")
	b.paused = true
	var frozen := b.state_hash()
	b.step()
	check(frozen==b.state_hash(),"pause")
	c = reload_run(c)
	b = c.battle
	d = b.d
	check(b.paused and b.state_hash()==frozen,"same bridge restored")
	b.paused = false
	for i in 160:
		b.step()
	for id in ids:
		var row := Flags.unit(d,id)
		check(row and row.lane==1 and row.to_lane==-1 and row.age==173 and row.stable_ticks_left==row.stable_ticks-row.age,"age %d"%id)
	check(Flags.unit(d,7).x<Flags.unit(d,1).x,"rear line")
	print("BRIDGE 4+1 ",Flags.members(d,f.id)," remain ",Flags.members(d,1)," guard ",guard.target)
	var row := Flags.unit(d,1)
	row.root_until = d.tick+5
	check(not Flags.issue(b,0,[1],"MOVE",0,455.0).ok,"rooted")
	check(Flags.regroup(b,[5]).ok and not Flags.regroup(b,[6]).ok,"limit")
	check(Flags.regroup(b,[6],4).ok and Flags.members(d,4)==[5,6],"merge at cap")
	check(Flags.dissolve(b,4) and not Flags.dissolve(b,4) and Flags.regroup(b,[6]).ok,"reclaim")
	check(not Flags.dissolve(b,1),"main flag permanent")
	var t := b._spawn(Units.stats("wolf"),1,582.0,true,0)
	check(Flags.issue(b,0,[7],"FOCUS",1,t.x,t.uid).ok,"focus")
	b.step()
	check(Flags.unit(d,7).target==t.uid,"forced target")
	d.units.erase(t)
	b.step()
	check(not Flags.unit(d,7).has("temporary"),"lost focus")
	check(Flags.issue(b,0,[7],"FOLLOW",1,row.x,1).ok,"follow")
	d.units.erase(row)
	b.step()
	check(not Flags.unit(d,7).has("temporary"),"lost friend")
	check(Flags.issue(b,0,[7],"RETREAT",1,C.GATE_X).ok,"retreat")
	var x: float = Flags.unit(d,7).x
	b.step()
	check(Flags.unit(d,7).x<x,"temporary wins")
	b.set_lane_command(1,"ATTACK")
	check(not Flags.unit(d,7).has("temporary") and Flags.get_flag(d.city,f.id).command=="LANE","recall")


func reinforcement() -> void:
	var c := Campaign.new(1214,"default","fog_valley")
	var s: Dictionary = c.d.city
	s.barracks[1].policy = "stop"
	check(Flags.deploy(s,1,0,451.0),"deploy")
	c.start_battle()
	var b := c.battle
	b.step()
	var d: Dictionary = b.d
	s = d.city
	check(d.units[0].x<C.DROP_MIN and d.lanes[0].control_x==C.NEAR_END,"no free bridge")
	var f := Flags.regroup(b,[1,2])
	var g := Flags.get_flag(s,f.id)
	var k := Flags.key(d.units[0])
	g.goal[k] = 6
	s.flags[0].mode = "pause"
	b._depart_batch("s1",0,180.0,"auto",2,"barrack_0",f.id)
	for u in d.units:
		if u.get("flag")==f.id:
			u.joining = false
	var camp: Dictionary = s.barracks[0]
	var card := City.resolve_card(s,s.cards.s1)
	Supply._make(b,0,false)
	var t := Flags.tally(d,f.id)
	check(t.present==4 and t.coming==2 and t.missing==0,"4/6 + 2")
	check(Flags.allocation(d,camp,card).left==2,"no duplicate")
	camp.stock.s1 = 4
	check(Supply.blocked(s,camp,d)=="满营","capacity")
	d.units.remove_at(0)
	check(Flags.tally(d,f.id).missing==1 and Supply.blocked(s,camp,d)=="满营","surplus must fit")
	camp.stock.s1 = 3
	check(not Supply.blocked(s,camp,d),"half batch fits")
	var p := b.preview_dispatch(0,"s1",1,0,110.0,true,f.id)
	check(b.issue_dispatch(p.ticket,0,"s1",1,0,110.0,true,f.id).ok,"manual")
	check(Flags.tally(d,f.id).missing==0 and b.cancel_dispatch(p.seq if p.has("seq") else d.orders.back().seq),"reservation")
	check(Flags.tally(d,f.id).missing==1,"cancel returns deficit")
	var due: int = d.supply.marches.back().next_tick
	check(Flags.redirect(b,f.id,2)==2 and Flags.tally(d,f.id).missing==3,"reroute")
	check(Flags.redirect(b,2,f.id)==2 and d.supply.marches.back().next_tick==due and Flags.tally(d,f.id).missing==1,"original ETA")
	var other := Flags.regroup(b,[2])
	var h := Flags.get_flag(s,other.id)
	h.goal[k] = 4
	d.rotation.clear()
	check(Flags.allocation(d,camp,card).picked=={f.id:1,other.id:1},"rotation")
	g.mode = "manual"
	check(not Flags.allocation(d,camp,card).picked.has(f.id),"manual only")
	camp.stock.clear()
	s.cards.w = Units.card("w","wolf")
	check(b.confirm_assign_barrack(0,"w",0).ok,"switch wolf")
	for i in 42:
		b.step()
	check(Flags.members(d,f.id).size()==4 and Flags.tally(d,f.id).missing==1,"march survives switch")
	for u in d.units.duplicate():
		if u.get("flag")==f.id:
			d.units.erase(u)
	check(Flags.tally(d,f.id).missing==5,"wipe keeps flag")
	b._finish(b.VICTORY_DEFEND)
	check(d.units.is_empty() and d.supply.marches.is_empty() and s.barracks[1].stock.is_empty(),"clear")
	check(Flags.get_flag(s,f.id).goal[k]==5,"goal survives")
	var next := Battle.new(s,d.wave)
	check(next.d.city.flags==s.flags and not next.d.units,"next wave fresh")
	var bad := next.snapshot()
	bad.battle.city.flags[1].id = 1
	check(not Battle.new().restore(bad),"bad flags")


func loss_and_resume() -> void:
	var c := Campaign.new(1214,"default","fog_valley")
	c.start_battle()
	var b := c.battle
	b.step()
	var p := Flags.regroup(b,[1])
	var k := Flags.key(b.d.units[0])
	var name: String = Flags.get_flag(b.d.city,p.id).name
	check(Flags.issue(b,p.id,[],"MOVE",1,520.0).ok,"bridge near end of life")
	var u := Flags.unit(b.d,1)
	u.stable_ticks_left = 0
	u.age = u.stable_ticks+10*C.TICK_HZ-2
	b.step()
	check(Flags.tally(b.d,p.id).coming==1,"dying on march")
	c = reload_run(c)
	b = c.battle
	b.paused = false
	b.step()
	check(not Flags.unit(b.d,1) and Flags.tally(b.d,p.id).missing==1,"decayed on march")
	var old: int = b.d.city.barracks[0].next_tick
	while b.d.tick<=old:
		b.step()
	check(Flags.tally(b.d,p.id).coming==1 and Flags.tally(b.d,p.id).missing==0,"replace one")
	check(Flags.issue(b,p.id,[],"ATTACK",1,600.0).ok,"update rally for reinforcement")
	while not b.d.result and b.d.tick<2400:
		b.step()
	check(c.commit_battle_result() and c.finish_reward(true),"real wave result")
	c = reload_run(c)
	var f := Flags.get_flag(c.d.city,p.id)
	check(f.name==name and f.goal.get(k)==1 and f.lane==1 and f.command=="ATTACK","keep name target command")
	check(c.d.city.barracks.all(func(slot):return slot.stock.is_empty()),"stock cleared")
	check(c.start_battle() and not c.battle.d.units and Flags.tally(c.battle.d,p.id).coming==1,"fresh wave")
	c.battle.step()
	check(Flags.members(c.battle.d,p.id).size()==1 and c.battle.d.units[0].age==1,"new recruits")
	print("FRESH wave=",c.d.wave_index," flag=",f.name," goal=",f.goal)


func _initialize() -> void:
	loss_and_resume()
	bridge()
	reinforcement()
	print("FLAGS checks=",checks," failures=",failures)
	quit(int(failures>0))
