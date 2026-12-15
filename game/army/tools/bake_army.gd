extends SceneTree
## Offline Godot render. Run with --path game --script res://army/tools/bake_army.gd.
const Actors = preload("res://army/view/army_actors.gd")
const Landscape = preload("res://army/view/army_landscape.gd")
const Stage = preload("res://army/view/army_stage.gd")


func _initialize() -> void:
	_bake.call_deferred()


func _poses(c: Node2D) -> void:
	var actor := Actors.new()
	actor.c = c
	for row in Actors.ROWS.size():
		var kind: String = Actors.ROWS[row]
		for frame in 14:
			var origin := Actors.CELL * Vector2(frame, row) + Actors.pivot(kind)
			c.draw_set_transform(origin * Actors.RES, 0, Vector2.ONE * Actors.RES)
			var step := (frame - 4) / 4.0 if frame < 9 else 0.0
			var strike := (frame - 8) * 0.23 if frame >= 9 else 0.0
			actor._body(kind, step, strike)
	c.draw_set_transform(Vector2.ZERO)


# Both rows use the same hand-drawn anatomy. The second adds a recessed
# medallion and a larger negative space rim for small inventory slots.
const ACCENTS := ["65deff","bf91ff","88f9ff","a2d5ff","56eaff",
	"abff43","ff526a","fff9db","ff244a","38efff"]


func _organs(canvas: Node2D) -> void:
	var a := Actors.new()
	a.c = canvas
	var r := Actors.TILE*0.5
	for i in Actors.PARTS.size():
		var accent := Color(ACCENTS[i])
		for row in 2:
			var center := Vector2(i*2+1,row*2+1)*r
			canvas.draw_set_transform(center,0,Vector2.ONE*(r/32))
			if row == 1:
				a._oval(Vector2.ZERO,Vector2(30,30),Color("151326"),1.5)
				canvas.draw_arc(Vector2.ZERO,29,0,TAU,96,Color("675663"),1.1,true)
				canvas.draw_arc(Vector2.ZERO,26,0,TAU,96,Color("504655"),0.6,true)
				for j in 4:
					var dir := Vector2.from_angle(j*PI/2)
					canvas.draw_arc(Vector2.ZERO,29,j*PI/2-0.42,j*PI/2+0.42,22,accent,1,true)
					a._oval(dir*28,Vector2(1.8,1.8),accent,1)
				canvas.draw_set_transform(center,0,Vector2.ONE*(r/39))
			a._glow(Vector2.ZERO,30,Color(accent,0.52))
			_part(a,Actors.PARTS[i],accent)
	canvas.draw_set_transform(Vector2.ZERO)


