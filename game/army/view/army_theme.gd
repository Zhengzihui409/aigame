extends RefCounted
const CELLS := {
	"units_ally": {
		"skeleton": [Rect2(127, 20, 257, 472), Vector2(136.2, 471)],
		"spider": [Rect2(532, 78, 472, 356), Vector2(236.0, 356)],
		"archer": [Rect2(1085, 20, 390, 472), Vector2(128.7, 470)],
		"wolf": [Rect2(20, 620, 472, 296), Vector2(236.0, 296)],
		"bat": [Rect2(532, 600, 472, 336), Vector2(236.0, 336)],
		"iron_guard": [Rect2(1060, 532, 439, 472), Vector2(219.5, 471)],
		"brute": [Rect2(61, 1044, 390, 472), Vector2(195.0, 471)],
		"necromancer": [Rect2(540, 1044, 455, 472), Vector2(209.3, 471)],
		"wraith": [Rect2(1049, 1044, 461, 472), Vector2(230.5, 472)],
	},
	"units_foe": {
		"bone_guard": [Rect2(20, 27, 472, 457), Vector2(316.2, 456)],
		"armored": [Rect2(532, 30, 472, 452), Vector2(295.0, 452)],
		"wolf": [Rect2(1044, 77, 472, 358), Vector2(221.8, 358)],
		"archer": [Rect2(20, 535, 472, 466), Vector2(278.5, 466)],
		"enemy_spider": [Rect2(532, 589, 472, 357), Vector2(231.3, 356)],
		"enemy_brute": [Rect2(1051, 532, 458, 472), Vector2(242.7, 472)],
		"enemy_mage": [Rect2(23, 1044, 465, 472), Vector2(279.0, 472)],
		"enemy_wraith": [Rect2(532, 1055, 472, 450), Vector2(236.0, 450)],
		"bone_thrall": [Rect2(1177, 1075, 205, 410), Vector2(108.7, 409)],
	},
	"units_boss": {
		"boss_alpha_wolf": [Rect2(20, 39, 472, 433), Vector2(254.9, 433)],
		"boss_broodmother": [Rect2(532, 87, 472, 337), Vector2(236.0, 336)],
		"boss_iron_colossus": [Rect2(1073, 20, 413, 472), Vector2(206.5, 471)],
		"boss_crypt_lich": [Rect2(23, 532, 466, 472), Vector2(274.9, 471)],
		"boss_monarch": [Rect2(663, 532, 210, 472), Vector2(105.0, 472)],
		"boss_monarch_rage": [Rect2(1093, 532, 373, 472), Vector2(186.5, 472)],
		"pup": [Rect2(20, 1097, 472, 365), Vector2(236.0, 365)],
		"hatchling": [Rect2(532, 1121, 472, 317), Vector2(236.0, 316)],
		"shade": [Rect2(1044, 1074, 472, 411), Vector2(236.0, 411)],
	},
	"buildings_wc": {
		"hall": [Rect2(43, 20, 426, 472), Vector2(213.0, 472)],
		"workshop": [Rect2(532, 61, 472, 390), Vector2(236.0, 390)],
		"barrack": [Rect2(1054, 20, 452, 472), Vector2(226.0, 471)],
		"mine": [Rect2(20, 556, 472, 424), Vector2(236.0, 424)],
		"altar": [Rect2(532, 579, 472, 378), Vector2(236.0, 378)],
		"morgue": [Rect2(1044, 543, 472, 449), Vector2(236.0, 449)],
		"furnace": [Rect2(56, 1044, 399, 472), Vector2(199.5, 472)],
		"empty": [Rect2(532, 1144, 472, 272), Vector2(236.0, 272)],
		"gate": [Rect2(1070, 1044, 419, 472), Vector2(209.5, 472)],
	},
	"camps_residents_wc": {
		"barrack": [Rect2(30, 20, 451, 472), Vector2(225.5, 472)],
		"keep": [Rect2(541, 20, 454, 472), Vector2(227.0, 472)],
		"residents": [Rect2(20, 618, 472, 299), Vector2(236.0, 299)],
		"ghost": [Rect2(20, 630, 243, 244), Vector2(121.5, 244)],
		"cart_skeleton": [Rect2(268, 618, 224, 299), Vector2(127.7, 299)],
		"bastion": [Rect2(534, 532, 467, 472), Vector2(233.5, 472)],
	},
	"structures_wc": {
		"gatehouse_intact": [Rect2(20, 25, 472, 462), Vector2(236.0, 462)],
		"camp_ruin_wood": [Rect2(532, 95, 472, 322), Vector2(236.0, 322)],
		"keep_ruin_stone": [Rect2(20, 576, 472, 384), Vector2(236.0, 383)],
		"gatehouse_breached": [Rect2(532, 551, 472, 434), Vector2(236.0, 434)],
	},
	"organs_wc": {
		"bone_marrow": [Rect2(12, 17, 232, 221), Vector2(116.0, 221)],
		"web_silk": [Rect2(268, 13, 232, 229), Vector2(116.0, 227)],
		"wolf_fang": [Rect2(531, 12, 217, 232), Vector2(108.5, 232)],
		"bat_wing": [Rect2(780, 36, 232, 183), Vector2(116.0, 183)],
		"iron_plate": [Rect2(28, 268, 200, 232), Vector2(100.0, 232)],
		"keen_eye": [Rect2(268, 282, 232, 204), Vector2(116.0, 204)],
		"giant_heart": [Rect2(524, 275, 232, 218), Vector2(116.0, 218)],
		"venom_sac": [Rect2(807, 268, 178, 232), Vector2(89.0, 232)],
		"leech_fang": [Rect2(35, 524, 185, 232), Vector2(92.5, 232)],
		"thorn_shell": [Rect2(268, 525, 232, 229), Vector2(116.0, 229)],
		"soul_siphon": [Rect2(565, 524, 150, 232), Vector2(75.0, 230)],
		"frost_touch": [Rect2(804, 524, 183, 232), Vector2(91.5, 232)],
		"volatile_core": [Rect2(13, 780, 230, 232), Vector2(115.0, 232)],
		"gold": [Rect2(268, 810, 232, 171), Vector2(116.0, 171)],
		"soul": [Rect2(568, 780, 143, 232), Vector2(71.5, 231)],
		"blueprint": [Rect2(780, 783, 232, 226), Vector2(116.0, 226)],
	},
	"relics_wc": {
		"empty_coffin_drum": [Rect2(12, 16, 232, 224), Vector2(116.0, 224)],
		"stitch_needle": [Rect2(290, 12, 188, 232), Vector2(94.0, 232)],
		"soul_bell": [Rect2(544, 12, 191, 232), Vector2(95.5, 232)],
		"lantern_path": [Rect2(27, 268, 202, 232), Vector2(101.0, 232)],
		"blank_deed": [Rect2(273, 268, 222, 232), Vector2(111.0, 232)],
		"vigil_candle": [Rect2(561, 269, 158, 231), Vector2(79.0, 231)],
		"shield": [Rect2(60, 524, 136, 232), Vector2(68.0, 232)],
		"map": [Rect2(268, 545, 232, 190), Vector2(116.0, 190)],
		"hourglass": [Rect2(566, 524, 148, 232), Vector2(74.0, 232)],
	},
	"wings_wc": {
		"bat_wing": [Rect2(20, 290, 472, 442), Vector2(236.0, 441)],
		"web_silk": [Rect2(532, 351, 472, 321), Vector2(236.0, 321)],
	},
	"graft_parts_wc": {
		"thorn_shell": [Rect2(20, 29, 472, 453), Vector2(236.0, 453)],
		"giant_heart": [Rect2(581, 20, 373, 472), Vector2(186.5, 472)],
		"venom_sac": [Rect2(1082, 20, 396, 472), Vector2(198.0, 472)],
		"iron_plate": [Rect2(51, 532, 410, 472), Vector2(205.0, 472)],
		"keen_eye": [Rect2(532, 538, 472, 460), Vector2(236.0, 460)],
		"soul_siphon": [Rect2(1054, 532, 451, 472), Vector2(225.5, 472)],
	},
	"landmarks_wc": {
		"king": [Rect2(20, 29, 472, 453), Vector2(236.0, 453)],
		"wolf": [Rect2(532, 62, 472, 388), Vector2(236.0, 388)],
		"silk": [Rect2(1044, 35, 472, 441), Vector2(236.0, 440)],
		"iron": [Rect2(20, 542, 472, 452), Vector2(236.0, 451)],
		"tomb": [Rect2(532, 559, 472, 418), Vector2(236.0, 418)],
	},
	"fusion_parts_wc": {
		"bone_marrow": [Rect2(20, 42, 472, 428), Vector2(236.0, 428)],
		"wolf_fang": [Rect2(532, 73, 472, 365), Vector2(236.0, 364)],
		"leech_fang": [Rect2(1044, 53, 472, 406), Vector2(236.0, 405)],
		"frost_touch": [Rect2(1556, 57, 472, 397), Vector2(236.0, 397)],
		"volatile_core": [Rect2(30, 532, 451, 472), Vector2(225.5, 470)],
		"web_silk_body": [Rect2(532, 573, 472, 389), Vector2(236.0, 378)],
		"cuirass_heart": [Rect2(1060, 532, 439, 472), Vector2(219.5, 472)],
		"rib_heart": [Rect2(1570, 532, 444, 472), Vector2(222.0, 472)],
		"plate_beast": [Rect2(20, 1150, 472, 260), Vector2(236.0, 260)],
		"rib_venom": [Rect2(567, 1044, 401, 472), Vector2(200.5, 471)],
		"combo_silk_heart": [Rect2(1079, 1044, 402, 472), Vector2(201.0, 472)],
		"combo_shell_silk": [Rect2(1556, 1070, 472, 420), Vector2(236.0, 420)],
	},
}

