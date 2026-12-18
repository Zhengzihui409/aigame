extends RefCounted
const M = preload("res://army/data/field_map.gd")
## 规则 13。战术只改变进场后的意图，不改派兵表、兵种属性或路线。
const C = preload("res://army/data/config.gd")
const Flags = preload("res://army/sim/army_flags.gd")


static func init(d: Dictionary) -> void:
	d.skill = {"used":false,"pending":{},"target":{},"until":0,"raid_warned":false}


static func _shape(lord: String, t: Dictionary, field := false) -> bool:
	if field:
		return M.legal(t.get("pos"))
	if lord=="warden":
		return t.get("lane") in [0,1] and t.get("x") is float and is_finite(t.x) and t.x>=C.GATE_X and t.x<=C.DROP_MAX
	return t.get("flag") is int and t.flag>0


static func valid(d: Dictionary) -> bool:
	if d.wave.get("rules_version",0)<C.TACTICS_RULES:
		return not d.has("skill")
	var s = d.get("skill")
	if not s is Dictionary or not s.get("used") is bool or not s.get("pending") is Dictionary \
			or not s.get("target") is Dictionary or not s.get("until") is int or not s.get("raid_warned") is bool:
		return false
	var lord: String = d.city.lord_id
	if not C.LORD_SKILLS.has(lord):
		return false
	for u in d.units:
		for key in ["horn_until","stitch_until","cover","windup","prey"]:
			if u.has(key) and not u[key] is int:
				return false
	if s.used:
		return s.pending.is_empty() and _shape(lord,s.target,d.city.has("field")) and s.until>=C.LORD_SKILLS[lord].ticks \
				and s.until<d.tick+C.LORD_SKILLS[lord].ticks
	return s.until==0 and s.target.is_empty() and (s.pending.is_empty() or _shape(lord,s.pending,d.city.has("field")))


static func inside(u: Dictionary, t: Dictionary) -> bool:
	if u.has("intent"):
		return not u.enemy and (not u.has("deployed") or u.x>=M.GATE.x) and M.point(u).distance_to(t.pos)<=M.SKILL_RADIUS
	return not u.enemy and u.lane==t.lane and Vector2(u.x-t.x,u.y-C.LANE_Y[t.lane]).length()<=C.LORD_SKILLS.warden.radius


static func protected(d: Dictionary, u: Dictionary) -> bool:
	return d.tick<d.skill.until and d.city.lord_id=="warden" and inside(u,d.skill.target)


static func preview(d: Dictionary, t: Dictionary) -> Dictionary:
	var p := {"ok":false,"ids":[]}
	if not d.has("skill") or d.skill.used or d.skill.pending or d.result:
		return p
	var lord: String = d.city.lord_id
	if not _shape(lord,t,d.city.has("field")):
		return p
	if d.city.has("field"):
		for u in d.units:
			if inside(u,t) and (lord!="stitcher" or (u.parent_uid<0 and not u.is_summoned_minion)):
				p.ids.append(u.uid)
		p.ok = lord=="warden" or not p.ids.is_empty()
		return p
	if lord=="warden":
		if t.x>d.lanes[t.lane].control_x:
			return p
		for u in d.units:
			if inside(u,t):
				p.ids.append(u.uid)
		p.ok = true # 空地也能预先布防
	elif Flags.get_flag(d.city,t.flag):
		for u in d.units:
			# 已在队的渡桥兵仍可加速；刚出城尚未归队的援兵不追溯。
			if u.enemy or u.get("flag")!=t.flag or u.hp<=0 or u.get("joining",false):
				continue
			if lord=="stitcher" and (u.parent_uid>=0 or u.is_summoned_minion):
				continue
			p.ids.append(u.uid)
		p.ok = not p.ids.is_empty()
	return p


static func advance(b) -> void:
	var d: Dictionary = b.d
	var s: Dictionary = d.skill
	var raid := flank(d.wave)
	if raid and not s.raid_warned and raid.due_tick-d.tick<=C.SCOUT_LEAD and not raid.cancelled:
		s.raid_warned = true
		b._emit("raid_warning",{"lane":raid.lane,"pos":raid.pos} if raid.has("pos") else {"lane":raid.lane})
	if not s.pending:
		return
	var t: Dictionary = s.pending
	s.pending = {}
	var p := preview(d,t)
	if not p.ok:
		b._emit("skill_lost",{})
		return
	var lord: String = d.city.lord_id
	var spec: Dictionary = C.LORD_SKILLS[lord]
	s.used = true
	s.target = t
	s.until = d.tick+spec.ticks
	var restored := 0
	for u in d.units:
		if u.uid not in p.ids:
			continue
		if lord=="stitcher":
			restored += b.heal(u.uid,roundi(u.current_max_hp*spec.heal))
			u.stitch_until = s.until
		elif lord=="harbinger":
			u.horn_until = s.until
	b._emit("lord_skill",{"lord":lord,"target":t.duplicate(),"ids":p.ids,"restored":restored})


static func flank(w: Dictionary) -> Dictionary:
	if w.get("template_id")=="feint_strike":
		for row in w.plan:
			if row.lane!=w.plan[0].lane:
				return row
	return {}


