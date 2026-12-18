extends Node2D
## Retained western parapet. X = 0 here is the projected foot of the wall.
## Source coordinates below refer to our courtyard and gatehouse sheets.
const Art = preload("res://army/view/army_theme.gd")
const Ink = preload("res://army/view/army_ink.gd")
const C = preload("res://army/data/config.gd")
const YARD := preload("res://army/art/v11/citadel_courtyard.webp")
const HALO := preload("res://art/halo.svg")
const ICE := Color("a4e6fa")
const TOWER := [67,55,143,20,249,47,249,111,233,131,233,358,245,386,245,401,
	208,414,142,429,110,416,113,371,119,264,118,224,85,217,85,130,66,98]
var xf: Transform2D
var layout: Dictionary
var hits := {}
var crossings := {}
var repaired := -10.
var bases := []
var east := Node2D.new()


func _init() -> void:
	east.draw.connect(_entrances)


func configure(field: Dictionary, projection: Transform2D) -> void:
	layout = field
	xf = projection
	bases.clear()
	for home in field.home_obstacles:
		bases.append((xf*home).grow_individual(0,88,0,4))
	east.visible = true
	east.queue_redraw()
	queue_redraw()


func _cut(sheet: Texture2D, coords: Array, pivot: Vector2, anchor: Vector2,
		scale_by: Vector2, tint: Color) -> void:
	var poly := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in range(0,coords.size(),2):
		var v := Vector2(coords[i],coords[i+1])
		poly.append(anchor+(v-pivot)*scale_by)
		uv.append(v/sheet.get_size())
	draw_polygon(poly,[tint],uv,sheet)


func _shadow(p: Vector2, span: Vector2, strength := .86) -> void:
	draw_texture_rect(HALO,Rect2(p-span*.5,span),false,Color("0b1422",strength))


func _stone(a: Vector2, b: Vector2, c: Vector2, d: Vector2, src: Rect2, tint: Color, target: Node2D = self) -> void:
	var size := YARD.get_size()
	target.draw_primitive([a,b,c,d],[tint],[src.position/size,Vector2(src.end.x,src.position.y)/size,
		src.end/size,Vector2(src.position.x,src.end.y)/size],YARD)


func _bend(y: float) -> float:
	# Setbacks at the towers affect the crest, never the contact line.
	return -48.+12.*sin(y*.013)+7.*sin(y*.022)


func _fir(base: Vector2, h: float, seed: int) -> void:
	# Build the foliage from short, overlapping watercolour brush marks.
	# Do not stretch a distant background pine to the size of a canopy.
	east.draw_line(base,base-Vector2(0,h*.86),Color("1c2028"),h*.047,true)
	east.draw_line(base+Vector2(2,0),base-Vector2(0,h*.84),Color("665449"),h*.017,true)
	var tips := PackedVector2Array()
	var shade := PackedVector2Array()
	for layer in range(9,0,-1):
		var axis := base-Vector2(0,h*(1.-.078*layer))
		var w := h*(.037+.023*layer)*(.95+.16*sin(seed*3.9+layer*15))
		for side: float in [-1.,1.]:
			var end: Vector2 = axis+Vector2(w*side*(1.+.14*sin(seed+layer*3)),w*.67+8)
			var wash := Color("97b7b4") if side<0 else Color("749299")
			var block := Rect2(46+seed*3,26+layer*5,63,54)
			for j in 4:
				var a := axis.lerp(end,j*.25)
				var b := axis.lerp(end,(j+1)*.25)
				var n := Vector2(side*3,(w*.77+16)*(1.-j*.24))
				var k := Vector2(side*4,(w*.77+16)*(.76-j*.24))
				var d := Vector2(side*w*.15,w*.18+5)
				_stone(a-n*.48,b-k*.48,b+k*.56+d,a+n*.56,block,wash,east)
				tips.append_array([a-n*.45,b-k*.45])
				shade.append_array([a+n*.56,b+k*.56+d])
	east.draw_multiline(tips,Color("87969835"),1.4,true)
	east.draw_multiline(shade,Color("08182774"),1.3,true)
	east.draw_line(base-Vector2(0,h),base-Vector2(0,h*.9),Color("1e3033"),3,true)