func _part(a: Actors, id: String, tint: Color) -> void:
	var ink := Actors.INK
	var bone := Actors.BONE
	var white := Color("f1fcff")
	var dark := tint.darkened(0.62)
	var mid := tint.darkened(0.32)
	match id:
		"bat_wing":
			a._shape([24,17,9,-19,-4,-23,-27,-18,-16,-13,-11,0,-7,-4,1,-1,4,12,12,8,17,19],
				Color("105b79c9"),2)
			for p in [Vector2(-24,-18),Vector2(-11,0),Vector2(4,12),Vector2(17,19)]:
				a._stroke([Vector2(7,-18),p],tint,1.4)
			a._stroke([Vector2(-27,-18),Vector2(-2,-23),Vector2(9,-19),Vector2(24,17)],tint,2.6,1)
			a._shape([4,-20,9,-28,10,-17],white)
			for j in 3:
				var p := Vector2(16+j*3,4+j*6)
				a._stroke([p+Vector2(-2,3),p+Vector2(5,-1)],white,1.7,1)
		"bone_marrow","thorn_shell":
			var shell := id == "thorn_shell"
			for j in 3:
				var p := Vector2(-13+13*j,10-6*j)
				var tip := Vector2(-15+8*j,-18-j*3)
				a._shape([-9,0,tip.x,tip.y,-1,-12,7,-6,6,7,-4,10],dark,2.4,p)
				a._shape([tip.x,tip.y,5,-6,-4,2],tint if shell else bone,0,p)
				a._shape([-6,-2,0,-6,4,3,0,6],tint,0,p)
				if not shell:
					a._stroke([p+Vector2(-2,3),p+tip*0.57],white,2)
			if shell:
				a._shape([-22,15,-3,8,21,-5,23,6,1,19,-13,22],Color("493353"),2.2)
				a._stroke([Vector2(-20,15),Vector2(-3,9),Vector2(20,-4)],tint,2)
			else:
				for j in 4:
					var p := Vector2(-14+j*9,18-j*4)
					a._oval(p,Vector2(6,4),bone,1.7)
					a._oval(p,Vector2(3,3),Color("13bcff"))
		"iron_plate":
			a._shape([-26,4,-20,-14,-6,-21,16,-17,24,-5,18,12,5,24,-13,14],Color("2f4863"),2.5)
			a._shape([-10,-8,7,-12,20,-7,15,10,5,19],mid,1.4)
			a._shape([6,-9,19,-6,6,-2,5,17],white)
			a._shape([-27,0,-20,-15,-6,-22,7,-17,1,0,-11,9],Color("56789b"),2.2)
			a._shape([-24,-3,-17,-14,-5,-19,4,-16,-13,-11],tint)
			a._stroke([Vector2(-24,0),Vector2(-11,7),Vector2(1,-1)],tint,2)
			for p in [Vector2(-16,-3),Vector2(-6,-8),Vector2(13,5)]:
				a._oval(p,Vector2(2,2),white,1)
		"web_silk","venom_sac":
			var silk := id == "web_silk"
			a._shape([-10,-12,-8,-25,-2,-18,10,-24,6,-10,17,-4,14,10,8,18,-6,21,-18,7,-16,-6],dark,2.4)
			a._oval(Vector2(-1,2),Vector2(14,15),mid,1.4)
			a._oval(Vector2(-3,-1),Vector2(11,10),tint)
			a._oval(Vector2(-7,-6),Vector2(4,5),white)
			if silk:
				for j in 3:
					a._stroke([Vector2(-15,2+j*5),Vector2(-3,8+j*4),Vector2(15,1+j*3),
						Vector2(26,15+j*5)],white,1.8,0.6)
				a._shape([-20,-8,-13,7,-15,20,-23,6],white,1.6)
				a._shape([14,-6,23,3,19,17,16,4],white,1.6)
			else:
				for j in 3:
					a._stroke([Vector2(7+j*2,-12+j*5),Vector2(15+j*2,-15+j*5)],bone,2,1)
					a._oval(Vector2(-13+j*10,9-j*3),Vector2(3,3),tint,1)
				a._shape([-3,15,3,14,4,25,-2,28,-6,24],tint,1.8)
		"giant_heart":
			for j in 3:
				var p := Vector2(-11+j*10,-7)
				a._stroke([p,p+Vector2(1,-11),p+Vector2(7,-18)],mid,6,1.8)
			a._shape([-21,-7,-9,-14,0,-8,10,-17,21,-11,23,0,13,14,2,26,-14,14,-23,3],dark,2.6)
			a._shape([-18,-4,-10,-10,0,-5,13,-12,18,-4,3,19,-11,10],tint)
			a._stroke([Vector2(-16,-3),Vector2(-4,1),Vector2(2,14)],Color("ffcfb9"),3)
			for j in 3:
				a._stroke([Vector2(4+j*4,4-j*5),Vector2(10+j*4,10-j*5)],white,2,1)
		"wolf_fang","leech_fang":
			var leech := id == "leech_fang"
			a._shape([-24,-12,-13,-22,0,-15,21,-16,26,-5,13,1,-4,-1,-17,6],dark,2)
			for j in 4:
				var p := Vector2(-17+11*j,-6+absf(j-1.5))
				var h := 13 if j in [1,2] else 27
				a._shape([-6,-4,6,-5,5,7,0,h,-3,h-11],bone,1.5,p)
				a._shape([0,-3,5,-4,2,7,0,h-2],white)
				if leech:
					a._shape([-6,-4,4,-5,1,5,0,h,-6,h-5,-2,h-6],Color("ca123a"),0,p)
			a._stroke([Vector2(-20,-12),Vector2(-12,-17),Vector2(1,-11),Vector2(21,-12)],tint,3)
			if leech:
				a._shape([13,23,17,15,20,24,17,28],Actors.RED,1)
		"keen_eye":
			a._shape([-28,0,-18,-4,-10,-11,0,-23,10,-12,18,-5,28,0,13,10,0,19,-12,11],dark,2.6)
			a._shape([-23,-1,-10,-11,0,-15,12,-10,23,0,8,10,-8,10],white,1.8)
			a._oval(Vector2.ZERO,Vector2(12,13),tint,2)
			a._shape([0,-12,5,0,0,11,-5,0],ink)
			a._oval(Vector2(-5,-6),Vector2(3,3),white)
			a._stroke([Vector2(-22,1),Vector2(-8,13),Vector2(0,17),Vector2(17,6)],tint,2)


