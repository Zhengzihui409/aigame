extends RefCounted
const Ink = preload("res://army/view/army_ink.gd")
## Foot-relative silhouettes shared between battle and cards. All art faces right
## in local space. Only the presentation transform mirrors enemies.
const WEB := preload("res://art/web.svg")
const HALO := preload("res://art/halo.svg")
const SHADOW := preload("res://art/shadow.svg")
const ICE := Color("a7ecff")
const INK := Color("080c18")
const BONE := Color("f0efda")
const SOUL := Color("39ffae")
const RED := Color("ff3d35")
const ROWS := ["skeleton","web","spider","marrow","bone_thrall","bone_guard","archer","armored","wolf"]
const CELL := Vector2(192,144)
const PIVOT := Vector2(90,128)
const RES := 1.5
const POSES = preload("res://army/art/poses.png")
const ALIAS := {"enemy_bone":"bone_guard","enemy_armor":"armored",
	"enemy_archer":"archer","enemy_wolf":"wolf"}
# Height on the road, then local art bounds for fitting the portrait.
const HEIGHT := {"skeleton":66, "bone_thrall":42, "bone_guard":61, "wolf":44,
	"archer":68, "armored":84, "spider":51}
const BOUNDS := {
	"skeleton":Rect2(-40,-103,91,108), "bone_thrall":Rect2(-30,-103,62,108),
	"bone_guard":Rect2(-30,-103,89,108), "archer":Rect2(-40,-110,104,116),
	"armored":Rect2(-47,-119,107,125), "wolf":Rect2(-73,-65,146,70),
	"spider":Rect2(-68,-76,138,81)}
var c: CanvasItem
var opacity := 1.0


## Call from a Control or Node2D _draw(). No dependencies on the live battle.
static func draw_portrait(canvas: CanvasItem, kind: String, organs: Array, rect: Rect2) -> void:
	kind = ALIAS.get(kind,kind)
	if not BOUNDS.has(kind) or not rect.has_area():
		return
	var bounds: Rect2 = BOUNDS[kind]
	var s := minf(rect.size.x/bounds.size.x,rect.size.y/bounds.size.y)*0.94
	var face := -1 if kind in ALIAS.values() else 1
	var scale := Vector2(face,1)*s
	canvas.draw_set_transform(rect.get_center()-bounds.get_center()*scale,0,scale)
	_pose(canvas, kind, organs, 0, 0, 0)
	canvas.draw_set_transform(Vector2.ZERO)


static func _pose(canvas: CanvasItem, kind: String, organs: Array, step: float, reach: float, hurt: float) -> void:
	var key := kind
	if kind == "skeleton" and "web_silk" in organs:
		key = "web"
	elif kind == "spider" and "bone_marrow" in organs:
		key = "marrow"
	# Quantize only the limbs. Feet, recoil, tilt, impact and gait phase remain continuous.
	var frame := roundi(4 + step * 4)
	if reach > 0.115:
		frame = 8 + clampi(roundi(reach / 0.23), 1, 5)
	var src := Rect2(CELL * RES * Vector2(frame, ROWS.find(key)), CELL * RES)
	var tint := Color.WHITE + Color(1.6, 1.2, 0.8, 0) * hurt * hurt
	canvas.draw_texture_rect_region(POSES, Rect2(-PIVOT, CELL), src, tint)


func _color(color: Color) -> Color:
	return Color(color, color.a * opacity)


func _shape(coords: Array, color: Color, border := 0.0, offset := Vector2.ZERO) -> void:
	var pts := PackedVector2Array()
	for i in range(0,coords.size(),2):
		pts.append(offset+Vector2(coords[i],coords[i+1]))
	c.draw_colored_polygon(pts,_color(color))
	pts.append(pts[0])
	c.draw_polyline(pts,_color(INK if border > 0 else color),maxf(border,0.8),true)


func _oval(p: Vector2, radius: Vector2, color: Color, border := 0.0) -> void:
	var points := PackedVector2Array()
	for i in 24:
		points.append(p+Vector2.from_angle(i*TAU/24)*radius)
	c.draw_colored_polygon(points,_color(color))
	points.append(points[0])
	c.draw_polyline(points,_color(INK if border > 0 else color),maxf(border,0.8),true)


func _stroke(points: PackedVector2Array, color: Color, width: float, border := 0.0) -> void:
	if border > 0:
		c.draw_polyline(points,_color(INK),width+2*border,true)
	c.draw_polyline(points,_color(color),width,true)


