extends Node2D
## Static ground and masonry share the same projected origin at the gate.
## Local coordinates and atlas regions match tools/pack_v15_rampart.py.
const WALK := preload("res://army/art/rampart/western_curtain.png")
const APRON := preload("res://army/art/rampart/wall_apron.webp")
const STREET := preload("res://army/art/rampart/courtyard_street.webp")
const WATER := preload("res://army/art/rampart/quay_stream.webp")
const PROPS := preload("res://army/art/rampart/rampart_props_wc.png")
const PINES := [Rect2(8,8,292,318),Rect2(316,8,214,318)]
const WELL := Rect2(546,156,212,126)
const C = preload("res://army/data/config.gd")
const HALO := preload("res://art/halo.svg")
const ICE := Color("a4e6fa")
# Local pixels from the wall plane at ground level to the spear contact.
const IMPACT_OFFSET := Vector2(-16,-36)
var xf: Transform2D
var layout: Dictionary
var hits := {}
var _hit_levels := {}
var crossings := {}
var repaired := -10.
var bases := []
var north_pines := Node2D.new()
var south_brook := Node2D.new()


func _init() -> void:
	north_pines.draw.connect(_draw_pines)
	south_brook.draw.connect(_draw_brook)
	visibility_changed.connect(_sync_entrances)


func _sync_entrances() -> void:
	north_pines.visible = visible
	south_brook.visible = visible


func configure(field: Dictionary, projection: Transform2D) -> void:
	layout = field
	xf = projection
	bases.clear()
	for home in field.home_obstacles:
		bases.append((xf*home).grow_individual(0,88,0,4))
	_sync_entrances()
	north_pines.queue_redraw()
	south_brook.queue_redraw()
	queue_redraw()


func _draw_brook() -> void:
	if layout.is_empty():
		return
	for exit in layout.exits:
		if exit.y > layout.gate.y+100:
			_brook(xf*Vector2(exit))


func _brook(p: Vector2) -> void:
	# Continuous piece of the valley stream bending out of the field.
	var river := preload("res://army/art/v11/battle_valley.webp")
	var size := river.get_size()
	for j in 23:
		var from := p+Vector2(29+j*21,87+19*sin(j*.39))
		var to := p+Vector2(29+(j+1)*21,87+19*sin((j+1)*.39))
		var u := 262.+j*20.
		var edge := Color(Color.WHITE,smoothstep(0,3,j)*(1.-smoothstep(16,23,j)))
		var right := Color(Color.WHITE,smoothstep(0,3,j+1)*(1.-smoothstep(16,23,j+1)))
		for strip in 3:
			var y := [-70.,-31.,28.,67.]
			var v := [494.,520.,569.,600.]
			var a := Vector2(0,y[strip])
			var b := Vector2(0,y[strip+1])
			var top := float(strip>0)
			var bottom := float(strip<2)
			south_brook.draw_primitive([from+a,to+a,to+b,from+b],
				[Color(edge,edge.a*top),Color(right,right.a*top),Color(right,right.a*bottom),Color(edge,edge.a*bottom)],
				[Vector2(u,v[strip])/size,Vector2(u+20,v[strip])/size,Vector2(u+20,v[strip+1])/size,
				Vector2(u,v[strip+1])/size],river)


func _draw() -> void:
	if layout.is_empty():
		return
	var gate := xf*Vector2(layout.gate)
	draw_texture_rect(WATER,Rect2(gate+Vector2(-1024,598),Vector2(2048,438)),false)
	# Same world coordinates as the two east-west streets on the floor.
	# The mirrored lane reverses the paving pattern without a second asset.
	var length := xf.x.x*687
	draw_texture_rect(STREET,Rect2(xf*Vector2(-733,557)-Vector2(0,85),Vector2(length,170)),false)
	draw_texture_rect(STREET,Rect2(xf*Vector2(-733,759)-Vector2(0,85),Vector2(-length,170)),false)
	draw_texture_rect(APRON,Rect2(gate+Vector2(-320,-950),Vector2(576,1860)),false)
	# A small roadside well north-east of the first barrack. Retained
	# ground paint has no collision or input node, even when zoomed in.
	var yard := xf*Vector2(-151,397)
	draw_texture_rect_region(PROPS,Rect2(yard-Vector2(63,65),Vector2(126,75)),WELL,Color("e6e8f1"))


func face(c:Node2D, view:Rect2) -> void:
	var bounds := Rect2(xf*Vector2(layout.gate)+Vector2(-320,-950),Vector2(448,1860))
	if view.intersects(bounds):
		c.draw_texture_rect(WALK,bounds,false)


func _draw_pines() -> void:
	if layout.is_empty():
		return
	for exit in layout.exits:
		if exit.y < layout.gate.y-100:
			var p := xf*Vector2(exit)
			# Leave the mouth of the pass clear. Paint all shadows first,
			# then draw the two groves in a single run from the same atlas.
			var groves: Array[Rect2] = []
			for i in 6:
				var src: Rect2 = PINES[i%2]
				var size := src.size*(.54+.15*absf(cos(i*1.21)))
				var foot := p+Vector2(70+(i%3)*134+21*sin(i*2.57),-64+floori(i/3.)*219+17*sin(i*3.7))
				groves.append(Rect2(foot-size*Vector2(.5,.92),size))
				north_pines.draw_texture_rect(HALO,Rect2(foot-Vector2(116,34),Vector2(232,68)),false,Color("0b1422",.8))
			for i in groves.size():
				north_pines.draw_texture_rect_region(PROPS,groves[i],PINES[i%2])


func reset_impacts() -> void:
	hits.clear()
	_hit_levels.clear()
	crossings.clear()
	repaired = -10.


