extends RefCounted
## Everything is in the same projected space as the battlefield. No input,
## production timers, or references into the simulation live in this layer.
const C = preload("res://army/data/config.gd")
const Actors = preload("res://army/view/army_actors.gd")
const Ink = preload("res://army/view/army_ink.gd")
const SHEET = preload("res://army/art/buildings.png")
const FLAME = preload("res://art/ember.svg")
const KINDS := ["hall","workshop","barrack","mine","altar","morgue","furnace"]
const FIXED := {"hall":Vector2(-565,225),"workshop":Vector2(-550,445),
	"barrack_0":Vector2(-185,240),"barrack_1":Vector2(-185,455)}
const PLOTS := [Vector2(-385,195),Vector2(-370,345),Vector2(-385,495)]
const CELL := Vector2(224,200)
const PIVOT := Vector2(112,161)
const GOLD := Color("ffda83")
const ICE := Color("83efff")
const NIGHT := Color("071321")


static func anchor(key: String, city: Dictionary) -> Vector2:
	if key in FIXED:
		return FIXED[key]
	for i in city.plots.size():
		if key == "plot_%d" % i or (key != "" and city.plots[i] == key):
			return PLOTS[i]
	return Vector2.INF


static func slots(city: Dictionary) -> Array:
	var places := []
	for id in FIXED:
		if id in city.buildings:
			places.append(_building(city,id))
	for i in city.plots.size():
		var id: String = city.plots[i]
		if id.is_empty():
			places.append({"type":"plot","plot":i})
		elif id in city.buildings:
			places.append(_building(city,id))
	return places


static func _building(city: Dictionary, id: String) -> Dictionary:
	var b: Dictionary = city.buildings[id]
	var slot := -1
	if b.kind == "barrack":
		for i in city.barracks.size():
			if city.barracks[i].instance_id == id:
				slot = i
				break
	return {"type":"building","id":id,"kind":b.kind,"plot":b.plot_index,"slot":slot}


static func key_of(place: Dictionary) -> String:
	return place.get("id","plot_%d" % place.plot)


static func footprint(kind: String) -> Rect2:
	match kind:
		"hall": return Rect2(-82,-111,164,174)
		"workshop": return Rect2(-77,-76,154,134)
		"furnace": return Rect2(-76,-92,152,148)
		"": return Rect2(-69,-39,138,78)
		_: return Rect2(-76,-80,152,148)


static func _src(index: int) -> Vector2:
	return Vector2(index%4,floori(index/4.0))*CELL


static func _facade_region(kind: String, level: int) -> Rect2:
	var index := 18
	if kind in KINDS:
		# Tiles 18 and 19 are reserved for the plot and animated props.
		index = (20 if kind == "furnace" else KINDS.find(kind)*3)+clampi(level,1,3)-1
	return Rect2(_src(index)*3,CELL*3)


static func facade(c: CanvasItem, p: Vector2, kind: String, level: int) -> void:
	c.draw_texture_rect_region(SHEET,Rect2(p-PIVOT,CELL),_facade_region(kind,level))


static func draw_building_icon(canvas: CanvasItem, kind: String, level: int, rect: Rect2) -> void:
	if kind not in KINDS or not rect.has_area():
		return
	var scale := minf(rect.size.x/CELL.x,rect.size.y/CELL.y)
	canvas.draw_texture_rect_region(SHEET,Rect2(rect.get_center()-CELL*scale/2,CELL*scale),
		_facade_region(kind,level))


static func _piece(c: CanvasItem, center: Vector2, box: Rect2) -> void:
	var src := _src(19)+PIVOT+box.position
	c.draw_texture_rect_region(SHEET,Rect2(center-box.size/2,box.size),Rect2(src*3,box.size*3))


static func _ring(c: Node2D, p: Vector2, radius: float, tint: Color, spin: float) -> void:
	c.draw_set_transform(p,0,Vector2(1,0.32))
	for i in 4:
		var a := spin+i*PI/2
		Ink.arc(c,Vector2.ZERO,radius,a+0.12,a+1.45,17,tint,2.4,true)
		var d := Vector2.from_angle(a)
		Ink.line(c,d*(radius-5),d*(radius+5),tint,3,true)
	c.draw_set_transform(Vector2.ZERO)


