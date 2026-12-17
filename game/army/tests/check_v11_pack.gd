extends SceneTree
## --headless checks source texels and contracts. With a graphics device, also
## verify the imported resources and render five full-size SubViewport sheets.
const T = preload("res://army/view/army_theme.gd")
const R = preload("res://army/view/army_wc_rig.gd")
const Actors = preload("res://army/view/army_actors.gd")
const Effects = preload("res://army/view/army_fx.gd")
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
	"rig-pose": Vector2i(2500, 2810),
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
		if Actors.GraftInk.PAPER.has(key):
			var pigment := img.get_pixelv(Vector2i(Actors.GraftInk.PAPER[key]))
			check(pigment.a8==255 and minf(pigment.r,minf(pigment.g,pigment.b))>.95,key+" pale suture texel")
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


func _refinement_atlases() -> void:
	var ids := {
		"fusion_parts_wc":["bone_marrow","wolf_fang","leech_fang","frost_touch","volatile_core","web_silk_body",
			"cuirass_heart","rib_heart","plate_beast","rib_venom","combo_silk_heart","combo_shell_silk"],
		"graft_parts_wc":["thorn_shell","giant_heart","venom_sac","iron_plate","keen_eye","soul_siphon"],
		"landmarks_wc":["king","wolf","silk","iron","tomb"],
	}
	for key in ids:
		var fusion: bool = key == "fusion_parts_wc"
		var cols := 4 if fusion else 3
		var img := _texture(key,Vector2i(2048,1536) if fusion else Vector2i(1536,1024),true)
		_ink(img,key)
		check(T.CELLS[key].keys() == ids[key],key+" cell count and order")
		if fusion:
			for p in [Vector2i(512+160,128),Vector2i(512+240,256),Vector2i(1536+160,512+224),
					Vector2i(512+304,1024+96),Vector2i(1024+128,1024+176),Vector2i(1024+128,1024+288)]:
				check(img.get_pixelv(p).a8 == 0,"clear straps, ribs and silk "+str(p))
		for i in (12 if fusion else 6):
			var tile := Rect2i(i%cols*512,floori(float(i)/cols)*512,512,512)
			var used := img.get_region(tile).get_used_rect()
			if i >= ids[key].size():
				check(not used.has_area(),"empty landmark slot")
				continue
			var id: String = ids[key][i]
			var box := Rect2i(T.CELLS[key][id][0])
			check(Rect2i(used.position+tile.position,used.size) == box and tile.encloses(box.grow(9)),
				id+" tight cell inset")
			_region(img,box,key+"/"+id,9)
			if key == "graft_parts_wc" or fusion:
				check(Rect2i(T.graft_region(id)) == box,id+" distinct from inventory")
			var missing := 0
			for x in range(box.position.x,box.end.x):
				for y in range(box.position.y,box.end.y):
					if img.get_pixel(x,y).a8:
						var edge := img.get_pixel(x,y-6)
						missing += int(edge.a8 != 0 or edge.r8+edge.g8+edge.b8 == 0)
						break
			check(missing == 0,id+" vertical six-texel extrusion")


func _decks() -> void:
	for id in T.DESTINATIONS.keys()+["victory_departure"]:
		var route: String = T.DESTINATIONS.get(id,id)
		for wide in [false,true]:
			var deck := T.caravan_deck(id,wide)
			check(deck == T.caravan_deck(route,wide),id+" route key")
			if id != "victory_departure":
				check(deck == T.caravan_deck("migrate_"+route,wide),id+" illustration key")
			var scene: Texture2D = T.scene_texture(id,wide)
			check(scene.resource_path.ends_with(route+("_wide" if wide else "")+".webp"),id+" selected width")
			var c0: Vector2 = deck.center
			var span: Vector2 = deck.span
			var lamp: Vector2 = deck.lantern
			var frame := Rect2(0,0,1,1)
			check(frame.has_point(lamp) and lamp.x < c0.x and deck.dir == 1. and deck.scale > .0
				and span.x > .10 and span.y > .0 and frame.has_point(c0-span*.5)
				and frame.has_point(c0+span*.5),id+" normalized terrace")


