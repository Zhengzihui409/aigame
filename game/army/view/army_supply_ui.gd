extends RefCounted
const City = preload("res://army/sim/army_city.gd")
const C = preload("res://army/data/config.gd")
const POLICIES := ["advance","stock","stop"]
const NAMES := ["出击","储备","停产"]
const GRADES := ["低","普通","高"]
var slot := -1
var id := ""
var count := 1
var ticket := -1
var target := -1
var flag := 0
var drop := 0.0


static func floor_at(x: float, cap: int) -> int:
	return roundi(clampf((x-279)/128,0,1)*cap)


static func meter(u, v: Dictionary) -> void:
	u.regions["floor"] = Rect2(265,4,155,53)
	var value: int = v.city.mana_floor
	if u.pressed == "floor":
		value = floor_at(u.pointer.x,v.city.mana_cap)
	var x: float = 279+128.0*value/v.city.mana_cap
	u.draw_rect(Rect2(279,45,x-279,4),u.GOLD)
	u.diamond(Vector2(x,47),7,u.GOLD)
	u.label("留%d"%value,450,29,18,u.GOLD)
	for o in v.orders:
		if o.status == "pending":
			u.button("recall/%d"%o.seq,Rect2(186,72,258,48),"撤销传送 ×%d  ·  占用%d灵"%[o.count,v.reserved],"ice")
			break


static func tray(u, v: Dictionary) -> void:
	for i in v.city.barracks.size():
		var b: Dictionary = v.city.barracks[i]
		var compact: bool = v.city.has("flags") and v.city.barracks.size()==5 and u.width<1340
		var x: int = 22+i*(122 if compact else 137)
		var r := Rect2(x,618,117 if compact else 129,86)
		var selected: bool = u.hud.supply.slot == i
		u.regions["supply/%d"%i] = r
		u.hud._plate(u,r,Color("102134"),u.GOLD if selected else u.EDGE)
		if b.card:
			u.portrait(b.card,Rect2(x+4,622,58,67),selected)
		else:
			u.icon("shield",Vector2(x+33,654),42)
		u.label("储 %d"%b.total,x+92,641,19,u.ICE)
		var line: String = b.status if b.status else NAMES[POLICIES.find(b.policy)]
		if line == "降低保留":
			line = "降保留"
		u.label(line,x+90,672,18,u.RED if line.begins_with("差") or line=="降保留" else u.CREAM)
		u.draw_rect(Rect2(x+8,695,113,3),u.EDGE)
		u.draw_rect(Rect2(x+8,695,113*b.progress,3),u.ICE)


func act(u, key: String, pos: Vector2) -> void:
	var hud = u.hud
	var battle = u.battle
	var action := key.get_slice("/",0)
	var arg := key.get_slice("/",1)
	if action == "floor":
		battle.set_floor_mana(floor_at(pos.x,u.view.city.mana_cap))
		return
	if action == "recall":
		battle.cancel_dispatch(int(arg))
		return
	if action == "supply":
		flag = 0
		var was := slot
		hud.cancel()
		hud.lane = -1
		if was != int(arg):
			slot = int(arg)
			hud.mode = "supply"
			id = ""
			count = 1
		return
	if slot < 0:
		return
	var b: Dictionary = u.view.city.barracks[slot]
	match action:
		"policy": battle.configure_supply(slot,arg,b.priority)
		"priority": battle.configure_supply(slot,b.policy,int(arg))
		"reinforce": flag = int(arg)
		"stock_card":
			id = arg
			count = 1
		"stock_count": count = clampi(count+int(arg),1,maxi(1,b.ready.get(id,0)))
		"aim":
			hud.mode = "summon"
			hud.summon = id
			target = -1
			ticket = u.view.supply.ticket
			if u.is_in_city():
				u.travel(false)
		"ground":
			if hud.mode == "supply":
				hud.cancel()
				return
			target = u.pick(pos)
			drop = u.world_x(pos)
			if target < 0:
				hud.cancel()
			else:
				var p: Dictionary = preview(u,target,drop)
				if not p.ok:
					u.tell(p.reason)
					target = -1
		"walk","land":
			var p: Dictionary = battle.issue_dispatch(ticket if action=="land" else u.view.supply.ticket,slot,id,count,
				target if action=="land" else int(arg),drop,action=="land",flag)
			if p.ok:
				hud.cancel()
				u.tell("步行 ×%d · %s"%[count,u.LANES[p.lane]] if action=="walk" else "传送 ×%d · %d灵"%[count,p.cost])
			else:
				u.tell(p.reason)


