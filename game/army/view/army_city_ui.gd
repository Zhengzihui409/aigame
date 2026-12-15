extends RefCounted
const City = preload("res://army/sim/army_city.gd")
const Buildings = preload("res://army/data/buildings.gd")
const RewardUI = preload("res://army/view/army_reward_ui.gd")
const Citadel = preload("res://army/view/army_citadel.gd")
const Ink = preload("res://army/view/army_ink.gd")
const OPTIONS := Buildings.FREE + Buildings.SPECIAL
const ICON := {"hall":"tower","mine":"gold","altar":"soul"}
var modal := ""
var plot := 0
var page := 0
var target := ""
var choice := ""


func back() -> bool:
	if not modal:
		return false
	modal = ""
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
			modal = ""
		else:
			u.tell(p.reason)
		return p.ok
	return false


func draw(u) -> void:
	var s: Dictionary = u.prep
	var x: float = u.width/2
	for i in 4:
		var id: String = ["hall","workshop","barrack_0","barrack_1"][i]
		_building(u,x-463.5+i*309,148,298,id)
	for i in s.plots.size():
		var cx: float = x+(i-1)*412
		var id: String = s.plots[i]
		if id:
			_building(u,cx,369,399,id)
		else:
			var r := Rect2(cx-199,369,398,205)
			u.regions["plot/%d"%i] = r
			u.hud._plate(u,r,Color("0b1422d9"),u.EDGE,22)
			for j in 3:
				var y: float = 490-j*8
				u.draw_colored_polygon([Vector2(cx-114,y),Vector2(cx,y-41),Vector2(cx+114,y),Vector2(cx,y+41)],
					[Color("253549"),Color("101722"),Color("334257")][j])
			u.sigil(Vector2(cx,450),47,u.GOLD if r.has_point(u.pointer) else u.MUTED)
			u.label("+",cx,449,48,u.GOLD,true)
			u.label("空地 %d"%(i+1),cx,541,19,u.MUTED)
	var repair := City.preview_repair(s)
	u.button("repair",Rect2(x-612,607,262,62),"修 +%d耐久 · %d金"%[repair.repair,repair.cost] if repair.has("repair") else "城门完好","ice" if repair.ok else "off",20)
	if s.morgue_capacity:
		u.label("停尸 %d/%d"%[s.morgue.size(),s.morgue_capacity],x-269,638,19,u.GOLD,true)
		if s.morgue:
			RewardUI.remains(u,s.morgue[page],Rect2(x-197,591,730,99),true)
			if s.morgue.size()>1:
				u.button("shelf/%d"%((page+1)%s.morgue.size()),Rect2(x+545,610,62,58),">")
	else:
		u.label("回灵 %d%%    ·    储量 %d"%[s.regen_pct,s.mana_cap],x+436,638,20,u.ICE)
	if modal == "build":
		_picker(u,x)
	elif modal == "confirm":
		RewardUI.confirm(u,target,choice)


func _effect(b: Dictionary,next := {}) -> String:
	var text := ""
	match b.kind:
		"workshop": return "核心"
		"barrack": text = "间隔 %d%%"%b.interval_pct
		"mine","hall": text = "+%d金/波"%b.income
		"furnace":
			if next:
				return "阵亡炼灵 +%d→+%d · 上限%d→%d"%[b.furnace_mana,next.furnace_mana,b.furnace_cap,next.furnace_cap]
			return "阵亡炼灵 +%d · 上限%d"%[b.furnace_mana,b.furnace_cap]
		"morgue": text = "寄存 %d"%b.capacity
		"altar": text = "回灵+%d%%  上限+%d"%[b.regen_pct,b.cap]
	if next:
		if b.kind=="altar":
			return "回灵 %d→%d%%    上限 +%d→%d"%[b.regen_pct,next.regen_pct,b.cap,next.cap]
		text += " → "+_effect(next).trim_prefix("间隔 ").trim_prefix("寄存 ")
	return text


