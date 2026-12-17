extends RefCounted
## 规则 12。城内只有编制与常令。现役归属在单位上，庭院、引导只记在原派遣单。
const C = preload("res://army/data/config.gd")
const Relics = preload("res://army/data/relics.gd")
const City = preload("res://army/sim/army_city.gd")
const MODES := ["auto","pause","feed","manual"]
const STANDING := ["LANE","MOVE","HOLD","RETREAT","ATTACK"]


static func _flag(id: int, lane: int, title: String) -> Dictionary:
	return {"id":id,"lane":lane,"name":title,"goal":{},"mode":"feed" if id<=2 else "auto",
		"command":"LANE","hold_x":C.NEAR_END}


static func init(s: Dictionary) -> void:
	s.flags = [_flag(1,0,"上军"),_flag(2,1,"下军")]
	s.flag_serial = 2
	s.precise = true


static func get_flag(s: Dictionary, id: int) -> Dictionary:
	for f in s.flags:
		if f.id == id:
			return f
	return {}


static func valid(s: Dictionary) -> bool:
	if not s.get("flags") is Array or s.flags.size()<2 or s.flags.size()>C.FLAG_LIMIT \
			or not s.get("precise") is bool or not s.get("flag_serial") is int:
		return false
	var last := 0
	for f in s.flags:
		if not f is Dictionary or not f.get("id") is int or f.id<=last or f.id>s.flag_serial \
				or (last<2 and f.id!=last+1) or f.get("lane") not in [0,1] or f.get("mode") not in MODES \
				or not f.get("name") is String or not f.get("goal") is Dictionary or not valid_order(f):
			return false
		for k in f.goal:
			if not k is String or not f.goal[k] is int or f.goal[k]<1:
				return false
		last = f.id
	return true


static func valid_order(o: Dictionary) -> bool:
	return o.get("command") in STANDING and o.get("lane") in [0,1] and o.get("hold_x") is float \
		and o.hold_x>=C.GATE_X and o.hold_x<=C.CAMP_X


static func valid_battle(d: Dictionary) -> bool:
	if not valid(d.city) or not d.get("links") is Dictionary or not d.get("rotation") is Dictionary:
		return false
	for row in d.supply.marches+d.orders+d.units:
		if not row is Dictionary:
			return false
		var id = row.get("flag",0)
		if not id is int or (id and not get_flag(d.city,id)):
			return false
		if row.has("temporary") and (not row.temporary is Dictionary or not _valid_task(row.temporary)):
			return false
	for id in d.links:
		if not id is int or not get_flag(d.city,id) or not d.links[id] is Dictionary or not _valid_task(d.links[id]):
			return false
	for key in d.rotation:
		if not d.rotation[key] is int:
			return false
	return true


static func _valid_task(o: Dictionary) -> bool:
	return valid_order(o) or (o.get("command") in ["FOCUS","FOLLOW"] and o.get("target") is int and o.get("lane") in [0,1])


static func deploy(s: Dictionary, id: int, lane: int, x: float, command := "MOVE") -> bool:
	var f := get_flag(s,id)
	if not f or lane not in [0,1] or command not in STANDING or not is_finite(x) or x<C.GATE_X or x>C.DROP_MAX:
		return false
	f.lane = lane
	f.hold_x = x
	f.command = command
	return true


static func key(u: Dictionary) -> String:
	var organs: Array = u.organs.duplicate()
	organs.sort()
	return u.kind+"|"+"|".join(organs)


static func _add(t: Dictionary, k: Variant, n: int) -> void:
	if t.get(k,0)+n<=0:
		t.erase(k)
	else:
		t[k] = t.get(k,0)+n


static func members(d: Dictionary, id: int) -> Array:
	var ids := []
	for u in d.units:
		if not u.enemy and u.get("flag",0)==id:
			ids.append(u.uid)
	return ids