## Shared palette, fonts and paint helpers. Atlas regions and feet above are
## generated by pack_v11_art.py. All measurements are unscaled pixels.
const INK := Color("0c131d")
const SLATE_GLASS := Color("0c1420cc")
const SLATE_SOFT := Color("131e2dcc")
const HAIRLINE := Color("5b6f84a8")
const PARCHMENT := Color("dcd0b8")
const PARCHMENT_EDGE := Color("8f7c5c")
const PARCHMENT_INK := Color("221d17")
const WOOD := Color("261d17e6")
const WOOD_EDGE := Color("6b543f")
const GOLD := Color("dfb972")
const ICE := Color("7dddf2")
const DANGER := Color("d85d56")
const CREAM := Color("ece4d4")
const MUTED := Color("9eb0c0")
const SANS := preload("res://art/type/watch-sans.otf")
const SERIF := preload("res://art/type/watch-serif.otf")
const DIR := "res://army/art/v11/"
const BOSSES := {
	"boss_alpha_wolf": "howl", "boss_broodmother": "queen",
	"boss_iron_colossus": "colossus", "boss_crypt_lich": "lich", "boss_monarch": "monarch",
}
const DESTINATIONS := {
	"n0": "crossing", "n1a": "wolf", "n1b": "silk",
	"n2a": "iron", "n2b": "tomb", "n3": "king",
}
const SCENES := ["battle_valley", "citadel_courtyard", "forge_room", "hub_16x9", "hub_20x9", "world_map", "fog_map",
	"victory_departure", "victory_departure_wide"]
