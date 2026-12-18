extends "res://army/tests/check_squads.gd"
## 小遭遇隔离其他敌人，使用正式城市、出兵、指挥、伤害、存档和结算。


func expedition(seed_value := 1214, starter := "default", rules := C.WALL_RULES) -> Campaign:
	var c := Campaign.start_chapter(FOG,seed_value,starter,"warden",true,"normal",rules)
	if rules in [15,16]:
		check(c.opening_pending() and c.claim_opening_organ(c.d.opening_offer.options[0]),"opening")
	return c


func quiet(starter := "default") -> Battle:
	var c := expedition(1214,starter)
	for camp in c.d.city.barracks:
		camp.policy = "stock"
	check(c.start_battle(),"quiet")
	for row in c.battle.d.wave.plan:
		row.due_tick += 10000
	return c.battle


func audit(b: Battle, ticks: int) -> void:
	var valid := true
	for i in ticks:
		var prev := {}
		for u in b.d.units:
			prev[u.uid] = M.point(u)
		b.step()
		var seen := []
		for u in b.d.units:
			var p := M.point(u)
			var a: Vector2 = prev.get(u.uid,p)
			valid = valid and M.walkable(b.d.city.field,p) and M.visible(b.d.city.field,a,p) and p.distance_to(a)<=u.speed*C.STEP+0.01
			for q in seen:
				valid = valid and p.distance_to(q)>=Combat.SPACING-0.01
			seen.append(p)
	check(valid,"continuous legal steps and separation")


func legacy() -> void:
	for rules in range(8,17):
		var c := expedition(1214,"default",rules)
		var copy := Campaign.new()
		check(copy.restore(c.snapshot()) and copy.d.rules_version==rules,"restore prep %d"%rules)
		check(copy.start_battle(),"begin %d"%rules)
		advance(copy.battle,63)
		var snap := copy.snapshot()
		check(c.restore(bytes_to_var(var_to_bytes(snap))) and c.battle.state_hash()==copy.battle.state_hash(),"restore combat %d"%rules)
		check(c.retry() and c.d.rules_version==rules and c.opening_pending()==(rules>=15),"retry %d"%rules)
		if rules in [14,15,16]:
			check(copy.field_preview({"op":"move","ids":allies(copy.battle),"pos":Vector2(-35,133)}).ok==(rules==16),"wall boundary")
			snap.rules_version = 15 if rules==16 else 16
			check(not Campaign.new().restore(snap),"reject mixed rules")
	var old := expedition(1214,"default",15)
	var fresh := expedition()
	check(old.d.opening_offer==fresh.d.opening_offer and old.d.chapter_map==fresh.d.chapter_map,"opening preserved")
	var bad := fresh.snapshot()
	bad.city.field.home_obstacles.clear()
	check(not Campaign.new().restore(bad),"corrupt geometry")
	for seed_value in [1,33,1214,1184898622,717922105,20261218]:
		for node in A+B:
			for n in range(1,Chapters.wave_count(Chapters.FOG_NODES[node].depth,16)+1):
				var before := Waves.chapter_wave(FOG,node,n,seed_value,15)
				var after := Waves.chapter_wave(FOG,node,n,seed_value,16)
				check(before.threat_spent==after.threat_spent and before.enemy_count==after.enemy_count,"budget")
				for row in after.plan:
					var prior: Dictionary = before.plan[row.id]
					check(row.kind==prior.kind and row.count==prior.count and row.plan_tick==prior.plan_tick and M.legal(row.pos) and row.route.front()==row.pos,"locked batch")


