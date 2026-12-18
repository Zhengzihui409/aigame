extends "res://army/tests/check_field_orders.gd"
## Run on the joined scene. Natural wave, actual campaign inputs and a private
## save slot. No staged enemies or writes to the battle state.
func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	if renders and not out:
		quit(2)
		return
	for width in [1280,1600]:
		screen = width
		root.size = Vector2i(width,720)
		slot = "wall_controls_%d_%d"%[OS.get_process_id(),width]
		await frame()
		await mount()
		await crossing()
		if u.continuous_field():
			await assemble()
		u.free()
		cleanup(slot)
	print("WALL_CONTROLS checks=",checks," failures=",failures," rendered=",renders)
	await create_timer(1.5).timeout
	quit(int(failures>0))


func overview(p: Vector2) -> Vector2:
	return u.minimap.position+u.minimap.projection*p


func browse(p: Vector2) -> void:
	var frozen := u.battle.state_hash()
	var selected := u.field.ids.duplicate()
	await tap(overview(p),true)
	check(u.battle.state_hash()==frozen and u.field.ids==selected,"browse keeps orders and selection")


func coords(ids: Array) -> Array:
	var result := []
	for uid in ids:
		if uid in u.field.by_id:
			var a: Dictionary = u.field.by_id[uid]
			result.append([uid,roundi(a.x),roundi(a.y),a.intent.op,a.hp])
	return result


func crossing() -> void:
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":16})
	await frame()
	if not u.continuous_field():
		check(false,"requires the core and world branches")
		return
	await shot("01-choice")
	await click("receive/"+u.workshop.picker.organ,true)
	await click("keep",true)
	check(u.prep.materials.size()==1 and u.minimap.terrain.yard==u.prep.field.yard,"credit and overview")
	await shot("02-yard")
	await click("start",true)
	await advance(2)
	# Keep the first two skeletons easy to track for the full journey.
	for k in 2:
		await click("field/manage/%d"%k,true)
		await click("city/details",true)
		await click("field/supply/policy/stop",true)
		await click("city/close",true)
	await advance(4)
	var ids := active(0)
	check(ids.size()==2 and ids.all(func(id): return u.field.by_id[id].x>=80),"deployed")
	if ids.size()!=2:
		return
	await click("field/select_camp/0",true)
	check(u.field.ids==ids,"camp origin")
	await click("field/team_save")
	await shot("03-outside")
	print("OUT ",screen," ",coords(ids))
	var other: Dictionary = u.field.by_id[ids[1]].intent.duplicate(true)
	await tap(pick(ids[0]))
	await click("field/retreat",true)
	check(u.field.ids==[ids[0]] and u.field.by_id[ids[1]].intent==other,"only half retreat")
	await advance(3.5)
	check(u.field.by_id[ids[0]].x<80 and u.field.by_id[ids[1]].x>=80,"one inside")
	await shot("04-half")
	# At 1280 the returning skeleton overlaps the former gate control.
	var foot := u.field.foot(u,u.field.by_id[ids[0]])
	print("DOOR ",screen," foot=",foot," hit=",u.hit(foot)," nav=",u.regions.city_view)
	check(u.hit(foot)=="ground" and not u.regions.city_view.intersects(Rect2(foot-Vector2(32,18),Vector2(64,36))),"clear gate")
	var picked := pick(ids[0])
	var before_pick: int = u.view.sequence
	await tap(picked,true)
	check(not u.field.ids and u.view.sequence==before_pick,"tap returning soldier at door")
	await tap(picked)
	check(u.field.ids==[ids[0]] and u.view.sequence==before_pick,"mouse reselect at door")
	await click("field/select_camp/0",true)
	check(u.field.ids==ids,"select across wall")
	await browse(Vector2(-215,514))
	check(u.is_in_city() and u.playback_speed()==1,"camera alone does not slow")
	var target := Vector2(-35,410)
	var seq: int = u.view.sequence
	await right(world(target))
	check(u.view.sequence==seq+1 and u.field.ids==ids,"right click inside")
	await advance(1.1)
	var saved := coords(ids)
	u.interrupt()
	await frame()
	u.free()
	await mount()
	await click("continue",true)
	check(u.field.ids==ids and coords(ids)==saved and u.battle.paused,"cold resume during recall")
	await click("resume",true)
	await advance(4)
	check(ids.all(func(id): return u.field.by_id[id].x<80 and u.field.by_id[id].intent.op=="hold"),"inside hold")
	print("HOME ",screen," ",coords(ids))
	await browse(Vector2(-210,420))
	await shot("05-street")
	await gestures(ids)
	await management(ids)
	var checkpoint := u.run.snapshot()
	var pending: Dictionary = u.view.wave.plan.back().duplicate()
	pending.actual_tick = -1
	pending.due_tick = u.view.tick+C.SCOUT_LEAD+1
	check(not u.minimap.incoming_at(pending,u.view.tick,true),"suppression defers warning")
	pending.due_tick = u.view.tick-2
	check(u.minimap.incoming_at(pending,u.view.tick,true),"blocked entrance stays pending")
	pending.actual_tick = u.view.tick
	check(not u.minimap.incoming_at(pending,u.view.tick,true),"spawn retires warning")
	await browse(Vector2(0,170))
	seq = u.view.sequence
	hold(world(Vector2(235,165)))
	check(u.field.order.op=="attack_move" and u.playback_speed()==C.PRECISE_SPEED,"long press stages attack")
	touch(world(Vector2(235,165)),false)
	await frame()
	check(u.view.sequence==seq+1 and u.field.ids==ids,"second exit")
	await advance(4.5)
	print("REDEPLOY ",screen," ",coords(ids))
	check(ids.all(func(id): return u.field.by_id[id].x>=80 and u.field.by_id[id].y<245),"exit away from gate")
	await shot("10-north")
	await browse(Vector2(790,160))
	await click("city_view",true)
	await advance(.4)
	check(u.is_in_city() and u.playback_speed()==1 and u.field.ids==ids,"explicit city visit keeps selection")
	check(Rect2(0,65,screen,530).has_point(u.stage.city_slot_screen_rect("plot_0").get_center()),"shortcut reaches buildings")
	check(u.run.restore(checkpoint),"reuse real hold state for unattended siege")
	u.transition()
	u.battle.paused = false
	u.refresh()
	await frame()
	await siege()