static func tally(d: Dictionary, id: int) -> Dictionary:
	var total := {}
	var present := 0
	var coming := 0
	for u in d.units:
		if u.get("flag",0)!=id:
			continue
		_add(total,key(u),1)
		if u.to_lane>=0 or u.get("joining",false):
			coming += 1
		else:
			present += 1
	for row in d.supply.marches+d.orders:
		if row.get("flag",0)==id and row.get("status","pending")=="pending":
			_add(total,key(City.resolve_card(d.city,d.city.cards[row.card_id])),row.count)
			coming += row.count
	var goal: Dictionary = get_flag(d.city,id).goal
	var wanted := 0
	var missing := 0
	for k in goal:
		wanted += goal[k]
		missing += maxi(0,goal[k]-total.get(k,0))
	return {"total":total,"present":present,"coming":coming,"wanted":wanted,"missing":missing}


# 只读预演，按造物逐人轮转。默认两旗承接本路未指定的出击，指定持续增兵优先。
static func allocation(d: Dictionary, b: Dictionary, card: Dictionary) -> Dictionary:
	var k := key(card)
	var cursor: int = d.rotation.get(k,0)
	var deficits := {}
	var overflow := []
	var picked := {}
	var left: int = card.batch
	for f in d.city.flags:
		if f.mode in ["auto","feed"] and f.goal.has(k):
			var amount: int = f.goal[k]-tally(d,f.id).total.get(k,0)
			if amount>0:
				deficits[f.id] = amount
			if f.mode=="feed":
				overflow.append(f.id)
	if not overflow and d.city.flags[b.lane].mode=="feed":
		overflow.append(b.lane+1)
	while left>0 and (deficits or overflow):
		var ids: Array = deficits.keys() if deficits else overflow
		var id: int = ids.front()
		for next in ids:
			if next>cursor:
				id = next
				break
		if deficits:
			_add(deficits,id,-1)
		_add(picked,id,1)
		cursor = id
		left -= 1
	return {"key":k,"cursor":cursor,"left":left,"picked":picked}


static func regroup(battle, ids: Array, destination := 0) -> Dictionary:
	var d: Dictionary = battle.d
	var f := get_flag(d.city,destination)
	if d.result or ids.is_empty() or (destination and not f):
		return battle._reject("没有可编入的兵")
	if not destination and d.city.flags.size()>=C.FLAG_LIMIT:
		return battle._reject("四队已满 · 可并入已有军旗")
	var units := []
	for u in d.units:
		if u.uid in ids:
			if u.enemy or u.is_summoned_minion or u.to_lane>=0 or u.engaged or u.root_until>d.tick:
				return battle._reject("接敌、过桥、定身或骨卒不可改编")
			units.append(u)
	if units.size()!=ids.size():
		return battle._reject("选中成员已离场")
	if not destination:
		d.city.flag_serial += 1
		var name := "游骑" if d.city.flags.any(func(row):return row.name=="夜巡") else "夜巡"
		f = _flag(d.city.flag_serial,units[0].lane,name)
		f.command = "MOVE"
		f.hold_x = clampf(units[0].x,C.GATE_X,C.DROP_MAX)
		d.city.flags.append(f)
	for u in units:
		var old := get_flag(d.city,u.get("flag",0))
		if old==f:
			continue
		if old:
			_add(old.goal,key(u),-1)
		_add(f.goal,key(u),1)
		u.flag = f.id
		u.erase("temporary")
		u.joining = u.lane!=f.lane or absf(u.x-f.hold_x)>C.REAR_GAP
	battle._record("regroup",{"uids":ids.duplicate(),"flag":f.id})
	return {"ok":true,"id":f.id}


# 改派只转移已派出的兵，不修改两团编制，也不重排出城时刻或改写已锁定传送。
static func redirects(d: Dictionary, source: int) -> Array:
	var result := []
	for row in d.supply.marches:
		if row.get("flag")==source:
			result.append(row)
	for u in d.units:
		if u.get("flag")==source and u.get("joining",false) and not u.engaged and u.to_lane<0 \
				and u.root_until<=d.tick and not u.has("temporary"):
			result.append(u)
	return result