func impacts() -> void:
	var b := quiet()
	var total := 0
	var expected := []
	for y in [126.5,155.0,183.75,235.2,919.33]:
		var u := add(b,"bone_guard",Vector2(109,y),true)
		total += u.damage
		expected.append(Vector2(80,y))
	var archer := add(b,"archer",Vector2(265,209),true)
	total += archer.damage
	expected.append(Vector2(80,209))
	var far := add(b,"archer",Vector2(315,1130),true)
	var hits := b.step().filter(func(e):return e.type=="gate_hit")
	check(hits.size()==expected.size() and b.d.city.gate_hp==C.GATE_HP-total,"one debit per hit")
	check(b.d.report.gate_hits.size()==hits.size() and far.ready_tick==0,"outside reach")
	var marks: Array = b.ui_state().field.dangers
	for i in hits.size():
		var hit: Dictionary = hits[i]
		check(hit.pos==expected[i] and hit.from!=hit.pos and b.d.report.gate_hits[i].pos==hit.pos and marks.any(func(m):return m.pos==hit.pos and m.level==2),"continuous impact and alarm")
	print("IMPACTS ",hits)
	var fork := resume(b)
	advance(b,10)
	advance(fork,10)
	check(b.state_hash()==fork.state_hash(),"no duplicate damage")
	var blocked := quiet()
	var sniper := add(blocked,"archer",Vector2(940,361),true)
	sniper.reach = 1000
	blocked.step()
	check(not blocked.d.report.gate_hits,"terrain stops shot")
	var post := quiet()
	var foe := add(post,"bone_guard",M.ALTAR,true)
	Field.assign([foe],"capture",M.ALTAR)
	foe.gather_until = -1
	advance(post,480)
	check(post.d.report.gate_hits and post.d.report.gate_hits[0].pos.y>890,"post releases at local wall")


func crossings() -> void:
	var b := quiet("archer_vanguard")
	var f: Dictionary = b.d.city.field
	var camp: Dictionary = b.d.city.barracks[0]
	var order := {"op":"dispatch","slot":0,"count":camp.stock[camp.card_id],"ticket":0,"card_id":camp.card_id,"pos":Vector2(-25,169)}
	var p := issue(b,order)
	check(p.path[0]==f.origins[0] and p.cost==0,"departure origin")
	deny(b,order)
	var starts := b.step().filter(func(e):return e.type=="spawn")
	check(starts.size()==order.count and starts[0].x==f.origins[0].x,"birth at street")
	var ids := allies(b)
	issue(b,{"op":"team_save","ids":ids})
	audit(b,150)
	check(b.d.units.all(func(u):return not u.deployed and u.age==0 and u.x<M.GATE.x),"waiting inside")
	issue(b,{"op":"move","ids":ids,"pos":Vector2(206,169)})
	var half := false
	for i in 70:
		b.step()
		var outside: int = b.d.units.filter(func(u):return u.x>=M.GATE.x).size()
		if outside and outside<ids.size():
			half = true
			var fork := resume(b)
			advance(b,36)
			advance(fork,36)
			check(b.state_hash()==fork.state_hash(),"mid crossing replay")
			break
	check(half,"mixed crossing")
	var first: Dictionary = b.d.units[0]
	first.hp -= 7
	first.ready_tick = b.d.tick+180
	var age: int = first.age
	var hp: int = first.hp
	var ready: int = first.ready_tick
	issue(b,{"op":"retreat","ids":ids})
	audit(b,58)
	check(first.x<M.GATE.x and first.age==age+58 and first.hp==hp and first.ready_tick==ready and first.team==1 and first.uid==ids[0],"no reset or refund")
	issue(b,{"op":"move","ids":ids,"pos":Vector2(-65,1115)})
	audit(b,290)
	check(b.d.units.all(func(u):return u.x<M.GATE.x and u.y>1040),"patrol")
	issue(b,{"op":"move","ids":ids,"pos":Vector2(166,1115)})
	audit(b,75)
	check(b.d.units.all(func(u):return u.x>=M.GATE.x and u.y>1040) and allies(b)==ids,"second exit")
	b = quiet()
	var bow := add(b,"archer",Vector2(103,257))
	var wolf := add(b,"wolf",Vector2(135,257),true)
	bow.ready_tick = 30
	issue(b,{"op":"retreat","ids":[bow.uid]})
	advance(b,45)
	check(bow.x<80 and wolf.x>=80 and not wolf.engaged and bow.ready_tick==30 and wolf.hp==wolf.initial_max_hp and b.d.report.gate_hits,"wolf loses indoor target")
	issue(b,{"op":"focus","ids":[bow.uid],"target":wolf.uid})
	var fired := false
	for i in 50:
		for e in b.step():
			if e.type=="hit" and e.uid==bow.uid:
				check(bow.x>=80,"never shoot through wall")
				fired = true
	check(fired,"focus forces exit")


