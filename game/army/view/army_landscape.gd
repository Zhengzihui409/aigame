extends RefCounted
## The two illustrated plates share a scale, baseline and crop. No independent
## cover/centering step: the inner and outer wall always meet at local x = 0.
const ArmyTheme = preload("res://army/view/army_theme.gd")
const Ink = preload("res://army/view/army_ink.gd")
const GLOW := preload("res://art/halo.svg")
const C = preload("res://army/data/config.gd")
const CITY_LEFT := -820.0
const CITY_SPAN := C.GATE_X-CITY_LEFT
const BLEED := 0.22
const AIR := {
	"fog_crossing":[Color("292f4f12"),Color("98c2d342")],
	"wolf_valley":[Color("122e4c2a"),Color("9be7fa52")],
	"silk_forest":[Color("19343029"),Color("9ed3aa51")],
	"iron_fortress":[Color("371e2b26"),Color("d49d724c")],
	"bone_tomb":[Color("19173331"),Color("99a9e358")],
	"blood_moon":[Color("480d202c"),Color("ec7a8352")],
}
const THEMES := {"wolf_gorge":"wolf_valley","spider_nest":"silk_forest",
	"bone_crypt":"bone_tomb","monarch_tomb":"blood_moon"}


static func plate(width: float) -> Rect2:
	var height := width*0.5625
	return Rect2(0,minf(0,(720-height)*0.66),width,height)


# The courtyard painting ends at GATE_X, not world zero. Streets, picking
# and the approach to the arch must use exactly this same transform.
static func city_projection(width: float, field: Transform2D) -> Transform2D:
	var sx := width/CITY_SPAN
	return Transform2D(Vector2(sx,0),field.y,Vector2(-C.GATE_X*sx,field.origin.y))


static func city_scale(xf: Transform2D) -> float:
	return xf.x.x*CITY_SPAN/1280.0


static func plates(width: float) -> Array[Rect2]:
	var right := plate(width)
	return [Rect2(right.position-Vector2(width,0),right.size),right]


static func _quad(c: Node2D, r: Rect2, colors: Array, tex: Texture2D = null,
		uv := Rect2(0,0,1,1)) -> void:
	c.draw_primitive([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)],
		colors,[uv.position,Vector2(uv.end.x,uv.position.y),uv.end,Vector2(uv.position.x,uv.end.y)],tex)


static func _strip(c: Node2D, tex: Texture2D, r: Rect2, u: float, span: float,
		left: Color, right: Color, lip: float) -> void:
	# Keep the top and bottom washes registered to the same source columns.
	var clear := Color(Color.WHITE,0)
	_quad(c,r,[left,right,right,left],tex,Rect2(u,0,span,1))
	_quad(c,Rect2(r.position-Vector2(0,lip),Vector2(r.size.x,lip)),
		[clear,clear,right,left],tex,Rect2(u,0.5/900,span,0))
	_quad(c,Rect2(r.position.x,r.end.y,r.size.x,lip),
		[left,right,clear,clear],tex,Rect2(u,899.5/900,span,0))