# Lamp pixels for both widths, buildable span and arch in 720p pixels,
# building height multiplier. The wider plate moves, never scales the animal.
const CARAVAN_DECK := {
	"crossing": [Vector2(258,256), Vector2(427,268), Vector2(306,23), 1.13],
	"wolf": [Vector2(381,373), Vector2(544,379), Vector2(213,15), .76],
	"silk": [Vector2(299,259), Vector2(467,263), Vector2(276,23), 1.09],
	"iron": [Vector2(259,238), Vector2(422,240), Vector2(229,16), .81],
	"tomb": [Vector2(355,293), Vector2(514,293), Vector2(234,16), .83],
	"king": [Vector2(231,283), Vector2(406,299), Vector2(268,21), 1.04],
	"victory_departure": [Vector2(347,232), Vector2(507,232), Vector2(260,20), 1.0],
}
const BUTTONS := {
	"primary": [GOLD, Color("ffe2a1"), INK],
	"thin": [SLATE_GLASS, HAIRLINE, CREAM],
	"ice": [Color("183847eb"), ICE, ICE],
	"danger": [Color("471f26ef"), DANGER, Color("ffb3a3")],
	"off": [Color("141c24be"), Color("41506280"), Color("748193")],
}
const SHADOW := Color("10151cb0")
const DIM := Color("858b9bc0")
# Resource lifetimes only. No node, clock, RNG or simulation reference.
static var _atlases := {}
static var _illustrations := {}
static var _style_cache := {}


