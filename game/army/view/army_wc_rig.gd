extends RefCounted
const CUTS := {
	"giant_chest": [Rect2(12, 12, 198, 242), Rect2(147, 40, 198, 242)],
	"cuirass": [Rect2(234, 12, 185, 223), Rect2(956, 528, 185, 223)],
	"spider": [Rect2(443, 12, 236, 196), Rect2(248, 53.5, 118, 98)],
	"wing": [Rect2(703, 12, 198, 186), Rect2(12, 12, 99, 93)],
	"helm": [Rect2(925, 12, 174, 175), Rect2(971, 443, 174, 175)],
	"wolf_head": [Rect2(1123, 12, 189, 154), Rect2(193, 507, 189, 154)],
	"skull": [Rect2(1336, 12, 168, 137), Rect2(116, 18, 168, 137)],
	"giant_near": [Rect2(12, 278, 145, 137), Rect2(279, 41, 145, 137)],
	"archer_skull": [Rect2(181, 278, 153, 136), Rect2(923, 26, 153, 136)],
	"giant_arm": [Rect2(358, 278, 117, 132), Rect2(333, 116, 117, 132)],
	"giant_shin": [Rect2(499, 278, 84, 130), Rect2(135, 337, 84, 130)],
	"giant_hip": [Rect2(607, 278, 154, 128), Rect2(187, 217, 154, 128)],
	"wolf_body": [Rect2(785, 278, 165, 124), Rect2(107, 546, 165, 124)],
	"giant_far": [Rect2(974, 278, 98, 123), Rect2(96, 63, 98, 123)],
	"giant_cuff": [Rect2(1096, 278, 108, 121), Rect2(345, 211, 108, 121)],
	"pauldron": [Rect2(1228, 278, 138, 120), Rect2(889, 519, 138, 120)],
	"steel_cuff": [Rect2(1390, 278, 114, 116), Rect2(885, 615, 114, 116)],
	"bow_base": [Rect2(12, 439, 66, 114), Rect2(1089, 193, 66, 114)],
	"bow_top": [Rect2(102, 439, 64, 109), Rect2(1093, 57, 64, 109)],
	"giant_head": [Rect2(190, 439, 89, 109), Rect2(172, 23, 89, 109)],
	"giant_thigh": [Rect2(303, 439, 105, 106), Rect2(147, 283, 105, 106)],
	"ribs": [Rect2(432, 439, 63, 104), Rect2(192, 136, 63, 104)],
	"steel_arm": [Rect2(519, 439, 117, 96), Rect2(885, 584, 117, 96)],
	"giant_fist": [Rect2(660, 439, 102, 93), Rect2(316, 297, 102, 93)],
	"spider_leg": [Rect2(786, 439, 64, 90), Rect2(303, 129, 32, 45)],
	"wolf_tail": [Rect2(874, 439, 145, 87), Rect2(31, 540, 145, 87)],
	"greave_thigh": [Rect2(1043, 439, 61, 85), Rect2(1075, 662, 61, 85)],
	"tibia": [Rect2(1128, 439, 48, 79), Rect2(232, 303, 48, 79)],
	"rear_paw": [Rect2(1200, 439, 91, 72), Rect2(47, 633, 91, 72)],
	"femur": [Rect2(1315, 439, 75, 71), Rect2(184, 246, 75, 71)],
	"forearm": [Rect2(1414, 439, 51, 71), Rect2(123, 197, 51, 71)],
	"upper_arm": [Rect2(12, 577, 66, 65), Rect2(148, 151, 66, 65)],
	"front_paw": [Rect2(102, 577, 110, 63), Rect2(245, 633, 110, 63)],
	"giant_knee": [Rect2(236, 577, 79, 63), Rect2(135, 341, 79, 63)],
	"steel_glove": [Rect2(339, 577, 49, 56), Rect2(1153, 656, 49, 56)],
	"greave_shin": [Rect2(412, 577, 64, 55), Rect2(1081, 711, 64, 55)],
	"giant_foot": [Rect2(500, 577, 108, 51), Rect2(111, 434, 108, 51)],
	"pelvis": [Rect2(632, 577, 53, 47), Rect2(185, 222, 53, 47)],
	"hand": [Rect2(709, 577, 37, 41), Rect2(278, 207, 37, 41)],
	"greave_foot": [Rect2(770, 577, 90, 38), Rect2(1084, 739, 90, 38)],
	"fist": [Rect2(884, 577, 42, 35), Rect2(116, 255, 42, 35)],
	"foot": [Rect2(950, 577, 69, 31), Rect2(1046, 348, 69, 31)],
}

## Each cut pairs an atlas rect with its original position and size on the
## study plate. No runtime image access or encounter dependency.
const SHEET := preload("res://army/art/v11/bridge_pieces_wc.png")
# Authored height and distance between consecutive footfalls in plate pixels.
const STRIDES := {
	"skeleton": Vector2(367, 108),
	"winged_skeleton": Vector2(367, 131),
	"archer": Vector2(367, 131),
	"iron_guard": Vector2(333, 131),
	"spider": Vector2(121, 42),
	"wolf": Vector2(214, 161),
	"boss_iron_colossus": Vector2(460, 116),
}


