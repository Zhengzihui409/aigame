extends SceneTree
## Offline render of the editable vector poses. Run with a graphics device.
const Poses = preload("res://view/actors.gd")
const FRAME := Vector2i(160, 128)
const WIDTH := 8
const ROWS := 4

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var sheet := SubViewport.new()
	sheet.size = Vector2i(FRAME.x * WIDTH,FRAME.y * ROWS * 3)
	sheet.disable_3d = true
	sheet.transparent_bg = true
	sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(sheet)
	for i in 3:
		var kind: String = ["guard","bone","spider"][i]
		for index in WIDTH * ROWS:
			var unit := Poses.new()
			sheet.add_child(unit)
			unit.position = Vector2((index % WIDTH) * FRAME.x + 80, (i * ROWS + index / WIDTH) * FRAME.y + 115)
			var walk := index >= 8 and index < 24
			var swing := (31-index)/7.0 if index >= 24 else 0.0
			var clock := index / 8.0 * TAU / 3.2
			if walk:
				var frequency: float = [10.5,12.0,13.0][i]
				clock = (index - 8)/16.0 * TAU / frequency
			unit.pose(kind,clock,walk,swing,0.0)
	await RenderingServer.frame_post_draw
	var picture := sheet.get_texture().get_image()
	if picture == null or picture.is_empty():
		printerr("Atlas readback failed")
		quit(1)
		return
	picture.fix_alpha_edges()
	var result := picture.save_png("res://art/units/poses.png")
	print("POSE_ATLAS ",picture.get_size()," result=",result)
	quit(0 if result == OK else 1)