static func _outskirts(c: Node2D, plate_rect: Rect2, tex: Texture2D, west: bool, extra: float) -> void:
	if extra <= 0.001 and plate_rect.end.y >= 720:
		# Retained terrain is submitted even when the camera is stationary.
		# At 1x and closer only a four-pixel impact can expose the edges.
		const GUARD := 5.0
		var edge := Rect2(plate_rect.position.x-GUARD if west else plate_rect.end.x,
			plate_rect.position.y,GUARD,plate_rect.size.y)
		var white := [Color.WHITE]
		_quad(c,plate_rect,white,tex)
		_quad(c,edge,white,tex,Rect2((0.5 if west else 1599.5)/1600,0,0,1))
		var span := plate_rect.merge(edge)
		if plate_rect.position.y > -GUARD:
			_quad(c,Rect2(span.position.x,span.position.y-GUARD,span.size.x,GUARD),
				white,tex,Rect2(0,0.5/900,1,0))
		if plate_rect.end.y < 720+GUARD:
			_quad(c,Rect2(span.position.x,span.end.y,span.size.x,GUARD),
				white,tex,Rect2(0,899.5/900,1,0))
		return
	var depth := plate_rect.size.x*BLEED
	var r := plate_rect.grow_side(SIDE_LEFT if west else SIDE_RIGHT,extra)
	var lip := depth*0.08
	var wash := r.grow_side(SIDE_LEFT if west else SIDE_RIGHT,lip)
	var night := Color("0e1726")
	var sky := Color("263950")
	var moss := Color("24343c")
	var top := Rect2(wash.position-Vector2(0,depth),Vector2(wash.size.x,depth))
	var bottom := Rect2(Vector2(wash.position.x,wash.end.y),top.size)
	_quad(c,top,[night,night,sky,sky])
	_quad(c,bottom,[moss,moss,night,night])
	var clear := Color(Color.WHITE,0)
	# Overlap irregular, feathered washes of the moss below the bridge.
	# Each sample runs forward and fades out before the next one ends.
	# The lowest possible downward pan is 720/zoom plus shake.
	var wash_count := 10 if r.end.y < 725*(1+2*extra/plate_rect.size.x) else 0
	for i in wash_count:
		var y := depth*(0.23+0.10*sin(i*3.8))
		var pos := Vector2(r.position.x+r.size.x*(i+0.5)*0.1,r.end.y+y)
		var span := Vector2(r.size.x*0.125,y)
		var pigment := Color("a6b8acbc")
		var uv := Vector2(0.49+0.014*cos(i*2.3),0.959)
		# Each quad covers two adjacent fan triangles, sharing the same UVs
		# and vertex opacity as the original eight-segment wash.
		for j in 4:
			var a := Vector2.from_angle(TAU*j/4)
			var b := Vector2.from_angle(TAU*(2*j+1)/8)
			var d := Vector2.from_angle(TAU*(j+1)/4)
			var area := Vector2(0.062,0.037)
			c.draw_primitive([pos,pos+span*a,pos+span*b,pos+span*d],[pigment,clear,clear,clear],
				[uv,uv+area*a,uv+area*b,uv+area*d],tex)
	# A short guard for screen shake sits beyond the normal pan limits.
	var width := plate_rect.size.x
	var shade := Color.WHITE.lerp(Color("92a7c2"),clampf(extra/(0.09*width),0,1))
	var edge := r.position.x if west else r.end.x
	var guard := Rect2(edge-lip if west else edge,r.position.y,lip,r.size.y)
	_strip(c,tex,guard,(0.5 if west else 1599.5)/1600,0,shade,shade,lip)
	if extra <= 0:
		_strip(c,tex,r,0,1,Color.WHITE,Color.WHITE,lip)
		return
	# At 0.85x the outer margin is 8.82% of a plate. Ease only the last
	# 16% outwards, always sampling forwards, with zero offset at the join.
	# The wall, bridge and crescent keep their exact world positions.
	const BAND := 0.16
	const STEPS := 8
	var inner := plate_rect.grow_side(SIDE_LEFT if west else SIDE_RIGHT,-width*BAND)
	_strip(c,tex,inner,BAND if west else 0.0,1.0-BAND,Color.WHITE,Color.WHITE,lip)
	var origin := inner.position.x if west else inner.end.x
	var last := origin
	var tint := Color.WHITE
	for i in range(1,STEPS+1):
		var t := float(i)/STEPS
		var delta := width*BAND*t+extra*t*t
		var x := origin-delta if west else origin+delta
		var next := Color.WHITE.lerp(shade,t*t)
		var u := BAND*(1.0-t) if west else 1.0-BAND+BAND*(i-1)/STEPS
		var dst := Rect2(minf(last,x),r.position.y,absf(x-last),r.size.y)
		_strip(c,tex,dst,u,BAND/STEPS,next if west else tint,tint if west else next,lip)
		tint = next
		last = x