func _art() -> void:
	_refinement_atlases()
	_decks()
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
		if key == "units_foe":
			for p in [Vector2i(260,285),Vector2i(309,300),Vector2i(395,283),Vector2i(854,106),
					Vector2i(154,694),Vector2i(167,833),Vector2i(191,753),Vector2i(673,721),Vector2i(1405,789)]:
				check(img.get_pixelv(p).a8 == 0, "clean enemy negative space " + str(p))
			var thrall := img.get_region(Rect2i(T.CELLS.units_foe.bone_thrall[0]))
			check(thrall.get_width() < thrall.get_height()*.55 and thrall.get_height() < 440,
				"compact bare bone marrow minion")
			_ink(img,key)
		if key == "camps_residents_wc":
			check(img.get_pixel(141, 703).a8 == 255, "opaque hood")
			check(not T.CELLS[key].ghost[0].intersects(T.CELLS[key].cart_skeleton[0]), "separate residents")
	var pieces := _texture("bridge_pieces_wc", Vector2i(1536, 1536), true)
	_ink(pieces,"bridge_pieces_wc")
	check(R.CUTS.size() == 63, "complete rig")
	for id in ["foe_spear","foe_axe","foe_helm","foe_hood","foe_spider","foe_wolf_head",
			"foe_wolf_body","foe_wolf_tail","foe_wolf_front","foe_wolf_rear","foe_brute_arm",
			"foe_wolf_thigh","foe_wolf_shoulder","foe_brute_body","brute_arm","brute_body",
			"bat_wing","bat_body","alpha_body","alpha_mane","alpha_tail"]:
		check(R.CUTS.has(id),"layer "+id)
	var prior := []
	for id in R.CUTS:
		var cut: Array = R.CUTS[id]
		_region(pieces, Rect2i(cut[0]), id, 8)
		for box in prior:
			check(not cut[0].grow(8).intersects(box.grow(8)), id + " independent piece")
		prior.append(cut[0])
	var plates := {}
	for key in T.SCENES:
		var size := Vector2i(1800, 772) if key == "hub_20x9" else Vector2i(1600, 900)
		if key.begins_with("victory_departure"):
			size = Vector2i(1600 if key.ends_with("_wide") else 1280,720)
		var scene := _texture(key,size,false)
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
	check(DirAccess.get_files_at(T.DIR).size() == 84, "42 textures with 42 import records")


func _ink(img: Image, key: String) -> void:
	var config := ConfigFile.new()
	check(config.load(T.DIR+key+".png.import") == OK and
		config.get_value("params","mipmaps/generate",false),key+" mipmap import")
	var refinement := key in ["landmarks_wc","graft_parts_wc","fusion_parts_wc"]
	var halo := 0
	var missing := 0
	for y in range(7,img.get_height()-7):
		var last := -8
		for x in range(7,img.get_width()-7):
			var color := img.get_pixel(x,y)
			if color.a8:
				last = x
				var paper := absi(color.r8-11)<6 and absi(color.g8-23)<6 and absi(color.b8-35)<6
				if refinement:
					paper = paper or (absi(color.r8-16)<=6 and absi(color.g8-29)<=6 and absi(color.b8-42)<=6)
				if key == "fusion_parts_wc":
					paper = paper or (absi(color.r8-14)<=6 and absi(color.g8-29)<=6 and absi(color.b8-43)<=6)
					paper = paper or (absi(color.r8-13)<=6 and absi(color.g8-25)<=6 and absi(color.b8-37)<=6)
				if paper:
					if img.get_pixel(x-1,y).a8 == 0 or img.get_pixel(x+1,y).a8 == 0 or (
							refinement and (img.get_pixel(x,y-1).a8 == 0 or img.get_pixel(x,y+1).a8 == 0)):
						halo += 1
			elif x-last <= 6 and color.r8+color.g8+color.b8 == 0:
				missing += 1
	check(halo == 0,key+" navy outline pixels %d" % halo)
	check(missing == 0,key+" missing 6px bleed %d" % missing)


func _contracts() -> void:
	for id in Units.PLAYABLE:
		check(T.CELLS.units_ally.has(id), "ally " + id)
	for id in Units.ENEMIES:
		check(T.CELLS.units_foe.has(id) or T.BOSSES.has(id), "enemy " + id)
	for id in Organs.DEFS:
		check(T.CELLS.organs_wc.has(id), "organ " + id)
		var key := T._graft_key(id)
		check(key in ["fusion_parts_wc","graft_parts_wc","wings_wc"] and T.graft_region(id).has_area(),
			id+" anatomical body material")
	check(T.graft_region("web_silk") == T.CELLS.fusion_parts_wc.web_silk_body[0],"tapered spinneret")
	check(T._graft_key("gold") == "" and T.graft_region("gold") == Rect2(),"never use inventory on body")
	for id in Relics.DEFS:
		check(T.CELLS.relics_wc.has(id), "relic " + id)
	for id in Buildings.NAMES:
		check(T.CELLS.buildings_wc.has(id), "building " + id)
	check(T.unit_region("archer", true).region != T.unit_region("archer").region, "archer roles")
	check(T.unit_region("boss_monarch", true, true).region == T.CELLS.units_boss.boss_monarch_rage[0], "rage")
	check(not R.has_rig("brute") and R.has_rig("boss_iron_colossus"), "distinct giants")
	for id in ["archer","wolf","spider","iron_guard","bone_thrall","skeleton"]:
		check(Actors.uses_rig(id,false),"ally gait "+id)
	for id in ["bone_guard","archer","wolf","enemy_spider","armored","boss_iron_colossus"]:
		check(Actors.uses_rig(id,true),"enemy gait "+id)
	for kind in R.STRIDES:
		var stride: Vector2 = R.STRIDES[kind]
		check(is_equal_approx(R.walk_phase(kind, stride.y, stride.x), .5), kind+" half stride")
		check(is_equal_approx(R.walk_phase(kind, 2*stride.y, stride.x), 0), kind+" cycle")
	for i in 32:
		var phase := i*.01
		var step: Dictionary = R._Pose.jog_foot(false, phase, 108., 1.)
		check(step.plant and absf(step.sole.x+phase*216.-40.5) < .001, "jog planted")
	check(R.walk_phase("skeleton", 131, 367, ["bat_wing"]) == .5, "wing stride")
	_motion_contracts()