func gestures(ids: Array) -> void:
	var seq: int = u.view.sequence
	var a := world(Vector2(-100,313))
	var b := world(Vector2(43,500))
	await click("field/clear",true)
	var map_dir := overview(Vector2(-210,420))
	touch(map_dir,true)
	keyboard(KEY_1)
	keyboard(KEY_1,false)
	touch(b,true,1)
	touch(a,false)
	touch(b,false,1)
	check(not u.field.ids and u.view.sequence==seq,"map capture and second contact")
	mouse(a,MOUSE_BUTTON_LEFT,true)
	motion(b)
	await shot("06-box")
	mouse(b,MOUSE_BUTTON_LEFT,false)
	await frame()
	check(u.field.ids==ids and u.view.sequence==seq,"left drag in town")
	await tap(pick(ids[0]))
	check(u.field.ids==[ids[0]],"left ally in town")
	keyboard(KEY_1)
	keyboard(KEY_1,false)
	check(u.field.ids==ids,"quick team")
	await tap(pick(ids[0]),true)
	check(u.field.ids==[ids[1]],"touch ally in town")
	hold(a)
	check(u.playback_speed()==C.PRECISE_SPEED,"hold slow")
	move(b)
	touch(b,false)
	await frame()
	check(u.field.ids==ids and u.view.sequence==seq and u.playback_speed()==1,"touch box restores speed")
	hold(a)
	touch(b,true,1)
	touch(a,false)
	touch(b,false,1)
	await frame()
	check(not u.field.order and u.field.ids==ids and u.playback_speed()==1,"second finger cancels")
	hold(a)
	u.interrupt()
	touch(a,false)
	await frame()
	check(u.battle.paused and not u.field.order,"background cancels")
	await click("field/assist",true)
	await click("resume",true)
	hold(a)
	check(u.playback_speed()==1,"assist disabled")
	touch(a,false,0,true)
	await click("pause",true)
	await click("field/assist",true)
	await click("resume",true)
	for key in [KEY_D,KEY_A,KEY_W,KEY_S]:
		var start: Rect2 = u.stage.visible_world_rect()
		keyboard(key)
		u.field.tick(u,.45)
		keyboard(key,false)
		check(u.stage.visible_world_rect()!=start and u.playback_speed()==1,"WASD")
	check(u.view.sequence==seq and u.field.ids==ids,"gestures do not issue")
	await frame()


