extends RefCounted
## 规则 14。编制只存卡实例和人数。每名士兵仅在库存、街道、门内、场上之一。
const Units = preload("res://army/data/units.gd")
const LIMIT := 4


static func find(city: Dictionary, id: int) -> Dictionary:
	for t in city.field.teams:
		if t.id == id:
			return t
	return {}


static func _add(counts: Dictionary, id: String, count: int) -> void:
	counts[id] = counts.get(id,0) + count


static func _size(counts: Dictionary) -> int:
	var n := 0
	for id in counts:
		n += counts[id]
	return n


static func _valid_targets(city: Dictionary, targets: Variant) -> bool:
	if not targets is Dictionary or not targets:
		return false
	for key in targets:
		if not key is String or (key != "" and key not in city.cards) or not targets[key] is int or targets[key] < 1 or targets[key] > 2147483647:
			return false
	return true


static func valid(city: Dictionary) -> bool:
	var f: Dictionary = city.field
	if f.teams.size() > LIMIT or not f.get("next_team",1) is int or f.get("next_team",1) < 1:
		return false
	var ids := {}
	var stars := 0
	for t in f.teams:
		if not t is Dictionary or t.size() != 4 or not t.get("id") is int or t.id <= 0 or t.id >= f.get("next_team",1) or ids.has(t.id) \
				or not t.get("auto") is bool or not t.get("star") is bool or not _valid_targets(city,t.get("targets")):
			return false
		ids[t.id] = true
		stars += int(t.star)
	return stars <= 1


static func fusion(city: Dictionary, base: String, material: String, product: String) -> Array:
	var changes := []
	for t in city.field.teams:
		var changed: int = t.targets.get(base,0)
		var emptied: int = t.targets.get(material,0)
		if changed or emptied:
			var after: Dictionary = t.targets.duplicate()
			if changed:
				after.erase(base)
				after[product] = changed
			if emptied:
				after.erase(material)
				_add(after,"",emptied)
			changes.append({"team":t.id,"changed":changed,"emptied":emptied,"targets":after})
	return changes


static func _members(d: Dictionary, team: int) -> Array:
	var members := []
	for u in d.units:
		if u.team == team:
			members.append(u)
	return members


# 每次从真实归属重建人数，不缓存死亡、不靠画面回调补兵。
static func tally(d: Dictionary, team: int) -> Dictionary:
	var detail := {"ids":[],"arrived":0,"assembly":0,"en_route":0,"occupied":{},"waiting":true}
	if not d:
		return detail
	var joining := 0
	for u in _members(d,team):
		if u.get("assembly")=="ready":
			detail.assembly += 1
		elif u.has("assembly"):
			detail.en_route += 1
		else:
			detail.ids.append(u.uid)
			if u.has("deployed") and u.intent.get("joining",false):
				joining += 1
		_add(detail.occupied,u.id,1)
	for row in d.supply.get("assembly",[]):
		if row.team == team:
			detail.assembly += row.count
			_add(detail.occupied,row.card_id,row.count)
	for row in d.supply.marches:
		if row.get("team",0) == team:
			detail.en_route += row.count
			_add(detail.occupied,row.card_id,row.count)
	detail.waiting = detail.ids.is_empty()
	detail.arrived = detail.ids.size() + detail.assembly - joining
	detail.en_route += joining
	return detail


static func _fits(occupied: Dictionary, targets: Dictionary) -> bool:
	for key in occupied:
		if occupied[key] > targets.get(key,0):
			return false
	return true


static func decorate(city: Dictionary, d := {}) -> void:
	for t in city.field.teams:
		t.merge(tally(d,t.id))
		t.total = _size(t.targets)
		t.cards = []
		t.missing = {}
		t.unavailable = []
		t.pos = city.field.gate
		if city.field.has("wall_x") and not t.ids:
			t.pos = _center(city,t.id)
			if d and t.assembly:
				var ready := _members(d,t.id).filter(func(u): return u.get("assembly")=="ready")
				t.pos = Vector2(ready[0].x,ready[0].y)
		if t.ids:
			t.pos = Vector2.ZERO
			for u in _members(d,t.id):
				if u.has("assembly"):
					continue
				t.pos += Vector2(u.x,u.y)
			t.pos /= t.ids.size()
		for id in t.targets:
			if id:
				var card: Dictionary = city.cards[id]
				t.cards.append({"id":id,"kind":card.kind,"organs":[Units.DEFS[card.kind].native] + card.grafts.keys()})
			var need: int = t.targets[id] - t.occupied.get(id,0)
			if need > 0:
				t.missing[id] = need
				if not id or not city.barracks.any(func(camp): return camp.card_id == id and camp.policy != "stop" or camp.get("ready",{}).get(id,0)>0):
					t.unavailable.append(id)


