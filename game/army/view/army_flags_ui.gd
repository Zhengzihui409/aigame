extends RefCounted
const C = preload("res://army/data/config.gd")
const Flags = preload("res://army/sim/army_flags.gd")
const Ink = preload("res://army/view/army_ink.gd")
const Units = preload("res://army/data/units.gd")
const COLORS := [Color("477385"),Color("72618b"),Color("907342"),Color("8e4854")]
const MODES := {"auto":"自动补员","pause":"暂停补员","feed":"持续增兵","manual":"手动补员"}
const ORDERS := {"LANE":"随路","MOVE":"移动","ATTACK":"进攻","RETREAT":"撤退","HOLD":"驻守","FOLLOW":"跟随","FOCUS":"集火"}
var flag := 0
var ids := []
var pool := []
var index := 0
var mode := ""
var stroke := PackedVector2Array()
var gesture := ""
var aimed := -1


func cancel() -> void:
	gesture = ""
	aimed = -1
	stroke.clear()
	mode = ""


func clear() -> void:
	cancel()
	flag = 0
	ids = []
	pool = []
	index = 0


func selected(v: Dictionary) -> Array:
	return Flags.members(v,flag) if flag else ids


func begin(u, action: String) -> void:
	if action=="ground" and mode in ["circle","pick","HOLD","MOVE"]:
		gesture = mode
		stroke = PackedVector2Array([u.origin])
		u.begin_precision(gesture)
		if gesture=="MOVE":
			aimed = u.unit_at(u.origin).get("uid",-1)


func motion(u) -> bool:
	if u.pressed.begins_with("banner/"):
		if gesture=="":
			clear()
			flag = int(u.pressed.get_slice("/",1))
			gesture = "MOVE"
			u.begin_precision("flag")
	if u.phase==u.BATTLE and gesture=="MOVE":
		aimed = u.unit_at(u.pointer).get("uid",-1)
	if gesture=="circle" and stroke[-1].distance_to(u.pointer)>4:
		stroke.append(u.pointer)
	return gesture!=""


func _point(u,lane: int,x: float) -> Vector2:
	return u.stage.to_global(u.stage.world_to_screen(Vector2(x,C.LANE_Y[lane])))


func _drop(u) -> Dictionary:
	var pos: Vector2 = u.pointer
	var x: float = u.world_x(pos)
	var lane: int = u.stage.pick_lane(u._local(pos))
	var cmd := gesture
	var target := -1
	if pos.y<65 or pos.y>=612 or u.hit(pos)!="ground":
		return {"ok":false,"reason":"松手取消"}
	if u.phase==u.BATTLE and gesture=="MOVE":
		var t: Dictionary = u.unit_at(pos)
		if aimed>=0 and t.get("uid",-1)!=aimed:
			return {"ok":false,"reason":"目标已移动 · 松手取消"}
		if t:
			cmd = "FOCUS" if t.enemy else "FOLLOW"
			target = t.uid
			lane = t.lane
			x = t.x
		elif lane>=0 and x<=C.DROP_MIN:
			cmd = "RETREAT"
			x = C.GATE_X
	if u.phase==u.PREP:
		if lane<0 or x<C.GATE_X or x>C.DROP_MAX:
			return {"ok":false,"reason":"请选城门与敌营之间"}
		return {"ok":true,"command":"MOVE","lane":lane,"hold_x":x,"target":-1}
	return Flags.preview(u.battle,flag,ids,cmd,lane,x,target)


func release(u, canceled: bool) -> void:
	u.end_precision()
	if not canceled:
		match gesture:
			"circle":
				var picked := []
				if stroke.size()>=3:
					for row in u.view.units:
						var p: Vector2 = u.stage.unit_center(row.uid)
						if not row.enemy and Geometry2D.is_point_in_polygon(p,stroke):
							picked.append(row.uid)
				if picked:
					_set_ids(picked)
				else:
					u.tell("圈内没有己方部队")
			"pick":
				var t: Dictionary = u.unit_at(u.pointer)
				if t and not t.enemy:
					var picked := selected(u.view).duplicate()
					if t.uid in picked:
						picked.erase(t.uid)
					else:
						picked.append(t.uid)
					_set_ids(picked)
				else:
					u.tell("请选择己方部队")
			_:
				var p := _drop(u)
				if not p.ok:
					u.tell(p.reason)
				elif u.phase==u.PREP:
					if Flags.deploy(u.prep,flag,p.lane,p.hold_x):
						u.save_run()
				else:
					_issue(u,p.command,p.lane,p.hold_x,p.target)
	cancel()
	u.refresh()
	u._trace("flag_release")


