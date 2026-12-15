extends Node2D
const Ink = preload("res://army/view/army_ink.gd")
## Mount at the viewport origin, underneath the HUD. No independent process or input loop.
const C = preload("res://army/data/config.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Actors = preload("res://army/view/army_actors.gd")
const Effects = preload("res://army/view/army_fx.gd")
const Landscape = preload("res://army/view/army_landscape.gd")
const Citadel = preload("res://army/view/army_citadel.gd")
const DISTRICT = preload("res://army/art/citadel_ground.png")
const ROAD = preload("res://army/art/road1280.png")
const WIDE_ROAD = preload("res://army/art/road1600.png")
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
const RANK_OFFSETS := [0,34,55,77]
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
var _cam_x := 0.0
var _in_city := false
var _moving := {}
var _font := WATCH_SANS.duplicate() as FontFile


func _init() -> void:
	_font.allow_system_fallback = false
	_ground.draw.connect(_terrain)
	_field.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_field.draw.connect(_paint)
	add_child(_ground)
	add_child(_field)
	set_viewport_size(Vector2(1280,720))


static func projection(width: float) -> Transform2D:
	var right := Vector2(width*0.00091,-0.022)
	var down := Vector2(-0.17,1)
	return Transform2D(right,down,Vector2(width*0.5,324)-right*500-down*350)


func set_viewport_size(size: Vector2) -> void:
	if size.x <= 0 or size.y <= 0:
		return
	_zoom = size.y/720.0
	_width = size.x/_zoom
	_ground.scale = Vector2.ONE*_zoom
	_field.scale = _ground.scale
	_projection = projection(_width)
	_position_layers()
	_ground.queue_redraw()
	_field.queue_redraw()


func min_camera_x() -> float:
	return -760.0


func max_camera_x() -> float:
	return 0.0


func camera_x() -> float:
	return _cam_x


func in_city() -> bool:
	return _in_city


func set_camera_x(x: float) -> void:
	var old := _cam_x
	_cam_x = clampf(x,min_camera_x(),max_camera_x())
	if not _in_city and _cam_x <= min_camera_x()*0.48:
		_in_city = true
	elif _in_city and _cam_x >= min_camera_x()*0.30:
		_in_city = false
	if old == _cam_x:
		return
	if (old == 0) != (_cam_x == 0):
		_ground.queue_redraw()
	_position_layers()
	_field.queue_redraw()


func pan_camera_by_screen_dx(dx: float) -> void:
	set_camera_x(_cam_x+dx/(_zoom*_projection.x.x))


func _position_layers() -> void:
	# A horizontal screen pan keeps the horizon level. Retain formation and
	# attack positions in unscrolled space, even while the battle is paused.
	_field.position = Vector2(-_cam_x*_projection.x.x*_zoom,0)
	_ground.position = _field.position


func _map(p: Vector2) -> Vector2:
	return _projection*p


func world_to_screen(pos: Vector2) -> Vector2:
	return _map(pos)*_zoom+_field.position


func screen_to_world(screen_pos: Vector2) -> Vector2:
	var p := _projection.affine_inverse()*((screen_pos-_field.position)/_zoom)
	# At wide resolutions the inverse can round a tap exactly on the gate
	# to 64.99994. Snap only the same projected pixel, never widen the lane.
	var edge := C.GATE_X-15.0
	if absf(p.x-edge) < 0.001 and world_to_screen(Vector2(edge,p.y)).x == screen_pos.x:
		p.x = edge
	return p


func pick_lane(screen_pos: Vector2) -> int:
	var p := screen_to_world(screen_pos)
	if p.x < C.GATE_X-15.0 or p.x > C.MAP_WIDTH+0.001:
		return -1
	for lane in 2:
		if absf(p.y-C.LANE_Y[lane]) <= LANE_HALF+0.001:
			return lane
	return -1


func city_slot_screen_rect(key: String) -> Rect2:
	if _state.is_empty():
		return Rect2()
	var city: Dictionary = _state.city
	var point := Citadel.anchor(key,city)
	if not point.is_finite():
		return Rect2()
	var building: Dictionary = city.buildings.get(key,{})
	if building.is_empty() and key.begins_with("plot_"):
		building = city.buildings.get(city.plots[Citadel.PLOTS.find(point)],{})
	var box := Citadel.footprint(building.get("kind",""))
	return Rect2(world_to_screen(point)+box.position*_zoom,box.size*_zoom)


func pick_city_slot(screen_pos: Vector2) -> Dictionary:
	if _state.is_empty() or not Rect2(Vector2.ZERO,Vector2(_width,720)*_zoom).has_point(screen_pos):
		return {}
	for place in Citadel.slots(_state.city):
		var box := city_slot_screen_rect(Citadel.key_of(place))
		if box.has_point(screen_pos):
			place.screen_rect = box
			return place
	return {}


func bind_battle(battle) -> void:
	bind(battle)


func sync_state() -> void:
	_refresh()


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
		if a.is_boss != b.is_boss:
			return a.is_boss
		if a.enemy != b.enemy:
			return a.enemy
		if a.x == b.x:
			return a.uid < b.uid
		return a.x < b.x if a.enemy else a.x > b.x)
	var occupied := [[],[]]
	_fx.sync_warnings(units,_state.tick)
	var by_id := {}
	for u in units:
		by_id[u.uid] = u
	for u in units:
		var p := _map(Vector2(u.x,u.y))
		var dy: float = u.y-C.LANE_Y[u.lane]
		if u.to_lane < 0 and absf(dy) <= 14:
			p += Vector2(-dy*0.62,dy*1.55)
			# Reserve a little silhouette space for both lunges at melee contact.
			if by_id.has(u.target):
				var target: Dictionary = by_id[u.target]
				var distance := absf(target.x-u.x)*_projection.x.x
				if absf(target.y-u.y) < 22:
					p.x += (1 if u.enemy else -1)*clampf((76-distance)*0.5,0,21)
		var team: Array = occupied[int(u.enemy)]
		var exit_x := _map(Vector2(C.GATE_X,C.LANE_Y[u.lane])).x
		if u.is_boss:
			p = _map(Vector2(u.x,u.y))
		elif u.to_lane < 0:
			var center := _map(Vector2(u.x,C.LANE_Y[u.lane]))
			var direction := 1 if u.enemy else -1
			var side := -1 if dy < 0 else 1
			p.x = maxf(p.x,exit_x)
			var danger_center := Vector2.ZERO
			var danger_radius := 0.0
			if not u.enemy:
				for warning in _fx.warnings.values():
					var origin := Vector2(warning.x,warning.y)
					if origin.distance_to(Vector2(u.x,u.y)) <= warning.radius:
						danger_center = origin
						danger_radius = warning.radius
			# Keep contact near its true location, even when a full rank is
			# occupied. A denser third file fits inside the monarch's radius.
			var best := p
			var score := INF
			var gate: bool = not u.enemy and p.x < exit_x+70
			for rank in (8 if gate else 12):
				var dx: int = RANK_OFFSETS[floori(rank/3.0)]
				var x := p.x+direction*dx
				var y := center.y+side*(33 if rank%3 == 0 else (-33 if rank%3 == 1 else 0))
				if gate:
					x = exit_x+floorf(rank/2.0)*57+(15 if rank%2 else 0)
					y = center.y+side*(32 if rank%2 == 0 else -32)
				var trial := p if rank == 0 and (not gate or dy != 0) else Vector2(clampf(x,exit_x,_width-49),y)
				if danger_radius > 0:
					var rel := _projection.affine_inverse()*trial-danger_center
					trial = _map(danger_center+rel.limit_length(danger_radius-4))
				var cost := trial.distance_to(p)*0.12
				for other in team:
					var q: Vector2 = other.display_pos
					var delta := (q-trial).abs()
					if delta.y > 90 or delta.x > 70:
						continue
					var heavy: bool = other.is_boss or other.kind in ["brute","enemy_brute"] or u.kind in ["brute","enemy_brute"]
					var gap := 68.0 if heavy else 54.0
					cost += maxf(0,gap-delta.x-delta.y*0.52)
					cost += maxf(0,30-delta.length())*3
				if cost < score:
					score = cost
					best = trial
				if cost <= 0:
					break
			p = best
		u.display_pos = p
		team.append(u)
	for u in units:
		u.feet = u.display_pos
		u.display_pos = _projection.affine_inverse()*u.feet
	units.sort_custom(func(a,b): return a.feet.y < b.feet.y)
	var bars := []
	for u in units:
		Actors.prepare(u,bars)


