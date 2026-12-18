extends "res://army/tests/check_flags_ui.gd"
## Ordinary play. Drive the root window only, never mutate the game or its clock
## in a rendered run. Headless runs pump the same fixed-step accumulator.
var recording := false
var next_frame := 0
var began := 0
var scenario := ""
var frames: FileAccess


func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	scenario = OS.get_environment("FIELD_SCENARIO")
	screen = root.size.x if renders else 1280
	root.size = Vector2i(screen,720)
	await frame()
	slot = "first_%d_%d"%[OS.get_process_id(),screen]
	u = Scene.instantiate()
	u.slot = slot
	u.profile_slot = slot
	root.add_child(u)
	if not renders:
		u.set_process(false)
	await frame()
	if renders and OS.get_environment("FIELD_RECORD")=="1":
		DirAccess.make_dir_recursive_absolute(out.path_join("frames"))
		frames = FileAccess.open(out.path_join("times.txt"),FileAccess.WRITE)
		began = Time.get_ticks_msec()
		recording = true
		RenderingServer.frame_post_draw.connect(capture)
	await rest(.7)
	if scenario=="wolves":
		await wolves()
	elif scenario=="post":
		await post()
	elif scenario=="gate":
		await gate()
	else:
		await opening()
	recording = false
	if frames:
		RenderingServer.frame_post_draw.disconnect(capture)
		frames.close()
	print("FIRST ",scenario," checks=",checks," failures=",failures," rendered=",renders," width=",screen)
	u.free()
	cleanup(slot)
	await create_timer(1.5).timeout
	quit(int(failures>0))


func capture() -> void:
	var t := Time.get_ticks_msec()
	if recording and t>=next_frame:
		next_frame = t+49
		var path := "frames/%09d.jpg"%(t-began)
		if root.get_texture().get_image().save_jpg(out.path_join(path),.93)==OK:
			frames.store_line(str(t-began))


func rest(sec: float) -> void:
	if renders:
		await create_timer(sec).timeout
	else:
		for i in ceili(sec/C.STEP):
			u._process(C.STEP)
	await frame()