func _set_ids(chosen: Array) -> void:
	flag = 0
	ids = chosen
	pool = chosen.duplicate()
	index = 0


func _issue(u,cmd: String,lane: int,x: float,target := -1) -> void:
	var p := Flags.issue(u.battle,flag,ids,cmd,lane,x,target)
	if p.ok:
		u.tell("%s · %d人    受阻 %d"%[ORDERS[cmd],p.uids.size(),p.blocked])
		u.save_run()
		clear()
	else:
		u.tell(p.reason)


func ground(u,pos: Vector2) -> bool:
	if u.hud.mode or u.hud.menu or u.hud.legend or u.city.open() or u.hud.lane>=0 or u.battle.paused:
		return false
	var t: Dictionary = u.unit_at(pos)
	if t and not t.enemy:
		clear()
		_set_ids([t.uid])
		return true
	if flag or ids:
		clear()
		return true
	return false


func _groups(v: Dictionary) -> Dictionary:
	var groups := {}
	for row in v.units:
		if row.uid in pool:
			groups.get_or_add(Flags.key(row),[]).append(row.uid)
	return groups


func act(u,action: String) -> void:
	var arg := action.get_slice("/",1)
	var n := arg.to_int()
	var s: Dictionary = u.prep
	var f := Flags.get_flag(s,flag)
	match action.get_slice("/",0):
		"banner":
			var old := flag
			clear()
			flag = 0 if old==n else n
			u.hud.cancel()
			u.hud.lane = -1
			u.city.close()
		"team":
			mode = arg
			match arg:
				"close": clear()
				"split":
					if flag:
						_set_ids(selected(u.view))
					mode = "split"
				"next":
					index += 1
					mode = "split"
				"ATTACK","RETREAT","LANE":
					var lane: int = f.lane if f else Flags.unit(u.view,ids.front()).get("lane",0)
					if u.phase==u.PREP:
						Flags.deploy(s,flag,lane,C.NEAR_END,arg)
					else:
						_issue(u,arg,lane,C.GATE_X if arg=="RETREAT" else C.DROP_MAX)
					mode = ""
				"mode":
					f.mode = Flags.MODES[(Flags.MODES.find(f.mode)+1)%Flags.MODES.size()]
					if f.mode=="auto" and not f.goal and u.phase==u.BATTLE:
						f.goal = Flags.tally(u.view,flag).total
					mode = "edit"
				"disband":
					Flags.dissolve(u.battle,flag)
					clear()
				"save_goal":
					f.goal = Flags.tally(u.view,flag).total
					mode = "edit"
				"assist":
					s.precise = not s.precise
					u.profile.d.precise = s.precise
					if not u.profile.save(u.profile_slot):
						u.tell("减速设置未保存")
					mode = ""
		"portion":
			var groups := _groups(u.view)
			if groups:
				var group: Array = groups.values()[index%groups.size()]
				for uid in group:
					if n<0 and uid in ids:
						ids.erase(uid)
						break
					elif n>0 and not uid in ids:
						ids.append(uid)
						break
		"redirect":
			var count := Flags.redirect(u.battle,flag,n)
			u.tell("改派 %d人"%count if count else "暂无可改派援兵")
			mode = "edit"
		"join":
			var p := Flags.regroup(u.battle,ids,n)
			if p.ok:
				clear()
				flag = p.id
			else:
				u.tell(p.reason)
	u.save_run()


func _ribbon(u,p: Vector2,i: int,active: bool) -> void:
	var col: Color = u.GOLD if active else u.CREAM
	var cloth := PackedVector2Array([p+Vector2(-16,-17),p+Vector2(16,-17),p+Vector2(16,18),
		p+Vector2(0,10),p+Vector2(-16,18)])
	Ink.fill(u,cloth,COLORS[i])
	Ink.line(u,p+Vector2(-20,-18),p+Vector2(20,-18),col,2)
	u.diamond(p+Vector2.UP*3,6,col)
	u.diamond(p+Vector2.UP*3,3,COLORS[i])


