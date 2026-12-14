extends Node2D
## Feet are the local origin. The battle view owns facing, placement and time.

const WARDEN := preload("res://art/units/guard.svg")
const MANTLE := preload("res://art/units/mantle.svg")
const SHIELD := preload("res://art/units/aegis.svg")
const BONE := preload("res://art/units/bone.svg")
const SPIDER := preload("res://art/units/spider.svg")
const TORSO_RECT := Rect2(-60, -108, 120, 120)
const INK := Color("#151529")
const LIMB := Color("#502744")
const THORN := Color("#bc4257")
const SPIDER_KNEES := [Vector2(-49, -58), Vector2(-21, -66), Vector2(12, -61), Vector2(46, -51)]
const SPIDER_FEET := [-51.0, -23.0, 16.0, 49.0]

var _kind: String = ""
var _clock: float = 0.0
var _walking: bool = false
var _swing: float = 0.0
var _hurt: float = 0.0


func pose(kind: String, clock: float, moving: bool, swing: float, hurt: float) -> void:
	if kind == _kind and clock == _clock and moving == _walking and swing == _swing and hurt == _hurt:
		return
	_kind = kind
	_clock = clock
	_walking = moving
	_swing = swing
	_hurt = hurt
	var flash := _hurt * _hurt
	self_modulate = Color(1.0 + flash * 2.5, 1.0 + flash * 0.7, 1.0 + flash * 0.4)
	queue_redraw()


func _draw() -> void:
	# Contact begins at swing=1. The short follow-through settles into the idle pose.
	var thrust := smoothstep(0.0, 0.90, _swing)
	var recoil := _hurt * _hurt
	if _kind == "spider":
		_draw_spider(thrust, recoil)
	elif _kind == "bone" or _kind == "guard":
		_draw_walker(_kind == "guard", thrust, recoil)


func _draw_walker(guard: bool, thrust: float, recoil: float) -> void:
	var size := 1.0 if guard else 0.81
	var phase := _clock * (10.5 if guard else 12.0)
	var stride := 1.0 if _walking else 0.0
	var bob := sin(_clock * 3.2) * 1.5 - absf(sin(phase)) * 3.0 * stride
	var shift := Vector2(9.0 * thrust - recoil * 8.0, bob + 3.0 * thrust + recoil * 2.0)
	var lean := thrust * 0.075 - recoil * 0.11
	var unit_scale := Vector2.ONE * size
	if guard:
		var pivot := Vector2(-12, -54)
		var flutter := sin(_clock * 4.4) * 0.08 + stride * 0.27 + thrust * 0.22
		draw_set_transform((shift + pivot - pivot.rotated(flutter)) * size, flutter, unit_scale)
		draw_texture_rect(MANTLE, TORSO_RECT, false)

	draw_set_transform(Vector2.ZERO, 0.0, unit_scale)
	_draw_boot(-1.0, shift, phase + PI, stride, guard)
	_draw_boot(1.0, shift, phase, stride, guard)
	draw_set_transform(shift * size, lean, unit_scale)
	if guard:
		draw_texture_rect(WARDEN, TORSO_RECT, false)
		var shield_pos := shift + Vector2(18 + thrust * 12, -31 - thrust * 7 + stride * sin(phase) * 2)
		draw_set_transform(shield_pos * size, 0.07 - thrust * 0.24, unit_scale)
		draw_texture_rect(SHIELD, Rect2(-20, -24, 40, 48), false)
	else:
		draw_texture_rect(BONE, TORSO_RECT, false)
		_draw_claw(thrust, stride * sin(phase))


