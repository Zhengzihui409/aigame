extends RefCounted
## All transforms below are foot-relative. Mirroring changes facing, never lane ownership.
const GUARD := preload("res://art/units/guard.svg")
const CAPE := preload("res://art/units/mantle.svg")
const SHIELD := preload("res://art/units/aegis.svg")
const IRON := preload("res://art/units/iron.svg")
const BONE := preload("res://art/units/bone.svg")
const SILK := preload("res://art/units/silk.svg")
const SPIDER := preload("res://art/units/spider.svg")
const WOLF := preload("res://art/units/hound.svg")
const PAW := preload("res://art/units/paw.svg")
const WEB := preload("res://art/web.svg")
const HALO := preload("res://art/halo.svg")
const SHADOW := preload("res://art/shadow.svg")
const ICE := Color("a7ecff")
const INK := Color("101427")
const BODY_SCALE := 1.17
const HEIGHT := {"skeleton":56, "bone_thrall":36, "bone_guard":48, "wolf":35,
	"archer":56, "armored":68, "spider":42}

var c: Node2D


func render(canvas: Node2D, u: Dictionary, feet: Vector2, time: float, tick: int,
		moving: bool, attack: float, hurt: float) -> void:
	c = canvas
	var enemy: bool = u.enemy
	var thrall: bool = u.is_summoned_minion
	var fused: bool = u.organs.size() > 1
	var phase: float = time * (16 if u.kind == "wolf" else 11) + u.uid * 1.7
	var walk := float(moving and u.root_until <= tick)
	var step := sin(phase) * walk
	var bob := -absf(step) * 3.2 + sin(time * 3.1 + u.uid) * 1.1
	var height: float = HEIGHT[u.kind]*BODY_SCALE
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
			c.draw_polyline([p+Vector2(9,-5),p,p+Vector2(9,5)],Color("ff705e"),2,true)
	elif fused:
		c.draw_set_transform(feet,0,Vector2(1,0.34)*BODY_SCALE)
		c.draw_arc(Vector2.ZERO,27,0,TAU,48,ICE,2.5,true)
		for i in 14:
			var v := Vector2.from_angle(i*TAU/14+time*0.55)
			c.draw_line(v*23,v.rotated(0.08)*31,Color.WHITE,1.6,true)
	else:
		c.draw_set_transform(feet,0,Vector2(1,0.32))
		c.draw_arc(Vector2.ZERO,18,0,TAU,40,aura,2,true)
	var facing := -1.0 if enemy else 1.0
	# A quick contact beat followed by the smaller opposite recoil.
	var reach := attack*(1.0+0.55*sin(attack*PI))
	var recoil := hurt*sin((1-hurt)*TAU+0.7)
	var origin := feet + Vector2((reach*7-recoil*7)*facing,bob-absf(recoil)*2)
	var stretch := Vector2(1.0+reach*0.055-recoil*0.07,1.0-reach*0.045+recoil*0.045)
	var tint := Color(1+hurt*1.6,1+hurt*1.4,1+hurt*1.3)
	var scale := height / 95.0
	if thrall:
		tint *= Color(0.69,1.37,1.75,0.76)
		c.draw_set_transform(Vector2.ZERO)
		c.draw_texture_rect(HALO,Rect2(feet-Vector2(27,49),Vector2(54,60)),false,Color(ICE,0.65))
	if u.kind == "spider":
		c.draw_set_transform(origin,-reach*0.15+recoil*0.12,stretch*0.53*BODY_SCALE)
		_spider(step, fused, tint)
	elif u.kind == "wolf":
		c.draw_set_transform(origin,-reach*0.16+recoil*0.12,Vector2(-0.56,0.56)*stretch*BODY_SCALE)
		for i in 4:
			var x := (-28 if i < 2 else 19) + 9*(i%2)
			c.draw_texture_rect(PAW,Rect2(x + step*(9 if i%2 else -9)-11,-37,22,39),false,tint)
		c.draw_texture_rect(WOLF,Rect2(-72,-81,144,84),false,tint)
	else:
		c.draw_set_transform(origin,facing*(reach*0.17-recoil*0.15),Vector2(facing,1)*scale*stretch)
		_walker(u.kind,step,attack,fused,tint)
	c.draw_set_transform(Vector2.ZERO)
	if u.root_until > tick:
		c.draw_texture_rect(WEB,Rect2(feet-Vector2(38,62),Vector2(76,72)),false)
	elif u.slow_until > tick:
		c.draw_texture_rect(WEB,Rect2(feet-Vector2(26,13),Vector2(52,22)),false,Color(ICE,0.75))
	if not enemy and u.stable_ticks_left <= 0 and u.decay_rate_per_sec > 0:
		var p := feet - Vector2(7,height*0.72)
		var crack := PackedVector2Array([p,p+Vector2(7,7),p+Vector2(1,10),p+Vector2(9,21)])
		c.draw_polyline(crack,Color("462e60"),3.5,true)
		c.draw_polyline(crack,Color("eab9ff"),1.4,true)
		for i in 7:
			var t := fposmod(time*0.63+i/7.0,1)
			var a := feet+Vector2(-13+sin(i*7.0+t*4)*10,-t*height)
			c.draw_line(a,a+Vector2(1,-5),Color(0.86,0.64,1,1-t),2,true)
	_bar(feet-Vector2(0,height+6),u)


