extends RefCounted
## All scenery is painted once per resize on a retained canvas. The seed is local
## to the artwork so decorations neither drift on pause nor affect battle rolls.
const Ink = preload("res://army/view/army_ink.gd")
const SKY := preload("res://art/valley.svg")
const GLOW := preload("res://art/halo.svg")
const C = preload("res://army/data/config.gd")
const AIR := {
	"wolf_gorge":[Color("082e5590"),Color("5bd6f18e")],
	"spider_nest":[Color("092c22bb"),Color("76c95cb0")],
	"iron_fortress":[Color("351e29b5"),Color("c3644382")],
	"bone_crypt":[Color("122052bd"),Color("5a9cff9c")],
	"monarch_tomb":[Color("650921b2"),Color("eb455583")],
}
var c: Node2D
var rng := RandomNumberGenerator.new()


# Keep the baked field intact. Use a single gradient then a batch of halo sprites.
static func atmosphere(canvas: Node2D, screen: Rect2, theme: String, time: float) -> void:
	var tint: Color = AIR[theme][0]
	var mist: Color = AIR[theme][1]
	var a := screen.position
	var b := a+Vector2(screen.size.x,0)
	canvas.draw_primitive([a,b,b+Vector2(0,470),a+Vector2(0,470)],
		[tint,tint,Color(tint,0),Color(tint,0)],[])
	var moon := Vector2(screen.size.x/2-384,124)
	if theme == "monarch_tomb":
		Ink.circle(canvas,moon,45,Color("cf233cec"),true,-1,true)
		Ink.arc(canvas,moon,45,0,TAU,64,Color("ff9674"),1.4,true)
	# Sparks drift up over the ridgeline, wisps float along the river.
	if theme in ["iron_fortress","bone_crypt"]:
		var fire := theme == "iron_fortress"
		var count := 44 if fire else 15
		for i in count:
			var t := fposmod(i*0.413+time*0.27,1)
			var x := a.x+fposmod(i*239.8+sin(time+i)*19,screen.size.x)
			var y := 212-t*134 if fire else 320+sin(i+time*2)*13
			var size := Vector2(6,15) if fire else Vector2(33,49)
			var glow := Color("ff8736") if fire else Color("55baff")
			canvas.draw_texture_rect(GLOW,Rect2(Vector2(x,y)-size/2,size),false,Color(glow,sin(t*PI)))
	canvas.draw_texture_rect(GLOW,Rect2(moon-Vector2(181,144),Vector2(362,288)),false,mist)
	for i in 7:
		var p := Vector2(a.x+screen.size.x*(i+0.5)/7+sin(time*0.27+i)*47,136+sin(i*3.54)*23)
		canvas.draw_texture_rect(GLOW,Rect2(p-Vector2(242,62),Vector2(484,124)),false,mist)


func paint(canvas: Node2D, projection: Transform2D, width: float) -> void:
	c = canvas
	rng.seed = 4761
	var sky_width := maxf(width,1920)
	c.draw_texture_rect(SKY,Rect2((width-sky_width)/2,-51,sky_width,756),false)
	_light(Vector2(width*0.43,164),Vector2(1050,255),Color("6589a454"))
	# Lower silhouettes are drawn over the stream and behind the near bank.
	c.draw_set_transform_matrix(projection)
	_horizon()
	_stream()
	_track(C.LANE_Y[0])
	_track(C.LANE_Y[1])
	_bridge()
	for y in C.LANE_Y:
		_light(Vector2(124,y),Vector2(447,190),Color("ff903c68"))
		_light(Vector2(835,y),Vector2(350,182),Color("e627484d"))
		_light(Vector2(375,y),Vector2(516,126),Color("b2edff2b"))
	_foreground()
	c.draw_set_transform(Vector2.ZERO)


func _light(p: Vector2, size: Vector2, color: Color) -> void:
	c.draw_texture_rect(GLOW,Rect2(p-size/2,size),false,color)


func _band(a: Vector2, b: Vector2, height: float, top: Color, bottom: Color) -> void:
	var d := Vector2(0,height)
	c.draw_polygon([a,b,b+d,a+d],[top,top,bottom,bottom])