func _render(size: Vector2i, path: String, paint: Callable) -> bool:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(viewport)
	var canvas := Node2D.new()
	viewport.add_child(canvas)
	canvas.draw.connect(paint.bind(canvas))
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	image.fix_alpha_edges()
	print(path, " ", image.get_size())
	return image.save_png("res://army/art/" + path + ".png") == OK


func _bake() -> void:
	var size := Vector2i(Actors.CELL * Actors.RES * Vector2(14, Actors.ROWS.size()))
	var ok := await _render(size, "poses", _poses)
	ok = await _render(Vector2i(Actors.PARTS.size(),2)*Actors.TILE,"organs",_organs) and ok
	for w in [1280,1600]:
		var paint := func(canvas): Landscape.new().paint(canvas, Stage.projection(w), w)
		ok = await _render(Vector2i(w,720), "road%d" % w, paint) and ok
	ok = await _render(Vector2i(1200,1616), "citadel_ground", _district) and ok
	ok = await _render(Vector2i(224,200)*Vector2i(4,5)*3, "buildings", _buildings) and ok
	quit(0 if ok else 1)


func _district(canvas: Node2D) -> void:
	for w in [1280,1600]:
		var origin := Vector2(1200,8 if w == 1280 else 888)
		var road := Stage.ROAD if w == 1280 else Stage.WIDE_ROAD
		Landscape.new().district(canvas, Stage.projection(w), origin, road)


# Stained glass, dressed stone, verdigris roofs and bronze trims. All construction
# geometry is offline. Coordinates are relative to the threshold of each facade.
const BLACK := Color("060f1c")
const ROCK := Color("243448")
const SLATE := Color("476078")
const EDGE := Color("88a4ae")
const BRASS := Color("b47e48")
const GOLD := Color("ffdf9d")
const BLUE := Color("50deff")
const FIRE := Color("ff8037")
var pen: Node2D


func _path(xy: Array) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in range(0,xy.size(),2):
		path.append(Vector2(xy[i],xy[i+1]))
	return path


func _face(xy: Array, color: Color, weight := 0.0) -> void:
	var path := _path(xy)
	pen.draw_colored_polygon(path,color)
	if weight > 0:
		path.append(path[0])
		pen.draw_polyline(path,BLACK,weight,true)


func _line(xy: Array, color: Color, weight := 1.0) -> void:
	pen.draw_polyline(_path(xy),color,weight,true)


func _panel(x: float, y: float, w: float, h: float, top: Color, foot: Color) -> void:
	pen.draw_polygon(_path([x,y,x+w,y,x+w,y+h,x,y+h]),[top,top,foot,foot])