func teams16() -> void:
	var c := expedition()
	for i in 2:
		check(c.field_issue({"op":"stance","slot":i,"behavior":"attack"}).ok,"attack")
	check(c.start_battle(),"wave one")
	var b := c.battle
	advance(b,5)
	issue(b,{"op":"team_save","ids":allies(b)})
	issue(b,{"op":"team_auto","team":1,"enabled":false})
	advance(b,3000)
	check(c.commit_battle_result() and c.finish_reward(true),"cross wave")
	check(c.field_issue({"op":"team_auto","team":1,"enabled":true}).ok,"auto")
	check(c.field_issue({"op":"team_plan","team":1,"targets":{"s1":4,"p2":3}}).ok,"plan")
	for camp in c.d.city.barracks:
		camp.policy = "stock"
	c = _resume(c)
	check(c.start_battle(),"next wave")
	b = c.battle
	var early := {"op":"team_depart","team":1}
	deny(b,early)
	advance(b,118)
	print("ASSEMBLY ",group(b))
	check(group(b).waiting and group(b).arrived==3 and group(b).total==7 and b.d.units.all(func(u):return u.enemy or (not u.age and u.x<80)),"3/7 waiting")
	var released := resume(b)
	issue(released,{"op":"team_disband","team":1})
	check(allies(released)==allies(b) and released.d.units.all(func(u):return not u.team and not u.has("assembly")),"release without duplication")
	var fork := resume(b)
	issue(fork,early)
	deny(fork,early)
	check(group(fork).ids.size()==3,"send 3")
	audit(b,112)
	check(group(b).waiting and group(b).arrived==6 and group(b).ids.is_empty(),"6/7 wait")
	for branch in [b,fork]:
		audit(branch,148 if branch==b else 260)
		for u in branch.d.units:
			if u.team:
				print("FOOT ",u.uid," ",M.point(u)," slot ",u.intent.slot," ",u.get("assembly")," ",u.queue)
		print("MUSTER ",group(branch))
		check(group(branch).ids.size()==7 and group(branch).total==7 and Q.valid_battle(branch.d),"7/7 exact")
		deny(branch,early)
		resume(branch)
	var test := quiet()
	var send := {"op":"dispatch","slot":0,"card_id":"s1","count":1,"ticket":0,"teleport":true,"pos":Vector2(85,120)}
	deny(test,send)
	send.pos = Vector2(81,625)
	issue(test,send)
	deny(test,send)
	test.step()
	check(test.d.report.teleport_mana==C.TELEPORT_PER_UNIT and allies(test).size()==1,"gate only")


