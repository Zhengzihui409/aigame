extends SceneTree
## --headless checks source texels and contracts. With a graphics device, also
## verify the imported resources and render five full-size SubViewport sheets.
const T = preload("res://army/view/army_theme.gd")
const R = preload("res://army/view/army_wc_rig.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")
const Buildings = preload("res://army/data/buildings.gd")
const Relics = preload("res://army/data/relics.gd")
const Lords = preload("res://army/data/lords.gd")
const GREY := Color("92979d")
const BOARDS := {
	"units-bosses": Vector2i(3072, 2496),
	"buildings-organs-relics": Vector2i(2688, 2368),
	"scenes": Vector2i(3200, 2950),
	"rig-pose": Vector2i(2500, 1710),
	"theme-ui": Vector2i(1920, 1080),
}
var rendered := DisplayServer.get_name() != "headless"
var folder := ProjectSettings.globalize_path("res://../build/verify-v11-pack")
var checks := 0
var failures := 0
var board := ""
var sheet := SubViewport.new()
var c := Node2D.new()


class Log extends Logger:
	var issues := 0

	func _log_error(_fn: String, _file: String, _line: int, _code: String,
			_reason: String, _notify: bool, _type: int, _trace: Array[ScriptBacktrace]) -> void:
		issues += 1


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func _texture(key: String, size: Vector2i, transparent: bool) -> Image:
	var path := T.DIR + key + (".png" if transparent else ".webp")
	var tex: Texture2D = load(path)
	check(tex != null, path)
	var img := Image.new()
	var data := FileAccess.get_file_as_bytes(path)
	var err := img.load_png_from_buffer(data) if transparent else img.load_webp_from_buffer(data)
	check(err == OK, key + " source bytes")
	check(img.get_size() == size and maxi(size.x, size.y) <= 4096, key + " size")
	if rendered:
		check(Vector2i(tex.get_size()) == size, key + " imported size")
	if transparent:
		check(img.get_format() == Image.FORMAT_RGBA8, key + " RGBA")
		var adjacent := 0
		var bled := 0
		for y in range(0, img.get_height()-1, 3):
			for x in range(0, img.get_width(), 2):
				var pixel := img.get_pixel(x, y)
				if pixel.a8 == 0 and img.get_pixel(x, y+1).a8 > 0:
					adjacent += 1
					bled += int(pixel.r8+pixel.g8+pixel.b8 > 0)
		check(adjacent > 0 and bled > adjacent*.95, key + " RGB bleed %d/%d" % [bled, adjacent])
		if rendered:
			check(tex.get_image().has_mipmaps(), key + " mip chain")
	return img


func _region(img: Image, box: Rect2i, tag: String, pad: int) -> void:
	check(Rect2i(Vector2i.ZERO, img.get_size()).encloses(box.grow(pad)), tag + " in atlas")
	var piece := img.get_region(box.grow(pad))
	check(piece.get_used_rect() == Rect2i(Vector2i(pad, pad), box.size), tag + " alpha bounds")
	var solid := 0
	var soft := 0
	var navy := 0
	for y in range(0, piece.get_height(), 3):
		for x in range(0, piece.get_width(), 3):
			var col := piece.get_pixel(x, y)
			if col.a > .75:
				solid += 1
				if absi(col.r8-16) <= 6 and absi(col.g8-29) <= 6 and absi(col.b8-42) <= 6:
					navy += 1
			elif col.a > .02:
				soft += 1
	check(solid > 1 and soft > 0, tag + " ink and soft edge")
	# Dark paint can match paper in isolated locations. Detect contiguous backdrops
	# by occupancy, then inspect the actual edges on both neutral backgrounds.
	check(navy < maxi(6, ceili(.062*solid)), tag + " residual navy %d/%d" % [navy, solid])


