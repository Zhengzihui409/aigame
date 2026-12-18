extends "res://army/tests/check_flags_ui.gd"
## Actual rule-14 campaign. Freeze between gestures to compare the entire sim,
## including orders, mana, supply, skill, RNG and pending events, byte for byte.
const Map = preload("res://army/view/army_minimap.gd")


func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	if renders and not out:
		quit(2)
		return
	for width in [1280,1600]:
		screen = width
		root.size = Vector2i(width,720)
		await frame()
		slot = "overview_%d_%d"%[OS.get_process_id(),screen]
		await mount()
		await start()
		await tour()
		await alarm()
		await relic()
		if FileAccess.file_exists(out.path_join("boss.bin")):
			await chapter_samples()
		if renders:
			await live()
		u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":13})
		await frame()
		check(not u.minimap.visible and Map.KEY not in u.regions and not u.prep.has("field"),"legacy interface")
		u.free()
		cleanup(slot)
	print("MINIMAP checks=",checks," failures=",failures," rendered=",renders)
	await create_timer(1.2).timeout
	quit(int(failures>0))


func start() -> void:
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":14})
	await frame()


func live() -> void:
	await start()
	u.set_process(true)
	await click("start",true)
	await create_timer(3.2).timeout
	check(u.view.tick>40 and not u.battle.paused,"live clock")
	var ally: int = u.view.units.filter(func(a): return not a.enemy).front().uid
	await tap(u.stage.unit_center(ally),true)
	var before := proof()
	check(ally in u.field.ids,"live selection")
	var pos := map_point(u.view.field.camp)
	touch(pos,true)
	move(pos-Vector2(52,-20))
	move(pos)
	touch(Vector2(screen/2,340),false)
	check(before==proof(),"live drag leaves sim unchanged at input boundary")
	await frame()
	var target: Dictionary = u.view.units.filter(func(a): return a.enemy).front()
	await tap(u.stage.unit_center(target.uid),true)
	check(u.field.by_id[ally].intent.op=="focus","live focus")
	await tap(map_point(u.view.field.bounds.get_center()))
	await tap(screen_pos(Vector2(980,635)),true)
	check(u.field.by_id[ally].intent.op=="move" and u.battle.d.sequence==before[1]+2,"live move")
	print("LIVE ",screen," tick=",u.view.tick," ids=",u.field.ids," seq=",u.battle.d.sequence)
	u.set_process(false)


func sample_data(id: String) -> Dictionary:
	var file := FileAccess.open(out.path_join(id+".bin"),FileAccess.READ)
	check(file!=null,"first run minimap_samples")
	return file.get_var() if file else {}


func chapter_samples() -> void:
	for id in ["dense","boss"]:
		check(u.run.restore(sample_data(id)),"restore "+id)
		u.transition()
		u.battle.paused = false
		u.refresh()
		await frame()
		var rows: Array = u.view.units.filter(func(a): return a.is_boss if id=="boss" else a.engaged)
		check(not rows.is_empty(),"live "+id)
		var keep := proof()
		await tap(map_point(Vector2(rows.front().x,rows.front().y)),true)
		await click("rogue/case",true)
		visible_map(id)
		check(keep==proof(),"unchanged "+id)
		await shot("11-dense" if id=="dense" else "12-boss")


func map_point(p: Vector2) -> Vector2:
	return u.minimap.position+u.minimap.projection*p


func screen_pos(p: Vector2) -> Vector2:
	return u.stage.to_global(u.stage.world_to_screen(p))


func visible_map(label: String) -> void:
	check(u.minimap.visible and u.regions.has(Map.KEY),label)
	for k in u.regions:
		if k!=Map.KEY:
			check(not u.regions[Map.KEY].intersects(u.regions[k]),label+" avoids "+k)
	var r := u.minimap.frame
	check(r.has_area() and Map.INNER.grow(.01).encloses(r),label+" clipped")
	var corner: Vector2 = u.stage.screen_to_world(Vector2.ZERO)
	var far: Vector2 = u.stage.screen_to_world(Vector2(screen,720))
	var expected := Rect2(map_point(corner)-u.minimap.position,map_point(far)-map_point(corner)).intersection(Map.INNER)
	check(expected.is_equal_approx(r),label+" inverse projection")


