extends SceneTree
## Offline Godot render. Run with --path game --script res://army/tools/bake_army.gd.
const Actors = preload("res://army/view/army_actors.gd")
const Landscape = preload("res://army/view/army_landscape.gd")
const Stage = preload("res://army/view/army_stage.gd")


func _initialize() -> void:
	_bake.call_deferred()


func _poses(c: Node2D) -> void:
	var actor := Actors.new()
	actor.c = c
	for row in Actors.ROWS.size():
		var kind: String = Actors.ROWS[row]
		var organs := []
		if kind == "web":
			kind = "skeleton"
			organs = ["web_silk"]
		elif kind == "marrow":
			kind = "spider"
			organs = ["bone_marrow"]
		for frame in 14:
			var origin := Actors.CELL * Vector2(frame, row) + Actors.PIVOT
			c.draw_set_transform(origin * Actors.RES, 0, Vector2.ONE * Actors.RES)
			var step := (frame - 4) / 4.0 if frame < 9 else 0.0
			var strike := (frame - 8) * 0.23 if frame >= 9 else 0.0
			actor._body(kind, organs, step, strike)
	c.draw_set_transform(Vector2.ZERO)


func _render(size: Vector2i, path: String, paint: Callable) -> bool:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(viewport)
	var canvas := Node2D.new()
	viewport.add_child(canvas)
	canvas.draw.connect(paint.bind(canvas))
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	image.fix_alpha_edges()
	print(path, " ", image.get_size())
	return image.save_png("res://army/art/" + path + ".png") == OK


func _bake() -> void:
	var size := Vector2i(Actors.CELL * Actors.RES * Vector2(14, Actors.ROWS.size()))
	var ok := await _render(size, "poses", _poses)
	for w in [1280,1600]:
		var paint := func(canvas): Landscape.new().paint(canvas, Stage.projection(w), w)
		ok = await _render(Vector2i(w,720), "road%d" % w, paint) and ok
	quit(0 if ok else 1)