func _structures(img: Image) -> void:
	var config := ConfigFile.new()
	check(config.load(T.DIR+"structures_wc.png.import") == OK and
		config.get_value("params","mipmaps/generate",false),"structures mipmap import")
	var ids := ["gatehouse_intact","camp_ruin_wood","keep_ruin_stone","gatehouse_breached"]
	check(T.CELLS.structures_wc.keys() == ids,"architectural grid order")
	for i in ids.size():
		var box := Rect2i(T.CELLS.structures_wc[ids[i]][0])
		var tile := Rect2i(i%2*512,floori(i/2.0)*512,512,512)
		check(tile.encloses(box.grow(8)),ids[i]+" padded cell")
		var navy := 0
		var rim := 0
		var bleed := 0
		# Check the exterior contour, leaving blue stone and arch shadows alone.
		for x in range(box.position.x,box.end.x):
			var first := true
			for y in range(box.position.y,box.end.y):
				var col := img.get_pixel(x,y)
				if col.a8 == 0:
					continue
				if first:
					first = false
					var edge := img.get_pixel(x,y-6)
					bleed += int(edge.a8 == 0 and edge.r8+edge.g8+edge.b8 > 0)
				if col.a > 0.75 and img.get_pixel(x,y-1).a8 == 0:
					rim += 1
					navy += int(absi(col.r8-16) <= 6 and absi(col.g8-29) <= 6 and absi(col.b8-42) <= 6)
		check(bleed >= box.size.x*0.98,ids[i]+" six texels of RGB padding")
		check(rim > 0 and navy == 0,ids[i]+" clean navy matte")


func _art() -> void:
	var sizes := {"units_ally": 1536, "units_foe": 1536, "units_boss": 1536, "buildings_wc": 1536,
		"camps_residents_wc": 1024, "structures_wc": 1024, "organs_wc": 1024,
		"relics_wc": 768, "wings_wc": 1024}
	for key in sizes:
		var img := _texture(key, Vector2i.ONE*sizes[key], true)
		var tile := 256 if key in ["organs_wc", "relics_wc"] else 512
		var height := 1024 if key == "wings_wc" else tile
		var used := 0
		for id in T.CELLS[key]:
			var cell: Array = T.CELLS[key][id]
			var box := Rect2i(cell[0])
			var sole: Vector2 = cell[1]
			var sub: bool = id in ["ghost", "cart_skeleton"]
			_region(img, box, key+"/"+id, 2 if sub else 8)
			if not sub:
				var origin := box.position - box.position % Vector2i(tile, height)
				var bounds := img.get_region(Rect2i(origin, Vector2i(tile, height))).get_used_rect()
				check(bounds == Rect2i(box.position-origin, box.size), id + " entire cell")
				used += 1
			var edge := box.position % Vector2i(tile, height)
			check(edge.x >= 8 and edge.y >= 8 and edge.x+box.size.x <= tile-8 and
				edge.y+box.size.y <= height-8, id + " no cell clipping")
			check(sole.x > 0 and sole.x < box.size.x and sole.y <= box.size.y and
				sole.y > .94*box.size.y, id + " local foot")
		check(used*tile*height == sizes[key]*sizes[key], key + " all cells")
		if key == "structures_wc":
			_structures(img)
		if key == "organs_wc":
			var web := img.get_region(Rect2i(T.CELLS.organs_wc.web_silk[0]))
			var threads := 0
			for y in web.get_height():
				for x in web.get_width():
					threads += int(web.get_pixel(x, y).a > .2)
			check(threads > 4200 and threads < 16000, "open silk mesh %d" % threads)
		if key == "units_ally":
			for p in [Vector2i(758, 210), Vector2i(1257, 772), Vector2i(811, 1230)]:
				check(img.get_pixelv(p).a8 == 255, "opaque pigment " + str(p))
			for p in [Vector2i(1318, 169), Vector2i(1305, 281)]:
				check(img.get_pixelv(p).a8 == 0, "clear bow opening " + str(p))
		if key == "camps_residents_wc":
			check(img.get_pixel(141, 703).a8 == 255, "opaque hood")
			check(not T.CELLS[key].ghost[0].intersects(T.CELLS[key].cart_skeleton[0]), "separate residents")
	var pieces := _texture("bridge_pieces_wc", Vector2i(1536, 768), true)
	check(R.CUTS.size() == 42, "complete rig")
	var prior := []
	for id in R.CUTS:
		var cut: Array = R.CUTS[id]
		_region(pieces, Rect2i(cut[0]), id, 8)
		for box in prior:
			check(not cut[0].grow(8).intersects(box.grow(8)), id + " independent piece")
		prior.append(cut[0])
	var plates := {}
	for key in T.SCENES:
		var scene := _texture(key, Vector2i(1800, 772) if key == "hub_20x9" else Vector2i(1600, 900), false)
		if key in ["citadel_courtyard","battle_valley"]:
			plates[key] = scene
	var seam := 0.0
	for y in 900:
		seam += absf(plates.citadel_courtyard.get_pixel(1599,y).get_luminance()-
			plates.battle_valley.get_pixel(0,y).get_luminance())
	check(seam/900 < .04,"source gate seam %.5f" % (seam/900))
	for key in T.DESTINATIONS.values():
		_texture("migrate_"+key, Vector2i(1280, 720), false)
		_texture("migrate_"+key+"_wide", Vector2i(1600, 720), false)
	for key in Lords.DEFS:
		_texture("lord_"+key, Vector2i(640, 360), false)
	for key in T.BOSSES.values():
		_texture("boss_"+key, Vector2i(640, 360), false)
	check(DirAccess.get_files_at(T.DIR).size() == 74, "37 textures with 37 import records")


