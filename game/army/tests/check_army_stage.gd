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
var folder := ProjectSettings.globalize_path("res://../build/verify-v10-art")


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
	var enemy := kind in U.ENEMIES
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
	_save("mid-gray",gray)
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



const Waves = preload("res://army/data/waves.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const GRAFTS := [
	["web_silk","bat_wing","venom_sac"],
	["iron_plate","thorn_shell","giant_heart","leech_fang"],
	["bone_marrow","keen_eye"],
	["bat_wing","thorn_shell","giant_heart","wolf_fang","venom_sac"],
	["iron_plate","web_silk","keen_eye","venom_sac","leech_fang"]]


func _board(c: Control, organs: bool) -> void:
	c.draw_rect(Rect2(0,0,1600,720),Color("080e1c"))
	for row in 2:
		var count := (10 if row == 0 else 5) if organs else (8 if row == 0 else 7)
		var w := 1560.0/count
		var accent := Color("73b4bd" if row == 0 or organs else "d86755")
		for i in count:
			if not organs and row == 1:
				w = 196
			var width := 384.0 if not organs and row == 1 and i == 6 else w
			var cell := Rect2(20+w*i,25+row*345,width,325).grow(-4)
			var mid := cell.get_center()
			c.draw_rect(cell,Color("161e30"))
			c.draw_rect(cell.grow(-4),Color("42435a"),false,1)
			c.draw_texture_rect(Stage.LIGHT,Rect2(mid-Vector2(width/2,134),Vector2(width,268)),false,Color(accent,0.24))
			c.draw_line(mid-Vector2(22,158),mid+Vector2(22,-158),accent,2)
			if organs and row == 0:
				Actors.draw_organ_icon(c,Actors.PARTS[i],cell.grow(-5))
				continue
			if organs:
				Actors.draw_portrait(c,["skeleton","brute","wolf","spider","bat"][i],GRAFTS[i],cell.grow(-12))
			elif row == 0:
				var kind: String = (U.CLASSIC+["bone_thrall"])[i]
				Actors.draw_portrait(c,kind,[],cell.grow(-54 if kind == "bone_thrall" else -10))
			else:
				var kind: String = ["bone_guard","armored","archer","wolf","enemy_spider","enemy_brute","boss_monarch"][i]
				Actors.draw_portrait(c,kind,[],cell.grow(-8),kind in ["wolf","archer"])


const FUSION_CELL := Vector2i(122,80)
const FUSION_RECT := Rect2i(11,5,100,70)


func _paint_fusions(c: Control, count: int) -> void:
	c.draw_rect(Rect2(0,0,1600,720),Color.BLACK)
	for row in U.PLAYABLE.size():
		for col in Actors.PARTS.size():
			var ids := []
			for j in count:
				var offset := j+1 if count == 12 else j
				ids.append(Actors.PARTS[(col+offset*3)%Actors.PARTS.size()])
			var box := FUSION_RECT
			box.position += FUSION_CELL*Vector2i(col,row)
			Actors.draw_portrait(c,U.PLAYABLE[row],ids,box)


func _check_fusions() -> void:
	var c := Control.new()
	viewport.add_child(c)
	var reference := {}
	# Compare each graft both by itself and by removing it from a full build.
	# Use identical screen positions to exclude subpixel sampling differences.
	for count in [0,1,5,13,12]:
		var draw := _paint_fusions.bind(c,count)
		c.draw.connect(draw,CONNECT_ONE_SHOT)
		c.queue_redraw()
		var frame := await _frame()
		if count > 0:
			check(frame.save_png(folder.path_join("v09-mounts-%d.png" % count)) == OK,"graft matrix")
		var blank := Image.create_empty(FUSION_CELL.x,FUSION_CELL.y,false,frame.get_format())
		blank.fill(Color.BLACK)
		for row in U.PLAYABLE.size():
			var kind: String = U.PLAYABLE[row]
			for col in Actors.PARTS.size():
				var cell := frame.get_region(Rect2i(FUSION_CELL*Vector2i(col,row),FUSION_CELL))
				var visible := cell.get_region(FUSION_RECT).get_data()
				cell.fill_rect(FUSION_RECT,Color.BLACK)
				check(cell.get_data() == blank.get_data() and visible != blank.get_region(FUSION_RECT).get_data(),
					"grafts inside portrait %s %d %d" % [kind,col,count])
				if count in [0,13]:
					reference[Vector2i(col,row)] = visible
				if count in [1,12]:
					check((reference[Vector2i(col,row)] == visible) == (U.DEFS[kind].native == Actors.PARTS[col]),
						"visible graft %s %s count %d" % [kind,Actors.PARTS[col],count])
	c.queue_free()


func _raw_png(path: String) -> Image:
	var img := Image.new()
	check(img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK,path)
	return img