func _shine(x: float, y: float, diameter: float, tint: Color, ratio := 1.0) -> void:
	var size := Vector2(diameter,diameter*ratio)
	pen.draw_texture_rect(Actors.HALO,Rect2(Vector2(x,y)-size/2,size),false,tint)


func _jewel(x: float, y: float, r: float, color: Color) -> void:
	var w := r*0.57
	_face([x-w,y,x,y-r,x+w,y,x,y+r],color.darkened(0.5),1.4)
	_face([x-w,y,x,y-r,x+w,y,x-w*0.24,y+r*0.52],color)
	_face([x-w,y,x,y-r,x-w*0.24,y+r*0.1],color.lightened(0.8))
	_line([x-w,y,x,y+r,x+w,y],color.lightened(0.23),0.7)


func _arch(x: float, y: float, w: float, h: float, rim: Color, light: Color) -> void:
	var a := y-h
	var b := a+w*1.16
	var xy := [x-w,y,x-w,b,x-w*0.72,a+w*0.64,x,a,x+w*0.72,a+w*0.64,x+w,b,x+w,y]
	_line(xy,BLACK,clampf(w*0.57,2.5,8))
	_line(xy,rim,clampf(w*0.31,1.2,4))
	_face(xy,light)
	if light != BLACK:
		_panel(x-w*0.85,b,w*1.7,y-b,Color(light,0),light.lightened(0.58))
		_shine(x,b,w*6,Color(light,0.42),1.6)


func _tower(x: float, y: float, w: float, h: float, glow: Color, roof := true) -> void:
	var a := y-h
	var b := a+(h*0.41 if roof else 10.0)
	_panel(x-w,b,2*w,y-b,SLATE,BLACK)
	_panel(x,b,w,y-b,ROCK,BLACK)
	for j in range(1,6):
		var v := lerpf(b,y,j/6.0)
		_line([x-w,v-2,x,v,x+w,v-2],Color("09122480"),1.1)
		_line([x-w*0.54,v-1,x-w*0.54,v+(y-b)/7],Color("09122480"))
	for side in [-1,1]:
		var u: float = x+side*w
		_line([u,b,u,y],BLACK,2)
		_line([u-side*1.7,b,u-side*1.7,y],EDGE if side < 0 else SLATE)
		_arch(x+side*w*0.38,b+h*0.26,w*0.135,h*0.16,BLACK,glow)
	if roof:
		_face([x-w-3,b,x-w*0.47,b-h*0.13,x,a,x+w*0.47,b-h*0.13,x+w+3,b,x,b+4],BLACK,2)
		_face([x-w-3,b,x-w*0.47,b-h*0.13,x,a,x-2,b+3],Color("236077"))
		_face([x-2,b+3,x,a,x+w*0.47,b-h*0.13,x+w+3,b],Color("102c48"))
		_line([x-w-3,b,x-w*0.47,b-h*0.13,x,a],EDGE,1.4)
		_line([x-2,b+3,x,a-6],BRASS,1)
		_jewel(x,a,2.6,GOLD)
	else:
		for i in 3:
			var left := x-w+i*0.76*w
			_panel(left,b-9,0.48*w,11,SLATE,ROCK)
			_line([left,b,left,b-9,left+0.48*w,b-9],EDGE,1.4)
			_line([left+0.48*w,b-9,left+0.48*w,b],BLACK,2)
	for dy in [1,5]:
		_line([x-w-2,b+dy,x,b+4+dy,x+w+2,b+dy],BLACK,3.8)
		_line([x-w-2,b+dy,x,b+4+dy,x+w+2,b+dy],GOLD if dy == 1 else BRASS,1.25)