func management(ids: Array) -> void:
	await browse(Vector2(-365,620))
	var seq: int = u.view.sequence
	var plot: Vector2 = u.stage.city_slot_screen_rect("plot_0").get_center()
	await right(plot)
	check(not u.city.open() and u.view.sequence==seq,"no right click through plot")
	await tap(plot,true)
	check(u.city.plot==0 and u.playback_speed()==C.CITY_TIME_SCALE,"plot panel slow")
	await shot("07-plot")
	var quote: Dictionary = u.battle.preview_build(0,"mine")
	check(quote.ok,"affordable building")
	await click("city/build/mine",true)
	check(u.view.city.plots[0]!="" and u.view.city.gold==quote.gold_after and u.field.ids==ids,"build once, keep soldiers")
	seq = u.view.sequence
	await click("city/close",true)
	await tap(u.stage.city_slot_screen_rect("barrack_0").get_center())
	check(u.city.id=="barrack_0" and u.view.sequence==seq,"physical camp")
	await shot("08-camp")
	await click("city/close")
	await click("field/manage/0",true)
	await click("field/supply/stance/rally",true)
	var spot := Vector2(-37,360)
	await browse(Vector2(-220,420))
	await tap(world(spot),true)
	await shot("09-rally")
	await right(world(spot))
	check(u.view.sequence==seq and not u.field.aim,"right cancels without dispatch")
	await click("field/manage/0",true)
	await click("field/supply/stance/rally",true)
	await tap(world(spot),true)
	await click("field/cast",true)
	check(u.view.city.barracks[0].pos.distance_to(spot)<1 and u.field.ids==ids and u.view.sequence==seq+1,"future destination only")
	check(ids.all(func(id): return u.field.by_id[id].intent.op=="hold"),"standing troops unchanged")


func _resume_after_focus_loss(key: String) -> void:
	# An OS pause replaces the battle regions with the pause menu. Exercise
	# the real resume action before reading the next key from that layout.
	var before := u.battle.state_hash()
	var ids := u.field.ids.duplicate()
	u.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frame()
	check(u.battle.paused and u.hud.menu and not u.regions.has(key),"paused at "+key)
	print("FOCUS_OUT ",screen," tick=",u.view.tick," key=",key)
	await click("resume",true)
	check(not u.battle.paused and u.battle.state_hash()==before and u.field.ids==ids,"resume keeps battle and selection")
	check(u.regions.has(key),"restored "+key)


func siege() -> void:
	await click("field/select_camp/0",true)
	var ids := u.field.ids.duplicate()
	var hits := []
	for i in 90:
		await advance(.25)
		if u.phase!=Main.BATTLE:
			break
		for row in u.view.wave.plan:
			var visible: bool = row.actual_tick<0 and not row.cancelled and row.due_tick-u.view.tick<=C.SCOUT_LEAD
			check(u.minimap.warnings.has(row.pos)==visible,"actual warning window")
		hits.clear()
		for hit in u.view.report.gate_hits:
			if u.view.tick-hit.tick<=C.DANGER_HIT_TICKS and hits.all(func(p): return absf(p.y-hit.pos.y)>200):
				hits.append(hit.pos)
		if hits.size()>=2:
			break
	check(hits.size()>=2 and ids.size()==2,"multiple real hits")
	if hits.size()<2:
		return
	await browse(u.view.field.camp)
	await shot("11-alarms")
	edge_targets()
	print("HITS ",screen," tick=",u.view.tick," ",hits," edge=",u.field.points)
	var edges := u.field.points.keys().filter(func(k): return k=="field/locate/gate" or k.begins_with("field/locate/wall"))
	check(edges.size()>=2,"two edge controls without overlap")
	for key in edges:
		if not u.field.points.has(key):
			check(false,"missing alert after browsing "+key)
			return
		var mark: Vector2 = u.field.points[key]
		if key=="field/locate/gate":
			await _resume_after_focus_loss(key)
			check(u.field.points.get(key)==mark,"resume keeps impact position")
		await click(key,true)
		check(world(mark).x<screen*.5 and u.field.ids==ids,"edge alert preserves selection")
		await browse(u.view.field.camp)
	for i in hits.size():
		var p: Vector2 = hits[i]
		check(u.minimap.alarms.has(p) and p.x==u.view.field.wall_x,"actual impact mark")
		await browse(p)
		var pos := world(p)
		# Near the ends of the wall the stage clamps to the map edge.
		var lens: Rect2 = u.stage.visible_world_rect()
		u.stage.browse_world(p,true)
		print("FOCUS ",screen," world=",p," screen=",pos," lens=",lens)
		check(lens.is_equal_approx(u.stage.visible_world_rect()) and Rect2(0,65,screen*.5,530).has_point(pos) and u.field.ids==ids,"focus exact hit outside")
		await shot("12-hit-%d"%i)
		edge_targets()
	# Camera remains at the south hit. Focus a real enemy from inside.
	var foe: Dictionary = u.view.units.filter(func(r): return r.enemy and r.y>1030 and r.x<250).front()
	await right(pick(foe.uid))
	check(ids.all(func(id): return u.field.by_id[id].intent.op=="focus" and u.field.by_id[id].x<80),"target from inside")
	var struck := false
	for step in 210:
		if u.phase!=Main.BATTLE:
			break
		u._process(C.STEP)
		for event in u.battle.events:
			if event.type=="hit" and event.uid in ids:
				check(u.field.by_id[event.uid].x>=80,"attack begins outside")
				print("STRIKE ",screen," ",event," ",coords(ids))
				struck = true
		if struck:
			break
	check(struck,"engaged after crossing")
	await shot("13-strike")