func _brook(p: Vector2) -> void:
	# Continuous piece of the valley stream bending out of the field.
	var river := preload("res://army/art/v11/battle_valley.webp")
	var size := river.get_size()
	for j in 23:
		var from := p+Vector2(29+j*21,87+19*sin(j*.39))
		var to := p+Vector2(29+(j+1)*21,87+19*sin((j+1)*.39))
		var u := 262.+j*20.
		var edge := Color(Color.WHITE,smoothstep(0,3,j)*(1.-smoothstep(16,23,j)))
		var right := Color(Color.WHITE,smoothstep(0,3,j+1)*(1.-smoothstep(16,23,j+1)))
		for strip in 3:
			var y := [-70.,-31.,28.,67.]
			var v := [494.,520.,569.,600.]
			var a := Vector2(0,y[strip])
			var b := Vector2(0,y[strip+1])
			var top := float(strip>0)
			var bottom := float(strip<2)
			east.draw_primitive([from+a,to+a,to+b,from+b],
				[Color(edge,edge.a*top),Color(right,right.a*top),Color(right,right.a*bottom),Color(edge,edge.a*bottom)],
				[Vector2(u,v[strip])/size,Vector2(u+20,v[strip])/size,Vector2(u+20,v[strip+1])/size,
				Vector2(u,v[strip+1])/size],river)


func _draw() -> void:
	if layout.is_empty():
		return
	var yard: Rect2 = xf*layout.yard
	var start := yard.position.y-415
	var count := ceili((yard.size.y+845)/32.)
	for j in count:
		var y := start+j*32
		_shadow(Vector2(-58,y),Vector2(310,167),.68)
		_shadow(Vector2(0,y),Vector2(99,101),.82)
	var joints := PackedVector2Array()
	# Continuous facade, inclined cap and alternating merlons.
	for j in count:
		var y := start+j*32
		var a := Vector2(_bend(y),y-38)
		var b := Vector2(_bend(y+32),y-6)
		var foot := Vector2(9+3*sin(j*.62),y)
		var end := Vector2(9+3*sin((j+1)*.62),y+32)
		var inner := Vector2(-51,-11)
		var block := Rect2(1330+(j%3)*21,345+(j%5)*29,82,35)
		_stone(a,foot,end,b,block,Color("d2d2ca"))
		_stone(a+inner,b+inner,b,a,Rect2(1342+j%3*30,364,39,86),Color("a4a8b7"))
		_stone(a+inner+Vector2(-11,13),b+inner+Vector2(-11,13),b+inner,a+inner,block,Color("747889"))
		var h := Vector2(-7,-16)
		var step := b.lerp(a,.37)
		var cap := Vector2(-15,-5)
		_stone(a+h,step+h,step, a,block,Color("dbd7ce"))
		_stone(a+h+cap,step+h+cap,step+h,a+h,block,Color("fff5de"))
		_stone(step+cap+h,step+h,step,step+cap,block,Color("797e90"))
		joints.append_array([a+h,step+h,a,step,foot,end])
	draw_multiline(joints,Color("141f2ba6"),1.7,true)
	var gate: Vector2 = xf*layout.gate
	for row in [-3,-2,-1,1,2,3]:
		var base := gate+Vector2(-43,321*row+48)
		var s := .73 if abs(row)%2 else .88
		if abs(row)==2:
			base.x -= 2
			_shadow(base,Vector2(250,111))
			# Tie the shaded return into the tower's projecting cap.
			var o := base-Vector2(7,0)
			_stone(o+Vector2(-43,-151),o+Vector2(8,-151),o+Vector2(8,7),o+Vector2(-43,-14),
				Rect2(1340,345,70,183),Color("798597"))
			_cut(Art.atlas("structures_wc"),[294,118,354,98,427,115,427,154,415,172,415,328,
				424,367,349,383,349,151,294,145],Vector2(357,372),
				base,Vector2(.91,.66),Color("c3ccdc"))
			continue
		_shadow(base,Vector2(265,93))
		_cut(Art.atlas("structures_wc"),TOWER,Vector2(155,414),base,Vector2(s*1.2,s*.74),Color("adbcd0"))
		_shadow(base+Vector2(0,4),Vector2(214,50),.52)
	_shadow(gate,Vector2(400,143))
	Art.draw_structure_wc(self,"gatehouse_intact",Rect2(gate-Vector2(194,239),Vector2(306,300)),Color("cdd1df"))


func _entrances() -> void:
	if layout.is_empty():
		return
	# A high wooded pass and a low ford behind the two real flanks.
	for exit in layout.exits:
		var p := xf*Vector2(exit)
		if exit.y < layout.gate.y-100:
			for i in 12:
				var q := p+Vector2(50+(i%6)*64,-52+floori(i/6.)*190+24*sin(i*3.7))
				q.x += 19*sin(i*2.57)
				var h := .87+.95*absf(cos(i*1.21))
				east.draw_texture_rect(HALO,Rect2(q-Vector2(107,32),Vector2(214,64)),false,Color("0b1422",.8))
				_fir(q,h*107,i)
		elif exit.y > layout.gate.y+100:
			_brook(p)


func reset_impacts() -> void:
	hits.clear()
	crossings.clear()
	repaired = -10.


func record(events: Array, clock: float) -> void:
	for event in events:
		if event.type == "gate_hit" and event.has("pos"):
			hits[event.pos] = clock
		elif event.type == "city_repair":
			repair(clock)