func _contracts() -> void:
	for id in Units.PLAYABLE:
		check(T.CELLS.units_ally.has(id), "ally " + id)
	for id in Units.ENEMIES:
		check(T.CELLS.units_foe.has(id) or T.BOSSES.has(id), "enemy " + id)
	for id in Organs.DEFS:
		check(T.CELLS.organs_wc.has(id), "organ " + id)
	for id in Relics.DEFS:
		check(T.CELLS.relics_wc.has(id), "relic " + id)
	for id in Buildings.NAMES:
		check(T.CELLS.buildings_wc.has(id), "building " + id)
	check(T.unit_region("archer", true).region != T.unit_region("archer").region, "archer roles")
	check(T.unit_region("boss_monarch", true, true).region == T.CELLS.units_boss.boss_monarch_rage[0], "rage")
	check(not R.has_rig("brute") and R.has_rig("boss_iron_colossus"), "distinct giants")
	for kind in R.STRIDES:
		var stride: Vector2 = R.STRIDES[kind]
		check(is_equal_approx(R.walk_phase(kind, stride.y, stride.x), .5), kind+" half stride")
		check(is_equal_approx(R.walk_phase(kind, 2*stride.y, stride.x), 0), kind+" cycle")
	for i in 32:
		var phase := i*.01
		var step: Dictionary = R._Pose.jog_foot(false, phase, 108., 1.)
		check(step.plant and absf(step.sole.x+phase*216.-40.5) < .001, "jog planted")
	check(R.walk_phase("skeleton", 131, 367, ["bat_wing"]) == .5, "wing stride")


func _run() -> void:
	var log_hook := Log.new()
	OS.add_logger(log_hook)
	_art()
	_contracts()
	if rendered:
		DirAccess.make_dir_recursive_absolute(folder)
		sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		root.add_child(sheet)
		sheet.add_child(c)
		c.draw.connect(_draw_sheet)
		for key in BOARDS:
			board = key
			sheet.size = BOARDS[key]
			c.queue_redraw()
			sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var frame := sheet.get_texture().get_image()
			check(frame.get_size() == sheet.size, board + " render size")
			check(frame.save_png(folder.path_join("sheet-"+key+".png")) == OK, board+" PNG")
			_check_sheet(frame)
	else:
		sheet.free()
		c.free()
	OS.remove_logger(log_hook)
	check(log_hook.issues == 0, "no runtime errors or warnings")
	print("ARMY_V11_PACK checks=%d failures=%d rendered=%s" % [checks, failures, rendered])
	quit(1 if failures else 0)