func draw(u) -> void:
	var prep: bool = u.phase==u.PREP
	var s: Dictionary = u.prep if prep else u.view.city
	if not s.has("flags") or u.confirm_reset:
		return
	if prep:
		if u.is_in_city() or not u.workshop.can_pan(u):
			return
	elif u.hud.legend or u.hud.menu or u.city.open() or u.hud.mode or u.hud.inspected:
		return
	for i in s.flags.size():
		var f: Dictionary = s.flags[i]
		var active: bool = f.id==flag
		if prep:
			var p := _point(u,f.lane,f.hold_x)
			if p.x<0 or p.x>u.width:
				continue
			var mark := p+Vector2(0,-52)
			mark.x = clampf(mark.x,150,u.width-32)
			var bounds := Rect2(mark-Vector2(28,27),Vector2(56,56))
			var offset := 0
			while u.regions.values().any(func(rect):return rect.intersects(bounds)) and offset<18:
				offset += 1
				bounds.position.x = mark.x-28+60*ceili(offset*.5)*(1 if offset%2 else -1)
				if bounds.position.x<120 or bounds.end.x>u.width:
					bounds.position.x = mark.x-28
			mark = bounds.position+Vector2(28,27)
			Ink.line(u,mark+Vector2(-19,-18),p+Vector2(-19,0),u.GOLD,2)
			_ribbon(u,mark,i,active)
			u.regions["banner/%d"%f.id] = Rect2(mark-Vector2(28,27),Vector2(56,56))
		else:
			var r := Rect2(u.width-631+i*79,618,73,86)
			u.hud._plate(u,r,Color("102134df"),u.GOLD if active else u.EDGE)
			_ribbon(u,r.get_center()+Vector2(0,-15),i,active)
			u.label(f.name,r.get_center().x,684,18,u.GOLD if active else u.CREAM)
			u.regions["banner/%d"%f.id] = r
	if u.hud.lane>=0:
		return
	if not prep:
		for uid in selected(u.view):
			var p: Vector2 = u.stage.unit_center(uid)
			if p.is_finite():
				u.draw_arc(p,28,0,TAU,32,u.GOLD,2,true)
	if gesture:
		_preview(u,prep)
	elif flag or ids or mode=="split":
		_controls(u,s,prep)
	elif prep:
		u.label("拖旗部署",u.width/2,166,20,u.GOLD,true)


func _preview(u,prep: bool) -> void:
	if gesture=="circle":
		if stroke.size()>=2:
			u.draw_polyline(stroke,u.GOLD,3,true)
			u.draw_dashed_line(stroke[-1],stroke[0],u.GOLD,2,8)
		return
	if gesture=="pick":
		u.draw_arc(u.pointer,32,0,TAU,36,u.GOLD,2,true)
		return
	var p := _drop(u)
	var title: String = p.get("reason","")
	if p.ok:
		var end := _point(u,p.lane,p.hold_x)
		var start := _point(u,p.lane,C.GATE_X)
		title = u.LANES[p.lane]+" · "+ORDERS[p.command]
		if not prep:
			title += "  %d人  ·  留%d  受阻%d  ·  %.1fs"%[p.uids.size(),p.left,p.blocked,p.eta]
			if p.soul_bell:
				title += " · 渡魂铃"
			if p.uids:
				var first := Flags.unit(u.view,p.uids.front())
				start = _point(u,first.lane,first.x)
				if first.lane!=p.lane:
					var bx := clampf(first.x,C.BRIDGE_LEFT,C.BRIDGE_RIGHT)
					var bridge := _point(u,first.lane,bx)
					u.draw_dashed_line(start,bridge,u.GOLD,3,10)
					start = _point(u,p.lane,bx)
					u.draw_dashed_line(bridge,start,u.GOLD,3,10)
		u.draw_dashed_line(start,end,u.GOLD,3,10)
		u.diamond(end,10,u.GOLD)
	u.panel(Rect2(u.width/2-233,81,466,48))
	u.label(title,u.width/2,105,19,u.GOLD if p.ok else u.RED)