func assemble() -> void:
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":16})
	await frame()
	await click("receive/"+u.workshop.picker.organ,true)
	await click("keep",true)
	for i in 2:
		await click("camp/%d"%i,true)
		await click("stance/attack",true)
	await click("start",true)
	await advance(2.3)
	await click("field/select_camp/0",true)
	await tap(pick(active(1).front()),true)
	check(u.field.ids.size()==3,"select mixed march")
	await click("field/team_save",true)
	await advance(85)
	check(u.phase==Campaign.REWARD,"first victory")
	if u.phase!=Campaign.REWARD:
		return
	for i in 12:
		u._process(.1)
	await frame()
	await choose("pick/")
	await click("claim",true)
	await click("next",true)
	if "finish" in u.regions:
		await click("finish",true)
	await choose("rogue/pick/")
	await click("field/roster/open/1",true)
	for card in ["s1","s1","p2","p2"]:
		await click("field/roster/more/"+card,true)
	await click("field/roster/apply",true)
	await click("start",true)
	await advance(5.9)
	await browse(Vector2(-170,625))
	await _resume_after_focus_loss("field/select_camp/0")
	await click("field/select_camp/0",true)
	check(not u.field.ids and not u.field.from_camp and u.view.field.teams[0].assembly==3,"3/7 waiting excluded")
	await click("field/team/1",true)
	check(u.message_time<=0,"team selection clears previous empty-camp hint")
	await shot("14-wait")
	await click("field/team_depart",true)
	await click("field/select_camp/0",true)
	check(u.field.ids==active(0) and u.field.ids.size()==2,"released soldiers by origin")
	await shot("15-muster")
	await click("field/manage/0",true)
	await click("city/details",true)
	if u.view.idle_cards:
		var card: String = u.view.idle_cards.front()
		var veterans := u.field.ids.duplicate()
		await click("city/pick/"+card,true)
		await shot("16-retrain")
		await click("city/assign",true)
		check(u.view.city.barracks[0].card_id==card,"change training")
		await click("city/close",true)
		await click("field/select_camp/0",true)
		check(u.field.ids==veterans,"retrain preserves veterans")
	else:
		check(false,"expected spare recruit")


func edge_targets() -> void:
	for key in u.field.points:
		var box: Rect2 = u.regions[key]
		var target: Vector2 = u.field.points[key]
		var p := world(target)
		print("RIM ",screen," ",key," target=",target," box=",box)
		check(box.size.x>=56 and box.size.y>=56,"full size alert")
		if p.x<0 or p.x>=screen:
			check(box.end.x<=76 or box.position.x>=screen-76,"side rim")
		elif p.y<65:
			check(box.end.y<=140,"upper rim")
		else:
			check(box.position.y>=530,"lower rim")
		for other in u.regions:
			if other!=key:
				check(not box.intersects(u.regions[other]),"alert avoids "+other)