static func _plate_style(fill: Color, edge: Color, radius: int, kind := 0) -> StyleBoxFlat:
	var key := Vector4i(fill.to_rgba32(), edge.to_rgba32(), radius, kind)
	var cached: StyleBoxFlat = _style_cache.get(key)
	if cached != null:
		return cached
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.bg_color = fill
	style.set_border_width_all(1)
	style.border_color = edge
	style.draw_center = kind != 2
	if kind == 1:
		style.shadow_color = SHADOW
		style.shadow_size = 4
		style.shadow_offset = Vector2(1, 3)
	_style_cache[key] = style
	return style


static func thin_plate(canvas: CanvasItem, rect: Rect2, fill := SLATE_GLASS, edge := HAIRLINE, radius := 10) -> void:
	canvas.draw_style_box(_plate_style(fill, edge, radius), rect)


static func parchment_card(canvas: CanvasItem, rect: Rect2, highlight := false, radius := 10) -> void:
	var edge := GOLD if highlight else PARCHMENT_EDGE
	canvas.draw_style_box(_plate_style(PARCHMENT, edge, radius, 1), rect)
	for i in range(1, 6):
		var shade := _plate_style(Color.TRANSPARENT, Color(PARCHMENT_EDGE, .23/i), maxi(0, radius-i), 2)
		canvas.draw_style_box(shade, rect.grow(-i))
	var pad := float(radius)+3
	var inside := rect.grow(-pad)
	if not inside.has_area():
		return
	# Sparse foxing and torn fibers, stable when the card moves or is paused.
	for i in 38:
		var pos := inside.position + inside.size * Vector2(fposmod(i*.618, 1), fposmod(i*.437, 1))
		canvas.draw_line(pos, pos+Vector2(i%5+1, -.6), Color(PARCHMENT_EDGE, .16), 1, true)
	for x in [inside.position.x, inside.end.x]:
		var p := Vector2(x, inside.position.y)
		var ink := PARCHMENT_INK if highlight else PARCHMENT_EDGE
		canvas.draw_line(p-Vector2(4, 0), p+Vector2(4, 0), ink, 1, true)
		canvas.draw_line(p-Vector2(0, 5), p+Vector2(0, 5), ink, 1, true)
		canvas.draw_circle(p, 1.6, GOLD if highlight else ink)


static func wood_plate(canvas: CanvasItem, rect: Rect2, radius := 10) -> void:
	thin_plate(canvas, rect, WOOD, WOOD_EDGE, radius)
	var box := rect.grow(-maxi(radius, 6))
	if not box.has_area():
		return
	for i in 23:
		var p := box.position + Vector2(fposmod(.41*i, .65), fposmod(.739*i, 1))*box.size
		var length := box.size.x*(.08+fposmod(i*.114, .26))
		var grain := PackedVector2Array([p, p+Vector2(length*.46, sin(i)*1.7), p+Vector2(length, 0)])
		canvas.draw_polyline(grain, Color(WOOD_EDGE, .20), 1, true)
	for p in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y)]:
		canvas.draw_circle(p, 2.2, WOOD_EDGE)


static func btn(canvas: CanvasItem, rect: Rect2, label: String, font: Font, style := "thin",
		font_size := 19, hover := false) -> void:
	var colors: Array = BUTTONS.get(style, BUTTONS.thin)
	var fill: Color = colors[0]
	if hover and style != "off":
		fill = fill.lightened(.12)
	thin_plate(canvas, rect, fill, colors[1], 7)
	var baseline := rect.get_center().y + (font.get_ascent(font_size)-font.get_descent(font_size))*.5
	canvas.draw_string(font, Vector2(rect.position.x, roundf(baseline)), label,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, colors[2])


static func cover_region(tex: Texture2D, rect: Rect2) -> Rect2:
	var image_size := tex.get_size()
	var zoom := rect.size / image_size
	var crop := rect.size / maxf(zoom.x, zoom.y)
	return Rect2((image_size-crop)*.5, crop)


static func draw_cover(canvas: CanvasItem, tex: Texture2D, rect: Rect2) -> void:
	if tex == null or not rect.has_area():
		return
	canvas.draw_texture_rect_region(tex, rect, cover_region(tex, rect))


