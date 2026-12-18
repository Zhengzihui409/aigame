extends "res://army/tests/check_wall.gd"
## Rule 16. Headless runs cover commands, motion and projection. In a window
## compare the same frozen scene with and without the two ground actors.
const Stage = preload("res://army/view/army_stage.gd")
var stage := Stage.new()
var render := DisplayServer.get_name()!="headless"


func _initialize() -> void:
	_run_west.call_deferred()


func _run_west() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	root.add_child(stage)
	stage.set_viewport_size(Vector2(1280,720))
	if "strict-pier" in OS.get_cmdline_user_args():
		await _pier_stop()
		print("PIER_STOP checks=",checks," failures=",failures)
		quit(int(failures>0))
		return
	_orders_on_stone()
	for zoom in [.515,1.85]:
		for y in [14.,277.25,450.,625.,800.,1128.125,1236.]:
			_cross(y,zoom)
		await _siege(zoom)
		if render:
			for y in [277.,625.,973.]:
				await _layers(y,zoom)
	stage.bind(isolated())
	stage.set_view_zoom(.1)
	check(is_equal_approx(stage.view_zoom(),.72),"old field keeps its zoom floor")
	check(log.problems==0,"engine log")
	print("WEST_WALL checks=",checks," failures=",failures," render=",render)
	quit(int(failures>0))


func _orders_on_stone() -> void:
	var b := quiet()
	var city: Dictionary = b.d.city
	var ids := []
	for x in [180,220,260]:
		ids.append(add(b,"skeleton",Vector2(x,277)).uid)
	for y in range(14,1237):
		var a := Vector2(79,y)
		var z := Vector2(81,y)
		check(M.walkable(city.field,a) and M.walkable(city.field,z) and M.visible(city.field,a,z)
			and M.visible(city.field,z,a),"passage y=%d"%y)
	for y in [14.,449.75,450.,625.,800.,800.25,1236.]:
		var inner := -99. if y>=450 and y<=800 else -18.
		for x in [12.,79.75,80.,82.]:
			var p := Vector2(x,y)
			var expected := Vector2(inner if x<80 else 94.,y)
			var order := {"op":"stance","behavior":"defend","slot":0,"pos":p}
			var preview := b.field_preview(order)
			check(preview.ok and preview.pos==expected and preview.path.back()==expected,"stance preview "+str(p))
			check(b.field_issue(order).ok and city.barracks[0].pos==expected,"defend "+str(p))
			for op in ["move","attack_move","hold"]:
				var result := b.field_issue({"op":op,"ids":ids,"pos":p})
				check(result.ok and result.pos==expected,"order "+str(p))
				for u in b.d.units:
					var slot_pos: Vector2 = u.intent.slot
					check(M.walkable(city.field,slot_pos) and M.floor_point(city.field,slot_pos)==slot_pos
						and (slot_pos.x<80)==(x<80),"formation "+str(slot_pos))
	check(M.floor_point({},M.GATE)==M.GATE,"old field keeps stops")


func _camera(b: Battle, y: float, zoom: float) -> void:
	stage.bind(b)
	stage.set_view_zoom(.1 if zoom<1 else 3.)
	stage.focus_world(Vector2(80,y))
	check(is_equal_approx(stage.view_zoom(),zoom),"zoom clamp")
	var p := Vector2(80,y)
	var at := stage.world_to_screen(p)
	check(stage.visible_world_rect().has_point(p) and stage.screen_to_world(at).distance_to(p)<.002,"wall projection")
	var base: Vector2 = stage._open.wall.xf*p
	check(base.distance_to(Vector2(0,360+(y-625)*1.04))<.002,"masonry anchor")
	check((base*stage._field.scale+stage._field.position).distance_to(at)<.002,"wall and actors align")


func _cross(y: float, zoom: float) -> void:
	var b := quiet()
	var u := add(b,"skeleton",Vector2(-110,y))
	_camera(b,y,zoom)
	# Feed both sides of a screen-space tap back to the real stance API.
	for x in [78.,82.]:
		var tap := stage.world_to_screen(Vector2(x,y))
		var hit := stage.screen_to_world(tap)
		var order := {"op":"stance","slot":0,"behavior":"defend","pos":hit}
		# Test exact Y limits separately, without subpixel round-off at the map edge.
		if y>14 and y<1236:
			var stop := b.field_issue(order)
			check(stop.ok and (stop.pos.x<=-18 if x<80 else stop.pos.x>=94),"tap wall "+str(hit))
	stage.set_overlay({"field_selected":[u.uid]})
	for dest in [160.,-110.]:
		issue(b,{"op":"move","ids":[u.uid],"pos":Vector2(dest,y)})
		var crossed := 0
		var picked := true
		for i in 120:
			var last := M.point(u)
			stage.consume_events(b.step())
			stage.tick_visual(C.STEP,false)
			var feet := stage.unit_feet(u.uid)
			picked = picked and stage.unit_at_screen(feet).get("id")==u.uid and stage._overlay.field_selected==[u.uid]
			picked = picked and stage.screen_to_world(feet).distance_to(M.point(u))<.01 and absf(u.y-y)<.01
			if (last.x<80)!=(u.x<80):
				crossed += 1
			if absf(u.x-dest)<5:
				break
		check(crossed==1 and absf(u.x-dest)<5,"cross y=%s dest=%s actual=%s"%[y,dest,M.point(u)])
		check(picked and stage._exiting.is_empty(),"selected ground path y=%s"%y)


