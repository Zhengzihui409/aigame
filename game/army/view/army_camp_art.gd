extends Sprite2D
## Keep the painted camp row at actual display resolution. Counts, progress,
## warnings and hit regions still come directly from each gameplay snapshot.
const Art = preload("res://army/view/army_theme.gd")
const Actors = preload("res://army/view/army_actors.gd")
const AREA := Vector2(692,94)
var cache := SubViewport.new()
var canvas := Node2D.new()
var rows := []
var combat := false
var requested := false
# Six visible selection faces and at most two per saved squad.
const TILE := 72
const COLUMNS := 7
var faces := SubViewport.new()
var portraits := Node2D.new()
var stamps := []
var cursor := 0


func _init() -> void:
	hide()
	show_behind_parent = true
	centered = false
	position = Vector2(14,614)
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = blend
	cache.disable_3d = true
	cache.transparent_bg = true
	cache.gui_disable_input = true
	cache.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(cache)
	cache.add_child(canvas)
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	canvas.draw.connect(_paint)
	texture = cache.get_texture()
	faces.disable_3d = true
	faces.transparent_bg = true
	faces.gui_disable_input = true
	faces.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(faces)
	faces.add_child(portraits)
	portraits.texture_filter = canvas.texture_filter
	portraits.draw.connect(_paint_faces)


func sync(u, in_battle: bool) -> void:
	var data: Array = u.view.city.barracks if in_battle else u.prep.barracks
	var next := []
	for b in data:
		var c: Dictionary = b.card if in_battle else (u.workshop._resolved(u.prep,b.card_id) if b.card_id else {})
		var kind: String = c.get("kind","")
		var organs: Array = c.get("organs",[])
		next.append([kind,organs,u.creation_variants(kind,organs) if kind else {},b.policy,b.behavior])
	var density := maxf(1.,float(u.get_viewport().size.y)/u.get_viewport_rect().size.y)
	var pixels := Vector2i((AREA*density).ceil())
	if combat!=in_battle or next!=rows or cache.size!=pixels:
		combat = in_battle
		rows = next.duplicate(true)
		cache.size = pixels
		canvas.scale = Vector2(pixels)/AREA
		scale = Vector2.ONE/canvas.scale
		cache.render_target_update_mode = SubViewport.UPDATE_ONCE
		canvas.queue_redraw()
	cursor = 0
	requested = true


# Batch only the art. Counts, orders and selection rings stay live.
func face(u,row: Dictionary,r: Rect2) -> void:
	if not is_inside_tree() or cursor>=COLUMNS*2 or u.actors_script!=Actors:
		u.portrait(row,r)
		return
	var tile := ceili(TILE*canvas.scale.y)
	if faces.size!=Vector2i(tile*COLUMNS,tile*2):
		faces.size = Vector2i(tile*COLUMNS,tile*2)
		portraits.scale = Vector2.ONE*tile/TILE
		stamps.clear()
	var organs: Array = row.get("organs",[])
	var signature := [row.kind,organs,u.creation_variants(row.kind,organs),r.size]
	var source := Rect2(Vector2(cursor%COLUMNS,floori(float(cursor)/COLUMNS))*TILE+Vector2.ONE*4,r.size)
	if cursor==stamps.size() or stamps[cursor][0]!=signature:
		stamps.resize(cursor+1)
		stamps[cursor] = [signature.duplicate(true),source]
		portraits.queue_redraw()
		faces.render_target_update_mode = SubViewport.UPDATE_ONCE
	u.draw_texture_rect_region(faces.get_texture(),r,portraits.transform*source)
	cursor += 1


func _paint_faces() -> void:
	for stamp in stamps:
		var data: Array = stamp[0]
		Actors.draw_portrait(portraits,data[0],data[1],stamp[1],false,false,data[2])


func card_width() -> int:
	return 103 if combat and rows.size()>4 else 129


func card_split() -> int:
	return 54 if combat and rows.size()>4 else 72


func _paint() -> void:
	var u = get_parent()
	var width := card_width()
	var split := card_split()
	var compact := width==103
	for i in rows.size():
		var r: Array = rows[i]
		var x := 4+(width+8)*i
		Art.thin_plate(canvas,Rect2(x,4,width,86),Art.SLATE_GLASS,Art.HAIRLINE)
		if r[0]:
			Actors.draw_portrait(canvas,r[0],r[1],Rect2(x+(2 if combat else 4),10,50 if compact else 66,68),false,false,r[2])
		else:
			Art.action_icon(canvas,"plus",Rect2(x+20,31,32,32),u.MUTED)
		if combat or r[0]:
			Art.action_icon(canvas,r[3],Rect2(x+split+9,12,32,32),u.RED if r[3]=="stop" else u.ICE)
			Art.action_icon(canvas,r[4],Rect2(x+split+9,49,32,32),u.CREAM)
		if combat:
			canvas.draw_line(Vector2(x+split,13),Vector2(x+split,81),u.EDGE)
			canvas.draw_circle(Vector2(x+split-19,67),16,u.INK)