static func atlas(key: String) -> Texture2D:
	if not CELLS.has(key):
		return null
	if not _atlases.has(key):
		_atlases[key] = load(DIR + key + ".png")
	return _atlases[key]


static func _illustration(key: String) -> Texture2D:
	# Canvas draw commands hold RIDs. Keep every texture used in this frame
	# alive through submission, even on a contact sheet with twenty paintings.
	var frame := Engine.get_frames_drawn()
	if not _illustrations.has(key):
		for old in _illustrations.keys():
			if _illustrations.size() < 6:
				break
			if _illustrations[old].frame < frame-1:
				_illustrations.erase(old)
		_illustrations[key] = {"texture": load(DIR + key + ".webp")}
	_illustrations[key].frame = frame
	return _illustrations[key].texture


static func unit_region(kind: String, enemy := false, enraged := false) -> Dictionary:
	var key := "units_ally"
	if CELLS.units_boss.has(kind):
		key = "units_boss"
		if kind == "boss_monarch" and enraged:
			kind = "boss_monarch_rage"
	elif CELLS.units_foe.has(kind) and (enemy or not CELLS.units_ally.has(kind)):
		key = "units_foe"
	if not CELLS[key].has(kind):
		return {}
	var item: Array = CELLS[key][kind]
	return {"texture": atlas(key), "region": item[0], "foot": item[1]}


static func _paint(canvas: CanvasItem, texture: Texture2D, src: Rect2, rect: Rect2,
		tint: Color, flip_x := false) -> void:
	if not rect.has_area():
		return
	var zoom := rect.size / src.size
	var size := src.size * minf(zoom.x, zoom.y)
	var dst := Rect2(rect.get_center()-size*.5, size)
	if flip_x:
		dst.size.x *= -1
	canvas.draw_texture_rect_region(texture, dst, src, tint)


static func _cell(canvas: CanvasItem, key: String, id: String, rect: Rect2,
		tint := Color.WHITE, flip_x := false) -> void:
	if CELLS[key].has(id):
		_paint(canvas, atlas(key), CELLS[key][id][0], rect, tint, flip_x)


static func draw_unit_wc(canvas: CanvasItem, kind: String, rect: Rect2, enemy := false,
		enraged := false, silhouette := false) -> void:
	var item := unit_region(kind, enemy, enraged)
	if not item.is_empty():
		_paint(canvas, item.texture, item.region, rect, INK if silhouette else Color.WHITE)


static func draw_organ_wc(canvas: CanvasItem, organ_id: String, rect: Rect2, silhouette := false) -> void:
	_cell(canvas, "organs_wc", organ_id, rect, INK if silhouette else Color.WHITE)


static func _body_piece(id: String) -> String:
	return "web_silk_body" if id == "web_silk" else id


static func _graft_key(id: String) -> String:
	id = _body_piece(id)
	if CELLS.fusion_parts_wc.has(id):
		return "fusion_parts_wc"
	if CELLS.graft_parts_wc.has(id):
		return "graft_parts_wc"
	return "wings_wc" if CELLS.wings_wc.has(id) else ""


static func graft_region(id: String) -> Rect2:
	var key := _graft_key(id)
	return CELLS[key][_body_piece(id)][0] if not key.is_empty() else Rect2()


static func draw_graft_wc(canvas: CanvasItem, organ_id: String, rect: Rect2, flip_x := false,
		tint := Color.WHITE) -> void:
	var key := _graft_key(organ_id)
	if not key.is_empty():
		_cell(canvas, key, _body_piece(organ_id), rect, tint, flip_x)


static func draw_landmark_wc(canvas: CanvasItem, id: String, rect: Rect2, tint := Color.WHITE) -> void:
	_cell(canvas, "landmarks_wc", id, rect, tint)


static func draw_relic_wc(canvas: CanvasItem, relic_id: String, rect: Rect2, dimmed := false) -> void:
	_cell(canvas, "relics_wc", relic_id, rect, DIM if dimmed else Color.WHITE)


static func draw_building_wc(canvas: CanvasItem, kind: String, rect: Rect2, locked := false) -> void:
	_cell(canvas, "buildings_wc", kind, rect, DIM if locked else Color.WHITE)


