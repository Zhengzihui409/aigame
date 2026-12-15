extends RefCounted
## A non-modal inspector. Quotes and production clocks always come from Battle.
const Buildings = preload("res://army/data/buildings.gd")
const Units = preload("res://army/data/units.gd")
const C = preload("res://army/data/config.gd")
const WIDTH := 544
const PAGE := 3
var id := ""
var plot := -1
var choice := ""
var offset := 0
var bounds := Rect2()
var selected_x := 0.0


func open() -> bool:
	return id != "" or plot >= 0


func close() -> void:
	id = ""
	plot = -1
	choice = ""
	offset = 0
	bounds = Rect2()


func select(item: Dictionary) -> void:
	close()
	selected_x = item.screen_rect.get_center().x
	if item.type == "plot":
		plot = item.plot
	else:
		id = item.id


func _slot(city: Dictionary) -> int:
	for i in city.barracks.size():
		if city.barracks[i].instance_id == id:
			return i
	return -1


func act(u, key: String) -> bool:
	var action := key.get_slice("/",1)
	var arg := key.get_slice("/",2)
	var slot := _slot(u.view.city)
	var p := {}
	match action:
		"close": close()
		"build":
			p = u.battle.confirm_build(plot,arg)
			if p.ok:
				id = p.after.instance_id
				plot = -1
		"upgrade": p = u.battle.confirm_upgrade(id)
		"repair": p = u.battle.confirm_repair()
		"lane":
			if slot >= 0:
				return u.battle.set_barrack_lane(slot,1-u.view.city.barracks[slot].lane)
		"page":
			offset = int(arg)
			choice = ""
		"pick": choice = "" if choice == arg else arg
		"cancel","assign":
			if slot >= 0 and (action == "cancel" or choice):
				p = u.battle.confirm_assign_barrack(slot,"" if action == "cancel" else choice,u.view.city.barracks[slot].lane)
				if p.ok:
					choice = ""
					offset = 0
	if p.is_empty():
		return false
	if not p.ok:
		u.tell(p.reason)
		return false
	u.sound.play("build" if action in ["build","upgrade","repair"] else "summon")
	return true


func _balance(p: Dictionary, gold: int) -> String:
	return "余%d金"%p.gold_after if p.ok else "差%d金"%(p.cost-gold)


func draw(u) -> void:
	if not open():
		return
	var v: Dictionary = u.view
	var slot := _slot(v.city)
	var b: Dictionary = v.city.buildings.get(id,{})
	var height := 220
	if slot >= 0:
		var camp: Dictionary = v.city.barracks[slot]
		height = 170
		if v.idle_cards:
			height += 116
		if camp.pending_card_id:
			height += 52
		if choice:
			height += 54
	elif b:
		height = 224 if b.kind == "hall" else (98 if b.kind == "workshop" else 168)
	var x: float = 142 if selected_x > u.width/2 else u.width-WIDTH-144
	var y := 514-height
	bounds = Rect2(x,y,WIDTH,height)
	u.panel(bounds,Color("0a1422fa"),u.hud.RIM,true)
	u.button("city/close",Rect2(x+481,y+14,48,44),"×","",23)
	if plot >= 0:
		_build(u,x,y)
	elif slot >= 0:
		_barrack(u,x,y,b,slot)
	else:
		u.workshop.city._crest(u,b.kind,Vector2(x+62,y+49))
		u.label("%s  Lv%d"%[b.name,b.level],x+114,y+31,23,u.GOLD,true,true)
		if b.kind == "workshop":
			u.label("整备期缝魂",x+114,y+66,19,u.MUTED,false,true)
			return
		var note := "寄存 %d/%d · 战后处理"%[v.city.morgue.size(),v.city.morgue_capacity] if b.kind == "morgue" else ""
		if note:
			u.label(note,x+355,y+31,18,u.MUTED)
		_upgrade(u,x,y,b)
		if b.kind == "hall":
			var p: Dictionary = u.battle.preview_repair()
			var text := "修门 +%d · %d金   %s"%[p.repair,p.cost,_balance(p,v.city.gold)] if p.has("cost") else "城门完好"
			u.button("city/repair",Rect2(x+18,y+157,508,49),text,"ice" if p.ok else "off",19)


func _upgrade(u,x: float,y: float,b: Dictionary) -> void:
	var p: Dictionary = u.battle.preview_upgrade(id)
	var effect: String = u.workshop.city._effect(b,p.get("after",{}))
	var text := "升级 %d金    %s"%[p.cost,_balance(p,u.view.city.gold)] if p.has("cost") else "已满级"
	if b.kind == "barrack":
		text += "     "+effect
	else:
		u.label(effect,x+114,y+67,19,u.ICE,false,true)
	u.button("city/upgrade",Rect2(x+18,y+99,508,49),text,"" if p.ok else "off",19)


func _build(u,x: float,y: float) -> void:
	u.label("空地 %d"%(plot+1),x+27,y+34,23,u.GOLD,true,true)
	for i in Buildings.FREE.size():
		var kind: String = Buildings.FREE[i]
		var p: Dictionary = u.battle.preview_build(plot,kind)
		var r := Rect2(x+17+i*129,y+65,123,138)
		var cx := r.get_center().x
		var active: bool = p.ok and r.has_point(u.pointer)
		u.hud._plate(u,r,Color("17354a") if active else u.INK,u.ICE if active else u.hud.BRONZE)
		u.workshop.city._crest(u,kind,Vector2(cx,y+106))
		u.label(Buildings.NAMES[kind],cx,y+159,20,u.CREAM,true)
		u.label("%d金  %s"%[p.cost,_balance(p,u.view.city.gold)],cx,y+184,18,u.GOLD if p.ok else u.RED)
		if p.ok:
			u.regions["city/build/"+kind] = r
		else:
			u.draw_rect(r.grow(-3),Color("070d1944"))