static func paint(c: Node2D, _projection: Transform2D, width: float, zoom := 1.0) -> void:
	var frames := plates(width)
	var extra := width*maxf(0.0,1.0/zoom-1.0)*0.5
	for i in 2:
		var tex := ArmyTheme.scene_texture("citadel_courtyard" if i == 0 else "battle_valley")
		_outskirts(c,frames[i],tex,i == 0,extra)


# Legacy baking command asks for just the last 3/4 of each courtyard.
# Runtime scenes always draw both entire plates with paint().
func district(c: Node2D, xf: Transform2D, origin: Vector2, _road: Texture2D) -> void:
	var width := xf.x.x*C.MAP_WIDTH
	var frame := plate(width)
	var span := width*0.75
	var src := Rect2(Vector2(400,-frame.position.y*1600/width),Vector2(1200,720*1600/width))
	c.draw_texture_rect_region(ArmyTheme.scene_texture("citadel_courtyard"),
		Rect2(origin-Vector2(span,0),Vector2(span,720)),src)


const MOON_UV := Vector2(0.6928,0.0722)
const MOON_BOTTOM := 116.0/900.0
const AIR_EDGE := 64.0
const MIST_COUNT := 6
const MIST_WIDTH := 0.47 # fraction of one plate


static func moon_layout(visible: Rect2, width: float) -> Dictionary:
	var scene := plate(width)
	var moon := scene.position+scene.size*MOON_UV
	# Compare both edges at Rect2 precision, including the exact boundary.
	var bottom := Vector2(0,scene.position.y+scene.size.y*MOON_BOTTOM).y
	# The translucent HUD is part of the visible sky. Even a sliver of the
	# painted lower tip excludes the substitute, including at exact equality.
	var lifted := bottom < visible.position.y
	if lifted:
		# Keep the crescent among the distant peaks. Panning down past the
		# skyline crops the sky naturally instead of pinning a moon to the road.
		moon.y = minf(visible.position.y+width*0.06,scene.position.y+scene.size.y*0.285)
	return {"center":moon,"lifted":lifted}


static func _crescent(c: Node2D, moon: Vector2, size: Vector2) -> void:
	var sky := ArmyTheme.scene_texture("battle_valley")
	var clear := Color(Color.WHITE,0)
	for i in 20:
		var a := Vector2.from_angle(TAU*i/20)*size.x*0.032
		var b := Vector2.from_angle(TAU*(i+1)/20)*size.x*0.032
		var u := a/size
		var v := b/size
		# Repeat the centre so the fan batches with its feathered quads on GLES.
		c.draw_primitive([moon,moon+a,moon+b,moon],[Color.WHITE],
			[MOON_UV,MOON_UV+u,MOON_UV+v,MOON_UV],sky)
		c.draw_primitive([moon+a,moon+a*1.27,moon+b*1.27,moon+b],
			[Color.WHITE,clear,clear,Color.WHITE],
			[MOON_UV+u,MOON_UV+u*1.27,MOON_UV+v*1.27,MOON_UV+v],sky)


static func air_weight(x: float) -> float:
	return smoothstep(0.0,AIR_EDGE,x)


static func valley_clip(r: Rect2) -> Rect2:
	var start := maxf(0,r.position.x)
	return Rect2(start,r.position.y,maxf(0,r.end.x-start),r.size.y)


