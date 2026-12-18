extends "res://army/tests/check_open_field_stage.gd"
## Compatible snapshot tests use the existing stage fixture. 'live' requires
## the merged campaign and drives the real Battle via player commands.
var width := 1280


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args:
		folder = args[0]
	width = root.size.x if render else 1280
	root.add_child(stage)
	stage.set_viewport_size(Vector2(width,720))
	if "live" in args:
		await _wall_battle()
	elif "joints" in args:
		await _joints()
		if render:
			await _cost(true)
	elif "perf" in args or "wall" in args:
		await _cost()
	else:
		await _inspect()
	print("RAMPART width=",width," checks=",checks," failures=",failures)
	viewport.free()
	quit(int(failures>0))


func _capture(label: String) -> void:
	if render:
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size()==Vector2i(width,720),"window dimensions")
		check(image.save_png(folder.path_join(label+".png"))==OK,"capture")
		for x in [2,width-3]:
			for y in [2,717]:
				check(image.get_pixel(x,y).b>.045,"corner coverage "+label)


func _world(n := -1):
	var f := Fixture.new(n)
	var obstacles := []
	for spot in Stage.Citadel.FIXED.values()+Stage.Citadel.PLOTS:
		obstacles.append(Rect2(spot+Vector2(-52,207),Vector2(104,68)))
	f.field.merge({"wall_x":80.,"yard":Rect2(-820,0,900,1250),"home_obstacles":obstacles,
		"exits":[Vector2(1812,102),Vector2(1808,625),Vector2(1770,1118)]})
	f.d.wave.plan = [{"pos":Vector2(1812,119),"due_tick":208},{"pos":Vector2(1770,1116),"due_tick":226}]
	return f


func _inspect() -> void:
	var f = _world()
	var u: Dictionary = f.d.units.front()
	u.x = -74
	u.y = 287
	stage.bind(f)
	var field := stage._open
	var wall := field.wall
	var pines := wall.north_pines
	var brook := wall.south_brook
	check(field.find_children("*","SubViewport",true,false).is_empty(),"no offscreen forest")
	check(pines.get_parent()==field and brook.get_parent()==field and field._deck.get_index()<pines.get_index()
		and pines.get_index()<brook.get_index() and brook.get_index()<wall.get_index(),"independent entrance layers")
	check(pines.transform==Transform2D.IDENTITY and brook.transform==Transform2D.IDENTITY,"same ground projection")
	wall.hide()
	check(not pines.visible and not brook.visible,"hide both entrances")
	wall.show()
	check(pines.is_visible_in_tree() and brook.is_visible_in_tree(),"restore both entrances")
	stage.set_overlay({"field_selected":[u.uid]})
	check(stage.field_overview().yard==f.field.yard and stage.field_overview().exits==f.field.exits,"overview")
	stage.focus_world(Vector2(-325,625))
	for slot in Stage.Citadel.slots(f.d.city):
		var key := Stage.Citadel.key_of(slot)
		var rect := stage.city_slot_screen_rect(key)
		var click := stage.pick_city_slot(rect.get_center())
		check(not click.is_empty() and Stage.Citadel.key_of(click)==key,"slot "+key)
		if key=="barrack_0":
			stage.set_overlay({"field_selected":[u.uid],"selected_city_id":key})
	await _capture("city")
	var cover: Vector2 = Stage.Citadel.FIXED.hall+Vector2(0,181)
	u.x = cover.x
	u.y = cover.y
	stage.sync_state()
	await _capture("cover")
	check(stage.unit_at_screen(stage.unit_feet(u.uid)).get("id")==u.uid,"roof pick")
	u.x = -74
	u.y = 287
	stage.sync_state()
	stage.focus_world(Vector2(80,625))
	await _capture("gate")
	stage.set_view_zoom(1.41)
	stage.focus_world(Vector2(80,287))
	for side in [1,-1]:
		var last := stage.unit_feet(u.uid)
		var distance: float = stage._actors.motion[u.uid].distance
		for j in 25:
			u.x += 8*side
			f.d.tick += 1
			stage.sync_state()
			for k in 3:
				stage.tick_visual(C.STEP/3.,false)
				var p := stage.unit_feet(u.uid)
				check(p.distance_to(last)<23 and (p.x-last.x)*side>=0,"continuous")
				check(stage.unit_at_screen(p).get("id")==u.uid,"pick")
				check(stage._actors.motion[u.uid].distance>=distance,"gait")
				check(stage._by_id[u.uid].organs==u.organs,"organs")
				distance = stage._actors.motion[u.uid].distance
				last = p
			if j in [1,8,14,19,24]:
				await _capture(("out" if side==1 else "back")+str(j))
			if j==18:
				stage.tick_visual(0.,true)
				var mark := stage.unit_feet(u.uid)
				stage.tick_visual(1.,true)
				check(stage.unit_feet(u.uid)==mark,"paused")
				stage.tick_visual(0.,false)
		check(stage._exiting.is_empty(),"no staged exits")
	stage.set_view_zoom(.72)
	stage.focus_world(Vector2(80,565))
	var marks := [Vector2(80,212),Vector2(80,495),Vector2(80,532),Vector2(80,899)]
	var events := []
	for pos in marks:
		events.append({"type":"gate_hit","pos":pos,"from":Vector2(291,pos.y),"uid":7,"tick":f.d.tick})
	stage.consume_events(events)
	stage.tick_visual(.098,false)
	for pos in marks:
		check(pos in stage._open.wall.hits,"crack")
		check(stage._fx.pool.any(func(e): return e.type=="arrow" and e.q==pos and e.p==Vector2(291,pos.y)),"arrow")
	await _capture("hits")
	stage.consume_events([{"type":"city_repair"}])
	stage.tick_visual(.19,false)
	check(stage._open.wall.hits.is_empty(),"repair")
	await _capture("repair")
	for zoom in [.72,1.85]:
		stage.set_view_zoom(zoom)
		for x in [-820,80,2000]:
			for y in [0,1250]:
				var point := Vector2(x,y)
				stage.browse_world(point,x==80)
				check(stage.visible_world_rect().has_point(point),"corner "+str(point))
				check(stage.screen_to_world(stage.world_to_screen(point)).distance_to(point)<.002,"roundtrip")
				await _capture("edge-%d-%d-%d"%[zoom*100,x,y])
	stage.reset_view_zoom()
	var targets := {"bridge":Vector2(1510,342),"north":Vector2(1812,102),"south":Vector2(1770,1118),"camp":Vector2(1920,625)}
	for target in targets:
		stage.focus_world(targets[target])
		await _capture(target)
	stage.bind(Fixture.new())
	check(not stage.field_overview().has("wall_x") and not stage._open.wall.visible,"legacy return")
	check(not pines.visible and not brook.visible,"legacy field has no wall scenery")
	stage.bind(f)
	check(pines==wall.north_pines and brook==wall.south_brook and pines.is_visible_in_tree()
		and brook.is_visible_in_tree(),"reuse both entrances after legacy field")
	stage.bind(Battle.new())
	check(stage.field_layout().is_empty() and not stage._open.visible,"lane return")