func _building(u,x: float,y: float,w: float,id: String) -> void:
	var s: Dictionary = u.prep
	var b: Dictionary = s.buildings[id]
	var p := City.preview_upgrade(s,id)
	var c := {}
	var title: String = b.name
	for i in s.barracks.size():
		var slot: Dictionary = s.barracks[i]
		if id == slot.instance_id:
			title = "%d号营"%(i+1)
			if slot.card_id:
				c = City.resolve_card(s,s.cards[slot.card_id],b.interval_pct)
	u.hud._plate(u,Rect2(x-w/2,y,w,205),Color("0e192aed"),u.hud.BRONZE,18)
	u.glow(Vector2(x-88,y+57),162,Color("73cbea39"))
	if c:
		u.face(c,x-89,y+54,72)
	else:
		_crest(u,b.kind,Vector2(x-88,y+54))
	u.label(title,x+34,y+38,23,u.GOLD,true)
	var period := "   "+("%.2f"%c.interval_sec).trim_suffix("0")+"s" if c else ""
	if b.kind=="furnace" and p.has("cost"):
		period = "  ·  地契不减免"
	u.label("Lv%d"%b.level+period,x+34,y+74,18,u.MUTED)
	u.label(_effect(b,p.get("after",{})),x,y+115,19,u.ICE)
	if b.kind == "workshop":
		u.button("workshop",Rect2(x-128,y+145,256,45),"缝魂","ice")
	elif p.has("cost"):
		var balance := "余%d金"%p.gold_after if p.ok else "差%d金"%(p.cost-s.gold)
		u.button("upgrade/"+id,Rect2(x-128,y+145,256,45),"升级 %s   %s"%[u.RogueUI.price(p,"金"),balance],"" if p.ok else "off")
	else:
		u.label("已满级",x,y+166,19,u.GOLD)


func _picker(u,x: float) -> void:
	u.dialog(1224,448)
	u.label("空地 %d   ·   %d 金"%[plot+1,u.prep.gold],x,188,28,u.GOLD,true)
	for i in OPTIONS.size():
		var k: String = OPTIONS[i]
		var p := City.preview_build(u.prep,plot,k)
		var cx := x+(i-2)*235
		var locked := not p.has("after")
		var special := k in Buildings.SPECIAL and not locked
		u.hud._plate(u,Rect2(cx-113,231,226,247),Color("172638") if special else u.INK,
			u.ICE if special else (u.EDGE if locked else u.hud.BRONZE))
		_crest(u,k,Vector2(cx,283))
		if locked:
			u.draw_rect(Rect2(cx-106,240,212,90),Color("070f1ac7"))
			u.hub._lock(u,Vector2(cx,281))
		u.label(Buildings.NAMES[k],cx,339,22,u.MUTED if locked else (u.GOLD if special else u.CREAM),true)
		if locked:
			u.label(p.reason,cx,410,19,u.MUTED)
			continue
		u.label(_effect(p.after) if k!="barrack" else "+1 兵营",cx,376,18,u.ICE)
		var balance := "余%d金"%p.gold_after if p.ok else "差%d金"%(p.cost-u.prep.gold)
		u.button("build/"+k,Rect2(cx-98,405,196,51),"%d金    "%p.cost+balance,"gold" if p.ok else "off",19)
	u.button("close",Rect2(x-120,503,240,51),"取消")


func _crest(u,kind: String,p: Vector2) -> void:
	if kind=="furnace":
		furnace_icon(u,p)
		return
	if ICON.has(kind):
		u.icon(ICON[kind],p,80)
		return
	u.sigil(p,34,u.ICE if kind=="workshop" else u.GOLD)
	match kind:
		"barrack": u.hud._mark(u,p,"flag",u.GOLD,1.16)
		"morgue": u.hud._mark(u,p,"skull",u.MUTED,1.05)
		"workshop": u.hud._gem(u,p,19,u.ICE)


static func furnace_icon(u,p: Vector2,span := 80.0) -> void:
	if "furnace" in Citadel.KINDS:
		u.draw_set_transform(p,0,Vector2.ONE*span/155.0)
		Citadel.facade(u,Vector2(0,41),"furnace",1)
		u.draw_set_transform(Vector2.ZERO)
		return
	# Old citadel sheet. Two iron jaws enclose a blue flame.
	u.draw_set_transform(p,0,Vector2.ONE*span/80.0)
	u.glow(Vector2.ZERO,130,Color("62dfee63"))
	u.draw_circle(Vector2(0,5),26,Color("15141d"))
	u.draw_arc(Vector2(0,5),25,0,TAU,32,u.GOLD,2,true)
	for sign_x in [-1,1]:
		var side := Vector2(sign_x,1)
		Ink.fill(u,[side*Vector2(34,-26),side*Vector2(23,-16),side*Vector2(18,8),
			side*Vector2(8,23),side*Vector2(25,27),side*Vector2(35,5),side*Vector2(27,11)],Color("a36644"))
		Ink.polyline(u,[side*Vector2(16,4),side*Vector2(22,-20),side*Vector2(32,-30)],u.GOLD,2,true)
		Ink.line(u,side*Vector2(18,23),side*Vector2(28,35),u.GOLD,5,true)
	Ink.fill(u,[Vector2(-5,-35),Vector2(12,-6),Vector2(11,9),Vector2(0,19),
		Vector2(-12,8),Vector2(-13,-9),Vector2(-6,-3),Vector2(0,-14)],u.ICE)
	u.diamond(Vector2(1,7),7,Color.WHITE)
	Ink.line(u,Vector2(-24,28),Vector2(24,28),u.GOLD,3,true)
	u.draw_set_transform(Vector2.ZERO)
