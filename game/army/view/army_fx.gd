extends RefCounted
const Ink = preload("res://army/view/army_ink.gd")
## Visual time only. A fixed ring bounds bursts and lets simultaneous hits share a frame.
const C = preload("res://army/data/config.gd")
const GLOW := preload("res://art/halo.svg")
const WEB := preload("res://art/web.svg")
const ICE := Color("a7ecff")
const RED := Color("ff5745")
const MINT := Color("60ffb2")
const FROST := Color("54eaff")
const FIRE := Color("ff5320")
const LIMIT := 256
const Citadel = preload("res://army/view/army_citadel.gd")
const HOME := Vector2(C.GATE_X-34,300)
var pool: Array[Dictionary] = []
var cursor := 0
var clock := 0.0
var attack := {}
var hurt := {}
var shakes := {}
var suppressed := [-1,-1]
var last_seen := {}
var warnings := {}


func _init() -> void:
	for i in LIMIT:
		pool.append({"end":0.0})


func advance(delta: float) -> void:
	clock += delta
	for table in [attack,hurt,shakes]:
		for id in table.keys():
			if table[id] <= clock:
				table.erase(id)


func shake(id: String) -> Vector2:
	var force := clampf((shakes.get(id,clock)-clock)/0.24,0,1)
	return Vector2(sin(clock*113+1),cos(clock*94))*force*4


func remember(units: Array) -> void:
	for u in units:
		last_seen[u.uid] = u


func _at(id: int) -> Vector2:
	var u: Dictionary = last_seen[id]
	return u.get("display_pos",Vector2(u.x,u.y))


func _add(kind: String, p: Vector2, span: float, q := Vector2.ZERO, tint := ICE, seed_id := 0, source := -1) -> void:
	var f := pool[cursor]
	f.type = kind
	f.p = p
	f.q = q
	f.tint = tint
	f.start = clock
	f.end = clock+span
	f.seed_id = seed_id
	f.source = source
	cursor = (cursor+1)%LIMIT


func _home(city: Dictionary) -> Vector2:
	for id in city.get("plots",[]):
		if city.buildings.get(id,{}).get("kind") == "altar":
			return Citadel.anchor(id,city)
	return HOME