func _seconds(ticks: int) -> String:
	return ("%.2f"%(ticks*C.STEP)).trim_suffix("0")+"s"


func _barrack(u,x: float,y: float,b: Dictionary,slot: int) -> void:
	var v: Dictionary = u.view
	var camp: Dictionary = v.city.barracks[slot]
	var limit: int = v.wave.time_limit_ticks
	u.label("%d号营  Lv%d"%[slot+1,b.level],x+104,y+31,22,u.GOLD,true,true)
	u.button("city/lane",Rect2(x+414,y+14,54,44),"下" if camp.lane else "上","ice",21)
	if camp.card:
		u.face(camp.card,x+58,y+51,69)
		u.label(camp.card.name,x+309,y+31,19,u.CREAM,true)
		var producing: bool = v.window_open and camp.next_tick < limit
		u.draw_rect(Rect2(x+104,y+68,210,9),u.EDGE)
		if producing:
			u.draw_rect(Rect2(x+104,y+68,210*camp.progress,9),u.ICE)
		u.label(_seconds(camp.remaining_ticks) if producing else "本波停产",x+363,y+72,18,u.ICE)
	else:
		u.workshop.city._crest(u,"barrack",Vector2(x+58,y+51))
		u.label("空营",x+104,y+68,19,u.MUTED,false,true)
	_upgrade(u,x,y,b)
	y += 158
	if camp.pending_card_id:
		u.face(camp.pending_card,x+46,y+23,36)
		var when := "下批" if v.window_open and camp.next_tick < limit else "下波"
		u.label(when+" → "+camp.pending_card.name,x+84,y+23,19,u.ICE,false,true)
		u.button("city/cancel",Rect2(x+403,y,122,45),"取消")
		y += 52
	if v.idle_cards.is_empty():
		return
	for i in range(offset,mini(offset+PAGE,v.idle_cards.size())):
		var key: String = v.idle_cards[i]
		var card := Units.resolve_card(v.city.cards[key])
		var cx := x+94+(i-offset)*155
		var r := Rect2(cx-74,y,148,108)
		u.regions["city/pick/"+key] = r
		u.hud._plate(u,r,Color("12344a") if key == choice else u.INK,u.ICE if key == choice else u.EDGE)
		u.face(card,cx,y+30,48)
		u.label(card.name,cx,y+68,18,u.CREAM,true)
		u.label(_seconds(u.battle.barrack_interval_ticks(slot,key)),cx,y+91,18,u.ICE)
	if v.idle_cards.size() > PAGE:
		var next := offset+PAGE if offset+PAGE < v.idle_cards.size() else 0
		u.button("city/page/%d"%next,Rect2(x+484,y+20,44,62),">")
	if choice:
		var p: Dictionary = u.battle.preview_assign_barrack(slot,choice,camp.lane)
		if not p.ok:
			return
		var text := "下批换产" if p.mode == "queued" else "编入 · 首批 "+_seconds(p.eta_ticks)
		if not v.window_open or p.get("due_tick",camp.next_tick) >= limit:
			text = "下波换产" if p.mode == "queued" else "编入 · 下波出兵"
		if camp.pending_card_id:
			text += " · 替换预约"
		u.button("city/assign",Rect2(x+19,y+116,506,48),text,"gold",20)


# A compact proxy for independent UI testing before ArmyStage supplies the city.
func placeholder_slots(u) -> Array:
	var slots := []
	var ids: Array = ["hall","workshop","barrack_0","barrack_1"] + u.view.city.plots
	for i in ids.size():
		var pos := Vector2(u.stage.position.x-u.width/2+(i-1.5 if i<4 else i-5.0)*232,218 if i<4 else 426)
		slots.append({"type":"building" if ids[i] else "plot","id":ids[i],"plot":i-4,
			"screen_rect":Rect2(pos-Vector2(98,78),Vector2(196,156))})
	return slots


func draw_placeholder(u) -> void:
	var r := Rect2(u.stage.position.x-u.width,0,u.width,720)
	u.draw_texture_rect(u.VALLEY,r,false)
	u.draw_rect(r,Color("040a17ad"))
	for item in placeholder_slots(u):
		var p: Vector2 = item.screen_rect.get_center()
		var b: Dictionary = u.view.city.buildings.get(item.id,{})
		var chosen: bool = (item.id == id and id != "") or (plot >= 0 and item.plot == plot)
		u.hud._plate(u,item.screen_rect,Color("091424cc"),u.ICE if chosen else u.hud.BRONZE,22)
		if b:
			u.workshop.city._crest(u,b.kind,p-Vector2(0,17))
			u.label("%s  Lv%d"%[b.name,b.level],p.x,p.y+48,20,u.GOLD,true)
		else:
			u.label("+",p.x,p.y-16,44,u.GOLD)
			u.label("空地 %d"%(item.plot+1),p.x,p.y+48,19,u.MUTED)