static func _reject(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}


static func _real(city: Dictionary, u: Dictionary) -> bool:
	if u.get("enemy",true) or u.get("parent_uid",0) >= 0 or u.get("is_summoned_minion",true) or u.get("id") not in city.cards:
		return false
	var card: Dictionary = city.cards[u.id]
	return u.get("kind") == card.kind and u.get("organs") == [Units.DEFS[card.kind].native] + card.grafts.keys()


static func preview(city: Dictionary, o: Dictionary, battle = null) -> Dictionary:
	var d: Dictionary = battle.d if battle else {}
	var op: String = o.op
	var id = o.get("team",0)
	if not id is int:
		return _reject("请选择队伍")
	var t := find(city,id)
	var p := {"ok":true,"reason":"","ids":[],"cost":0,"ticks":0,"path":[],"team":id}
	if op == "team_save":
		if city.field.teams.size() >= LIMIT:
			return _reject("已有四队")
		p.team = city.field.get("next_team",1)
	elif not t:
		return _reject("请选择队伍")
	var now := tally(d,id) if t else {}
	match op:
		"team_save","team_update":
			if not battle or not o.get("ids") is Array or not o.ids:
				return _reject("请选择场上的士兵")
			p.targets = {}
			for u in d.units:
				if u.uid not in o.ids:
					continue
				if not _real(city,u):
					return _reject("只能编入自己的常备兵")
				if u.team and (op == "team_save" or u.team != id):
					return _reject("请先让士兵退出原队")
				_add(p.targets,u.id,1)
				p.ids.append(u.uid)
			if p.ids.size() != o.ids.size():
				return _reject("请重新选兵")
			if t and p.targets == t.targets and p.ids == now.ids:
				return _reject("编队没有变化")
		"team_plan":
			if not _valid_targets(city,o.get("targets")) or not _fits(now.occupied,o.targets):
				return _reject("请保留已到队和在途士兵的名额")
			if t.targets == o.targets:
				return _reject("编队没有变化")
			p.targets = o.targets.duplicate()
		"team_star","team_auto":
			if not o.get("enabled") is bool or t[op.trim_prefix("team_")] == o.enabled:
				return _reject("设置没有变化")
		"team_depart":
			if not battle or not now.waiting or not now.assembly:
				return _reject("城门内还没有人等候")
			if not city.field.has("wall_x") and not battle.Combat.landings(d,battle.M.GATE,now.assembly):
				return _reject("城门前没有空位")
			p.count = now.assembly
		"team_reinforce":
			var slot = o.get("slot")
			var card = o.get("card_id")
			var count = o.get("count")
			if not battle or not slot is int or slot < 0 or slot >= city.barracks.size() or not count is int or count < 1 or not card is String:
				return _reject("请选择储兵")
			if count > t.targets.get(card,0)-now.occupied.get(card,0):
				return _reject("队里没有对应的空位")
			if count > city.barracks[slot].stock.get(card,0)-battle.Supply.locked(d,slot,card):
				return _reject("储兵不足")
			p.ticket = d.supply.ticket
			p.ticks = battle.C.COURTYARD_TICKS
			if city.field.has("wall_x"):
				var goal := _center(city,t.id)
				if now.ids:
					goal = battle.M.point(leader(_members(d,t.id)))
				p.path = battle.M.route(city.field,city.field.origins[slot],goal)
				p.ticks = battle.Field.march_ticks(city,card,p.path)
			p.count = count
		"team_disband":
			pass
		_:
			return _reject("请选择编队操作")
	if t:
		p.released = now.assembly + now.en_route if op in ["team_update","team_disband"] else 0
	return p