func _atlas_edges() -> void:
	var image := Actors.POSES.get_image()
	var cell := Vector2i(Actors.CELL*Actors.RES)
	var min_edge := cell.y
	for row in Actors.ROWS.size():
		if row == Actors.SPLIT:
			image = Actors.POSES_EXT.get_image()
		for frame in 14:
			var bounds := image.get_region(Rect2i(cell*Vector2i(frame,row%Actors.SPLIT),cell)).get_used_rect()
			var edge := mini(mini(bounds.position.x,bounds.position.y),mini(cell.x-bounds.end.x,cell.y-bounds.end.y))
			if row >= Actors.SPLIT:
				min_edge = mini(min_edge,edge)
			if frame == 4:
				var key: String = Actors.ROWS[row]
				var inset := Rect2(Vector2(bounds.position)/Actors.RES-Actors.pivot(key),
					Vector2(bounds.size)/Actors.RES)
				check(Actors._bounds(key).grow(3).encloses(inset),"whole neutral pose "+key)
			check(bounds.has_area() and edge >= (2 if row >= Actors.SPLIT else 1),
				"clear frame border %s %d %s" % [Actors.ROWS[row],frame,bounds])
	print("POSES_EXT min gutter=",min_edge)
	check(Actors.ROWS.slice(15) == ["necromancer","wraith","enemy_mage","enemy_wraith"]+U.STAGE_BOSSES,
		"chapter pose order")
	for id in U.ENEMIES:
		check(Actors._row(id,true) in Actors.ROWS,"enemy "+id)
	check(Actors.ORGANS.get_size() == Vector2(Actors.PARTS.size(),2)*Actors.TILE,"organ atlas")
	check(Actors.POSES.get_size() == Vector2(cell)*Vector2(14,15),"15 base rows")
	check(Actors.POSES_EXT.get_size() == Vector2(cell)*Vector2(14,8) and image.has_mipmaps(),"8 extension rows")
	check(Citadel.SHEET.get_size() == Vector2(2688,3600),"building grid 4 by 6")
	var buildings := Citadel.SHEET.get_image()
	var size := Vector2i(Citadel.CELL)*3
	for i in 3:
		var tile := buildings.get_region(Rect2i(Vector2i(i,5)*size,size))
		var used := tile.get_used_rect()
		check(used.has_area() and Rect2i(Vector2i.ZERO,size).grow(-2).encloses(used),"furnace gutter")
	for file in DirAccess.get_files_at("res://army/art"):
		if file.ends_with(".png"):
			var png := _raw_png("res://army/art/"+file)
			print("ATLAS ",file," ",png.get_size())
			check(not png.is_empty() and maxi(png.get_width(),png.get_height()) <= 4096,file+" texture limit")
	# Optional reference directory extracted with git archive f4617cb game/army/art.
	for row in [["poses","poses",0,3240],["poses","poses_ext",3240,864],["buildings","buildings",0,3000]]:
		var path := folder.path_join("base/game/army/art/%s.png" % row[0])
		if not FileAccess.file_exists(path):
			continue
		var before := _raw_png(path)
		var after := _raw_png("res://army/art/%s.png" % row[1])
		var region := Rect2i(0,row[2],before.get_width(),row[3])
		var identical := before.get_region(region).get_data() == after.get_region(Rect2i(Vector2i.ZERO,region.size)).get_data()
		check(identical,"legacy RGBA "+row[1])
		print("LEGACY ",row[1]," ",region," identical=",identical)
	check(Actors.INSIGNIA.get_size() == Vector2(9,1)*Actors.TILE,"relic and crest atlas")
	for tex in [Actors.INSIGNIA,Actors.ORGANS]:
		var pixels: Image = tex.get_image()
		for i in range(0 if tex == Actors.INSIGNIA else 10,roundi(tex.get_width()/float(Actors.TILE))):
			for j in (1 if tex == Actors.INSIGNIA else 2):
				var tile := Vector2i.ONE*Actors.TILE
				var used := pixels.get_region(Rect2i(tile*Vector2i(i,j),tile)).get_used_rect()
				check(used.has_area() and Rect2i(Vector2i.ZERO,tile).grow(-1).encloses(used),"new badge gutter")


func _gate_stack() -> void:
	var b := _fixture()
	stage.set_overlay({"hide_text":true})
	for i in 8:
		_place(b,"skeleton",1,C.GATE_X,0,"web_silk")
	var before := b.state_hash()
	stage.bind(b)
	stage.sync_state()
	var bars := []
	var feet := []
	for u in stage._state.units:
		var box := Rect2(u.bar,Vector2(42,10))
		check(not bars.any(func(other): return box.intersects(other)),"separate gate bars")
		check(not u.feet in feet,"separate gate shadows")
		bars.append(box)
		feet.append(u.feet)
	check(before == b.state_hash(),"formation does not move simulation units")
	_save("gate-stack",await _frame())


func _boards() -> void:
	stage.hide()
	viewport.size = Vector2i(1600,720)
	for organs in [false,true]:
		var cards := Control.new()
		viewport.add_child(cards)
		cards.draw.connect(_board.bind(cards,organs))
		var sheet := await _frame()
		var path := folder.path_join("portraits-organs.png" if organs else "portraits-units.png")
		check(sheet.save_png(path) == OK,"atlas review")
		cards.queue_free()
	await _check_fusions()
	for kind in U.PLAYABLE:
		check(Actors._mounts(kind,[U.DEFS[kind].native]).is_empty(),"native in base "+kind)
		check(Actors._mounts(kind,Actors.PARTS).size() == 12,"all grafts "+kind)
	for kind in ["enemy_mage","enemy_wraith"]:
		check(Actors._mounts(kind,U.stats(kind).organs).is_empty(),"hostile native in base "+kind)
	for kind in ["wolf","archer"]:
		check(Actors._row(kind,true) != Actors._row(kind,false),"faction "+kind)
	stage.show()


# The review sheets use the same public calls as the codex and forge.
func _niche(c: Control, box: Rect2, tint: Color) -> void:
	var p := box.get_center()
	var w := box.size.x*0.5-5
	var h := box.size.y*0.5-6
	c.draw_set_transform(p)
	var edge := PackedVector2Array([Vector2(-w,h-9),Vector2(-w,24-h),Vector2(-w*0.65,10-h),
		Vector2(0,-h),Vector2(w*0.65,10-h),Vector2(w,24-h),Vector2(w,h-9),Vector2(0,h)])
	c.draw_colored_polygon(edge,Color("151f31"))
	edge.append(edge[0])
	c.draw_polyline(edge,Color(tint,0.38),1.4,true)
	c.draw_texture_rect(Stage.LIGHT,Rect2(-w,-h,w*2,h*2),false,Color(tint,0.22))
	c.draw_line(Vector2(-w*0.45,h-12),Vector2(w*0.45,h-12),tint,1.5)
	c.draw_set_transform(Vector2.ZERO)