func _controls(u,s: Dictionary,prep: bool) -> void:
	var f := Flags.get_flag(s,flag)
	var x: float = u.width/2
	var box := Rect2(x-476,80,952,114)
	if prep:
		box.position.y = 82
	var y := box.position.y
	u.panel(box,Color("0c1420f3"),u.EDGE,true)
	var title := "临时 · %d人"%ids.size()
	if f:
		title = f.name+" · "+u.LANES[f.lane]+" · "+ORDERS[f.command if prep else u.view.links.get(flag,f).command]
		if not prep:
			var t: Dictionary = f.strength
			title += "    %d%s人    在途 %d    缺 %d"%[t.present,"/%d"%t.wanted if t.wanted else "",t.coming,t.missing]
		title += "    "+MODES[f.mode]
	if f and f.goal and (prep or mode=="edit"):
		var names := []
		for k in f.goal:
			var kind: String = k.get_slice("|",0)
			var count: int = 0 if prep else f.strength.total.get(k,0)
			var missing: bool = prep and not s.barracks.any(func(b):
				return b.card_id and Flags.key(u.Battle.City.resolve_card(s,s.cards[b.card_id]))==k)
			names.append(Units.DEFS.get(kind,{}).get("name","缺员")+(" 缺源" if missing else "")+" %d/%d"%[count,f.goal[k]])
		title += "    "+"  ".join(names.slice(0,3))+(" …" if names.size()>3 else "")
	if mode in ["circle","pick","HOLD","MOVE"]:
		title = {"circle":"画圈选兵","pick":"点兵增减","HOLD":"选择己控区","MOVE":"点地移动 · 点敌集火 · 点友跟随"}[mode]
	u.label(title,x,y+25,19,u.GOLD)
	var keys := {"MOVE":"移动","HOLD":"驻守","ATTACK":"进攻","RETREAT":"撤退","pick":"点选","circle":"圈选","split":"拆分"}
	if prep:
		keys = {"LANE":"随路","ATTACK":"进攻","RETREAT":"撤退","mode":"补员方式"}
	elif mode=="split":
		_split(u,x,y)
		keys = {}
	elif mode in ["merge","redirect"]:
		var reroute := mode=="redirect"
		keys = {}
		for i in s.flags.size():
			var row: Dictionary = s.flags[i]
			if not reroute or row.id!=flag:
				u.button(("redirect/" if reroute else "join/")+str(row.id),Rect2(x-312+i*160,y+50,148,52),("改派" if reroute else "编入")+row.name)
	elif mode=="edit":
		keys = {"mode":"切换补员","save_goal":"按现员定编","LANE":"随路"}
		if Flags.redirects(u.view,flag):
			keys.redirect = "改派援兵"
		if flag>2:
			keys.ask = "解散"
	elif mode=="ask":
		keys = {"disband":"解散 · 失去编制，成员随路","edit":"返回"}
	elif flag:
		keys.edit = "编制"
	else:
		keys.merge = "并队"
		if s.flags.size()<C.FLAG_LIMIT:
			keys.new = "新队"
	if keys:
		var w := minf(315,920.0/keys.size())
		for i in keys.size():
			var k: String = keys.keys()[i]
			var action := "join/0" if k=="new" else "team/"+k
			u.button(action,Rect2(x+(-keys.size()*.5+i)*w+3,y+50,w-6,52),keys[k],"ice" if mode==k else "")
	u.button("team/close",Rect2(x+414,y+3,53,43),"×","",22)
	u.regions.team_panel = box


func _split(u,x: float,y: float) -> void:
	var groups := _groups(u.view)
	if not groups:
		return
	var k: String = groups.keys()[index%groups.size()]
	var group: Array = groups[k]
	var n := group.filter(func(id):return id in ids).size()
	var row := Flags.unit(u.view,group.front())
	u.portrait(row,Rect2(x-447,y+44,57,60))
	u.button("team/next",Rect2(x-375,y+50,169,52),row.name+("  >" if groups.size()>1 else ""))
	u.button("portion/-1",Rect2(x-190,y+50,60,52),"−")
	u.label("%d/%d"%[n,group.size()],x-76,y+75,20,u.ICE)
	u.button("portion/1",Rect2(x-20,y+50,60,52),"+")
	u.button("team/done",Rect2(x+52,y+50,105,52),"调动","ice" if ids else "off")
	u.button("team/merge",Rect2(x+165,y+50,111,52),"并队","" if ids else "off")
	if u.view.city.flags.size()<C.FLAG_LIMIT:
		u.button("join/0",Rect2(x+288,y+50,148,52),"新建军旗","gold" if ids else "off")
