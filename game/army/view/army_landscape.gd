extends RefCounted
## The two illustrated plates share a scale, baseline and crop. No independent
## cover/centering step: the inner and outer wall always meet at local x = 0.
const ArmyTheme = preload("res://army/view/army_theme.gd")
const Ink = preload("res://army/view/army_ink.gd")
const GLOW := preload("res://art/halo.svg")
const C = preload("res://army/data/config.gd")
const CITY_LEFT := -820.0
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


static func paint(c: Node2D, _projection: Transform2D, width: float) -> void:
	var right := plate(width)
	var left := Rect2(right.position-Vector2(width,0),right.size)
	var courtyard := ArmyTheme.scene_texture("citadel_courtyard")
	var valley := ArmyTheme.scene_texture("battle_valley")
	# Reflected, shaded bleed is only visible at the extreme zoom-out bounds.
	# Each image remains 16:9 even in a 20:9 window.
	for data in [[left,courtyard,-1],[right,valley,1]]:
		var r: Rect2 = data[0]
		var texture: Texture2D = data[1]
		for x in [0,data[2]]:
			for y in [-1,0,1]:
				var pos := r.position+r.size*Vector2(x,y)
				var size := r.size*Vector2(1 if x == 0 else -1,1 if y == 0 else -1)
				c.draw_texture_rect(texture,Rect2(pos,size),false)
	# Feather adjacent slivers of masonry across the join, without blurring
	# the faces of the gates or moving their lit thresholds.
	var feather := width*0.028
	for side in [-1,1]:
		var x: float = feather*side
		var a := Vector2(0,right.position.y)
		var b := Vector2(0,right.end.y)
		var uv := Vector2(0 if side < 0 else 1,0)
		var du := Vector2(x/width,0)
		c.draw_primitive([a,b,b+Vector2(x,0),a+Vector2(x,0)],
			[Color(Color.WHITE,0.5),Color(Color.WHITE,0.5),Color.TRANSPARENT,Color.TRANSPARENT],
			[uv,uv+Vector2.DOWN,uv+Vector2.DOWN-du,uv-du],valley if side < 0 else courtyard)
		var dark := Color("101a2c66")
		c.draw_primitive([a,b,b+Vector2(x*1.8,0),a+Vector2(x*1.8,0)],
			[dark,dark,Color(dark,0),Color(dark,0)],[])
	# The seam is local x = 0 on both plates. Offset the two soft washes so
	# the wall keeps its irregular stone edge even under magnification.
	for side in [-1,1]:
		var center := right.position+Vector2(feather*0.28*side,right.size.y*(0.5+0.19*side))
		var size := Vector2(feather*4.2,right.size.y*1.08)
		c.draw_texture_rect(GLOW,Rect2(center-size*0.5,size),false,Color("7992b22b"))
	for edge in [left.position.x,right.end.x]:
		var end: float = edge*1.4
		var cold := Color("101a2b")
		c.draw_primitive([Vector2(edge,-720),Vector2(edge,1440),Vector2(end,1440),Vector2(end,-720)],
			[Color(cold,0.06),Color(cold,0.06),cold,cold],[])


# Legacy baking command asks for just the last 3/4 of each courtyard.
# Runtime scenes always draw both entire plates with paint().
func district(c: Node2D, xf: Transform2D, origin: Vector2, _road: Texture2D) -> void:
	var width := xf.x.x*C.MAP_WIDTH
	var frame := plate(width)
	var span := width*0.75
	var src := Rect2(Vector2(400,-frame.position.y*1600/width),Vector2(1200,720*1600/width))
	c.draw_texture_rect_region(ArmyTheme.scene_texture("citadel_courtyard"),
		Rect2(origin-Vector2(span,0),Vector2(span,720)),src)


static func atmosphere(c: Node2D, visible: Rect2, width: float, theme: String, time: float,
		pressure: float, horizon: float) -> void:
	theme = THEMES.get(theme,theme)
	var palette: Array = AIR.get(theme,AIR.fog_crossing)
	var tint: Color = palette[0]
	var mist: Color = palette[1]
	var scene := plate(width)
	var sky := minf(visible.position.y,scene.position.y)
	var ground := scene.position.y+scene.size.y*0.46
	var dark := tint.lerp(Color("180f2090"),pressure)
	c.draw_primitive([Vector2(visible.position.x,sky),Vector2(visible.end.x,sky),
		Vector2(visible.end.x,ground),Vector2(visible.position.x,ground)],
		[dark,dark,Color(tint,0.035),Color(tint,0.035)],[])
	var lunar := 0.24*pressure+(0.65 if theme == "blood_moon" else 0.0)
	var moon := scene.position+scene.size*Vector2(0.692,0.073)
	# With an expanded window or a command tray the common crop can put
	# the crescent above the viewport. Reuse a feathered patch of the actual
	# painted sky. Never stretch the roads or the wall to fit the moon.
	if moon.y < horizon+width*0.032 and visible.position.y > moon.y and visible.position.x < moon.x and visible.end.x > moon.x:
		var lift := horizon+width*0.054-moon.y
		var sky_tex := ArmyTheme.scene_texture("battle_valley")
		var alpha := smoothstep(0.03,0.065,lift/width)
		moon.y += lift
		var white := Color(Color.WHITE,alpha)
		var clear := Color(Color.WHITE,0)
		for i in 16:
			var u := Vector2.from_angle(TAU*i/16)
			var v := Vector2.from_angle(TAU*(i+1)/16)
			var uv := Vector2(0.692,0.073)
			var a := u*width*0.032
			var b := v*width*0.032
			c.draw_primitive([moon,moon+a,moon+b,moon],[white],
				[uv,uv+a/scene.size,uv+b/scene.size,uv],sky_tex)
			c.draw_primitive([moon+a,moon+a*1.28,moon+b*1.28,moon+b],[white,clear,clear,white],
				[uv+a/scene.size,uv+a*1.28/scene.size,uv+b*1.28/scene.size,uv+b/scene.size],sky_tex)
	if lunar > 0.01:
		var size := Vector2(0.31,0.29)*width
		c.draw_texture_rect(GLOW,Rect2(moon-size*0.5,size),false,
			Color("e84944",lunar))
	for i in 8:
		var p := Vector2(visible.position.x+visible.size.x*(i+0.4)/8+sin(time*0.24+i*6)*45,
			ground-53+sin(time*0.51+i*3)*16)
		var span := Vector2(width*0.52,87+pressure*39)
		c.draw_texture_rect(GLOW,Rect2(p-span*0.5,span),false,mist)


static func motes(c: Node2D, visible: Rect2, clock: float) -> void:
	for i in 32:
		var x := fposmod(i*251.3+clock*(7+i%4),3200)-1600
		var p := Vector2(x,300+cos(i*87.21+clock*0.34)*114-16*sin(clock+i))
		if visible.has_point(p):
			var light := Color("ffe0a6") if x < 0 else Color("c6ebf5")
			Ink.circle(c,p,1.1+0.25*sin(clock+i),Color(light,0.21+0.18*sin(clock*2+i)),true,-1,true)