func consume(events: Array, city := {}) -> void:
	# A casualty can also strike in this tick. Resolve all origins before releasing any.
	var split := {}
	var victims := {}
	for e in events:
		if e.type == "hit":
			victims[Vector2i(e.uid,e.tick)] = e.target
		if e.type == "spawn" or (e.type == "kill" and not last_seen.has(e.uid)):
			last_seen[e.uid] = e
	for e in events:
		var id: int = e.get("uid",-1)
		var lane: int = e.get("lane",0)
		match e.type:
			"city_build","city_upgrade","barrack_assign","barrack_switch","city_repair":
				var pos := HOME
				var tint := Color("ffd38a")
				if e.type != "city_repair":
					if city.is_empty():
						continue
					var key: String = e.get("instance_id","")
					if e.has("slot"):
						key = city.barracks[e.slot].instance_id
						tint = ICE
					pos = Citadel.anchor(key,city)
					if not pos.is_finite():
						continue
				_add("construction",pos,0.84,Vector2.ZERO,tint)
			"hit","gate_hit","post_hit","camp_hit":
				attack[id] = clock+0.28
				var impact: Vector2
				if e.type == "hit":
					hurt[e.target] = clock+0.20
					if not last_seen.has(e.target):
						continue
					impact = _at(e.target)
				else:
					var key: String = e.type.trim_suffix("_hit")
					var x := C.GATE_X if key == "gate" else (C.CAMP_X if key == "camp" else C.BARRACKS_X)
					impact = Vector2(x,C.LANE_Y[lane])
					shakes[key+str(lane) if key == "post" else key] = clock+0.24
				_add("spark",impact,0.31,Vector2.ZERO,RED,id)
				if last_seen.has(id) and last_seen[id].kind in ["spider","enemy_spider","archer"]:
					_add("shot",_at(id),0.21,impact,RED if last_seen[id].enemy else ICE)
				elif last_seen.has(id) and last_seen[id].kind in ["necromancer","enemy_mage"]:
					_add("shot",_at(id),0.21,impact,RED if last_seen[id].enemy else MINT)
			"boss_warning":
				warnings[id] = e
			"boss_slam":
				warnings.erase(id)
				attack[id] = clock+0.28
				_add(e.type,Vector2(e.x,e.y),0.62,Vector2(e.radius,0),RED,id)
				for target in e.targets:
					hurt[target] = clock+0.2
			"poison_apply","poison_tick":
				if last_seen.has(e.target):
					_add(e.type,_at(e.target),0.65,Vector2.ZERO,Color("98fa29"),e.target)
			"leech_heal":
				var source: int = victims.get(Vector2i(id,e.tick),-1)
				if last_seen.has(id) and last_seen.has(source):
					_add(e.type,_at(source),0.47,_at(id),RED,id,source)
			"siphon_heal":
				if last_seen.has(id) and last_seen.has(e.target):
					_add(e.type,_at(id),0.73,_at(e.target),MINT,e.target,id)
			"frost_apply":
				if last_seen.has(e.target):
					_add(e.type,_at(e.target),0.46,Vector2.ZERO,FROST,e.target)
			"volatile_blast":
				_add(e.type,Vector2(e.x,e.y),0.56,Vector2(e.radius,0),FIRE,id)
				for target in e.targets:
					hurt[target] = clock+0.2
			"thorn_reflect","plate_block":
				if last_seen.has(id):
					_add(e.type,_at(id),0.35,Vector2.ZERO,ICE,id)
			"web_root":
				if last_seen.has(e.target):
					_add("net",_at(e.target),0.44)
			"suppress":
				suppressed[lane] = e.tick
			"summon_land","summon_cancel":
				_add("land" if e.type == "summon_land" else "cancel",Vector2(e.x,C.LANE_Y[lane]),0.83)
			"kill":
				_add("death",_at(id),0.51,Vector2.ZERO,RED,id)
			"split_spawn":
				if not split.has(e.parent_uid) and last_seen.has(id):
					split[e.parent_uid] = true
					_add("split",_at(id),0.62)
			"despawn","recycle":
				if last_seen.has(id):
					if e.get("eligible",false):
						_add("return",_at(id),1.15+0.09*(id%7),_home(city),ICE,id)
					else:
						_add("mist",_at(id),1.15)
			"wave_end":
				if e.result in ["VICTORY_BREACH","VICTORY_SIEGE"]:
					_add("breach",Vector2(C.CAMP_X,350),1.3,Vector2.ZERO,RED)
	for e in events:
		if e.type in ["kill","despawn","recycle"]:
			last_seen.erase(e.uid)
		elif e.type == "wave_end":
			last_seen.clear()


func _curve(a: Vector2, b: Vector2, t: float, height: float) -> Vector2:
	return a.lerp(b,t)-Vector2(0,4*t*(1-t)*height)


func sync_warnings(units: Array, tick: int) -> void:
	# tick is the number of completed steps. The warning is visible on the
	# twenty snapshots after the warning event, through the one before impact.
	for u in units:
		if u.is_boss and tick > u.slam_tick-C.SLAM_WARNING and tick <= u.slam_tick:
			if not warnings.has(u.uid):
				warnings[u.uid] = {"x":u.x,"y":u.y,"radius":C.SLAM_RADIUS,"due_tick":u.slam_tick}
			return
	warnings.clear()


