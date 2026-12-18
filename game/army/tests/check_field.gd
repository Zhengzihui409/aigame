extends "res://army/tests/check_army_v10.gd"
## 地形与接敌用小型独立遭遇，远征回读与通关另走正式入口。
const M = Battle.M
const Combat = Battle.Combat
const Field = Battle.Field


func run14(starter := "default", lord := "warden") -> Campaign:
	return Campaign.start_chapter(FOG,1214,starter,lord,true,"normal",C.FIELD_RULES)


func isolated(lord := "warden") -> Battle:
	var c := run14("default",lord)
	for b in c.d.city.barracks:
		b.policy = "stock"
	c.start_battle()
	var battle := c.battle
	for row in battle.d.wave.plan:
		row.due_tick += 10000
	return battle


func add(b: Battle, kind: String, pos: Vector2, enemy := false) -> Dictionary:
	var card := Units.stats(kind)
	card.depart = {"origin":pos,"post":0,"behavior":"rally","pos":pos}
	b._batch(card,0,pos.x,"enemy" if enemy else "active",1)
	return b.d.units.back()


func track(b: Battle, ticks: int, label: String) -> void:
	var valid := true
	var prev := {}
	for k in ticks:
		b.step()
		var now := []
		for u in b.d.units:
			var p := M.point(u)
			valid = valid and M.legal(p) and M.clear(prev.get(u.uid,p),p) and p.distance_to(prev.get(u.uid,p))<=u.speed*C.STEP+0.01
			for other in now:
				valid = valid and p.distance_to(other)>=Combat.SPACING-0.01
			now.append(p)
			prev[u.uid] = p
	check(valid,label+" no teleport, overlap or clipping")


func terrain() -> void:
	var b := isolated()
	var wolf := add(b,"wolf",Vector2(555,390))
	for p in [Vector2(800,440),Vector2(1350,840),Vector2(1530,210),Vector2(1500,460),Vector2(72,625),Vector2.INF]:
		var snap := b.state_hash()
		check(not b.field_issue({"op":"move","ids":[wolf.uid],"pos":p}).ok and b.state_hash()==snap,"blocked "+str(p))
	var order := {"op":"move","ids":[wolf.uid],"pos":Vector2(1120,362)}
	var before := b.state_hash()
	var quote := b.field_preview(order)
	check(quote.ok and quote.path.size()>2 and before==b.state_hash(),"read-only wall preview")
	check(b.field_issue(order).ok,"move")
	track(b,80,"wall")
	check(M.point(wolf).distance_to(order.pos)<7 and wolf.intent.op=="hold","arrive at free y")
	for y in [100,350,560,205,465]:
		b = isolated()
		wolf = add(b,"wolf",Vector2(1330,y))
		var dest := Vector2(1760,y)
		var p := b.field_issue({"op":"move","ids":[wolf.uid],"pos":dest})
		check(p.ok and p.path.size()==(4 if y in [205,465] else 2),"bridge and bank path "+str(y))
		track(b,80,"water "+str(y))
		check(M.point(wolf).distance_to(dest)<7,"water arrival "+str(y))
	b = isolated()
	var left := []
	var right := []
	for kind in ["wolf","skeleton","archer"]:
		left.append(add(b,kind,Vector2(1280,350)).uid)
		right.append(add(b,kind,Vector2(1770,350)).uid)
	for ids in [left,right]:
		b.field_issue({"op":"attack_move","ids":ids,"pos":Vector2(1750 if ids==left else 1300,350)})
	track(b,285,"two-way mixed bridge")
	for u in b.d.units:
		print("BRIDGE ",u.uid," ",M.point(u)," ",u.intent.op," ",u.queue)
		check(u.x>1630 if u.uid in left else u.x<1425,"two-way crossing "+str(u.uid))
	b = isolated()
	wolf = add(b,"wolf",Vector2(1380,350))
	for y in [320,350,380]:
		var guard := add(b,"bone_guard",Vector2(1520,y),true)
		guard.root_until = 200
		guard.ready_tick = 200
	b.field_issue({"op":"move","ids":[wolf.uid],"pos":Vector2(1740,350)})
	track(b,45,"blocked bridge")
	check(wolf.x<1520 and b.d.units.any(func(u): return u.enemy and u.hp<u.initial_max_hp),"blocked passage requires combat")
	track(b,210,"reopened bridge")
	print("BREAK ",M.point(wolf)," ",wolf.queue," ",b.d.units.map(func(u):return [M.point(u),u.hp]))
	check(wolf.x>1620,"passed after breaking block")


