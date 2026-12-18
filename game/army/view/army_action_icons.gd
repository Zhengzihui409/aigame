extends RefCounted
## Hand drawn on a 32-unit square. Keep all strokes inside the caller's transform.
const SHADE := Color("101c28")
const SHAPES := {
	"attack":[[5,25,9,21,7,18,10,15,13,17,23,5,29,3,27,10,16,21,18,24,15,26,12,23,8,28]],
	"defend":[[5,7,16,3,27,7,26,17,22,24,16,29,10,24,6,17]],
	"hp":[[16,28,5,17,3,10,6,5,12,4,16,9,21,4,27,5,30,11,27,17]],
	"upgrade":[[3,11,10,4,16,3,22,8,25,6,30,11,23,18,18,13,8,28,4,25,16,11,12,8]],
	"gate":[[3,27,3,5,6,5,6,9,9,9,9,5,12,5,12,12,20,12,20,5,23,5,23,9,26,9,26,5,29,5,29,27,20,27,20,20,16,17,12,20,12,27]],
	"camp":[[2,17,16,3,30,17,26,17,27,27,19,27,16,16,12,27,5,27,6,17]],
	"horn":[[3,12,7,14,14,14,18,11,19,6,29,17,24,17,19,22,11,22,5,18],[2,9,7,11,4,19,1,17],[18,5,21,2,31,15,29,18]],
	"forge":[[3,29,20,6,26,3,28,6,26,10]],
	"star":[[16,2,20,12,30,12,22,19,25,29,16,23,7,29,10,19,2,12,12,12]],
	"move":[[4,26,9,9,28,3,21,22,17,14]],
	"play":[[7,4,28,16,7,28]],
	"skill":[[20,2,5,18,14,18,10,30,27,12,18,13]],
	"speed":[[2,12,29,4,25,11,11,17],[6,18,24,13,20,19,10,23],[9,25,19,21,14,28]],
}
const LINES := {
	"close":[[7,7,25,25],[25,7,7,25]],
	"plus":[[5,16,27,16],[16,5,16,27]],"minus":[[5,16,27,16]],
	"next":[[11,5,22,16,11,27]],"back":[[21,5,10,16,21,27]],
	"check":[[4,17,12,25,28,6]],
	"swap":[[3,11,26,11,20,5],[29,21,6,21,12,27]],
	"advance":[[11,5,4,5,4,27,11,27],[9,16,28,16],[20,8,28,16,20,24]],
	"stock":[[4,16,4,26,28,26,28,16],[16,3,16,20],[8,12,16,20,24,12]],
	"remove":[[4,16,4,26,28,26,28,16],[16,20,16,3],[8,11,16,3,24,11]],
	"stop":[[9,6,9,26],[22,6,22,26]],
	"menu":[[4,8,28,8],[4,16,28,16],[4,24,28,24]],
	"retreat":[[16,6,5,16,16,26],[28,6,17,16,28,26]],
	"follow":[[3,8,11,16,3,24],[13,8,21,16,13,24]],
	"rally":[[3,3,11,11],[11,4,11,11,4,11],[29,29,21,21],[21,28,21,21,28,21],
		[3,29,11,21],[4,21,11,21,11,28],[29,3,21,11],[21,4,21,11,28,11]],
	"focus":[[16,2,16,10],[16,22,16,30],[2,16,10,16],[22,16,30,16]],
	"teleport":[[10,19,16,4,22,19],[16,7,16,23]],
	"clock":[[16,7,16,16,22,20]],
	"eye":[[2,16,9,10,16,8,23,10,30,16,23,22,16,24,9,22,2,16]],
	"auto":[[4,16,6,9,13,5,20,5,26,11],[26,4,26,11,19,11],[28,16,26,23,19,27,12,27,6,21],[6,28,6,21,13,21]],
	"team":[[3,26,4,21,9,18,14,21,15,26],[17,26,18,21,23,18,28,21,29,26]],
}
const ETCH := {
	"defend":[[9,10,16,7,23,10],[16,7,16,24]],
	"attack":[[14,19,25,8],[12,19,15,22]],
	"gate":[[7,14,7,19],[25,14,25,19]],
	"forge":[[22,10,25,6]],"horn":[[19,7,27,17],[9,13,8,21],[13,14,13,22]],
	"camp":[[8,15,16,8,24,15]],"upgrade":[[9,9,14,6,19,10]],
}


static func _points(raw: Array, origin: Vector2, scale: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0,raw.size(),2):
		points.append(origin+Vector2(raw[i],raw[i+1])*scale)
	return points


static func draw(u: CanvasItem, key: String, rect: Rect2, tint: Color) -> void:
	var id: String = {"hold":"defend","attack_move":"attack","pause":"stop"}.get(key,key)
	var s := minf(rect.size.x,rect.size.y)/32.0
	var center := rect.get_center()
	var origin := center-Vector2.ONE*16*s
	for shape in SHAPES.get(id,[]):
		u.draw_colored_polygon(_points(shape,origin,s),tint)
	for line in ETCH.get(id,[]):
		u.draw_polyline(_points(line,origin,s),Color(SHADE if tint.v>.55 else Color("e1b76d"),tint.a*.85),1.7*s,true)
	for line in LINES.get(id,[]):
		u.draw_polyline(_points(line,origin,s),tint,(5 if id=="stop" else 2.7)*s,true)
	match id:
		"clock","focus":
			u.draw_arc(center,11*s,0,TAU,40,tint,2.4*s,true)
			if id=="focus":
				u.draw_circle(center,2.5*s,tint,true,-1,true)
		"priority0","priority1","priority2":
			var n := int(id.right(1))+1
			for i in n:
				var y := 16+(i-(n-1)*.5)*8
				u.draw_polyline(_points([5,y+3,16,y-3,27,y+3],origin,s),tint,3.5*s,true)
		"teleport":
			for i in 2:
				var ring := PackedVector2Array()
				for j in 33:
					ring.append(center+Vector2(cos(j*TAU/32)*13,5+5*i+sin(j*TAU/32)*3)*s)
				u.draw_polyline(ring,tint,1.6*s,true)
		"team":
			for p in [Vector2(-7,-4),Vector2(7,-4),Vector2(0,-10)]:
				u.draw_circle(center+p*s,4*s,tint,true,-1,true)
		"eye": u.draw_circle(center,5*s,tint,true,-1,true)
		"follow": u.draw_circle(center+Vector2(11,0)*s,3*s,tint,true,-1,true)
		"horn":
			u.draw_arc(center+Vector2(-2,4)*s,7*s,-.35,3.45,16,tint,1.9*s,true)
			u.draw_polyline(_points([26,6,29,3],origin,s),tint,1.8*s,true)
		"forge":
			u.draw_arc(center+Vector2(6,5)*s,7*s,-1.4,3.5,28,tint,1.6*s,true)
			u.draw_arc(center+Vector2(1,-6)*s,6*s,3.1,6.4,24,tint,1.6*s,true)
		"attack":
			if key=="attack_move":
				u.draw_polyline(_points([22,29,29,22,29,29],origin,s),tint,2*s,true)
