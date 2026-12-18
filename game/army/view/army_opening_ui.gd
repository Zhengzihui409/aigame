extends RefCounted
## 选择只保留在界面内。领取由远征记账，缝魂仍由工坊确认。
const Art = preload("res://army/view/army_theme.gd")
const Opening = preload("res://army/sim/army_opening.gd")
const Organs = preload("res://army/data/organs.gd")
const Units = preload("res://army/data/units.gd")
var organ := ""
var host := ""
var previews := {}
var received := false


func active(u) -> bool:
	return received or u.run.opening_pending()


func _select(u, id: String) -> void:
	var trial: Dictionary = u.run.preview_opening_organ(id)
	if trial:
		organ = id
		previews = trial
		if not previews.has(host):
			host = previews.keys()[0]


func act(u, key: String) -> bool:
	if u.sync_pending:
		return false
	var id := key.get_slice("/",1)
	match key.get_slice("/",0):
		"offer": _select(u,id)
		"try":
			if id in previews:
				host = id
		"receive":
			if id == organ and u.run.claim_opening_organ(organ):
				received = true
				u.sound.play("relic")
				return true
		"keep","fit":
			if received:
				received = false
				if key == "fit":
					u.workshop.page = "forge"
					u.workshop.base = host
					u.workshop.mat = Opening.MATERIAL
					u.workshop.pool = 1
		"menu": u.workshop.modal = "menu"
		"close": u.workshop.modal = ""
	return false


func draw(u) -> void:
	if u.sync_pending:
		return
	var x: float = u.width/2
	if not organ:
		_select(u,u.run.d.opening_offer.options[0])
	if received:
		u.dialog(604,364)
		u.glow(Vector2(x,278),207,Color(u.ICE,.24))
		Art.draw_organ_wc(u,organ,Rect2(x-72,198,144,144))
		u.label(Organs.DEFS[organ].name+"  已入库",x,374,27,u.GOLD,true)
		u.button("keep",Rect2(x-260,437,246,66),"保留材料","",22)
		u.button("fit",Rect2(x+14,437,246,66),"去工坊试装","primary",22)
	else:
		u.dialog(1100,538)
		var left := x-209
		var right := x+341
		u.label("启程器官   三选一",left,151,32,u.GOLD,true)
		u.hub._rule(u,left,194,293,u.GOLD)
		for i in 3:
			var id: String = u.run.d.opening_offer.options[i]
			_card(u,id,Vector2(left+(i-1)*214,332))
		u.label(u.workshop.EFFECT[organ],left,480,23,u.ICE)
		u.label("免费领取一件材料",left-144,558,20,u.MUTED)
		u.button("receive/"+organ,Rect2(left-6,526,274,65),"确认入库","primary",24)
		u.draw_line(Vector2(x+133,142),Vector2(x+133,578),u.EDGE,1)
		u.label("试装",right,155,23,u.CREAM,true)
		u.glow(Vector2(right,337),341,Color(u.ICE,.15))
		u.portrait(previews[host],Rect2(right-172,193,344,276),true,[organ],.55)
		u.label(previews[host].name,right,477,25,u.GOLD,true)
		for i in previews.size():
			var id: String = previews.keys()[i]
			var cx := right+(i-(previews.size()-1)*.5)*163
			var kind: String = previews[id].kind
			var r := Rect2(cx-76,525,152,66)
			u.button("try/"+id,r,"","ice" if host==id else "")
			Art.draw_unit_wc(u,kind,Rect2(cx-71,530,57,56))
			u.label(Units.DEFS[kind].name,cx+26,558,20,u.CREAM)
		Art.action(u,"menu",Rect2(x+470,122,54,52),"menu")
	if u.workshop.modal=="menu":
		Art.expedition_menu(u)


func _card(u,id: String,p: Vector2) -> void:
	var rect := Rect2(p-Vector2(97,110),Vector2(194,220))
	var lit := organ==id
	u.regions["offer/"+id] = rect
	Art.thin_plate(u,rect,Color("242731") if lit else Art.SLATE_SOFT,u.GOLD if lit else u.EDGE)
	if lit:
		u.glow(p-Vector2(0,18),212,Color(u.GOLD,.22))
		u.diamond(p+Vector2(0,110),7,u.GOLD)
	Art.draw_organ_wc(u,id,Rect2(p-Vector2(78,99),Vector2(156,156)))
	u.label(Organs.DEFS[id].name,p.x,p.y+73,24,u.GOLD if lit else u.CREAM,true)
