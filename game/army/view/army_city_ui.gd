extends RefCounted
const City = preload("res://army/sim/army_city.gd")
const Buildings = preload("res://army/data/buildings.gd")
const RewardUI = preload("res://army/view/army_reward_ui.gd")
const Citadel = preload("res://army/view/army_citadel.gd")
const OPTIONS := Buildings.FREE + Buildings.SPECIAL
const ArmyTheme = preload("res://army/view/army_theme.gd")
var places := []
var selected := ""
var modal := ""
var plot := 0
var page := 0
var target := ""
var choice := ""


func pick(pos: Vector2) -> Dictionary:
	for place in places:
		if place.screen_rect.has_point(pos):
			return place
	return {}


func select(item: Dictionary) -> void:
	back()
	if item:
		if item.type=="plot":
			plot = item.plot
			modal = "build"
		else:
			selected = item.id
			modal = "site"
			page = 0


func back() -> bool:
	if not modal:
		return false
	modal = ""
	selected = ""
	return true


func act(u,key: String) -> bool:
	var s: Dictionary = u.prep
	var id := key.get_slice("/",1)
	var p := {}
	match key.get_slice("/",0):
		"plot":
			modal = "build"
			plot = int(id)
		"build": p = City.confirm_build(s,plot,id)
		"upgrade": p = City.confirm_upgrade(s,id)
		"repair": p = City.confirm_repair(s)
		"shelf": page = int(id)
		"remain":
			target = id
			choice = key.get_slice("/",2)
			modal = "confirm"
		"accept":
			p = u.run.confirm_remains(target,choice)
			if p.ok:
				u.tell(RewardUI.receipt(p))
				page = 0
	if p:
		if p.ok:
			u.sound.play("forge" if modal == "confirm" else "build")
			if p.has("after"):
				selected = p.after.instance_id
			modal = "site" if selected else ""
		else:
			u.tell(p.reason)
		return p.ok
	return false


# Wave 1 has no preview renderer. Project the same seven live slots onto the
# courtyard until the stage supplies its own drawing and hit testing.
func courtyard(u) -> void:
	var w: float = u.width
	var slide: float = w*(1-u._camera()/u._limit(true))
	ArmyTheme.draw_scene(u,"citadel_courtyard",Rect2(-slide,0,w,720))
	ArmyTheme.draw_scene(u,"battle_valley",Rect2(w-slide,0,w,720))
	places = Citadel.slots(u.prep)
	var centers := [Vector2(.175,251),Vector2(.195,464),Vector2(.706,253),Vector2(.721,476),
		Vector2(.444,201),Vector2(.455,354),Vector2(.478,512)]
	for i in places.size():
		var item: Dictionary = places[i]
		var at: Vector2 = centers[i]*Vector2(w,1)-Vector2(slide,0)
		var size := Vector2(225,185) if i<4 else Vector2(177,142)
		var r := Rect2(at-size/2,size)
		item.screen_rect = r
		if item.type=="plot":
			ArmyTheme.draw_building_wc(u,"empty",r)
			u.panel(Rect2(at-Vector2(26,24),Vector2(52,48)))
			u.label("+",at.x,at.y,30,u.CREAM)
		else:
			var b: Dictionary = u.prep.buildings[item.id]
			ArmyTheme.draw_building_wc(u,b.kind,r)
			var caption: String = "%d 号营"%(item.slot+1) if item.slot>=0 else b.name
			u.panel(Rect2(at.x-75,r.end.y-32,150,38))
			u.label(caption+"  Lv%d"%b.level,at.x,r.end.y-13,18,u.CREAM,true)
	var t: float = u.visual_time
	ArmyTheme.draw_resident_wc(u,"ghost",Rect2(w*.32-slide,286+4*sin(t*2),60,72))
	ArmyTheme.draw_resident_wc(u,"cart_skeleton",Rect2(w*.54-slide+sin(t*.34)*63,510,112,84))


func draw(u) -> void:
	var s: Dictionary = u.prep
	var x: float = u.width/2
	if modal=="build":
		u.stage.set_overlay({"show_world_bars":false,"tray_height":0,"selected_city_plot":plot})
		_picker(u,x)
	elif modal=="confirm":
		RewardUI.confirm(u,target,choice)
	elif modal=="site" and selected in s.buildings:
		var b: Dictionary = s.buildings[selected]
		var stored: bool = b.kind == "morgue" and not s.morgue.is_empty()
		var quote := City.preview_upgrade(s,selected)
		var separate: bool = quote.has("cost") and (stored or b.kind in ["hall","barrack"])
		var h := 208 + (64 if separate else 0) + (110 if stored else 0)
		var y := 360-h*0.5
		var row := y+140+(64 if separate else 0)
		u.dialog(780 if stored else 496,h)
		_building(u,x,y,b,quote)
		var paired: bool = stored or b.kind in ["workshop","hall","barrack"] or quote.has("cost")
		ArmyTheme.action(u,"close",Rect2(x-204 if paired else x-29,row,58,52),"close")
		if quote.has("cost"):
			var balance := "余%d金"%quote.gold_after if quote.ok else "差%d金"%(quote.cost-s.gold)
			var rect := Rect2(x-162,y+140,324,52) if separate else Rect2(x-94,row,322,52)
			u.button("upgrade/"+selected,rect,"升级 %s   %s"%[u.RogueUI.price(quote,"金"),balance],"" if quote.ok else "off",19)
		if b.kind=="hall":
			var repair := City.preview_repair(s)
			var wall: bool = s.get("field",{}).has("wall_x")
			var label := "城墙完好" if wall else "城门完好"
			if repair.has("repair"):
				label = ("修墙" if wall else "修门")+" +%d    %d金"%[repair.repair,repair.cost]
			u.button("repair",Rect2(x-94,row,322,52),label,"ice" if repair.ok else "off",20)
		elif b.kind=="workshop":
			ArmyTheme.action(u,"workshop",Rect2(x-32,row,64,52),"forge","ice")
		elif b.kind=="barrack":
			var slot: int = s.barracks.find_custom(func(entry): return entry.instance_id==selected)
			var camp: Dictionary = s.barracks[slot]
			u.button("camp/%d"%slot,Rect2(x-94,row,212,52),"换兵" if camp.card_id else "编入兵种","ice",20)
			if not s.has("field"):
				u.button("lane/%d"%slot,Rect2(x+130,row,98,52),u.LANES[camp.lane])
		elif stored:
			page = mini(page,s.morgue.size()-1)
			RewardUI.remains(u,s.morgue[page],Rect2(x-365,row+63,730,99),true)
			u.label("寄存  %d / %d"%[s.morgue.size(),s.morgue_capacity],x+14,row+26,19,u.MUTED)
			if s.morgue.size()>1:
				u.button("shelf/%d"%((page+1)%s.morgue.size()),Rect2(x+148,row,80,52),">")