func press(p: Vector2,down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = down
	e.position = p
	root.push_input(e,true)


func point_at(p: Vector2,seconds := .08) -> void:
	print(Time.get_ticks_msec()-began," ",u.view.get("tick",0)," tap ",p," ",u.hit(p))
	check(Rect2(0,0,screen,720).has_point(p),"point on screen")
	press(p,true)
	await frame()
	await rest(seconds)
	press(p,false)
	await rest(.36)


func button(key: String,seconds := .08) -> void:
	if not u.regions.has(key):
		check(false,"missing "+key+" in "+str(u.regions.keys()))
		return
	var p: Vector2 = u.regions[key].get_center()
	check(u.hit(p)==key,"hit "+key)
	await point_at(p,seconds)


func sweep(a: Vector2,b: Vector2,hold := false) -> void:
	print(Time.get_ticks_msec()-began," ",u.view.get("tick",0)," drag ",a," ",b," hold ",hold)
	check(u.hit(a)=="ground","drag starts on map "+u.hit(a))
	press(a,true)
	if hold:
		await rest(.48)
	for j in 8:
		var e := InputEventScreenDrag.new()
		e.position = a.lerp(b,(j+1)/8.0)
		root.push_input(e,true)
		await process_frame
	press(b,false)
	await rest(.16)


func world(p: Vector2) -> Vector2:
	return u.stage.to_global(u.stage.world_to_screen(p))


func look(p: Vector2) -> void:
	var phase := u.phase
	for i in 5:
		if u.phase!=phase:
			break
		var shift := world(p)-Vector2(screen*.5,356)
		if shift.length()<18:
			break
		var d := shift.clamp(Vector2(-screen+340,-365),Vector2(screen-340,365))
		var start := Vector2(screen*.5,355)-d*.5
		if u.hit(start)!="ground":
			start.y += 70
		var old := world(p)
		await sweep(start,start+d)
		if old.distance_to(world(p))<3:
			break


func pick_one(prefix: String) -> void:
	for k in u.regions.keys():
		if k.begins_with(prefix) and k!=prefix:
			await button(k)
			return
	check(false,"missing "+prefix+" "+str(u.regions.keys()))


func start_default() -> void:
	await shot("00-home")
	await button("depart")
	await button("embark")
	print("new ",u.run.d.run_seed," rules ",u.run.d.rules_version)
	if u.run.d.rules_version==C.WALL_RULES:
		await button("receive/"+u.run.d.opening_offer.options[0])
		await button("keep")
	else:
		check(u.run.d.rules_version==C.FIELD_RULES,"legacy field departure")
	check(u.prep.has("field") and not u.prep.has("flags"),"ordinary field departure")
	check(u.prep.barracks.all(func(b):return b.behavior=="defend"),"defend by default")


func opening() -> void:
	await start_default()
	await button("camp/1")
	await button("prep_priority/2",.72)
	check(u.prep.barracks[1].priority==1,"hold does not toggle")
	await button("assign/s1")
	await shot("01-transfer")
	await button("assign/s1")
	check(not u.prep.barracks[0].card_id,"transfer confirmed")
	await button("camp/0")
	await button("assign/p2")
	await button("page/forge")
	await button("host/s1")
	await button("select/p2")
	await button("info/face")
	await button("stats/1/2")
	await shot("02-stats")
	await button("close")
	await button("part/web_silk")
	await shot("03-organ")
	await button("close")
	await button("cancel")
	await button("page/city")
	check(u.prep.cards.size()==2,"cancel preserves cards")
	await button("camp/0")
	await button("prep_policy/stock")
	await button("stance/attack")
	await button("camp/1")
	await button("stance/attack")
	await button("page/scout")
	await button("field/locate/camp")
	await shot("04-scout")
	await rest(.75)
	await button("start")
	await rest(3.0)
	check(u.view.units.any(func(row):return row.enemy) and u.view.units.any(func(row):return not row.enemy),"actual departures")
	await shot("05-departure")
	await look(Vector2(775,595))
	await rest(3.7)
	await shot("06-contact")
	await button("field/skill")
	await point_at(world(Vector2(768,603)))
	await shot("07-skill")
	await button("field/cast")
	check(u.view.skill.used,"skill activated")
	await rest(1.25)
	await button("city_view")
	await button("field/manage/0")
	await button("city/details")
	await shot("08-full")
	check(u.view.city.barracks[0].status=="满营","full spider reserve")
	await button("city/upgrade")
	check(u.view.city.barracks[0].capacity==3 and u.view.city.gold==6,"spider upgrade")
	await button("field/supply/priority/2")
	await button("field/supply/teleport")
	await button("front")
	await point_at(world(Vector2(216,647)))
	check(u.message_time<=0 and u.field.quote.get("ok",false),"no stale hint")
	await shot("09-teleport")
	await button("field/cast")
	check(u.view.supply.ticket==1,"real teleport")
	await button("city_view")
	await button("field/manage/0")
	await button("city/details")
	await button("field/supply/policy/advance")
	await button("city/close")
	await button("front")
	await button("pause")
	await shot("10-paused")
	await button("resume")
	await look(Vector2(760,625))
	for i in 90:
		if u.phase!=Main.BATTLE:
			break
		if i%4==0 and u.view.units:
			var front := 300.0
			for row in u.view.units:
				if not row.enemy:
					front = maxf(front,row.x)
			if absf(world(Vector2(front,625)).x-screen*.5)>screen*.25:
				await look(Vector2(front,625))
		await rest(.96)
		if i in [5,12,23] and u.phase==Main.BATTLE:
			await shot("11-front-%d"%i)
	print("wave end ",u.phase," ",u.view.get("result")," tick ",u.view.get("tick"))
	check(u.phase==Campaign.REWARD,"natural first wave victory")
	if u.phase!=Campaign.REWARD:
		return
	await rest(.7)
	await shot("12-reward")
	await pick_one("pick/")
	await button("claim")
	check(u.run.d.reward.picked!="","recruited")
	await button("next")
	if "finish" in u.regions:
		await button("finish")
	await shot("13-relic")
	await pick_one("rogue/pick/")
	check(u.phase==Main.PREP and u.run.d.wave_index==2 and not u.rogue.pending(u),"second prep")
	await button("page/scout")
	await look(u.prep.field.posts[0].pos)
	await shot("14-counter")
	await button("start")
	await rest(2.8)
	check(u.phase==Main.BATTLE and u.run.d.wave_index==2 and u.view.tick>40,"second battle")
	await shot("15-second")
	await button("field/locate/danger")
	check(Rect2(0,64,screen,536).has_point(world(u.view.field.posts[0].pos)),"counterattack destination")
	await shot("16-threat")
	await rest(1.2)


func wolves() -> void:
	# Replay entry uses a real, gated loadout. No fabricated units or unlocks.
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"wolf_pack","lord_id":"warden","rules_version":14})
	await rest(.6)
	await button("camp/0")
	await button("stance/rally")
	await point_at(world(Vector2(384,577)))
	await button("field/cast")
	await button("start")
	await rest(3.25)
	var anchor := world(Vector2(384,577))
	await sweep(anchor-Vector2(146,156),anchor+Vector2(101,89),true)
	var pack: Array = u.field.ids.duplicate()
	print("wolves ",pack," ",u.view.units.map(func(row):return [row.kind,row.uid,row.x,row.y]))
	check(pack.size()==2 and pack.all(func(id): return u.field.by_id[id].kind=="wolf"),"box selects natural wolves")
	check(("field/team_save" in u.regions)==u.view.supply.has("assembly"),"only available actions")
	await shot("21-pack")
	var side := Vector2(1010,183)
	await look(Vector2(826,353))
	check(u.field.ids==pack,"pan without losing selection")
	await point_at(world(side))
	print("path ",u.field.receipt)
	check(u.field.receipt.get("field_path",[]).size()>=3,"real wall detour")
	await shot("22-around")
	var crossed := false
	for i in 32:
		await rest(.1)
		for id in pack:
			if id not in u.field.by_id:
				continue
			var row: Dictionary = u.field.by_id[id]
			if row.x>=876 and row.y<241:
				crossed = true
		if crossed:
			break
	check(crossed,"actually crossed behind wall")
	await shot("23-flank")
	var archer := {}
	for row in u.view.units:
		if row.kind=="archer" and row.enemy:
			archer = row
			break
	check(not archer.is_empty(),"archer spawned")
	if not archer:
		return
	await look(Vector2(archer.x,archer.y))
	var target: int = archer.uid
	var feet := u.stage.unit_feet(target)
	print("focus ",target," ",feet," ",u.field.ids)
	check(u.field.ids==pack and u.unit_at(feet).get("uid")==target,"picked actual archer")
	await point_at(feet)
	check(u.field.receipt.get("field_target")==target and u.field.ids==pack,"focus retains pack")
	await shot("24-focus")
	await rest(1.4)
	await shot("25-combat")
	if u.field.ids:
		await button("field/clear")
	check(u.field.ids.is_empty(),"clear")
	await rest(1.2)