func _draw_boot(side: float, shift: Vector2, phase: float, stride: float, guard: bool) -> void:
	var hip := Vector2(5 * side, -28) + shift
	var toe := Vector2(10 * side + 10 * cos(phase) * stride, minf(0.0, sin(phase)) * 7 * stride)
	var ankle := toe + Vector2(0, -6)
	var knee := hip.lerp(ankle, 0.48) + Vector2(5 - toe.y * 0.6, 0)
	var leg := PackedVector2Array([hip, knee, ankle])
	var joint := Color("#527389") if guard else Color("#c69d91")
	draw_polyline(leg, INK, 10.0, true)
	draw_polyline(leg, joint.darkened(0.25 if side < 0 else 0.0), 5.0, true)
	draw_circle(knee, 4.5, INK, true, -1.0, true)
	draw_circle(knee, 2.7, joint, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([
		toe + Vector2(-5, -10), toe + Vector2(4, -9), toe + Vector2(5, -5),
		toe + Vector2(11, -3), toe + Vector2(12, 0), toe + Vector2(-6, 0)
	]), INK)
	draw_line(toe + Vector2(-4, -8), toe + Vector2(4, -7),
		Color("#d79f56") if guard else THORN, 2.0, true)


func _draw_claw(thrust: float, walk: float) -> void:
	var hand := Vector2(24 + 22 * thrust, -28 - 13 * thrust + walk * 3)
	var elbow := Vector2(6 + 16 * thrust, -23 - thrust * 10)
	var arm := PackedVector2Array([Vector2(-15, -41), elbow, hand])
	draw_polyline(arm, INK, 11.0, true)
	draw_polyline(arm, Color("#c29b8b"), 5.0, true)
	draw_circle(hand, 7, INK, true, -1.0, true)
	draw_circle(hand, 4, THORN, true, -1.0, true)
	for i in range(-1, 2):
		var root := hand + Vector2(3, 4 * i)
		var point := root + Vector2(12 - abs(i) * 2, 4 * i + 3)
		draw_colored_polygon(PackedVector2Array([root + Vector2(0, -3), point, root + Vector2(0, 2)]),
			Color("#f7c7a9"))


func _draw_spider(thrust: float, recoil: float) -> void:
	var phase := _clock * 13.0
	var run := 1.0 if _walking else 0.0
	var bob := sin(_clock * 4.5) * 1.8 - absf(sin(phase)) * 2.5 * run
	var offset := Vector2(12 * thrust - 8 * recoil, bob - 5 * thrust + 4 * recoil)
	for far in [true, false]:
		if not far:
			draw_set_transform(offset, -thrust * 0.12 + recoil * 0.15)
			draw_texture_rect(SPIDER, Rect2(-60, -79, 120, 84), false)
			draw_set_transform(Vector2.ZERO)
		for i in 4:
			# Alternating pairs form the two support groups of an eight-legged gait.
			var angle := phase + i * PI + (PI if far else 0.0)
			var foot := Vector2(SPIDER_FEET[i] + (8.0 if far else 0.0), -4.0 if far else 0.0)
			foot += Vector2(cos(angle) * 9, minf(0.0, sin(angle)) * 8) * run
			var base := offset + Vector2(-16 + 10 * i, -30)
			var knee: Vector2 = SPIDER_KNEES[i] + offset * 0.65 + Vector2(10 if far else 0, 0)
			knee += Vector2(sin(angle) * 6, cos(angle) * 3) * run
			if i == 3:
				foot += Vector2(20, -22) * thrust
				knee.x += 5 * thrust
			_draw_leg(base, knee, foot, far)


func _draw_leg(base: Vector2, knee: Vector2, foot: Vector2, far: bool) -> void:
	var hock := knee.lerp(foot, 0.57) + Vector2(signf(foot.x) * 7, 0)
	var line := PackedVector2Array([base, knee, hock])
	draw_polyline(line, INK, 7.0, true)
	draw_polyline(line, Color("#30203a") if far else LIMB, 4.5, true)
	draw_colored_polygon(PackedVector2Array([
		hock + Vector2(-4, -3), hock + Vector2(4, -3), foot
	]), INK)
	if not far:
		draw_line(knee, knee.lerp(hock, 0.56), THORN, 2.0, true)
		draw_circle(knee, 3.2, THORN, true, -1.0, true)
		draw_line(knee + Vector2(-1, -2), knee + Vector2(1, -2), Color("#ffb374"), 1.4, true)