static func _valley_air(c: Node2D, r: Rect2, top: Color, base: Color, tex: Texture2D = null) -> void:
	# Clip the actual quad, not just its centre. Keep its original UVs so a
	# passing wisp is occluded by the wall without shrinking as it crosses.
	var clip := valley_clip(r)
	if not clip.has_area():
		return
	if clip.position.x >= AIR_EDGE:
		_quad(c,r,[top,top,base,base],tex)
		return
	var start := clip.position.x
	while start < clip.end.x:
		var end := minf(clip.end.x,AIR_EDGE) if start < AIR_EDGE else clip.end.x
		var a := air_weight(start)
		var b := air_weight(end)
		var part := Rect2(start,r.position.y,end-start,r.size.y)
		var uv := Rect2((start-r.position.x)/r.size.x,0,part.size.x/r.size.x,1)
		_quad(c,part,[Color(top,top.a*a),Color(top,top.a*b),
			Color(base,base.a*b),Color(base,base.a*a)],tex,uv)
		start = end


# Source plate coordinates. The near bank starts at y=390, with the
# bridge centred at x=832. Leave both lanes and the crescent unobstructed.
static func _ridge(c: Node2D, scene: Rect2, theme: String, time: float) -> void:
	c.draw_set_transform(scene.position,0,Vector2.ONE*scene.size.x/1600)
	var dark := Color("10192682")
	match theme:
		"wolf_valley":
			for peak in [Vector2(1235,151),Vector2(1364,112)]:
				var points := PackedVector2Array([Vector2(-179,160),Vector2(-66,85),Vector2(-53,54),
					Vector2(-36,62),Vector2(-18,12),Vector2.ZERO,Vector2(5,36),Vector2(33,61),
					Vector2(53,19),Vector2(64,74),Vector2(113,111),Vector2(196,160)])
				for i in points.size():
					points[i] += peak
				Ink.fill(c,points,Color("1524386d"))
				Ink.polyline(c,points.slice(1,10),Color("8ba6b747"),2,true)
			for i in 6:
				var t := fposmod(time*0.21+i*0.37,1)
				var p := Vector2(987+410*t,220+i*17+4*sin(time+i))
				Ink.polyline(c,[p,p+Vector2(81,-14),p+Vector2(114,-15)],
					Color("bbdcea",0.24*sin(PI*t)),1.4,true)
		"silk_forest":
			Ink.polyline(c,[Vector2(1660,5),Vector2(1565,119),Vector2(1434,160),Vector2(1350,151)],
				Color("111e27b0"),19,true)
			for i in 4:
				var knot := Vector2(1539-i*51,126+mini(i,2)*15)
				Ink.polyline(c,[knot,knot+Vector2(-55,-27),knot+Vector2(-124,-17)],dark,6,true)
				Ink.line(c,knot+Vector2(-43,-19),knot+Vector2(-73,-62),dark,4,true)
				var silk := Color("b3d5c344")
				var drop := Vector2(3*sin(time*0.7+i),66+i*13)
				Ink.line(c,knot,knot+drop,silk,1,true)
				for j in range(1,4):
					var span := drop*j/4
					Ink.polyline(c,[knot+span,knot+span+Vector2(-29,14),knot+span+Vector2(-51,5)],silk,1,true)
			for i in 11:
				var t := fposmod(time*0.08+0.27*i,1)
				Ink.circle(c,Vector2(1080+i*39+sin(time+i)*12,343-141*t),1.8,
					Color("a9e7c4",0.54*sin(PI*t)),true,-1,true)
		"iron_fortress":
			for i in 5:
				var top := Vector2(1112+73*i,216+sin(i*5)*43)
				Ink.line(c,top,Vector2(top.x,304),dark,19,true)
				Ink.line(c,top-Vector2(14,0),top+Vector2(14,0),dark,8,true)
				Ink.line(c,top-Vector2(7,0),top+Vector2(7,0),Color("e1946469"),3,true)
				Ink.line(c,top+Vector2(0,29),Vector2(top.x+43,293),dark,5,true)
			for i in 3:
				var heat := Color("fc8b40",0.31+0.04*sin(time*4+i))
				_valley_air(c,Rect2(992+127*i,158,271,186),heat,heat,GLOW)
		"bone_tomb":
			for i in 9:
				var foot := Vector2(971+i*57,374-13*cos(i*1.7))
				var head := foot+Vector2(11*sin(i*7),-31-15*sin(i*2.6))
				var across := foot.direction_to(head).orthogonal()*12
				Ink.line(c,foot,head,dark,15,true)
				Ink.line(c,head-across,head+across,dark,6,true)
				Ink.line(c,head,head+Vector2(0,-9),dark,7,true)
				Ink.line(c,head-across,head,Color("71948786"),3,true)
			var mist := Color("c7bde064")
			_valley_air(c,Rect2(908+38*sin(time*0.35),314,578,82),mist,mist,GLOW)
		"blood_moon":
			for i in 5:
				var q := Vector2(1168+i*69,196+sin(i*2.5)*39)
				var base := Vector2(q.x,321)
				Ink.fill(c,[base-Vector2(16,0),q+Vector2(-12,2),q+Vector2(-5,15),
					q+Vector2(12,-7),base+Vector2(16,0)],dark)
				Ink.line(c,q+Vector2(-14,24),q+Vector2(14,24),dark,8,true)
				Ink.line(c,q+Vector2(-7,31),base+Vector2(-10,0),Color("b8928c52"),3,true)
	c.draw_set_transform(Vector2.ZERO)


