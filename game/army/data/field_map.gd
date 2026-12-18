extends RefCounted
const Squads = preload("res://army/sim/army_squads.gd")
## 规则14。逻辑像素、模拟步。建筑与出生口使用同一份世界坐标。
const C = preload("res://army/data/config.gd")
const BOUNDS := Rect2(0,0,2000,1250)
const GATE := Vector2(80,625)
const CAMP := Vector2(1920,625)
const WATCH := Vector2(302,625)
const ALTAR := Vector2(985,940)
const WALLS := [Rect2(745,245,125,290),Rect2(1230,770,210,125),
	Rect2(1450,170,155,135),Rect2(1450,395,155,105)]
const BRIDGE := Rect2(1450,305,155,90)
const RADIUS := 14.0
const PITCH := 34.0
const SPEED := 2.25
const RANGED := 1.45
const SIGHT := 335.0
const GUARD := 260.0
const GATE_RADIUS := 230.0
const POST_RADIUS := 140.0
const CAPTURE := 5*C.TICK_HZ
const GATHER := 5*C.TICK_HZ
const SKILL_RADIUS := 172.0
const SIDES := ["ally","enemy","neutral"]
const BEHAVIORS := ["attack","defend","rally"]
const ORDERS := ["move","attack_move","focus","follow","retreat","hold"]


static func layout(teams := []) -> Dictionary:
	return {"bounds":BOUNDS,"gate":GATE,"camp":CAMP,"gate_radius":GATE_RADIUS,
		"obstacles":WALLS.duplicate(),"threats":[],"teams":teams,
		"posts":[{"id":1,"pos":ALTAR,"radius":POST_RADIUS,"owner":"neutral",
		"claim":"neutral","elapsed":0,"progress":0.0,"contested":false,"active":false}]}


static func defaults(city: Dictionary) -> void:
	for b in city.barracks:
		b.get_or_add("behavior","defend")
		b.get_or_add("pos",WATCH)


static func migrate(city: Dictionary) -> void:
	var previous: Dictionary = city.get("field",{})
	city.field = layout(previous.get("teams",[]))
	city.field.next_team = previous.get("next_team",1)
	for b in city.barracks:
		b.pos = CAMP if b.get("behavior")=="attack" else WATCH
	defaults(city)


# 锁定侦察表，不消耗额外随机数，不增减原预算。第二波开始首两批普通兵走侧翼。
static func plan(w: Dictionary) -> void:
	var flank := 0
	for row in w.plan:
		var side := -1 if row.lane==0 else 1
		row.pos = CAMP + Vector2(-112,side*(84+row.id%3*47))
		row.post = 0
		if w.stage_wave>1 and flank<2 and not row.kind.begins_with("boss_"):
			row.post = 1
			flank += 1
	w.name = w.name.replace("双路","两翼")
	w.scout = w.scout.replace("上路","北侧").replace("下路","南侧").replace("两路","两翼").replace("双路","两翼")


static func forecast(city: Dictionary, wave: Dictionary) -> void:
	city.field.threats = []
	for row in wave.plan:
		if row.post:
			city.field.threats.append({"pos":ALTAR,"from":row.pos,"kind":row.kind,
				"count":row.count,"tick":row.plan_tick,"post":row.post})


static func point(u: Dictionary) -> Vector2:
	return Vector2(u.x,u.y)


static func reach(base: float) -> float:
	return base*RANGED if base>C.MELEE else base


static func legal(p: Variant) -> bool:
	if not p is Vector2 or not p.is_finite() or p.x<GATE.x or p.x>CAMP.x or p.y<RADIUS or p.y>BOUNDS.end.y-RADIUS:
		return false
	for wall: Rect2 in WALLS:
		if wall.grow(RADIUS).has_point(p):
			return false
	return true


static func clear(a: Vector2, b: Vector2) -> bool:
	var half := (b-a)*0.5
	var span := half.abs()
	var center := (a+b)*0.5
	for wall: Rect2 in WALLS:
		var gap := center-wall.get_center()
		var ext := wall.size*0.5+Vector2.ONE*(RADIUS-0.01)
		if absf(gap.x)>ext.x+span.x or absf(gap.y)>ext.y+span.y:
			continue
		if absf(gap.cross(half))<=ext.x*span.y+ext.y*span.x:
			return false
	return true


# 断墙和岩石的扩张角点构成小型可见图。直线畅通时不建图。
static func path(a: Vector2, b: Vector2) -> Array:
	if clear(a,b):
		return [a,b]
	var nodes := [a,b]
	for wall: Rect2 in WALLS:
		var r := wall.grow(RADIUS+2)
		nodes.append_array([r.position,r.end,Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y)])
	var pending := {0:0.0}
	var done := {}
	var prev := {}
	while pending:
		var i := -1
		for k in pending:
			if i<0 or pending[k]<pending[i]:
				i = k
		if i==1:
			var result := [b]
			while i:
				i = prev[i]
				result.push_front(nodes[i])
			return result
		var cost: float = pending[i]
		done[i] = true
		pending.erase(i)
		for j in nodes.size():
			if done.has(j):
				continue
			var distance: float = cost+nodes[i].distance_to(nodes[j])
			if distance<pending.get(j,INF) and clear(nodes[i],nodes[j]):
				pending[j] = distance
				prev[j] = i
	return []


static func valid(city: Dictionary) -> bool:
	var f = city.get("field")
	var base := layout()
	if not f is Dictionary or not f.get("posts") is Array or f.posts.size()!=1 or not f.get("teams") is Array or not f.get("threats") is Array:
		return false
	if not Squads.valid(city):
		return false
	for key in ["bounds","gate","camp","gate_radius","obstacles"]:
		if f.get(key)!=base[key]:
			return false
	var p = f.posts[0]
	if not p is Dictionary or p.get("id")!=1 or p.get("pos")!=ALTAR or p.get("radius")!=POST_RADIUS \
			or p.get("owner") not in SIDES or p.get("claim") not in SIDES or not p.get("elapsed") is int \
			or p.elapsed<0 or p.elapsed>=CAPTURE*2 or p.get("progress")!=float(p.elapsed)/(CAPTURE*2) \
			or not p.get("contested") is bool or not p.get("active") is bool:
		return false
	if p.active!=(p.owner=="ally" and not p.contested) or (p.elapsed==0)!=(p.claim=="neutral"):
		return false
	if city.phase!="battle" and (p.elapsed or p.contested):
		return false
	for b in city.barracks:
		if b.get("behavior") not in BEHAVIORS or not legal(b.get("pos")):
			return false
	return true
