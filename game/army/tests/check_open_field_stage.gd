extends SceneTree
## Component acceptance only. No campaign changes, save I/O or injected input.
## A real Battle creates the rigs and city. A deterministic adapter supplies
## the open-field positions and the simultaneous situations under scrutiny.
const Stage = preload("res://army/view/army_stage.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const U = preload("res://army/data/units.gd")
const C = preload("res://army/data/config.gd")
var stage := Stage.new()
var viewport := SubViewport.new()
var folder := "user://"
var render := DisplayServer.get_name()!="headless"
var checks := 0
var failures := 0


class Fixture:
	var events := []
	var d := {}
	var field := {"bounds":Rect2(0,0,2000,1250),"gate":Vector2(80,625),"camp":Vector2(1920,625),
		"gate_radius":230.,"obstacles":[Rect2(745,245,125,290),Rect2(1230,770,210,125),
		Rect2(1450,170,155,135),Rect2(1450,395,155,105)],
		"posts":[{"id":1,"pos":Vector2(985,940),"radius":140.,"owner":"ally","progress":.57,
			"claim":"enemy","contested":true,"active":false}],"teams":[]}

	func add(b, kind: String, p: Vector2, enemy := false, organ := "") -> Dictionary:
		var source := U.card(str(b.d.uid),kind)
		if organ!="":
			source.grafts[organ] = "fixture"
		var card := U.stats(kind) if enemy else U.resolve_card(source)
		b._batch(card,0,p.x,"enemy" if enemy else "auto",1)
		var u: Dictionary = b.d.units.back()
		u.y = p.y
		u.facing = Vector2.LEFT if enemy else Vector2.RIGHT
		return u

	func _init(n := -1):
		var b := Battle.new()
		b.d.tick = 200
		if n<0:
			add(b,"skeleton",Vector2(690,574),false,"web_silk")
			add(b,"iron_guard",Vector2(752,645))
			add(b,"wolf",Vector2(704,744))
			add(b,"archer",Vector2(563,591))
			add(b,"skeleton",Vector2(802,198))
			add(b,"armored",Vector2(896,600),true)
			add(b,"archer",Vector2(1072,561),true)
			add(b,"wolf",Vector2(1097,833),true)
			add(b,"spider",Vector2(926,993))
			add(b,"wolf",Vector2(1441,352))
			add(b,"bone_guard",Vector2(1580,361),true)
			add(b,"armored",Vector2(1883,622),true)
			add(b,"skeleton",Vector2(98,630))
			add(b,"skeleton",Vector2(185,586))
			add(b,"spider",Vector2(220,717))
			add(b,"boss_iron_colossus",Vector2(1046,692),true).slam_tick = 206
		else:
			for i in n:
				add(b,["skeleton","iron_guard","armored","bone_guard"][i%4],
					Vector2(590+i%8*59,605+floori(i/8.)*49),i%4>=2)
		d = b.ui_state()
		d.field = field
		d.city.field = field
		for slot in d.city.barracks:
			slot.next_tick = 0

	func ui_state() -> Dictionary:
		return d.duplicate(true)


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _shot(name: String) -> void:
	await process_frame
	if not render:
		return
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	check(image.get_size()==viewport.size,"viewport size")
	check(image.save_png(folder.path_join("%s-%d.png"%[name,viewport.size.x]))==OK,"save "+name)


func _sample(mode: String, count: int) -> void:
	var fixture := Fixture.new(count)
	stage.bind(fixture)
	stage.focus_world(Vector2(815,656))
	var times := []
	var draws := []
	var before := Time.get_ticks_usec()
	for i in 80:
		if i%3==0:
			fixture.d.tick += 1
			for u in fixture.d.units:
				u.x += -1.5 if u.enemy else 1.5
		if mode=="pan":
			stage.pan_view(Vector2(3,1))
		stage.tick_visual(1./60.,false)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i>=20:
			times.append((now-before)*.001)
			draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		before = now
	times.sort()
	draws.sort()
	print("STAGE_FIXTURE ",viewport.size," ",mode," n=",count," frame_ms p50=",times[29],
		" p90=",times[53]," max=",times.back()," calls=",draws[29])


func _run() -> void:
	if OS.get_cmdline_user_args():
		folder = OS.get_cmdline_user_args()[0]
	viewport.disable_3d = true
	root.add_child(viewport)
	viewport.add_child(stage)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for width in [1280,1600]:
		viewport.size = Vector2i(width,720)
		stage.set_viewport_size(viewport.size)
		if "squad" in OS.get_cmdline_user_args():
			await _squad()
			continue
		if "live" in OS.get_cmdline_user_args():
			await _live()
			continue
		var fixture := Fixture.new()
		var original := fixture.d.duplicate(true)
		stage.bind(fixture)
		stage.focus_gate()
		var f := fixture.field
		var overlay := {"field_selected":[1,2,3],"field_target":6,"field_mode":"move",
			"field_path":[Vector2(690,574),Vector2(898,562),Vector2(934,430)],"field_marker":Vector2(934,430)}
		stage.set_overlay(overlay)
		check(stage.visible_world_rect().size.x<1050,"partial view")
		check(stage.visible_world_rect().has_point(f.gate),"gate in view")
		check(not stage.visible_world_rect().has_point(f.camp),"camp offscreen")
		check(stage.unit_at_screen(stage.unit_feet(12)).is_empty(),"offscreen pick")
		await _shot("gate")
		if render:
			check(_lit(stage.unit_center(13),21)>30,"exterior skull clears gatehouse")
		stage.pan_view(Vector2(710,163))
		var pivot := Vector2(width*.38,398)
		var anchor := stage.screen_to_world(pivot)
		stage.set_view_zoom(1.59,pivot)
		check(stage.world_to_screen(anchor).distance_to(pivot)<.002,"pinch pivot")
		stage.reset_view_zoom()
		stage.focus_world(Vector2(835,597))
		var prior := stage.visible_world_rect()
		for i in 18:
			stage.tick_visual(1./60.,false)
		check(prior==stage.visible_world_rect(),"no auto-follow")
		for u in stage._state.units:
			var foot := stage.unit_feet(u.uid)
			check(stage.screen_to_world(foot).distance_to(Vector2(u.x,u.y))<.001,"feet")
			if Rect2(Vector2.ZERO,viewport.size).has_point(foot):
				check(stage.unit_at_screen(foot).get("id")==u.uid,"pick feet "+str(u.uid))
		check(stage._open.solids.size()==2 and stage._open._streams.size()==2,"obstacles")
		var order := -INF
		for u in stage._state.units:
			check(u.feet.y>=order,"depth")
			order = u.feet.y
		await _shot("wall")
		if render:
			check(stage._open.solids[0].obscures,"fade wall")
		stage.focus_world(Vector2(804,352))
		await _shot("occlusion")
		if render:
			check(_lit(stage.unit_center(5),28)>10,"rear unit visible through wall")
		stage.focus_world(Vector2(1120,920))
		await _shot("post")
		stage.focus_world(Vector2(1510,342))
		await _shot("bridge")
		stage.focus_world(f.camp)
		await _shot("camp")
		stage.pan_view(Vector2(-6000,-180))
		check(stage.in_city() and stage.city_camera_ratio()==1.,"return city")
		check(stage._overlay.field_selected==[1,2,3],"selection")
		for key in ["hall","workshop","barrack_0","barrack_1"]:
			var r := stage.city_slot_screen_rect(key)
			check(not stage.pick_city_slot(r.get_center()).is_empty(),"city slot")
		await _shot("city")
		fixture.field.teams = [{"id":7},{"id":11}]
		fixture.d.supply = {"marches":[],"assembly":[]}
		for slot in 2:
			var b: Dictionary = fixture.d.city.barracks[slot]
			fixture.d.supply.assembly.append({"team":fixture.field.teams[slot].id,
				"card_id":b.card_id,"count":3 if slot==0 else 1,"instance_id":b.instance_id})
		stage.sync_state()
		var queue := Stage.Citadel.rally(stage._state,stage._city_projection(),0.)
		check(queue.size()==4 and queue[0].feet!=queue[1].feet,"actual staging rows")
		check(stage._state.units.size()==original.units.size(),"no extra combatant")
		await _shot("assembly")
		fixture.field.teams = []
		fixture.d.erase("supply")
		stage.sync_state()
		for z in [.72,1.,1.85]:
			stage.set_view_zoom(z)
			stage.set_camera_x(stage.min_camera_x())
			stage.focus_world(f.gate)
			check(not stage.in_city() and stage.visible_world_rect().has_point(f.gate),"focus gate")
			for at in [Vector2.ZERO,f.camp,Vector2(1833,1144)]:
				stage.focus_world(at)
				for p in [Vector2.ZERO,Vector2(1435,320),Vector2(2000,1250)]:
					check(stage.screen_to_world(stage.world_to_screen(p)).distance_to(p)<.002,"roundtrip")
		stage.set_view_zoom(.72)
		stage.focus_world(Vector2(80,14))
		check(stage.visible_world_rect().has_point(Vector2(80,14)),"NW corner accessible")
		await _shot("edge")
		stage.focus_world(Vector2(80,1235))
		check(stage.visible_world_rect().has_point(Vector2(80,1235)),"SW corner accessible")
		stage.set_view_zoom(1.)
		check(original==fixture.d,"unchanged snapshot")
		stage.bind(Battle.new())
		check(stage.field_layout().is_empty() and not stage._open.visible,"legacy restored")
		if render and not "quick" in OS.get_cmdline_user_args():
			await _sample("empty",0)
			await _sample("dense",32)
			await _sample("pan",32)
	print("OPEN_FIELD_STAGE checks=",checks," failures=",failures," render=",render)
	quit(int(failures>0))

func _lit(at: Vector2, span: int) -> int:
	var frame := viewport.get_texture().get_image()
	var count := 0
	for x in range(int(at.x)-span,int(at.x)+span):
		for y in range(int(at.y)-span-10,int(at.y)+span-10):
			var pixel := frame.get_pixel(x,y)
			if pixel.r>.64 and pixel.g>.54 and pixel.b>.43:
				count += 1
	return count


# Run separately after merging core. No simulated state mutations here.
func _live() -> void:
	var config: Script = C
	if not config.get_script_constant_map().has("FIELD_RULES"):
		check(false,"live requires rule 14")
		return
	var campaign = Campaign.start_chapter("fog_valley",1214,"default","warden",true,"normal",14)
	stage.set_preview_state({"city":campaign.d.city,"wave_spec":campaign.d.wave})
	check(stage.field_layout().obstacles.size()==4,"real preview")
	stage.set_camera_x(stage.min_camera_x())
	await _shot("live-prep")
	check(campaign.start_battle(),"real campaign")
	var battle = campaign.battle
	stage.bind(battle)
	var sent := false
	var handoff := 0
	var moving := 0
	var reversed := 0
	for k in 335:
		var events: Array = battle.step()
		var before: String = battle.state_hash()
		stage.consume_events(events)
		handoff += int(not stage._exiting.is_empty())
		for frame in 3:
			stage.tick_visual(C.STEP/3,false)
		check(battle.state_hash()==before,"read only tick "+str(k))
		if k==21:
			await _shot("live-street")
		if k==38:
			stage.set_camera_x(-375)
		if k==40:
			await _shot("live-threshold")
		if k==46:
			await _shot("live-exit")
		if k==50:
			stage.focus_gate()
		if k==67:
			await _shot("live-run")
		var ids := []
		for u in stage._state.units:
			if u.enemy:
				continue
			if u.pose.move_weight>.45:
				moving += 1
			if u.pose.facing<0:
				reversed += 1
			ids.append(u.uid)
		if ids and k in [70,130,149]:
			var end := Vector2(172,803) if k==130 else Vector2(985,940)
			var q: Dictionary = battle.field_issue({"op":"move","pos":end,"ids":ids})
			check(q.ok,"field move")
			sent = true
			stage.set_overlay({"field_selected":ids,"field_marker":end,"field_path":q.path})
		if k==137:
			await _shot("live-turn")
		if k==211:
			stage.focus_world(Vector2(985,940))
			stage.set_overlay({"field_selected":ids})
		if k==282:
			await _shot("live-shrine")
		if k==305:
			await _shot("live-control")
		if k==315:
			stage.tick_visual(0.,true)
			await _shot("live-pause")
			stage.tick_visual(0.,false)
	check(sent and handoff>0 and moving>0 and reversed>0,"real handoff, gait and turn")
	print("LIVE_RULE14 width=",viewport.size.x," tick=",battle.d.tick," handoff_ticks=",handoff,
		" moving_unit_ticks=",moving," reverse_unit_ticks=",reversed," hash=",battle.state_hash())


# Optional integration check for the squad branch. Use only formal orders.
func _squad() -> void:
	var run = Campaign.start_chapter("fog_valley",1214,"default","warden",true,"normal",14)
	if not run.has_method("field_issue"):
		check(false,"squad requires squad rules")
		return
	for slot in run.d.city.barracks.size():
		check(run.field_issue({"op":"stance","slot":slot,"behavior":"attack"}).ok,"order attack")
	check(run.start_battle(),"first deployment")
	var b = run.battle
	for tick in 3000:
		if b.d.result!="":
			break
		if tick==C.COURTYARD_TICKS+1:
			var ids := []
			for u in b.d.units:
				if not u.enemy:
					ids.append(u.uid)
			if not run.field_issue({"op":"team_save","ids":ids}).ok:
				check(false,"team save")
				return
		b.step()
	if not run.commit_battle_result() or not run.finish_reward(true):
		check(false,"first wave settlement")
		return
	var targets: Dictionary = run.d.city.field.teams[0].targets.duplicate()
	targets[run.d.city.barracks[0].card_id] += 4
	check(run.field_issue({"op":"team_plan","team":1,"targets":targets}).ok,"plan seven")
	check(run.start_battle(),"second deployment")
	b = run.battle
	stage.bind(b)
	stage.set_camera_x(-790)
	for k in C.COURTYARD_TICKS+2:
		stage.consume_events(b.step())
		stage.tick_visual(C.STEP,false)
		if k==24:
			await _shot("squad-street")
	var waiting := Stage.Citadel.rally(stage._state,stage._city_projection(),0.)
	check(waiting.size()==3,"3/7 waiting")
	await _shot("squad-waiting")
	var issued: Dictionary = run.field_issue({"op":"team_depart","team":1})
	check(issued.ok,"early departure")
	stage.sync_state()
	check(stage._exiting.size()==3,"three real exits")
	for index in mini(3,waiting.size()):
		var u: Dictionary = stage._by_id[stage._exiting.keys()[index]]
		check(u.feet.distance_to(waiting[index].feet)<.01,"inherit assembly feet")
	for k in 25:
		stage.consume_events(b.step())
		stage.tick_visual(C.STEP,false)
		if k in [4,9,23]:
			await _shot("squad-release-%d"%k)
	check(stage._exiting.is_empty(),"gate cleared")
	print("SQUAD width=",viewport.size.x," wave=",run.d.wave_index," arrived=",waiting.size(),
		" issued=",issued.ok," hash=",b.state_hash())