func campaign_save() -> void:
	for rules in [8,9,10,11,12,13,14]:
		var c: Campaign = Campaign.start_chapter(FOG,1214,"default","warden",true,"normal",rules)
		check(c.d.city.has("field")==(rules==14) and Campaign.new().restore(c.snapshot()),"prep version "+str(rules))
		check(c.start_battle(),"start")
		var b := c.battle
		for i in 95:
			b.step()
		var copy := _resume(c)
		for i in 180:
			b.step()
			copy.battle.step()
		check(b.state_hash()==copy.battle.state_hash() and copy.d.rules_version==rules,"repeat "+str(rules))
	var c := run14()
	var s: Dictionary = c.d.city
	check(not s.has("flags") and s.field.obstacles==M.WALLS and s.barracks[0].behavior=="defend","no flags")
	check(c.field_issue({"op":"stance","slot":0,"behavior":"rally","pos":M.ALTAR}).ok,"prep rally")
	check(c.start_battle(),"start")
	var b := c.battle
	var v := b.ui_state()
	check(v.field==v.city.field and v.supply.marches.size()==2 and v.report.free_batches==2,"real marches")
	check(not b.preview_transfer(0,"all").ok and not b.set_lane_command(0,"HOLD"),"no old orders")
	for i in C.COURTYARD_TICKS:
		b.step()
	check(not b.d.units.any(func(u):return not u.enemy),"no early materialization")
	b.step()
	var ally: Dictionary = b.d.units.filter(func(u):return not u.enemy)[0]
	check(ally.intent.op=="rally" and ally.age==1 and M.point(ally).distance_to(M.GATE)<50,"clock starts outside gate")
	check(c.field_issue({"op":"stance","slot":0,"behavior":"attack"}).ok and ally.intent.op=="rally","new stance does not recall")
	var before := b.state_hash()
	check(not b.field_issue({"op":"follow","ids":[ally.uid],"target":ally.uid}).ok and b.state_hash()==before,"reject self")
	var move := {"op":"move","ids":[ally.uid],"pos":Vector2(1000,200)}
	check(b.field_issue(move).ok,"manual route")
	var fork := _resume(c)
	for i in 245:
		fork.battle.step()
		b.step()
	check(fork.battle.state_hash()==b.state_hash(),"repeat free battle")
	check(b.d.units.any(func(u): return not u.enemy and u.intent.op=="attack"),"next batch independent")
	var bad := c.snapshot()
	bad.battle.battle.units[0].y = -1.0
	check(not Campaign.new().restore(bad),"reject invalid position")


func _initialize() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	terrain()
	campaign_save()
	post_rules()
	field_skills()
	real_post()
	command_cases()
	budget()
	control_edges()
	check(log.problems==0,"no engine errors")
	print("FIELD checks=",checks," failures=",failures)
	quit(int(failures>0))


func ticket(b: Battle, pos: Vector2, teleport := true) -> Dictionary:
	var order := {"op":"dispatch","card_id":b.d.city.barracks[0].card_id,"slot":0,
		"count":1,"pos":pos,"teleport":teleport}
	var p := b.field_preview(order)
	order.ticket = p.get("ticket",-1)
	return order


