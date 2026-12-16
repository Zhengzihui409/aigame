extends RefCounted
## Coordinates refer to the open cobbled areas of the courtyard, in the
## same world frame as marching troops. The hearth is not a production timer.
const C = preload("res://army/data/config.gd")
const Actors = preload("res://army/view/army_actors.gd")
const ArmyTheme = preload("res://army/view/army_theme.gd")
const Ink = preload("res://army/view/army_ink.gd")
const FLAME = preload("res://art/ember.svg")
const KINDS := ["hall","workshop","barrack","mine","altar","morgue","furnace"]
const FIXED := {"hall":Vector2(-540,251),"workshop":Vector2(-656,438),
	"barrack_0":Vector2(-243,253),"barrack_1":Vector2(-195,439)}
const PLOTS := [Vector2(-391,250),Vector2(-505,438),Vector2(-349,437)]
const GOLD := Color("ffda91")
const ICE := Color("a1e0eb")
const NIGHT := Color("0f192b")
const PATHS := [[Vector2(-621,343),Vector2(-92,350)],
	[Vector2(-517,498),Vector2(-122,491)],[Vector2(-410,325),Vector2(-291,490)]]
var residents := []
var work_site := Vector2.INF
var work_left := 0.0
var alert_left := 0.0
var threatened := false


func _init() -> void:
	for i in PATHS.size():
		var path: Array = PATHS[i]
		residents.append({"kind":"cart_skeleton" if i == 1 else "ghost",
			"p":path[0].lerp(path[1],[0.28,0.66,0.53][i]),"out":i != 1,"mood":"idle","clock":i*0.76})


func busy(point: Vector2) -> void:
	if point.is_finite():
		work_site = point
		work_left = 3.2


func update(delta: float, danger: bool) -> void:
	if danger and not threatened:
		alert_left = 2.7
	threatened = danger
	alert_left = maxf(0,alert_left-delta)
	work_left = maxf(0,work_left-delta)
	for i in residents.size():
		var actor: Dictionary = residents[i]
		actor.clock += delta
		if alert_left > 0:
			actor.mood = "alert"
			actor.out = true
			continue
		var target: Vector2 = PATHS[i][int(actor.out)]
		actor.mood = "idle"
		var speed := 30.0+i*3
		if work_left > 0:
			actor.mood = "busy"
			target = work_site+Vector2((i-1)*40,25+i*19)
			speed = 117
			actor.out = target.x >= actor.p.x
		actor.p = actor.p.move_toward(target,speed*delta)
		if actor.p == target and work_left == 0:
			actor.out = not actor.out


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
		"hall": return Rect2(-88,-170,176,184)
		"workshop": return Rect2(-83,-125,166,142)
		"": return Rect2(-74,-67,148,88)
		_: return Rect2(-73,-127,146,147)


static func facade(c: CanvasItem, p: Vector2, kind: String, level: int) -> void:
	var id := kind if kind != "" else "empty"
	var aspect: float = ArmyTheme.CELLS.buildings_wc[id][0].size.aspect()
	var h := {"hall":170.0,"workshop":126.0,"barrack":125.0,"empty":83.0}.get(id,123.0) as float
	h *= 0.94+level*0.045
	var w := h*aspect
	ArmyTheme.draw_building_wc(c,id,Rect2(p-Vector2(w*0.5,h),Vector2(w,h)))


static func draw_building_icon(canvas: CanvasItem, kind: String, level: int, rect: Rect2) -> void:
	if kind in KINDS and rect.has_area():
		ArmyTheme.draw_building_wc(canvas,kind,rect.grow(-minf(rect.size.x,rect.size.y)*(3-level)*0.022))