static func apply(city: Dictionary, o: Dictionary, p: Dictionary, battle = null) -> void:
	var t := find(city,p.team)
	match o.op:
		"team_save":
			t = {"id":p.team,"auto":true,"star":false,"targets":p.targets.duplicate()}
			city.field.next_team = p.team + 1
			city.field.teams.append(t)
		"team_update","team_disband":
			if battle:
				_release(battle,t.id)
			if o.op == "team_disband":
				city.field.teams.erase(t)
			else:
				t.targets = p.targets.duplicate()
		"team_plan":
			t.targets = p.targets.duplicate()
		"team_star":
			if o.enabled:
				for other in city.field.teams:
					other.star = false
			t.star = o.enabled
		"team_auto":
			t.auto = o.enabled
		"team_depart":
			depart(battle,t.id)
		"team_reinforce":
			battle.d.supply.ticket += 1
			send(battle,o.slot,o.card_id,o.count,t.id)
	if o.op in ["team_save","team_update"]:
		for u in battle.d.units:
			if u.uid in p.ids:
				u.team = t.id


static func _release(battle, id: int) -> void:
	var d: Dictionary = battle.d
	for u in _members(d,id):
		u.team = 0
		if u.has("assembly"):
			_return_to_camp_order(battle,u)
		u.erase("assembly")
		u.intent.erase("joining")
	for row in d.supply.marches:
		if row.get("team",0) == id:
			row.erase("team")
	# 已到门内的按本营行为出门，不能塞回已满的兵营，也不丢弃。
	for row in d.supply.get("assembly",[]).duplicate():
		if row.team == id:
			d.supply.assembly.erase(row)
			row.erase("team")
			row.next_tick = d.tick
			d.supply.marches.push_front(row)


static func send(battle, slot: int, card: String, count: int, id: int) -> void:
	var d: Dictionary = battle.d
	var camp: Dictionary = d.city.barracks[slot]
	battle.Supply.take(camp,card,count)
	# 同拍同营同队合并，保留首批提灯效果与批次计数。
	var marches: Array = d.supply.marches
	if marches:
		var last: Dictionary = marches.back()
		if last.get("team",0) == id and last.slot == slot and last.card_id == card and last.next_tick == (d.tick if d.city.field.has("wall_x") else d.tick + battle.C.COURTYARD_TICKS):
			last.count += count
			return
	battle.Supply.march(d,slot,card,camp.lane,count)
	d.supply.marches.back().team = id


# 缺口相同时从上一次接兵的下一队开始。每次派出后重算，未匹配的储备留在原营。
static func allocate(battle) -> void:
	var d: Dictionary = battle.d
	var teams: Array = d.city.field.teams
	if not teams:
		return
	# This pass only adds marches. Recount once per eligible team, then reserve each seat immediately.
	var counts := {}
	for slot in d.city.barracks.size():
		var camp: Dictionary = d.city.barracks[slot]
		for key in camp.stock.keys():
			var available: int = camp.stock[key] - battle.Supply.locked(d,slot,key)
			for n in available:
				var pick := 0
				var best := 0
				var last := teams.find_custom(func(t): return t.id == d.supply.get("last_team",0))
				for i in teams.size():
					var t: Dictionary = teams[(last+1+i)%teams.size()]
					if not t.auto or not t.targets.has(key):
						continue
					if not counts.has(t.id):
						counts[t.id] = tally(d,t.id).occupied
					var occupied: Dictionary = counts[t.id]
					if occupied.get(key,0) >= t.targets[key]:
						continue
					var need := _size(t.targets) - _size(occupied)
					if not pick or t.star or need < best:
						pick = t.id
						best = need
					if t.star:
						break
				if not pick:
					break
				send(battle,slot,key,1,pick)
				_add(counts[pick],key,1)
				d.supply.last_team = pick


static func _center(city: Dictionary, id: int) -> Vector2:
	return Vector2(-46,430+city.field.teams.find(find(city,id))*136)


# 规则 16 从离营到出击只有一个 uid。到队看实际脚点，不能把在途兵算成待发兵。
static func enlist(battle, fresh: Array, id: int) -> void:
	var d: Dictionary = battle.d
	var veterans := _members(d,id).filter(func(u): return not u.has("assembly"))
	var center := _center(d.city,id)
	for u in fresh:
		u.team = id
		if veterans:
			var lead := leader(veterans)
			battle.Field.assign([u],"follow",battle.M.point(lead),lead.uid)
			u.intent.joining = true
		else:
			u.assembly = "walking"
			var seat: Vector2 = battle.Combat._watch_slot(d,center,false)
			battle.Field.assign([u],"rally",seat)