func ground(c: Node2D, projection: Transform2D, units: Array, tick: int) -> void:
	for u in units:
		if not u.is_boss:
			continue
		var p: Vector2 = u.feet
		c.draw_texture_rect(GLOW,Rect2(p-Vector2(106,140),Vector2(212,197)),false,Color("ff0429bf"))
		c.draw_set_transform(p,0,Vector2(1,0.3))
		for j in 2:
			Ink.arc(c,Vector2.ZERO,48+j*8,0,TAU,64,Color("ab102e"),4,true)
		for j in 16:
			var v := Vector2.from_angle(j*TAU/16+clock*0.27)
			Ink.fill(c,[v.rotated(-0.09)*51,v*(66+j%2*7),v.rotated(0.09)*51],Color("f43539"))
		c.draw_set_transform(Vector2.ZERO)
	for event in warnings.values():
		var t: float = 1.0-(event.due_tick-tick)/float(C.SLAM_WARNING)
		var r: float = event.radius
		c.draw_set_transform_matrix(projection.translated_local(Vector2(event.x,event.y)))
		Ink.circle(c,Vector2.ZERO,r,Color(0.72,0.01,0.05,0.18+0.2*t))
		Ink.arc(c,Vector2.ZERO,r,0,TAU,96,Color("5d071b"),7,true)
		Ink.arc(c,Vector2.ZERO,r,0,TAU,96,Color("ff573d"),3,true)
		Ink.arc(c,Vector2.ZERO,r*t,0,TAU,96,Color("ff302f9f"),12,true)
		Ink.arc(c,Vector2.ZERO,r*t,0,TAU,96,Color("ffce98"),2,true)
		for i in 16:
			var v := Vector2.from_angle(i*TAU/16)
			Ink.fill(c,[v.rotated(-0.05)*(r-4),v*(r-15),v.rotated(0.05)*(r-4)],Color("ff8e62"))
		c.draw_set_transform(Vector2.ZERO)
		# The formation may spread shoulders away from the simulation point.
		# Mark the feet of the actual units inside the damage radius.
		for u in units:
			if not u.enemy and Vector2(u.x-event.x,u.y-event.y).length() <= r:
				Ink.arc(c,u.feet,22,0.1,PI-0.1,24,Color("ff5839"),3,true)
	for f in pool:
		if f.end <= clock or f.type != "boss_slam":
			continue
		var t: float = (clock-f.start)/(f.end-f.start)
		var r: float = f.q.x
		c.draw_set_transform_matrix(projection.translated_local(f.p))
		var radius: float = r*(1-pow(1-t,4))
		for i in 14:
			var v := Vector2.from_angle(i*TAU/14)
			var a := v*(radius*0.33)
			var b := v.rotated(0.12)*(radius*0.54)
			var d := v.rotated(-0.05)*(radius*(0.7+i%4*0.1))
			Ink.polyline(c,[Vector2.ZERO,a,b,d],Color("4a0018",1-t),7,true)
			Ink.polyline(c,[Vector2.ZERO,a,b,d],Color("ff5f35",1-t),2,true)
			Ink.fill(c,[b,b+v*14,b+Vector2(3,-28*(1-t))],Color("f8d6ad",1-t))
		Ink.arc(c,Vector2.ZERO,radius,0,TAU,96,Color("af0b2e",1-t),15,true)
		Ink.arc(c,Vector2.ZERO,radius,0,TAU,96,Color("ffd399",1-t),3,true)
		c.draw_set_transform(Vector2.ZERO)


func _poison(c: Node2D, p: Vector2, t: float, seed_id: int) -> void:
	for i in 7:
		var q := p+Vector2(sin(seed_id+i*4+t*3)*25,-13-i*3-t*(31+i*5))
		var size := 2.0+i%3
		Ink.circle(c,q,size+3,Color("509026",0.4*(1-t)))
		Ink.circle(c,q,size,Color("adff39",1-t),false,1.5,true)
		Ink.circle(c,q-Vector2(1,1),1.1,Color("e8ff93",1-t))


func _leech(c: Node2D, start: Vector2, end: Vector2, t: float) -> void:
	for strand in 2:
		var lift := 22.0+strand*15
		var prev := start
		for i in range(1,17):
			var k := i/16.0
			var q := _curve(start,end,k,lift)
			var bright := clampf(1-absf(t-k)*4,0,1)
			Ink.line(c,prev,q,Color("76082f",1-t),4,true)
			Ink.line(c,prev,q,Color("ff3251").lerp(Color.WHITE,bright),1.5,true)
			prev = q
		Ink.circle(c,_curve(start,end,t,lift),3,Color("ffadb1"))
	var h := end+Vector2(0,-23*t)
	Ink.line(c,h-Vector2(6,0),h+Vector2(6,0),Color("84ffac",1-t),3,true)
	Ink.line(c,h-Vector2(0,6),h+Vector2(0,6),Color("84ffac",1-t),3,true)