func _siege(zoom: float) -> void:
	var b := quiet()
	stage.set_overlay({})
	var foe := add(b,"bone_guard",Vector2(288,1128.125),true)
	_camera(b,foe.y,zoom)
	var hp: int = b.d.city.gate_hp
	var hits := 0
	for i in 260:
		var events := b.step()
		stage.consume_events(events)
		stage.tick_visual(C.STEP,false)
		check(foe.x>=M.GATE.x+M.RADIUS,"grass side")
		for e in events:
			if e.type!="gate_hit":
				continue
			hits += 1
			hp -= foe.damage
			var mark := Vector2(80,foe.y)
			check(e.uid==foe.uid and e.from==M.point(foe) and e.pos==mark,"contact from actual attacker")
			check(stage._open.wall.hits.has(mark) and b.d.report.gate_hits.back().pos==mark,"crack at wall")
			var feet := stage.unit_feet(foe.uid)
			var delta := feet-stage.world_to_screen(mark)
			check(stage.screen_to_world(feet).distance_to(e.from)<.01 and absf(delta.y)<.01
				and delta.x>=14*1.68*zoom-.01,"feet east of impact")
			if render and hits==1:
				await _frame("hit-%d"%roundi(zoom*1000))
		check(b.d.city.gate_hp==hp and b.d.report.gate_hits.size()==hits,"one charge per contact")
		if hits==2:
			break
	check(hits==2,"repeat attack")


func _frame(label: String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size()==Vector2i(1280,720),"window size")
	var folder := OS.get_environment("ARMY_UI_OUT")
	if folder and label:
		check(image.save_png(folder.path_join(label+".png"))==OK,"capture")
	return image


func _layers(y: float, zoom: float) -> void:
	var b := quiet()
	stage.set_overlay({})
	_camera(b,y,zoom)
	var empty := await _frame("")
	var ally := add(b,"skeleton",Vector2(31,y))
	var foe := add(b,"bone_guard",Vector2(94,y),true)
	_camera(b,y,zoom)
	stage.set_overlay({"field_selected":[ally.uid]})
	var full := await _frame("layer-%d-%d"%[y,roundi(zoom*1000)])
	var inner := _body_change(empty,full,ally.uid,zoom)
	var outer := _body_change(empty,full,foe.uid,zoom)
	check(inner<.02 and outer>.08,"ground layers "+str(y))
	# At the wall plane the ally must draw over the wall. Remove the
	# enemy for this comparison so it cannot account for the changed pixels.
	var edge := quiet()
	var front := add(edge,"skeleton",Vector2(80,y))
	_camera(edge,y,zoom)
	var over := await _frame("edge-%d-%d"%[y,roundi(zoom*1000)])
	var boundary := _body_change(empty,over,front.uid,zoom)
	check(boundary>.08,"emerges at the wall plane "+str(y))
	print("LAYER y=",y," zoom=",zoom," inner=",inner," boundary=",boundary," outer=",outer)


func _body_change(empty: Image, full: Image, uid: int, zoom: float) -> float:
	# Sample the torso, excluding the selection ring and ground shadow.
	var feet := stage.unit_feet(uid)
	var changed := 0
	var total := 0
	for dx in range(-12,13):
		for dy in range(-48,-12):
			var p := Vector2i(feet+Vector2(dx,dy)*zoom)
			var diff := full.get_pixelv(p)-empty.get_pixelv(p)
			changed += int(absf(diff.r)+absf(diff.g)+absf(diff.b)>.15)
			total += 1
	return float(changed)/total


# Standalone reproduction for the protruding river pier. Do not apply this
# alpha check to the gate road, which intentionally shares the stone plate.
func _pier_stop() -> void:
	var b := quiet()
	var ally := add(b,"skeleton",Vector2(-110,1236))
	_camera(b,1236,1.85)
	stage.set_overlay({"field_selected":[ally.uid]})
	var order := issue(b,{"op":"move","ids":[ally.uid],"pos":Vector2(81,1236)})
	var crossed := false
	for i in 85:
		stage.consume_events(b.step())
		stage.tick_visual(C.STEP,false)
		if not crossed and ally.x>=M.GATE.x:
			crossed = true
			print("CROSS ",b.d.tick," ",M.point(ally))
			if render:
				await _frame("pier-cross")
	check(crossed and ally.intent.op=="hold" and M.point(ally).distance_to(order.pos)<5,"arrival")
	if render:
		await _frame("pier-hold")
	var plate := Image.new()
	var source := FileAccess.get_file_as_bytes("res://army/art/rampart/western_curtain.png")
	if plate.load_png_from_buffer(source)!=OK:
		check(false,"read original pier coverage")
		return
	var local: Vector2 = stage._open.wall.xf*M.point(ally)-stage._open.wall.xf*M.GATE
	var texel := Vector2i((local+Vector2(320,950))*Vector2(plate.get_size())/Vector2(448,1860))
	var opacity := plate.get_pixelv(texel).a
	print("PIER ",b.d.tick," ",M.point(ally)," texel=",texel," alpha=",opacity)
	check(opacity<.5,"stationary feet clear of the opaque pier")