static func _selection(c: Node2D, p: Vector2, kind: String, time: float) -> void:
	var box := Rect2(p+footprint(kind).position,footprint(kind).size)
	var tint := Color(GOLD,0.85+0.14*sin(time*4))
	for sx in [-1,1]:
		for sy in [-1,1]:
			var a := box.get_center()+box.size*0.5*Vector2(sx,sy)
			var path := [a-Vector2(18*sx,0),a-Vector2(6*sx,0),a-Vector2(0,6*sy),a-Vector2(0,18*sy)]
			Ink.polyline(c,path,NIGHT,5,true)
			Ink.polyline(c,path,tint,2,true)
			Ink.circle(c,a,2.5,tint)
	_ring(c,p+Vector2(0,26),74,tint,time*0.32)


static func _rank(c: Node2D, p: Vector2, level: int) -> void:
	for i in level:
		var v := p+Vector2((i-(level-1)*0.5)*11,0)
		var pts := [v+Vector2(-4,0),v+Vector2(0,-5),v+Vector2(4,0),v+Vector2(0,5)]
		Ink.fill(c,pts,GOLD)
		Ink.polyline(c,pts+[pts[0]],NIGHT,1.6,true)


static func _fire(c: Node2D, base: Vector2, h: float, time: float) -> void:
	var height := h*(1+0.09*sin(time*9)+0.06*sin(time*14))
	c.draw_texture_rect(FLAME,Rect2(base-Vector2(h*0.37,height),Vector2(h*0.74,height)),false)


static func _portraits(c: Node2D, p: Vector2, b: Dictionary) -> void:
	var down: bool = b.lane == 1
	var tint := GOLD if down else ICE
	var next: Dictionary = b.pending_card
	if not next.is_empty():
		var q := p+Vector2(55,-81)
		Ink.circle(c,q,21,NIGHT)
		Ink.arc(c,q,20,-0.6,4.9,40,GOLD,2,true)
		Ink.polyline(c,[q+Vector2(-1,-24),q+Vector2(6,-20),q+Vector2(0,-15)],GOLD,2,true)
		Actors.draw_portrait(c,next.kind,next.organs,Rect2(q-Vector2(19,19),Vector2(38,38)))
	Actors.draw_portrait(c,b.card.kind,b.card.organs,Rect2(p+Vector2(-41,-47),Vector2(82,66)))
	var bar := p+Vector2(-43,21)
	Actors.capsule(c,bar,86,9,NIGHT)
	Actors.capsule(c,bar,86,4,tint.darkened(0.68))
	if b.progress > 0:
		Actors.capsule(c,bar,86*b.progress,4,tint)
		Ink.circle(c,bar+Vector2(86*b.progress,0),2.7,Color.WHITE)


static func _rally(queue: Array, b: Dictionary, p: Vector2, xf: Transform2D, plot: int) -> void:
	# Follow the cross street when reassigned. The moving figures disappear into
	# the rear of the gate and never join the list of simulation entities.
	var y: float = C.LANE_Y[b.lane]
	var cross := xf*Vector2(-102,y)
	var exit: Vector2 = xf*Vector2(C.GATE_X,y)-Vector2(66,0)+Vector2(-7,17)*b.lane
	var corner := Vector2(cross.x,p.y)
	var path := PackedVector2Array([p,corner,cross,exit])
	if absf(y-p.y) < 65:
		path = PackedVector2Array([p,exit])
	if plot >= 0:
		# Free plots feed the central avenue, clear of both fixed barracks.
		path = PackedVector2Array([p,Vector2((xf*Vector2(-288,350)).x,p.y),xf*Vector2(-288,350),
			xf*Vector2(-102,350),cross,exit])
	var total := 0.0
	for i in range(1,path.size()):
		total += path[i-1].distance_to(path[i])
	for j in mini(2,b.card.batch):
		var left: float = total*(b.progress-0.65)/0.35-j*40
		if left < 0:
			continue
		for i in range(1,path.size()):
			var a := path[i-1]
			var d := a.distance_to(path[i])
			if left <= d:
				var q := a.move_toward(path[i],left)
				queue.append([b.card,q,j])
				break
			left -= d


static func march(c: Node2D, queue: Array, time: float, visible: Rect2) -> void:
	# Render above the wall up to the lit thresholds. Group shadows, walk
	# cycle frames and grafts so a five-barrack march uses three batches.
	var poses := []
	for item in queue:
		var q: Vector2 = item[1]
		if q.x < visible.position.x-42:
			continue
		var card: Dictionary = item[0]
		var phase: float = time*10+item[2]
		var scale := 39.0/maxf(100,Actors._bounds(card.kind).size.x)
		scale *= smoothstep(0,66,-visible.position.x)
		var xf := Transform2D(0,Vector2.ONE*scale,0,q-Vector2(0,absf(sin(phase))*2))
		poses.append([card.kind,xf,roundi(4+sin(phase)*4),Actors._mounts(card.kind,card.organs)])
		Ink.line(c,q-Vector2(10,0),q+Vector2(10,0),Color(NIGHT,0.68*smoothstep(0,66,-visible.position.x)),5,true)
	for pose in poses:
		Actors._pose(c,pose[0],pose[1],pose[2],0)
	for pose in poses:
		Actors._grafts(c,pose[3],pose[1],time*10)