func proof() -> Array:
	return [u.battle.state_hash(),u.battle.d.sequence,u.battle.d.city.mana,u.battle.d.reserved,
		u.field.ids.duplicate(),u.field.pool.duplicate(),u.field.group]


func tour() -> void:
	var f: Dictionary = u.prep.field
	var center: Vector2 = f.bounds.get_center()
	visible_map("city")
	await shot("01-city")
	await click("help",true)
	check(not u.minimap.visible,"prep modal above overview")
	await click("close",true)
	await tap(map_point(center),true)
	check(not u.is_in_city(),"scout")
	var painting := [0,0,0]
	u.draw.connect(func(): painting[0]+=1)
	u.minimap.draw.connect(func(): painting[1]+=1)
	u.minimap.lens.draw.connect(func(): painting[2]+=1)
	touch(map_point(center),true)
	for i in 8:
		move(map_point(center+Vector2(i*50,-i*22)))
		await frame()
	touch(map_point(center),false)
	await frame()
	print("PAN ",screen," hud/terrain/lens=",painting)
	check(painting[0]==0 and painting[1]==0 and painting[2]>=7,"retained HUD and terrain")
	visible_map("scout")
	await shot("02-scout")
	await click("start",true)
	await advance(3.5)
	var first: int = u.view.units.filter(func(a): return not a.enemy).front().uid
	await tap(u.stage.unit_center(first),true)
	check(first in u.field.ids,"select real ally")
	var keep := proof()
	print("BEFORE ",screen," ",keep)
	await shot("03-selected")
	var foe: Dictionary = u.view.units.filter(func(a): return a.enemy).front()
	var enemy := Vector2(foe.x,foe.y)
	await tap(map_point(enemy))
	check(keep==proof(),"mouse locates without issuing")
	visible_map("far")
	await shot("04-far")
	await tap(u.stage.unit_center(foe.uid),true)
	check(u.field.by_id[first].intent.op=="focus" and u.field.by_id[first].intent.target==foe.uid,"tap enemy focuses")
	keep = proof()
	var start_at := map_point(center)
	touch(start_at,true)
	move(Vector2(screen+60,-60))
	await frame()
	visible_map("north east")
	var east: float = u.stage.camera_x()
	move(Vector2(-20,800))
	await frame()
	check(u.is_in_city(),"over edge to city")
	visible_map("return")
	await shot("05-return")
	move(map_point(f.camp))
	touch(Vector2(510,400),false)
	await frame()
	check(not u.is_in_city() and u.stage.camera_x()<=east and keep==proof(),"reverse drag preserves focus")
	await tap(map_point(center),true)
	var dest := center+Vector2(-50,80)
	await tap(screen_pos(dest),true)
	check(u.field.by_id[first].intent.op=="move" and u.field.ids==keep[4],"second order preserves selection")
	await shot("06-order")
	keep = proof()
	print("AFTER ORDERS ",screen," ",keep)
	touch(start_at,true)
	touch(Vector2(612,450),true,1)
	var fixed := u.stage.visible_world_rect()
	move(map_point(f.gate))
	touch(start_at,false)
	touch(Vector2(612,450),false,1)
	check(fixed==u.stage.visible_world_rect() and keep==proof(),"second finger cancels overview")
	touch(Vector2(350,380),true)
	touch(Vector2(750,380),true,1)
	move(Vector2(112,380))
	touch(Vector2(112,380),false)
	touch(Vector2(750,380),false,1)
	await frame()
	check(u.zoom_level()>1 and keep==proof(),"field pinch")
	visible_map("zoom")
	await shot("07-zoom")
	await click("field/skill",true)
	await tap(map_point(f.gate),true)
	check(u.field.aim.get("op")=="skill" and not u.field.order and keep==proof(),"skill aim unchanged")
	touch(screen_pos(Vector2(300,620)),true)
	move(start_at)
	touch(start_at,false)
	await frame()
	check(not u.field.order and keep==proof(),"aim dragged over overview")
	if u.field.aim:
		await click("field/cancel",true)
	touch(start_at,true)
	u.interrupt()
	touch(Vector2(555,370),false)
	await frame()
	check(not u.minimap.visible and u.hud.menu,"interrupt")
	fixed = u.stage.visible_world_rect()
	await tap(start_at,true)
	check(fixed==u.stage.visible_world_rect() and keep==proof(),"pause blocks map")
	await click("resume",true)
	await tap(map_point(f.camp),true)
	check(keep==proof() and not u.battle.paused,"resume")
	print("AFTER NAVIGATION ",screen," ",proof())
	if not renders:
		await boundaries(f)