static func _ring(c: Node2D, p: Vector2, radius: float, tint: Color, spin: float) -> void:
	c.draw_set_transform(p,0,Vector2(1,0.32))
	for i in 4:
		var a := spin+i*PI/2
		Ink.arc(c,Vector2.ZERO,radius,a+0.12,a+1.45,17,tint,2.4,true)
		var d := Vector2.from_angle(a)
		Ink.line(c,d*(radius-5),d*(radius+5),tint,3,true)
	c.draw_set_transform(Vector2.ZERO)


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
	var tint := GOLD if b.lane == 1 else ICE
	var point := p+Vector2(51,-33)
	var next: Dictionary = b.get("pending_card",{})
	for card in [b.card,next]:
		if card.is_empty():
			continue
		var r := 22.0 if card == b.card else 15.0
		Ink.circle(c,point,r,NIGHT)
		Ink.arc(c,point,r,-PI/2,TAU-PI/2,32,Color(tint,0.55),1.25,true)
		if card == b.card and b.get("progress",0) > 0:
			Ink.arc(c,point,r,-PI/2,TAU*b.progress-PI/2,32,tint,3,true)
		Actors.draw_portrait(c,card.kind,card.get("organs",[]),Rect2(point-Vector2.ONE*(r-3),Vector2.ONE*(r-3)*2))
		point += Vector2(5,-39)


static func _rally(queue: Array, b: Dictionary, p: Vector2, xf: Transform2D) -> void:
	var exit := xf*Vector2(0,383)
	var start := p+Vector2(31,4)
	for i in mini(3,b.card.batch):
		var length: float = (b.progress-0.62)/0.38*start.distance_to(exit)-i*34
		if length >= 0:
			queue.append([b.card,start.move_toward(exit,length),length])


static func march(c: Node2D, queue: Array, time: float, visible: Rect2) -> void:
	for entry in queue:
		var q: Vector2 = entry[1]
		if not visible.grow(40).has_point(q):
			continue
		var card: Dictionary = entry[0]
		Ink.line(c,q-Vector2(10,0),q+Vector2(10,0),Color(NIGHT,0.54),5,true)
		Actors.draw_live_preview(c,card.kind,card.organs,Rect2(q-Vector2(26,41),Vector2(52,45)),time+entry[2]*0.01)


static func _growth(c: Node2D, p: Vector2, level: int, kind: String, time: float) -> void:
	var tall := kind == "hall"
	var heat := kind in ["furnace","workshop","mine"]
	var lamp := p+Vector2(-19,-35)
	c.draw_texture_rect(Actors.HALO,Rect2(lamp-Vector2(34,37),Vector2(68,74)),false,
		Color("ffaf51",0.2+level*0.09+0.08*sin(time*7+p.x)))
	if level >= 2:
		var flag := p+Vector2(-38,-142 if tall else -99)
		Ink.line(c,flag+Vector2(0,32),flag,NIGHT,3,true)
		var tip := flag+Vector2(-23,sin(time*4+p.x)*4)
		Ink.fill(c,[flag,tip,tip+Vector2(6,7),tip+Vector2(2,16),flag+Vector2(0,12)],Color("415777"))
		Ink.line(c,flag,tip,GOLD,1.5,true)
	if heat or level == 3:
		for i in 5:
			var t := fposmod(time*0.38+i*0.2+p.y,1)
			var q := p+Vector2(24+sin(t*5+p.x)*8+25*t,(-135 if tall else -96)-t*56)
			var size := Vector2(33,51)*(0.7+t)
			c.draw_texture_rect(Actors.HALO,Rect2(q-size*0.5,size),false,Color("babbbd",0.24*(1-t)))
	if level == 3:
		_ring(c,p-Vector2(0,6),64,Color(GOLD,0.44),time*0.07)
	_rank(c,p+Vector2(0,6),level)


