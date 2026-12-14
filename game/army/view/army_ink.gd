extends RefCounted
## Submit small shapes as consecutive untextured quads for GLES canvas batching.
## The transparent one-pixel fringe keeps diagonals smooth without per-shape meshes.


static func line(c: CanvasItem, a: Vector2, b: Vector2, tint: Color, width := 1.0, aa := false) -> void:
	var n := (b - a).orthogonal().normalized()
	var edge := n * (width * 0.5)
	if aa:
		var inner := n * maxf(0, width * 0.5 - 0.5)
		var outer := edge + n * 0.5
		var fade := Color(tint, 0)
		c.draw_primitive([a + outer, b + outer, b + inner, a + inner], [fade, fade, tint, tint], [])
		c.draw_primitive([a - outer, b - outer, b - inner, a - inner], [fade, fade, tint, tint], [])
		if width <= 1:
			return
		edge = inner
	c.draw_primitive([a + edge, b + edge, b - edge, a - edge], [tint], [])


static func polyline(c: CanvasItem, pts: PackedVector2Array, tint: Color, width := 1.0, aa := false) -> void:
	for i in range(1, pts.size()):
		line(c, pts[i-1], pts[i], tint, width, aa)


static func arc(c: CanvasItem, center: Vector2, radius: float, start: float, end: float,
		count: int, tint: Color, width := 1.0, aa := false) -> void:
	var prev := Vector2.from_angle(start)
	var inner := radius - width * 0.5
	var outer := radius + width * 0.5
	var fade := Color(tint, 0)
	for i in range(1, count):
		var next := Vector2.from_angle(lerpf(start, end, float(i) / (count-1)))
		c.draw_primitive([center + prev * inner, center + prev * outer,
			center + next * outer, center + next * inner], [tint], [])
		if aa:
			for r in [inner, outer]:
				var edge: float = r + (-0.7 if r == inner else 0.7)
				c.draw_primitive([center + prev * r, center + prev * edge,
					center + next * edge, center + next * r], [tint, fade, fade, tint], [])
		prev = next


static func circle(c: CanvasItem, center: Vector2, r: float, tint: Color,
		filled := true, width := -1.0, aa := false) -> void:
	if r <= 0:
		return
	var count := clampi(ceili(sqrt(r) * 5), 6, 36)
	if not filled:
		arc(c, center, r, 0, TAU, count, tint, width, aa)
		return
	if r <= 4:
		# Rounded bar caps and sparks dominate the count at the height of a battle.
		var x := Vector2(r * 0.42, 0)
		var y := Vector2(0, r)
		var a := Vector2(0, r * 0.42)
		var b := Vector2(r, 0)
		c.draw_primitive([center-x-y,center+x-y,center+x+y,center-x+y], [tint], [])
		c.draw_primitive([center+x-y,center+b-a,center+b+a,center+x+y], [tint], [])
		c.draw_primitive([center-x-y,center-b-a,center-b+a,center-x+y], [tint], [])
		return
	var prev := Vector2.RIGHT
	var fade := Color(tint, 0)
	var inner := maxf(0, r - 0.4) if aa else r
	for i in range(1, count + 1):
		var next := Vector2.from_angle(i * TAU / count)
		c.draw_primitive([center, center + prev * inner, center + next * inner, center], [tint], [])
		if aa:
			c.draw_primitive([center + prev * inner, center + prev * (r+0.4),
				center + next * (r+0.4), center + next * inner], [tint, fade, fade, tint], [])
		prev = next


static func fill(c: CanvasItem, points: PackedVector2Array, tint: Color) -> void:
	if points.size() == 3:
		c.draw_primitive([points[0], points[1], points[2], points[0]], [tint], [])
		return
	var indices := Geometry2D.triangulate_polygon(points)
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		c.draw_primitive([a, points[indices[i+1]], points[indices[i+2]], a], [tint], [])