func _wall_battle() -> void:
	var run = Campaign.start_chapter("fog_valley",1214,"default","warden",true,"normal",16)
	if not run or not run.d.city.field.has("wall_x"):
		check(false,"needs rule 16")
		return
	check(run.claim_opening_organ(run.d.opening_offer.options.front()),"opening")
	for i in run.d.city.barracks.size():
		var order := {"op":"stance","slot":i,"behavior":"defend","pos":Vector2(182,277) if i==0 else Vector2(-62,953)}
		check(run.field_issue(order).ok,"defend")
	stage.set_preview_state({"city":run.d.city,"wave_spec":run.d.wave})
	stage.focus_world(run.d.wave.plan[0].pos)
	await _capture("plan")
	check(run.start_battle(),"start")
	var b = run.battle
	stage.bind(b)
	stage.focus_world(Vector2(-270,623))
	var phase := 0
	var uid := -1
	var last := Vector2.ZERO
	var contacts := {}
	var streak := 0
	var peak := 0
	for k in 1800:
		if b.d.result!="":
			break
		var events: Array = b.step()
		stage.consume_events(events)
		for frame in 3:
			stage.tick_visual(C.STEP/3.,false)
		check(stage._exiting.is_empty() and stage._by_id.size()==b.d.units.size(),"one rig per soldier")
		if k==5:
			await _capture("barracks")
		for row in events:
			if row.type=="gate_hit":
				check(row.pos.x==80 and row.pos.y==row.from.y and row.pos in stage._open.wall.hits,"event contact")
				contacts[row.pos] = true
		if phase==0:
			for a in b.d.units:
				if not a.enemy and a.intent.pos.y<500:
					uid = a.uid
					phase = 1
					last = Vector2(a.x,a.y)
					stage.set_overlay({"field_selected":[uid]})
					break
		if uid in stage._by_id:
			var u: Dictionary = stage._by_id[uid]
			var point := Vector2(u.x,u.y)
			check(point.distance_to(last)<38,"no jump")
			check(stage.screen_to_world(stage.unit_feet(uid)).distance_to(point)<.01,"feet sync")
			if phase==1 and point.x>30:
				stage.focus_world(Vector2(80,point.y))
				await _capture("cross-out")
				phase = 2
			elif phase==2 and point.x>=157:
				await _capture("guard")
				check(b.field_issue({"op":"retreat","ids":[uid]}).ok,"retreat")
				phase = 3
			elif phase==3 and point.x<80:
				await _capture("retreat")
				check(b.field_issue({"op":"move","ids":[uid],"pos":Vector2(-53,804)}).ok,"change line")
				phase = 4
			elif phase==4 and point.y>786:
				stage.focus_world(Vector2(80,point.y))
				await _capture("inner")
				check(b.field_issue({"op":"move","ids":[uid],"pos":Vector2(210,878)}).ok,"return")
				phase = 5
			elif phase==5 and point.x>80:
				await _capture("rejoin")
				check(b.field_issue({"op":"retreat","ids":[uid]}).ok,"withdraw")
				phase = 6
			if (last.x<80)!=(point.x<80):
				print("CROSS tick=",b.d.tick," uid=",uid," pos=",point," hp=",u.hp," gait=",stage._actors.motion[uid].distance)
			last = point
		var count: int = stage._open.wall.hits.size()
		if count>peak:
			peak = count
			if peak in [1,2,4,8]:
				stage.set_view_zoom(.83)
				var lo := INF
				var hi := -INF
				for hit in stage._open.wall.hits:
					lo = minf(lo,hit.y)
					hi = maxf(hi,hit.y)
				stage.browse_world(Vector2(80,(lo+hi)*.5),true)
				if peak==2:
					for hit in stage._open.wall.hits:
						check(stage.visible_world_rect().has_point(hit),"both hits visible")
				await _capture("assault-"+str(peak))
		if peak>=2 and phase>=6:
			streak += 1
			if streak>40:
				break
	var active := stage._open.wall.hits.duplicate()
	stage.bind(b)
	check(stage._open.wall.hits.keys()==active.keys(),"reload cracks without replay")
	check(stage._fx._active.is_empty(),"no repeated shot")
	check(phase==6,"three crossings")
	check(peak>=2,"simultaneous damage")
	print("LIVE tick=",b.d.tick," phase=",phase," hits=",contacts.keys().slice(0,8)," peak=",peak," uid=",uid)