func _stairs(w: float, stone: Color = SLATE) -> void:
	for j in 3:
		var y := 4.0*j
		var r := w+3*j
		_face([-r,y-3,r,y-3,r+3,y+1,r+3,y+4,-r-3,y+4,-r-3,y+1],BLACK)
		_panel(-r,y-2,r*2,3,stone,ROCK)
		_line([-r,y-2,r,y-2],stone.lightened(0.32))
		for i in range(-2,3):
			var x := i*r/2.6+4.0*(j%2)
			_line([x,y-2,x-1,y+1],BLACK)


func _crown(x: float, y: float, size: float, tint: Color) -> void:
	var p := Vector2(x,y)
	for r in [size,size*0.74]:
		pen.draw_arc(p,r,0,TAU,80,BLACK,4,true)
		pen.draw_arc(p,r,0,TAU,80,BRASS,1.85,true)
		pen.draw_arc(p,r,PI,TAU,48,GOLD,0.86,true)
	for j in 24:
		var d := Vector2.from_angle(j*TAU/24)
		pen.draw_line(p+d*size*0.77,p+d*size*(1.2 if j%3 == 0 else 0.94),tint,1.2,true)
		if j%3 == 0:
			var q := p+d*size
			_jewel(q.x,q.y,3.5,tint)


func _hall(lv: int) -> void:
	_shine(0,-55,187,Color("ff8d433c"))
	if lv == 3:
		_crown(0,-74,53,GOLD)
	for side in [-1,1]:
		if lv > 1:
			_tower(38*side,-11,14,82+lv*11,FIRE)
		if lv == 3:
			_tower(68*side,-6,10,96,FIRE)
	_tower(0,-9,21,89+lv*19,FIRE)
	_face([-66,0,-58,-51,0,-68,58,-51,66,0],ROCK,3)
	for side in [-1,1]:
		_tower(side*53,0,15,51+lv*11,FIRE)
		for i in [27,34]:
			_arch(side*i,-16,2,32,BLACK,FIRE)
	_face([-37,-3,-29,-54,0,-90,29,-54,37,-3],BLACK,4)
	_line([-33,-52,0,-90,33,-52],BRASS,4)
	_line([-33,-53,0,-91,33,-53],GOLD,1)
	_arch(0,0,22,65,BRASS,FIRE.darkened(0.52))
	_arch(0,0,17,57,GOLD,BLACK)
	_jewel(0,-72,7,GOLD)
	_stairs(60)
	_shine(0,4,126,Color("ffa5309c"),0.22)
	for side in [-1,1]:
		_face([side*25,5,side*29,-55,side*32,-64,side*36,-7,side*42,6],SLATE,2)
		_line([side*30,0,side*32,-58],GOLD,1.3)
		_jewel(side*32,-22,5,FIRE)
		_line([side*48,1,side*48,-21],BLACK,6)
		_jewel(side*48,-23,5,GOLD)
		_shine(side*48,-23,27,FIRE)
	_face([-20,-16,-8,-5,8,-5,20,-16,0,-12],BRASS,2)
	_line([-20,-17,0,-12,20,-17],GOLD,2)
	_shine(0,-26,65+lv*9,Color("ff641baf"))


func _workshop(lv: int) -> void:
	for side in [-1,1]:
		if lv > 1:
			_tower(side*60,0,10,46+lv*15,BLUE)
	_face([-58,0,-55,-40,-29,-66,0,-74,29,-66,55,-40,58,0],ROCK,3)
	_panel(-52,-33,104,33,Color("1d5c74"),BLACK)
	for side in [-1,1]:
		for j in 3:
			_arch(side*(26+10*j),-6,2,31-j*4,BLACK,BLUE)
		_face([side*54,-7,side*46,-41,side*72,-75,side*64,-31],BLACK,2)
		_line([side*53,-11,side*60,-46,side*72,-75],EDGE,2)
		_jewel(side*60,-37,7,BLUE)
	_stairs(48)
	_arch(0,0,16,39,BRASS,BLACK)
	var p := Vector2(0,-63)
	pen.draw_circle(p,34,BLACK,true,-1,true)
	_crown(0,-63,34,BLUE)
	for j in 3:
		var points := PackedVector2Array()
		for i in 65:
			points.append(p+(Vector2.from_angle(i*TAU/64)*Vector2(12,29)).rotated(j*PI/3))
		pen.draw_polyline(points,Color("91e5ff"),1.1,true)
	_line([-11,-13,12,-26,-11,-33,10,-46],BLUE,1.6)
	for i in 5:
		_line([-18+i*8,-22,-14+i*8,-11],GOLD,1.6)
	_shine(0,-63,114,Color("0abad5ab"))
	_jewel(0,-63,12,BLUE)
	if lv == 3:
		_crown(0,-63,44,GOLD)
	_shine(0,4,105,Color("37e2ffbf"),0.23)


