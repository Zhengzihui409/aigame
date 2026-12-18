extends RefCounted
const ThemeArt = preload("res://army/view/army_theme.gd")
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
			u.button("recall/%d"%o.seq,Rect2(186,72,258,48),"撤销传送 ×%d    占用%d灵"%[o.count,o.cost],"ice")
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


# Free-field inspector uses the stock ledger with locked units removed.
func field_camps(u) -> void:
	# A late run can devote all three plots to barracks.
	var compact: bool = u.view.city.barracks.size()>4
	var width := 103 if compact else 129
	var split := 54 if compact else 72
	var size := 50 if compact else 66
	for i in u.view.city.barracks.size():
		var b: Dictionary = u.view.city.barracks[i]
		var x: int = 18+(width+8)*i
		var card := Rect2(x,618,width,86)
		var members: Array = u.field.from_camp.get(b.instance_id,[])
		var active: bool = u.city.id==b.instance_id or (members and members.all(func(uid): return uid in u.field.ids))
		ThemeArt.thin_plate(u,card,ThemeArt.SLATE_GLASS,u.ICE if active else ThemeArt.HAIRLINE)
		if b.card:
			u.portrait(b.card,Rect2(x+2,624,size,68))
		else:
			ThemeArt.action_icon(u,"plus",Rect2(x+20,645,32,32),u.MUTED)
		u.draw_line(Vector2(x+split,627),Vector2(x+split,695),u.EDGE)
		ThemeArt.action_icon(u,b.policy,Rect2(x+split+9,626,32,32),u.RED if b.policy=="stop" else u.ICE)
		ThemeArt.action_icon(u,b.behavior,Rect2(x+split+9,663,32,32),u.CREAM)
		u.draw_rect(Rect2(x+7,697,(split-15)*b.progress,3),u.ICE)
		u.draw_circle(Vector2(x+split-19,681),16,u.INK)
		u.label(str(members.size()),x+split-19,681,18,u.ICE if members else u.MUTED)
		if b.status and b.status not in ["就绪","停产","空营"]:
			u.label("!",x+width-9,638,18,u.RED)
		if u.field.aim:
			u.regions["field/block_camp/%d"%i] = card
		else:
			u.regions["field/select_camp/%d"%i] = Rect2(x,618,split,86)
			u.regions["field/manage/%d"%i] = Rect2(x+split,618,width-split,86)


func quick_draw(u,i: int) -> Rect2:
	var b: Dictionary = u.view.city.barracks[i]
	var x: int = 18+(111 if u.view.city.barracks.size()>4 else 137)*i
	var box := Rect2(x,488,360,121)
	u.panel(box,Color("0c1420f5"))
	u.label("%d 号营新兵"%(i+1),x+79,512,19,u.CREAM)
	u.label(b.status if b.status else "储 %d"%b.total,x+199,512,18,u.RED if b.status else u.ICE)
	for j in 3:
		var stance: String = ["attack","defend","rally"][j]
		u.hud.field_ui.action(u,"field/supply/stance/"+stance,stance,Rect2(x+12+j*64,534,58,60),b.behavior==stance)
	u.button("city/details",Rect2(x+213,534,132,60),"生产","ice")
	return box


func field_act(u,key: String) -> void:
	var i: int = u.city._slot(u.view.city)
	if i<0:
		return
	var b: Dictionary = u.view.city.barracks[i]
	var a := key.get_slice("/",2)
	var arg := key.get_slice("/",3)
	match a:
		"policy":
			if u.battle.configure_supply(i,arg,b.priority):
				u.tell(NAMES[POLICIES.find(arg)])
				u.save_run()
		"priority":
			if u.battle.configure_supply(i,b.policy,int(arg)):
				u.tell("先给高优先级的营分灵力，同级轮流")
				u.save_run()
		"stance":
			u.begin_field_aim({"op":"stance","slot":i,"behavior":arg})
		"stock":
			id = arg
			count = 1
		"count":
			count = clampi(count+int(arg),1,maxi(1,b.ready.get(id,0)))
		"walk","teleport":
			if count<=b.ready.get(id,0):
				u.begin_field_aim({"op":"dispatch","slot":i,"card_id":id,"count":count,
					"ticket":u.view.supply.ticket,"teleport":a=="teleport"})


static func seconds(ticks: int) -> String:
	return ("%.2f"%(ticks*C.STEP)).trim_suffix("0").trim_suffix(".0")+" 秒"