# Use the same untextured primitive batch as hit sparks. Glow textures are
# queued for the common final pass, including when multiple cores detonate.
func _siphon(c: Node2D, start: Vector2, end: Vector2, t: float, lights: Array) -> void:
	var gold := Color("ffe89a")
	var lead := minf(t*2.6,1)
	var tail := clampf((t-0.24)*2.6,0,1)
	var lift := 33+minf(32,start.distance_to(end)*0.17)
	if tail < lead:
		for strand in 2:
			var prev := _curve(start,end,tail,lift)
			for i in range(1,19):
				var k := lerpf(tail,lead,i/18.0)
				var q := _curve(start,end,k,lift)
				q.y += (1-strand*2)*sin(k*PI)*sin(k*TAU*1.5-t*9)*6
				var tint := MINT if strand == 0 else gold
				Ink.line(c,prev,q,Color(tint,0.19),7,true)
				Ink.line(c,prev,q,tint,2.7 if strand == 0 else 1.6,true)
				prev = q
			Ink.circle(c,prev,3.5,Color.WHITE)
			lights.append([Rect2(prev-Vector2.ONE*24,Vector2.ONE*48),MINT])
	if t < 0.29:
		return
	var phase := (t-0.29)/0.71
	var strength := sin(phase*PI)
	var r := 20+19*phase
	lights.append([Rect2(end-Vector2(49,58),Vector2(98,116)),Color(MINT,strength)])
	Ink.arc(c,end,r,0,TAU,38,Color(MINT,0.22*strength),8,true)
	Ink.arc(c,end,r,0,TAU,38,Color(gold,strength),1.5,true)
	for i in 5:
		var p := end+Vector2((i-2)*11,19-phase*51+(i%2)*12)
		var size := 3+2*sin(i*2.6+phase*PI)
		Ink.line(c,p-Vector2(size,0),p+Vector2(size,0),Color(gold,strength),2,true)
		Ink.line(c,p-Vector2(0,size+1),p+Vector2(0,size+1),Color(MINT,strength),2.3,true)


func _crystal(c: Node2D, p: Vector2, spine: Vector2, opacity: float) -> void:
	var side := spine.orthogonal()*0.29
	var a := p-spine*0.4
	var b := p+spine
	c.draw_primitive([a,p-side,b,p+side],[Color("1589dd",opacity),Color(FROST,opacity),
		Color(Color.WHITE,opacity),Color("34a8ee",opacity)],[])
	Ink.line(c,p,b,Color("efffff",opacity),1.5,true)


func _frost_shards(c: Node2D, p: Vector2, t: float, uid: int, lights: Array) -> void:
	lights.append([Rect2(p-Vector2.ONE*43,Vector2.ONE*86),Color(FROST,1-t)])
	for i in 12:
		var v := Vector2.from_angle(i*TAU/12+uid)
		var q := p+v*(8+(28+i%3*8)*t*(2-t))+Vector2(0,28*t*t-15*t)
		_crystal(c,q,v.rotated(t*0.46)*(8+i%4*3)*(1.0-t*0.67),1-t*t)


func frost_ring(c: Node2D, feet: Vector2, uid: int) -> void:
	var scale := Vector2(32,11)
	var prev := feet+Vector2(scale.x,0)
	for i in range(1,25):
		var p := feet+Vector2.from_angle(i*TAU/24)*scale
		Ink.line(c,prev,p,Color("0f5cbbbc"),5,true)
		Ink.line(c,prev,p,FROST,1.9,true)
		prev = p
	for i in 7:
		var dir := Vector2.from_angle(i*PI/6)
		var h := 6+3*cos(clock*3+uid+i*2)+4*absf(dir.x)
		_crystal(c,feet+dir*scale,Vector2(dir.x*6,-h),1)