func _barrack(lv: int) -> void:
	_face([-65,0,-60,-50,-36,-60,-26,-70,26,-70,36,-60,60,-50,65,0],BLACK,3)
	_panel(-57,-56,114,54,SLATE,ROCK)
	for j in 6:
		var y := -50+j*8
		_line([-54,y,54,y],BLACK,1.25)
		for x in [-31,27]:
			_line([x+6*(j%2),y,x+6*(j%2),y+8],BLACK)
	if lv == 3:
		_tower(0,-36,19,75,BLACK)
	for side in [-1,1]:
		_tower(side*51,0,14,49+lv*12,BLACK,lv == 3)
		if lv > 1:
			_tower(side*28,0,10,76+lv*6,BLACK)
	_face([-35,0,-30,-54,0,-78,30,-54,35,0],ROCK,3)
	_line([-35,-50,0,-78,35,-50],BLACK,8)
	_line([-35,-51,0,-79,35,-51],EDGE,2)
	_arch(0,0,24,58,BRASS,BLACK)
	for i in range(-3,4):
		var x := 6*i
		var y := -52+5*absi(i)
		_face([x-2,y,x+2,y,x,-26+absi(i)*2],SLATE,0.7)
	_line([-20,-33,20,-33],BRASS,1.6)
	_jewel(0,-64,6,GOLD)
	_stairs(55)
	for s in [-1,1]:
		_face([s*37,0,s*38,-17,s*33,-23,s*50,-23,s*45,-17,s*46,0],BLACK,1)
		_line([s*34,-22,s*49,-22],BRASS,2)
		_line([s*39,-15,s*44,-15],EDGE,1.2)


func _mine(lv: int) -> void:
	_face([-72,0,-63,-29,-51,-37,-39,-65,-18,-58,0,-76,19,-55,35,-59,61,-31,74,0],BLACK,3)
	for side in [-1,1]:
		for j in 4:
			var x: float = side*(34+9*j)
			var h := 54.0-11*j
			_face([x-12,0,x-8,-h,x,-h-8,x+14,-h*0.6,x+9,0],ROCK,1)
			_line([x-8,-h,x,-h-8,x+8,-h*0.77],BRASS,2)
			_jewel(x,-h*0.57,5+(j%2)*3,GOLD)
	_arch(0,1,25,49,BRASS,BLACK)
	_shine(0,-20,68,Color("ff8c2d9c"))
	for side in [-1,1]:
		var a: float = 27*side
		var top := -61-lv*13
		_line([a*1.65,0,a*0.82,top],BLACK,13)
		_line([a*1.65,0,a*0.82,top],Color("80503a"),8)
		_line([a*1.56,-2,a*0.77,top],BRASS,2)
		_line([a*1.13,-14,a*0.85,-51,-a*0.34,top],BLACK,9)
		_line([a*1.13,-14,a*0.85,-51,-a*0.34,top],BRASS,4)
		if lv >= 2:
			_line([a*1.92,-6,a*1.92,-57,a*0.86,top+4],BLACK,8)
			_line([a*1.92,-6,a*1.92,-57,a*0.86,top+4],BRASS,3)
		if lv == 3:
			_line([a,-79,a*2.35,-99],BLACK,9)
			_line([a,-79,a*2.35,-99],BRASS,4)
			_line([a*2.16,-96,a*2.16,-60],EDGE)
			_jewel(a*2.16,-57,6,GOLD)
			_shine(a*2.16,-57,27,FIRE)
	for j in lv:
		var y := -49-18*j
		_line([-41,y,41,y],BLACK,12)
		_line([-41,y,41,y],Color("74432e"),8)
		_line([-41,y-4,41,y-4],GOLD,1.4)
		for i in [-31,-21,21,31]:
			pen.draw_circle(Vector2(i,y),2,BLACK)
	_crown(0,-55-9*lv,17,GOLD)
	_jewel(0,-55-9*lv,7,GOLD)
	for j in 10:
		var x := -54+j*12
		_line([x+4,-4,x,14],BLACK,6)
		_line([x+4,-4,x,14],Color("80523d"),3)
	for i in [2,11]:
		_line([-65,i,65,i],BLACK,6)
		_line([-65,i-1,65,i-1],EDGE,2)