func _review(c: Control, badges: bool) -> void:
	c.draw_rect(Rect2(0,0,1600,720),Color("080e1b"))
	var gold := Color("e9b573")
	var sea := Color("69dec7")
	var red := Color("e65d5c")
	if not badges:
		for row in 2:
			var kinds := U.PLAYABLE+["bone_thrall"] if row == 0 else [
				"bone_guard","enemy_spider","wolf","armored","archer","enemy_brute",
				"enemy_mage","enemy_wraith","boss_monarch"]
			for i in kinds.size():
				var box := Rect2(10+158*i,10+350*row,316 if row == 1 and i == 8 else 158,350)
				var id: String = kinds[i]
				_niche(c,box,sea if row == 0 else red)
				Actors.draw_portrait(c,id,[],box.grow(-40 if id == "bone_thrall" else -9),
					row == 1 and id in ["wolf","archer"])
		return
	for i in Actors.PARTS.size():
		Actors.draw_organ_icon(c,Actors.PARTS[i],Rect2(24+120*i,17,112,112))
	for y in [145,337]:
		c.draw_line(Vector2(28,y),Vector2(1572,y),Color(gold,0.52),1.3)
		c.draw_colored_polygon([Vector2(791,y),Vector2(800,y-6),Vector2(809,y),Vector2(800,y+6)],gold)
	for i in Actors.RELICS.size():
		Actors.draw_relic_icon(c,Actors.RELICS[i],Rect2(23+166*i,163,156,156))
	c.draw_line(Vector2(1012,177),Vector2(1012,305),Color(gold,0.52),1.3)
	for i in Actors.LORDS.size():
		Actors.draw_lord_crest(c,Actors.LORDS[i],Rect2(1034+186*i,153,176,176))
	var combos := [["necromancer",["frost_touch","volatile_core"]],
		["wraith",["soul_siphon","bat_wing"]],["iron_guard",["soul_siphon","frost_touch"]],
		["wolf",["volatile_core","thorn_shell"]],["spider",["soul_siphon","frost_touch","volatile_core"]]]
	for i in combos.size():
		var box := Rect2(10+316*i,346,316,369)
		_niche(c,box,gold)
		Actors.draw_portrait(c,combos[i][0],combos[i][1],box.grow(-21))


func _reviews() -> void:
	stage.hide()
	for badges in [false,true]:
		var card := Control.new()
		card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		viewport.add_child(card)
		card.draw.connect(_review.bind(card,badges))
		var frame := await _frame()
		var name := "v09-organs-relics-lords" if badges else "v09-portraits-all"
		check(frame.save_png(folder.path_join(name+".png")) == OK,"review "+name)
		card.queue_free()
	stage.show()



func _waves() -> void:
	for number in [4,5]:
		var b := Battle.new(Forge.initial_state(),Waves.fog_wave(number))
		stage.bind_battle(b)
		stage.set_overlay({})
		var warning_frames := 0
		for i in 500:
			var events := b.step()
			stage.consume_events(events)
			stage.tick_visual(C.STEP,false)
			if number == 4 and i == 414:
				check(b.d.wave.wave_type == "timed_siege","fortress")
				_save("w4-fortress",await _frame())
				await _measure("siege")
				break
			if number == 5:
				if not stage._fx.warnings.is_empty():
					warning_frames += 1
				if i == 334:
					_save("w5-arrival",await _frame())
				if i == 434:
					check(warning_frames == 35,"second warning")
					for event in stage._fx.warnings.values():
						var origin := Vector2(event.x,event.y)
						for u in stage._state.units:
							if not u.enemy and Vector2(u.x,u.y).distance_to(origin) <= event.radius:
								check(origin.distance_to(u.display_pos) <= event.radius,"feet inside warning")
					var frame := await _frame()
					_save("w5-boss",frame)
					await _measure("boss")
					stage.tick_visual(0.8,true)
					var frozen := await _frame()
					check(frame.get_data() == frozen.get_data(),"boss warning paused")
					stage.bind_battle(b)
					check(not stage._fx.warnings.is_empty(),"warning restored")
				if i == 440:
					check(events.any(func(e): return e.type == "boss_slam"),"real slam")
					check(warning_frames == 40 and stage._fx.warnings.is_empty(),"20 ticks per warning")
					stage.tick_visual(0.12,false)
					_save("w5-slam",await _frame())
					break


func _new_combat(render: bool) -> void:
	var b := _fixture()
	_place(b,"wraith",0,203,-10,"bat_wing")
	var patient := _place(b,"skeleton",0,245,11,"soul_siphon")
	patient.hp -= 60
	var caster := _place(b,"necromancer",0,352,-10)
	caster.siphon_hits = 2
	_place(b,"iron_guard",0,432,-10)
	var spirit := _place(b,"wraith",0,481,11)
	var frost := _place(b,"enemy_wraith",0,511,11)
	_place(b,"armored",0,572,-11)
	_place(b,"enemy_mage",0,637,10)
	_place(b,"enemy_wraith",0,716,-9)
	_place(b,"necromancer",1,182,10,"volatile_core")
	_place(b,"spider",1,260,-9,"frost_touch")
	_place(b,"wraith",1,336,8,"soul_siphon")
	_place(b,"necromancer",1,402,-12)
	var core := _place(b,"bat",1,494,5,"volatile_core")
	core.hp = 1
	_place(b,"enemy_brute",1,519,5)
	_place(b,"enemy_wraith",1,600,-9)
	_place(b,"enemy_mage",1,683,12)
	_place(b,"bone_guard",1,740,-12)
	b._update_lines()
	stage.bind(b)
	stage.set_overlay({})
	var events := b.step()
	var before := b.state_hash()
	stage.consume_events(events)
	var fx = stage._fx
	for tag in ["siphon_heal","frost_apply","volatile_blast"]:
		check(events.any(func(e): return e.type == tag),"real V0.9 "+tag)
		check(fx.pool.any(func(f): return f.get("type") == tag),"render V0.9 "+tag)
	check(fx.pool.any(func(f): return f.get("type") == "siphon_heal" and f.source == caster.uid \
		and f.seed_id == patient.uid),"healing direction")
	check(spirit.frost_until > b.d.tick and frost.frost_until > b.d.tick,"both sides chilled")
	for event in events:
		if event.type == "volatile_blast":
			check(event.uid == core.uid and not fx.last_seen.has(core.uid) and fx.pool.any(
				func(f): return f.get("type") == event.type and f.p == Vector2(event.x,event.y) \
					and f.q.x == event.radius),"blast origin and radius survive death")
	stage.tick_visual(0.245,false)
	if render:
		var live := await _frame()
		_save("v09-new-combat",live)
		stage.tick_visual(0.4,true)
		check(live.get_data() == (await _frame()).get_data(),"paused new combat")
	stage.tick_visual(1,false)
	check(fx.pool.all(func(f): return f.end <= fx.clock),"expire hit particles")
	stage.bind(b)
	check(before == b.state_hash(),"V0.9 visual effects preserve simulation")
	if render:
		var frozen := await _frame()
		stage.set_overlay({"hide_text":true})
		var gray := await _frame()
		gray.convert(Image.FORMAT_L8)
		_save("v09-gray",gray)
		stage.set_overlay({})
		var pos := Vector2i(stage._fx.last_seen[spirit.uid].feet)
		var ring := Rect2i(pos-Vector2i(36,13),Vector2i(72,28))
		spirit.frost_until = b.d.tick
		stage.sync_state()
		var warm := await _frame()
		check(frozen.get_region(ring).get_data() != warm.get_region(ring).get_data(),
			"frost ring after rebind ends on exact simulation tick")