static func redirect(battle,source: int,destination: int) -> int:
	var d: Dictionary = battle.d
	var f := get_flag(d.city,destination)
	if not f or source==destination or d.result:
		return 0
	var n := 0
	for row in redirects(d,source):
		row.flag = destination
		if row.has("count"):
			row.lane = f.lane
		n += row.get("count",1)
	if n:
		battle._record("redirect",{"from":source,"flag":destination,"count":n})
	return n


static func dissolve(battle, id: int) -> bool:
	var d: Dictionary = battle.d
	var f := get_flag(d.city,id)
	if id<=2 or not f or d.result:
		return false
	for row in d.units+d.orders+d.supply.marches:
		if row.get("flag",0)==id:
			row.flag = 0
			row.erase("temporary")
			row.erase("joining")
	d.links.erase(id)
	d.city.flags.erase(f)
	battle._record("disband",{"flag":id})
	return true


static func unit(d: Dictionary, uid: int) -> Dictionary:
	for u in d.units:
		if u.uid==uid:
			return u
	return {}


static func preview(battle, id: int, ids: Array, cmd: String, lane: int, x: float, target := -1) -> Dictionary:
	var d: Dictionary = battle.d
	var f := get_flag(d.city,id)
	if d.result or lane not in [0,1] or (id and not f) or (not id and not ids) or not is_finite(x):
		return battle._reject("请选有效路面")
	if id:
		ids = members(d,id)
	var linked := cmd in ["FOCUS","FOLLOW"]
	if linked:
		var t := unit(d,target)
		if not t or t.to_lane>=0 or t.lane!=lane or t.enemy!=(cmd=="FOCUS") or target in ids:
			return battle._reject("目标无效或正在过桥")
		x = t.x
	elif cmd not in STANDING or x<C.GATE_X or x>C.DROP_MAX:
		return battle._reject("请选城门与敌营之间")
	if cmd=="HOLD" and not battle._controlled(lane,x):
		return battle._reject("驻守需在己控区")
	var bell: bool = Relics.has_relic(d.city,"soul_bell") and not d.roguelike.battle_used.has("soul_bell")
	var eta := 0.0
	var moving := []
	var crossing := []
	var left := 0
	var origin := {}
	for u in d.units:
		if u.uid in ids:
			origin[u.lane] = true
	for u in d.units:
		if u.enemy:
			continue
		if u.uid not in ids:
			if origin.has(u.lane):
				left += 1
			continue
		var dest := x
		if cmd in ["MOVE","HOLD","FOLLOW"] and u.reach>C.MELEE:
			dest = maxf(C.GATE_X,x-C.REAR_GAP)
		var dist := absf(dest-u.x)
		if u.to_lane>=0 or u.root_until>d.tick or u.speed<=0 or (u.lane!=lane and u.engaged):
			continue
		if u.lane!=lane:
			var bridge: float = battle._bridge_x(u)
			var vertical := absf(u.y-C.LANE_Y[lane])
			dist = absf(u.x-bridge)+vertical/(Relics.DEFS.soul_bell.speed if bell else 1.0)+absf(dest-bridge)
			crossing.append(u.uid)
		eta = maxf(eta,dist/u.speed)
		moving.append(u.uid)
	if not moving and (ids or not id or linked):
		return battle._reject("暂无可调成员 · 接敌、定身或在途")
	return {"ok":true,"flag":id,"uids":moving,"crossing":crossing,"blocked":ids.size()-moving.size(),
		"soul_bell":bell and not crossing.is_empty(),"left":left+ids.size()-moving.size(),"eta":eta,"command":cmd,"lane":lane,"hold_x":x,"target":target}