func _blast(c: Node2D, project: Callable, origin: Vector2, radius: float, t: float, lights: Array) -> void:
	var p: Vector2 = project.call(origin)
	# Project the two radius vectors, including the battlefield shear. The
	# leading edge reaches the event radius, regardless of aspect ratio.
	var x: Vector2 = project.call(origin+Vector2.RIGHT*radius)-p
	var y: Vector2 = project.call(origin+Vector2.DOWN*radius)-p
	var scale := 1.0-pow(1-minf(1,t*1.8),3)
	var fade := 1-t*t
	var prev := p+x*scale
	for i in range(1,49):
		var v := Vector2.from_angle(i*TAU/48)
		var q := p+(x*v.x+y*v.y)*scale
		Ink.line(c,prev,q,Color("d42216",fade*0.39),14,true)
		Ink.line(c,prev,q,Color(FIRE,fade),6,true)
		Ink.line(c,prev,q,Color("fff1bd",fade),2,true)
		prev = q
	for i in 16:
		var v := Vector2.from_angle(i*TAU/16+0.3)
		var q := p+(x*v.x+y*v.y)*scale*(0.43+0.16*(i%4))
		q.y -= 16+4*t*(1-t)*(23+13*(i%3))
		var axis := v.rotated(i+t*7)*(4+i%3)
		Ink.line(c,q-axis,q+axis,Color("fff6d5",fade),3,true)
		Ink.circle(c,q+axis,2.6,Color("fff6d5",fade))
		Ink.line(c,q-axis,q-axis*2,Color(FIRE,fade),2,true)
	var size := Vector2(x.length(),y.length())*2.7
	lights.append([Rect2(p-size/2,size),Color(FIRE,fade)])