func post_rules() -> void:
	var b := isolated()
	var d := b.d
	var p: Dictionary = d.city.field.posts[0]
	var a := add(b,"wolf",M.ALTAR)
	a.root_until = 1000
	a.ready_tick = 1000
	for k in 60:
		b.step()
	check(p.progress==0.6 and p.claim=="ally" and not p.active,"three seconds")
	var e := add(b,"armored",M.ALTAR+Vector2.RIGHT*70,true)
	e.root_until = 1000
	e.ready_tick = 1000
	for k in 40:
		b.step()
	check(p.progress==0.6 and p.contested,"freeze")
	e.x += 200
	for k in 40:
		b.step()
	check(p.active and p.owner=="ally" and p.progress==0,"finish at five seconds")
	a.x -= 320
	b.step()
	check(p.active,"retain without garrison")
	var o := ticket(b,M.ALTAR)
	var quote := b.field_preview(o)
	var mana: int = d.city.mana
	var total: int = d.city.barracks[0].stock[o.card_id]
	var issue := b.field_issue(o)
	check(quote.cost==3 and quote.ticks==C.FAR_CHANNEL and issue.ok and not b.field_issue(o).ok,"pay once")
	check(d.reserved==3 and d.city.mana==mana and b.ui_state().city.barracks[0].ready[o.card_id]==total-1,"reserve only")
	var fork := Battle.new()
	check(fork.restore(bytes_to_var(var_to_bytes(b.snapshot()))) and fork.paused and fork.state_hash()==b.state_hash(),"restore reservation")
	var h := fork.state_hash()
	check(not fork.step() and not fork.field_issue(ticket(fork,M.GATE)).ok and fork.state_hash()==h,"pause")
	fork.paused = false
	for k in C.FAR_CHANNEL+1:
		fork.step()
	check(fork.d.report.teleport_mana==3 and fork.d.reserved==0 and fork.d.orders[0].status=="landed" and fork.d.city.barracks[0].stock[o.card_id]==total-1,"charge once")
	var landed: Dictionary = fork.d.units.back()
	check(M.point(landed).distance_to(M.ALTAR)<=M.POST_RADIUS and landed.age==0,"land inside circle")
	fork.d.units[1].x -= 200
	fork.step()
	check(not fork.d.city.field.posts[0].active and landed in fork.d.units and not fork.cancel_dispatch(issue.seq),"no rollback")
	e.x -= 200
	b.step()
	check(d.reserved==0 and d.orders[0].status=="cancelled" and d.report.teleport_mana==0 and b.ui_state().city.barracks[0].ready[o.card_id]==total,"cancel and release")
	check(not b.field_preview(ticket(b,M.ALTAR)).ok and not b.field_preview(ticket(b,M.CAMP)).ok,"forward illegal")
	var next := ticket(b,M.GATE)
	check(b.field_issue(next).ok and not b.field_issue(next).ok,"guaranteed gate")
	b.step()
	check(d.report.teleport_mana==3 and not d.reserved and d.orders.back().status=="landed","gate lands")
	for k in 101:
		b.step()
	check(p.owner=="enemy" and not p.active,"lost post")
	var walk := ticket(b,Vector2(460,311),false)
	var uid: int = d.uid
	check(b.field_issue(walk).ok and not b.field_issue(walk).ok,"walk once")
	for k in C.COURTYARD_TICKS:
		b.step()
	check(d.uid==uid,"in courtyard")
	b.step()
	check(d.uid==uid+1 and d.units.back().intent.pos==walk.pos and d.units.back().age==1,"walk clock")


func field_skills() -> void:
	for lord in ["warden","stitcher","harbinger"]:
		var b := isolated(lord)
		var center := Vector2(620,665)
		var ally := add(b,"skeleton",center)
		var outside := add(b,"skeleton",center+Vector2.DOWN*(M.SKILL_RADIUS+1))
		ally.hp -= 60
		outside.hp -= 60
		var o := {"op":"skill","pos":center}
		var p := b.field_preview(o)
		check(p.ok and p.ids==[ally.uid] and p.radius==M.SKILL_RADIUS,"radial skill "+lord)
		check(b.field_issue(o).ok and not b.field_issue(o).ok,"one order")
		var copy := Battle.new()
		check(copy.restore(b.snapshot()),"restore pending skill")
		copy.paused = false
		copy.step()
		b.step()
		check(copy.state_hash()==b.state_hash() and b.d.skill.used and not b.field_issue(o).ok,"deterministic cast")
		match lord:
			"warden":
				check(b._hit(ally,100,{})==60 and b._hit(outside,100,{})==100,"shield radius")
			"stitcher":
				check(ally.hp>outside.hp and ally.age==0 and outside.age==1,"stitch")
			"harbinger":
				check(b._cooldown(ally)<b._cooldown(outside),"horn")
	var b := isolated()
	var boss := add(b,"boss_iron_colossus",Vector2(1050,645),true)
	boss.root_until = 400
	boss.slam_tick = C.COLOSSUS_WARNING
	var near := add(b,"skeleton",Vector2(1050,750))
	var far := add(b,"skeleton",Vector2(1050,785))
	for u in b.d.units:
		u.root_until = 500
		u.ready_tick = 500
	b.step()
	var warning: Dictionary = boss.warning
	for k in C.COLOSSUS_WARNING:
		b.step()
	check(warning.pos==M.point(boss) and warning.radius==C.SLAM_RADIUS and near.hp<far.hp and not boss.has("warning"),"slam matches warning")