# Repeatable crops of the return, gate apron and two southern tower bases.
func _joints() -> void:
	var f = _world(0)
	stage.bind(f)
	var redraws := [0]
	stage._open.wall.draw.connect(func(): redraws[0] += 1)
	for zoom in [1.,1.85]:
		stage.set_view_zoom(zoom)
		for y in [0,625,858,1128]:
			var pos := Vector2(f.field.wall_x,y)
			stage.browse_world(pos,y==0)
			check(stage.visible_world_rect().has_point(pos),"wall in frame")
			check(stage.screen_to_world(stage.world_to_screen(pos)).distance_to(pos)<.002,"wall position")
			await _capture("wall-%d-%d"%[y,roundi(zoom*100)])
	if render:
		check(redraws[0]<=1,"no wall redraw on camera motion")


func _cost(joints := false) -> void:
	if not render:
		check(false,"window required")
		return
	var wall := joints or "wall" in OS.get_cmdline_user_args()
	for mode in (["empty","siege"] if joints else ["empty","dense","pan","bars","siege"]):
		var n := 0 if mode=="empty" else 32
		var f = _world(n) if wall else Fixture.new(n)
		if mode=="siege":
			for u in f.d.units:
				u.x -= 548
		stage.set_hp_bar_mode("always" if mode in ["bars","siege"] else "smart")
		stage.bind(f)
		stage.focus_world(Vector2(200 if joints or mode=="siege" else 815,656))
		var frames := []
		var calls := []
		var cpu := []
		var before := Time.get_ticks_usec()
		for i in 140:
			var start := Time.get_ticks_usec()
			if i%3==0:
				f.d.tick += 1
				for u in f.d.units:
					u.x += -1.5 if u.enemy else 1.5
				if mode=="siege":
					for u in f.d.units:
						u.hp = u.initial_max_hp-1
						if not u.enemy:
							continue
						f.events.append({"type":"gate_hit","uid":u.uid,"pos":Vector2(80,u.y),"from":Vector2(u.x,u.y),"tick":f.d.tick})
					stage.consume_events(f.events)
					f.events.clear()
			if mode=="pan":
				stage.pan_view(Vector2(2,1))
			stage.tick_visual(C.STEP/3.,false)
			var elapsed := Time.get_ticks_usec()-start
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if i>=20:
				frames.append((now-before)*.001)
				cpu.append(elapsed*.001)
				calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			before = now
		frames.sort()
		cpu.sort()
		calls.sort()
		print("WORLD_COST ",width," ",mode," wall=",wall," p50=",frames[59]," p90=",frames[107],
			" cpu90=",cpu[107]," calls=",calls[59]," tex_mb=",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.)