static func _street_muster(battle) -> void:
	var d: Dictionary = battle.d
	for t in d.city.field.teams:
		var ready := 0
		var active := false
		for u in _members(d,t.id):
			if not u.has("assembly"):
				active = true
			else:
				var foot: Vector2 = battle.M.point(u)
				# 同队前排已挡住预留站位时，直接在队列边缘站定，不穿人或换身份。
				if u.queue>=6 and foot.distance_to(u.intent.slot)<3*battle.M.PITCH and battle.M.visible(d.city.field,foot,u.intent.slot):
					u.intent.slot = foot
				if foot.distance_to(u.intent.slot)<=battle.Combat.ARRIVE:
					u.assembly = "ready"
					ready += 1
		if ready and (active or ready==_size(t.targets)):
			depart(battle,t.id)


static func _return_to_camp_order(battle, u: Dictionary) -> void:
	var d: Dictionary = battle.d
	var source: String = d.batches[u.batch_id].instance_id
	for camp in d.city.barracks:
		if camp.instance_id==source:
			battle.Combat.stance(d,u,camp.behavior,camp.pos)
			if u.intent.op=="attack":
				u.intent.group = -u.team
			break


static func _release_street(battle, id: int) -> void:
	var d: Dictionary = battle.d
	var members := _members(d,id)
	var veterans := members.filter(func(u): return not u.has("assembly"))
	var fresh := []
	for u in members:
		if u.get("assembly")=="ready":
			u.erase("assembly")
			fresh.append(u)
			if not veterans:
				_return_to_camp_order(battle,u)
	var lead := leader(veterans if veterans else fresh)
	for u in members:
		if u.has("assembly") or (veterans and u in fresh):
			u.erase("assembly")
			battle.Field.assign([u],"follow",battle.M.point(lead),lead.uid)
			u.intent.joining = true


static func muster(battle) -> void:
	var d: Dictionary = battle.d
	if d.city.field.has("wall_x"):
		_street_muster(battle)
		return
	if not d.supply.get("assembly",[]):
		return
	for t in d.city.field.teams:
		var now := tally(d,t.id)
		if now.assembly and (now.ids or now.arrived == _size(t.targets)) and battle.Combat.landings(d,battle.M.GATE,now.assembly):
			depart(battle,t.id)


static func depart(battle, id: int) -> void:
	var d: Dictionary = battle.d
	if d.city.field.has("wall_x"):
		_release_street(battle,id)
		return
	var veterans := _members(d,id)
	var fresh := []
	for row in d.supply.assembly.duplicate():
		if row.team != id:
			continue
		d.supply.assembly.erase(row)
		battle._depart_batch(row.card_id,row.lane,battle.C.GATE_X,"auto",row.count,row.instance_id,0,row)
		for u in d.units.slice(-row.count):
			u.team = id
			fresh.append(u)
	if veterans:
		var lead := leader(veterans)
		battle.Field.assign(fresh,"follow",battle.M.point(lead),lead.uid)
		for u in fresh:
			u.intent.joining = true
	else:
		# 不覆盖不同兵营的集结点。相同进攻目标共享行军节奏。
		for u in fresh:
			if u.intent.op == "attack":
				u.intent.group = -id


# 追随仍在执行主力命令的老兵，少数临时转派不改变编制。
static func leader(members: Array) -> Dictionary:
	var votes := {}
	var best := {}
	var count := 0
	for u in members:
		if u.intent.get("joining",false):
			continue
		var key: int = u.intent.group
		votes[key] = votes.get(key,0)+1
		if votes[key] > count:
			best = u
			count = votes[key]
	return best if best else members[0]