func real_post() -> void:
	var c := run14("wolf_pack")
	check(c.field_issue({"op":"stance","slot":0,"behavior":"defend","pos":M.ALTAR}).ok,"send to neutral post")
	c.start_battle()
	for k in 4000:
		if c.battle.d.result:
			break
		c.battle.step()
	var r := c.battle.battle_summary()
	print("POST wave 1 ",r.result," ",r.post_owner," ",r.gate_hp)
	check(r.post_owner=="ally" and r.result.begins_with("VICTORY"),"take post on actual wave")
	if not r.result.begins_with("VICTORY"):
		return
	c.commit_battle_result()
	c.finish_reward(true)
	var s: Dictionary = c.d.city
	check(s.field.posts[0].owner=="ally" and s.barracks[0].pos==M.ALTAR and not s.field.threats.is_empty(),"inherit and scout")
	var locked: Array = c.d.wave.plan.duplicate(true)
	c.field_issue({"op":"stance","slot":0,"behavior":"defend"})
	c = _resume(c)
	c.start_battle()
	var seen := false
	for k in 4000:
		if c.battle.d.result:
			break
		c.battle.step()
		if c.d.city.field.posts[0].owner=="enemy":
			seen = true
		if k==400:
			c = _resume(c)
	r = c.battle.battle_summary()
	print("POST wave 2 ",r.result," ",r.post_owner," ",r.gate_hp)
	check(seen and locked==c.d.wave.plan and r.kills+r.withdrawn+r.cancelled_enemies==r.plan_total,"actual counterattack")
	if r.result.begins_with("VICTORY"):
		c.commit_battle_result()
		c.finish_reward(true)
		c.choose_node(c.available_next_nodes()[0])
		check(c.d.city.field.posts[0].owner=="neutral" and not c.d.city.field.posts[0].active,"new map")


func command_cases() -> void:
	var b := isolated()
	var wolf := add(b,"wolf",Vector2(425,500))
	var archer := add(b,"archer",Vector2(425,551))
	var guard := add(b,"iron_guard",Vector2(425,606))
	var ids := [wolf.uid,archer.uid,guard.uid]
	var dest := Vector2(1110,650)
	check(b.field_issue({"op":"attack_move","ids":ids,"pos":dest}).ok,"group")
	track(b,54,"pace")
	print("PACE ",M.point(wolf)," ",M.point(archer)," ",M.point(guard))
	check(wolf.x-guard.x<C.REAR_GAP and archer.x<guard.x,"front and rear")
	var age: int = wolf.age
	b.field_issue({"op":"move","ids":ids,"pos":dest})
	track(b,20,"quick")
	check(wolf.x-guard.x>C.REAR_GAP and wolf.age==age+20,"move independent pace")
	check(b.field_issue({"op":"retreat","ids":[wolf.uid]}).ok,"retreat")
	var previous: float = wolf.x
	b.step()
	check(wolf.x<previous and wolf.age==age+21,"retreat clock")
	check(b.field_issue({"op":"follow","ids":[wolf.uid],"target":guard.uid}).ok,"follow")
	track(b,70,"follow")
	check(M.point(wolf).distance_to(M.point(guard))<120 and guard.intent.op=="move","escort moving unit")
	for op in ["move","attack_move","focus"]:
		b = isolated()
		wolf = add(b,"wolf",Vector2(460,675))
		guard = add(b,"armored",Vector2(688,675),true)
		archer = add(b,"archer",Vector2(925,685),true)
		for u in [guard,archer]:
			u.root_until = 400
			u.ready_tick = 400
		var o := {"op":op,"ids":[wolf.uid],"pos":Vector2(1300,667)}
		if op=="focus":
			o.target = archer.uid
		check(b.field_issue(o).ok,"valid "+op)
		track(b,60,op)
		print("CONTACT ",op," ",M.point(wolf)," guard ",guard.hp," archer ",archer.hp)
		if op=="move":
			check(wolf.x>960 and guard.hp==guard.initial_max_hp and archer.hp==archer.initial_max_hp,"slip past")
		if op=="attack_move":
			check(wolf.x<guard.x and guard.hp<guard.initial_max_hp,"stop to fight")
		if op=="focus":
			check(archer.hp<archer.initial_max_hp and guard.hp==guard.initial_max_hp,"reach named enemy")
			track(b,115,"finish focus")
			check(wolf.intent.op=="hold","focus ends on death")
	b = isolated()
	guard = add(b,"skeleton",Vector2(1500,650))
	wolf = add(b,"wolf",Vector2(1250,600))
	wolf.root_until = 250
	b.field_issue({"op":"attack_move","ids":[guard.uid,wolf.uid],"pos":Vector2(1850,620)})
	b.field_issue({"op":"focus","ids":[guard.uid],"target":0})
	track(b,120,"camp")
	check(b.d.camp_hp<b.d.wave.camp_hp and wolf.x==1250,"hit enemy camp")
	b = isolated()
	guard = add(b,"skeleton",Vector2(650,680))
	var foe := add(b,"bone_guard",Vector2(815,680),true)
	foe.root_until = 300
	track(b,10,"rally")
	check(guard.x<=650,"rally no pursuit")
	b.field_issue({"op":"hold","ids":[guard.uid],"pos":M.point(guard)})
	track(b,28,"hold")
	check(guard.x>720,"intercept")