func consume_events(events: Array) -> void:
	# Events may refer to a plot built since the previous UI snapshot.
	var city: Dictionary = _state.get("city",{})
	if _battle != null and events.any(func(e): return e.type == "city_build"):
		city = _battle.ui_state().city
	_fx.consume(events,city)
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
	Ink.fill(canvas, points,tint)
	points.append(points[0])
	Ink.polyline(canvas, points,tint,0.8,true)


func _wash(c: Node2D, rect: Rect2, top: Color, bottom: Color) -> void:
	c.draw_polygon([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,
		Vector2(rect.position.x,rect.end.y)],[top,top,bottom,bottom])


func _gem(canvas: Node2D, p: Vector2, r: float, color: Color) -> void:
	Ink.fill(canvas, [p+Vector2.UP*r,p+Vector2.RIGHT*r*0.68,p+Vector2.DOWN*r,p+Vector2.LEFT*r*0.68],color)
	Ink.fill(canvas, [p+Vector2.UP*r,p,p+Vector2.LEFT*r*0.68],color.lightened(0.64))
	Ink.fill(canvas, [p+Vector2.DOWN*r,p,p+Vector2.RIGHT*r*0.68],color.darkened(0.43))


func _terrain() -> void:
	if _cam_x < 0:
		var wide := _width > 1440
		var span := 1200.0 if wide else 960.0
		var w := _width*0.75
		_ground.draw_texture_rect_region(DISTRICT,Rect2(-w,0,w,720),
			Rect2(1200-span,888 if wide else 8,span,720))
	# A retained CanvasItem still replays thousands of draw calls every frame on GLES.
	if is_equal_approx(_width, 1280.0) or is_equal_approx(_width, 1600.0):
		_ground.draw_texture(WIDE_ROAD if _width > 1440 else ROAD, Vector2.ZERO)
	else:
		Landscape.new().paint(_ground,_projection,_width)