func _check_sheet(img: Image) -> void:
	if board == "scenes":
		for group in [[2, 0, 900], [4, 960, 450], [3, 1470, 480], [3, 2000, 480], [8, 2550, 225]]:
			for index in group[0]:
				var left := floori(index*3200./group[0])
				var width := floori(3200./group[0])
				var low := 1.0
				var high := 0.0
				for y in range(group[1], group[1]+group[2], 17):
					for x in range(left, left+width, 17):
						var luminance := img.get_pixel(x, y).get_luminance()
						low = minf(low, luminance)
						high = maxf(high, luminance)
				check(high-low > .18, "painted scene at %d/%d" % [left, group[1]])
		var seam := 0.0
		for y in 900:
			seam += absf(img.get_pixel(1599, y).get_luminance()-img.get_pixel(1600, y).get_luminance())
		check(seam/900 < .04, "gate seam")
		var delta := 0.0
		var bright := 0
		for y in range(2790, 2935):
			for x in 170:
				var left := img.get_pixel(78+x, y).get_luminance()
				var right := img.get_pixel(457-x, y).get_luminance()
				delta += absf(left-right)
				bright += int(left > .24)
		check(bright > 200 and delta/(145*170) < .005, "resident flip retains bounds")
	elif board == "rig-pose":
		for j in 3:
			for i in 5:
				var ink := 0
				for y in range(j*550+50, j*550+510, 6):
					for x in range(i*500+30, i*500+470, 6):
						var color := img.get_pixel(x, y)
						if color.r > .26 or color.g > .29:
							ink += 1
				check(ink > 60, "visible pose %d/%d" % [j, i])
	elif board == "theme-ui":
		check(img.get_pixel(762, 230).r > .70, "paper")
		check(img.get_pixel(94, 230).r < .28, "thin panel")
		check(img.get_pixel(1470, 230).r < .32, "wood")
	else:
		var varied := 0
		for y in range(0, img.get_height(), 22):
			for x in range(0, img.get_width(), 22):
				var col := img.get_pixel(x, y)
				if col.r > .66 or col.g > .69:
					varied += 1
		check(varied > 50, board+" painted")