func _altar(lv: int) -> void:
	_shine(0,-47,168,Color("169ad992"))
	if lv == 3:
		_crown(0,-66,38,BLUE)
	_stairs(49)
	for side in [-1,1]:
		for i in lv:
			var x: float = side*(24+15*i)
			var h := 54+i*11
			_face([x-side*12,0,x-side*8,-42,x+side*12,-h-13,x+side*7,-34,x+side*12,0],BLACK,2)
			_line([x,0,x,-38,x+side*12,-h-13],EDGE,2)
			_line([x,-6,x-side*5,-24,x+side*6,-45],BRASS,2)
			_jewel(x,-33,6,BLUE)
			_shine(x,-33,32,BLUE)
	_face([-40,-30,0,-20,40,-30,17,-5,0,2,-17,-5],BLACK,2)
	_line([-40,-30,0,-20,40,-30],GOLD,2)
	_line([-33,-24,0,-15,33,-24],BLUE,1.5)
	_jewel(0,-13,9,BLUE)
	_shine(0,-30,112,BLUE,0.26)


func _morgue(lv: int) -> void:
	var h := 47+lv*9
	_panel(-56,-h,112,h,SLATE,BLACK)
	for i in range(-3,4):
		_arch(i*15,-5,5,h-8,EDGE,BLACK)
		_line([i*15,-h+15,i*15,-6],Color("4e989e"),2)
	_line([-54,-30,54,-30],BLACK,5)
	_line([-54,-30,54,-30],EDGE,1.1)
	_face([-69,-h+5,-44,-h-12,0,-h-16,44,-h-12,69,-h+5],ROCK,3)
	_line([-67,-h+5,67,-h+5],EDGE,2)
	for side in [-1,1]:
		if lv == 3:
			_tower(57*side,0,11,97,BLUE)
		else:
			_line([55*side,-h+6,55*side,0],BLACK,9)
			_line([55*side,-h+6,55*side,0],SLATE,5)
		for j in lv:
			var x: float = (19+12*j)*side
			_line([x,-h-22,x,-h-6],BLACK,4)
			_line([x-5,-h-17,x+5,-h-17],BLACK,3)
	_stairs(61)
	_face([-14,-h+4,-11,-h-11,0,-h-20,11,-h-11,14,-h+4,6,-h+5,5,-h+13,-5,-h+13,-6,-h+5],EDGE,2)
	for s in [-1,1]:
		_jewel(s*6,-h,4,BLUE)
	_shine(0,-h,54,Color("2cc7ff80"))