func _paint() -> void:
	var c := _field
	var time := _fx.clock
	var left := -_field.position.x/_zoom
	var visible_area := Rect2(left,0,_width,720)
	var theme: String = _state.get("wave",{}).get("theme","")
	if theme in Landscape.AIR:
		Landscape.atmosphere(c,visible_area,theme,time)
	elif not _state.is_empty() and _state.wave.wave_type == "boss_hunt":
		var moon := Vector2(_width/2-384,124)
		_wash(c,Rect2(left,0,_width,263),Color("850d284d"),Color("cf173000"))
		_glow(c,moon,Vector2(340,260),Color("ff142998"))
		for i in 4:
			_glow(c,Vector2(left+_width*(i+0.5)/4+sin(time*0.22+i)*46,155),
				Vector2(640,96),Color("db29424d"))
	for i in 7:
		var mist := Vector2(left+_width*(i+0.5)/7+sin(time*0.27+i*6)*42,309+6*sin(time+i))
		_glow(c,mist,Vector2(392,69),Landscape.AIR[theme][1] if theme in Landscape.AIR else Color("76bfd363"))
	var fireflies := []
	for j in 22:
		var x := 122.0+fposmod(j*50.5+time*5,670)
		if x > 425 and x < 575:
			continue
		var p := _map(Vector2(x,344+fmod(j*13.6,29)))
		if p.x > visible_area.end.x+20:
			continue
		var flicker := 0.5+0.5*sin(time*1.7+j)
		Ink.line(c, p,p+Vector2(8+19*flicker,0),Color(0.69,1,0.99,0.43*flicker),1.5,true)
		if j%3 == 0:
			p.y -= 6+9*flicker
			fireflies.append([p,flicker])
			Ink.circle(c, p,1.3+flicker,Color("cbfff2"),true,-1,true)
	for fly in fireflies:
		_glow(c,fly[0],Vector2(32,41),Color(0.24,1,0.86,fly[1]*0.87))
	var torches := []
	for x in [443,556]:
		for y in [293,404]:
			var torch := _map(Vector2(x,y-26))
			if torch.x < visible_area.end.x+36:
				torches.append(torch)
	_flames(torches,19)
	for i in 54:
		var p := Vector2(left+fposmod(i*317.4+time*5,_width),340+sin(i*8.3+time*0.5)*30)
		Ink.circle(c, p,1.2,Color(0.56,0.93,1,0.43+sin(i+time)*0.25),true,-1,true)
	if _state.is_empty():
		return
	var queue := []
	if _cam_x < 0:
		queue = Citadel.paint(c,_projection,_state,_overlay,time,visible_area)
	_castle()
	if not queue.is_empty():
		Citadel.march(c,queue,time,visible_area)
	if visible_area.end.x >= _map(Vector2(C.CAMP_X,350)).x-180:
		_camp()
	for lane in 2:
		if visible_area.end.x >= _map(Vector2(C.BARRACKS_X,C.LANE_Y[lane])).x-110:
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
	if _cam_x < 0:
		units = units.filter(func(u): return u.feet.x < visible_area.end.x+130)
	_fx.ground(c,_projection,units,_state.tick)
	_actors.render_army(c,units,_state.tick,_moving,_fx)
	# Persistent frost is independent of transient hit FX, webs and poison.
	for u in units:
		if u.frost_until > _state.tick:
			_fx.frost_ring(c,u.feet,u.uid)
	_fx.draw(c,_map,visible_area)
	for lane in 2:
		var line: Dictionary = _state.lanes[lane]
		if line.command == Battle.HOLD:
			_flag_top(_map(Vector2(line.hold_x,C.LANE_Y[lane])),SEA)
	_hover()


func _flames(points: Array, size: float) -> void:
	# Bridge torches do not overlap. Draw all of their halos, then all of
	# their flames and finally the sparks, keeping texture changes constant.
	var waves := []
	for p: Vector2 in points:
		var wave := sin(_fx.clock*9+p.x)+0.45*sin(_fx.clock*17+p.y)
		waves.append(wave)
		_glow(_field,p-Vector2(0,size*0.55),Vector2.ONE*size*3.6,Color(1,0.41,0.07,0.65+wave*0.14))
	for i in points.size():
		var wave: float = waves[i]
		_field.draw_set_transform(points[i],wave*0.075)
		var h := size*(1.25+wave*0.14)
		_field.draw_texture_rect(EMBER,Rect2(-size*0.5,-h,size,h),false)
	_field.draw_set_transform(Vector2.ZERO)
	for p: Vector2 in points:
		for j in 6:
			var t := fposmod(_fx.clock*0.65+j/6.0,1)
			var a := p+Vector2(sin(j*9+t*6)*size*0.36,-size*(0.7+t*1.7))
			Ink.circle(_field, a,1.8*(1-t),Color(GOLD,1-t),true,-1,true)