func draw(c: Node2D, project: Callable, visible: Rect2) -> void:
	var lights := []
	for f in pool:
		if f.end <= clock:
			continue
		var t: float = (clock-f.start)/(f.end-f.start)
		var p: Vector2 = project.call(f.p)
		if f.type in ["plate_block","thorn_reflect","poison_apply","poison_tick"] and last_seen.has(f.seed_id):
			p = project.call(_at(f.seed_id))
		if f.type == "construction" and p.x < visible.position.x-96:
			continue
		if p.x > visible.end.x+160 and f.type not in ["return","shot","leech_heal","siphon_heal"]:
			continue
		var fade := 1.0-t
		var col := Color(f.tint,fade)
		match f.type:
			"siphon_heal":
				if last_seen.has(f.source):
					p = project.call(_at(f.source))
				var dest: Vector2 = _at(f.seed_id) if last_seen.has(f.seed_id) else f.q
				_siphon(c,p-Vector2(0,48),project.call(dest)-Vector2(0,32),t,lights)
			"frost_apply":
				_frost_shards(c,p-Vector2(0,28),t,f.seed_id,lights)
			"volatile_blast":
				_blast(c,project,f.p,f.q.x,t,lights)
			"construction":
				c.draw_set_transform(p+Vector2(0,24),0,Vector2(1,0.36))
				Ink.arc(c,Vector2.ZERO,42+51*(1-fade*fade),0,TAU,64,col,4*fade,true)
				c.draw_set_transform(Vector2.ZERO)
				for i in 15:
					var q := p+Vector2(cos(i*2.4)*(43+t*31),24+sin(i*2.4)*17-t*(54+i%4*21))
					Ink.line(c,q,q+Vector2(0,7*fade),col,2,true)
					Ink.circle(c,q,1.8,Color(Color.WHITE,fade))
				lights.append([Rect2(p-Vector2(83,67),Vector2(166,134)),Color(f.tint,fade*0.55)])
			"poison_apply","poison_tick":
				lights.append([Rect2(p-Vector2(44,77+t*30),Vector2(88,87)),Color(f.tint,fade*0.8)])
				_poison(c,p,t,f.seed_id)
			"leech_heal":
				if last_seen.has(f.source):
					p = project.call(_at(f.source))
				var dest: Vector2 = _at(f.seed_id) if last_seen.has(f.seed_id) else f.q
				var end: Vector2 = project.call(dest)-Vector2(0,31)
				lights.append([Rect2(end-Vector2(29,29),Vector2(58,58)),Color("ff174a",fade)])
				_leech(c,p-Vector2(0,22),end,t)
			"thorn_reflect":
				p.y -= 29
				for i in 10:
					var v := Vector2.from_angle(i*TAU/10+f.seed_id)
					var a := p+v*(13+25*t)
					var b := a+v*(23*fade)
					Ink.fill(c,[a-v.orthogonal()*5,b,a+v.orthogonal()*5],Color("ae4eff",fade))
					Ink.line(c,a,b,Color("e7bcff",fade),2,true)
			"plate_block":
				p += Vector2(20,-34)
				Ink.arc(c,p,19+t*16,-1.45,1.45,22,col,5*fade,true)
				for i in 6:
					var v := Vector2.from_angle(i*TAU/6+0.4)
					Ink.line(c,p+v*9,p+v*(21+13*t),Color(Color.WHITE,fade),2,true)
			"return","shot":
				var home: bool = f.type == "return"
				var target: Vector2 = project.call(f.q)
				var lift := 46.0+float(f.seed_id%5)*13 if home else 20.0
				var trail := 0.26 if home else 0.46
				p.y -= 26
				target.y -= 28
				for i in 18:
					var a := maxf(0,t-trail*i/18)
					var b := maxf(0,t-trail*(i+1)/18)
					var k := 1-i/18.0
					Ink.line(c, _curve(p,target,a,lift),_curve(p,target,b,lift),
						Color(f.tint,k*0.84),k*(4 if home else 2),true)
				var head := _curve(p,target,t,lift)
				var size := 38.0 if home else 14.0
				lights.append([Rect2(head-Vector2.ONE*size,Vector2.ONE*size*2),f.tint])
				Ink.circle(c, head,4.5 if home else 2.5,Color.WHITE,true,-1,true)
			"mist","cancel":
				var fog := Color("c094ed") if f.type == "mist" else RED
				for i in 12:
					var center := p+Vector2(sin(i*5+t*4)*(12+20*t),-t*(40+5*i)-i*1.8)
					lights.append([Rect2(center-Vector2(18,27),Vector2(36,54)),Color(fog,fade*0.56)])
					Ink.line(c, center,center+Vector2(1,7),Color(fog,fade),2,true)
			"net":
				var size := 40+55*t
				c.draw_texture_rect(WEB,Rect2(p-Vector2(size*0.5,size*0.5+20),Vector2.ONE*size),false,Color(ICE,fade))
			"split","land":
				var white: bool = f.type == "split"
				if white:
					p.y -= 18
				lights.append([Rect2(p-Vector2(62,60),Vector2(124,105)),Color(Color.WHITE if white else ICE,fade)])
				c.draw_set_transform(p,0,Vector2(1,0.88 if white else 0.35))
				for i in 2:
					Ink.arc(c, Vector2.ZERO,13+42*t+7*i,0,TAU,52,Color(Color.WHITE if white else ICE,fade),3-i,true)
				c.draw_set_transform(Vector2.ZERO)
				for i in 9:
					var v := Vector2.from_angle(i*TAU/9)
					var a := p+v*(12+t*18) if white else p+Vector2(v.x*32,-t*60)
					var d := v*21 if white else Vector2.UP*33
					Ink.polyline(c, [a,a+d*0.5+Vector2(4,2),a+d],Color(Color.WHITE,fade),2,true)
			"spark","death","breach":
				var size := 28.0 if f.type == "spark" else (120.0 if f.type == "breach" else 59.0)
				p.y -= 24
				lights.append([Rect2(p-Vector2.ONE*size,Vector2.ONE*size*2),col])
				for i in (9 if size < 32 else 23):
					var dir := Vector2.from_angle(i*2.4+f.seed_id)*size*(0.65+0.17*(i%4))
					var head := p+dir*t+Vector2(0,t*t*size*0.7)
					Ink.line(c, head,head-dir*0.31,Color("ffb047",fade) if i%2 else col,2.5,true)
					Ink.circle(c, head,1.5,Color(Color.WHITE,fade))
	for light in lights:
		c.draw_texture_rect(GLOW,light[0],false,light[1])