func _glow(p: Vector2, radius: float, tint: Color) -> void:
	c.draw_texture_rect(HALO,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false,tint)


func _limb(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	# Rounded bone ends avoid sharp miter spikes when a joint bends back.
	var finish := b-a
	var length := finish.length()
	if length < 0.1:
		return
	var normal := finish.orthogonal().normalized()*width*0.5
	c.draw_line(a,b,_color(INK),width+4.6,true)
	for p in [a,b]:
		c.draw_circle(p,width*0.63+2.2,_color(INK),true,-1,true)
	c.draw_line(a,b,_color(color),width,true)
	for p in [a,b]:
		c.draw_circle(p,width*0.63,_color(color),true,-1,true)
	c.draw_line(a+normal*0.56,b+normal*0.56,_color(color.darkened(0.22)),1.2,true)


func _body(kind: String, organs: Array, step: float, reach: float) -> void:
	opacity = 0.67 if kind == "bone_thrall" else 1.0
	match kind:
		"spider":
			_spider(step,reach,"bone_marrow" in organs)
		"wolf":
			_wolf(step,reach)
		"armored":
			_iron(step,reach)
		_:
			_skeleton(kind,step,reach,"web_silk" in organs)


func render(canvas: Node2D, u: Dictionary, feet: Vector2, time: float, tick: int,
		moving: bool, attack: float, hurt: float) -> void:
	c = canvas
	var enemy: bool = u.enemy
	var thrall: bool = u.is_summoned_minion
	var fused: bool = u.organs.size() > 1 or (u.kind == "skeleton" and "web_silk" in u.organs) or (
		u.kind == "spider" and "bone_marrow" in u.organs)
	var kind: String = ALIAS.get(u.kind,u.kind)
	var phase: float = time * (16 if kind == "wolf" else 11) + u.uid * 1.7
	var walk := float(moving and u.root_until <= tick)
	var step := sin(phase) * walk
	var bob := -absf(step) * 3.2 + sin(time * 3.1 + u.uid) * 1.1
	var height: float = HEIGHT[kind]
	var aura := Color("ff3a48") if enemy else Color("25efc4")
	if thrall or fused:
		aura = ICE
	var shadow := Vector2(36,12) if not thrall else Vector2(23,8)
	c.draw_texture_rect(SHADOW, Rect2(feet-shadow,shadow*2),false)
	c.draw_texture_rect(SHADOW, Rect2(feet-shadow*0.76,shadow*1.52),false)
	c.draw_texture_rect(HALO, Rect2(feet - Vector2(48,25),Vector2(96,42)),false,Color(aura,0.57))
	if enemy:
		# Barb-shaped bases read as attackers even at zero saturation.
		for i in 2:
			var p := feet + Vector2(14*i-23,1)
			Ink.polyline(c, [p+Vector2(9,-5),p,p+Vector2(9,5)],Color("ff705e"),2,true)
	elif fused:
		c.draw_set_transform(feet,0,Vector2(1.17,0.4))
		Ink.arc(c, Vector2.ZERO,27,0,TAU,48,ICE,2.5,true)
		for i in 14:
			var v := Vector2.from_angle(i*TAU/14+time*0.55)
			Ink.line(c, v*23,v.rotated(0.08)*31,Color.WHITE,1.6,true)
	else:
		c.draw_set_transform(feet,0,Vector2(1,0.32))
		Ink.arc(c, Vector2.ZERO,18,0,TAU,40,aura,2,true)
	var facing := -1.0 if enemy else 1.0
	# A quick contact beat followed by the smaller opposite recoil.
	var reach := attack*(1.0+0.55*sin(attack*PI))
	var recoil := hurt*sin((1-hurt)*TAU+0.7)
	var origin := feet + Vector2((reach*7-recoil*7)*facing,bob-absf(recoil)*2)
	var stretch := Vector2(1.0+reach*0.055-recoil*0.07,1.0-reach*0.045+recoil*0.045)
	var scale: float = height/(-BOUNDS[kind].position.y)
	c.draw_set_transform(Vector2.ZERO)
	if thrall:
		_glow(feet-Vector2(0,20),30,Color(ICE,0.58))
	var lean := reach*0.12-recoil*0.16
	if kind in ["spider","wolf"]:
		lean *= 0.65
	c.draw_set_transform(origin,facing*lean,Vector2(facing,1)*scale*stretch)
	_pose(c,kind,u.organs,step,reach,hurt)
	c.draw_set_transform(Vector2.ZERO)
	if u.root_until > tick:
		c.draw_texture_rect(WEB,Rect2(feet-Vector2(38,62),Vector2(76,72)),false)
	elif u.slow_until > tick:
		c.draw_texture_rect(WEB,Rect2(feet-Vector2(26,13),Vector2(52,22)),false,Color(ICE,0.75))
	if not enemy and u.stable_ticks_left <= 0 and u.decay_rate_per_sec > 0:
		var p := feet - Vector2(7,height*0.72)
		var crack := PackedVector2Array([p,p+Vector2(7,7),p+Vector2(1,10),p+Vector2(9,21)])
		Ink.polyline(c, crack,Color("462e60"),3.5,true)
		Ink.polyline(c, crack,Color("eab9ff"),1.4,true)
		for i in 7:
			var t := fposmod(time*0.63+i/7.0,1)
			var a := feet+Vector2(-13+sin(i*7.0+t*4)*10,-t*height)
			Ink.line(c, a,a+Vector2(1,-5),Color(0.86,0.64,1,1-t),2,true)
	_bar(feet-Vector2(0,height+6),u)


func _skeleton(kind: String, step: float, reach: float, silk: bool) -> void:
	var thrall := kind == "bone_thrall"
	var archer := kind == "archer"
	var enemy := kind in ["bone_guard","archer"]
	var bone := Color("958b8c") if enemy else (ICE if thrall else BONE)
	var shade := Color("595161") if enemy else Color("879eae")
	var eye := RED if enemy else (ICE if thrall else SOUL)
	var thickness := 4.0 if thrall else 6.0
	# Pivoting knees and alternating kicks keep the grounded toe on the baseline.
	for side in [-1,1]:
		var stride: float = side*step
		var toe := Vector2(side*11+stride*9,minf(stride,0)*8-3)
		var knee := toe*0.51+Vector2(5,-14)
		var color := bone if side == 1 else bone.darkened(0.18)
		_limb(Vector2(side*6,-30),knee,thickness,color)
		_limb(knee,toe,thickness-0.8,color)
		_oval(toe+Vector2(4,0),Vector2(8,3.6),color,2.6)
	# Spine, pelvis and open ribs.
	_stroke([Vector2(-1,-63),Vector2(-4,-42),Vector2(0,-29)],shade,7,3)
	_shape([-15,-34,-5,-32,0,-34,12,-35,8,-26,-1,-23,-11,-27],bone,3)
	for j in (2 if thrall else 3):
		var y := -55+j*7
		var r := 14-j*2
		_stroke([Vector2(-r,y+4),Vector2(-r+3,y),Vector2(2,y+3),
			Vector2(r,y),Vector2(r+1,y+4)],bone,3.6,1.65)
	_stroke([Vector2(2,-54),Vector2(2,-37)],bone,3.6)
	var wrist := Vector2(-21-step*6,-30+step*4)
	if archer:
		wrist = Vector2(8+reach*20,-43)
	if not thrall:
		var back_elbow := Vector2(-18,-40) if archer else Vector2(-25,-43)
		_limb(Vector2(-12,-52),back_elbow,5,bone)
		_limb(back_elbow,wrist,5,bone)
		_oval(wrist,Vector2(5,5),bone,2.4)
	if archer:
		_shape([-15,-52,-38,-57,-26,-67,-33,-84,-21,-99,0,-107,19,-98,27,-78,
			22,-56,9,-49],Color("601936"),4)
		_shape([-31,-85,-14,-100,1,-103,16,-97,-5,-96,-26,-78],Color("b12b39"))
	_skull(bone,shade,eye,thrall)
	if archer:
		_shape([-27,-62,-23,-86,-12,-96,4,-101,21,-95,28,-85,12,-90,-7,-84,-12,-69],Color("861d32"),3)
		_shape([-26,-58,-13,-63,10,-55,19,-59,14,-50,-2,-48],Color("982535"),2)
	var grip := Vector2(42,-38) if archer else Vector2(26+reach*11,-37+reach*4)
	var elbow := Vector2(16+reach*3,-35)
	_limb(Vector2(12,-50),elbow,thickness,bone)
	_limb(elbow,grip,thickness,bone)
	if archer:
		_bow(wrist)
	elif not thrall:
		var end := grip+Vector2(8+reach*13,-32+reach*15)
		if enemy:
			_stroke([grip+Vector2(-3,10),end],Color("895943"),5,2.5)
			_shape([-6,2,-3,-7,11,-11,18,-4,16,11,5,6],Color("8c4a37"),3,end)
			_shape([11,-10,18,-4,16,10,12,4],Color("ccb5a0"),0,end)
		else:
			_stroke([grip+Vector2(-3,9),end],BONE,6,2.4)
			for side in [-1,1]:
				_oval(end+Vector2(side*4,side),Vector2(4.8,5),BONE,2)
	_oval(grip,Vector2(5,5),bone,2.4)
	if silk and not enemy and not thrall:
		_silk(wrist,grip)


func _skull(bone: Color, shade: Color, eye: Color, broken: bool) -> void:
	# The cranium projects over a narrower jaw. The near socket is larger.
	_oval(Vector2(1,-80),Vector2(21.5,18.5),shade,4)
	_oval(Vector2(4,-82),Vector2(18,15),bone)
	_shape([-14,-76,21,-79,21,-68,16,-65,15,-56,-3,-56,-6,-64,-14,-67],bone)
	_stroke([Vector2(-14,-68),Vector2(-6,-64),Vector2(-3,-56),Vector2(15,-56),
		Vector2(16,-65),Vector2(21,-68),Vector2(21,-76)],INK,3)
	_shape([-14,-80,-8,-74,-8,-68,-2,-65,0,-59,-4,-59,-6,-64,-14,-67],shade)
	_oval(Vector2(-3,-75),Vector2(8.3,7.7),INK)
	_oval(Vector2(15,-76),Vector2(5.5,7),INK)
	_shape([-12,-86,4,-80,9,-81,20,-86,19,-82,10,-78,4,-78,-11,-82],bone)
	for x in [-1,16]:
		_glow(Vector2(x,-75),10,Color(eye,0.56))
		_shape([-2,1,0,-4,2,0,1,2,-1,2],eye,0,Vector2(x,-75))
		c.draw_circle(Vector2(x+0.5,-75),0.95,Color.WHITE,true,-1,true)
	_shape([7,-70,10,-65,5,-65],INK)
	for i in 3:
		c.draw_line(Vector2(1+i*5,-61),Vector2(1+i*5,-56),_color(INK),1.9,true)
	if broken:
		_shape([-17,-93,-7,-99,-3,-89,-9,-90,-8,-83],INK)
	else:
		_stroke([Vector2(-9,-94),Vector2(-2,-91),Vector2(-6,-87)],shade,2)


func _silk(wrist: Vector2, grip: Vector2) -> void:
	var sac := Vector2(-21,-56)
	_glow(sac,25,Color("36ccffce"))
	_oval(sac,Vector2(12,16),Color("1876ab"),3.5)
	_oval(sac+Vector2(-2,-3),Vector2(8,10),Color("69dfff"))
	_oval(sac+Vector2(-4,-6),Vector2(3,5),Color.WHITE)
	for i in 2:
		var a := sac+Vector2(-10,3+i*4)
		var end := Vector2(15,-49+i*15)
		_stroke([a,sac+Vector2(3,8+i*3),end],Color("238ecd"),4)
		_stroke([a,sac+Vector2(3,8+i*3),end],Color("d5fbff"),1.9)
	_stroke([sac+Vector2(0,-13),Vector2(-10,-51),Vector2(12,-39),grip],ICE,2.9)
	_stroke([sac+Vector2(-9,2),wrist+Vector2(-7,14),wrist,Vector2(-8,-36)],ICE,2)
	_stroke([wrist+Vector2(-7,14),Vector2(-12,-30),Vector2(10,-47)],ICE,1.6)
	_stroke([Vector2(-28,-48),Vector2(-24,-38),Vector2(-14,-39),Vector2(-7,-44)],ICE,1.6)
	_glow(grip,16,Color("60deffb3"))
	for i in 3:
		var p := grip+Vector2(-12+i*5,2)
		_stroke([p+Vector2(-3,-4),p+Vector2(2,4)],ICE,2.8)


func _bow(draw: Vector2) -> void:
	var curve := PackedVector2Array()
	for i in 16:
		var t := i/15.0
		curve.append(Vector2(24+19*sin(PI*t),-87+t*82))
	_stroke(curve,Color("c48960"),4.3,2.8)
	_stroke([curve[0],draw,curve[-1]],Color("ece0c7"),1.8)
	_stroke([draw,Vector2(55,-43)],Color("d5c498"),2.2,1.2)
	_shape([49,-48,62,-43,49,-38],Color("d9d8c4"),1.5)


func _iron(step: float, reach: float) -> void:
	var plate := Color("30384a")
	var steel := Color("737d8e")
	for side in [-1,1]:
		var toe := Vector2(side*(16+step*8),minf(side*step,0)*8-7)
		_stroke([Vector2(side*12,-45),toe,toe+Vector2(11,0)],plate,16,4)
		_stroke([toe-Vector2(5,8),toe+Vector2(9,-8)],steel,3)
	_shape([-35,-29,-29,-65,-18,-80,22,-77,28,-33,6,-21],plate,5)
	_shape([-32,-32,-6,-39,17,-33,9,-25],Color("101622"))
	_shape([-44,-54,-35,-75,-19,-80,0,-67,-10,-48,-34,-46],plate,5)
	_stroke([Vector2(-41,-55),Vector2(-32,-72),Vector2(-20,-76),Vector2(-5,-69)],steel,4)
	# Closed iron visor behind a single heavy kite shield.
	_shape([-22,-77,-24,-96,-14,-109,4,-115,21,-107,27,-94,21,-70,5,-62],plate,5)
	_shape([-21,-97,-12,-107,4,-112,19,-106,3,-106,-12,-96],steel)
	_shape([-18,-91,7,-85,26,-92,24,-79,7,-71,-17,-79],INK)
	_shape([-13,-87,4,-82,2,-77,-10,-81],RED)
	_shape([12,-82,24,-88,20,-80,13,-77],RED)
	_shape([4,-103,11,-97,10,-73,5,-67,2,-92],steel)
	_glow(Vector2(4,-81),17,Color("ff333388"))
	var offset := Vector2(8*reach,0)
	_shape([-5,-64,24,-74,52,-64,49,-29,24,-6,-3,-28],steel,5,offset)
	_shape([1,-60,24,-68,46,-60,43,-32,24,-14,2,-31],Color("121928"),2,offset)
	_shape([2,-59,23,-67,23,-16,4,-32],Color("303a4c"),0,offset)
	_stroke([offset+Vector2(24,-67),offset+Vector2(24,-16)],steel,3)
	for p in [Vector2(7,-55),Vector2(40,-55),Vector2(24,-24)]:
		c.draw_circle(p+offset,2.7,Color("bbc3c9"),true,-1,true)


func _spider(step: float, reach: float, marrow: bool) -> void:
	# Alternating diagonal leg groups around a low abdomen.
	for side in [-1,1]:
		for i in 4:
			var sway: float = step*(1 if i%2 else -1)*side
			var knee := Vector2(side*(54-i*10)+4*sway,-42+i*6)
			var foot := Vector2(side*(63-14*i)+7*sway,-2+minf(sway,0)*10)
			var joint := knee.lerp(foot,0.5)+Vector2(side*3,0)
			_stroke([Vector2(side*7,-26),knee,joint],INK,7.3)
			_stroke([Vector2(side*7,-26),knee,joint],Color("246061"),3.7)
			c.draw_colored_polygon([joint+Vector2(-4,-2),joint+Vector2(4,-2),foot],_color(INK))
			c.draw_line(knee,knee.lerp(joint,0.54),Color("5a9d99"),1.5,true)
	_oval(Vector2(-12,-36),Vector2(28,25),Color("0c3039"),4.5)
	_oval(Vector2(-16,-44),Vector2(20,13),Color("184754"))
	_stroke([Vector2(-33,-46),Vector2(-27,-53),Vector2(-12,-58)],Color("43817d"),2.7)
	if marrow:
		_glow(Vector2(-14,-46),38,Color("389ae3ba"))
		for i in range(-1,2):
			var p := Vector2(-15+14*i,-57+4*absi(i))
			_shape([-7,6,-3,-15,5,1],BONE,2.7,p)
		_shape([-34,-47,-28,-58,-14,-61,-2,-57,4,-47,1,-35,-5,-32,-6,-24,
			-24,-26,-25,-32,-33,-36],BONE,3)
		_oval(Vector2(-24,-43),Vector2(6,6),INK)
		_oval(Vector2(-8,-43),Vector2(6,6),INK)
		_shape([-16,-40,-13,-34,-19,-34],INK)
		for i in 3:
			var p := Vector2(-22+6*i,-26)
			c.draw_line(p,p-Vector2(0,5),INK,2,true)
		for i in 5:
			var p := Vector2(-37+i*7,-34+i*3)
			_stroke([p+Vector2(-3,3),p+Vector2(3,-4)],ICE,2.8,1.2)
	var face := Vector2(18+reach*4,-24)
	_oval(face,Vector2(20,16),Color("102835"),4)
	for side in [-1,1]:
		var eye := face+Vector2(side*8+3,-1)
		_glow(eye,11,Color("29ffb474"))
		_shape([-5,-5,4,-1,5,2,2,5,-3,3],SOUL,0,eye)
		var fang := face+Vector2(side*7+3,10)
		_shape([-4,0,4,-1,1,11],BONE,1.8,fang)


func _wolf(step: float, reach: float) -> void:
	var red := Color("832536")
	var dark := Color("391d31")
	for side in [-1,1]:
		for i in 2:
			var stride: float = step*(1 if i else -1)*side
			var hip := Vector2(side*20,-25)
			var paw := Vector2(side*28+stride*16+(i*2-1)*8,-4+minf(stride,0)*11)
			var knee := hip.lerp(paw,0.52)+Vector2(-10+side*3,0)
			_stroke([hip,knee,paw,paw+Vector2(9,0)],dark if i == 0 else red,6.0,2.8)
	var wag := step*6
	_shape([-28,-44,-47,-40,-68,-51+wag,-60,-33+wag,-41,-23,-18,-28],dark,4)
	_shape([-39,-28,-31,-43,-10,-46,13,-53,34,-49,42,-31,19,-16,-10,-22,-27,-15],dark,4)
	_shape([-33,-37,-17,-44,13,-50,24,-39,12,-27,-11,-32],red)
	_shape([-11,-55,13,-50,20,-61,35,-48,44,-57,47,-40,52,-34,
		67,-30,63,-20,45,-17,35,-21,16,-13,18,-25,1,-19,8,-34,-8,-31,3,-43],red,4)
	_shape([20,-54,33,-43,22,-45,12,-37,17,-47],Color("d44543"))
	_shape([18,-26,27,-36,47,-38,50,-31,63,-29,61,-23,42,-20,34,-27,24,-18],Color("251727"))
	_shape([30,-37,44,-35,40,-30],Color("ff483a"))
	_glow(Vector2(39,-33),11,Color("ff3f36ac"))
	c.draw_line(Vector2(36,-35),Vector2(41,-34),Color("ffcf91"),2,true)
	_shape([43,-25,63,-24,54,-17+reach*4,42,-21],INK)
	for i in 2:
		_shape([0,0,5,0,2,7],BONE,0,Vector2(46+i*9,-25))
	_shape([61,-31,68,-30,65,-25,61,-26],INK)


func _bar(p: Vector2, u: Dictionary) -> void:
	var width := 28.0 if u.is_summoned_minion else 42.0
	var x := roundf(p.x-width/2)
	var y := roundf(p.y)
	var cap: float = width*u.current_max_hp/u.initial_max_hp
	var hp: float = width*u.hp/u.initial_max_hp
	var start := Vector2(x,y+2.5)
	var tint := Color("ff705c") if u.enemy else Color("49f2be")
	capsule(c,start,width,8,Color("091525"))
	capsule(c,start,width,5,Color("552739") if u.enemy else Color("12504e"))
	capsule(c,start,hp,5,tint)
	Ink.line(c, start+Vector2(0,-1),start+Vector2(hp,-1),tint.lightened(0.43),1,true)
	if cap < width:
		capsule(c,start+Vector2(cap,0),width-cap,5,Color("59376e"))
		var edge := cap
		while edge < width:
			Ink.line(c, Vector2(x+edge,y+5),Vector2(x+minf(edge+3,width),y),Color("b088cc"),1.2,true)
			edge += 5


static func capsule(cvs: Node2D, p: Vector2, width: float, h: float, color: Color) -> void:
	Ink.line(cvs, p,p+Vector2(width,0),color,h,true)
	Ink.circle(cvs, p,h/2,color,true,-1,true)
	Ink.circle(cvs, p+Vector2(width,0),h/2,color,true,-1,true)