func _dense(rogue := false) -> void:
	var b := _fixture()
	b.d.wave = Waves.fog_wave(5)
	b.d.camp_hp = b.d.wave.camp_hp
	for row in b.d.wave.plan:
		if row.due_tick <= b.d.tick:
			row.actual_tick = row.due_tick
	for lane in 2:
		for i in 8:
			var kind: String = ["iron_guard","archer","skeleton","spider","wolf","brute","bat","skeleton"][i]
			if rogue and i in [1,2]:
				kind = "wraith" if i == 1 else "necromancer"
			var card := U.card(str(i),kind)
			var parts: Array = GRAFTS[(i+lane)%5] if i else ["thorn_shell","leech_fang","venom_sac"]
			if rogue and i in [1,2]:
				parts = ["bat_wing","soul_siphon"] if i == 1 else ["frost_touch","volatile_core"]
			for part in parts:
				if part != U.DEFS[kind].native:
					card.grafts[part] = "fixture"
			var file := (i%2-0.5)*23
			var u := b._spawn(U.resolve_card(card),lane,485-46*i,false,0)
			if rogue and i == 1:
				u.x = 484
			if rogue and i == 2:
				u.siphon_hits = 2
			u.y = C.LANE_Y[lane]+file
			u.hp -= 12
			kind = ["armored","enemy_spider","bone_guard","archer","wolf","enemy_brute","wolf","bone_guard"][i]
			if rogue and i in [1,3]:
				kind = "enemy_wraith" if i == 1 else "enemy_mage"
			if lane == 0 and i == 2:
				kind = "boss_monarch"
			var v := b._spawn(U.stats(kind),lane,512+41*i,true,0)
			v.y = C.LANE_Y[lane]+file
			if v.is_boss:
				v.slam_tick = b.d.tick+9
	if rogue:
		# The doomed carrier disappears before sampling. 32 fighters remain.
		_place(b,"bat",1,537,11,"volatile_core").hp = 1
	b._update_lines()
	stage.bind(b)
	stage.set_overlay({})
	var events := b.step()
	stage.consume_events(events)
	var tags := ["leech_heal","poison_apply","plate_block","thorn_reflect"]
	if rogue:
		tags.append_array(["siphon_heal","frost_apply","volatile_blast"])
	for tag in tags:
		check(events.any(func(e): return e.type == tag),"dense "+tag)
		check(stage._fx.pool.any(func(f): return f.get("type") == tag),"effect "+tag)
	stage.tick_visual(0.17,false)
	check(b.d.units.size() == 32 and not stage._fx.warnings.is_empty(),"32 fighters with monarch")
	var name := "dense-v09" if rogue else "dense"
	_save(name+"-battle",await _frame())
	await _measure(name)
	# Reuse the same crowd and frozen FX clock to isolate the atmosphere cost.
	for theme in Stage.Landscape.AIR:
		b.d.wave.theme = theme
		await _measure(name+"-"+theme)
	b.d.wave.erase("theme")
	if rogue:
		return
	stage.tick_visual(0.0,true)
	_save("frontline-zero",await _frame())
	stage.set_camera_x(stage.min_camera_x())
	_save("citadel-blood-moon",await _frame())
	stage.set_camera_x(0)
	stage.set_overlay({"hide_text":true})
	var gray := await _frame()
	gray.convert(Image.FORMAT_L8)
	_save("gray-no-text",gray)
	for i in 20:
		stage.consume_events(b.step())
		stage.tick_visual(C.STEP,false)
	check(stage._fx.pool.any(func(f): return f.get("type") == "poison_tick"),"poison repeats")