func field_draw(u,i: int,screen_x: float) -> Rect2:
	var v: Dictionary = u.view
	var b: Dictionary = v.city.barracks[i]
	var ui = u.hud.field_ui
	var upgrade: Dictionary = u.battle.preview_upgrade(b.instance_id)
	var next_card: Dictionary = v.city.cards.get(u.city.choice,{})
	var keys := []
	for k in b.ready:
		if b.ready[k]>0:
			keys.append(k)
	if slot!=i or id not in keys:
		slot = i
		id = "" if not keys else keys[0]
		count = 1
	var reserved := 0
	for k in b.stock:
		reserved += b.stock[k]-b.ready[k]
	var height := 193
	if upgrade.has("cost"):
		height += 66
	if reserved or keys:
		height += 93
	if v.idle_cards:
		height += 74
		if next_card:
			height += 62
	var x: float = 18 if screen_x<u.width/2 else u.width-664
	var y := 608.0-height
	var box := Rect2(x,y,646,height)
	u.panel(box,Color("0c1420f5"))
	ui.action(u,"city/close","close",Rect2(x+579,y+12,54,54))
	if b.card:
		u.portrait(b.card,Rect2(x+16,y+7,75,80))
		u.label(b.card.name+" ×%d"%b.card.batch,x+106,y+30,21,u.CREAM,true,true)
		u.icon("soul",Vector2(x+308,y+31),33)
		u.label("%d / 批"%b.card.cost,x+364,y+31,19,u.ICE)
		u.label("储 %s/%d 批"%[str(b.used).trim_suffix(".0"),b.capacity],x+486,y+31,19,u.CREAM)
		if b.status:
			var cause: String = {"满营":"营里没空位了，先派兵出去。","降低保留":"拖动灵力条，降低保留量。","排队":"等待前面的兵营用灵力"}.get(b.status,b.status)
			u.label(cause,x+108,y+68,19,u.RED,false,true)
		else:
			u.draw_rect(Rect2(x+108,y+65,277,6),u.EDGE)
			u.draw_rect(Rect2(x+108,y+65,277*b.progress,6),u.ICE)
			u.label(seconds(b.remaining_ticks),x+476,y+67,19,u.ICE)
	else:
		u.label("空营",x+92,y+49,22,u.MUTED)
	y += 104
	for j in 3:
		var stance: String = ["attack","defend","rally"][j]
		ui.action(u,"field/supply/policy/"+POLICIES[j],POLICIES[j],Rect2(x+16+j*62,y,56,56),b.policy==POLICIES[j])
		ui.action(u,"field/supply/stance/"+stance,stance,Rect2(x+228+j*62,y,56,56),b.behavior==stance)
	# One tap cycles priority without changing training or destination.
	var next_priority: int = (b.priority+1)%3
	var priority := Rect2(x+460,y,170,56)
	u.hud._plate(u,priority,u.INK,u.EDGE)
	ui.icon(u,"priority%d"%b.priority,Vector2(x+492,y+28),u.GOLD)
	u.label("优先级 "+GRADES[b.priority],x+563,y+28,18,u.CREAM)
	u.regions["field/supply/priority/%d"%next_priority] = priority
	y += 72
	if upgrade.has("cost"):
		var after: Dictionary = upgrade.after
		var text := "%d → %d 批"%[b.capacity,C.STOCK_BATCHES[after.level-1]]
		if b.card:
			var upgraded := City.resolve_card(v.city,v.city.cards[b.card_id],after.interval_pct)
			text = seconds(b.interval_ticks)+" → "+seconds(upgraded.interval_ticks)+"     "+text
		var r := Rect2(x+16,y,614,54)
		u.hud._plate(u,r,u.INK,u.GOLD if upgrade.ok else u.EDGE)
		ui.icon(u,"upgrade",Vector2(x+50,y+27),u.GOLD if upgrade.ok else u.MUTED)
		u.label(text,x+93,y+27,19,u.CREAM,false,true)
		u.icon("gold",Vector2(x+441,y+27),35)
		u.label("%d    %s"%[upgrade.cost,u.city._balance(upgrade,v.city.gold)],x+542,y+27,19,u.GOLD if upgrade.ok else u.RED)
		if upgrade.ok:
			u.regions["city/upgrade"] = r
		y += 66
	if reserved or keys:
		if keys:
			count = clampi(count,1,b.ready[id])
			var card := City.resolve_card(v.city,v.city.cards[id])
			var next: String = keys[(keys.find(id)+1)%keys.size()]
			u.portrait(card,Rect2(x+19,y+3,61,67))
			u.regions["field/supply/stock/"+next] = Rect2(x+15,y,144,75)
			u.label("可派 %d"%b.ready[id],x+122,y+23,18,u.ICE)
			if keys.size()>1:
				ui.icon(u,"swap",Vector2(x+75,y+57),u.GOLD,23)
			ui.action(u,"field/supply/count/-1","minus",Rect2(x+203,y+9,54,54),false,count>1)
			u.label(str(count),x+292,y+35,22,u.ICE)
			ui.action(u,"field/supply/count/1","plus",Rect2(x+325,y+9,54,54),false,count<b.ready[id])
			ui.action(u,"field/supply/walk","advance",Rect2(x+481,y+9,64,56))
			ui.action(u,"field/supply/teleport","teleport",Rect2(x+560,y+9,64,56))
		if reserved:
			u.label("预留 %d"%reserved,x+133,y+56,18,u.GOLD)
		y += 93
	if v.idle_cards:
		var offset: int = u.city.offset if u.city.offset<v.idle_cards.size() else 0
		for j in range(offset,mini(offset+7,v.idle_cards.size())):
			var key: String = v.idle_cards[j]
			var r := Rect2(x+16+80*(j-offset),y,70,66)
			u.hud._plate(u,r,u.INK,u.ICE if key==u.city.choice else u.EDGE)
			u.portrait(City.resolve_card(v.city,v.city.cards[key]),r.grow(-3))
			u.regions["city/pick/"+key] = r
		if v.idle_cards.size()>7:
			ui.action(u,"city/page/%d"%((offset+7) if offset+7<v.idle_cards.size() else 0),"next",Rect2(x+578,y+5,52,56))
		if next_card:
			var cost: int = City.resolve_card(v.city,next_card).cost
			u.button("city/assign",Rect2(x+16,y+75,614,54),"换兵后重新计时，每批 %d 灵，保留储兵"%cost,"gold")
	return box