func _motion_contracts() -> void:
	var actors := Actors.new()
	var fx := {"clock":.0,"attack":{},"hurt":{},"slam":{},"warnings":{},
		"boss_arrive":{8:.68},"boss_summon_cast":{8:.78}}
	var unit := {"uid":8,"kind":"archer","target":-1,"height":89.,"enemy":true,"organs":[],
		"feet":Vector2.ZERO,"root_until":0,"ready_tick":10,"is_boss":false,"reach":180.,
		"hp":20,"current_max_hp":20,"initial_max_hp":20}
	actors.update_motion([unit],0,.1,fx)
	unit.feet.x += 12.
	actors.update_motion([unit],1,.1,fx)
	check(unit.pose.facing == 1. and unit.pose.move_weight == 1.,"rival follows retreat")
	unit.feet.x -= 150.
	unit.facing_hint = -1.
	actors.update_motion([unit],2,.1,fx)
	check(actors.motion[8].distance == 12. and unit.pose.facing == -1.,"slot jump and facing override")
	unit.feet.x -= 3.
	actors.update_motion([unit],3,.1,fx)
	unit.target = 12
	unit.feet.x += .09
	fx.clock = .15
	actors.update_motion([unit],10,.15,fx)
	check(unit.pose.move_weight == 0. and unit.pose.attack_wind == 1.,"plant before draw")
	fx.attack[8] = .28
	actors.update_motion([unit],11,.1,fx)
	check(unit.pose.released and unit.pose.attack_wind == 0.,"release once event arrives")
	unit.kind = "boss_monarch"
	fx.clock = 0.
	unit.enraged = true
	unit.is_boss = true
	Actors.prepare(unit,[])
	actors.update_motion([unit],12,.1,fx)
	check(is_equal_approx(unit.height,166.*1.08) and unit.pose.cast == 1. and unit.pose.arrival == 1.,
		"boss event clocks and crown height")
	var ash := Actors._root({"pos":Vector2.ZERO,"height":80.,"decay":.5})
	var soul := Actors._root({"pos":Vector2.ZERO,"height":80.,"recycle":.5})
	check(ash.origin.y < 0 and ash.origin.x == 0 and ash.get_rotation() == 0.,"upright decay")
	check(soul.origin.x < 0 and soul.origin.y < 0 and soul.x.length() < .6,"contract homeward")
	_gait_contracts()


func _runner(uid: int, organs: Array) -> Dictionary:
	return {"uid":uid,"kind":"skeleton","target":7,"height":88.,"enemy":false,"organs":organs,
		"feet":Vector2.ZERO,"root_until":0,"ready_tick":0,"is_boss":false,"reach":32.,"speed":60.,
		"hp":20,"current_max_hp":20,"initial_max_hp":20}