func _meter(p: Vector2, width: float, progress: float, tint: Color) -> void:
	var c := _field
	var left := p-Vector2(width/2,0)
	Actors.capsule(c,left,width,16,INK)
	Actors.capsule(c,left,width,12,Color("776252"))
	Actors.capsule(c,left,width,10,Color("281e34"))
	if progress > 0:
		Actors.capsule(c,left,width*progress,9,tint.darkened(0.26))
		Actors.capsule(c,left-Vector2(0,1.7),width*progress,4,tint)
		Ink.line(c, left-Vector2(0,3),left+Vector2(width*progress,-3),tint.lightened(0.48),1,true)
	for i in range(1,5):
		var mark := left+Vector2(width*i/5,0)
		Ink.line(c, mark-Vector2(0,4),mark+Vector2(0,4),Color("07152690"),1)
	for side in [-1,1]:
		_gem(c,p+Vector2(side*(width/2+5),0),8,GOLD)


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
	Ink.line(c, Vector2(-186,-134),Vector2(-57,-134),Color("b58458"),2,true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(CITY,Rect2(center-Vector2(137,100),Vector2(274,202)),false)
	_glow(c,center-Vector2(0,38),Vector2(252,206),Color("ff792177"))
	_flames([center-Vector2(0,26)],54)
	_glow(c,center+Vector2(0,55),Vector2(130,128),Color("ff82268c"))
	_sally_port(_map(Vector2(C.GATE_X,C.LANE_Y[0]))+_fx.shake("gate"))
	_sally_port(_map(Vector2(C.GATE_X,C.LANE_Y[1]))+_fx.shake("gate")+Vector2(-7,17))
	if _overlay.get("show_world_bars",true):
		_meter(Vector2(p.x-65,129),130,float(_state.city.gate_hp)/C.GATE_HP,SEA)
	if _state.city.gate_hp > 0:
		for i in 2:
			var gate := _map(Vector2(C.GATE_X,C.LANE_Y[i]))
			Ink.arc(c, gate-Vector2(47,0),66,-0.83,0.83,32,Color("59fff032"),8,true)
			Ink.arc(c, gate-Vector2(47,0),66,-0.83,0.83,32,Color("85f5e7bc"),2,true)
			_gem(c,gate+Vector2(19,0),7,SEA)


func _sally_port(gate: Vector2) -> void:
	var c := _field
	c.draw_set_transform(gate-Vector2(65,0),0,Vector2(1.12,1.09))
	_poly(c,[-38,5,-29,-26,-29,-50,29,-50,29,-26,38,5],Color("11243a"))
	_poly(c,[-31,1,-25,-25,-25,-48,25,-48,25,-25,31,1],Color("39506a"))
	_poly(c,[-36,-43,-24,-51,0,-66,24,-51,36,-43,0,-39],Color("236373"))
	_poly(c,[0,-66,24,-51,36,-43,0,-39],Color("174456"))
	Ink.polyline(c, [Vector2(-30,-45),Vector2(0,-65),Vector2(30,-45)],Color("6dafb8"),1.5,true)
	Ink.polyline(c, [Vector2(-29,-48),Vector2(0,-44),Vector2(29,-48)],Color("122f43"),2,true)
	Ink.polyline(c, [Vector2(-36,-43),Vector2(0,-39),Vector2(36,-43)],GOLD,2,true)
	_gem(c,Vector2(0,-51),8,GOLD)
	c.draw_rect(Rect2(-17,-24,34,27),INK)
	Ink.circle(c, Vector2(0,-24),17,INK,true,-1,true)
	Ink.arc(c, Vector2(0,-24),17,PI,TAU,24,GOLD,2,true)
	for side in [-1,1]:
		Ink.line(c, Vector2(side*17,-24),Vector2(side*17,3),GOLD,2,true)
		for i in 3:
			Ink.line(c, Vector2(side*25,-27+i*9),Vector2(side*20,-27+i*9),Color("788a93"),2,true)
	_wash(c,Rect2(-15,-24,30,26),Color("e2703000"),Color("ffb947d0"))
	for x in range(-12,13,6):
		Ink.line(c, Vector2(x,-33),Vector2(x,-25+absf(x)*0.23),Color("91684a"),2,true)
	for side in [-1,1]:
		_gem(c,Vector2(side*22,-33),4,GOLD)
	for i in 3:
		c.draw_rect(Rect2(-19-i*3,2+3*i,38+i*6,3),Color("152437"))
		Ink.line(c, Vector2(-19-i*3,2+3*i),Vector2(19+i*3,2+3*i),GOLD,1,true)
	c.draw_set_transform(Vector2.ZERO)
	_glow(c,gate-Vector2(56,5),Vector2(144,65),Color("ff9a39a1"))
	_glow(c,gate+Vector2(4,3),Vector2(162,41),Color("ffd2726a"))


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
	Ink.polyline(c, [Vector2(-24,-101),Vector2(1,-87),Vector2(32,-107)],Color("ff8164"),2,true)
	for i in 2:
		_poly(c,[-10+i*14,-42,-10+i*14,-65,-7+i*14,-71,-4+i*14,-65,-5+i*14,-44],Color("ff543c"))
	_gem(c,Vector2(2,-82),6,GOLD)
	c.draw_set_transform(Vector2.ZERO)


func _fortress(p: Vector2, health: float) -> void:
	var c := _field
	var iron := Color("191927")
	var edge := Color("746879")
	var black := Color("090a16")
	_glow(c,p-Vector2(0,137),Vector2(345,340),Color("e009328c"))
	c.draw_set_transform(p)
	_poly(c,[-108,0,-88,-74,-75,-144,-49,-152,-44,-217,42,-217,
		64,-143,92,-140,106,0,0,12],black)
	# Recessed keep with glowing lancet windows.
	_poly(c,[-42,-200,42,-200,51,-109,-50,-109],Color("343042"))
	for i in range(-2,3):
		var x := i*15
		var y := -184+absi(i)*7
		_poly(c,[x-5,-128,x-5,y,x,y-10,x+5,y,x+5,-128],black)
		Ink.line(c,Vector2(x,y),Vector2(x,-139),Color("ff3035"),3,true)
	for i in range(-2,3):
		var x := i*20
		_poly(c,[x-8,-197,x-8,-218,x,-226,x+8,-218,x+8,-197],iron)
		Ink.line(c,Vector2(x-7,-216),Vector2(x,-224),edge,2,true)
	Ink.line(c,Vector2(-48,-199),Vector2(48,-199),edge,3,true)
	# Battered curtain wall, projecting flanking towers and iron merlons.
	for side in [-1,1]:
		c.draw_set_transform(p,0,Vector2(side,1))
		_poly(c,[0,-141,84,-128,95,-5,0,7],iron)
		for j in 8:
			var y := -123+j*15
			Ink.line(c,Vector2(3,y),Vector2(72,y+6),black,2)
			Ink.line(c,Vector2(24+j%2*12,y+3),Vector2(24+j%2*12,y+16),black,2)
		_poly(c,[44,-3,51,-154,44,-175,97,-175,90,-145,105,-10,72,1],black)
		_poly(c,[50,-6,56,-148,72,-143,72,-3],Color("413744"))
		_poly(c,[72,-3,72,-143,86,-148,97,-11],Color("262536"))
		for i in 3:
			var x := 46+i*19
			_poly(c,[x,-160,x,-186,x+12,-186,x+13,-160],Color("413c4b"))
			Ink.line(c,Vector2(x,-186),Vector2(x+12,-186),edge,3)
		for y in [-155,-91,-33]:
			var pts := PackedVector2Array([Vector2(49,y-3),Vector2(72,y+2),Vector2(94,y-3)])
			Ink.polyline(c,pts,black,10,true)
			Ink.polyline(c,pts,edge,2,true)
			for x in [57,70,85]:
				Ink.circle(c,Vector2(x,y+1),1.8,Color("caa48e"))
		for x in [63,80]:
			Ink.line(c,Vector2(x,-133),Vector2(x,-107),black,7,true)
			Ink.line(c,Vector2(x,-132),Vector2(x,-109),RED,2,true)
		_poly(c,[48,-63,88,-63,79,-48,60,-48],black)
		_poly(c,[52,-63,85,-63,79,-57,58,-57],Color("af6d56"))
		_poly(c,[54,-64,56,-85,64,-74,71,-103,75,-80,83,-85,81,-64],Color("db1232"))
		_poly(c,[59,-64,69,-86,72,-69,77,-75,77,-64],Color("ffac69"))
		Ink.polyline(c,[Vector2(46,-107),Vector2(26,-88),Vector2(30,-76),Vector2(15,-55)],black,4,true)
	c.draw_set_transform(p)
	_poly(c,[-41,-1,-39,-75,-27,-99,0,-122,27,-99,39,-75,41,-1],edge)
	_poly(c,[-37,0,-34,-72,-21,-96,0,-114,21,-96,34,-72,37,0],black)
	_poly(c,[-30,-4,-27,-69,0,-98,27,-69,30,-4],Color("80152b"))
	for i in range(-3,4):
		var x := i*9
		var top := -94+absf(x)
		_poly(c,[x-3,top,x+3,top,x+3,-17,x,-8,x-3,-17],black)
		Ink.line(c,Vector2(x-2,top+1),Vector2(x-2,-18),edge,1.4)
	for y in [-59,-26]:
		Ink.line(c,Vector2(-33,y),Vector2(33,y),black,8)
		Ink.line(c,Vector2(-33,y-2),Vector2(33,y-2),edge,1.5)
	_gem(c,Vector2(0,-111),20,RED)
	_gem(c,Vector2(0,-111),9,GOLD)
	c.draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		_glow(c,p+Vector2(side*69,-76),Vector2.ONE*(97+9*sin(_fx.clock*8+side)),Color("ff1d2ec0"))
	_damage(p,health,1.15)


func _camp() -> void:
	var c := _field
	var p := _map(Vector2(C.CAMP_X,350))+_fx.shake("camp")+Vector2(16,83)
	_glow(c,p,Vector2(330,93),Color("110e23"))
	var broken: bool = _state.camp_hp <= 0
	var protected_camp: bool = _state.wave.get("camp_invulnerable",false)
	if _overlay.get("show_world_bars",true) and not protected_camp:
		_meter(Vector2(p.x+3,121),142,float(_state.camp_hp)/_state.wave.camp_hp,RED)
	if not broken and _state.wave.wave_type == "timed_siege":
		_fortress(p,float(_state.camp_hp)/_state.wave.camp_hp)
		return
	if not broken:
		_glow(c,p-Vector2(0,124),Vector2(344,332),Color("ff142c90"))
		for side in [-1,1]:
			_spire(p+Vector2(53*side,-27),1.24,side)
		_spire(p,1.66,1)
	for side in [-1,1]:
		c.draw_set_transform(p,0,Vector2(side,1))
		_poly(c,[0,11,99,0,89,-39,76,-25,67,-58,56,-28,27,-67,0,-47],Color("17152a"))
		_poly(c,[0,5,91,-6,71,-14,53,-12,0,-28],Color("493049"))
		c.draw_set_transform(Vector2.ZERO)
		if not broken:
			_spire(p+Vector2(83*side,-2),0.83,side)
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
	_damage(p,float(_state.camp_hp)/_state.wave.camp_hp,1.0)
	var heart := p-Vector2(0,84+4*sin(_fx.clock*2))
	_glow(c,heart,Vector2(160,178),Color("ff282adb"))
	_gem(c,heart,38,Color("ff2038"))
	_gem(c,heart,19,Color("ffad52"))
	_gem(c,heart,11,Color("fff1ba"))
	for i in 18:
		var f := fposmod(i/18.0+_fx.clock*0.32,1)
		var a := p+Vector2(sin(i*13.5+f*3)*59,-35-193*f)
		Ink.line(c, a,a+Vector2(2,-6),Color(RED,1-f),2,true)
	if protected_camp:
		_barrier(p)


func _barrier(base: Vector2) -> void:
	var c := _field
	var time := _fx.clock
	var center := base-Vector2(3,80)
	var radius := Vector2(120,174)
	var cold := Color("86e5ff")
	var pulse := 0.6+0.14*cos(time*3)
	var last := center+Vector2(radius.x,0)
	# A shaded dome with a bright rim, built as a fan of untextured quads.
	for i in range(1,73):
		var v := Vector2.from_angle(i*TAU/72)
		var q := center+v*radius
		var shade := Color("8241e4",0.41+0.12*v.y)
		c.draw_primitive([center,last,q,center],[Color("2010446a"),shade,shade,Color("2010446a")],[])
		Ink.line(c,last,q,Color("9664ff",pulse),9,true)
		Ink.line(c,last,q,Color(cold,0.92),2.4,true)
		last = q
	for row in range(-3,4):
		for col in range(-3,4):
			var offset := Vector2(col*33,row*38+absf(col%2)*19)
			var d := (offset/radius).length()
			if d > 0.80:
				continue
			var alpha := 0.11+0.13*d+0.07*sin(time*2+row-col)
			Ink.arc(c,center+offset,22,0,TAU,7,Color(cold,alpha),1.3,true)
	var ring := base+Vector2(0,9)
	var width := Vector2(121,33)
	for i in 24:
		var angle := i*TAU/24+time*0.28
		var v := Vector2.from_angle(angle)
		var q := ring+v*width
		var end := ring+Vector2.from_angle(angle+TAU/24)*width
		Ink.line(c,q,end,Color("ba93ff"),2.2,true)
		Ink.polyline(c,[q+Vector2(-3,-8),q+Vector2(0,-16),q+Vector2(3,-8)],cold,1.6,true)
		Ink.line(c,q-Vector2(0,4),q-Vector2(0,10),Color.WHITE,1.6,true)
	# A padlock takes the place of the damageable camp's health meter.
	var lock := center-Vector2(0,170)
	Ink.circle(c,lock,22,INK)
	Ink.arc(c,lock,22,0,TAU,42,cold,2,true)
	Ink.arc(c,lock-Vector2(0,4),7,PI,TAU,18,cold,3,true)
	c.draw_primitive([lock+Vector2(-10,-4),lock+Vector2(10,-4),lock+Vector2(10,10),
		lock+Vector2(-10,10)],[cold],[])
	Ink.circle(c,lock+Vector2(0,2),2.4,INK)
	Ink.line(c,lock+Vector2(0,3),lock+Vector2(0,7),INK,2,true)


func _damage(p: Vector2, health: float, scale: float) -> void:
	# Persistent scars are derived from health; embers and smoke use visual time.
	for i in 3:
		if health > 0.80-0.27*i:
			continue
		var side := 1 if i%2 else -1
		var root := p+Vector2(side*(48-6*i),-79+14*i)*scale
		var fissure := PackedVector2Array([root])
		for offset: Vector2 in [Vector2(-6,12),Vector2(0,16),Vector2(-12,21),Vector2(-8,27),Vector2(-19,42)]:
			fissure.append(root+offset*Vector2(side,1)*scale)
		Ink.polyline(_field, fissure,Color("190e25"),6*scale,true)
		Ink.polyline(_field, fissure,Color("ff8a48"),2.6*scale,true)
		Ink.line(_field, fissure[3],fissure[3]+Vector2(-14*side,2)*scale,GOLD,1.4*scale,true)
		_glow(_field,root,Vector2.ONE*61*scale,Color("ff39089a"))
		var plumes := []
		for j in 7:
			var t := fposmod(_fx.clock*0.6+j/7.0+i*0.4,1)
			var smoke := root+Vector2(10*sin(i+t*7)+side*t*43,-117*t)*scale
			var size := (31+47*t)*scale
			var tint := Color("532e3c").lerp(Color("9ba0bd"),t)
			plumes.append([smoke,size,Color(tint,(1-t)*0.94)])
			Ink.circle(_field, smoke,size*0.22,Color(tint,(1-t)*0.4),true,-1,true)
			Ink.circle(_field, smoke+Vector2(9,7),1.4,Color(GOLD,1-t))
		for plume in plumes:
			_glow(_field,plume[0],Vector2.ONE*plume[1],plume[2])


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
	_glow(c,p,Vector2(187,73),Color("0b0d28"))
	if p.x+_field.position.x/_zoom > _width+59 and not locked:
		return
	for side in [-1,1]:
		c.draw_set_transform(p,0,Vector2(side,1))
		_poly(c,[0,9,54,3,41,-19,34,-12,23,-24,0,-15],Color("26152b"))
		_poly(c,[0,3,44,0,33,-8,20,-6,0,-13],Color("71414c"))
		c.draw_set_transform(Vector2.ZERO)
	if line.post_hp <= 0:
		return
	for side in [-1,1]:
		c.draw_texture_rect(TOWER,Rect2(p+Vector2(side*34-23,-71),Vector2(46,75)),false,Color(1.8,0.52,0.56))
		c.draw_set_transform(p,0,Vector2(side*1.12,1.05))
		_poly(c,[0,-1,34,-3,25,-46,0,-68],Color("1d1428"))
		_poly(c,[0,-13,25,-6,20,-37,0,-52],Color("833247"))
		_poly(c,[0,-25,35,-43,50,-71,43,-38,0,-12],Color("e1a580"))
		_poly(c,[0,-36,17,-50,5,-41,0,-58],Color("ff6045"))
		c.draw_set_transform(Vector2.ZERO)
	_gem(c,center,17,RED)
	_damage(p,float(line.post_hp)/C.POST_HP,0.52)
	_meter(p-Vector2(0,80),72,float(line.post_hp)/C.POST_HP,Color("ff9754"))
	c.draw_texture_rect(SHIELD,Rect2(p-Vector2(55,92),Vector2(22,24)),false)
	if due >= 0:
		var dial := p+Vector2(48,-80)
		Ink.circle(c, dial,15,INK,true,-1,true)
		Ink.arc(c, dial,13,0,TAU,32,Color("634453"),2,true)
		Ink.arc(c, dial,13,-PI/2,TAU*clampf(due*C.STEP/12.0,0.01,1)-PI/2,36,GOLD,2.5,true)
		_label(dial,str(ceili(due*C.STEP)),GOLD,15)
	if locked and due >= 0:
		for side in [-1,1]:
			for j in range(-4,5):
				var a := center+Vector2(j*11,side*j*6-9)
				c.draw_set_transform(a,side*0.5,Vector2(1,0.55 if j%2 else 0.85))
				Ink.arc(c, Vector2.ZERO,8,0,TAU,20,INK,6,true)
				Ink.arc(c, Vector2.ZERO,8,0,TAU,20,ICE if side > 0 else GOLD,2.6,true)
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
			var rim := _rim(C.DROP_MIN,C.DROP_MAX,y,edge)
			Ink.polyline(c, rim,Color(GOLD,0.19),5,true)
			Ink.polyline(c, rim,Color(GOLD,0.74),1.4,true)
			_gem(c,rim[0],6,GOLD)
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
			Ink.line(c, a,b,Color(GOLD,0.4),1.7,true)
			for i in 3:
				_arrow(b-Vector2(i*12,0),Vector2.RIGHT,Color(GOLD,0.85-i*0.2),7)


func _rim(a: float, b: float, y: float, edge: int) -> PackedVector2Array:
	var rim := PackedVector2Array()
	var count := ceili((b-a)/10.0)
	for i in count+1:
		var x := lerpf(a,b,float(i)/count)
		var h := 44+2.5*sin(x*0.033+y)+1.6*cos(x*0.086+edge)
		rim.append(_map(Vector2(x,y+edge*h)))
	return rim


func _zone(y: float, a: float, b: float, color: Color, mode: int) -> void:
	if b-a < 0.01:
		return
	var c := _field
	var span := _map(Vector2(b,y)).x-_map(Vector2(a,y)).x
	var mid := _map(Vector2((a+b)*0.5,y))
	_glow(c,mid,Vector2(span,121),Color(color,0.43))
	for edge in [-1,1]:
		var rim := _rim(a,b,y,edge)
		var axis: Vector2 = _projection.y*edge
		for i in range(1,rim.size()):
			var left := rim[i-1]
			var right := rim[i]
			var l := _map(Vector2(lerpf(a,b,float(i-1)/(rim.size()-1)),y))
			var r := _map(Vector2(lerpf(a,b,float(i)/(rim.size()-1)),y))
			var top := Color(color,0.51)
			var inner := Color(color,0.23)
			c.draw_primitive([left,right,r,l],[top,top,inner,inner],[])
			c.draw_primitive([left,right,right+axis*9,left+axis*9],
				[top,top,Color(color,0),Color(color,0)],[])
		Ink.polyline(c, rim,Color(color,0.35),6,true)
		Ink.polyline(c, rim,color.lightened(0.28),1.8,true)
		for i in range(2,rim.size()-1,5):
			var p := rim[i]
			_gem(c,p,4,color.lightened(0.62))
			_glow(c,p,Vector2(21,21),color)
	if mode >= 2:
		# Short tapered cuts, leaving the rim and the centre glyphs unobstructed.
		var step := 15.0 if mode == 3 else 24.0
		var x := a+step*0.5
		while x < b:
			var p := _map(Vector2(x,y))
			var half := minf(15,minf(x-a,b-x))
			var d := Vector2(half+4,-half*2.2)
			c.draw_polygon([p-d,p+Vector2(2,0),p+d,p-Vector2(2,0)],
				[Color(color,0.1),color,Color(color,0.1),color])
			x += step
	var marker := _map(Vector2(a,y))
	_glow(c,marker,Vector2(25,133),Color(color,0.86))
	Ink.line(c, marker-Vector2(-7,42),marker+Vector2(-7,42),color.lightened(0.52),1.7,true)
	for offset in [-31,0,31]:
		_gem(c,marker+Vector2(-0.17,1)*offset,6,color.lightened(0.58))
	if b-a >= 47:
		var label: String = ["即时","2s","4s","×"][mode]
		_label(_map(Vector2((a+b)*0.5,y+33)),label,color.lightened(0.48))


func _flag(x: float, y: float, tint: Color) -> void:
	var c := _field
	var p := _map(Vector2(x,y))
	c.draw_set_transform(p,0,Vector2(1,0.25))
	var arc := PackedVector2Array([Vector2.ZERO])
	for i in 33:
		arc.append(Vector2.from_angle(-PI/2+i*PI/32)*C.GUARD_RADIUS)
	Ink.fill(c, arc,Color(tint,0.15))
	Ink.arc(c, Vector2.ZERO,C.GUARD_RADIUS,-PI/2,PI/2,48,Color(tint,0.72),3,true)
	c.draw_set_transform(p)
	Ink.line(c, Vector2.ZERO,Vector2.UP*91,INK,6,true)
	Ink.line(c, Vector2.ZERO,Vector2.UP*91,GOLD,2.5,true)
	c.draw_set_transform(Vector2.ZERO)


func _flag_top(p: Vector2, tint: Color) -> void:
	var c := _field
	c.draw_set_transform(p-Vector2(0,22))
	Ink.line(c, Vector2.UP*64,Vector2.UP*95,GOLD,2.5,true)
	_gem(c,Vector2(0,-95),8,GOLD)
	var edge := 45+sin(_fx.clock*4)*4
	_poly(c,[0,-85,18,-88,edge,-80,35,-66,edge,-53,21,-59,0,-54],GOLD)
	_poly(c,[1,-83,18,-86,edge-4,-79,32,-66,edge-6,-57,21,-62,1,-57],Color("12555d"))
	_gem(c,Vector2(18,-72),10,tint)
	c.draw_set_transform(Vector2.ZERO)


func _arrow(tip: Vector2, dir: Vector2, tint: Color, r: float) -> void:
	var base := tip-dir*r
	var wing := dir.orthogonal()*r*0.74
	Ink.polyline(_field, [base-wing,tip,base+wing],tint,3,true)


func _dashes(a: Vector2, b: Vector2, tint: Color) -> void:
	var dir := a.direction_to(b)
	var length := a.distance_to(b)
	var s := fposmod(_fx.clock*37,17)
	while s < length:
		Ink.line(_field, a+dir*s,a+dir*minf(s+10,length),INK,5,true)
		Ink.line(_field, a+dir*s,a+dir*minf(s+10,length),tint,3,true)
		s += 17
	_arrow(b,dir,tint,12)


func _transfer(lane: int, count: int, preview: bool) -> void:
	var x := 478 if lane == 0 else 522
	var a := _map(Vector2(x,C.LANE_Y[1-lane]))
	var b := _map(Vector2(x,C.LANE_Y[lane]))
	_dashes(a,b,GOLD if preview else SEA)
	var p := a.lerp(b,0.5)+Vector2(-93 if lane == 0 else 93,0)
	Ink.circle(_field, p,19,INK,true,-1,true)
	Ink.circle(_field, p,19,GOLD if preview else SEA,false,2,true)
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
	Ink.arc(c, Vector2.ZERO,44,0,TAU,64,tint,2,true)
	Ink.arc(c, Vector2.ZERO,31,0,TAU,64,tint,1.3,true)
	for i in 12:
		var angle := i*TAU/12+_fx.clock
		var dir := Vector2.from_angle(angle)
		Ink.line(c, dir*37,dir.rotated(0.45)*37,tint,2,true)
		Ink.line(c, dir*31,dir.rotated(PI/3)*31,tint,1,true)
		_gem(c,dir*45,5,tint)
	if progress >= 0.999:
		Ink.circle(c, Vector2.ZERO,23,Color(tint,0.63),true,-1,true)
	elif progress > 0:
		var points := PackedVector2Array([Vector2.ZERO])
		for i in 49:
			points.append(Vector2.from_angle(-PI/2+i*TAU*progress/48)*23)
		Ink.fill(c, points,Color(tint,0.63))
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
			caption = "%d灵 · %.1fs" % [preview.cost, preview.channel_ticks*C.STEP]
			if not _overlay.get("hide_text",false):
				_gem(_field,p-Vector2(56,45),7,SEA)
		_label(p-Vector2(0,45),caption,SEA if preview.ok else RED)
	elif _overlay.get("hold_flag_mode",false):
		var ok: bool = pos.x >= C.DROP_MIN and pos.x <= _state.lanes[lane].control_x
		_flag(pos.x,y,SEA if ok else RED)
		_flag_top(_map(Vector2(pos.x,y)),SEA if ok else RED)