static func has_rig(kind: String) -> bool:
	return STRIDES.has(kind)


## Pixels traveled along the actual displayed path. One cycle = two steps.
## Pass the height before zoom, in the same units as distance. Freeze at rest.
static func walk_phase(kind: String, distance: float, height: float, organs = []) -> float:
	if kind == "skeleton" and "bat_wing" in organs:
		kind = "winged_skeleton"
	if not has_rig(kind) or height <= 0:
		return 0.0
	var stride: Vector2 = STRIDES[kind]
	return fposmod(distance * stride.x / (2.0 * stride.y * height), 1.0)


## Call inside CanvasItem._draw() with the identity draw transform.
## All clocks/weights belong to the caller. No autonomous updates on pause.
static func draw_unit(canvas: CanvasItem, kind: String, params: Dictionary) -> void:
	if not has_rig(kind) or params.get("height", 64.0) <= 0:
		return
	var pose := _Pose.new()
	pose.render(canvas, kind, params)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


class _Pose:
	const IVORY := Color("d7c4aa")
	const DEEP := Color("b7afad")
	const TEAL := Color("b6eeed")
	var canvas: CanvasItem
	var world: Transform2D
	var body_tint := Color.WHITE
	var t := 0.0
	var move := 0.0
	var phase := 0.0
	var pitch := 0.0
	var wind := 0.0
	var hit := 0.0
	var recoil := 0.0
	var pressure := 0.0
	var waiting := 0.0
	var brace := 0.0
	var rest := 0.0
	var archer := false
	var iron := false
	var winged := false
	var running := false
	var enemy := false
	var release := false
	var feet := []
	var bones := []
	var joint_l := []
	var nearhand := Vector2.ZERO
	var bowarm := Vector2.ZERO
	var head := Vector2.ZERO
	var hip := Vector2.ZERO
	var chest := Vector2.ZERO
	var angle := 0.0
	var neckangle := 0.0
	var rise := 0.0
	var pound := 0.0
	var heat := 0.0
	var broken := 0.0
	var bend := 0.0
	var cross_weight := 0.0
	var travel_dir := Vector2.RIGHT

	func weight(p: Dictionary, key: String) -> float:
		return clampf(float(p.get(key, 0.0)), 0, 1)

	func render(target: CanvasItem, kind: String, p: Dictionary) -> void:
		canvas = target
		if kind == "skeleton" and "bat_wing" in p.get("organs", []):
			kind = "winged_skeleton"
		var giant := kind == "boss_iron_colossus"
		enemy = p.get("enemy", giant)
		archer = kind == "archer"
		iron = kind == "iron_guard"
		winged = kind == "winged_skeleton"
		running = kind == "skeleton"
		t = p.get("time", 0.0)
		rest = sin(3.5 * t)
		move = weight(p, "move_weight")
		phase = fposmod(p.get("walk_phase", 0.0), 1.0)
		pitch = STRIDES[kind].y
		pressure = weight(p, "bump")
		brace = weight(p, "brace") * (1.0 - move)
		waiting = 1.0 - move
		wind = weight(p, "attack_wind")
		hit = weight(p, "attack_hit")
		recoil = weight(p, "hurt")
		release = p.get("released", hit > 0.0)
		rise = weight(p, "slam_rise")
		pound = weight(p, "slam_pound")
		heat = maxf(rise, pound)
		var death := weight(p, "dead")
		broken = smoothstep(0.0, .65, death)
		var fade := (1.0 - smoothstep(.2, 1.0, death)) * (1.0 - weight(p, "decay"))
		if fade <= 0:
			return
		body_tint = Color(1 + .25 * recoil, 1 - .09 * recoil, 1 - .13 * recoil, fade)
		if enemy and archer:
			body_tint *= Color(.99, .9, .85)
		var zoom: float = float(p.get("height", 64.0)) / STRIDES[kind].x
		var facing := -1.0 if float(p.get("facing", -1 if enemy else 1)) < 0 else 1.0
		# The colossus alone is authored looking left.
		var mirror := -facing if giant else facing
		travel_dir = p.get("travel_dir", Vector2(facing, 0))
		travel_dir = travel_dir.normalized() * Vector2(facing, 1)
		cross_weight = absf(travel_dir.y)
		var fall := 0.0 if giant else -.92 * broken
		world = Transform2D(fall * mirror, Vector2(mirror, 1.0) * zoom, 0, p.get("pos", Vector2.ZERO))
		canvas.draw_set_transform_matrix(world)
		match kind:
			"boss_iron_colossus":
				giant_pose()
				draw_giant()
			"wolf":
				hound()
			"spider":
				arachnid()
			_:
				walk_pose()
				if iron:
					plated()
				else:
					boneskin()

	func project_foot(f, index):
		# At a stop both feet settle, regardless of the last sampled phase.
		var x := (1.0 if index == 0 else -1.0) * (48.0 if iron else 34.0)
		var rest_pos := Vector2(x, 0 if index == 0 else -4)
		var ground: Vector2 = f.sole
		var side := 18.0 if index else -18.0
		var projected := travel_dir * ground.x + Vector2(side * cross_weight, ground.y)
		var adjust := ground.lerp(projected, cross_weight) - ground
		f.sole = rest_pos.lerp(ground + adjust, move)
		f.ankle = (rest_pos - Vector2(0, 21)).lerp(f.ankle + adjust, move)
		f.tilt *= move * (1.0 - cross_weight * .63)

	func cut(id: String, src: Vector2, dst: Vector2, ang := 0.0, sz := Vector2.ONE, col := Color.WHITE):
		var piece: Array = CUTS[id]
		var original: Rect2 = piece[1]
		canvas.draw_set_transform_matrix(world * Transform2D(ang, sz, 0, dst))
		canvas.draw_texture_rect_region(SHEET, Rect2(original.position - src, original.size), piece[0], col * body_tint)
		canvas.draw_set_transform_matrix(world)

	func dot(p, radius, col):
		canvas.draw_circle(p, radius, col * body_tint)

	func line(start, end, col, width):
		canvas.draw_line(start, end, col * body_tint, width, true)

	func lines(points, col, width):
		canvas.draw_polyline(points, col * body_tint, width, true)

	func spot(p, rx, ry, col):
		canvas.draw_set_transform_matrix(world * Transform2D(0.0, Vector2(rx, ry), 0, p))
		for k in [1.0, .58, .32, .17]:
			canvas.draw_circle(Vector2.ZERO, k, Color(col, col.a * .12 / k) * body_tint)
		canvas.draw_set_transform_matrix(world)

	func fur_limb(start, finish, front, col):
		var limb: Vector2 = finish - start
		var width := 1.08 if front else .88
		var rot := Vector2.DOWN.angle_to(limb)
		# Texture the upper leg with fur cut from the wolf's own flank.
		var src: Rect2 = CUTS.wolf_body[0]
		src.position += Vector2(46, 46)
		src.size = Vector2(39, 54)
		canvas.draw_set_transform_matrix(world * Transform2D(rot, Vector2(width, 1), 0, start))
		canvas.draw_texture_rect_region(SHEET, Rect2(-19, -6, 39, limb.length() + 12), src, col * body_tint)
		canvas.draw_set_transform_matrix(world)

	func bonepoly(coords, base, end, st, en, tint = Color.WHITE, thick = 1.0):
		var ang = (en - st).angle() - (end - base).angle()
		var f = clampf(en.distance_to(st) / base.distance_to(end), .81, 1.21)
		cut(coords, base, st, ang, Vector2(f, f) * thick, tint)

	func hinge(start, end, r1, r2, side):
		var d = maxf(start.distance_to(end), .1)
		var step = clampf((r1 * r1 + d * d - r2 * r2) / (2 * d), 0, r1)
		var n = (end - start) / d
		return start + n * step + Vector2(-n.y, n.x) * side * sqrt(maxf(0, r1 * r1 - step * step))

	static func foot_at(left, cycle, d, height, body_alt = 1.0):
		# World distance per two footfalls = 2*d. During support, -2*d
		# exactly counters forward displacement. Swing transitions toe -> heel.
		var s = fposmod(cycle + (.5 if left else 0.), 1.)
		var q = clampf((s - .55) / .45, 0., 1.)
		var step_x = .55 * d - 2. * d * s + 2. * d * smoothstep(0., 1., q)
		var lift = -height * pow(maxf(0, sin(q * PI)), 1.38) * (1.23 - .4 * q)
		var tilt = (
			-.31 * (1 - smoothstep(0, .065, s))
			+ .21 * smoothstep(.40, .555, s) * (1. - smoothstep(.55, .78, s))
			- .31 * smoothstep(.77, .99, s)
		)
		var y = (0 if left else -4) * body_alt
		var fixed_p = Vector2(step_x, y + lift)
		var basepoint = Vector2(40 if tilt > 0 else -9, 0)
		var ankle = fixed_p + basepoint + (Vector2(0, -21) - basepoint).rotated(tilt)
		return {"q": s, "sole": fixed_p, "ankle": ankle, "tilt": tilt, "plant": s <= .55}

	# The value on the ground advances by two step lengths per cycle.
	# At a constant pace, support ends before the opposite heel lands.
	# On the final approach contact widens until both feet are on the road.

	static func jog_foot(left, cycle, d, running):
		var s = fposmod(cycle + (.5 if left else 0.), 1.)
		var stance = .50 - .135 * running
		var u = clampf((s - stance) / (1.0 - stance), 0., 1.)
		# Heel leaves first. The foot folds behind the hip before the knee travels forward.
		var travel = u - .105 * sin(u * PI)
		var step_x = .375 * d - 2.0 * d * s + d * 2. * smoothstep(0., 1., travel)
		var clear = pow(maxf(0., sin(u * PI)), 1.38) * (1.28 - .61 * u)
		var rise = (18. + 29. * running) * clear
		# Extend at push-off, then fold the leg under the body.
		step_x -= running * 18. * smoothstep(.0, .205, u) * (1. - smoothstep(.205, .59, u))
		var roll = (
			.39 * smoothstep(.19, .37, s)
			+ .47 * smoothstep(.37, .535, s)
			- .98 * smoothstep(.565, .905, s)
			- .12 * (1. - smoothstep(.0, .07, s))
		)
		roll *= running
		var spot_x = 48. if roll > 0. else -10.
		var ground = Vector2(step_x, (-4. if !left else 0.) - rise)
		var pivot = Vector2(spot_x, 0)
		var ankle = ground + pivot + (Vector2(0, -21) - pivot).rotated(roll)
		ankle.x = lerpf(ankle.x, step_x, smoothstep(.0, .26, u))
		return {"q": s, "sole": ground, "ankle": ankle, "tilt": roll, "plant": s <= stance + .000001}

	func jog_pose():
		var rate = clampf(move, 0., 1.)
		var q = phase * TAU
		var arm_cycle = cos(q + .16) * rate
		# Catch the last half-stride with bent elbows before attacking.
		var force = pressure + recoil * .52
		# Lower the pelvis just after a step, highest at the passing / flight phase.
		var bounce = cos(2. * q - 1.24)
		var recoil_x = hit * 21. - wind * 12. - force * 12.
		var body_y = (
			-144.
			+ cross_weight * 14.
			- 1. * rate
			+ rate * 8.5 * bounce
			+ rest * 1.25
			+ 9. * wind
			+ 12. * force
			+ 6. * waiting
		)
		hip = Vector2(arm_cycle * 1.7 + rate * 2.7 + recoil_x, body_y)
		feet = []
		joint_l = []
		for j in 2:
			var f = jog_foot(j == 0, phase, pitch, rate)
			project_foot(f, j)
			var pivot = hip + Vector2(-12 if j else 5, 9)
			var knee = hinge(pivot, f.ankle, 69, 65, -1)
			feet.append(f)
			joint_l.append([pivot, knee, f.ankle])
		# Ribcage leads, the skull lags slightly and the face looks ahead.
		var slant = (
			.043 + .053 * waiting + .124 * brace + .262 * rate + .020 * rate * sin(2. * q - 1.8) - .019 * arm_cycle
		)
		angle = slant + .23 * hit - .15 * wind - .33 * recoil + .10 * pressure + .017 * rest
		chest = hip + Vector2(0, -62).rotated(angle)
		neckangle = (
			.068 * brace
			+ rate * (.095 + .033 * sin(2. * q - .8) - .016 * arm_cycle)
			+ .018 * rest
			+ .11 * hit
			- .24 * recoil
			+ .05 * pressure
		)
		head = hip + Vector2(-4 + 4. * rate, -103).rotated(angle)
		var axis = chest + Vector2(-12 - 2. * arm_cycle, -16).rotated(angle)
		var shoulder = (
			.093 - .12 * brace + rate * .12 + .82 * arm_cycle + .84 * wind - 1.23 * hit + .34 * recoil - .27 * waiting
		)
		var elbow = axis + Vector2(0, 57).rotated(shoulder)
		var forearm = (
			shoulder - 1.23 * brace - lerpf(.43, 1.29, rate) - .19 * rate * sin(q + .21) - .45 * hit - .39 * wind
		)
		nearhand = elbow + Vector2(0, 56).rotated(forearm)
		bones = [axis, elbow, nearhand]

	func walk_pose():
		if running:
			jog_pose()
			return
		var q = phase * TAU
		var stride = cos(q - .24) * move
		var stress = pressure + recoil * .52
		var compression = cos(2. * q - .6) * move
		var avg_height = -144. if !iron else -113.
		var bounce = (5.2 if !iron else 4.6) * compression
		var shift = (hit * 21. - wind * 12. - stress * 12.) * (.71 if iron else 1.)
		hip = Vector2(
			3.5 * stride + shift,
			avg_height + cross_weight * 19. + bounce + 1.2 * rest + 9.0 * wind + 12. * stress + 6. * waiting
		)
		feet = []
		joint_l = []
		for j in 2:
			var f = foot_at(j == 0, phase, pitch, 17. if iron else 30.)
			project_foot(f, j)
			if iron:
				f.ankle.y -= 2
			if move < .01 and f.plant:
				f.tilt = 0.
				f.ankle = f.sole - Vector2(0, 23 if iron else 21)
			feet.append(f)
			var pivot = hip + Vector2((-22 if j else 20) if iron else (-12 if j else 5), 9 if !iron else 1)
			var lengths = Vector2(58, 57) if iron else Vector2(69, 65)
			var knee = hinge(pivot, f.ankle, lengths.x, lengths.y, -1)
			joint_l.append([pivot, knee, f.ankle])
		var slant = .043 + .039 * move - .046 * stride + .053 * waiting
		angle = slant + .23 * hit - .15 * wind - .33 * recoil + .10 * pressure + .017 * rest
		if iron:
			angle = .075 + .52 * angle + .12 * pressure
		if archer:
			angle = .036 + .035 * stride - .15 * wind + .10 * hit - .15 * recoil
		chest = hip + Vector2(0, -62 if !iron else -65).rotated(angle)
		neckangle = (
			.044 * move * sin(q - .4) + .025 * rest + .065 * compression + .11 * hit - .24 * recoil + .05 * pressure
		)
		head = hip + Vector2(-4, -103).rotated(angle)
		# Near arm opposes the near foot. An exposed elbow gets a softer delay.
		var drag = -stride
		var axis = chest + Vector2(-12, -16).rotated(angle)
		var shoulder = .093 - .61 * drag + .84 * wind - 1.23 * hit + .34 * recoil - .27 * waiting
		var elbow = axis + Vector2(0, 57).rotated(shoulder)
		nearhand = elbow + Vector2(0, 56).rotated(shoulder - .43 + .10 * sin(q) - .45 * hit - .39 * wind)
		bowarm = chest + Vector2(139 - 8 * move + 13 * wind + 5 * hit, -3 - 8 * wind + 3 * move)
		bones = [axis, elbow, nearhand]
		if archer:
			nearhand = chest + Vector2(59 - 65 * wind + 51 * hit, -12 - 11 * wind + move * 16)
			bones = [axis, axis + Vector2(-43 - 28 * wind + 65 * hit, 28 - 35 * wind), nearhand]
		if iron:
			nearhand = (
				axis
				+ Vector2(-43 - 33 * stride + 129 * hit + 55 * pressure, 103 - 44 * wind - 71 * hit - 51 * pressure)
			)
			bones = [axis, hinge(axis, nearhand, 67, 72, 1), nearhand]

	func skeleton_leg(i):
		var p = joint_l[i]
		var col = Color("c5c1c4") if !i else Color.WHITE
		var angle1 = feet[i].tilt
		# Femur, shin and complete painted foot use their own pivots.
		bonepoly("femur", Vector2(197, 257), Vector2(242, 301), p[0], p[1], col)
		bonepoly("tibia", Vector2(244, 316), Vector2(265, 364), p[1], p[2], col)
		cut("foot", Vector2(1059, 356), p[2], angle1, Vector2.ONE, col)

	func arm(p, q, r, col, near = false):
		bonepoly("upper_arm", Vector2(200, 170), Vector2(162, 207), p, q, col)
		bonepoly("forearm", Vector2(160, 209), Vector2(138, 254), q, r, col)
		if near && !archer:
			cut("fist", Vector2(138, 259), r, (r - q).angle() - 1.9, Vector2(.99, .99), col)
		else:
			cut("hand", Vector2(287, 225), r, 0, Vector2(.90, .90), col)

	func headbone(p, ang):
		if archer:
			cut("archer_skull", Vector2(1008, 151), p, ang, Vector2(1.02, 1.02))
		else:
			cut("skull", Vector2(207, 144), p, ang)
		if enemy:
			dot(p + (Vector2(23, -45) if !archer else Vector2(23, -30)).rotated(ang), 7, Color("cc5839"))
			dot(p + (Vector2(60, -57) if !archer else Vector2(53, -44)).rotated(ang), 4, Color("d66745"))

	func wings():
		var f = sin(phase * TAU - .44)
		var flap = (.35 * f - .18) * move - .2 * wind + .10 * hit
		var base = chest + Vector2(-22, -15)
		for i in 2:
			var sz = 1.50 if i == 0 else 1.96
			cut(
				"wing",
				Vector2(105, 84),
				base,
				flap + .26 * i,
				Vector2(sz, sz),
				Color("c5cde1") if i == 0 else Color.WHITE
			)
		for i in 3:
			var p = base + Vector2(-4 + 4 * i, -9 + 7 * i)
			line(p, p + Vector2(-9, 9), TEAL, 3.3)

	func scarf(p):
		var flap = sin(t * 7) * 9
		var points = PackedVector2Array(
			[
				p + Vector2(35, 0),
				p + Vector2(9, 18),
				p + Vector2(-32, 26),
				p + Vector2(-100, 12 + flap),
				p + Vector2(-79, 4 + flap),
				p + Vector2(-99, -12 + flap),
				p + Vector2(-36, 0),
				p + Vector2(3, 6)
			]
		)
		canvas.draw_colored_polygon(points, Color("833e37") * body_tint)
		lines(points, Color("422e35"), 2)
		lines(
			PackedVector2Array([p + Vector2(-85, 1 + flap), p + Vector2(-18, 12), p + Vector2(26, 4)]),
			Color("c86d53"),
			5
		)

	func boneskin():
		var far = chest + Vector2(16, -14)
		var alt = cos(TAU * phase - .24) * move
		var upper = .09 - .65 * alt + .29 * hit
		var e = far + Vector2(0, 55).rotated(upper)
		var hand = e + Vector2(0, 50).rotated(upper - .85 - .3 * alt)
		if running:
			var amp = cos(TAU * phase + .16) * move
			upper = .09 - .55 * brace + .12 * move - .82 * amp + .29 * hit
			e = far + Vector2(0, 55).rotated(upper)
			hand = (
				e + Vector2(0, 50).rotated(upper - .85 - .61 * brace - .44 * move + .19 * sin(TAU * phase + .21) * move)
			)
		if winged:
			wings()
		if archer:
			hand = bowarm
			e = hinge(far, hand, 64, 67, 1)
		arm(far, e, hand, Color("c4bec1"))
		skeleton_leg(0)
		cut("pelvis", Vector2(210, 245), hip, angle * .36)
		skeleton_leg(1)
		# The motion follows the silhouette of the source study, including the small jaw.
		cut("ribs", Vector2(211, 245), hip, angle)
		if enemy:
			scarf(head + Vector2(0, 7))
		headbone(head, neckangle)
		if archer:
			var h = hand
			var top = h + Vector2(-44, -94)
			var bottom = h + Vector2(-44, 100)
			var string = nearhand if !release else (h - Vector2(44, 0))
			if !release:
				line(string, h + Vector2(28, 0), Color("c6ae86"), 4)
				canvas.draw_colored_polygon(
					PackedVector2Array([h + Vector2(25, -7), h + Vector2(47, 0), h + Vector2(24, 7)]), IVORY * body_tint
				)
			lines(PackedVector2Array([top, string, bottom]), Color("efd9aa"), 2)
			# Painted limbs of the bow, separated at its grip.
			cut("bow_top", Vector2(1140, 165), h + Vector2(0, 1), 0)
			cut("bow_base", Vector2(1138, 194), h + Vector2(0, 9), 0, Vector2(1, .86))
			line(h + Vector2(-3, -15), h + Vector2(-3, 19), Color("91683f"), 9)
		arm(bones[0], bones[1], bones[2], Color.WHITE, true)

	func plated():
		var tint = Color("bfa098") if enemy else Color.WHITE
		var q = chest
		for i in 2:
			var p = joint_l[i]
			var f = p[2]
			var shade1 = Color("b4adb0") if !i else Color.WHITE
			var tilt = (p[1] - p[0]).angle() - 1.45
			cut("greave_thigh", Vector2(1089, 680), p[0], tilt, Vector2(1.1, 1.16), tint * shade1)
			cut("greave_shin", Vector2(1108, 728), p[1], (f - p[1]).angle() - 1.29, Vector2(.91, 1.24), tint * shade1)
			cut("greave_foot", Vector2(1111, 754), f, feet[i].tilt * .6, Vector2(.91, .96), tint * shade1)
		var far = q + Vector2(45, 5)
		var hand = far + Vector2(58 + 37 * hit - 23 * wind + 19 * swing_value(), 54 - 31 * hit)
		metal(far, far.lerp(hand, .5) + Vector2(-8, 14), hand, tint * .9)
		cut("cuirass", Vector2(1046, 676), hip, angle, Vector2.ONE, tint)
		var helmet = q + Vector2(-1, -32)
		cut("helm", Vector2(1058, 586), helmet, neckangle + .53 * angle, Vector2.ONE, tint)
		if enemy:
			for dx in [33, 61]:
				var p = helmet + Vector2(dx, -40).rotated(neckangle + .53 * angle)
				dot(p, 8, Color("e88d64"))
			scarf(helmet + Vector2(-17, 1))
		metal(bones[0] + Vector2(-42, -7), bones[1] + Vector2(-30, 0), nearhand + Vector2(10, 0), tint)
		cut("pauldron", Vector2(972, 562), q + Vector2(-51, -17 - 23 * hit), angle - .25 * hit, Vector2.ONE, tint)

	func swing_value():
		return move * sin(phase * TAU)

	func metal(top, mid, bottom, col):
		var f = (mid - top).angle() - 2.1
		cut("steel_arm", Vector2(951, 606), top, f, Vector2(.96, 1.1), col)
		cut("steel_cuff", Vector2(917, 646), mid, (bottom - mid).angle() - .68, Vector2(.87, .93), col)
		cut("steel_glove", Vector2(1177, 686), bottom, 0., Vector2(1.17, 1.14), col)

	func arachnid():
		var hard = sin(phase * TAU) * move
		var b = Vector2(0, -66 + absf(hard) * 3 + 10 * wind - 7 * hit + 3 * recoil)
		b += Vector2(6 * hit - wind * 6 - 4 * recoil, 0)
		for side in 2:
			for i in 4:
				var k = i + side * 4
				var start = b + Vector2([-39, -19, 23, 43, -40, -28, -6, 13][k], [10, 13, 22, 1, 14, 23, 23, 27][k])
				var phase1 = fposmod(phase + i * .5 + side * .22 + .07 * i, 1.)
				var anchor = [-73, -45, 49, 78, -63, -43, -12, 20][k]
				var toe = foot_at(false, phase1, pitch * .62, 12)
				var end = Vector2(
					anchor + toe.sole.x * move, [-16, -10, -12, -25, -4, -1, -1, -5][k] + toe.sole.y * move
				)
				end += Vector2(travel_dir.x - 1., travel_dir.y) * toe.sole.x * move * cross_weight
				var knee = (
					start.lerp(end, .28) + Vector2(5 * signf(end.x - start.x), -17 + sin(phase1 * TAU) * 3 * move)
				)
				# Short coxa runs directly into the painted, curved leg segment.
				line(start, knee, Color("10141f"), 14)
				line(start, knee, Color("45424e"), 10)
				var sgn = 1 if end.x > knee.x else -1
				var col = Color.WHITE if side == 1 else Color("c8c5d2")
				var d = end - knee
				var rot = Vector2(14 * sgn, 38).angle_to(d)
				var z = d.length() / 40.5
				cut("spider_leg", Vector2(316, 134), knee, rot, Vector2(sgn * clampf(z, .91, 1.1), z), col)
			if side == 0:
				cut("spider", Vector2(304, 109), b, .032 * hard + hit * .14)
		for i in 2:
			var p = b + Vector2(31 + 17 * i, 17 - i * 6).rotated(.032 * hard + hit * .14)
			spot(p, 11, 11, Color(.50, .88, 1, .24))

	func hound():
		# Separate back assembly, paws and head. Paw heights follow offset phases.
		var q = TAU * phase
		var lean = sin(q + .6) * move * .08 + .23 * wind - .18 * hit
		var height = -94 + move * 10 * cos(q) + 12 * wind - 17 * hit + 10 * recoil
		var center = Vector2(-6 + hit * 22 - 15 * recoil, height)
		var pelvis = center + Vector2(-58, 10).rotated(lean)
		var chest2 = center + Vector2(69, 12).rotated(lean)
		var tint = Color("f0c5ac") if enemy else Color.WHITE
		cut(
			"wolf_tail",
			Vector2(155, 608),
			pelvis + Vector2(16, -26),
			lean + .20 * sin(q - .54) * move - .22,
			Vector2(1.04, 1.04),
			tint
		)
		for j in 4:
			var front = j >= 2
			var near1 = j % 2 == 1
			var f = fposmod(phase + (.5 if front else 0) + (.12 if near1 else 0), 1)
			var rt = (chest2 if front else pelvis) + Vector2(10 if near1 else -8, 4)
			var arc = clampf((f - .31) / .69, 0., 1.)
			var x = (
				([-105, -57, 62, 110][j]) * (1 - move)
				+ (
					(
						(-91 if !front else 79)
						+ pitch * (.31 - 2 * f + 2 * smoothstep(0., 1., arc))
						+ (8 if near1 else -8)
					)
					* move
				)
			)
			var toe = Vector2(
				x + hit * (33 if front else 9),
				-11 - 36 * move * pow(maxf(0, sin(arc * PI)), 1.2) - (15 * hit if front else 0) - (7 if !near1 else 0)
			)
			var joint = hinge(rt, toe, 49, 61, 1 if front else -1)
			var col = tint * (Color.WHITE if near1 else DEEP)
			fur_limb(rt, joint, front, col)
			var ref0 = Vector2(269, 648) if front else Vector2(113, 654)
			var ref1 = Vector2(334, 687) if front else Vector2(64, 689)
			var poly = "front_paw" if front else "rear_paw"
			var limb = ref1 - ref0
			var d = toe - joint
			var angle1 = limb.angle_to(d)
			var factor = clampf(d.length() / limb.length(), .77, 1.28)
			cut(poly, ref1, toe, angle1, Vector2(factor, factor), col)
		cut("wolf_body", Vector2(181, 622), center, lean, Vector2(1.07, 1.04), tint)
		var h = chest2 + Vector2(23 + hit * 17 - wind * 5, -31 + sin(q) * 7 * move - 9 * recoil)
		cut("wolf_head", Vector2(280, 588), h, lean * .6 + hit * .31 - .3 * wind, Vector2.ONE, tint)
		var eye = h + Vector2(58, -1).rotated(lean * .6 + hit * .31 - .3 * wind)
		if enemy:
			dot(eye, 5, Color("ef8960"))

	func giant_pose():
		var q = TAU * phase
		var thump = sin(2 * q - .44) * move
		var settle = sin(2.7 * t)
		hip = Vector2(
			-8. + 8 * move * cos(q) - 32. * pound + 10. * wind - 13. * hit,
			-197. + thump * 9. + settle * 3. + 51. * pound - 13. * rise + 94. * broken
		)
		bend = (
			.026 * settle
			+ .046 * move * sin(q)
			+ .13 * wind
			- .22 * hit
			+ .092 * recoil
			+ .22 * rise
			- .42 * pound
			- .64 * broken
		)
		for k in 2:
			var f = foot_at(k == 0, phase, pitch, 31.)
			var dx = -69 if k == 0 else 68
			var toe = Vector2(dx + f.sole.x * move, f.sole.y * move + (-7 if k == 0 else 0))
			var start = hip + Vector2(-52 if k == 0 else 59, 20)
			var ankle = toe + Vector2(0, -32)
			var knee = hinge(start, ankle, 87., 87., 1)
			feet.append({"sole": toe, "plant": f.plant || move < .05, "tilt": f.tilt * .51 * move})
			joint_l.append([start, knee, ankle])

	func link(points, b, e, p, q, tint = Color.WHITE, width = 1.):
		var h = e - b
		var end = q - p
		var length = clampf(end.length() / h.length(), .78, 1.24)
		cut(points, b, p, h.angle_to(end), Vector2(width, length), tint)

	func socket(p, r):
		dot(p, r, Color("201e22"))
		dot(p, r - 4, Color("484242"))

	func boot(k):
		var j = joint_l[k]
		var c = Color(.83, .87, .94) if k == 0 else Color.WHITE
		socket(j[0], 35)
		link("giant_thigh", Vector2(217, 304), Vector2(175, 371), j[0], j[1], c, 1.10)
		link("giant_shin", Vector2(172, 371), Vector2(180, 449), j[1], j[2], c)
		cut("giant_knee", Vector2(174, 371), j[1], 0, Vector2.ONE, c)
		cut("giant_foot", Vector2(170, 451), j[2], feet[k].tilt, Vector2.ONE, c)

	func fist(start, near):
		var c = Color.WHITE if near else Color(.71, .77, .83)
		var stride = sin(phase * TAU + .7) * move * (1 if near else -1)
		var point = start + Vector2(-25 + 53 * stride, 218 - 13 * absf(stride))
		if !near:
			point = start + Vector2(-56 + 43 * stride + 22 * rise, 187 - 32 * rise)
			point += Vector2(-38 * hit, -20 * hit)
		else:
			point = point.lerp(start + Vector2(98, -61), wind)
			point = point.lerp(start + Vector2(-206, -7), hit)
			point = point.lerp(start + Vector2(120, -140), rise)
			point.x += 97. * sin(rise * PI) * (1. - smoothstep(-.04, .48, pound))
			point = point.lerp(Vector2(-181, -51), pound)
		point = point.lerp(Vector2(-160 if near else -236, -56), broken)
		var joint = hinge(start, point, 111., 141., -1 if near else 1)
		socket(start, 36)
		socket(joint, 39)
		link("giant_arm", Vector2(367, 136), Vector2(408, 224), start, joint, c, 1.10)
		var cuff = point.lerp(joint, .12)
		var turn = Vector2(-39, 103).angle_to(point - joint)
		cut("giant_fist", Vector2(365, 342), point, turn * .72, Vector2(1.06, 1.07), c)
		link("giant_cuff", Vector2(406, 231), Vector2(381, 320), joint, cuff, c, 1.15)
		if near:
			cut("giant_near", Vector2(346, 127), start, bend - .37 * rise - .13 * wind, Vector2(1.05, 1.05))
		else:
			cut("giant_far", Vector2(136, 142), start, bend, Vector2.ONE, c)

	func draw_giant():
		var far = hip + Vector2(-98, -146).rotated(bend)
		var near = hip + Vector2(91, -145).rotated(bend)
		boot(0)
		fist(far, false)
		boot(1)
		cut("giant_hip", Vector2(247, 280), hip, bend * .45)
		cut("giant_chest", Vector2(245, 278), hip, bend, Vector2(1.06, 1.04))
		var furnace = hip + Vector2(-28, -63).rotated(bend)
		var a1 = (.36 + .06 * sin(t * 9) + heat * .58) * (1. - broken)
		spot(furnace, 123, 96, Color(1, .26, .012, a1))
		spot(furnace, 65, 50, Color(1, .61, .09, a1 * .68))
		var look = hip + Vector2(-31, -184).rotated(bend)
		var face = bend * .46 + sin(t * 2.7) * .026 + .08 * rise - .25 * pound - .22 * broken
		cut("giant_head", Vector2(212, 96), look, face, Vector2(1.03, 1.03))
		for v in [Vector2(-24, -12), Vector2(5, -14)]:
			spot(look + v.rotated(face), 24, 19, Color(1, .24, .02, .60 + .38 * heat))
		fist(near, true)
