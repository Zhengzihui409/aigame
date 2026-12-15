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
	quit(0 if ok else 1)