func _gait_contracts() -> void:
	for organs in [[],["web_silk"],["bat_wing","web_silk"]]:
		for mode in [[60.,1.,60.],[60.,2.,60.],[60.,.25,60.],[120.,1.,60.],[120.,.25,30.]]:
			var actors := Actors.new()
			var u := _runner(1,organs)
			var fx := Effects.new()
			actors.seed_motion(1,u.feet,13.,Vector2.RIGHT,0.)
			var delta: float = mode[1]/mode[0]
			var rate: float = mode[2]
			var smooth := true
			var phase := R.walk_phase("skeleton",13.,88.,organs)
			for frame in 180:
				u.feet.x = (frame+1)*delta*rate
				fx.advance(delta)
				actors.update_motion([u],0,delta,fx)
				smooth = smooth and u.pose.move_weight == 1. and u.pose.attack_wind == 0. and (
					fposmod(u.pose.walk_phase-phase,1.) > .0005)
				phase = u.pose.walk_phase
			check(smooth and is_equal_approx(actors.motion[1].distance,13.+u.feet.x),"seeded gait "+str(mode))
			fx.advance(.22)
			u.feet.x += 83.
			actors.update_motion([u],4,.22,fx)
			check(phase == u.pose.walk_phase and u.pose.move_weight == 1.,"hitch preserves planted gait")
			actors.paused = true
			actors.update_motion([u],4,0.,fx)
			check(phase == u.pose.walk_phase and u.pose.move_weight == 1.,"freeze on pause")
			actors.paused = false
			u.visual_engaged = true
			u.ready_tick = 5
			fx.advance(.12)
			actors.update_motion([u],5,.12,fx)
			check(phase == u.pose.walk_phase and u.pose.move_weight == 0. and u.pose.attack_wind == 1.,"real contact")
			u.visual_engaged = false
			u.ready_tick = 6
			fx.advance(.15)
			actors.update_motion([u],6,.15,fx)
			check(u.pose.attack_wind == 0. and u.pose.walk_phase == phase,"distant target, no idle stepping")
			u.reach = 150.
			u.target_in_reach = false
			actors.update_motion([u],6,delta,fx)
			check(u.pose.attack_wind == 0.,"ranged unit still out of reach")