static func regroup(battle, u: Dictionary, by_id: Dictionary) -> void:
	var d: Dictionary = battle.d
	var i: Dictionary = u.intent
	var lead: Dictionary = by_id.get(i.target,{})
	if not lead or lead.team != u.team or lead.intent.get("joining",false):
		lead = leader(_members(d,u.team))
		if lead.uid == u.uid:
			battle.Field.assign([u],"hold",battle.M.point(u))
			return
		i.target = lead.uid
	if battle.M.point(u).distance_to(battle.M.point(lead)) > battle.C.SCREEN_GAP + battle.M.PITCH:
		return
	var goal: Dictionary = lead.intent
	if goal.op == "follow" and goal.target == u.uid:
		battle.Field.assign([u],"hold",battle.M.point(u))
		return
	battle.Field.assign([u],goal.op,goal.pos,goal.target,goal.group)
	if goal.op in ["rally","hold","move","attack_move","retreat"]:
		u.intent.slot = battle.Combat._watch_slot(d,goal.pos,u.reach > battle.C.MELEE)


# 全波已产人数 = 未派库存（含传送锁定）+ 城内行军 + 等候 + 历史出城（含死亡）。
static func ledger(d: Dictionary) -> Dictionary:
	var counted := {}
	for camp in d.city.barracks:
		for key in camp.stock:
			_add(counted,key,camp.stock[key])
	for row in d.supply.marches + d.supply.get("assembly",[]):
		_add(counted,row.card_id,row.count)
	for batch in d.batches:
		if batch.source != "enemy" and batch.card_id:
			_add(counted,batch.card_id,batch.count)
	return counted


static func valid_battle(d: Dictionary) -> bool:
	var s: Dictionary = d.supply
	if d.city.field.has("wall_x") and s.get("assembly",[]):
		return false
	if not s.get("assembly",[]) is Array or not s.get("last_team",0) is int or not d.get("batches") is Array:
		return false
	if d.result and (s.get("assembly",[]) or s.marches or d.units):
		return false
	for row in s.get("assembly",[]):
		if not row is Dictionary or row.size() != 7 or not row.get("team") is int or not find(d.city,row.team) or not row.get("slot") is int \
				or row.slot < 0 or row.slot >= d.city.barracks.size() or row.get("instance_id") != d.city.barracks[row.slot].instance_id \
				or row.get("card_id") not in d.city.cards or not row.get("count") is int or row.count < 1 or row.get("lane") not in [0,1] \
				or not row.get("next_tick") is int or row.next_tick < 0 or row.next_tick >= d.tick:
			return false
	for row in s.marches:
		if row.has("team") and (row.size() != 7 or not row.team is int or not find(d.city,row.team) or row.has("pos")):
			return false
	for batch in d.batches:
		if not batch is Dictionary or not batch.get("card_id") is String or batch.get("source") not in ["enemy","auto","active"] or not batch.get("count") is int or batch.count < 1:
			return false
	var living := {}
	for u in d.units:
		if u.team and (not find(d.city,u.team) or not _real(d.city,u)):
			return false
		if u.intent.get("joining",false) and (not u.team or u.intent.op != "follow" or u.intent.target == u.uid):
			return false
		if u.get("enemy",true) or u.get("is_summoned_minion",false) or not u.get("id",""):
			continue
		if not u.get("batch_id") is int or u.batch_id < 0 or u.batch_id >= d.batches.size() or not _real(d.city,u):
			return false
		var batch: Dictionary = d.batches[u.batch_id]
		living[u.batch_id] = living.get(u.batch_id,0)+1
		if batch.card_id != u.id or batch.source == "enemy" or living[u.batch_id] > batch.count:
			return false
	if d.city.field.has("wall_x") and not d.result:
		for j in d.batches.size():
			var batch: Dictionary = d.batches[j]
			if batch.source!="enemy" and (not batch.get("lost") is int or batch.lost<0 or living.get(j,0)+batch.lost!=batch.count):
				return false
	for t in d.city.field.teams:
		if not _fits(tally(d,t.id).occupied,t.targets):
			return false
	if not s.has("made"):
		return not d.city.field.has("next_team") and not d.city.field.teams and not s.get("assembly",[])
	if not s.made is Dictionary or (not d.result and ledger(d) != s.made):
		return false
	var batches := 0
	for id in s.made:
		if id not in d.city.cards or not s.made[id] is int or s.made[id] <= 0:
			return false
		var size: int = Units.DEFS[d.city.cards[id].kind].batch
		if s.made[id] % size:
			return false
		batches += int(s.made[id]/float(size))
	return batches == d.report.free_batches + d.report.paid_batches