func preview(u, lane: int, x: float) -> Dictionary:
	return u.battle.preview_dispatch(slot,id,count,lane,x,true,flag)


func draw(u) -> void:
	var v: Dictionary = u.view
	if u.hud.mode == "summon":
		if target >= 0:
			var p := preview(u,target,drop)
			var x: float = u.width/2
			var caption := "%s ×%d · %d灵 · %.1fs"%[u.LANES[target],count,p.cost,p.channel_ticks*C.STEP] if p.ok else str(p.reason)
			u.button("land",Rect2(x-165,524,330,58),"传送  "+caption,"gold" if p.ok else "off",20)
			u.hud.transfer_rect = Rect2(x-165,524,330,58)
			if p.get("lantern_path",false):
				u.panel(Rect2(x-169,475,338,44))
				u.label("消耗异路灯 · 失控退灵不返灯",x,497,18,u.ICE)
		return
	var b: Dictionary = v.city.barracks[slot]
	var left := 24
	u.hud.transfer_rect = Rect2(left,391,694,213)
	u.panel(u.hud.transfer_rect,Color("0c1420f5"),u.EDGE,true)
	var title := "%d营  ·  "%(slot+1)
	title += "%s ×%d   %d灵/批"%[b.card.name,b.card.batch,b.card.cost] if b.card else "空营"
	u.label(title,47,423,20,u.GOLD,true,true)
	u.label("储 %s/%d批"%[str(b.used).trim_suffix(".0"),b.capacity],524,423,19,u.ICE)
	u.button("cancel",Rect2(649,400,51,46),"×","",21)
	for i in 3:
		u.button("policy/"+POLICIES[i],Rect2(44+i*99,455,92,50),NAMES[i],"ice" if b.policy==POLICIES[i] else "")
		u.button("priority/%d"%i,Rect2(453+i*84,455,78,50),GRADES[i],"gold" if b.priority==i else "")
	u.label("优先级",394,480,18,u.MUTED)
	if not b.ready:
		u.label("暂无储兵",365,555,20,u.MUTED)
		return
	if id not in b.ready:
		id = b.ready.keys()[0]
		count = 1
	if v.city.has("flags"):
		var choices := [0]
		for f in v.city.flags:
			choices.append(f.id)
		if flag not in choices:
			flag = 0
		var next_id: int = choices[(choices.find(flag)+1)%choices.size()]
		var name: String = u.Battle.Flags.get_flag(v.city,flag).get("name","随路")
		u.button("reinforce/%d"%next_id,Rect2(727,522,172,61),"补员 · "+name+"  >","ice" if flag else "")
	var n: int = b.ready[id]
	count = mini(count,maxi(1,n))
	var card := City.resolve_card(v.city,v.city.cards[id])
	var next: String = b.ready.keys()[(b.ready.keys().find(id)+1)%b.ready.size()]
	u.button("stock_card/"+next,Rect2(41,522,171,62),card.name+("  >" if b.ready.size()>1 else ""))
	u.button("stock_count/-1",Rect2(221,526,46,54),"−","" if count>1 else "off",22)
	u.label("%d/%d"%[count if n else 0,n],303,553,20,u.ICE)
	u.button("stock_count/1",Rect2(340,526,46,54),"+","" if count<n else "off",22)
	for i in 2:
		u.button("walk/%d"%i,Rect2(395+76*i,526,71,54),["步行↑","步行↓"][i],"ice" if n else "off")
	var p := preview(u,b.lane if not flag else u.Battle.Flags.get_flag(v.city,flag).lane,C.NEAR_END)
	u.button("aim",Rect2(548,526,151,54),"传送 %d灵"%p.cost if p.ok else p.reason,"gold" if p.ok else "off")