static func issue(battle, id: int, ids: Array, cmd: String, lane: int, x: float, target := -1) -> Dictionary:
	var p := preview(battle,id,ids,cmd,lane,x,target)
	if not p.ok:
		return p
	var d: Dictionary = battle.d
	var order := {"command":cmd,"lane":lane,"hold_x":p.hold_x,"target":target}
	var seq: int = battle._record("direct",p.duplicate(true))
	if p.soul_bell:
		d.roguelike.battle_used.soul_bell = {"seq":seq,"uids":p.crossing.duplicate()}
	if id:
		# 被挡住的成员按原令行动，不能等定身解除就悄悄跟过桥。
		var old := get_flag(d.city,id)
		for row in d.units:
			if row.get("flag")==id and row.uid not in p.uids and row.to_lane<0 and not row.has("temporary"):
				row.temporary = {"command":old.command,"lane":old.lane,"hold_x":old.hold_x}
		if cmd in ["FOCUS","FOLLOW"]:
			d.links[id] = order
		else:
			d.links.erase(id)
			deploy(d.city,id,lane,p.hold_x,cmd)
	for u in d.units:
		if u.uid not in p.uids:
			continue
		if id:
			u.erase("temporary")
		else:
			u.temporary = order.duplicate()
		if u.uid in p.crossing:
			cross(battle,u,lane,seq)
	battle._update_lines()
	return p


static func cross(battle,u: Dictionary,lane: int,seq: int) -> void:
	u.to_lane = lane
	u.bridge_x = battle._bridge_x(u)
	u.transfer_seq = seq
	battle._end_fog(u)


static func recall(d: Dictionary,lane: int) -> void:
	for f in d.city.flags:
		if f.lane==lane:
			f.command = "LANE"
			d.links.erase(f.id)
	for u in d.units:
		if not u.enemy and u.lane==lane and u.to_lane<0:
			u.erase("temporary")
			var f := get_flag(d.city,u.get("flag",0))
			if f and f.lane!=lane:
				u.temporary = {"command":"LANE","lane":lane,"hold_x":C.NEAR_END}


# 临时令 > 军旗跟踪 > 常令 > 整路。已经起步的跨桥不被后续指令截断。
static func resolve(battle,u: Dictionary,by_id: Dictionary) -> Dictionary:
	var d: Dictionary = battle.d
	var lane: Dictionary = d.lanes[u.lane]
	if u.to_lane>=0:
		return lane
	var id: int = u.get("flag",0)
	var f := get_flag(d.city,id)
	var task: Dictionary = f if f else lane
	for order in [u.get("temporary",{}),d.links.get(id,{})]:
		if not order:
			continue
		if order.command in ["FOCUS","FOLLOW"]:
			var t: Dictionary = by_id.get(order.target,{})
			if not t or t.lane!=order.lane or t.to_lane>=0:
				if u.get("temporary",{})==order:
					u.erase("temporary")
				else:
					d.links.erase(id)
				battle._emit("target_lost",{"uid":u.uid})
				continue
			task = {"command":order.command,"lane":t.lane,"hold_x":t.x,"target":t.uid}
		else:
			task = order
		break
	if task.get("lane",u.lane)!=u.lane:
		if not u.engaged and d.tick>=u.root_until:
			cross(battle,u,task.lane,-1)
		return lane
	if task.command=="LANE":
		task = lane
	var x: float = task.hold_x
	if task.command=="FOLLOW":
		x -= C.ROW_GAP
	if task.command in ["FOLLOW","HOLD","MOVE"] and u.reach>C.MELEE:
		x -= C.REAR_GAP
	if u.get("joining",false) and (u.engaged or absf(u.x-clampf(x,C.GATE_X,C.CAMP_X))<=C.ROW_GAP \
			or task.command=="ATTACK" and u.x>=lane.front_x-C.ROW_GAP or task.command=="RETREAT" and u.x<=C.GATE_X+C.ROW_GAP):
		u.joining = false
	return {"command":task.command,"hold_x":x,"target":task.get("target",-1)}
