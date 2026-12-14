extends RefCounted
const Ink = preload("res://army/view/army_ink.gd")
## Visual time only. A fixed ring bounds bursts and lets simultaneous hits share a frame.
const C = preload("res://army/data/config.gd")
const GLOW := preload("res://art/halo.svg")
const WEB := preload("res://art/web.svg")
const ICE := Color("a7ecff")
const RED := Color("ff5745")
const LIMIT := 256
const HOME := Vector2(C.GATE_X-34,300)
var pool: Array[Dictionary] = []
var cursor := 0
var clock := 0.0
var attack := {}
var hurt := {}
var shakes := {}
var suppressed := [-1,-1]
var last_seen := {}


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


func _add(kind: String, p: Vector2, span: float, q := Vector2.ZERO, tint := ICE, seed_id := 0) -> void:
	var f := pool[cursor]
	f.type = kind
	f.p = p
	f.q = q
	f.tint = tint
	f.start = clock
	f.end = clock+span
	f.seed_id = seed_id
	cursor = (cursor+1)%LIMIT


func consume(events: Array) -> void:
	# A casualty can also strike in this tick. Resolve all origins before releasing any.
	var split := {}
	for e in events:
		if e.type == "spawn" or (e.type == "kill" and not last_seen.has(e.uid)):
			last_seen[e.uid] = e
	for e in events:
		var id: int = e.get("uid",-1)
		var lane: int = e.get("lane",0)
		match e.type:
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
				if last_seen.has(id) and last_seen[id].kind in ["spider","archer"]:
					_add("shot",_at(id),0.21,impact,RED if last_seen[id].enemy else ICE)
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
						_add("return",_at(id),1.15+0.09*(id%7),HOME,ICE,id)
					else:
						_add("mist",_at(id),1.15)
			"wave_end":
				if e.result == "VICTORY_BREACH":
					_add("breach",Vector2(C.CAMP_X,350),1.3,Vector2.ZERO,RED)
	for e in events:
		if e.type in ["kill","despawn","recycle"]:
			last_seen.erase(e.uid)
		elif e.type == "wave_end":
			last_seen.clear()


func _curve(a: Vector2, b: Vector2, t: float, height: float) -> Vector2:
	return a.lerp(b,t)-Vector2(0,4*t*(1-t)*height)


func draw(c: Node2D, project: Callable) -> void:
	for f in pool:
		if f.end <= clock:
			continue
		var t: float = (clock-f.start)/(f.end-f.start)
		var p: Vector2 = project.call(f.p)
		var fade := 1.0-t
		var col := Color(f.tint,fade)
		match f.type:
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
				c.draw_texture_rect(GLOW,Rect2(head-Vector2.ONE*size,Vector2.ONE*size*2),false,f.tint)
				Ink.circle(c, head,4.5 if home else 2.5,Color.WHITE,true,-1,true)
			"mist","cancel":
				var fog := Color("c094ed") if f.type == "mist" else RED
				for i in 12:
					var center := p+Vector2(sin(i*5+t*4)*(12+20*t),-t*(40+5*i)-i*1.8)
					c.draw_texture_rect(GLOW,Rect2(center-Vector2(18,27),Vector2(36,54)),false,Color(fog,fade*0.56))
					Ink.line(c, center,center+Vector2(1,7),Color(fog,fade),2,true)
			"net":
				var size := 40+55*t
				c.draw_texture_rect(WEB,Rect2(p-Vector2(size*0.5,size*0.5+20),Vector2.ONE*size),false,Color(ICE,fade))
			"split","land":
				var white: bool = f.type == "split"
				if white:
					p.y -= 18
				c.draw_texture_rect(GLOW,Rect2(p-Vector2(62,60),Vector2(124,105)),false,Color(Color.WHITE if white else ICE,fade))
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
				c.draw_texture_rect(GLOW,Rect2(p-Vector2.ONE*size,Vector2.ONE*size*2),false,col)
				for i in (9 if size < 32 else 23):
					var dir := Vector2.from_angle(i*2.4+f.seed_id)*size*(0.65+0.17*(i%4))
					var head := p+dir*t+Vector2(0,t*t*size*0.7)
					Ink.line(c, head,head-dir*0.31,Color("ffb047",fade) if i%2 else col,2.5,true)
					Ink.circle(c, head,1.5,Color(Color.WHITE,fade))
