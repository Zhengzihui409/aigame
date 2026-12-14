extends Sprite2D
## Play packed poses from the original vector rig. Every unit shares the same atlas.
const ATLAS := preload("res://art/units/poses.png")
const OFFSET := {"guard":0, "bone":32, "spider":64}
const WALK_RATE := {"guard":10.5, "bone":12.0, "spider":13.0}

func _init() -> void:
	texture = ATLAS
	hframes = 8
	vframes = 12
	offset = Vector2(0,-51)

func pose(kind: String, clock: float, moving: bool, swing: float, hurt: float) -> void:
	var cell := posmod(floori(clock*3.2*8.0/TAU), 8)
	if moving:
		cell = 8 + posmod(floori(clock*float(WALK_RATE[kind])*16.0/TAU), 16)
	if swing > 0:
		cell = 24 + roundi((1.0-swing)*7.0)
	frame = int(OFFSET[kind]) + cell
	offset.x = -8.0*hurt*hurt
	self_modulate = Color(1.0 + hurt*1.7,1.0 + hurt*1.2,1.0 + hurt*1.4)