static func forecast(w: Dictionary, tick: int) -> Dictionary:
	var raid := flank(w)
	if raid and not raid.cancelled and (raid.actual_tick<0 or tick<=raid.actual_tick+C.RAID_RALLY):
		return {"row":raid,"name":"突袭"}
	for row in w.plan:
		if row.actual_tick>=0 or row.cancelled:
			continue
		if row.kind.begins_with("boss_"):
			return {"row":row,"name":"首领"}
		if row.kind=="wolf":
			return {"row":row,"name":"狼群"}
		if row.kind in ["archer","enemy_mage"]:
			for front in w.plan:
				if front.kind=="armored" and front.lane==row.lane and front.plan_tick<=row.plan_tick:
					return {"row":row,"name":"盾阵"}
	return {}


# 锁定的猎物必须是前方第一名可见远程兵。每步复查，补位或接敌立即中断。
static func aim(b,u: Dictionary,nearest: Dictionary,allies: Array,by_id: Dictionary) -> Dictionary:
	# 有护卫时跟射前排接战目标，不能越过射程。失去掩护立即恢复普通索敌。
	if u.kind in ["archer","enemy_mage"]:
		var guard: Dictionary = by_id.get(u.get("cover",-1),{})
		if not guard:
			u.erase("cover")
			for v in b.d.units:
				if v.enemy and v.lane==u.lane and v.kind=="armored" and v.x<=u.x and (not guard or v.x>guard.x):
					guard = v
			if guard:
				u.cover = guard.uid
		if guard and guard.engaged:
			var victim: Dictionary = by_id.get(guard.target,{})
			if victim and victim.lane==u.lane and Vector2(victim.x-u.x,victim.y-u.y).length()<=u.reach:
				return victim
	# 牵制路的远程兵优先协助接敌的同伴，不能凭空扩大射程。
	var raid := flank(b.d.wave)
	if raid and u.lane!=raid.lane and u.reach>C.MELEE and not u.is_boss and b.d.tick<raid.due_tick:
		for v in b.d.units:
			if v.enemy and v.lane==u.lane and v.engaged and by_id.has(v.target):
				var victim: Dictionary = by_id[v.target]
				if victim.lane==u.lane and Vector2(victim.x-u.x,victim.y-u.y).length()<=u.reach:
					return victim
	if u.kind!="wolf":
		return nearest
	var prey := {}
	for v in allies:
		if v.lane==u.lane and v.to_lane<0 and v.x<=u.x and (not prey or v.x>prey.x or v.x==prey.x and v.reach<=C.MELEE):
			prey = v
	if not prey or prey.reach<=C.MELEE or u.x-prey.x<C.MELEE or u.get("prey",prey.uid)!=prey.uid \
			or (nearest and Vector2(nearest.x-u.x,nearest.y-u.y).length()<=u.reach):
		u.erase("windup")
		u.erase("prey")
		return nearest
	if not u.has("prey") and u.x-prey.x>C.POUNCE_MIN_X:
		u.prey = prey.uid
		u.windup = b.d.tick+C.POUNCE_WINDUP
		b._emit("wolf_ready",{"uid":u.uid,"lane":u.lane,"target":prey.uid})
	return by_id.get(u.get("prey",-1),nearest)


static func formation(d: Dictionary,u: Dictionary,goal: float,by_id: Dictionary) -> float:
	var raid := flank(d.wave)
	if raid and not u.is_boss and u.lane==raid.lane and raid.actual_tick>=0 and d.tick<raid.actual_tick+C.RAID_RALLY:
		# 侧翼首批在营前集结，等后续批次靠拢再一同压进。
		return maxf(goal,C.BARRACKS_X-C.ROW_GAP)
	if u.kind=="armored":
		# 收拢同路盾列，领头者短暂停步让同批受阻者跟上。
		for guard in d.units:
			if guard.batch_id==u.batch_id and guard.kind=="armored" and guard.x>u.x+C.ROW_GAP:
				return u.x
	if u.kind=="wolf" and d.tick<u.get("windup",0):
		return u.x
	if u.kind not in ["archer","enemy_mage"]:
		return goal
	var guard: Dictionary = by_id.get(u.get("cover",-1),{})
	return minf(C.BARRACKS_X,maxf(goal,guard.x+C.SCREEN_GAP)) if guard else goal


# 号角不让 MOVE / 集火的加速步越过阻挡，保持退路和横向渡桥。
static func intercept(u: Dictionary, target: Dictionary, enemies: Array, goal: float) -> Dictionary:
	var end: float = u.bridge_x if u.to_lane>=0 else goal
	if end<=u.x:
		return target
	var first := target
	for v in enemies:
		if v.to_lane>=0 or v.lane!=u.lane or v.x<u.x or v.x>end:
			continue
		if v.x-u.x<=C.MELEE and (not first or first.x>v.x):
			first = v
	return first


static func limit_stride(u: Dictionary, enemies: Array, goal: float, stride: float) -> float:
	var end: float = u.bridge_x if u.to_lane>=0 else goal
	if end>u.x:
		for v in enemies:
			if v.to_lane<0 and v.lane==u.lane and v.x>=u.x:
				stride = minf(stride,maxf(0,v.x-u.x-C.MELEE*.5))
	return stride