static func paint(c: Node2D, xf: Transform2D, state: Dictionary, overlay: Dictionary,
		time: float, visible: Rect2) -> Array:
	var city: Dictionary = state.city
	var count := mini(city.morgue.size(),city.morgue_capacity)
	var marches := []
	var details := []
	var flames := []
	var animated := []
	var ranks := []
	for place in slots(city):
		var key := key_of(place)
		var kind: String = place.get("kind","")
		var center := xf*anchor(key,city)
		var p := center+Vector2(0,11 if kind == "" else (44 if kind == "hall" else 32))
		var building: Dictionary = city.buildings.get(key,{})
		var level: int = building.get("level",1)
		var barrack: Dictionary = {}
		if place.get("slot",-1) >= 0:
			barrack = city.barracks[place.slot]
			if not barrack.card.is_empty() and barrack.progress >= 0.65 and state.window_open \
					and barrack.next_tick > 0 and barrack.next_tick < state.wave.time_limit_ticks:
				_rally(marches,barrack,p+Vector2(40,0),xf,place.plot)
		var occupied := mini(count,building.get("capacity",0))
		count -= occupied
		if not visible.intersects(Rect2(p-PIVOT,CELL)):
			continue
		facade(c,p,kind,level)
		match kind:
			"hall":
				flames.append([p+Vector2(0,-13),28+level*7,time])
			"barrack":
				if not barrack.is_empty():
					_piece(c,p+Vector2(-53,-77),Rect2(44 if barrack.lane == 1 else -86,-114,42,66))
					if not barrack.card.is_empty():
						animated.append([kind,p,barrack])
						for side in [-1,1]:
							flames.append([p+Vector2(41*side,-22),18,time+side])
			"mine":
				_piece(c,p+Vector2(40*sin(time*1.65),-3),Rect2(-27,-32,54,39))
			"furnace":
				animated.append([kind,p,level])
			"altar":
				_piece(c,p+Vector2(0,-64+4*sin(time*2)),Rect2(-35,-106,70,70))
				animated.append([kind,p])
			"morgue":
				for i in building.capacity:
					var x: float = (i-(building.capacity-1)*0.5)*25
					_piece(c,p+Vector2(x,-5),Rect2(44 if i < occupied else -86,-41,42,48))
			_:
				animated.append([kind,p])
		if kind != "":
			ranks.append([p+Vector2(0,34 if kind == "barrack" else 19),level])
		if (place.type == "plot" and place.plot == overlay.get("selected_city_plot",-1)) \
				or key == overlay.get("selected_city_id",""):
			details.append([center,kind])
	for fire in flames:
		_fire(c,fire[0],fire[1],fire[2])
	for item in animated:
		var p: Vector2 = item[1]
		match item[0]:
			"barrack":
				_portraits(c,p,item[2])
			"workshop":
				for i in 3:
					var q := p+Vector2(0,-63)+Vector2.from_angle(time+i*TAU/3)*27
					Ink.circle(c,q,2.1,Color.WHITE)
			"furnace":
				var lv: int = item[2]
				var pulse := sin(time*5+lv)
				for side in [-1,1]:
					var center := p+Vector2(side*9,-28+3*pulse)
					var tint := ICE if side < 0 else Color("ff9c32")
					c.draw_texture_rect(Actors.HALO,Rect2(center-Vector2(22,33),Vector2(44,66)),
						false,Color(tint,0.39+0.19*sin(time*7+side)))
				for j in 5*lv:
					var x := (j%lv-(lv-1)*0.5)*30
					var t := fposmod(time*0.62+j*0.37,1)
					var spark := p+Vector2(x+5*sin(j+5*t),-87-10*lv-33*t)
					var tint := ICE if (j%lv)%2 == 0 else GOLD
					Ink.line(c,spark,spark+Vector2(1,5),Color(tint,1-t),2,true)
			"altar":
				_ring(c,p+Vector2(0,-25),39+5*sin(time*2),Color(ICE,0.78),time*0.52)
			"":
				c.draw_texture_rect(Actors.HALO,Rect2(p-Vector2(35,43),Vector2(70,64)),false,
					Color(ICE,0.28+sin(time*2)*0.14))
	for rank in ranks:
		_rank(c,rank[0],rank[1])
	for selected in details:
		_selection(c,selected[0],selected[1],time)
	return marches