func _measure(tag: String) -> void:
	# Count just the 2D stage. Keep viewport active through the readback.
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var samples := []
	for i in 12:
		stage.tick_visual(0.0,true)
		await RenderingServer.frame_post_draw
		if i >= 3:
			samples.append(viewport.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	samples.sort()
	print("DRAWS ",tag," ",viewport.size.x," units=",stage._state.units.size()," median=",samples[4]," samples=",samples)
	var limit := 86 if tag == "v10-dense-32" else (85 if tag.begins_with("dense") else (95 if tag=="reference" else 100))
	check(samples[0] > 0 and samples[-1] <= limit,"canvas draw budget "+tag)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _reference() -> void:
	var b := _fixture()
	for lane in 2:
		for i in 8:
			var row := (i%2-0.5)*22
			_place(b,"skeleton" if i%2 else "spider",lane,480-46*i,row,"web_silk" if i%2 else "bone_marrow")
			_place(b,["armored","wolf","archer","bone_guard"][i%4],lane,520+42*i,row)
	b._update_lines()
	stage.bind(b)
	stage.set_overlay({})
	stage.consume_events(b.step())
	stage.tick_visual(0.11,false)
	await _measure("reference")



const Citadel = preload("res://army/view/army_citadel.gd")


func _paint_buildings(c: Node2D) -> void:
	c.draw_rect(Rect2(0,0,2104,832),Color("091325"))
	for lv in 3:
		Citadel.draw_building_icon(c,"furnace",lv+1,Rect2(1842,lv*276,262,276))
	for i in 21:
		var row := floori(i/6.0) if i < 18 else i-18
		var col := i%6 if i < 18 else 6
		var at := Vector2(132+col*263,242+row*276)
		c.draw_set_transform(at,0,Vector2.ONE*1.51)
		c.draw_rect(Rect2(-85,-157,170,178),Color("1c2b41"))
		if i == 19:
			for side in [-1,1]:
				Citadel._piece(c,Vector2(side*28,-68),Rect2(side*65-21,-114,42,66))
			continue
		if i == 20:
			Citadel._piece(c,Vector2(0,-97),Rect2(-35,-106,70,70))
			Citadel._piece(c,Vector2(-30,-35),Rect2(-27,-32,54,39))
			for side in [-1,1]:
				Citadel._piece(c,Vector2(28+side*14,-35),Rect2(side*65-21,-41,42,48))
			continue
		var kind: String = Citadel.KINDS[col] if i < 18 else ""
		Citadel.facade(c,Vector2(0,-55) if kind == "" else Vector2.ZERO,kind,row+1)
		match kind:
			"hall": Citadel._fire(c,Vector2(0,-13),35+row*7,0)
			"barrack": Citadel._piece(c,Vector2(-53,-77),Rect2(-86,-114,42,66))
			"mine": Citadel._piece(c,Vector2(16,-3),Rect2(-27,-32,54,39))
			"altar": Citadel._piece(c,Vector2(0,-64),Rect2(-35,-106,70,70))
			"morgue":
				for j in row+1:
					Citadel._piece(c,Vector2((j-row*0.5)*25,-5),Rect2(44,-41,42,48))


func _building_sheet() -> void:
	stage.hide()
	viewport.size = Vector2i(2104,832)
	var canvas := Node2D.new()
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	viewport.add_child(canvas)
	canvas.draw.connect(_paint_buildings.bind(canvas))
	var frame := await _frame()
	check(frame.save_png(folder.path_join("buildings-sheet.png")) == OK,"building review")
	canvas.queue_free()
	stage.show()


func _check_slots(city: Dictionary) -> void:
	for id in city.buildings:
		var b: Dictionary = city.buildings[id]
		var box := stage.city_slot_screen_rect(id)
		check(box.has_area() and box.position.x > 0 and box.end.x < viewport.size.x and
			box.position.y >= 74 and box.end.y <= 560,"safe area "+id)
		var which := stage.pick_city_slot(box.get_center())
		var slot := -1
		if b.kind == "barrack":
			slot = int(id.trim_prefix("barrack_"))
		check(which == {"type":"building","id":id,"kind":b.kind,"plot":b.plot_index,
			"slot":slot,"screen_rect":box},"picked "+id)
		if b.plot_index >= 0:
			check(stage.city_slot_screen_rect("plot_%d" % b.plot_index) == box,"plot alias")
	for i in city.plots.size():
		if city.plots[i] == "":
			var box := stage.city_slot_screen_rect("plot_%d" % i)
			check(stage.pick_city_slot(box.get_center()) == {"type":"plot","plot":i,"screen_rect":box},"vacant")
	check(stage.city_slot_screen_rect("missing") == Rect2(),"no phantom building")
	check(stage.pick_city_slot(Vector2(10,90)).is_empty(),"street miss")


func _city_fixture(third: bool) -> Battle:
	var b := _fixture()
	var city: Dictionary = b.d.city
	city.gold = 500
	city.cards.s1.grafts = {"bat_wing":"fixture","web_silk":"fixture","venom_sac":"fixture"}
	city.cards.p2.grafts = {"bone_marrow":"fixture","giant_heart":"fixture"}
	city.cards.a3 = U.card("a3","archer")
	city.cards.a3.grafts = {"thorn_shell":"fixture","leech_fang":"fixture"}
	city.cards.w4 = U.card("w4","wolf")
	check(b.confirm_build(0,"mine").ok and b.confirm_build(1,"barrack" if third else "morgue").ok
		and b.confirm_build(2,"altar").ok,"three free plots")
	for id in ["hall","hall","barrack_0","barrack_0","barrack_1","plot_0","plot_2","plot_2"]:
		check(b.confirm_upgrade(id).ok,"upgrade "+id)
	if third:
		check(b.confirm_assign_barrack(2,"a3",1).ok,"third barrack production")
	else:
		check(b.confirm_upgrade("plot_1").ok and b.confirm_upgrade("plot_1").ok,"three coffins")
		for i in 2:
			city.morgue.append({"id":"test%d" % i,"uid":i,"kind":"bone_guard","revive_kind":"skeleton",
				"pool":["bone_marrow"],"roll":0,"wave_index":0})
	for i in city.barracks.size():
		city.barracks[i].next_tick = b.d.tick+roundi(b.barrack_interval_ticks(i)*[0.13,0.14,0.23][i])
		check(b.ui_state().city.barracks[i].progress >= 0.65,"at rally threshold")
	check(b.confirm_assign_barrack(0,"w4").ok,"queue next")
	for lane in 2:
		_place(b,"skeleton",lane,122,-8,"web_silk")
		_place(b,"spider",lane,162,10,"bone_marrow")
		_place(b,"armored",lane,189,10)
		_place(b,"wolf",lane,218,-8)
		_place(b,"archer",lane,310,5)
	b._update_lines()
	return b


func _city_events() -> void:
	var b := _fixture()
	b.d.city.gold = 300
	b.d.city.gate_hp -= 50
	b.d.city.cards.a3 = U.card("a3","archer")
	b.d.city.cards.w4 = U.card("w4","wolf")
	stage.bind(b)
	stage.set_overlay({})
	check(b.confirm_build(1,"barrack").ok and b.confirm_upgrade("barrack_1").ok
		and b.confirm_repair().ok,"city commands in one tick")
	stage.consume_events(b.step())
	for at in [Citadel.PLOTS[1],Citadel.FIXED.barrack_1,Stage.Effects.HOME]:
		check(stage._fx.pool.any(func(f): return f.get("type") == "construction" and f.p == at),"construction at "+str(at))
	stage.tick_visual(1,false)
	var empty := await _frame()
	_save("citadel-empty-barrack",empty)
	var rect := Rect2i(stage.city_slot_screen_rect("barrack_2"))
	check(b.confirm_assign_barrack(2,"a3",1).ok and b.confirm_assign_barrack(2,"w4",1).ok,"assign and queue")
	stage.consume_events(b.step())
	check(stage._fx.pool.any(func(f): return f.end > stage._fx.clock and f.get("p") == Citadel.PLOTS[1]),"assign flash")
	stage.tick_visual(1,false)
	var busy := await _frame()
	check(empty.get_region(rect).get_data() != busy.get_region(rect).get_data(),"staffed barrack")
	for i in 200:
		var events := b.step()
		stage.consume_events(events)
		if events.any(func(e): return e.type == "barrack_switch"):
			break
	var slot: Dictionary = stage._state.city.barracks[2]
	check(slot.card.kind == "wolf" and slot.pending_card.is_empty(),"queued production switched")
	check(stage._fx.pool.any(func(f): return f.end > stage._fx.clock and f.get("p") == Citadel.PLOTS[1]),"switch flash")
	check(stage._fx._home(b.d.city) == Stage.Effects.HOME,"no altar fallback")
	# Real wave-end recycle events must reach the constructed plot, even after
	# the stage has been moved and returned during production.
	b = Battle.new()
	b.d.city.gold = 100
	stage.bind(b)
	check(b.confirm_build(1,"altar").ok,"build recovery point")
	var control := Battle.new()
	control.d.city.gold = 100
	control.confirm_build(1,"altar")
	for i in C.WINDOW:
		if i%47 == 0:
			stage.pan_camera_by_screen_dx(-1100 if i%94 == 0 else 1100)
		stage.consume_events(b.step())
		control.step()
		stage.tick_visual(C.STEP,false)
		if b.d.result != "":
			break
	check(b.d.result != "" and b.state_hash() == control.state_hash(),"pan and stationary full wave hashes")
	stage.set_camera_x(stage.min_camera_x())
	var returns := stage._fx.pool.filter(func(f): return f.end > stage._fx.clock and f.type == "return")
	check(not returns.is_empty() and returns.all(func(f): return f.q == Citadel.PLOTS[1]),"routed recycle")
	stage.tick_visual(1.03,false)
	_save("citadel-recycle",await _frame())


func _citadel() -> void:
	var b := _fixture()
	var initial := b.state_hash()
	stage.bind(b)
	stage.set_overlay({"selected_city_plot":1})
	var limit := stage.min_camera_x()
	check(limit < 0 and stage.max_camera_x() == 0 and stage.camera_x() == 0,"camera bounds")
	check(stage.pick_city_slot(stage.city_slot_screen_rect("hall").get_center()).is_empty(),"off screen")
	stage.pan_camera_by_screen_dx(-114)
	check(is_equal_approx(stage.camera_x(),-114/stage._projection.x.x),"swipe left")
	stage.pan_camera_by_screen_dx(115)
	check(stage.camera_x() == 0,"swipe right")
	for i in 3:
		for f in [0.30,0.43,0.32,0.479]:
			stage.set_camera_x(limit*f)
			check(not stage.in_city(),"hold outside")
		for f in [0.48,0.39,0.47,0.301]:
			stage.set_camera_x(limit*f)
			check(stage.in_city(),"hold inside")
		stage.set_camera_x(limit*0.30)
		check(not stage.in_city(),"exit on line")
	stage.set_camera_x(limit*2)
	check(stage.camera_x() == limit and stage.in_city(),"left clamp")
	_check_slots(b.d.city)
	for lane in 2:
		for x in [-760,-565,-385,-185,0,64.99,65.0,65.01,80]:
			var p := Vector2(x,C.LANE_Y[lane])
			var screen := stage.world_to_screen(p)
			check(p.distance_to(stage.screen_to_world(screen)) < 0.001,"pan round trip")
			check(stage.pick_lane(screen) == (lane if x >= 65 else -1),"no drops inside")
	_save("citadel-empty-plots",await _frame())
	check(b.state_hash() == initial,"camera read only")
	await _city_events()
	for third in [false,true]:
		b = _city_fixture(third)
		stage.bind(b)
		var events := b.step()
		stage.consume_events(events)
		check(stage._fx.pool.any(func(f): return f.get("type") == "construction" and \
			f.p == Citadel.PLOTS[1]),"build halo")
		check(stage._fx._home(b.d.city) == Citadel.PLOTS[2],"altar destination")
		stage.tick_visual(1.1,false)
		stage.set_overlay({"selected_city_id":"barrack_2" if third else "plot_1"})
		_check_slots(b.d.city)
		var before := b.state_hash()
		var frame := await _frame()
		_save("citadel-full" if third else "citadel-morgue",frame)
		await _measure("citadel" if third else "morgue")
		stage.tick_visual(0.4,true)
		var frozen := await _frame()
		check(frame.get_data() == frozen.get_data(),"city pauses")
		check(before == b.state_hash(),"no additional spawns or income")
	stage.set_overlay({"hide_text":true})
	var gray := await _frame()
	gray.convert(Image.FORMAT_L8)
	_save("citadel-gray",gray)
	stage.set_camera_x(limit*0.39)
	stage.tick_visual(0.04,false)
	_save("wall-straddle",await _frame())
	await _measure("wall")
	stage.set_camera_x(0)
	stage.set_overlay({})


func _chapter_board(c: Control) -> void:
	c.draw_rect(Rect2(0,0,2000,900),Color("080d19"))
	var colors := ["ff634b","adff68","8db5db","86ffd3","ff3856","70efd8","65ebf9","ff6754","df5365"]
	var ids := U.BOSSES+Actors.ROWS.slice(15,19)
	for i in ids.size():
		var box := Rect2(12+i*395,12,394,456) if i < 5 else Rect2(12+(i-5)*494,476,493,408)
		var tint := Color(colors[i])
		_niche(c,box,tint)
		var face := box.grow_individual(-14,-37,-14,-44)
		Actors.draw_portrait(c,ids[i],[],face)
		var center := box.get_center()
		var y := box.end.y-28
		c.draw_colored_polygon([Vector2(center.x-5,y),Vector2(center.x,y-6),
			Vector2(center.x+5,y),Vector2(center.x,y+6)],tint)


func _chapter_portraits() -> void:
	stage.hide()
	viewport.size = Vector2i(2000,900)
	var c := Control.new()
	viewport.add_child(c)
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.draw.connect(_chapter_board.bind(c))
	var frame := await _frame()
	check(frame.save_png(folder.path_join("v10-bosses-portraits.png")) == OK,"chapter portraits")
	c.queue_free()
	await _check_icons()
	stage.show()


func _check_icons() -> void:
	# Transparent margins expose any spill, including a mirrored pivot error.
	var cell := Vector2i(144,144)
	viewport.size = cell*Vector2i(11,4)
	viewport.transparent_bg = true
	var c := Control.new()
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	viewport.add_child(c)
	for size in [Vector2i(108,60),Vector2i(60,108),Vector2i(84,84)]:
		var rect := Rect2i((cell-size)/2,size)
		c.draw.connect(_icon_grid.bind(c,cell,rect),CONNECT_ONE_SHOT)
		c.queue_redraw()
		var frame := await _frame()
		for i in 44:
			var tile := Rect2i(Vector2i(i%11,floori(i/11.0))*cell,cell)
			var used := frame.get_region(tile).get_used_rect()
			check(used.has_area() and rect.encloses(used),"icon %d %s inside %s" % [i,used,rect])
		c.draw.connect(_icon_grid.bind(c,cell,rect,true),CONNECT_ONE_SHOT)
		c.queue_redraw()
		var enemies := await _frame()
		for id in U.STAGE_BOSSES:
			var i := Actors.ROWS.find(id)
			var tile := Rect2i(Vector2i(i%11,floori(i/11.0))*cell,cell)
			check(frame.get_region(tile).get_data() == enemies.get_region(tile).get_data(),"left-facing "+id)
	c.queue_free()
	viewport.transparent_bg = false


func _icon_grid(c: Control, cell: Vector2i, rect: Rect2i, enemy := false) -> void:
	for i in Actors.ROWS.size()+Citadel.KINDS.size()*3:
		var box := Rect2(rect)
		box.position += Vector2(Vector2i(i%11,floori(i/11.0))*cell)
		var j := i-Actors.ROWS.size()
		if j < 0:
			Actors.draw_portrait(c,Actors.ROWS[i],[],box,enemy)
		else:
			Citadel.draw_building_icon(c,Citadel.KINDS[floori(j/3.0)],j%3+1,box)


func _chapter_battle(node: String, wave: int) -> Battle:
	var b := Battle.new(Forge.City.initial_state("default","warden",true),
		Waves.chapter_wave("fog_valley",node,wave,1214))
	b.d.tick = 200
	for slot in b.d.city.barracks:
		slot.next_tick = C.WINDOW
	for row in b.d.wave.plan:
		if row.due_tick <= b.d.tick+50:
			row.actual_tick = row.due_tick
	return b


func _furnaces(b: Battle) -> void:
	b.d.city.gold = 250
	b.d.city.mana = 0
	b.d.city.blueprints.append("furnace")
	for i in 3:
		check(b.confirm_build(i,"furnace").ok,"build furnace")
		for j in i:
			check(b.confirm_upgrade("plot_%d" % i).ok,"upgrade furnace")
	check(b.d.city.furnace_mana == 6,"all three grades")


func _chapter_city(render: bool) -> void:
	var b := _chapter_battle("n2a",3)
	_furnaces(b)
	stage.bind_battle(b)
	stage.set_camera_x(stage.min_camera_x())
	stage.set_overlay({"selected_city_id":"plot_1"})
	stage.tick_visual(0.36,false)
	_check_slots(b.d.city)
	if render:
		var first := await _frame()
		_save("v10-furnace-city",first)
		stage.tick_visual(0.34,false)
		var next := await _frame()
		var crop := Rect2i(stage.city_slot_screen_rect("plot_1"))
		check(first.get_region(crop).get_data() != next.get_region(crop).get_data(),"animated furnace")
	stage.set_camera_x(0)
	stage.set_overlay({})


func _effects(tag: String) -> Array:
	return stage._fx.pool.filter(func(f): return f.end > stage._fx.clock and f.type == tag)


# Isolated pressure fixture. The four branch encounters never coincide in the
# campaign. Spawn the roster here and let Battle.step produce all combat events.
func _chapter_combat(render: bool, dense: bool) -> void:
	var b := _chapter_battle("n2b",3)
	_furnaces(b)
	var alpha := _place(b,"boss_alpha_wolf",0,429,-4)
	var brood := _place(b,"boss_broodmother",0,628,9)
	var iron := _place(b,"boss_iron_colossus",1,423,5)
	var lich := _place(b,"boss_crypt_lich",1,624,-12)
	for u in [alpha,brood,lich]:
		u.call_tick = b.d.tick
		u.slam_tick = b.d.tick+6
	iron.slam_tick = b.d.tick
	iron.hp -= 100
	_place(b,"armored",1,535,12).hp -= 70
	_place(b,"enemy_mage",0,528,-16)
	for lane in 2:
		for j in (7 if dense else 4):
			var kind: String = ["iron_guard","wraith","necromancer","bat","archer","spider","skeleton"][j]
			var ally := _place(b,kind,lane,364-j*(42 if dense else 59),(j%2-0.5)*22,"thorn_shell" if j == 0 else "")
			ally.hp -= 10
	# The wounded lower wraith falls to the hammer. Keep marrow split out
	# of this count so one casualty produces exactly one return.
	_place(b,"brute",1,256 if dense else 157,-12)
	if dense:
		var king := _place(b,"boss_monarch",0,751,7)
		king.hp = floori(king.hp*0.5)
		king.slam_tick = b.d.tick+9
		king.warned_radius = C.SLAM_RADIUS
		_place(b,"enemy_wraith",1,745,9)
	b._update_lines()
	stage.bind_battle(b)
	check(stage._fx.warnings.size() == (2 if dense else 1) and stage._fx.warnings.has(iron.uid),
		"only slam bosses telegraph")
	check(stage._fx.warnings[iron.uid].duration == C.COLOSSUS_WARNING,"colossus countdown 24 ticks")
	var events := b.step()
	stage.consume_events(events)
	check(_effects("boss_slam").size() == 1 and _effects("boss_slam")[0].q.x == 125,"colossus strike")
	check(_effects("boss_summon").size() == (4 if dense else 3),"one ritual per caster")
	check(_effects("summon_link").size() == (10 if dense else 6),"link every guard")
	for link in _effects("summon_link"):
		var guard: Dictionary = stage._fx.last_seen[link.seed_id]
		check(guard.parent_uid == link.source and guard.is_summoned_minion,"arc to guard UID")
	check(_effects("siphon_heal").size() >= 2,"lich mass heal")
	print("COMBAT ",b.d.units.size()," active, effects=",stage._fx.pool.filter(func(f): return f.end > 0).size())
	check(_effects("furnace_distill").size() == 1 and b.d.furnace_mana_gained == 6,"single aggregate return")
	check(_effects("furnace_distill")[0].q == Citadel.PLOTS[0],"soul returns to a real furnace")
	check(stage._fx.warnings.size() == int(dense),"no false warnings")
	var before := b.state_hash()
	stage.tick_visual(0.18,false)
	var tag := "v10-dense-32" if dense else "v10-stage-bosses-combat"
	if dense:
		check(b.d.units.size() == 32 and _effects("boss_enrage").size() == 1,"32 with all five bosses")
		check(stage._fx.warnings.values()[0].radius == 125,"existing warning cannot grow on enrage")
	if render:
		_save(tag,await _frame())
		await _measure(tag)
	stage.tick_visual(1.3,false)
	check(_effects("furnace_distill").is_empty() and _effects("boss_enrage").is_empty(),"end transient FX")
	check(before == b.state_hash(),"chapter effects never touch simulation")


func _chapter_monarch(render: bool) -> void:
	var b := _chapter_battle("n3",2)
	var king := _place(b,"boss_monarch",1,536,0)
	king.hp = floori(king.hp*0.5)
	king.slam_tick = b.d.tick+C.SLAM_WARNING+1
	for lane in 2:
		_place(b,"iron_guard",lane,448,3)
		_place(b,"skeleton",lane,362,-11)
		_place(b,"necromancer",lane,281,8)
		_place(b,"enemy_wraith",lane,706,7)
	b._update_lines()
	stage.bind_battle(b)
	stage.consume_events(b.step())
	check(king.enraged and _effects("boss_enrage").size() == 1 and _effects("summon_link").size() == 4,
		"enrage and both lanes")
	for link in _effects("summon_link"):
		check(link.p.y == king.y,"cross-lane ritual begins at caster")
	for i in 9:
		stage.consume_events(b.step())
		stage.tick_visual(C.STEP,false)
	var warning: Dictionary = stage._fx.warnings[king.uid]
	check(warning.radius == 145 and warning.radius == king.warned_radius and warning.duration == 20,
		"enlarged locked radius")
	if render:
		var frame := await _frame()
		_save("v10-monarch-enrage",frame)
		stage.tick_visual(0.99,true)
		var frozen := await _frame()
		check(frame.get_data() == frozen.get_data(),"freeze enrage and telegraph")
	stage.bind_battle(b)
	check(stage._fx.warnings[king.uid].radius == 145 and _effects("boss_enrage").is_empty(),
		"rebuild warning without replaying enrage")
	for i in C.SLAM_WARNING:
		if b.d.tick > warning.due_tick or not b.d.result.is_empty():
			break
		stage.consume_events(b.step())
	var impacts := _effects("boss_slam")
	check(impacts.size() == 1 and impacts[0].q.x == 145 and impacts[0].p == Vector2(warning.x,warning.y),
		"telegraph locks impact center and radius")


func _chapter_hold(render: bool) -> void:
	var b := _chapter_battle("n2b",2)
	check(b.d.wave.camp_invulnerable and b.d.wave.time_limit_ticks == 55*C.TICK_HZ,"night hold")
	for lane in 2:
		_place(b,"iron_guard",lane,332,-3)
		_place(b,"wraith",lane,248,12)
		_place(b,"armored",lane,410,-3)
		_place(b,"enemy_wraith",lane,548,9)
		_place(b,"bone_guard",lane,629,-8)
	b._update_lines()
	stage.bind_battle(b)
	stage.tick_visual(0.47,false)
	if render:
		var frame := await _frame()
		_save("v10-hold-barrier",frame)
		b.d.wave.camp_invulnerable = false
		stage.sync_state()
		var unshielded := await _frame()
		var camp := Rect2i(viewport.size.x-210,117,202,345)
		check(frame.get_region(camp).get_data() != unshielded.get_region(camp).get_data(),"hold barrier only")


func _run() -> void:
	# The dummy renderer cannot read pixels or measure draw calls. Run the actual
	# projection, picking and simulation-isolation checks on both drivers.
	var renders := DisplayServer.get_name() != "headless"
	if OS.get_cmdline_user_args().size():
		folder = OS.get_cmdline_user_args()[0]
	var render_log := RenderLog.new()
	OS.add_logger(render_log)
	DirAccess.make_dir_recursive_absolute(folder)
	viewport.disable_3d = true
	root.add_child(viewport)
	viewport.add_child(stage)
	if renders:
		var screen := Sprite2D.new()
		screen.centered = false
		screen.texture = viewport.get_texture()
		root.add_child(screen)
		await _building_sheet()
		await _portraits()
		await _boards()
		_atlas_edges()
		await _chapter_portraits()
	check(not stage._font.allow_system_fallback,"bundled font only")
	for code in "封锁中即时灵·× +0123456789.s".to_utf32_buffer().to_int32_array():
		check(stage._font.has_char(code),"stage glyph U+%04X" % code)
	for width in [1280,1600]:
		viewport.size = Vector2i(width,720)
		root.size = viewport.size
		await process_frame
		print("WINDOW ",root.size," stage=",viewport.size," driver=",DisplayServer.get_name())
		check(root.size == viewport.size,"window size")
		stage.set_viewport_size(viewport.size)
		await _chapter_city(renders)
		await _chapter_combat(renders,false)
		await _chapter_monarch(renders)
		await _chapter_hold(renders)
		await _chapter_combat(renders,true)
		if renders and width == 1600:
			await _reviews()
		await _new_combat(renders)
		for lane in 2:
			for x in [0,80,95,450,550,800,920,1000]:
				var p := Vector2(x,C.LANE_Y[lane])
				var s := stage.world_to_screen(p)
				check(p.distance_to(stage.screen_to_world(s)) < 0.001,"round-trip")
				check(stage.pick_lane(s) == (lane if x > 0 else -1),"lane")
		for p in [Vector2(-1,245),Vector2(500,350),Vector2(1001,455),Vector2(500,50),Vector2(500,650)]:
			check(stage.pick_lane(stage.world_to_screen(p)) == -1,"outside")
		if not renders:
			for third in [false,true]:
				var b := _city_fixture(third)
				var before := b.state_hash()
				stage.set_camera_x(stage.min_camera_x())
				stage.bind(b)
				_check_slots(b.d.city)
				stage.set_camera_x(stage.max_camera_x())
				stage.tick_visual(0.5,true)
				check(before==b.state_hash(),"camera and paused visuals preserve simulation")
			continue
		await _citadel()
		await _reference()
		await _mid()
		await _zones()
		await _instant_paused()
		await _transfer()
		await _exits()
		await _recycle()
		await _waves()
		await _dense()
		await _dense(true)
		await _gate_stack()
	OS.remove_logger(render_log)
	check(render_log.problems == 0,"no errors or warnings in any rendered scene")
	print("ARMY_STAGE checks=%d failures=%d rendered=%s" % [checks,failures,renders])
	quit(1 if failures else 0)