func _pine(base: Vector2, height: float, color: Color) -> void:
	var lean := rng.randf_range(-0.14,0.14)
	var tip := base+Vector2(lean,-1)*height
	c.draw_line(base,tip.lerp(base,0.42),color,height*0.049,true)
	for j in 4:
		var crown := tip.lerp(base,0.14*j)
		var foot := crown+Vector2(-lean*0.27,1)*height*0.35
		var w := height*(0.087+j*0.027)
		var profile := PackedVector2Array([crown,foot+Vector2(w*0.48,-w*0.84),
			foot+Vector2(w*0.77,-w*0.44),foot+Vector2(w*0.6,-w*0.46),
			foot+Vector2(w,0),foot+Vector2(w*0.45,-w*0.15),foot+Vector2(0,w*0.11),
			foot+Vector2(-w*0.4,-w*0.25),foot+Vector2(-w,w*0.04),
			foot+Vector2(-w*0.43,-w*0.74)])
		c.draw_colored_polygon(profile,color)
		if height > 75:
			c.draw_polyline([profile[-2],profile[-1],profile[0]],color.lightened(0.09),1.15,true)


func _horizon() -> void:
	for layer in 3:
		var color: Color = [Color("49658a"),Color("264460"),Color("102b42")][layer]
		var prev := Vector2(-150,185)
		for i in range(-6,48):
			var x := i*25.0
			var y := 166+layer*10+sin(x*0.013+layer*2)*11+sin(x*0.037)*5
			var point := Vector2(x,y)
			if point.x > prev.x:
				_band(prev,point,80,color,Color("112938"))
			prev = point
			var height := rng.randf_range(11,54)*(1.0+0.6*cos(x*0.018))
			if absf(x-226) > 64:
				_pine(point+Vector2(0,9),height,color)
		if layer != 2:
			_light(Vector2(480,181),Vector2(1440,125),Color("92e6ea5e"))
	# Dark pine boughs frame the moonlit clearing.
	for x in [-35,12,60,866,931,995,1060]:
		_pine(Vector2(x,212),rng.randf_range(108,202),Color("0c2136"))
	for i in 13:
		var x := rng.randf_range(100,900)
		_light(Vector2(x,184),Vector2(175,45),Color("79ecc338"))
	# Backlit canopy at the two ends of the valley.
	for side in [-1,1]:
		for j in 10:
			var p := Vector2(500+side*(565-j*16),72-j*6)
			for i in 5:
				var leaf := p+Vector2.from_angle(i*1.75)*rng.randf_range(13,32)
				c.draw_circle(leaf,24-j*1.0,Color("0c2436"),true,-1,true)
				c.draw_circle(leaf-Vector2(0,10),23-j*1.0,Color("091b2e"),true,-1,true)
			if j%3 == 1:
				_vine(p+Vector2(2,32))


func _stream() -> void:
	_band(Vector2(-130,298),Vector2(1150,298),107,Color("0d2039"),Color("477a92"))
	for i in 80:
		var x := rng.randf_range(45,950)
		var y := 333+8*cos(x*0.042)
		_pine(Vector2(x,y),rng.randf_range(18,48),Color("183448"))
	for j in 6:
		_light(Vector2(j*167+78,334),Vector2(380,80),Color("7acbdd87"))
	_band(Vector2(-130,340),Vector2(1150,340),76,Color("367186"),Color("10334c"))
	for j in 110:
		var p := Vector2(rng.randf_range(70,923),rng.randf_range(342,392))
		c.draw_line(p,p+Vector2(rng.randf_range(5,45),-1),Color("95ebdf52"),rng.randf_range(0.6,2),true)
	for x in [145,372,645,841]:
		var p := Vector2(x,382)
		for j in 6:
			_rock(p+Vector2(rng.randf_range(-47,47),rng.randf_range(-7,6)),
				rng.randf_range(12,31),Color("193b4d"))
		# Broken, ivy-covered stone markers.
		var top := p-Vector2(0,rng.randf_range(36,57))
		c.draw_colored_polygon([p-Vector2(13,0),top-Vector2(7,0),top+Vector2(8,5),
			p+Vector2(9,0)],Color("10293a"))
		c.draw_line(top-Vector2(7,0),top+Vector2(8,5),Color("64939a"),2,true)
		c.draw_line(top+Vector2(1,11),top+Vector2(0,24),Color("55abaa"),2,true)
		_tuft(p,22,Color("21594e"))
	for x in [107,305,414,611,767,902]:
		_pine(Vector2(x,402),rng.randf_range(45,81),Color("0b2536"))
		_pine(Vector2(x+18,399),rng.randf_range(36,58),Color("113649"))
	for i in 28:
		var p := Vector2(rng.randf_range(35,965),rng.randf_range(387,395))
		for j in 3:
			var d := Vector2(rng.randf_range(-8,8),rng.randf_range(-26,-13))
			c.draw_line(p,p+d,Color("183a3f"),1.5,true)
			c.draw_line(p+d*0.84,p+d*1.13,Color("854c41"),3.5,true)
			c.draw_circle(p+d*1.14,1.2,Color("f1c581"))