static func _scaffold(c: Node2D, p: Vector2, progress: float, time: float) -> void:
	var fade := 1-smoothstep(0.72,1.0,progress)
	for side in [-1,1]:
		var q := p+Vector2(48*side,0)
		for beam in [Vector2(0,-95),Vector2(-92*side,-77),Vector2(-96*side,0)]:
			var a := q-Vector2(0,73 if beam.y == 0 else 0)
			Ink.line(c,a,a+beam,Color("3a2e2a",fade),6,true)
			Ink.line(c,a,a+beam,Color("b89972",fade),2,true)
	for i in 9:
		var t := fposmod(i*0.32+time,1)
		var q := p+Vector2(49*sin(i*2.4),-44*t)
		c.draw_texture_rect(Actors.HALO,Rect2(q-Vector2.ONE*22,Vector2.ONE*44),false,
			Color("e5c195",0.53*fade*(1-t)))
	Ink.arc(c,p-Vector2(0,42),25,-PI/2,TAU*progress-PI/2,38,Color(GOLD,fade),2.5,true)


func paint(c: Node2D, xf: Transform2D, state: Dictionary, overlay: Dictionary,
		time: float, visible: Rect2) -> Array:
	var city: Dictionary = state.city
	var marches := []
	var count: int = city.get("morgue",[]).size()
	var sites := slots(city)
	sites.sort_custom(func(a,b): return anchor(key_of(a),city).y < anchor(key_of(b),city).y)
	for place in sites:
		var key := key_of(place)
		var kind: String = place.get("kind","")
		var spot := anchor(key,city)
		var p := xf*spot
		var building: Dictionary = city.buildings.get(key,{})
		var level: int = building.get("level",1)
		var occupied := mini(count,building.get("capacity",0))
		count -= occupied
		if not visible.intersects(Rect2(p-Vector2(108,196),Vector2(216,242))):
			continue
		c.draw_texture_rect(Actors.SHADOW,Rect2(p-Vector2(87,36),Vector2(174,52)),false,Color(0.34,0.33,0.4,0.44))
		facade(c,p,kind,level)
		if kind != "":
			_growth(c,p,level,kind,time)
		if place.get("slot",-1) >= 0:
			var b: Dictionary = city.barracks[place.slot]
			if not b.get("card",{}).is_empty():
				_portraits(c,p,b)
				if state.window_open and b.progress >= 0.62 and b.next_tick > 0 and b.next_tick < state.wave.time_limit_ticks:
					_rally(marches,b,p,xf)
		if kind == "morgue":
			for i in building.capacity:
				var q := p+Vector2(-18+18*i,-17)
				Ink.line(c,q,q+Vector2(0,-11),NIGHT,9,true)
				if i < occupied:
					_fire(c,q,15,time+i)
		if kind in ["furnace","altar"]:
			_fire(c,p-Vector2(0,27),15+level*3,time)
		if (place.type == "plot" and place.plot == overlay.get("selected_city_plot",-1)) or key == overlay.get("selected_city_id",""):
			_ring(c,p,79,ICE,time*0.23)
		if work_left > 2 and work_site == spot and kind != "workshop":
			_scaffold(c,p,(3.2-work_left)/1.2,time)
		elif building.has("build_progress") and building.build_progress < 1:
			_scaffold(c,p,building.build_progress,time)
	for resident in residents:
		var p := xf*Vector2(resident.p)
		var ghost: bool = resident.kind == "ghost"
		var alert: bool = resident.mood == "alert"
		var t: float = resident.clock
		var size := Vector2(51,51) if ghost else Vector2(51,68)
		if alert:
			size.y *= 0.84
		c.draw_texture_rect(Actors.SHADOW,Rect2(p-Vector2(23,6),Vector2(46,13)),false)
		p.y -= 8+sin(t*3)*4 if ghost else absf(sin(t*7))*2
		var lamp := p+Vector2(15 if resident.out else -15,-31 if alert else -20)
		c.draw_texture_rect(Actors.HALO,Rect2(lamp-Vector2(37,37),Vector2(74,74)),false,
			Color("ffd384",0.83 if alert else 0.53))
		ArmyTheme.draw_resident_wc(c,resident.kind,Rect2(p-size*Vector2(0.5,1),size),not resident.out)
	return marches