static func draw_camp_wc(canvas: CanvasItem, kind: String, rect: Rect2) -> void:
	_cell(canvas, "camps_residents_wc", kind, rect)


static func draw_structure_wc(canvas: CanvasItem, id: String, rect: Rect2, tint := Color.WHITE) -> void:
	_cell(canvas, "structures_wc", id, rect, tint)


static func draw_resident_wc(canvas: CanvasItem, kind: String, rect: Rect2, flip_x := false) -> void:
	_cell(canvas, "camps_residents_wc", kind, rect, Color.WHITE, flip_x)


static func draw_resource_wc(canvas: CanvasItem, kind: String, rect: Rect2) -> void:
	_cell(canvas, "organs_wc" if CELLS.organs_wc.has(kind) else "relics_wc", kind, rect)


static func draw_lord_art(canvas: CanvasItem, lord_id: String, rect: Rect2) -> void:
	if lord_id == "warden_classic":
		lord_id = "warden"
	if lord_id in ["warden", "stitcher", "harbinger"]:
		draw_cover(canvas, _illustration("lord_"+lord_id), rect)


static func draw_boss_splash(canvas: CanvasItem, boss_id: String, rect: Rect2) -> void:
	var key: String = BOSSES.get(boss_id, boss_id)
	if key in BOSSES.values():
		draw_cover(canvas, _illustration("boss_"+key), rect)


static func caravan_deck(scene_key: String, wide := false) -> Dictionary:
	wide = wide or scene_key.ends_with("_wide")
	var route: String = DESTINATIONS.get(scene_key, scene_key.trim_prefix("migrate_").trim_suffix("_wide"))
	if not CARAVAN_DECK.has(route):
		return {}
	var row: Array = CARAVAN_DECK[route]
	var size := Vector2(1600 if wide else 1280, 720)
	var lantern: Vector2 = row[int(wide)]
	var span: Vector2 = row[2]
	var center := lantern + span * Vector2(.935, .83)
	return {"center": center/size, "span": span/size, "scale": row[3], "lantern": lantern/size, "dir": 1.0}


static func scene_texture(scene_key: String, wide := false) -> Texture2D:
	if scene_key == "hub":
		scene_key = "hub_20x9" if wide else "hub_16x9"
	if scene_key == "victory_departure" and wide:
		scene_key = "victory_departure_wide"
	if scene_key in SCENES:
		return _illustration(scene_key)
	var route: String = DESTINATIONS.get(scene_key, scene_key.trim_prefix("migrate_"))
	if route.trim_suffix("_wide") in DESTINATIONS.values():
		return _illustration("migrate_"+route.trim_suffix("_wide")+("_wide" if wide or route.ends_with("_wide") else ""))
	return null


static func draw_scene(canvas: CanvasItem, scene_key: String, rect: Rect2, wide := false) -> void:
	draw_cover(canvas, scene_texture(scene_key, wide), rect)


const ActionIcons = preload("res://army/view/army_action_icons.gd")


static func action_icon(canvas: CanvasItem,id: String,rect: Rect2,tint := Color.WHITE) -> void:
	ActionIcons.draw(canvas,id,rect,tint)


static func action(u,key: String,rect: Rect2,id: String,style := "") -> void:
	u.button(key,rect,"",style)
	var tint: Color = u.INK if style in ["gold","primary"] else (u.ICE if style=="ice" else u.CREAM)
	var span := minf(44,minf(rect.size.x,rect.size.y)*.66)
	action_icon(u,id,Rect2(rect.get_center()-Vector2.ONE*span/2,Vector2.ONE*span),u.MUTED if style=="off" else tint)


# Same main actions in preparation, rewards and the chapter chart.
static func expedition_menu(u) -> void:
	var x: float = u.width*.5
	u.dialog(436,282)
	u.label("雾谷远征",x,266,26,u.GOLD,true)
	action(u,"close",Rect2(x-173,305,108,70),"play","primary")
	action(u,"home",Rect2(x-54,305,108,70),"gate")
	u.button("mute",Rect2(x+65,305,108,70),"")
	u.hud._mark(u,Vector2(x+119,340),"silent" if u.sound.muted else "mute",u.CREAM,1.1)
	u.button("exit",Rect2(x-173,405,166,55),"保存退出","",20)
	u.button("restart",Rect2(x+7,405,166,55),"另开新局","",20)