func _label(text: String, x: float, y: float, col := T.CREAM, size := 22) -> void:
	c.draw_string(ThemeDB.fallback_font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_sheet() -> void:
	c.draw_rect(Rect2(Vector2.ZERO, sheet.size), T.INK)
	match board:
		"units-bosses": _units()
		"buildings-organs-relics": _objects()
		"scenes": _scenes()
		"rig-pose": _poses()
		"theme-ui": _theme()


func _units() -> void:
	for i in 24:
		var key: String = ["units_ally", "units_foe", "units_boss"][floori(i/9.0)]
		var id: String = T.CELLS[key].keys()[i%9]
		var x := i%4 * 768
		var y := floori(i/4.0) * 416
		for side in 2:
			var rect := Rect2(x+384*side, y, 384, 368)
			c.draw_rect(rect, GREY if side else Color("182536"))
			T.draw_unit_wc(c, id, rect.grow(-12), i >= 9)
		_label("%02d    %s" % [i+1, id], x+24, y+400, T.GOLD if i >= 18 else T.CREAM)


func _objects() -> void:
	for i in 46:
		var box := Rect2(i%7*384, floori(i/7.0)*338, 382, 300)
		c.draw_rect(box, GREY)
		var rect := box.grow(-10)
		var id: String
		if i < 9:
			id = T.CELLS.buildings_wc.keys()[i]
			T.draw_building_wc(c, id, rect)
		elif i < 12:
			id = ["barrack", "keep", "bastion"][i-9]
			T.draw_camp_wc(c, id, rect)
		elif i < 14:
			id = ["ghost", "cart_skeleton"][i-12]
			T.draw_resident_wc(c, id, rect)
		elif i < 30:
			id = T.CELLS.organs_wc.keys()[i-14]
			if i >= 27:
				T.draw_resource_wc(c, id, rect)
			else:
				T.draw_organ_wc(c, id, rect)
		elif i < 39:
			id = T.CELLS.relics_wc.keys()[i-30]
			if i >= 36:
				T.draw_resource_wc(c, id, rect)
			else:
				T.draw_relic_wc(c, id, rect)
		elif i < 41:
			id = ["bat_wing", "web_silk"][i-39]
			T.draw_graft_wc(c, id, rect)
			id += " / graft"
		elif i == 41:
			id = "web_silk / dark"
			c.draw_rect(box, T.SLATE_SOFT)
			T.draw_organ_wc(c, "web_silk", rect)
		else:
			id = T.CELLS.structures_wc.keys()[i-42]
			T.draw_structure_wc(c,id,rect)
		_label(id, box.position.x+14, box.end.y+26, T.CREAM, 20)


func _scenes() -> void:
	T.draw_scene(c, "citadel_courtyard", Rect2(0, 0, 1600, 900))
	T.draw_scene(c, "battle_valley", Rect2(1600, 0, 1600, 900))
	_label("COURTYARD    /    VALLEY", 22, 935)
	for i in 4:
		var key: String = ["hub", "world_map", "fog_map", "forge_room"][i]
		T.draw_scene(c, key, Rect2(i*800, 960, 800, 450))
		_label(key, i*800+20, 1444)
	for i in 6:
		var key: String = T.DESTINATIONS.values()[i]
		var pos := Vector2(i%3*1067, 1470+floori(i/3.0)*530)
		T.draw_scene(c, key, Rect2(pos, Vector2(1066, 480)), true)
		_label(key, pos.x+16, pos.y+512)
	for i in 8:
		var rect := Rect2(i*400, 2550, 400, 225)
		if i < 3:
			T.draw_lord_art(c, Lords.DEFS.keys()[i], rect)
		else:
			T.draw_boss_splash(c, T.BOSSES.keys()[i-3], rect)
	for i in 3:
		T.draw_unit_wc(c, ["pup", "hatchling", "shade"][i], Rect2(1300+i*210, 2790, 170, 145), true)
	for i in 2:
		T.draw_resident_wc(c, "cart_skeleton", Rect2(78+i*210, 2790, 170, 145), i == 1)
		T.draw_resident_wc(c, "ghost", Rect2(2742+i*210, 2790, 170, 145), i == 1)


func _poses() -> void:
	for i in 15:
		var row := floori(i/5.0)
		var step := i%5
		var x := step*500
		var y := row*550
		var kind := "skeleton"
		var label := "JOG   %02d" % (step+1)
		var p := {"height": 342, "pos": Vector2(x+238, y+475), "move_weight": 1.,
			"walk_phase": step*.19, "time": step*.13}
		if row == 1:
			kind = ["archer", "iron_guard", "spider", "wolf", "winged_skeleton"][step]
			label = kind.to_upper()
			p.height = [312, 338, 190, 220, 336][step]
			p.attack_wind = 1. if step == 0 else 0.
			p.attack_hit = .74 if step in [1, 3] else 0.
			p.move_weight = 0. if step < 2 else 1.
		elif row == 2:
			kind = "boss_iron_colossus"
			label = ["STRIDE", "WIND", "RAISE", "IMPACT", "RECOVER"][step]
			p.height = 300
			p.slam_rise = [0., .5, 1., 0., 0.][step]
			p.slam_pound = [0., 0., 0., 1., .36][step]
			p.move_weight = 1. if step == 0 else 0.
		c.draw_rect(Rect2(x, y, 498, 548), Color("182536"))
		c.draw_line(Vector2(x+24, y+475), Vector2(x+476, y+475), T.HAIRLINE, 2)
		R.draw_unit(c, kind, p)
		_label(label, x+28, y+525, T.GOLD if row == 2 else T.CREAM)
	_label("BRIDGE     /     03    +    04", 28, 1691, T.MUTED)


func _theme() -> void:
	T.draw_scene(c, "forge_room", Rect2(0, 0, 1920, 1080))
	T.thin_plate(c, Rect2(68, 122, 540, 610))
	T.parchment_card(c, Rect2(690, 122, 540, 610), true)
	T.wood_plate(c, Rect2(1312, 122, 540, 610))
	for i in 3:
		var col := T.PARCHMENT_INK if i == 1 else T.CREAM
		c.draw_string(T.SERIF, Vector2(68+622*i, 200), ["兵营", "骨弓手", "缝魂工坊"][i],
			HORIZONTAL_ALIGNMENT_CENTER, 540, 40, col)
	T.draw_building_wc(c, "barrack", Rect2(125, 244, 426, 395))
	T.draw_unit_wc(c, "archer", Rect2(744, 248, 432, 422))
	for i in 4:
		T.draw_organ_wc(c, ["bone_marrow", "web_silk", "giant_heart", "bat_wing"][i],
			Rect2(1370+i%2*233, 255+floori(i/2.)*211, 176, 176))
	for i in 5:
		var style: String = ["primary", "thin", "ice", "danger", "off"][i]
		var x := 68+i*365
		T.btn(c, Rect2(x, 832, 324, 86), ["出征", "返回", "缝魂", "拆卸", "升级"][i], T.SANS, style, 32)
		_label(style, x+8, 963)