func post() -> void:
	await start_default()
	await button("camp/1")
	await button("prep_policy/stock")
	await button("close")
	await button("camp/0")
	await button("stance/defend")
	var altar: Vector2 = u.prep.field.posts[0].pos
	await look(altar)
	await point_at(world(altar))
	await shot("31-defend")
	await button("field/cast")
	check(u.prep.barracks[0].pos.distance_to(altar)<1 and u.prep.barracks[1].pos!=altar,"independent defense points")
	await button("start")
	await look(altar)
	for i in 80:
		if u.view.field.posts[0].active:
			break
		await rest(.24)
	print("post ",u.view.field.posts[0]," ",u.view.tick)
	check(u.view.field.posts[0].active,"captured by real troops")
	await shot("32-held")
	await button("city_view")
	await button("field/manage/1")
	await button("city/details")
	await button("field/supply/teleport")
	await button("front")
	await look(altar)
	await point_at(world(altar+Vector2(83,0)))
	await shot("33-gateway")
	check(u.field.quote.get("ticks")==4*C.TICK_HZ and u.field.quote.get("cost")==3,"real channel cost")
	await button("field/cast")
	check(u.view.reserved==3 and u.view.supply.ticket==1,"reserved once")
	await shot("34-locked")
	await rest(4.2)
	check(u.view.units.any(func(row):return not row.enemy and row.kind=="spider" and Vector2(row.x,row.y).distance_to(altar)<145),"arrived at altar")
	await shot("35-arrived")


func gate() -> void:
	await start_default()
	await button("camp/0")
	await button("prep_policy/stock")
	await button("stance/rally")
	var walls: Array = u.prep.field.obstacles
	var north: Rect2 = walls[2]
	var south: Rect2 = walls[3]
	var bridge := Vector2(north.get_center().x,(north.end.y+south.position.y)*.5)
	await look(bridge)
	await point_at(world(north.get_center()))
	check(not u.field.quote.ok and not u.regions.has("field/cast"),"water blocked")
	await shot("38-bank")
	await point_at(world(bridge))
	check(u.field.quote.ok and u.regions.has("field/cast"),"bridge reachable")
	await shot("39-bridge")
	await button("field/cancel")
	check(u.prep.barracks[0].behavior=="defend","cancel without mutating destination")
	await button("camp/1")
	await button("prep_policy/stock")
	await button("close")
	await button("start")
	await look(Vector2(1200,625))
	for i in 140:
		if u.regions.has("field/locate/gate"):
			break
		await rest(.23)
	await shot("36-warning")
	print("gate ",u.view.field.danger," ",u.view.tick," ",u.view.units.map(func(row):return [row.kind,row.x,row.y]))
	var danger: Vector2 = u.field.points["field/locate/gate"]
	await button("field/locate/gate")
	check(not u.is_in_city() and Rect2(0,64,screen,550).has_point(world(danger)),"warning locates actual danger")
	await shot("37-return")