func _effect(b: Dictionary,next := {}) -> String:
	var text := ""
	match b.kind:
		"workshop": return "核心"
		"barrack": text = "训练新兵"
		"mine","hall": text = "+%d金/波"%b.income
		"furnace":
			if next:
				return "阵亡炼灵 +%d→+%d   上限%d→%d"%[b.furnace_mana,next.furnace_mana,b.furnace_cap,next.furnace_cap]
			return "阵亡炼灵 +%d   上限%d"%[b.furnace_mana,b.furnace_cap]
		"morgue": text = "寄存 %d"%b.capacity
		"altar": text = "回灵+%d%%  上限+%d"%[b.regen_pct,b.cap]
	if next:
		if b.kind=="altar":
			return "回灵 %d→%d%%    上限 +%d→%d"%[b.regen_pct,next.regen_pct,b.cap,next.cap]
		text += " → "+_effect(next).trim_prefix("间隔 ").trim_prefix("寄存 ")
	return text


func _building(u,x: float,y: float,b: Dictionary,p: Dictionary) -> void:
	var s: Dictionary = u.prep
	var c := {}
	var title: String = b.name
	for i in s.barracks.size():
		var slot: Dictionary = s.barracks[i]
		if selected == slot.instance_id:
			title = "%d号营"%(i+1)
			if slot.card_id:
				c = City.resolve_card(s,s.cards[slot.card_id],b.interval_pct)

	if c:
		u.face(c,x-115,y+54,72)
	else:
		_crest(u,b.kind,Vector2(x-115,y+54),b.level)
	u.label(title,x+34,y+38,23,u.GOLD,true)
	var period := ""
	if b.kind=="furnace" and p.has("cost"):
		period = "    地契不减免"
	elif b.kind != "workshop" and not p.has("cost"):
		period += "    已满级"
	u.label("Lv%d"%b.level+period,x+34,y+74,18,u.MUTED)
	var effect := _effect(b,p.get("after",{}))
	if b.kind=="barrack":
		effect = "空营" if not c else "每批"+u.workshop.seconds(c.interval_sec)
		if c and p.has("after"):
			effect += " → "+u.workshop.seconds(City.resolve_card(s,s.cards[c.id],p.after.interval_pct).interval_sec)
	u.label(effect,x,y+113,19,u.ICE)


func _picker(u,x: float) -> void:
	u.dialog(1040,372)
	u.label("空地 %d      %d 金"%[plot+1,u.prep.gold],x,205,25,u.GOLD,true)
	for i in OPTIONS.size():
		var k: String = OPTIONS[i]
		var p := City.preview_build(u.prep,plot,k)
		var cx := x+(i-2)*202
		var locked := not p.has("after")
		var special := k in Buildings.SPECIAL and not locked
		u.hud._plate(u,Rect2(cx-97,234,194,231),Color("172638") if special else u.INK,
			u.ICE if special else u.EDGE)
		_crest(u,k,Vector2(cx,282))
		if locked:
			u.draw_rect(Rect2(cx-91,240,182,86),Color("070f1ac7"))
			u.hub._lock(u,Vector2(cx,281))
		u.label(Buildings.NAMES[k],cx,339,22,u.MUTED if locked else (u.GOLD if special else u.CREAM),true)
		var effect := _effect(Buildings.grade(k,1) if locked else p.after) if k!="barrack" else "+1 兵营"
		u.label(effect,cx,375,18,u.MUTED if locked else u.ICE)
		if locked:
			u.label(p.reason,cx,427,19,u.MUTED)
			continue
		var balance := "余%d金"%p.gold_after if p.ok else "差%d金"%(p.cost-u.prep.gold)
		u.button("build/"+k,Rect2(cx-87,402,174,51),"%d金   "%p.cost+balance,"thin" if p.ok else "off",19)
	u.button("close",Rect2(x-110,479,220,51),"取消")


func _crest(u,kind: String,p: Vector2,_level := 1) -> void:
	ArmyTheme.draw_building_wc(u,kind,Rect2(p-Vector2(49,43),Vector2(98,86)))