static func atmosphere(c: Node2D, visible: Rect2, width: float, theme: String, time: float,
		pressure: float) -> void:
	theme = THEMES.get(theme,theme)
	var palette: Array = AIR.get(theme,AIR.fog_crossing)
	var tint: Color = palette[0]
	var mist: Color = palette[1]
	var scene := plate(width)
	var sky := minf(visible.position.y,scene.position.y)
	var ground := scene.position.y+scene.size.y*0.46
	if visible.position.x < 0:
		var dusk := Color("29365416")
		var warm := Color("f7c6900b")
		var span := width*(1.0+BLEED)
		_quad(c,Rect2(-span,sky,span,ground-sky),
			[dusk,Color(dusk,0),Color(warm,0),warm])
	if visible.end.x <= 0:
		return
	var dark := tint.lerp(Color("180f2090"),pressure)
	_valley_air(c,Rect2(0,sky,visible.end.x,ground-sky),dark,Color(tint,0.035))
	if visible.end.x > width*0.53 and theme in AIR and theme != "fog_crossing":
		_ridge(c,scene,theme,time)
	var moon := moon_layout(visible,width)
	var center: Vector2 = moon.center
	if moon.lifted and visible.grow(width*0.042).has_point(center):
		_crescent(c,center,scene.size)
	var lunar := 0.24*pressure+(0.65 if theme == "blood_moon" else 0.0)
	if lunar > 0.01:
		var size := Vector2(0.31,0.29)*width
		var corona := Color("be193c" if theme == "blood_moon" else "e84944",lunar)
		_valley_air(c,Rect2(center-size*0.5,size),corona,corona,GLOW)
	# Anchor the wind to the valley, not to the viewport or the courtyard.
	for i in MIST_COUNT:
		var p := Vector2(width*(0.05+float(i)/(MIST_COUNT-1))+sin(time*0.24+i*6)*45,
			ground-53+sin(time*0.51+i*3)*16)
		var span := Vector2(width*MIST_WIDTH,87+pressure*39)
		var puff := Rect2(p-span*0.5,span)
		if puff.intersects(visible):
			_valley_air(c,puff,mist,mist,GLOW)


static func motes(c: Node2D, visible: Rect2, clock: float) -> void:
	for i in 32:
		var x := fposmod(i*251.3+clock*(7+i%4),3200)-1600
		var p := Vector2(x,300+cos(i*87.21+clock*0.34)*114-16*sin(clock+i))
		if visible.has_point(p):
			var light := Color("ffe0a6") if x < 0 else Color("c6ebf5")
			Ink.circle(c,p,1.1+0.25*sin(clock+i),Color(light,0.21+0.18*sin(clock*2+i)),true,-1,true)
