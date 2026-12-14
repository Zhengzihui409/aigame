extends Node2D
## Static scenery and bridge. Local coordinates use the beacon at x=0 and ground y=490.
const VALLEY := preload("res://art/valley.svg")
const CASTLE := preload("res://art/citadel.svg")
const HALO := preload("res://art/halo.svg")
const SKY := preload("res://view/sky.gdshader")
# RGB maps the mist's luminance, alpha blends it with the original blue.
const SKIES := [
	Color(1,1,1,0), Color(.55,.99,1.33,.36), Color(1.27,.79,1.64,.67),
	Color(1.24,.59,1.51,.86), Color(1.39,.37,.49,.9)
]
var sky := ShaderMaterial.new()
var current := 0

func _ready() -> void:
	var valley := Sprite2D.new()
	valley.texture = VALLEY
	valley.position.y = 360
	valley.show_behind_parent = true
	sky.shader = SKY
	valley.material = sky
	add_child(valley)
	set_night(1)

func set_night(index: int) -> void:
	if index == current:
		return
	current = index
	sky.set_shader_parameter("mist",SKIES[index-1])
	sky.set_shader_parameter("eclipse",index==5)
	# Only the cached valley changes. The bridge, units and flame stay neutral.
	var cache := get_viewport() as SubViewport
	if cache:
		cache.render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw() -> void:
	# The rear rank stands on the upper course, the front rank on the coping.
	draw_rect(Rect2(-960,432,1920,43),Color("273850"))
	for row in 3:
		for i in range(-13,13):
			var x := i*83 + (row%2)*41
			draw_rect(Rect2(x,433+row*12,81,11),Color("40556a").darkened(row*.09))
	draw_line(Vector2(-960,432),Vector2(960,432),Color("86b7bb"),2)
	draw_texture_rect(CASTLE, Rect2(-257, 96, 514, 386), false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	draw_rect(Rect2(-960, 470, 1920, 250), Color("10192d"))
	for i in range(-12, 13):
		var x := i * 83.0
		# Humped coping stones catch the pale light from the mountains.
		draw_rect(Rect2(x, 468, 81, 11), Color("486078"))
		draw_line(Vector2(x,468), Vector2(x + 80,468), Color("86b7bb"), 2.0)
		draw_rect(Rect2(x, 479, 82, 5), Color("273850"))
		for j in 2:
			var y := 484 + j * 14
			var a := x + (40 if j == 0 else 0)
			var tint := Color("495c72").lerp(Color("2c3d59"), rng.randf())
			draw_rect(Rect2(a, y, 81, 13), tint)
			draw_line(Vector2(a,y), Vector2(a + 81,y), Color("76869a"), 1.2)
		draw_rect(Rect2(x, 512, 82, 7),Color("28334b"))
		draw_line(Vector2(x,512), Vector2(x + 80,512), Color("81909a"),2)
		for j in 3:
			var a := x + (39 if j == 1 else 0)
			draw_rect(Rect2(a, 525 + 18 * j, 81, 16), Color("1d2b42").lerp(Color("111928"), rng.randf()))
		if i % 2 == 0:
			draw_arc(Vector2(x, 611),80,PI,TAU,32,Color("314057"),6,true)
			draw_circle(Vector2(x,615),78,Color("0a1424"),true,-1,true)
			for j in 6:
				var stem := Vector2(x - 65 + rng.randf_range(-20,20), 515)
				for k in rng.randi_range(3,10):
					var tip := stem + Vector2(rng.randf_range(-3,3), 5)
					draw_line(stem,tip,Color("203b45"),2,true)
					draw_circle(tip + Vector2(3 if k % 2 else -3,1), 2.6, Color("26505a"))
					stem = tip
	draw_texture_rect(HALO,Rect2(-138,407,276,151),false,Color(1,.54,.16,.38))
	# Near-foreground shadow bank keeps the command strip distinct from the road.
	for j in 96:
		draw_rect(Rect2(-960,514+j*2,1920,2),Color(0.024,0.057,0.114, minf(1.0,j / 47.0)))
	for side in [-1,1]:
		for i in 130:
			var x: float = side * rng.randf_range(510,996)
			var root := Vector2(x,725)
			var top := Vector2(x + rng.randf_range(-49,49),rng.randf_range(575,724))
			var col := Color("132937") if i < 45 else Color("091524")
			draw_line(root, top, col, 1.8, true)
			for j in 5:
				var p := top.lerp(root, j * .14)
				var q := Vector2(-1 if j%2 else 1,-.85)
				draw_colored_polygon(PackedVector2Array([p, p + q*15, p+Vector2(1,-6)]), col)