func routes_and_queue() -> void:
	var b := quiet()
	var f: Dictionary = b.d.city.field
	for origin in f.origins:
		for target in [Vector2(-752,701),Vector2(-470,220),Vector2(185,1150),Vector2(1760,362)]:
			var line := M.route(f,origin,target)
			check(line.size()>=2 and line.front()==origin and line.back()==target,"route endpoints")
			for k in range(1,line.size()):
				check(M.visible(f,line[k-1],line[k]),"no clipping")
	var blocked := b.d.city.field.origins[0] as Vector2
	# 在门口逐个站定，检查排队不丢人数，解除阻塞后用同一批出发。
	var guards := []
	for i in [0,1,-1,2,-2]:
		var unit := add(b,"skeleton",Vector2(102+i*40,600))
		unit.x = blocked.x+i*M.PITCH
		unit.y = blocked.y
		unit.deployed = false
		unit.root_until = 15
		guards.append(unit.uid)
	var send := {"op":"dispatch","slot":0,"card_id":"s1","count":2,"ticket":0,"pos":Vector2(-34,210)}
	issue(b,send)
	advance(b,10)
	check(b.d.supply.marches.size()==1 and b.d.supply.marches[0].count==2 and not b.d.city.barracks[0].stock,"blocked camp")
	issue(b,{"op":"move","ids":guards,"pos":Vector2(-35,850)})
	audit(b,180)
	check(not b.d.supply.marches and allies(b,"s1").size()==2,"clear camp once")
	b = quiet()
	var left := []
	var right := []
	for kind in ["wolf","skeleton","archer"]:
		left.append(add(b,kind,Vector2(1280,350)).uid)
		right.append(add(b,kind,Vector2(1770,350)).uid)
	for ids in [left,right]:
		issue(b,{"op":"attack_move","ids":ids,"pos":Vector2(1750 if ids==left else 1300,350)})
	audit(b,285)
	for u in b.d.units:
		check(u.x>1630 if u.uid in left else u.x<1425,"two way bridge "+str(u.uid))
	b = quiet()
	var wall: Dictionary = b.d.city.field
	for y in [51,207,503,767,1160]:
		var attacker := add(b,"bone_guard",Vector2(285,y),true)
		attacker.intent.pos = Vector2(80,y)
		attacker.intent.slot = attacker.intent.pos
	audit(b,110)
	check(b.d.units.all(func(u): return u.x>=80 and u.x<=112),"multiple approaches at actual y")
	check(not M.walkable(wall,wall.home_obstacles[0].get_center()),"house blocked")
	b = quiet()
	var row: Dictionary = b.d.wave.plan[1]
	var pressing := add(b,"skeleton",row.pos)
	pressing.root_until = 60
	var exposed := 0
	var distant := 0
	for i in b.d.wave.plan:
		if i.lane==row.lane and i.pos.distance_to(row.pos)>M.SIGHT:
			distant += 1
		elif i.lane==row.lane:
			exposed += 1
	advance(b,28)
	for i in b.d.wave.plan:
		if i.lane==row.lane:
			check(i.due_tick==i.plan_tick+10000+(28 if i.pos.distance_to(row.pos)<=C.SCREEN_GAP else 0),"local suppression")
	check(exposed>0 and distant>0,"distinct entries sharing old lane")
	b = quiet()
	var post: Dictionary = b.d.city.field.posts[0]
	post.owner = "ally"
	post.active = true
	var order := {"op":"dispatch","slot":0,"card_id":"s1","count":1,"ticket":0,"teleport":true,"pos":M.ALTAR}
	check(issue(b,order).ticks==C.FAR_CHANNEL,"altar channel")
	advance(b,C.FAR_CHANNEL)
	check(not allies(b) and b.d.reserved==C.TELEPORT_PER_UNIT,"reserve pending")
	b = resume(b)
	b.step()
	check(allies(b).size()==1 and b.d.report.teleport_mana==C.TELEPORT_PER_UNIT and not b.d.reserved,"one altar debit")
	deny(b,order)


func seeds() -> void:
	for value in [331,11137,717922105,20261218]:
		var c := expedition(value)
		check(c.start_battle(),"fresh battle")
		var b := c.battle
		advance(b,105)
		var fork := _resume(c)
		var state := b.state_hash()
		var ui := b.ui_state()
		ui.field.home_obstacles.clear()
		ui.units.clear()
		ui.summary.gate_hits.clear()
		check(b.state_hash()==state,"detached view")
		advance(b,95)
		advance(fork.battle,95)
		check(b.state_hash()==fork.battle.state_hash(),"seed replay")
		var bad := c.snapshot()
		for u in bad.battle.battle.units:
			if not u.enemy and u.parent_uid<0:
				bad.battle.battle.units.erase(u)
				break
		check(not Campaign.new().restore(bad),"reject disappeared member")
		advance(b,3100)
		check(b.d.result in [Battle.VICTORY_DEFEND,Battle.DEFEAT],"full resolution")
		print("SEED ",value," ",b.d.result," tick=",b.d.tick," gate=",b.d.city.gate_hp," kills=",b.d.report.kills)
		c = expedition(value)
		var edge: Vector2 = c.d.wave.plan[1].pos
		check(c.field_issue({"op":"stance","slot":0,"behavior":"defend","pos":Vector2(230,edge.y)}).ok,"guard flank")
		check(c.start_battle(),"split start")
		b = c.battle
		advance(b,3300)
		check(b.d.result==Battle.VICTORY_DEFEND and b.d.city.gate_hp==C.GATE_HP,"split resolution")
		print("SPLIT ",value," ",b.d.result," tick=",b.d.tick," gate=",b.d.city.gate_hp," kills=",b.d.report.kills)


func _initialize() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	legacy()
	impacts()
	crossings()
	teams16()
	routes_and_queue()
	seeds()
	check(log.problems==0,"no engine errors")
	print("WALL checks=",checks," failures=",failures)
	quit(int(failures>0))