func budget() -> void:
	for id in Chapters.FOG_NODES:
		var count: int = Chapters.wave_count(Chapters.FOG_NODES[id].depth,C.FIELD_RULES)
		for n in range(1,count+1):
			var old := Waves.chapter_wave(FOG,id,n,1214,C.TACTICS_RULES)
			var fresh := Waves.chapter_wave(FOG,id,n,1214,C.FIELD_RULES)
			for row in fresh.plan:
				row.erase("pos")
				row.erase("post")
			check(fresh.plan==old.plan and fresh.threat_spent==old.threat_spent,"budget "+id+str(n))


func control_edges() -> void:
	var b := isolated()
	var p: Dictionary = b.d.city.field.posts[0]
	for n in 4:
		add(b,"skeleton",M.ALTAR+Vector2(n*34-50,0))
	for k in 49:
		b.step()
	check(p.progress==0.98 and not p.active,"speed cap")
	b.step()
	check(p.active and p.owner=="ally","four allies take 2.5 seconds")
	b.d.roguelike.relics.append_array(["lantern_path","soul_bell"])
	var rush := {"op":"move","ids":[b.d.units[0].uid],"pos":Vector2(550,916)}
	var preview := b.state_hash()
	check(b.field_preview(rush).ok and b.state_hash()==preview,"no bell on preview")
	check(b.field_issue(rush).ok and b.d.units[0].intent.bell,"bell on movement")
	check(b.field_issue(rush).ok and not b.d.units[0].intent.has("bell"),"no bell on reorder")
	var first := b.field_issue(ticket(b,M.ALTAR))
	check(first.ok and first.channel_ticks==60 and b.cancel_dispatch(first.seq) and not b.cancel_dispatch(first.seq),"cancel once")
	var second := b.field_issue(ticket(b,M.ALTAR))
	check(second.ok and second.channel_ticks==80 and b.d.reserved==3,"lamp once")
	var bad := b.snapshot()
	bad.battle.orders.back().due_tick -= 1
	check(not Battle.new().restore(bad),"reject shortened channel")
	bad = b.snapshot()
	bad.battle.supply.ticket -= 1
	check(not Battle.new().restore(bad),"reject stale ticket")
	b = isolated()
	p = b.d.city.field.posts[0]
	var soldier := add(b,"armored",M.ALTAR,true)
	Field.assign([soldier],"capture",M.ALTAR)
	soldier.gather_until = -1
	b.d.wave.plan.back().post = 1
	for k in M.CAPTURE+1:
		b.step()
	check(p.owner=="enemy" and soldier.gather_until>b.d.tick and soldier.intent.op=="capture","enemy waits for late batch")
	var restored := Battle.new()
	check(restored.restore(b.snapshot()),"resume enemy muster")
	restored.paused = false
	for k in M.GATHER+15:
		b.step()
		restored.step()
	check(soldier.intent.op=="attack" and soldier.x<M.ALTAR.x and restored.state_hash()==b.state_hash(),"limited wait")
	b = isolated()
	var raider := add(b,"armored",Vector2(102,625),true)
	b.step()
	check(b.ui_state().field.danger.level==2 and b.d.report.gate_hits[0].pos==M.point(raider) and b.d.city.gate_hp<C.GATE_HP,"gate evidence")
	var c := run14()
	c.d.city.barracks[0].policy = "stock"
	c.d.city.barracks[1].policy = "stock"
	c.start_battle()
	b = c.battle
	check(b.configure_supply(0,"stock",2) and b.configure_supply(1,"stock",0),"priorities")
	for k in 125:
		b.step()
	var s: Dictionary = b.ui_state().city
	check(s.barracks[0].status=="满营" and b.d.report.paid_batches>0,"production and stock")
	var saved := c.snapshot()
	check(b.field_issue(ticket(b,M.GATE)).ok and Campaign.new().restore(c.snapshot()),"valid gate order save")
	var rewind := Campaign.new()
	check(rewind.restore(saved) and rewind.battle.paused and rewind.battle.d.report.free_batches==2,"no fresh batch")
