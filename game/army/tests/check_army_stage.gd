extends SceneTree
## Windows graphical regression. Fixtures isolate several states that cannot coexist
## in the two-card starting inventory. Wave-end and event streams use Battle.step().
const Stage = preload("res://army/view/army_stage.gd")
const Actors = preload("res://army/view/army_actors.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const C = preload("res://army/data/config.gd")
const U = preload("res://army/data/units.gd")
var viewport := SubViewport.new()
var stage := Stage.new()
var failures := 0
var checks := 0
var folder := ProjectSettings.globalize_path("res://../build/verify-army-stage")


class RenderLog extends Logger:
	var problems := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		problems += 1


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _fixture() -> Battle:
	var b := Battle.new()
	b.d.tick = 200
	for slot in b.d.city.barracks:
		slot.next_tick = C.WINDOW
	for row in b.d.wave.plan:
		if row.due_tick < b.d.tick+50:
			row.actual_tick = row.due_tick
	return b


func _place(b: Battle, kind: String, lane: int, x: float, file: float, graft := "") -> Dictionary:
	var enemy := kind not in ["skeleton","spider","bone_thrall"]
	var card := U.stats(kind)
	if not enemy and kind != "bone_thrall":
		var source := U.card(str(b.d.uid),kind)
		if graft != "":
			source.grafts[graft] = "fixture"
		card = U.resolve_card(source)
	b._batch(card,lane,x,"enemy" if enemy else "auto",1)
	var u: Dictionary = b.d.units.back()
	u.y = C.LANE_Y[lane]+file
	return u


func _frame() -> Image:
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _save(tag: String, frame: Image) -> void:
	check(frame.get_size() == viewport.size,"exact render size")
	check(frame.get_pixel(3,330).v > 0.03 and frame.get_pixel(viewport.size.x-4,330).v > 0.03,"full bleed")
	var path := folder.path_join("%s-%dx%d.png" % [tag,viewport.size.x,viewport.size.y])
	check(frame.save_png(path) == OK,path)
	print("PNG ",path)


func _mid() -> void:
	var b := _fixture()
	_place(b,"skeleton",0,178,8)
	_place(b,"spider",0,255,-6)
	var worn := _place(b,"skeleton",0,342,9,"web_silk")
	worn.stable_ticks_left = 0
	worn.age = worn.stable_ticks+8*C.TICK_HZ
	worn.current_max_hp = 76
	worn.hp = 42
	_place(b,"spider",0,409,-5,"bone_marrow")
	_place(b,"skeleton",0,482,5,"web_silk")
	_place(b,"armored",0,512,5)
	_place(b,"bone_guard",0,575,-9)
	_place(b,"archer",0,648,6)
	_place(b,"wolf",0,720,-7)
	_place(b,"spider",1,203,8,"bone_marrow")
	_place(b,"skeleton",1,275,-7)
	_place(b,"bone_thrall",1,313,8)
	_place(b,"spider",1,362,8)
	_place(b,"skeleton",1,422,-10,"web_silk")
	_place(b,"skeleton",1,491,7).hp = 1
	_place(b,"wolf",1,519,7)
	_place(b,"wolf",1,590,-9)
	_place(b,"archer",1,673,6)
	_place(b,"bone_guard",1,738,-9)
	stage.bind(b)
	var events := b.step()
	check(events.any(func(e): return e.type == "web_root"),"real web")
	check(events.any(func(e): return e.type == "split_spawn"),"real split")
	stage.consume_events(events)
	var hash_before := b.state_hash()
	stage.set_overlay({"selected_lane":0})
	stage.tick_visual(0.13,false)
	var clash := await _frame()
	_save("mid-clash",clash)
	stage.tick_visual(1.8,true)
	var frozen := await _frame()
	check(frozen.get_data() == clash.get_data(),"pause freezes every pixel")
	stage.set_overlay({"hold_flag_mode":true,"hover_world":Vector2(230,455),"selected_lane":1})
	stage.tick_visual(0.5,true)
	var hover := await _frame()
	check(hover.get_data() != clash.get_data(),"paused hover responsive")
	stage.set_overlay({"selected_lane":0,"hide_text":true})
	var gray := await _frame()
	gray.convert(Image.FORMAT_L8)
	_save("gray-no-text",gray)
	stage.tick_visual(0.1,false)
	var resumed := await _frame()
	resumed.convert(Image.FORMAT_L8)
	check(resumed.get_data() != gray.get_data(),"animation resumes")
	check(b.state_hash() == hash_before,"read only")


func _zones() -> void:
	var b := _fixture()
	_place(b,"skeleton",0,686,2,"web_silk")
	_place(b,"spider",1,475,1,"bone_marrow")
	_place(b,"wolf",1,608,1)
	b._update_lines()
	check(b.issue_summon("p2",0,628).ok and b.issue_summon("s1",1,289).ok,"channel setup")
	for i in 17:
		b.step()
	stage.bind(b)
	stage.set_overlay({"summon_card_id":"s1","selected_lane":0,"hover_world":Vector2(395,245)})
	stage.tick_visual(0.67,false)
	_save("summon-zones",await _frame())


func _instant_paused() -> void:
	var b := _fixture()
	var log_capture := RenderLog.new()
	OS.add_logger(log_capture)
	b.paused = true
	stage.bind(b)
	stage.set_overlay({})
	var before := await _frame()
	var order := b.issue_summon("s1",0,199)
	check(order.ok and order.channel_ticks == 0,"instant summon while paused")
	stage.tick_visual(0.5,true)
	var full := await _frame()
	var center := Vector2i(stage.world_to_screen(Vector2(199,C.LANE_Y[0])))
	for offset in [Vector2i(-12,0),Vector2i(12,0),Vector2i(0,-7),Vector2i(0,7)]:
		var p: Vector2i = center+offset
		check(full.get_pixelv(p).b > before.get_pixelv(p).b+0.25,"full seal quadrant")
	check(b.step().is_empty() and b.d.orders.back().status == "pending","paused order retained")
	stage.tick_visual(1.0,true)
	var frozen := await _frame()
	OS.remove_logger(log_capture)
	check(log_capture.problems == 0,"no paused instant summon render errors")
	check(full.get_data() == frozen.get_data(),"full seal frozen")
	_save("instant-paused",full)
	b.paused = false
	var events := b.step()
	stage.consume_events(events)
	check(events.any(func(e): return e.type == "summon_land"),"instant order lands on resume")


func _paint_cards(canvas: Control) -> void:
	var examples := [["skeleton",[]],["skeleton",["bone_marrow","web_silk"]],["bone_thrall",[]],
		["spider",["web_silk"]],["spider",["web_silk","bone_marrow"]],["enemy_wolf",[]],
		["enemy_bone",[]],["enemy_armor",[]],["enemy_archer",[]]]
	canvas.draw_rect(Rect2(0,0,720,720),Color("0a1423"))
	for i in examples.size():
		var cell := Rect2(i%3*240,floori(i/3.0)*240,240,240)
		canvas.draw_rect(cell.grow(-4),Color("344153"))
		Actors.draw_portrait(canvas,examples[i][0],examples[i][1],cell.grow(-14))


func _portraits() -> void:
	stage.hide()
	viewport.size = Vector2i(720,720)
	var cards := Control.new()
	viewport.add_child(cards)
	cards.draw.connect(_paint_cards.bind(cards))
	var sheet := await _frame()
	check(sheet.save_png(folder.path_join("portraits.png")) == OK,"portrait grid")
	for row in [0,240]:
		var plain := sheet.get_region(Rect2i(0,row,240,240))
		var sewn := sheet.get_region(Rect2i(240,row,240,240))
		check(plain.get_data() != sewn.get_data(),"grafts visible on cards")
	cards.queue_free()
	stage.show()


func _transfer() -> void:
	var b := _fixture()
	_place(b,"spider",0,653,-7,"bone_marrow")
	_place(b,"skeleton",0,328,1)
	_place(b,"skeleton",0,490,-9,"web_silk")
	_place(b,"spider",0,539,9)
	_place(b,"skeleton",1,277,9)
	_place(b,"spider",1,368,5,"bone_marrow")
	_place(b,"armored",1,655,1)
	_place(b,"wolf",1,729,-9)
	b._update_lines()
	b.set_lane_hold_x(1,332)
	b.set_lane_command(1,Battle.HOLD)
	stage.bind(b)
	var preview := b.preview_transfer(0,"half")
	stage.set_overlay({"transfer_preview":preview})
	_save("transfer-preview",await _frame())
	check(b.issue_transfer(0,"half").count == 2,"real transfer")
	stage.set_overlay({"selected_lane":1})
	for i in 47:
		stage.consume_events(b.step())
		stage.tick_visual(C.STEP,false)
	check(b.d.lanes[0].delay_ticks == 47 and b.d.lanes[0].post_hp > 0,"suppression")
	_save("transfer-suppress",await _frame())
	for i in 20:
		stage.consume_events(b.step())
		stage.tick_visual(C.STEP,false)
	check(b.d.lanes[0].post_hp == 0,"guard defeated after suppression")
	_save("guard-down",await _frame())


func _exits() -> void:
	var b := _fixture()
	_place(b,"skeleton",0,565,3)
	_place(b,"spider",1,530,-6)
	var fading := _place(b,"bone_thrall",0,300,2)
	fading.age = fading.stable_ticks+4*C.TICK_HZ-1
	fading.stable_ticks_left = 0
	fading.current_max_hp = 9
	fading.hp = 9
	b._update_lines()
	check(b.issue_summon("p2",0,499).ok,"reserve before control loss")
	check(b.issue_summon("s1",1,172).ok,"instant drop")
	_place(b,"wolf",0,420,2)
	b.set_lane_command(1,Battle.RETREAT)
	stage.bind(b)
	stage.set_overlay({"selected_lane":1})
	var events := b.step()
	stage.consume_events(events)
	for kind in ["cancel","land","mist"]:
		check(stage._fx.pool.any(func(f): return f.get("type") == kind),kind)
	stage.tick_visual(0.29,false)
	_save("cancel-land-fade",await _frame())


func _recycle() -> void:
	var b := Battle.new()
	stage.bind(b)
	stage.set_overlay({})
	var saw_damage := false
	for i in C.WINDOW:
		stage.consume_events(b.step())
		stage.tick_visual(C.STEP,false)
		if not saw_damage and b.d.camp_hp > 0 and b.d.camp_hp < C.CAMP_HP*0.25:
			saw_damage = true
			var damage := await _frame()
			_save("camp-damage",damage)
			stage.tick_visual(1.5,true)
			var paused := await _frame()
			check(paused.get_data() == damage.get_data(),"damage smoke freezes")
		if i == 242:
			var live := await _frame()
			_save("live-battle",live)
			var fresh := 0
			for u in stage._state.units:
				if not u.enemy and u.x < C.GATE_X+10:
					fresh += 1
					var exit_point := stage.world_to_screen(Vector2(C.GATE_X,C.LANE_Y[u.lane]))
					check(stage.world_to_screen(u.display_pos).x >= exit_point.x-6,"feet outside gate")
			check(fresh == 3,"both live spawn lanes")
			stage.set_overlay({"show_world_bars":false})
			var hidden := await _frame()
			for x in [0,viewport.size.x-220]:
				var area := Rect2i(x,100,220,50)
				check(live.get_region(area).get_data() != hidden.get_region(area).get_data(),"hide fort bar")
			var road := Rect2i(0,150,viewport.size.x,370)
			check(live.get_region(road).get_data() == hidden.get_region(road).get_data(),"preserve tactical bars")
			stage.set_overlay({"show_world_bars":true})
			var shown := await _frame()
			check(live.get_data() == shown.get_data(),"bars shown by default")
		if b.d.result != "":
			break
	check(saw_damage,"critical health before breach")
	check(b.d.result == Battle.VICTORY_BREACH,"unmodified two-slot breach")
	var active := stage._fx.pool.filter(func(f): return f.end > stage._fx.clock and f.type == "return")
	check(active.size() > 0 and active.size() == b.battle_summary().recycle.eligible,"one light per eligible survivor")
	stage.tick_visual(0.37,false)
	_save("recycle-win",await _frame())
	stage.tick_visual(2,false)
	check(stage._fx.pool.all(func(f): return f.end <= stage._fx.clock),"effects expired")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Run check_army_stage with a graphical rendering driver.")
		quit(1)
		return
	if OS.get_cmdline_user_args().size():
		folder = OS.get_cmdline_user_args()[0]
	var render_log := RenderLog.new()
	OS.add_logger(render_log)
	DirAccess.make_dir_recursive_absolute(folder)
	viewport.disable_3d = true
	root.add_child(viewport)
	viewport.add_child(stage)
	await _portraits()
	check(not stage._font.allow_system_fallback,"bundled font only")
	for code in "封锁中即时× +0123456789.s".to_utf32_buffer().to_int32_array():
		check(stage._font.has_char(code),"stage glyph U+%04X" % code)
	for width in [1280,1600]:
		viewport.size = Vector2i(width,720)
		stage.set_viewport_size(viewport.size)
		for lane in 2:
			for x in [0,80,95,450,550,800,920,1000]:
				var p := Vector2(x,C.LANE_Y[lane])
				var s := stage.world_to_screen(p)
				check(p.distance_to(stage.screen_to_world(s)) < 0.001,"round-trip")
				check(stage.pick_lane(s) == lane,"lane")
		for p in [Vector2(-1,245),Vector2(500,350),Vector2(1001,455),Vector2(500,50),Vector2(500,650)]:
			check(stage.pick_lane(stage.world_to_screen(p)) == -1,"outside")
		await _mid()
		await _zones()
		await _instant_paused()
		await _transfer()
		await _exits()
		await _recycle()
	OS.remove_logger(render_log)
	check(render_log.problems == 0,"no errors or warnings in any rendered scene")
	print("ARMY_STAGE checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