func repair(clock: float) -> void:
	hits.clear()
	repaired = clock


func cross(uid: int, pos: Vector2, clock: float) -> void:
	crossings[uid] = [pos,clock]


func passage(c: Node2D, u: Dictionary, time: float) -> void:
	var p: Vector2 = u.feet
	var veil := smoothstep(-142.,-88.,p.x)*(1.-smoothstep(-23.,14.,p.x))
	if p.x < -145.:
		for box: Rect2 in bases:
			if box.has_point(p):
				veil = .75
				break
	if veil>0:
		u.pose.exit_tint = Color.WHITE.lerp(Color(.76,1.26,1.49,.56),veil)
		var size: Vector2 = Vector2(.98,1.42)*u.height
		c.draw_texture_rect(HALO,Rect2(p-size*Vector2(.5,.85),size),false,Color(ICE,.33*veil))
	else:
		u.pose.erase("exit_tint")
	if crossings.has(u.uid):
		var pulse: Array = crossings[u.uid]
		var t: float = (time-pulse[1])/.32
		var at: Vector2 = pulse[0]
		c.draw_texture_rect(HALO,Rect2(at-Vector2(41,41),Vector2(82,66)),false,Color(ICE,.37*(1.-t)))
		for i in 4:
			var drop := at+Vector2(sin(i*5.)*(9+15*t),-t*(18+7*i))
			c.draw_line(drop,drop+Vector2(1,6),Color(ICE,.62*(1.-t)),1.6,true)


func restore(state: Dictionary) -> void:
	# On resume recover recent cracks without replaying projectiles or sound.
	for row in state.get("report",{}).get("gate_hits",[]):
		var age: float = (state.tick-row.tick)*C.STEP
		if age<8. and row.has("pos"):
			hits[row.pos] = -age


func feedback(c: Node2D, view: Rect2, time: float, state: Dictionary, preview: bool) -> void:
	for uid in crossings.keys():
		if time-crossings[uid][1]>.32:
			crossings.erase(uid)
	for pos in hits.keys():
		var age: float = time-hits[pos]
		if age>8.:
			hits.erase(pos)
			continue
		var p := xf*Vector2(pos)
		if not view.grow(80).has_point(p):
			continue
		var fade := 1.-smoothstep(5.,8.,age)
		var a := p
		for i in 6:
			var b := p+Vector2(-5*(i+1)+4*sin(i*4+p.y),-5*(i+1)+4*cos(i*3+p.y))
			Ink.line(c,a,b,Color("121829",fade),3,true)
			Ink.line(c,a+Vector2.DOWN*2,b+Vector2.DOWN*2,Color("d4c3aa",.54*fade),1,true)
			if i==2:
				Ink.line(c,b,b-Vector2(17,2),Color("151c2a",fade),2,true)
			a = b
		if age<.57:
			var t := age/.57
			c.draw_texture_rect(HALO,Rect2(p-Vector2(55,51),Vector2(110,102)),false,Color("ff9b67",.64*(1.-t)))
			for i in 7:
				var q := p+Vector2((14+i*5)*t,58*t*t-(41+6*sin(i))*t+12*t*sin(i*4))
				var r := Vector2(2+i%3,1).rotated(i+t*7.)
				c.draw_primitive([q-r,q+r*.6-r.orthogonal(),q+r,q+r.orthogonal()],
					[Color("bab1a5",1.-t),Color("676371",1.-t),Color("37374c",1.-t),Color("908675",1.-t)],[])
	if time-repaired<1.1 and view.position.x<100:
		var t := (time-repaired)/1.1
		for i in 16:
			var q := Vector2(-30+sin(i*4.)*21,(xf*layout.gate).y-625+83*i-80*t)
			c.draw_texture_rect(HALO,Rect2(q-Vector2(60,92),Vector2(120,184)),false,Color(ICE,.49*(1.-t)))
	var seen := {}
	for row in state.wave.get("plan",[]):
		if not row.has("pos") or row.pos in seen or row.get("cancelled",false) or row.get("actual_tick",-1)>=0:
			continue
		if not preview and (not row.has("due_tick") or row.due_tick<state.tick or row.due_tick-state.tick>C.SCOUT_LEAD):
			continue
		seen[row.pos] = true
		var p := xf*Vector2(row.pos)
		if view.grow(90).has_point(p):
			for i in 5:
				var t := fposmod(time*1.1+i*.21,1.)
				var q := p+Vector2(26*sin(i*4.)-12*t,9*cos(i*4.)-23*t)
				c.draw_texture_rect(HALO,Rect2(q-Vector2(40,24),Vector2(80,48)),false,
					Color("e4ad82",.29*sin(t*PI)))