func _edge(x: float, y: float, side: int) -> float:
	return y+side*(49+3.7*sin(x*0.033+y)+2.1*cos(x*0.086+side)+1.2*sin(x*0.19))


func _track(y: float) -> void:
	# The worn path has a smooth crown, a softly bevelled edge and alternating
	# cool slate and warm soil. No grid or repeated paving pattern.
	_band(Vector2(-140,y-42),Vector2(1140,y-42),41,Color("434251"),Color("766963"))
	_band(Vector2(-140,y-1),Vector2(1140,y-1),43,Color("766963"),Color("504e55"))
	for i in range(-12,95):
		var x := i*12.0
		for side in [-1,1]:
			var a := Vector2(x,_edge(x,y,side))
			var b := Vector2(x+12,_edge(x+12,y,side))
			var d := Vector2(0,side)
			if side > 0:
				_band(a,b,22,Color("1b2f32"),Color("0a2132"))
				_band(a+d*21,b+d*21,15,Color("0a2132"),Color("0a213200"))
			_band(a-d*11,b-d*11,side*13,Color("514d54"),Color("444348"))
			_band(a-d*11,b-d*11,-side*13,Color("514d54"),Color("514d5400"))
			_band(a-d*2,b-d*2,side*12,Color("375b4b"),Color("15504b"))
			if rng.randf() < 0.54:
				_rock(a+d*5,rng.randf_range(5,15),Color("345358"))
			_tuft(a+d*6,rng.randf_range(5,14),Color("3d6656").lerp(Color("176254"),rng.randf()))
			if rng.randf() < 0.14:
				_sprig(a+d*4,side)
			if side > 0 and rng.randf() < 0.18:
				_vine(a+d*6)
	for i in 33:
		var p := Vector2(rng.randf_range(-50,1050),y+rng.randf_range(-21,21))
		_light(p,Vector2(rng.randf_range(91,280),rng.randf_range(23,82)),
			Color("3654866b") if i%3 else Color("bc947b39"))
	for i in 76:
		var p := Vector2(rng.randf_range(-45,1050),y+rng.randf_range(-36,36))
		var tone := Color("4a4d58").lerp(Color("827871"),rng.randf())
		_rock(p,rng.randf_range(4,16),tone,0.42)
	for i in 135:
		var a := Vector2(rng.randf_range(-30,1030),y+rng.randf_range(-36,36))
		c.draw_line(a,a+Vector2(rng.randf_range(1,9),-0.75),
			Color("c7c6ad4a") if i%2 else Color("352b414a"),1.35,true)
	for x in [168,273,397,593,719,888]:
		var side := -1 if (x+int(y))%3 else 1
		var point := Vector2(x,_edge(x,y,side))
		_rock(point,9,Color("40515b"))
		_tuft(point+Vector2(7,2),12,Color("76695a"))
		if x%2:
			_grave(point-Vector2(10,0))


func _grave(p: Vector2) -> void:
	c.draw_colored_polygon([p+Vector2(-8,1),p+Vector2(-4,-17),p+Vector2(1,-21),
		p+Vector2(7,-18),p+Vector2(6,-13),p+Vector2(9,-11),p+Vector2(6,1)],Color("192430"))
	c.draw_polyline([p+Vector2(-7,-1),p+Vector2(-4,-17),p+Vector2(1,-21),p+Vector2(7,-18)],
		Color("708081"),1.8,true)
	c.draw_line(p+Vector2(2,-14),p+Vector2(0,-5),Color("485766"),2,true)
	c.draw_line(p+Vector2(-2,-12),p+Vector2(5,-11),Color("485766"),2,true)