# Optional replay: append -- --gait-csv=<path to baseline gait_telemetry.csv>.
# Keep the original interpolated 150 ms speed and unmodified displayed feet.
# Keep the original flags. Count which flagged samples actually move with
# no phase advance or with the legs blended almost entirely to idle.
func _replay_gait(path: String) -> void:
	var file := FileAccess.open(path,FileAccess.READ)
	check(file != null,"telemetry CSV")
	if file == null:
		return
	var columns := file.get_csv_line()
	var idx := {}
	for i in columns.size():
		idx[columns[i]] = i
	var samples := 0
	var totals := {}
	var tracks := {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() != columns.size():
			continue
		var sc := row[idx.scenario]
		var uid := int(row[idx.uid])
		var key := sc+"/"+row[idx.variant]+"/"+str(uid)
		if not tracks.has(key):
			var parts := ["bone_marrow"]
			if row[idx.variant] != "plain":
				parts.append("web_silk")
			if row[idx.variant] == "winged_web":
				parts.append("bat_wing")
			tracks[key] = {"actors":Actors.new(),"u":_runner(uid,parts),"fx":Effects.new(),
				"phase":0.,"streak":0}
		var trace: Dictionary = tracks[key]
		var u: Dictionary = trace.u
		u.feet = Vector2(float(row[idx.feet_x]),float(row[idx.feet_y]))
		u.target = int(row[idx.target])
		u.root_until = int(row[idx.root_until])
		u.ready_tick = int(row[idx.ready_tick])
		u.visual_engaged = int(row[idx.visual_engaged]) != 0
		var tick := int(row[idx.tick])
		var delta := float(row[idx.dt_ms])*.001*float(row[idx.speed_mode].trim_suffix("x"))
		trace.fx.clock = float(row[idx.fx_clock])
		trace.fx.attack.clear()
		if int(row[idx.attack_active]):
			trace.fx.attack[uid] = trace.fx.clock+float(row[idx.attack_hit])*.28
		trace.actors.paused = delta == 0.
		trace.actors.update_motion([u],tick,delta,trace.fx)
		var dp := fposmod(u.pose.walk_phase-trace.phase,1.)
		trace.phase = u.pose.walk_phase
		var flag: bool = delta > 0 and tick >= u.root_until and not u.visual_engaged and (
			float(row[idx.speed_150ms]) >= 15. and (u.pose.move_weight < .25 or absf(dp) < .0005))
		var moving := float(row[idx.step_dist_px]) > .000001
		trace.streak = trace.streak+1 if flag else 0
		var tally: Dictionary = totals.get_or_add(sc,{"before":0,"window":0,"moved":0,"was_sliding":0,"sliding":0})
		tally.before += int(row[idx.sliding_flag])
		tally.window += int(trace.streak >= 3)
		tally.moved += int(trace.streak >= 3 and moving)
		tally.was_sliding += int(moving and int(row[idx.sliding_flag]) == 1 and (
			float(row[idx.move_weight]) < .25 or float(row[idx.delta_phase]) == 0.))
		tally.sliding += int(trace.streak >= 3 and moving and (u.pose.move_weight < .25 or dp == 0.))
		samples += 1
	print("GAIT samples=",samples," tracks=",tracks.size())
	for sc in totals:
		print("GAIT ",sc," ",totals[sc])
		check(totals[sc].sliding == 0,sc+" frozen or low-weight moving frames")
	check(samples == 41082 and totals.size() == 13,"baseline sample coverage")


# Run actual draw callbacks on the dummy canvas too. This catches script
# errors in poses that source-pixel and gait checks alone cannot exercise.
var drew_poses := false
var drawn_layers := []


func _record_layer(_canvas: CanvasItem, layer: String, anchors: Dictionary) -> void:
	drawn_layers.append(layer)
	check(anchors.chest is Transform2D and anchors.near_arm is Transform2D,layer+" transforms")


# Measure the actual transformed plate corners even under the dummy driver.
class FrameProbe extends R._Pose:
	var box := Rect2()
	var submitted := []

	func cut(id: String, src: Vector2, dst: Vector2, ang := 0.0, sz := Vector2.ONE, _col := Color.WHITE):
		submitted.append(id)
		var rect: Rect2 = CUTS[id][1]
		rect.position -= src
		var bounds := world*Transform2D(ang,sz,0,dst)*rect
		box = box.merge(bounds) if box.has_area() else bounds

	func layer(id: String):
		submitted.append(id)


func _portrait_frames() -> void:
	var probe := FrameProbe.new()
	for kind in Units.PLAYABLE:
		for id in Actors.PARTS+["full"]:
			var organs: Array = Actors.PARTS if id == "full" else [id]
			var mounts := Actors._mounts(kind,organs)
			if mounts.is_empty():
				continue
			var part := T.unit_region(kind)
			var pose := {"pos":Vector2.ZERO,"height":1.,"enemy":false,"organs":organs,"mounts":mounts,
				"time":.0,"walk_phase":.0,"move_weight":.0,"attack_hit":.0,"attack_wind":.0,"hurt":.0,
				"graft_bounds":Rect2(0,-.5,0,0)}
			Actors._body_wc(c,kind,pose,part)
			var frame := Actors._frame(kind,mounts,part)
			check(frame.encloses(pose.graft_bounds),kind+" "+id+" fits card "+str(pose.graft_bounds)+" in "+str(frame))
		if not R.has_rig(kind):
			continue
		for organs in [[],["bat_wing"]]:
			probe.box = Rect2()
			probe.render(c,kind,{"pos":Vector2.ZERO,"height":1.,"organs":organs})
			var frame := Actors._frame(kind,Actors._mounts(kind,organs),T.unit_region(kind))
			check(frame.encloses(probe.box),kind+" fits card "+str(probe.box)+" in "+str(frame))
			c.draw_set_transform(Vector2.ZERO)
	for kind in ["skeleton","archer","iron_guard"]:
		var torso := Actors._torso(kind,["giant_heart"],false)
		probe.submitted.clear()
		probe.render(c,kind,{"height":96.,"anchors":{},"torso":torso,"draw_layer":_record_layer,"attack_wind":.85})
		var layers := probe.submitted
		check(layers.count("torso") == 1 and "ribs" not in layers and "cuirass" not in layers,
			kind+" once-only replacement")
		var front := "steel_arm" if kind == "iron_guard" else "upper_arm"
		check(layers.rfind(front) > layers.find("torso"),kind+" near arm passes over graft")
		if kind == "archer":
			check(layers.find(front) > layers.find("torso"),"bow arm passes over expanded ribs")
		if kind == "iron_guard":
			check(layers.find("pauldron") > layers.find("torso"),"steel shoulder in front")
		c.draw_set_transform(Vector2.ZERO)
	for membrane in [false,true]:
		probe.submitted.clear()
		probe.render(c,"skeleton",{"height":96.,"organs":["bat_wing"],"move_weight":1.,"walk_phase":.4,
			"variants":{"bat_wing":"arm_membrane" if membrane else "back"}})
		check(probe.submitted.count("wing") == (0 if membrane else 2),"arm web replaces both dorsal cuts")
		c.draw_set_transform(Vector2.ZERO)
	var opts := {"bat_wing":"arm_membrane","web_silk":"wrist","keen_eye":"palm"}
	var ids := ["bat_wing","web_silk","keen_eye"]
	for step in 8:
		var pose := {"height":1.,"organs":ids,"mounts":ids,"variants":opts,
			"move_weight":0. if step == 0 else 1.,"walk_phase":step/8.,
			"attack_wind":1. if step == 6 else 0.,"attack_hit":.64 if step == 7 else 0.}
		probe.box = Rect2()
		probe.render(c,"skeleton",pose)
		if step == 0:
			var frame := Actors._frame("skeleton",ids,T.unit_region("skeleton"),opts)
			check(frame.encloses(probe.box),"spread arms fit portrait")
		check(probe.nearhand.x > probe.head.x + 85 and probe.bones[1].y > probe.head.y + 10,
			"leading arm clears the jaw and eye sockets")
		check(probe.nearhand.x - probe.far_wing[2].x > 210,"both wrists stretch the membranes")
		c.draw_set_transform(Vector2.ZERO)


func _transplant_pose(kind: String, organs: Array, chosen := {}) -> Dictionary:
	var pose := {"pos":Vector2(250,250),"height":153.,"organs":organs,"time":1.3,
		"enemy":false,"move_weight":.71,"walk_phase":.21,"attack_hit":.0,
		"attack_wind":.8,"hurt":.13,"mounts":Actors._mounts(kind,organs),
		"variants":Actors.resolved_variants(kind,organs,chosen)}
	Actors._body_wc(c,kind,pose,T.unit_region(kind))
	return pose


func _nested_draw(canvas: CanvasItem, layer: String, sockets: Dictionary) -> void:
	if layer == "back":
		var before: Transform2D = sockets.chest
		Actors.draw_portrait(canvas,"skeleton",["giant_heart"],Rect2(0,0,72,72))
		Actors.draw_portrait(canvas,"archer",["iron_plate"],Rect2(0,0,72,72))
		check(before == sockets.chest,"nested pose preserves outer transform")


func _grafts() -> void:
	_portrait_frames()
	var box := Rect2(0,0,128,128)
	for id in Organs.DEFS:
		T.draw_graft_wc(c,id,box)
	for kind in Units.PLAYABLE:
		var organs := Actors.PARTS.duplicate()
		for id in Actors.PARTS:
			if id == Units.DEFS[kind].native:
				continue
			var single := _transplant_pose(kind,[id])
			check(single.graft_points.has(id) and single.graft_points[id].is_finite(),kind+" socket "+id)
			Actors.draw_portrait(c,kind,[id],box)
			Actors.draw_live_preview(c,kind,[id],box,1.,.8,[id],1.)
		var combo := _transplant_pose(kind,organs)
		organs.reverse()
		var reverse := _transplant_pose(kind,organs)
		check(combo.graft_points == reverse.graft_points and combo.mounts == reverse.mounts
			and combo.mounts.size() == 12,kind+" canonical order")
		for count in range(6,12):
			var loaded: Array = combo.mounts.slice(0,count)
			var partial := _transplant_pose(kind,loaded)
			loaded.reverse()
			var rooted := true
			for id in loaded:
				rooted = rooted and partial.graft_points.has(id) and (
					partial.graft_points[id].distance_to(partial.pos) < 1.45*partial.height)
			check(rooted and partial.graft_points == _transplant_pose(kind,loaded).graft_points,kind+" overload "+str(count))
		for id in combo.mounts:
			check(combo.graft_points.has(id) and combo.graft_points[id].distance_to(combo.pos) < 1.45*combo.height,
				kind+" anchored under overload "+id)
		check(not combo.has("draw_layer") and not combo.has("anchors"),kind+" released layer callback")
		var plain := _transplant_pose(kind,[Units.DEFS[kind].native])
		check(not plain.has("anchors") and not plain.has("graft_points"),kind+" no extra sockets")
	var duo := _transplant_pose("skeleton",["web_silk","thorn_shell"])
	check(duo.shell_silk and duo.graft_points.thorn_shell.y+12 < duo.graft_points.web_silk.y,
		"separate shell and emitter in one hood")
	var solo := _transplant_pose("skeleton",["web_silk"])
	check(not solo.shell_silk and solo.graft_points.has("web_silk") and not solo.graft_points.has("thorn_shell"),
		"removing the shell restores the standalone spinneret")
	for kind in ["skeleton","archer"]:
		var hammock := _transplant_pose(kind,["giant_heart","web_silk"])
		check(hammock.torso == "combo_silk_heart" and hammock.graft_points.has("web_silk"),kind+" silk hammock")
		check(_transplant_pose(kind,["giant_heart"]).torso == "rib_heart",kind+" detach silk restores heart")
		check(_transplant_pose(kind,["venom_sac"]).torso == "rib_venom",kind+" gland in ribs")
		var outer := {"pos":Vector2.ZERO,"height":70.,"enemy":false,"draw_layer":_nested_draw,"anchors":{}}
		Actors._body_wc(c,kind,outer,T.unit_region(kind))
	check(_transplant_pose("iron_guard",["giant_heart"]).torso == "cuirass_heart","open breastplate")
	_variants()
	check(Actors._shared_batch.canvas == null and R._shared_pose.canvas == null,"render slots released")
	for i in 3:
		T.thin_plate(c,box)
		T.parchment_card(c,box,true)
		var n := T._style_cache.size()
		T.parchment_card(c,box,true)
		T.thin_plate(c,box)
		check(T._style_cache.size() == n,"cached parchment and plate")
	_graft_events()


func _variants() -> void:
	var options := {"web_silk":"wrist","bat_wing":"arm_membrane","keen_eye":"palm"}
	var ids := ["bone_marrow","giant_heart","web_silk","keen_eye","thorn_shell","bat_wing"]
	var visible := Actors.available_variants("skeleton",ids)
	check(visible.size() == 3 and visible[0].organ == "web_silk","three designed variants")
	for kind in Units.PLAYABLE:
		check(Actors.available_variants(kind,[Units.DEFS[kind].native]).is_empty(),kind+" no native variant")
		if kind != "skeleton":
			check(Actors.available_variants(kind,Actors.PARTS).is_empty(),kind+" no empty options")
	var defaults := {"web_silk":"back","bat_wing":"back","keen_eye":"brow"}
	check(Actors.resolved_variants("skeleton",ids,{"web_silk":"invalid"}) == defaults,"default fixed choices")
	check(Actors.resolved_variants("skeleton",["keen_eye"],options) == {"keen_eye":"palm"},"installed only")
	var chosen := _transplant_pose("skeleton",ids,options)
	check(chosen.torso == "rib_heart" and not chosen.shell_silk,"wrist clears both dorsal composites")
	ids.reverse()
	check(visible == Actors.available_variants("skeleton",ids),"stable option order")
	check(chosen.graft_points == _transplant_pose("skeleton",ids,options).graft_points,"variant order independence")
	var base := _transplant_pose("skeleton",ids)
	check(base.torso == "combo_silk_heart" and base.shell_silk,"both silk structures retained")
	var hood := _transplant_pose("skeleton",["thorn_shell","web_silk","bat_wing","keen_eye"])
	check(hood.graft_points.web_silk == base.graft_points.web_silk,"hood feeds thread when hammock is also present")
	var detachable := ["giant_heart","web_silk","thorn_shell"]
	var start := _transplant_pose("skeleton",detachable)
	detachable.erase("web_silk")
	var removed := _transplant_pose("skeleton",detachable)
	check(not removed.shell_silk and removed.torso == "rib_heart" and not removed.graft_points.has("web_silk"),
		"remove web from both structures")
	detachable.append("web_silk")
	check(start.graft_points == _transplant_pose("skeleton",detachable).graft_points,"exact reinstall")
	for id in options:
		check(chosen.graft_points[id].distance_to(base.graft_points[id]) > 5.,id+" changed visual origin")
		var rect := Rect2(0,0,200,220)
		Actors.draw_portrait(c,"skeleton",[id],rect,false,false,options)
		Actors.draw_live_preview(c,"skeleton",[id],rect,1.2,.7,[id],1.,options)
	var actors := Actors.new()
	var fx := Effects.new()
	var u := _runner(1,ids)
	u.merge({"x":.0,"y":.0,"is_summoned_minion":false,"slow_until":0,"poison_until":0,"stable_ticks_left":10})
	Actors.prepare(u,[])
	actors.set_visual_variants({Actors.Profile.creation_key("skeleton",ids):options})
	fx.remember([u,{"uid":7,"x":240.,"y":100.}])
	fx.consume([{"type":"hit","uid":1,"tick":1,"target":7},{"type":"web_root","uid":1,"tick":1,"target":7}])
	var last := Vector2.INF
	for i in 2:
		actors.update_motion([u],1,.06,fx)
		actors.render_army(c,[u],1,fx)
		var nozzle := fx._silk_origin(1,Vector2.INF,Vector2.ZERO)
		check(u.pose.variants == options and nozzle == u.graft_points.web_silk and nozzle != last,"moving wrist origin")
		check(nozzle.distance_to(u.graft_points.keen_eye) < u.height*.16,"palm and wrist on near hand")
		fx.draw(c,func(p): return p,Rect2(-240,-240,640,480))
		last = nozzle
		fx.advance(.06)
	actors.set_visual_variants({})
	actors.render_army(c,[u],1,fx)
	check(u.pose.variants.is_empty() and u.pose.shell_silk,"restore default without advancing time")


func _graft_events() -> void:
	var fx := Effects.new()
	var actors := Actors.new()
	var u := {"uid":1,"kind":"skeleton","target":2,"height":88.,"enemy":false,"organs":Actors.PARTS,
		"feet":Vector2(100,160),"x":100.,"y":160.,"root_until":0,"ready_tick":10,"is_boss":false,
		"is_summoned_minion":false,"slow_until":0,"poison_until":0,"stable_ticks_left":10}
	Actors.prepare(u,[])
	var target := {"uid":2,"x":250.,"y":160.}
	fx.remember([u,target])
	var state := {"distance":.0,"weight":.0,"dir":Vector2.RIGHT}
	var triggers := {"web_root":["web_silk",.42],"thorn_reflect":["thorn_shell",.38],
		"plate_block":["iron_plate",.36],"poison_apply":["venom_sac",.42],
		"siphon_heal":["soul_siphon",.48],"leech_heal":["leech_fang",.42],"frost_apply":["frost_touch",.38]}
	for event in triggers:
		fx.consume([{"type":"hit","uid":1,"tick":3,"target":2},{"type":event,"uid":1,"tick":3,"target":2}])
		var pose := Actors.pose_for(u,3,state,fx)
		var organ: String = triggers[event][0]
		check(pose.graft_organ == organ and is_equal_approx(pose.graft_pulse,1.),event+" triggered")
		u.pose = pose
		actors.render_army(c,[u],3,fx)
		check(fx.last_seen[1].graft_points.has("jaw"),event+" measured jaw")
		if event == "poison_apply":
			check(fx.pool.any(func(f): return f.get("type") == "poison_apply" and f.source == 1),
				"poison gland source")
		check(fx._socket(1,organ,Vector2.INF) == pose.graft_points[organ],event+" canvas point")
		fx.draw(c,func(p): return p,Rect2(0,0,640,480))
		fx.advance(triggers[event][1]-.001)
		check(fx.graft_pulse.has(1),event+" retained")
		fx.advance(.002)
		check(fx.graft_pulse.is_empty(),event+" expired")


func _smoke_poses() -> void:
	_grafts()
	for kind in Units.PLAYABLE + Units.ENEMIES + ["bone_thrall"]:
		for enemy in [false,true]:
			if enemy and kind not in Units.ENEMIES:
				continue
			if not enemy and kind not in Units.PLAYABLE and kind != "bone_thrall":
				continue
			var part := T.unit_region(kind,enemy,kind == "boss_monarch")
			var p := {"pos":Vector2(150,180),"height":100.,"organs":[],"time":.28,
				"enemy":enemy,"move_weight":.81,"walk_phase":.23,"attack_hit":.0,
				"attack_wind":.9,"hurt":.24,"arrival":.1,"cast":.56,"enraged":true}
			if Actors.uses_rig(kind,enemy):
				p.anchors = {}
				drawn_layers.clear()
				p.draw_layer = _record_layer
			Actors._body_wc(c,kind,p,part)
			if p.has("anchors"):
				check(drawn_layers.size() == 4 and drawn_layers[0] == "back" and
					drawn_layers[1] == "chest" and "head" in drawn_layers and "pre_near_arm" in drawn_layers,
					kind+" graft layers")
				p.erase("draw_layer")
				for bone in ["hip","chest","head","jaw","brow","back","near_arm"]:
					check(p.anchors.has(bone) and p.anchors[bone].is_finite(),kind+" socket "+bone)
			p.attack_wind = .0
			p.attack_hit = .91
			p.move_weight = .0
			p.facing = 1. if enemy else -1.
			Actors._body_wc(c,kind,p,part)
			if p.has("body_xf"):
				check(p.body_xf.determinant() < 0,kind+" reversed painting")
			for reason in ["kill","despawn","recycle"]:
				Actors._exit(c,{"pose":p.duplicate(),"kind":kind,"part":part,"start":.0,"duration":1.,
					"reason":reason,"mode":"dead" if reason == "kill" else "decay"},.49)
	drew_poses = true


func _run() -> void:
	var log_hook := Log.new()
	OS.add_logger(log_hook)
	_art()
	_contracts()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gait-csv="):
			_replay_gait(arg.trim_prefix("--gait-csv="))
	root.add_child(c)
	c.draw.connect(_smoke_poses,CONNECT_ONE_SHOT)
	c.queue_redraw()
	await process_frame
	await process_frame
	check(drew_poses,"canvas pose callbacks completed")
	root.remove_child(c)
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
		for j in 5:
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
	for i in 25:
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
		elif row >= 3:
			kind = ["bone_guard","armored","archer","wolf","enemy_spider"][step]
			p.enemy = true
			p.height = [262,250,294,179,207][step]
			p.attack_wind = float(row == 3)
			p.attack_hit = float(row == 4)
			p.move_weight = 0.
			p.pos.x += 48
			label = kind.to_upper()+("   /   WIND" if row == 3 else "   /   HIT")
		c.draw_rect(Rect2(x, y, 498, 548), Color("182536"))
		c.draw_line(Vector2(x+24, y+475), Vector2(x+476, y+475), T.HAIRLINE, 2)
		R.draw_unit(c, kind, p)
		_label(label, x+28, y+525, T.GOLD if row == 2 else T.CREAM)
	_label("BRIDGE     /     03    +    04    /    RIVALS", 28, 2791, T.MUTED)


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