func boundaries(f: Dictionary) -> void:
	var keep := proof()
	var at := map_point(f.camp)
	for button in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
		for down in [true,false]:
			var e := InputEventMouseButton.new()
			e.button_index = button
			e.position = at if down else Vector2(555,315)
			e.pressed = down
			check(u.minimap.capture(u,e),"consume extra mouse button across boundary")
	for zoom in [.72,1.85]:
		u.zoom_to(zoom,Vector2(screen*.5,360))
		for p in [f.bounds.position,f.bounds.end,f.gate,f.camp]:
			touch(map_point(p),true)
			touch(map_point(p),false,0,true)
			await frame()
			visible_map("zoom edge")
			check(u.minimap._held.is_empty() and keep==proof(),"cancel preserves simulation")
	var cast := map_point(f.gate)
	await click("field/skill",true)
	touch(Vector2(420,300),true)
	touch(cast,true,1)
	touch(cast,false,1)
	touch(Vector2(420,300),false)
	check(not u.field.aim and not u.field.order and keep==proof(),"cancel field aim with second touch on map")


func alarm() -> void:
	await start()
	for i in 2:
		await click("camp/%d"%i,true)
		await click("prep_policy/stock",true)
		await click("close",true)
	await click("start",true)
	var f: Dictionary = u.view.field
	await tap(map_point(f.camp))
	for i in 80:
		await advance(.5)
		if u.phase!=Main.BATTLE or u.view.field.danger.level>0:
			break
	check(u.phase==Main.BATTLE and u.minimap.danger.get("level",0)>0,"real threat")
	if u.phase!=Main.BATTLE:
		return
	visible_map("alarm")
	await shot("08-danger")
	var keep := proof()
	await tap(map_point(u.minimap.terrain.yard.get_center()),true)
	check(u.is_in_city(),"enter city")
	await tap(map_point(f.gate)+Vector2(-5,-8),true)
	check(not u.is_in_city() and Rect2(0,62,screen,515).has_point(screen_pos(f.gate)) and proof()==keep,"gate warning prioritizes outside")
	await shot("09-gate")
	await tap(map_point(f.camp),true)
	await click("field/locate/gate",true)
	check(proof()==keep and not u.is_in_city(),"edge alert")


func pick(prefix: String) -> void:
	for key in u.regions:
		if key.begins_with(prefix):
			await click(key,true)
			return
	check(false,"missing "+prefix)


func relic() -> void:
	await start()
	for i in 2:
		await click("camp/%d"%i,true)
		await click("stance/attack",true)
	await click("start",true)
	for i in 90:
		if u.phase!=Main.BATTLE:
			break
		await advance(1)
	check(u.phase==Campaign.REWARD,"ordinary victory")
	if u.phase!=Campaign.REWARD:
		return
	for i in 6:
		u._process(.5)
	await frame()
	await pick("pick/")
	await click("claim",true)
	await click("next",true)
	if "finish" in u.regions:
		await click("finish",true)
	check(not u.minimap.visible,"reward above map")
	await pick("rogue/pick/")
	await click("rogue/case",true)
	visible_map("relic prep")
	await pick("rogue/info/")
	check(not u.minimap.visible,"detail above map")
	await click("rogue/close",true)
	await click("start",true)
	await advance(1.5)
	await click("rogue/case",true)
	visible_map("relic battle")
	await shot("10-relic")
	var keep := proof()
	await pick("rogue/info/")
	check(proof()==keep and u.message_time>0,"view relic without spending")
	for row in u.view.wave.plan:
		if row.actual_tick<0 and not row.cancelled:
			var pending: Array = [row]
			check(Map.entrances(pending,row.due_tick-C.SCOUT_LEAD).has(row.pos),"warning lead")
			if row.due_tick>C.SCOUT_LEAD:
				check(not Map.entrances(pending,row.due_tick-C.SCOUT_LEAD-1),"no early warning")
		elif row.actual_tick>=0:
			check(not Map.entrances([row],u.view.tick),"no live batch leak")