func _walker(kind: String, step: float, attack: float, fused: bool, tint: Color) -> void:
	var guard := kind in ["skeleton","bone_thrall"]
	var body := Rect2(-60,-108,120,120)
	if guard:
		c.draw_texture_rect(CAPE,body,false,tint)
	if kind == "archer":
		for i in 3:
			var a := Vector2(-52+9*i,-86-i%2*5)
			c.draw_line(a,Vector2(-7,-24),Color("eebe7c"),2,true)
			c.draw_line(a,a+Vector2(7,9),Color("ff5954"),6,true)
		c.draw_line(Vector2(-32,-56),Vector2(-16,-28),INK,22,true)
	for side in [-1,1]:
		var toe := Vector2(side*(11+step*10),minf(side*step,0)*8)
		var leg := PackedVector2Array([Vector2(6*side,-33),toe*0.5+Vector2(7,-17),toe-Vector2(0,5),toe+Vector2(8,-4)])
		c.draw_polyline(leg,INK,12,true)
		c.draw_polyline(leg,Color("8caaad") if guard else Color("ce9989"),5,true)
	c.draw_texture_rect(GUARD if guard else BONE,body,false,tint)
	if guard:
		if fused:
			# Asymmetric woven mantle, white stitches and an ice clasp.
			c.draw_colored_polygon([Vector2(-14,-68),Vector2(-60,-40),Vector2(-53,-10),
				Vector2(-31,-28),Vector2(-21,-17),Vector2(12,-52)],Color("458bac"))
			c.draw_texture_rect(WEB,Rect2(-65,-76,75,72),false,Color(1.7,1.3,1.5))
			c.draw_texture_rect(SILK,Rect2(-37,-76,44,36),false,Color(0.9,1.2,1.7))
		c.draw_texture_rect(SHIELD,Rect2(-2+attack*11,-57,44,52),false,tint)
	elif kind == "armored":
		c.draw_texture_rect(IRON,Rect2(-8,-66,68,73),false,tint*Color(1.6,0.73,0.7))
		c.draw_polyline([Vector2(-23,-73),Vector2(-4,-96),Vector2(27,-87)],INK,12,true)
		c.draw_polyline([Vector2(-23,-73),Vector2(-4,-96),Vector2(27,-87)],Color("eb4c48"),5,true)
	elif kind == "archer":
		var bow := PackedVector2Array([Vector2(22,-93),Vector2(44,-73),Vector2(56,-43),Vector2(48,-19),Vector2(30,-1)])
		c.draw_polyline(bow,INK,10,true)
		c.draw_polyline(bow,Color("ffc984"),4,true)
		c.draw_polyline([bow[0],Vector2(10,-42),bow[4]],Color("ffe6ce"),2,true)
		c.draw_line(Vector2(10,-42),Vector2(66,-46),Color("ffc984"),3,true)
	else:
		c.draw_line(Vector2(-4,-41),Vector2(34+18*attack,-31),INK,14,true)
		c.draw_line(Vector2(-4,-41),Vector2(34+18*attack,-31),Color("e2bd9b"),6,true)


func _spider(step: float, fused: bool, tint: Color) -> void:
	c.draw_texture_rect(SPIDER,Rect2(-60,-79,120,84),false,tint*Color(0.23,0.88,1))
	for side in [-1,1]:
		for i in 4:
			var sway: float = step * (1 if i%2 else -1) * side
			var knee := Vector2(side*(58-i*10)+4*sway,-58+i*8)
			var foot := Vector2(side*(66-15*i)+7*sway,-4+minf(sway,0)*9)
			var leg := PackedVector2Array([Vector2(side*9,-33),knee,foot])
			c.draw_polyline(leg,INK,10,true)
			c.draw_polyline(leg,Color("39cbb9"),4,true)
			c.draw_circle(knee,3.5,Color("abe9cf"))
	c.draw_texture_rect(SILK,Rect2(-47,-78,97,79),false,tint)
	if fused:
		for side in [-1,1]:
			for i in 3:
				var start := Vector2(0,-67+i*10)
				var end := Vector2(side*(28-i*3),-52+i*11)
				c.draw_line(start,end,INK,11,true)
				c.draw_line(start,end,Color("fff8d9"),7,true)
		c.draw_colored_polygon([Vector2(-17,-68),Vector2(0,-80),Vector2(17,-68),
			Vector2(10,-51),Vector2(6,-40),Vector2(-6,-40),Vector2(-10,-51)],Color("fff8d9"))
		for side in [-1,1]:
			c.draw_circle(Vector2(7*side,-61),4.8,INK)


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
	c.draw_line(start+Vector2(0,-1),start+Vector2(hp,-1),tint.lightened(0.43),1,true)
	if cap < width:
		capsule(c,start+Vector2(cap,0),width-cap,5,Color("59376e"))
		var edge := cap
		while edge < width:
			c.draw_line(Vector2(x+edge,y+5),Vector2(x+minf(edge+3,width),y),Color("b088cc"),1.2,true)
			edge += 5


static func capsule(cvs: Node2D, p: Vector2, width: float, h: float, color: Color) -> void:
	cvs.draw_line(p,p+Vector2(width,0),color,h,true)
	cvs.draw_circle(p,h/2,color,true,-1,true)
	cvs.draw_circle(p+Vector2(width,0),h/2,color,true,-1,true)