func _rock(base: Vector2, size: float, color: Color, flat := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var v := Vector2.from_angle(i*PI/4+0.14)
		v.y = (v.y-0.67)*0.51*flat
		pts.append(base+v*size*rng.randf_range(0.82,1.12))
	c.draw_colored_polygon(pts,color.darkened(0.37))
	var face := PackedVector2Array([pts[0],pts[1]-Vector2(0,size*flat*0.17),pts[3]-Vector2(0,size*flat*0.17),
		pts[4],pts[5],pts[6],pts[7]])
	c.draw_colored_polygon(face,color)
	c.draw_polyline([pts[4],pts[5],pts[6],pts[7]],color.lightened(0.25),1.2,true)


func _tuft(p: Vector2, scale: float, color: Color) -> void:
	var blades := PackedVector2Array([p+Vector2(-scale*0.78,0)])
	for j in 5:
		var dir := Vector2.from_angle(-2.56+j*0.49)*scale*rng.randf_range(0.65,1.23)
		blades.append(p+dir)
		if j < 4:
			blades.append(p+Vector2.from_angle(-2.315+j*0.49)*scale*0.34)
	blades.append(p+Vector2(scale*0.78,0))
	c.draw_colored_polygon(blades,color)
	c.draw_line(blades[3],p,color.lightened(0.21),1.3,true)


func _vine(p: Vector2) -> void:
	for i in rng.randi_range(3,7):
		var q := p+Vector2(sin(i*1.4)*2,4)
		c.draw_line(p,q,Color("143d38"),1.5,true)
		var end := q+Vector2(5 if i%2 else -5,3)
		c.draw_line(q,end,Color("2e7557"),3,true)
		p = q


func _sprig(p: Vector2, side: int) -> void:
	var tip := p+Vector2(0,rng.randf_range(-11,-4)+side)
	_light(tip,Vector2(28,31),Color("58c3ff60"))
	c.draw_circle(tip,1.4,Color("9ddcf6"),true,-1,true)


func _bridge() -> void:
	# Mortared piers support a bowed timber deck. Approach torches use the
	# same world anchors as the stage's animated flame layer.
	for side in [-1,1]:
		var stone := Vector2(500+side*60,349)
		for i in 18:
			var a := PI*i/18
			var b := PI*(i+1)/18
			var u := Vector2(side*(20-16*sin(a)),-62*cos(a))
			var v := Vector2(side*(20-16*sin(b)),-62*cos(b))
			var inset := Vector2(side*21,0)
			c.draw_colored_polygon([stone+u,stone+v,stone+v-inset,stone+u-inset],Color("334552"))
			c.draw_line(stone+u,stone+u-inset,Color("182438"),2,true)
			c.draw_line(stone+u,stone+v,Color("84918a"),1.2,true)
	c.draw_rect(Rect2(445,284,110,136),Color("312435"))
	for j in 11:
		var p := Vector2(449+rng.randf_range(-3,2),284+j*12)
		var wood := Color("524044").lerp(Color("846859"),rng.randf())
		_band(p,p+Vector2(102,0),10.5,wood,wood.darkened(0.29))
		c.draw_line(p,p+Vector2(102,0),Color("ad9274"),1.3,true)
		for k in 3:
			var a := p+Vector2(rng.randf_range(4,71),rng.randf_range(3,9))
			c.draw_line(a,a+Vector2(rng.randf_range(6,29),-0.8),Color("4c302993"),1,true)
		for side in [5,96]:
			c.draw_circle(p+Vector2(side,5),1.6,Color("402a30"))
	for x in [443,556]:
		for j in 3:
			var a := Vector2(x,278+37*j)
			var b := a+Vector2(0,37)
			var mid := a.lerp(b,0.5)+Vector2(-5,2)
			c.draw_polyline([a,mid,b],Color("302533"),7,true)
			c.draw_polyline([a,mid,b],Color("927762"),3,true)
			c.draw_rect(Rect2(a-Vector2(4,4),Vector2(8,22)),Color("593932"))
			c.draw_circle(a,5,Color("d5aa71"))
		for y in [293,404]:
			var p := Vector2(x,y)
			for i in 3:
				var d := Vector2(10+i%2,3)
				var q := p-Vector2(0,i*8)
				_band(q-d,q+Vector2(d.x,-3),7,Color("708383"),Color("374458"))
			c.draw_rect(Rect2(p-Vector2(12,24),Vector2(24,6)),Color("30283b"))
			c.draw_rect(Rect2(p-Vector2(10,27),Vector2(20,4)),Color("ffc070"))
			_light(p,Vector2(103,83),Color("ff933482"))
	_light(Vector2(500,341),Vector2(158,105),Color("aecde533"))


func _foreground() -> void:
	_band(Vector2(-150,512),Vector2(1160,512),126,Color("122a38"),Color("061423"))
	c.draw_rect(Rect2(-150,637,1320,180),Color("061423"))
	for row in 3:
		for i in range(-5,63):
			var x := i*18.0
			var y := 563.0+row*46+13*sin(x*0.022+row)+7*cos(x*0.051)
			var p := Vector2(x,y)
			var tone: Color = [Color("164347"),Color("0e2e35"),Color("091e2c")][row]
			c.draw_circle(p,rng.randf_range(18,33),tone.darkened(0.18),true,-1,true)
			for k in 4:
				var leaf := Vector2.from_angle(-2.6+0.65*k)*rng.randf_range(22,44)
				var left := leaf.orthogonal()*0.23
				var mid := p+leaf*0.56
				c.draw_colored_polygon([p,mid-left,p+leaf,mid+left],
					tone.lightened(rng.randf_range(0,0.055)))
				c.draw_line(p,mid+leaf*0.26,tone.darkened(0.17),1.4,true)
			if rng.randf() < 0.32:
				_rock(p+Vector2(7,5),rng.randf_range(9,31),tone)
			if i%12 == 0 and row == 0:
				_sprig(p-Vector2(5,17),1)
	_band(Vector2(-150,514),Vector2(1160,514),167,Color("06102200"),Color("061022"))
	c.draw_rect(Rect2(-150,681,1320,170),Color("061022"))


# Baked at both target widths. The right edge is the first column of the old
# battlefield. Keep its canopy, road cuts and ground cover across the join.
func district(canvas: Node2D, projection: Transform2D, origin: Vector2, road: Texture2D) -> void:
	c = canvas
	rng.seed = 8161
	c.draw_set_transform(origin)
	_band(Vector2(-1200,-6),Vector2(0,-6),300,Color("0b1632"),Color("567da2"))
	for i in 132:
		c.draw_circle(Vector2(rng.randf_range(-1200,0),rng.randf_range(0,142)),rng.randf_range(0.4,1.2),Color("d5ffff92"))
	_light(Vector2(-496,148),Vector2(1136,252),Color("71bbbb88"))
	var xf := projection.translated(origin)
	c.draw_set_transform_matrix(xf)
	for layer in 3:
		var shade: Color = [Color("325373"),Color("1d405d"),Color("0c2439")][layer]
		for i in range(-58,5):
			var x := i*19
			var y := 116+layer*18+sin(i*0.31+layer*3)*24
			var p := Vector2(x,y)
			var q := Vector2(x+19,116+layer*18+sin((i+1)*0.31+layer*3)*24)
			_band(p,q,175,shade,Color("112438"))
			_pine(p+Vector2(0,15),rng.randf_range(17,60),shade)
		_light(Vector2(-441,128+layer*4),Vector2(920,89),Color("72d2df53"))
	for x in [-820,-761,-709,-61,2]:
		_pine(Vector2(x,142),rng.randf_range(87,148),Color("0a1d32"))
	_band(Vector2(-1100,147),Vector2(90,147),420,Color("14213a"),Color("070f1e"))
	for row in 18:
		var y := 147+row*22
		var x := -1040.0+rng.randf_range(-51,0)
		while x < 72:
			var length := rng.randf_range(32,69)
			var a := Vector2(x,y)
			var b := a+Vector2(length-1,0)
			var shade := Color("283b51").lerp(Color("385061"),rng.randf())
			_band(a,b,21,shade,shade.darkened(0.27))
			c.draw_line(a+Vector2(1,1),b,Color("94bdce45"),1,true)
			if rng.randf() < 0.17:
				c.draw_polyline([a+Vector2(12,0),a+Vector2(18,7),a+Vector2(15,12),a+Vector2(22,20)],Color("08142686"),1,true)
			x += length
	for i in range(-33,3):
		var p := Vector2(i*32,136)
		_band(p,p+Vector2(31,0),25,Color("253b52"),Color("101829"))
		_band(p+Vector2(0,-11),p+Vector2(17,-11),13,Color("516172"),Color("233449"))
		c.draw_line(p,p+Vector2(31,0),Color("b4a27b"),1.7,true)
	for y in C.LANE_Y:
		_avenue(y)
	# The middle road connects the free plots to the two gate approaches.
	_avenue(350,-692,-105)
	_band(Vector2(-131,235),Vector2(-73,235),225,Color("5365768e"),Color("66748676"))
	for x in [-131,-73]:
		c.draw_line(Vector2(x,236),Vector2(x,457),Color("b49c77"),2,true)
	for i in 16:
		var a := Vector2(-130,238+14*i)
		c.draw_line(a,a+Vector2(56,0),Color("21313e"),1.3,true)
	for i in 550:
		var p := Vector2(rng.randf_range(-795,43),rng.randf_range(166,530))
		c.draw_line(p,p+Vector2(rng.randf_range(1,8),0),Color("c9dcd43b") if i%3 else Color("0c182f66"),1.1,true)
	_light(Vector2(-400,310),Vector2(767,430),Color("6bd2d332"))
	_parapet()
	for x in [-697,-477,-283,-72]:
		for y in [175,303,414,533]:
			if x == -72 and y in [303,414]:
				continue
			_lantern(Vector2(x,y))
	for y in C.LANE_Y:
		_light(Vector2(43,y),Vector2(238,108),Color("ff974a8d"))
	_carapace()
	c.draw_set_transform(origin)
	var uv := Vector2(66,720)/road.get_size()
	c.draw_polygon([Vector2(-66,0),Vector2.ZERO,Vector2(0,720),Vector2(-66,720)],
		[Color.TRANSPARENT,Color.WHITE,Color.WHITE,Color.TRANSPARENT],
		[Vector2(uv.x,0),Vector2.ZERO,Vector2(0,1),uv],road)
	c.draw_set_transform(Vector2.ZERO)


func _avenue(y: float, start := -794, end := 70) -> void:
	for edge in [-1,1]:
		var p := Vector2(start,y+edge*34)
		var q := Vector2(end,p.y)
		c.draw_line(p,q,Color("101727"),7,true)
		c.draw_line(p,q,Color("a0866e"),1.6,true)
		for i in range(start,end,43):
			c.draw_circle(Vector2(i,p.y),2.1,Color("dbbd8f"),true,-1,true)
	for row in 4:
		for i in range(start,end,33):
			var p := Vector2(i+row%2*15,y-31+row*16)
			var tint := Color("435068").lerp(Color("62616b"),rng.randf())
			_band(p,p+Vector2(32,0),15,tint,tint.darkened(0.24))
			c.draw_line(p,p+Vector2(31,0),Color("dacdab57"),1,true)
	for x in range(start+100,end,157):
		_light(Vector2(x,y),Vector2(269,81),Color("a1c4c641"))


func _lantern(p: Vector2) -> void:
	_light(p,Vector2(99,49),Color("20cdff83"))
	for j in 3:
		var w := 10-2*j
		_band(p+Vector2(-w,-4*j),p+Vector2(w,-4*j),4,Color("7195a4"),Color("0b162b"))
	var top := p+Vector2(0,-37)
	c.draw_line(top,p+Vector2(0,-9),Color("091125"),8,true)
	c.draw_line(top,p+Vector2(0,-9),Color("7197a9"),2,true)
	for side in [-1,1]:
		c.draw_polyline([top+Vector2(8*side,-7),top+Vector2(6*side,3),top+Vector2(0,8)],Color("151725"),4,true)
		c.draw_line(top+Vector2(7*side,-4),top+Vector2(5*side,4),Color("f9ba75"),1,true)
	_light(top,Vector2(65,81),Color("00bfffcd"))
	c.draw_colored_polygon([top+Vector2(-4,0),top+Vector2(1,-15),top+Vector2(4,0),top+Vector2(0,5)],Color("85fcff"))
	c.draw_circle(top,2.7,Color.WHITE,true,-1,true)


func _carapace() -> void:
	# Tapered ribs under the black basalt plinth. Fanned joints flank a skull
	# facing the two exits. Keep the foreground darker than playable silhouettes.
	_band(Vector2(-1100,546),Vector2(42,546),244,Color("0c2436"),Color("050d1a"))
	for i in range(-20,1):
		var x := i*53
		var p := Vector2(x,547)
		_band(p,p+Vector2(51,0),36,Color("334158"),Color("0d1628"))
		_band(p+Vector2(-2,-3),p+Vector2(52,-3),8,Color("577580"),Color("172537"))
		c.draw_line(p+Vector2(0,-2),p+Vector2(49,-2),Color("b09162"),1.6,true)
		c.draw_line(p+Vector2(0,16),p+Vector2(51,16),Color("101728"),2,true)
		_light(p+Vector2(34,77),Vector2(62,124),Color("1694b68a"))
	for i in range(-11,-2):
		var x := -111+i*69
		var p := Vector2(x,572+6*cos(i*0.8))
		var bevel := rng.randf_range(0.72,1.0)
		var sway := 0.43*sin(i*0.3+2)
		_light(p+Vector2(20,42),Vector2(133,155),Color("16749564"))
		var height := 105+29*cos(i*0.6+3)
		for j in 18:
			var a := j/18.0
			var b := (j+1)/18.0
			var u := p+Vector2(30*sin(a*3.6)+sway*height*a,height*a)
			var v := p+Vector2(30*sin(b*3.6)+sway*height*b,height*b)
			var r := Vector2(20-18*a,0)*bevel
			var s := Vector2(20-18*b,0)*bevel
			c.draw_polygon([u-r,u+r,v+s,v-s],[Color("34445a"),Color("839199"),Color("72818c"),Color("384854")])
			c.draw_colored_polygon([u-r,u+r*0.24,v+s*0.24,v-s],Color("455260"))
			c.draw_line(u+r*0.8,v+s*0.8,Color("c4bca6"),2,true)
			c.draw_line(u-r*0.44,v-s*0.44,Color("7ca6be"),1,true)
			if j == 5:
				c.draw_line(u-r,u+r,Color("100e1e"),9,true)
				c.draw_line(u-r,u+r,Color("997754"),5,true)
				c.draw_line(u-r+Vector2.UP,u+r+Vector2.UP,Color("d5ba8c"),1,true)
				c.draw_circle(u,2,Color("432f32"))
		for j in 3:
			var a := p+Vector2(j*3,-j*3)
			c.draw_colored_polygon([a+Vector2(-33,-14),a+Vector2(9,-23),a+Vector2(32,-8),a+Vector2(20,11),a+Vector2(-6,19),a+Vector2(-31,9)],
				[Color("101626"),Color("566271"),Color("74828a")][j])
		c.draw_polyline([p+Vector2(-27,-18),p+Vector2(16,-29),p+Vector2(36,-11)],Color("b7b6a0"),2,true)
		c.draw_colored_polygon([p+Vector2(-26,-18),p+Vector2(16,-28),p+Vector2(35,-11),p+Vector2(1,1)],Color("abb3aa"))
		c.draw_colored_polygon([p+Vector2(-26,-18),p+Vector2(1,1),p+Vector2(-2,13),p+Vector2(-25,3)],Color("414c5d"))
		var split := rng.randf_range(-8,12)
		c.draw_polyline([p+Vector2(split-6,-19),p+Vector2(split+4,-8),p+Vector2(split+1,1),p+Vector2(split+10,6)],Color("25374c"),2,true)
		if i%2:
			var tip := p+Vector2(-38,-45)
			c.draw_colored_polygon([p+Vector2(-20,1),tip,p+Vector2(10,-15)],Color("435567"))
			c.draw_colored_polygon([p+Vector2(-6,-11),tip,p+Vector2(10,-15)],Color("b9bcb3"))
		for j in 4:
			var a := p+Vector2(rng.randf_range(-21,21),rng.randf_range(-14,4))
			c.draw_line(a,a+Vector2(7,-3),Color("d1d7cd80"),1.2,true)
	var skull := Vector2(-181,599)
	var outline := PackedVector2Array([Vector2(-108,-71),Vector2(-58,-48),Vector2(-11,-44),Vector2(25,-32),
		Vector2(54,-10),Vector2(92,2),Vector2(106,31),Vector2(82,43),Vector2(11,33),
		Vector2(-41,48),Vector2(-86,23),Vector2(-60,9),Vector2(-84,-13),Vector2(-52,-19)])
	for i in outline.size():
		outline[i] += skull
	c.draw_colored_polygon(outline,Color("86969a"))
	c.draw_polyline(outline,Color("b5bda7"),3,true)
	c.draw_colored_polygon([outline[0],outline[1],outline[4],outline[5],outline[6],skull+Vector2(60,14),skull,outline[13]],Color("536371"))
	c.draw_colored_polygon([outline[5],outline[6],skull+Vector2(77,18)],Color("111a29"))
	for i in 7:
		var p := skull+Vector2(4+i*13,30+i)
		c.draw_colored_polygon([p,p+Vector2(11,3),p+Vector2(7,17+i%3*6)],Color("b4b5a5"))
	c.draw_colored_polygon([skull+Vector2(-40,-18),skull+Vector2(26,-2),skull+Vector2(9,21),skull+Vector2(-28,11)],Color("071629"))
	_light(skull+Vector2(0,4),Vector2(93,64),Color("09c5e8"))
	c.draw_line(skull+Vector2(-17,-2),skull+Vector2(9,6),Color("baffff"),4,true)
	c.draw_polyline([outline[0],outline[13],skull+Vector2(-2,-8),outline[4]],Color("d4d3b8"),3,true)
	c.draw_polyline([skull+Vector2(-9,-42),skull+Vector2(-3,-30),skull+Vector2(-9,-28),skull+Vector2(3,-18)],Color("263449"),3,true)
	c.draw_colored_polygon([outline[10],skull+Vector2(-42,23),skull+Vector2(-28,17),skull+Vector2(-6,27),outline[9]],Color("415063"))
	c.draw_colored_polygon([skull+Vector2(-69,4),skull+Vector2(-34,9),skull+Vector2(-59,15)],Color("101a2a"))
	c.draw_colored_polygon([skull+Vector2(-30,44),skull+Vector2(14,57),skull+Vector2(79,64),skull+Vector2(50,76),skull+Vector2(-52,53)],Color("637689"))
	for i in 5:
		var p := skull+Vector2(9+i*13,58+i)
		c.draw_colored_polygon([p,p+Vector2(9,3),p+Vector2(5,-13+i%3*3)],Color("959c93"))
	for j in 3:
		var p := skull+Vector2(-72-j*19,-8+j*14)
		c.draw_polyline([p+Vector2(-31,-7),p+Vector2(-3,9),p+Vector2(19,4)],Color("0a1020"),9,true)
		c.draw_polyline([p+Vector2(-31,-7),p+Vector2(-3,9),p+Vector2(19,4)],Color("98795d"),3,true)
	for x in range(-840,-30,41):
		var p := Vector2(x,544)
		if x < -260:
			_vine(p)
		_tuft(p,9,Color("2e514d"))
	_band(Vector2(-1100,563),Vector2(80,563),148,Color("06102300"),Color("061022"))
	c.draw_rect(Rect2(-1100,711,1200,80),Color("061022"))


func _parapet() -> void:
	# The city ends on a sloping retaining wall, with two buttresses anchored
	# to the same chains as the harness. Avoid filling the left margin with lots.
	c.draw_rect(Rect2(-980,125,245,436),Color("0a1729"))
	_band(Vector2(-850,128),Vector2(-728,128),415,Color("2d4a64"),Color("102436"))
	for y in range(142,543,17):
		var p := Vector2(-737,y)
		c.draw_line(p-Vector2(88,0),p,Color("0b152a"),3,true)
		c.draw_line(p+Vector2(0,-4),p+Vector2(0,15),Color("688c9b"),3,true)
		c.draw_line(p+Vector2(-25 if y%2 else -58,0),p+Vector2(-25 if y%2 else -58,17),Color("0b152a"),2,true)
		_tuft(p+Vector2(7,3),rng.randf_range(10,21),Color("23434a"))
	for y in [192,348,501]:
		var p := Vector2(-757,y)
		_light(p,Vector2(155,67),Color("040c1fcd"))
		for i in 3:
			var q := p-Vector2(0,15*i)
			_band(q-Vector2(26,0),q+Vector2(26,0),15,Color("44526a"),Color("101728"))
			c.draw_line(q-Vector2(28,0),q+Vector2(28,0),Color("a68b65"),2,true)
		var peak := p-Vector2(0,107)
		c.draw_colored_polygon([p+Vector2(-31,-31),peak,p+Vector2(31,-31)],Color("0d2237"))
		c.draw_colored_polygon([p+Vector2(-31,-31),peak,p+Vector2(4,-25)],Color("1c465b"))
		c.draw_line(peak,p+Vector2(4,-25),Color("899ba4"),2,true)
		c.draw_polyline([p+Vector2(-31,-31),p+Vector2(4,-25),p+Vector2(31,-31)],Color("b48b57"),2,true)
		for i in 12:
			var q := p+Vector2(-37+4*i,88-10*i)
			c.draw_circle(q,6,Color("090f20"),false,4,true)
			c.draw_arc(q,5,PI,TAU,10,Color("856c54"),1.5,true)
		_light(p-Vector2(0,30),Vector2(54,52),Color("ff9f458d"))
		c.draw_circle(p-Vector2(0,30),3,Color("f5e4a4"),true,-1,true)
	for x in [-696,-478,-288,-69]:
		for y in [154,522]:
			for j in 8:
				var p := Vector2(x+rng.randf_range(-36,39),y+rng.randf_range(-9,5))
				_rock(p,rng.randf_range(4,12),Color("2d4349"))
				_tuft(p,12,Color("255255"))
	for i in 9:
		_light(Vector2(-742,146+45*i),Vector2(258,192),Color("050d2040"))