func _plots() -> void:
	for j in [9,5,0]:
		_face([-69,6+j,-44,-36+j,55,-36+j,68,6+j,52,16+j,-54,16+j],ROCK if j == 0 else BLACK,2)
		_line([-69,6+j,-54,16+j,52,16+j,68,6+j],SLATE,1.4)
	_line([-61,5,-40,-32,51,-32,60,5,49,12,-49,12,-61,5],EDGE)
	for i in range(-2,3):
		_line([i*18+5,-31,i*20-1,11],BLACK,1.4)
	_line([-49,-12,55,-12],BLACK)
	for s in [-1,1]:
		for y in [-30,8]:
			_jewel((44 if y == 8 else 37)*s,y,5,GOLD)
	_shine(0,-11,100,Color("55deffab"),0.7)
	for d in [Vector2(14,0),Vector2(0,14)]:
		var p := Vector2(0,-11)
		pen.draw_line(p-d,p+d,BLACK,8,true)
		pen.draw_line(p-d,p+d,Color("caffff"),4,true)


func _parts() -> void:
	# The last row holds moving parts. Keep a gutter between neighboring pieces.
	for i in 6:
		var a := Vector2(18*(i%3)-10,-14-5*(i%2))
		var b := a+Vector2(-6,-6)
		pen.draw_line(a,b,Actors.BONE,3,true)
		for p in [a,b]:
			pen.draw_circle(p,2.4,Actors.BONE)
	_face([-20,-16,20,-16,15,-3,-15,-3],Color("7a4532"),2)
	_line([-20,-16,20,-16],GOLD,2)
	for s in [-1,1]:
		pen.draw_circle(Vector2(s*11,-2),5,BLACK)
		pen.draw_circle(Vector2(s*11,-2),3,BRASS)
		pen.draw_circle(Vector2(s*11,-2),1,BLACK)
	_shine(0,-71,70,Color("00c7ffaf"))
	_jewel(0,-71,22,BLUE)
	_line([-8,-75,0,-91,4,-70,-2,-54],Color("d1fbff"),1.5)
	for i in 2:
		var x := -65+i*130
		var d := 1 if i == 0 else -1
		var tint := BLUE if i == 0 else GOLD
		_face([x-15,-103,x+15,-103,x+15,-62,x,-51,x-15,-62],tint.darkened(0.71),3)
		_line([x-14,-102,x-14,-63,x,-53,x+14,-63,x+14,-102],tint,1.5)
		_line([x-18,-104,x+18,-104],BRASS,4)
		_line([x-18,-105,x+18,-105],GOLD,1)
		_line([x-9,-79+3*d,x,-79-8*d,x+9,-79+3*d],tint,4)
		_line([x,-79-5*d,x,-79+12*d],tint,4)
		_jewel(x,-106,5,tint)
		_face([x-10,-23,x-7,-29,x+7,-29,x+10,-23,x+7,0,x-7,0],BLACK,2)
		_face([x-8,-22,x-5,-27,x+5,-27,x+8,-22,x+5,-4,x-5,-4],SLATE if i == 0 else Color("237d96"))
		_line([x-5,-4,x-8,-22,x-5,-27,x+5,-27],EDGE)
		_line([x,-22,x,-8],EDGE if i == 0 else BLUE,2)
		_line([x-4,-18,x+4,-18],EDGE if i == 0 else BLUE,2)
		if i == 1:
			_shine(x,-16,42,BLUE)
			_jewel(x,-23,6,Color.WHITE)


func _buildings(canvas: Node2D) -> void:
	pen = canvas
	for index in 20:
		var at := Vector2(index%4,floori(index/4.0))*Vector2(224,200)+Vector2(112,161)
		pen.draw_set_transform(at*3,0,Vector2.ONE*3)
		if index == 19:
			_parts()
			continue
		_shine(0,3,214,Color("030811"),0.31)
		_shine(0,1,187,Color("02060e"),0.25)
		if index == 18:
			_plots()
		else:
			var draw_building: Callable = [_hall,_workshop,_barrack,_mine,_altar,_morgue][floori(index/3.0)]
			draw_building.call(1+index%3)
	pen.draw_set_transform(Vector2.ZERO)
