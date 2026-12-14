extends Node2D
## Mount at the viewport origin, underneath the HUD. No independent process or input loop.
const C = preload("res://army/data/config.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Actors = preload("res://army/view/army_actors.gd")
const Effects = preload("res://army/view/army_fx.gd")
const SKY := preload("res://art/valley.svg")
const CITY := preload("res://art/citadel.svg")
const EMBER := preload("res://art/ember.svg")
const LIGHT := preload("res://art/halo.svg")
const TOWER := preload("res://art/units/watchtower.svg")
const SHIELD := preload("res://art/units/iron.svg")
const WATCH_SANS := preload("res://art/type/watch-sans.otf")
const ICE := Color("a7ecff")
const GOLD := Color("fdd88c")
const SEA := Color("5ff6cf")
const RED := Color("ff6056")
const INK := Color("091528")
const LANE_HALF := 55.0
var _battle
var _state := {}
var _overlay := {}
var _fx := Effects.new()
var _actors := Actors.new()
var _ground := Node2D.new()
var _field := Node2D.new()
var _projection: Transform2D
var _width := 1280.0
var _zoom := 1.0
var _moving := {}
var _font := WATCH_SANS.duplicate() as FontFile


func _init() -> void:
	_font.allow_system_fallback = false
	_ground.draw.connect(_terrain)
	_field.draw.connect(_paint)
	add_child(_ground)
	add_child(_field)
	set_viewport_size(Vector2(1280,720))


func set_viewport_size(size: Vector2) -> void:
	if size.x <= 0 or size.y <= 0:
		return
	_zoom = size.y/720.0
	_width = size.x/_zoom
	_ground.scale = Vector2.ONE*_zoom
	_field.scale = _ground.scale
	var right := Vector2(_width*0.00091,-0.022)
	var down := Vector2(-0.17,1)
	_projection = Transform2D(right,down,Vector2(_width*0.5,324)-right*500-down*350)
	_ground.queue_redraw()
	_field.queue_redraw()


func _map(p: Vector2) -> Vector2:
	return _projection*p


func world_to_screen(pos: Vector2) -> Vector2:
	return _map(pos)*_zoom


func screen_to_world(screen_pos: Vector2) -> Vector2:
	return _projection.affine_inverse()*(screen_pos/_zoom)


func pick_lane(screen_pos: Vector2) -> int:
	var p := screen_to_world(screen_pos)
	if p.x < -0.001 or p.x > C.MAP_WIDTH+0.001:
		return -1
	for lane in 2:
		if absf(p.y-C.LANE_Y[lane]) <= LANE_HALF+0.001:
			return lane
	return -1


func bind(battle) -> void:
	_battle = battle
	_fx = Effects.new()
	_state = {}
	_moving.clear()
	if battle != null:
		# A restored paused step may already be suppressing a post.
		for event in battle.events:
			if event.type == "suppress":
				_fx.suppressed[event.lane] = event.tick
	_refresh()


func _refresh() -> void:
	if _battle != null:
		var next: Dictionary = _battle.ui_state()
		if _state.get("tick",-1) != next.tick:
			_moving.clear()
			for u in next.units:
				var old: Dictionary = _fx.last_seen.get(u.uid,u)
				_moving[u.uid] = old.x != u.x or old.y != u.y
		_state = next
		_formation()
		_fx.remember(next.units)
	_field.queue_redraw()


func _formation() -> void:
	# Only the detached UI snapshot gets display positions. Preserve the closest
	# rank, packing rear files toward their own side instead of stacking faces.
	var units: Array = _state.units
	units.sort_custom(func(a,b):
		if a.enemy != b.enemy:
			return a.enemy
		if a.x == b.x:
			return a.uid < b.uid
		return a.x < b.x if a.enemy else a.x > b.x)
	var occupied := [[],[]]
	for u in units:
		var p := _map(Vector2(u.x,u.y))
		var dy: float = u.y-C.LANE_Y[u.lane]
		if u.to_lane < 0 and absf(dy) <= 14:
			p += Vector2(-dy*0.62,dy*1.55)
		var team: Array = occupied[int(u.enemy)]
		var exit_x := _map(Vector2(C.GATE_X,C.LANE_Y[u.lane])).x
		var spacing := 23.0 if u.to_lane >= 0 else 40.0
		var direction := 1 if u.enemy else -1
		for rank in 2:
			var crowded := false
			for other in team:
				var q: Vector2 = other.display_pos
				if absf(q.x-p.x) < spacing-1 and absf(q.y-p.y) < spacing:
					crowded = true
					break
			if not crowded:
				break
			var shifted := p.x+direction*(spacing+8)
			if not u.enemy and shifted < exit_x:
				# At the gate there is no room for rear ranks inside the tower.
				# Move the preceding file out onto the road instead.
				shifted = maxf(shifted,exit_x)
				for other in team:
					var front: Vector2 = other.display_pos
					if absf(front.x-shifted) < spacing and absf(front.y-p.y) < spacing:
						other.display_pos.x = shifted+spacing
			if u.to_lane >= 0 and absf(shifted-_map(Vector2(u.x,u.y)).x) > 36:
				break
			if shifted < 32 or shifted > _width-32:
				break
			p.x = shifted
		u.display_pos = p
		team.append(u)
	for u in units:
		u.display_pos = _projection.affine_inverse()*u.display_pos
	units.sort_custom(func(a,b): return a.display_pos.y < b.display_pos.y)


func consume_events(events: Array) -> void:
	_fx.consume(events)
	_refresh()


func tick_visual(delta: float, paused: bool) -> void:
	if not paused:
		_fx.advance(maxf(delta,0))
	# Commands and reservations can change between steps, including while paused.
	_refresh()


func set_overlay(overlay: Dictionary) -> void:
	_overlay = overlay.duplicate(true)
	_field.queue_redraw()


func _glow(canvas: Node2D, p: Vector2, size: Vector2, tint: Color) -> void:
	canvas.draw_texture_rect(LIGHT,Rect2(p-size*0.5,size),false,tint)


func _poly(canvas: Node2D, coords: Array, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	canvas.draw_colored_polygon(points,tint)
	points.append(points[0])
	canvas.draw_polyline(points,tint,0.8,true)


func _wash(c: Node2D, rect: Rect2, top: Color, bottom: Color) -> void:
	c.draw_polygon([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,
		Vector2(rect.position.x,rect.end.y)],[top,top,bottom,bottom])


func _gem(canvas: Node2D, p: Vector2, r: float, color: Color) -> void:
	canvas.draw_colored_polygon([p+Vector2.UP*r,p+Vector2.RIGHT*r*0.68,p+Vector2.DOWN*r,p+Vector2.LEFT*r*0.68],color)
	canvas.draw_colored_polygon([p+Vector2.UP*r,p,p+Vector2.LEFT*r*0.68],color.lightened(0.64))
	canvas.draw_colored_polygon([p+Vector2.DOWN*r,p,p+Vector2.RIGHT*r*0.68],color.darkened(0.43))


# Retained draw commands. No per-frame stone, arch or branch generation.
func _terrain() -> void:
	var c := _ground
	var rng := RandomNumberGenerator.new()
	rng.seed = 4761
	var sky_width := maxf(1920,_width)
	c.draw_texture_rect(SKY,Rect2((_width-sky_width)*0.5,-36,sky_width,756),false)
	_wash(c,Rect2(0,0,_width,720),Color("09162e05"),Color("09162e97"))
	for i in 2:
		var y: float = C.LANE_Y[i]
		c.draw_set_transform_matrix(_projection)
		# A dark lip and pointed arcade under each causeway, with the fog visible through.
		for j in range(-2,12):
			var x := j*97.0
			var center := Vector2(x,y+120)
			c.draw_arc(center,49,PI,TAU,30,Color("0b182c"),22,true)
			c.draw_arc(center,49,PI,TAU,30,Color("344662"),10,true)
			c.draw_arc(center,54,PI,TAU,30,Color("50627a"),1.4,true)
			for k in 11:
				var v := Vector2.from_angle(PI+PI*k/11)
				c.draw_line(center+v*43,center+v*54,Color("17273f"),1.5,true)
			c.draw_rect(Rect2(x-60,y+85,23,80),Color("102036"))
			c.draw_rect(Rect2(x-60,y+85,6,77),Color("2c4059"))
			c.draw_rect(Rect2(x-64,y+77,32,12),Color("32445b"))
			c.draw_rect(Rect2(x-65,y+86,33,4),INK)
			for k in 6:
				var a := Vector2(x-65+rng.randf()*31,y+64)
				for n in rng.randi_range(2,11):
					var b := a+Vector2(rng.randf_range(-4,4),5)
					c.draw_line(a,b,Color("102637"),2,true)
					c.draw_circle(b+Vector2(3 if n%2 else -3,1),2,Color("295055"))
					a = b
		c.draw_rect(Rect2(-130,y-55,1280,125),Color("18273a"))
		for j in range(-4,31):
			var x := j*42.0
			for edge in [-1,1]:
				var rim := Vector2(x,y+edge*51-4)
				c.draw_rect(Rect2(rim,Vector2(41,10)),Color("48596b"))
				c.draw_line(rim,rim+Vector2(41,0),Color("94adb3"),1.6,true)
				if edge == 1:
					c.draw_rect(Rect2(rim+Vector2(0,11),Vector2(41,7)),Color("2c4056"))
		for row in 6:
			for j in range(-4,27):
				_slab(Vector2(j*48+row%2*24,y-45+row*15),Vector2(47,14),rng)
		_wash(c,Rect2(-100,y-45,1200,90),Color("12243d9a"),Color("8ac5df12"))
		_wash(c,Rect2(-100,y+11,1200,34),Color("0d1b3200"),Color("0d1b3256"))
		for j in 220:
			var chip := Vector2(rng.randf_range(0,1000),y+rng.randf_range(-44,44))
			c.draw_line(chip,chip+Vector2(rng.randf_range(1,6),-0.4),Color("c0d9cd31"),1,true)
		for edge in [-1,1]:
			c.draw_line(Vector2(-100,y+edge*41),Vector2(1100,y+edge*41),Color("92acb158"),1.3,true)
			for j in 14:
				_gem(c,Vector2(j*80,y+edge*41),4,Color("9ba491"))
		c.draw_set_transform(Vector2.ZERO)
		for j in 10:
			_glow(c,_map(Vector2(115*j,y+114)),Vector2(392,95),Color("63afcd40"))
			if j in [0,1,4,5,8,9]:
				continue
			var root := _map(Vector2(j*109,y+160))
			_branch(root,Vector2(rng.randf_range(-20,20),-33),4,rng)
	c.draw_set_transform_matrix(_projection)
	for x in [40,920]:
		c.draw_rect(Rect2(x-98,190,190,310),Color("18263c"))
		for row in 17:
			for j in 4:
				_slab(Vector2(x-98+45*j+row%2*9,190+row*18),Vector2(44,17),rng)
	_bridge(rng)
	c.draw_set_transform(Vector2.ZERO)
	_wash(c,Rect2(0,496,_width,91),Color("08122300"),Color("081223"))
	c.draw_rect(Rect2(0,587,_width,133),Color("081223"))
	for j in 2:
		var y: float = C.LANE_Y[j]
		_glow(c,_map(Vector2(166,y)),Vector2(414,189),Color("ff973138"))
		_glow(c,_map(Vector2(804,y)),Vector2(380,166),Color("ff353a37"))
		_glow(c,_map(Vector2(379,y)),Vector2(660,120),Color("a7edff21"))
	for i in 60:
		var base := Vector2(rng.randf()*_width,715)
		_branch(base,Vector2(rng.randf_range(-30,30),-rng.randf_range(18,64)),3,rng)


func _slab(p: Vector2, size: Vector2, rng: RandomNumberGenerator) -> void:
	var color := Color("35475d").lerp(Color("516277"),rng.randf())
	var chip := rng.randf_range(1,5)
	var a := Vector2(chip,0)
	var b := Vector2(size.x-2,0)
	_ground.draw_colored_polygon([p+a,p+b,p+Vector2(size.x,2),p+size-Vector2(chip,0),
		p+Vector2(1,size.y),p+Vector2(0,3)],color)
	_ground.draw_line(p+a,p+b,color.lightened(0.18),1,true)
	if rng.randf() < 0.36:
		_ground.draw_polyline([p+a*3,p+a*4+Vector2(1,4),p+a*4+Vector2(-2,8)],Color("20344b99"),1,true)


func _branch(p: Vector2, v: Vector2, depth: int, rng: RandomNumberGenerator) -> void:
	if depth == 0:
		return
	var q := p+v
	var side := v.orthogonal().normalized()*depth
	_ground.draw_colored_polygon([p-side,p+side,q+side*0.58,q-side*0.58],Color("0c1a2b"))
	_branch(q,v.rotated(rng.randf_range(-0.43,0.43))*0.79,depth-1,rng)
	_branch(q,v.rotated(0.84 if depth%2 else -0.94)*0.69,depth-1,rng)


func _bridge(rng: RandomNumberGenerator) -> void:
	var c := _ground
	c.draw_rect(Rect2(440,287,121,131),Color("102238"))
	# Side elevation. The profile bulges out at both piers, narrowing at the crown.
	for i in 24:
		var angle := PI*i/24
		var y := 350-52*cos(angle)
		var next := 350-52*cos(angle+PI/24)
		var x := 586-18*sin(angle)
		c.draw_rect(Rect2(560,y,x-560,next-y),Color("0e1e31"))
		c.draw_rect(Rect2(x-8,y,8,next-y-0.3),Color("34495f"))
		c.draw_line(Vector2(x,y),Vector2(x,next),Color("617785"),1,true)
	for j in 9:
		for i in 3:
			_slab(Vector2(449+34*i,287+j*14),Vector2(33,13),rng)
	_wash(c,Rect2(449,287,102,61),Color("0c1b3382"),Color("9be3ff33"))
	_wash(c,Rect2(449,348,102,65),Color("9be3ff33"),Color("0c1b3382"))
	for x in [458,542]:
		c.draw_line(Vector2(x,287),Vector2(x,413),Color("d1b986bd"),1.5,true)
		for y in [323,350,377]:
			_gem(c,Vector2(x,y),5,GOLD)
	for x in [443,556]:
		for j in 8:
			var p := Vector2(x-6,285+16*j)
			c.draw_rect(Rect2(p,Vector2(12,16)),Color("25374c"))
			c.draw_rect(Rect2(p-Vector2(0,4),Vector2(12,14)),Color("637889"))
			c.draw_line(p-Vector2(0,4),p+Vector2(12,-4),Color("adc5c4"),1.5,true)
		for y in [293,404]:
			c.draw_rect(Rect2(x-10,y-21,20,26),INK)
			c.draw_rect(Rect2(x-8,y-18,16,16),Color("314962"))
			c.draw_rect(Rect2(x-12,y-24,24,7),Color("7d928f"))
			c.draw_rect(Rect2(x-10,y-27,20,4),GOLD)
			_gem(c,Vector2(x,y-10),5,GOLD)


func _paint() -> void:
	var c := _field
	var time := _fx.clock
	for i in 7:
		var mist := Vector2(_width*(i+0.5)/7+sin(time*0.27+i*6)*42,354+4*sin(time+i))
		_glow(c,mist,Vector2(392,64),Color("76bfd333"))
	for x in [443,556]:
		for y in [293,404]:
			_flame(_map(Vector2(x,y-26)),15)
	for i in 54:
		var p := Vector2(fposmod(i*317.4+time*5,_width),340+sin(i*8.3+time*0.5)*30)
		c.draw_circle(p,1.2,Color(0.56,0.93,1,0.43+sin(i+time)*0.25),true,-1,true)
	if _state.is_empty():
		return
	_castle()
	_camp()
	for lane in 2:
		_post(lane)
		_lane_marks(lane)
	_orders()
	var counts := [0,0]
	var units: Array = _state.units
	for u in units:
		if u.to_lane >= 0:
			counts[u.to_lane] += 1
	var preview: Dictionary = _overlay.get("transfer_preview",{})
	for lane in 2:
		if preview.get("to_lane",-1) == lane and preview.get("ok",true):
			_transfer(lane,preview.get("count",0),true)
		elif counts[lane] > 0:
			_transfer(lane,counts[lane],false)
	for u in units:
		var p := _map(u.display_pos)
		var strike := clampf((_fx.attack.get(u.uid,time)-time)/0.28,0,1)
		var flash := clampf((_fx.hurt.get(u.uid,time)-time)/0.20,0,1)
		_actors.render(c,u,p,time,_state.tick,_moving.get(u.uid,false),strike,flash)
	_fx.draw(c,_map)
	for lane in 2:
		var line: Dictionary = _state.lanes[lane]
		if line.command == Battle.HOLD:
			_flag_top(_map(Vector2(line.hold_x,C.LANE_Y[lane])),SEA)
	_hover()


func _flame(p: Vector2, size: float) -> void:
	var wave := sin(_fx.clock*9+p.x)+0.45*sin(_fx.clock*17+p.y)
	_glow(_field,p-Vector2(0,size*0.55),Vector2.ONE*size*3.6,Color(1,0.41,0.07,0.65+wave*0.14))
	_field.draw_set_transform(p,wave*0.075)
	var h := size*(1.25+wave*0.14)
	_field.draw_texture_rect(EMBER,Rect2(-size*0.5,-h,size,h),false)
	_field.draw_set_transform(Vector2.ZERO)
	for j in 6:
		var t := fposmod(_fx.clock*0.65+j/6.0,1)
		var a := p+Vector2(sin(j*9+t*6)*size*0.36,-size*(0.7+t*1.7))
		_field.draw_circle(a,1.8*(1-t),Color(GOLD,1-t),true,-1,true)


func _meter(p: Vector2, width: float, progress: float, tint: Color) -> void:
	var c := _field
	var left := p-Vector2(width/2,4)
	c.draw_rect(Rect2(left-Vector2(3,3),Vector2(width+6,14)),INK)
	c.draw_rect(Rect2(left-Vector2.ONE,Vector2(width+2,10)),Color("596075"))
	c.draw_rect(Rect2(left,Vector2(width,8)),Color("241b2c"))
	c.draw_rect(Rect2(left,Vector2(width*progress,8)),tint.darkened(0.32))
	c.draw_rect(Rect2(left,Vector2(width*progress,4)),tint)
	for i in range(1,5):
		var mark := left+Vector2(width*i/5,0)
		c.draw_line(mark,mark+Vector2(0,8),Color("07152690"),1)
	for side in [-1,1]:
		_gem(c,p+Vector2(side*(width/2+4),0),8,GOLD)


func _castle() -> void:
	var c := _field
	var p := _map(Vector2(C.GATE_X,350))+_fx.shake("gate")
	var center := p-Vector2(91,19)
	_glow(c,center,Vector2(390,300),Color("ff854d77"))
	# Recessed curtain wall joins the two outlets behind the lit keep.
	c.draw_set_transform(p)
	_poly(c,[-183,-141,-44,-141,-74,104,-199,104],Color("121f34"))
	for row in 8:
		for col in 4:
			var brick := Vector2(-182+col*31+row%2*10,-132+row*13)
			c.draw_rect(Rect2(brick,Vector2(29,11)),Color("2a3c56"))
	for i in 8:
		c.draw_rect(Rect2(-184+i*16,-147,10,12),Color("405572"))
	c.draw_line(Vector2(-186,-134),Vector2(-57,-134),Color("b58458"),2,true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(CITY,Rect2(center-Vector2(125,92),Vector2(250,184)),false)
	_flame(center-Vector2(0,24),49)
	_glow(c,center+Vector2(0,51),Vector2(104,109),Color("ff82267a"))
	_sally_port(_map(Vector2(C.GATE_X,C.LANE_Y[0]))+_fx.shake("gate"))
	_sally_port(_map(Vector2(C.GATE_X,C.LANE_Y[1]))+_fx.shake("gate")+Vector2(-7,17))
	if _overlay.get("show_world_bars",true):
		_meter(Vector2(p.x-59,139),142,float(_state.city.gate_hp)/C.GATE_HP,SEA)
	if _state.city.gate_hp > 0:
		for i in 2:
			var gate := _map(Vector2(C.GATE_X,C.LANE_Y[i]))
			c.draw_arc(gate-Vector2(47,0),66,-0.83,0.83,32,Color("59fff032"),8,true)
			c.draw_arc(gate-Vector2(47,0),66,-0.83,0.83,32,Color("85f5e7bc"),2,true)
			_gem(c,gate+Vector2(19,0),7,SEA)


func _sally_port(gate: Vector2) -> void:
	var c := _field
	c.draw_set_transform(gate-Vector2(60,0))
	_poly(c,[-38,5,-29,-26,-29,-50,29,-50,29,-26,38,5],Color("11243a"))
	_poly(c,[-31,1,-25,-25,-25,-48,25,-48,25,-25,31,1],Color("39506a"))
	_poly(c,[-36,-43,-24,-51,0,-66,24,-51,36,-43,0,-39],Color("236373"))
	_poly(c,[0,-66,24,-51,36,-43,0,-39],Color("174456"))
	c.draw_polyline([Vector2(-30,-45),Vector2(0,-65),Vector2(30,-45)],Color("6dafb8"),1.5,true)
	c.draw_polyline([Vector2(-29,-48),Vector2(0,-44),Vector2(29,-48)],Color("122f43"),2,true)
	c.draw_polyline([Vector2(-36,-43),Vector2(0,-39),Vector2(36,-43)],GOLD,2,true)
	_gem(c,Vector2(0,-51),8,GOLD)
	c.draw_rect(Rect2(-17,-24,34,27),INK)
	c.draw_circle(Vector2(0,-24),17,INK,true,-1,true)
	c.draw_arc(Vector2(0,-24),17,PI,TAU,24,GOLD,2,true)
	for side in [-1,1]:
		c.draw_line(Vector2(side*17,-24),Vector2(side*17,3),GOLD,2,true)
		for i in 3:
			c.draw_line(Vector2(side*25,-27+i*9),Vector2(side*20,-27+i*9),Color("788a93"),2,true)
	_wash(c,Rect2(-15,-24,30,26),Color("e2703000"),Color("ffb947d0"))
	for x in range(-12,13,6):
		c.draw_line(Vector2(x,-33),Vector2(x,-25+absf(x)*0.23),Color("91684a"),2,true)
	for side in [-1,1]:
		_gem(c,Vector2(side*22,-33),4,GOLD)
	for i in 3:
		c.draw_rect(Rect2(-19-i*3,2+3*i,38+i*6,3),Color("152437"))
		c.draw_line(Vector2(-19-i*3,2+3*i),Vector2(19+i*3,2+3*i),GOLD,1,true)
	c.draw_set_transform(Vector2.ZERO)
	_glow(c,gate-Vector2(53,2),Vector2(96,39),Color("ff9a3977"))


func _spire(p: Vector2, scale: float, side: int) -> void:
	var c := _field
	c.draw_set_transform(p,0,Vector2(side*scale,scale))
	_poly(c,[-27,0,-17,-41,-22,-81,-30,-108,-10,-99,4,-160,23,-98,38,-116,24,-65,26,-22,37,0],Color("130e23"))
	_poly(c,[-20,-6,-12,-46,-16,-79,1,-88,2,-6],Color("533047"))
	_poly(c,[2,-6,1,-88,17,-79,16,-43,25,-6],Color("301e39"))
	_poly(c,[-20,-91,4,-154,4,-107,0,-83],Color("98304b"))
	_poly(c,[4,-154,21,-92,0,-83,9,-104],Color("50192f"))
	_poly(c,[-22,-96,4,-154,-10,-100,0,-83],Color("f05a58"))
	_poly(c,[-24,-101,1,-87,32,-107,21,-82,1,-74,-17,-83],Color("843546"))
	c.draw_polyline([Vector2(-24,-101),Vector2(1,-87),Vector2(32,-107)],Color("ff8164"),2,true)
	for i in 2:
		_poly(c,[-10+i*14,-42,-10+i*14,-65,-7+i*14,-71,-4+i*14,-65,-5+i*14,-44],Color("ff543c"))
	_gem(c,Vector2(2,-82),6,GOLD)
	c.draw_set_transform(Vector2.ZERO)


func _camp() -> void:
	var c := _field
	var p := _map(Vector2(C.CAMP_X,350))+_fx.shake("camp")+Vector2(16,68)
	var broken: bool = _state.camp_hp <= 0
	if _overlay.get("show_world_bars",true):
		_meter(Vector2(p.x+3,121),142,float(_state.camp_hp)/C.CAMP_HP,RED)
	if not broken:
		_glow(c,p-Vector2(0,124),Vector2(344,332),Color("ff142c90"))
		for side in [-1,1]:
			_spire(p+Vector2(50*side,-27),1.12,side)
		_spire(p,1.55,1)
	for side in [-1,1]:
		c.draw_set_transform(p,0,Vector2(side,1))
		_poly(c,[0,11,99,0,89,-39,76,-25,67,-58,56,-28,27,-67,0,-47],Color("17152a"))
		_poly(c,[0,5,91,-6,71,-14,53,-12,0,-28],Color("493049"))
		c.draw_set_transform(Vector2.ZERO)
		if not broken:
			_spire(p+Vector2(79*side,-2),0.71,side)
	if broken:
		return
	c.draw_set_transform(p)
	_poly(c,[-52,-7,-38,-87,0,-129,38,-87,52,-7],Color("150f23"))
	_poly(c,[-32,-9,-25,-71,0,-98,25,-71,32,-9],Color("891b3b"))
	_poly(c,[-25,-7,-18,-61,0,-83,18,-61,25,-7],Color("250d23"))
	for side in [-1,1]:
		c.draw_set_transform(p,0,Vector2(side,1))
		_poly(c,[0,-55,37,-83,71,-155,63,-79,41,-48,11,-33],Color("160e24"))
		_poly(c,[4,-55,40,-83,69,-149,56,-84,35,-58,15,-44],Color("c96d68"))
		_poly(c,[4,-55,40,-83,69,-149,46,-80],Color("ffe1ae"))
		for i in 3:
			var y := -52+i*16
			_poly(c,[26,y,47,y-14,54,y-10,36,y-4,23,y+15],Color("a35454"))
	c.draw_set_transform(Vector2.ZERO)
	var heart := p-Vector2(0,81+4*sin(_fx.clock*2))
	_glow(c,heart,Vector2(160,178),Color("ff282adb"))
	_gem(c,heart,32,Color("ff2038"))
	_gem(c,heart,19,Color("ffad52"))
	_gem(c,heart,11,Color("fff1ba"))
	for i in 18:
		var f := fposmod(i/18.0+_fx.clock*0.32,1)
		var a := p+Vector2(sin(i*13.5+f*3)*59,-35-193*f)
		c.draw_line(a,a+Vector2(2,-6),Color(RED,1-f),2,true)


func _label(p: Vector2, text: String, color: Color, size := 18) -> void:
	if _overlay.get("hide_text",false):
		return
	var pos := p+Vector2(-100,size*0.36)
	_field.draw_string_outline(_font,pos,text,HORIZONTAL_ALIGNMENT_CENTER,200,size,5,INK)
	_field.draw_string(_font,pos,text,HORIZONTAL_ALIGNMENT_CENTER,200,size,color)


func _post(lane: int) -> void:
	var line: Dictionary = _state.lanes[lane]
	var c := _field
	var p := _map(Vector2(C.BARRACKS_X,C.LANE_Y[lane]))+_fx.shake("post"+str(lane))
	var center := p-Vector2(0,20)
	var locked: bool = _fx.suppressed[lane] == _state.tick-1 and _state.tick > 0
	var due := -1
	for batch in _state.wave.plan:
		if batch.lane == lane and batch.actual_tick < 0 and not batch.cancelled:
			due = batch.due_tick-_state.tick
			break
	_glow(c,p,Vector2(145,62),Color("0b0d28"))
	for side in [-1,1]:
		c.draw_set_transform(p,0,Vector2(side,1))
		_poly(c,[0,9,54,3,41,-19,34,-12,23,-24,0,-15],Color("26152b"))
		_poly(c,[0,3,44,0,33,-8,20,-6,0,-13],Color("71414c"))
		c.draw_set_transform(Vector2.ZERO)
	if line.post_hp <= 0:
		return
	for side in [-1,1]:
		c.draw_texture_rect(TOWER,Rect2(p+Vector2(side*27-20,-65),Vector2(40,67)),false,Color(1.8,0.52,0.56))
		c.draw_set_transform(p,0,Vector2(side,1))
		_poly(c,[0,-1,34,-3,25,-46,0,-68],Color("1d1428"))
		_poly(c,[0,-13,25,-6,20,-37,0,-52],Color("833247"))
		_poly(c,[0,-25,35,-43,50,-71,43,-38,0,-12],Color("e1a580"))
		_poly(c,[0,-36,17,-50,5,-41,0,-58],Color("ff6045"))
		c.draw_set_transform(Vector2.ZERO)
	_gem(c,center,14,RED)
	_meter(p-Vector2(0,80),72,float(line.post_hp)/C.POST_HP,Color("ff9754"))
	c.draw_texture_rect(SHIELD,Rect2(p-Vector2(55,92),Vector2(22,24)),false)
	if due >= 0:
		var dial := p+Vector2(48,-80)
		c.draw_circle(dial,15,INK,true,-1,true)
		c.draw_arc(dial,13,0,TAU,32,Color("634453"),2,true)
		c.draw_arc(dial,13,-PI/2,TAU*clampf(due*C.STEP/12.0,0.01,1)-PI/2,36,GOLD,2.5,true)
		_label(dial,str(ceili(due*C.STEP)),GOLD,15)
	if locked and due >= 0:
		for side in [-1,1]:
			for j in range(-4,5):
				var a := center+Vector2(j*11,side*j*6-9)
				c.draw_set_transform(a,side*0.5,Vector2(1,0.55 if j%2 else 0.85))
				c.draw_arc(Vector2.ZERO,8,0,TAU,20,INK,6,true)
				c.draw_arc(Vector2.ZERO,8,0,TAU,20,ICE if side > 0 else GOLD,2.6,true)
		c.draw_set_transform(Vector2.ZERO)
		_gem(c,center-Vector2(0,9),16,ICE)
		_label(p-Vector2(0,106),"封锁中 +%.1fs" % (line.delay_ticks*C.STEP),ICE)


func _lane_marks(lane: int) -> void:
	var line: Dictionary = _state.lanes[lane]
	var y: float = C.LANE_Y[lane]
	var c := _field
	var selected: bool = _overlay.get("selected_lane",-1) == lane
	if selected:
		for edge in [-1,1]:
			var a := _map(Vector2(C.DROP_MIN,y+edge*46))
			var b := _map(Vector2(C.DROP_MAX,y+edge*46))
			c.draw_line(a,b,Color(GOLD,0.8),1.8,true)
			_gem(c,a,6,GOLD)
	if _overlay.get("summon_card_id","") != "":
		var end: float = line.control_x
		_zone(y,C.DROP_MIN,C.NEAR_END,Color("7de9b6"),0)
		_zone(y,C.NEAR_END,minf(C.MID_END,end),Color("68d9ff"),1)
		_zone(y,C.MID_END,end,Color("4884ff"),2)
		_zone(y,end,C.DROP_MAX,Color("fe525e"),3)
		var p := _map(Vector2(end,y))
		_glow(c,p,Vector2(28,148),Color("c9fcff80"))
		for edge in [-1,1]:
			_gem(c,_map(Vector2(end,y+edge*40)),8,Color.WHITE)
	if line.command == Battle.HOLD:
		_flag(line.hold_x,y,SEA)
	elif _state.result == "" and _overlay.get("summon_card_id","") == "":
		var retreat: bool = line.command == Battle.RETREAT
		var start := Vector2(C.DROP_MIN+40,y+30)
		var finish := Vector2(clampf(line.front_x+35,C.NEAR_END,C.DROP_MAX),y+30)
		if retreat:
			_dashes(_map(finish),_map(start),SEA)
		else:
			var a := _map(start)
			var b := _map(finish)
			c.draw_line(a,b,Color(GOLD,0.4),1.7,true)
			for i in 3:
				_arrow(b-Vector2(i*12,0),Vector2.RIGHT,Color(GOLD,0.85-i*0.2),7)


func _zone(y: float, a: float, b: float, color: Color, mode: int) -> void:
	if b <= a:
		return
	var c := _field
	c.draw_set_transform_matrix(_projection)
	c.draw_rect(Rect2(a,y-43,b-a,86),Color(color,0.34))
	if mode >= 2:
		var x := a-35
		while x < b:
			var left := maxf(x,a)
			var right := minf(x+35,b)
			var p := Vector2(left,y+43-86*(left-x)/35)
			var q := Vector2(right,y+43-86*(right-x)/35)
			c.draw_line(p,q,Color(color,0.59),3,true)
			x += 13 if mode == 3 else 21
	c.draw_rect(Rect2(a,y-43,b-a,86),Color(color,0.94),false,1.7,true)
	c.draw_set_transform(Vector2.ZERO)
	if b-a >= 47:
		var label: String = ["即时","2s","4s","×"][mode]
		_label(_map(Vector2((a+b)*0.5,y+34)),label,color.lightened(0.48))


func _flag(x: float, y: float, tint: Color) -> void:
	var c := _field
	var p := _map(Vector2(x,y))
	c.draw_set_transform(p,0,Vector2(1,0.25))
	var arc := PackedVector2Array([Vector2.ZERO])
	for i in 33:
		arc.append(Vector2.from_angle(-PI/2+i*PI/32)*C.GUARD_RADIUS)
	c.draw_colored_polygon(arc,Color(tint,0.15))
	c.draw_arc(Vector2.ZERO,C.GUARD_RADIUS,-PI/2,PI/2,48,Color(tint,0.72),3,true)
	c.draw_set_transform(p)
	c.draw_line(Vector2.ZERO,Vector2.UP*91,INK,6,true)
	c.draw_line(Vector2.ZERO,Vector2.UP*91,GOLD,2.5,true)
	c.draw_set_transform(Vector2.ZERO)


func _flag_top(p: Vector2, tint: Color) -> void:
	var c := _field
	c.draw_set_transform(p-Vector2(0,22))
	c.draw_line(Vector2.UP*64,Vector2.UP*95,GOLD,2.5,true)
	_gem(c,Vector2(0,-95),8,GOLD)
	var edge := 45+sin(_fx.clock*4)*4
	_poly(c,[0,-85,18,-88,edge,-80,35,-66,edge,-53,21,-59,0,-54],GOLD)
	_poly(c,[1,-83,18,-86,edge-4,-79,32,-66,edge-6,-57,21,-62,1,-57],Color("12555d"))
	_gem(c,Vector2(18,-72),10,tint)
	c.draw_set_transform(Vector2.ZERO)


func _arrow(tip: Vector2, dir: Vector2, tint: Color, r: float) -> void:
	var base := tip-dir*r
	var wing := dir.orthogonal()*r*0.74
	_field.draw_polyline([base-wing,tip,base+wing],tint,3,true)


func _dashes(a: Vector2, b: Vector2, tint: Color) -> void:
	var dir := a.direction_to(b)
	var length := a.distance_to(b)
	var s := fposmod(_fx.clock*37,17)
	while s < length:
		_field.draw_line(a+dir*s,a+dir*minf(s+10,length),INK,5,true)
		_field.draw_line(a+dir*s,a+dir*minf(s+10,length),tint,3,true)
		s += 17
	_arrow(b,dir,tint,12)


func _transfer(lane: int, count: int, preview: bool) -> void:
	var x := 478 if lane == 0 else 522
	var a := _map(Vector2(x,C.LANE_Y[1-lane]))
	var b := _map(Vector2(x,C.LANE_Y[lane]))
	_dashes(a,b,GOLD if preview else SEA)
	var p := a.lerp(b,0.5)+Vector2(-78 if lane == 0 else 78,0)
	_field.draw_circle(p,19,INK,true,-1,true)
	_field.draw_circle(p,19,GOLD if preview else SEA,false,2,true)
	_label(p,str(count),Color.WHITE)


func _orders() -> void:
	for order in _state.orders:
		if order.status == "pending":
			var left: float = maxf(0,order.due_tick-_state.tick)
			var p := _map(Vector2(order.x,C.LANE_Y[order.lane]))
			_seal(p,ICE,1-left/maxf(order.channel_ticks,1))
			_label(p-Vector2(0,44),"%.1fs" % (left*C.STEP),ICE)


func _seal(p: Vector2, tint: Color, progress: float) -> void:
	var c := _field
	_glow(c,p,Vector2(123,77),Color(tint,0.67))
	c.draw_set_transform(p,0,Vector2(1,0.60))
	c.draw_arc(Vector2.ZERO,44,0,TAU,64,tint,2,true)
	c.draw_arc(Vector2.ZERO,31,0,TAU,64,tint,1.3,true)
	for i in 12:
		var angle := i*TAU/12+_fx.clock
		var dir := Vector2.from_angle(angle)
		c.draw_line(dir*37,dir.rotated(0.45)*37,tint,2,true)
		c.draw_line(dir*31,dir.rotated(PI/3)*31,tint,1,true)
		_gem(c,dir*45,5,tint)
	if progress > 0:
		var points := PackedVector2Array([Vector2.ZERO])
		for i in 49:
			points.append(Vector2.from_angle(-PI/2+i*TAU*progress/48)*23)
		c.draw_colored_polygon(points,Color(tint,0.63))
	c.draw_set_transform(Vector2.ZERO)


func _hover() -> void:
	var pos = _overlay.get("hover_world")
	if not pos is Vector2 or not pos.is_finite():
		return
	var lane := pick_lane(world_to_screen(pos))
	if lane < 0:
		return
	var y: float = C.LANE_Y[lane]
	var card: String = _overlay.get("summon_card_id","")
	if card != "":
		var preview: Dictionary = _battle.preview_summon(card,lane,pos.x)
		var p := _map(Vector2(pos.x,y))
		_seal(p,SEA if preview.ok else RED,0)
		var caption := "×"
		if preview.ok:
			caption = "即时" if preview.channel_ticks == 0 else "%ds" % (preview.channel_ticks*C.STEP)
		_label(p-Vector2(0,45),caption,SEA if preview.ok else RED)
	elif _overlay.get("hold_flag_mode",false):
		var ok: bool = pos.x >= C.DROP_MIN and pos.x <= _state.lanes[lane].control_x
		_flag(pos.x,y,SEA if ok else RED)
		_flag_top(_map(Vector2(pos.x,y)),SEA if ok else RED)
