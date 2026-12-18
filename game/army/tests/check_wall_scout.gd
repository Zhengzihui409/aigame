extends "res://army/tests/check_wall_controls.gd"
## Current campaign only. Use the actual scouting plan, HUD controls and
## production. No simulated input is sent straight to a rules function.
func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	if renders and not out:
		quit(2)
		return
	for width in [1280,1600]:
		screen = width
		root.size = Vector2i(width,720)
		slot = "rim_%d_%d"%[OS.get_process_id(),screen]
		await frame()
		await mount()
		for seed_value in [1214,20261218]:
			await scout_side(seed_value)
		await navigation()
		u.free()
		cleanup(slot)
	print("WALL_SCOUT checks=",checks," failures=",failures," rendered=",renders)
	await create_timer(1.2).timeout
	quit(int(failures>0))


func travel_box(key: String) -> Rect2:
	if not u.regions.has(key):
		check(false,"missing travel control "+key)
		return Rect2()
	var r: Rect2 = u.regions[key]
	check(r.end.y<=68 and r.size.x>=60 and r.size.y>=62,"full size travel in header "+key)
	for other in u.regions:
		if other!=key:
			check(not r.intersects(u.regions[other]),key+" avoids "+other)
	return r


func scout_side(seed_value: int) -> void:
	u._depart({"chapter_id":"fog_valley","seed":seed_value,"starter_id":"default","lord_id":"warden","rules_version":16})
	await frame()
	await click("receive/"+u.workshop.picker.organ,true)
	await click("keep",true)
	var side: Vector2 = u.run.d.wave.plan[1].pos
	var tag := "north" if side.y<625 else "south"
	var initial := u.prep.duplicate(true)
	var nav := travel_box("page/scout")
	var disclosed := {}
	for row in u.run.d.wave.plan:
		disclosed[row.pos] = true
	check(disclosed==u.minimap.warnings,"no extra entrance")
	check(u.minimap.approaches.size()==2 and side in u.minimap.approaches,"side and main entrance only")
	await shot(tag+"-1-ready")
	await tap(overview(side)+Vector2.LEFT*13,true)
	check(u.stage.visible_world_rect().has_point(side) and u.prep==initial,"find side by map only")
	check(travel_box("page/city")==nav,"same prep shortcut")
	await shot(tag+"-2-scout")
	await click("camp/0",true)
	await shot(tag+"-3-shield")
	await click("stance/defend",true)
	var mark := Vector2(230,180 if side.y<625 else 1070)
	await tap(overview(mark),true)
	check(u.field.aim.get("behavior")=="defend" and not u.field.order and u.prep==initial,"browse only")
	await tap(world(mark),true)
	check(u.field.quote.get("ok",false) and u.prep==initial,"preview only")
	await shot(tag+"-4-preview")
	await click("field/cast",true)
	check(u.prep.barracks[0].behavior=="defend" and u.prep.barracks[0].pos.distance_to(mark)<1,"shield applied")
	check(u.prep.barracks[1]==initial.barracks[1] and u.prep.mana==initial.mana,"other camp and mana")
	print("SCOUT ",screen," seed=",seed_value," mouth=",side," defend=",u.prep.barracks[0].pos," second=",u.prep.barracks[1].pos)
	await click("start",true)
	check(not u.minimap.approaches,"prep arrows retire at battle start")
	await advance(8)
	check(active(0).size()>=2 and active(1).size()>=1,"normal departures")
	await _resume_after_focus_loss("field/select_camp/0")
	await click("field/select_camp/0",true)
	await browse(mark)
	await shot(tag+"-5-defense")


func navigation() -> void:
	var nav := travel_box("city_view")
	var ids := u.field.ids.duplicate()
	var seq: int = u.view.sequence
	await right(nav.get_center())
	check(u.field.ids==ids and not u.is_in_city(),"right button does not activate travel")
	touch(nav.get_center(),true)
	touch(Vector2(442,390),true,1)
	touch(nav.get_center(),false)
	touch(Vector2(442,390),false,1)
	await frame()
	check(u.field.ids==ids and not u.is_in_city(),"second contact cancels travel")
	await click("city_view",true)
	await advance(.35)
	check(u.is_in_city() and travel_box("front")==nav and u.playback_speed()==1,"back to city")
	await click("front")
	await advance(.35)
	check(not u.is_in_city() and u.field.ids==ids and u.view.sequence==seq,"front retains orders")
	await click("field/manage/0",true)
	await click("field/supply/stance/defend",true)
	await browse(Vector2(-200,520))
	check(travel_box("front")==nav,"aim uses same header")
	await click("front",true)
	await advance(.35)
	await right(Vector2(540,300))
	check(not u.field.aim and u.field.ids==ids and u.view.sequence==seq,"right click cancels aim")
	for uid in (active(0)+active(1)).slice(0,4):
		await browse(u.field.position(u.field.by_id[uid]))
		await tap(pick(uid))
		await click("field/team_save",true)
	check(u.view.field.teams.size()==4,"four real squads")
	await browse(u.view.field.camp)
	mouse(Vector2(500,320),MOUSE_BUTTON_WHEEL_UP,true)
	mouse(Vector2(500,320),MOUSE_BUTTON_WHEEL_UP,false)
	await frame()
	check(u.regions.has("zoom_reset") and travel_box("city_view")==nav,"zoom retains travel")
	for key in u.field.points:
		for other in u.regions:
			if other!=key:
				check(not u.regions[key].intersects(u.regions[other]),"four squads avoid "+other)
	await shot("squads")