func _impact(pos: Vector2, clock: float) -> void:
	var level := 0
	if hits.has(pos) and clock-hits[pos]<=8.:
		level = mini(3,_hit_levels[pos]+1)
	_hit_levels[pos] = level
	hits[pos] = clock


func record(events: Array, clock: float) -> void:
	for event in events:
		if event.type == "gate_hit" and event.has("pos"):
			_impact(event.pos,clock)
		elif event.type == "city_repair":
			repair(clock)


func repair(clock: float) -> void:
	hits.clear()
	_hit_levels.clear()
	repaired = clock


func cross(uid: int, pos: Vector2, clock: float) -> void:
	crossings[uid] = [pos,clock]


func passage(c: Node2D, u: Dictionary, time: float) -> void:
	var p: Vector2 = u.feet
	var veil := smoothstep(-142.,-88.,p.x)*(1.-smoothstep(-23.,14.,p.x))
	if p.x < -145.:
		for box: Rect2 in bases:
			if box.has_point(p):
				veil = .75
				break
	if veil>0:
		u.pose.exit_tint = Color.WHITE.lerp(Color(.76,1.26,1.49,.56),veil)
		var size: Vector2 = Vector2(.98,1.42)*u.height
		c.draw_texture_rect(HALO,Rect2(p-size*Vector2(.5,.85),size),false,Color(ICE,.33*veil))
	else:
		u.pose.erase("exit_tint")
	if crossings.has(u.uid):
		var pulse: Array = crossings[u.uid]
		var t: float = (time-pulse[1])/.32
		var at: Vector2 = pulse[0]
		c.draw_texture_rect(HALO,Rect2(at-Vector2(41,41),Vector2(82,66)),false,Color(ICE,.37*(1.-t)))
		for i in 4:
			var drop := at+Vector2(sin(i*5.)*(9+15*t),-t*(18+7*i))
			c.draw_line(drop,drop+Vector2(1,6),Color(ICE,.62*(1.-t)),1.6,true)


func restore(state: Dictionary) -> void:
	# On resume recover recent cracks without replaying projectiles or sound.
	hits.clear()
	_hit_levels.clear()
	for row in state.get("report",{}).get("gate_hits",[]):
		var age: float = (state.tick-row.tick)*C.STEP
		if age<8. and row.has("pos"):
			_impact(row.pos,-age)


func feedback(c: Node2D, view: Rect2, time: float, state: Dictionary, preview: bool) -> void:
	for uid in crossings.keys():
		if time-crossings[uid][1]>.32:
			crossings.erase(uid)
	var damage := 1.-float(state.city.gate_hp)/float(state.get("gate_max_hp",C.GATE_HP))
	var base_level := clampi(floori(damage*4),0,3)
	var flashes: Array[Vector2] = []
	for pos in hits.keys():
		var age: float = time-hits[pos]
		if age>8.:
			hits.erase(pos)
			_hit_levels.erase(pos)
			continue
		var p := xf*Vector2(pos)+IMPACT_OFFSET
		if not view.grow(80).has_point(p):
			continue
		var fade := 1.-smoothstep(5.,8.,age)
		var level := maxi(_hit_levels[pos],base_level)
		var size := Vector2(46,58)*(1.+level*.12)
		var src := Rect2(16+192*level,344,160,176)
		var dest := Rect2(p-size*.5,size)
		# Crop the east tips at the edge of the masonry, not the core.
		dest.size.x = size.x*.5-IMPACT_OFFSET.x-3.
		src.size.x *= dest.size.x/size.x
		c.draw_texture_rect_region(PROPS,dest,src,Color(Color.WHITE,fade))
		if age<.57:
			flashes.append(pos)
	# Keep cracks on the masonry, then batch all light and flying chips above them.
	for pos in flashes:
		var p := xf*pos+IMPACT_OFFSET
		var t: float = (time-hits[pos])/.57
		c.draw_texture_rect(HALO,Rect2(p-Vector2(37,37),Vector2(74,74)),false,Color("ff9b67",.64*(1.-t)))
	for pos in flashes:
		var p := xf*pos+IMPACT_OFFSET
		var t: float = (time-hits[pos])/.57
		for i in 4:
			var q := p+Vector2((14+i*8)*t,58*t*t-(41+6*sin(i))*t+12*t*sin(i*4))
			var r := Vector2(2+i%3,1).rotated(i+t*7.)
			c.draw_primitive([q-r,q+r*.6-r.orthogonal(),q+r,q+r.orthogonal()],
				[Color("bab1a5",1.-t),Color("676371",1.-t),Color("37374c",1.-t),Color("908675",1.-t)],[])
	if time-repaired<1.1 and view.position.x<100:
		var t := (time-repaired)/1.1
		for i in 16:
			var q := Vector2(-30+sin(i*4.)*21,(xf*layout.gate).y-625+83*i-80*t)
			c.draw_texture_rect(HALO,Rect2(q-Vector2(60,92),Vector2(120,184)),false,Color(ICE,.49*(1.-t)))
	var seen := {}
	for row in state.wave.get("plan",[]):
		if not row.has("pos") or row.pos in seen or row.get("cancelled",false) or row.get("actual_tick",-1)>=0:
			continue
		if not preview and (not row.has("due_tick") or row.due_tick<state.tick or row.due_tick-state.tick>C.SCOUT_LEAD):
			continue
		seen[row.pos] = true
		var p := xf*Vector2(row.pos)
		if view.grow(90).has_point(p):
			for i in 5:
				var t := fposmod(time*1.1+i*.21,1.)
				var q := p+Vector2(26*sin(i*4.)-12*t,9*cos(i*4.)-23*t)
				c.draw_texture_rect(HALO,Rect2(q-Vector2(40,24),Vector2(80,48)),false,
					Color("e4ad82",.29*sin(t*PI)))
