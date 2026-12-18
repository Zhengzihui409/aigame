extends RefCounted
## Targets are edited on a local copy. Only an accepted order touches the campaign.
var active := 0
var prep_view := {}
var draft := {}
var offset := 0
var transfer := {}
var slot_id := ""
const PAGE := 6


func close() -> void:
	active = 0
	draft = {}
	transfer = {}
	slot_id = ""
	offset = 0


func state(u) -> Dictionary:
	return prep_view if u.phase==u.PREP else u.view


func lookup(u,id: int) -> Dictionary:
	for t in state(u).field.teams:
		if t.id==id:
			return t
	return {}


func adjust(card: String,amount: int) -> void:
	draft[card] = draft.get(card,0)+amount
	if draft[card]<=0:
		draft.erase(card)


func act(u,key: String) -> void:
	var cmd := key.get_slice("/",2)
	var arg := key.get_slice("/",3)
	if cmd=="close":
		close()
		return
	if cmd=="open":
		close()
		var row := lookup(u,int(arg))
		if row:
			active = row.id
			draft = row.targets.duplicate()
		return
	var t := lookup(u,active)
	if not t:
		close()
		return
	match cmd:
		"page":
			offset = int(arg)
		"more","less":
			adjust(arg,1 if cmd=="more" else -1)
		"fill":
			if draft.get("",0)>0:
				adjust("",-1)
				adjust(arg,1)
		"apply":
			if u.field.issue(u,{"op":"team_plan","team":active,"targets":draft.duplicate()}):
				close()
		"reserve":
			var slot := int(key.get_slice("/",4))
			var o := {"op":"team_reinforce","team":active,"slot":slot,"card_id":arg,"count":1}
			var p: Dictionary = u.field.preview(u,o)
			if p.ok:
				o.ticket = p.ticket
				transfer = o
				slot_id = arg
			else:
				u.tell(p.reason)
		"count":
			transfer.count = maxi(1,transfer.count+int(arg))
		"send":
			if transfer and u.field.issue(u,transfer):
				close()
			else:
				transfer = {}


func draw(u) -> void:
	var t := lookup(u,active)
	if not t:
		close()
		return
	var city: Dictionary = state(u).city
	var ui = u.hud.field_ui
	var x: float = u.width/2-336
	u.regions.clear()
	u.panel(Rect2(x,164,672,392),Color("0c1826fa"),u.EDGE)
	ui.action(u,"field/roster/close","close",Rect2(x+602,176,54,54))
	var number: int = state(u).field.teams.find(t)+1
	u.label("%d 队   已到 %d/%d   在途 %d"%[number,t.arrived,t.total,t.en_route],x+162,202,21,u.CREAM)
	if transfer:
		var plus := transfer.duplicate()
		plus.count += 1
		var p: Dictionary = u.field.preview(u,transfer)
		u.portrait(u.workshop._resolved(city,slot_id),Rect2(x+92,247,128,130))
		ui.action(u,"field/roster/count/-1","minus",Rect2(x+260,278,62,62),false,transfer.count>1)
		u.label(str(transfer.count),x+385,310,27,u.CREAM)
		ui.action(u,"field/roster/count/1","plus",Rect2(x+448,278,62,62),false,u.field.preview(u,plus).ok)
		var valid: bool = p.ok and p.ticket==transfer.ticket
		u.label("从 %d 营步行补队"%(transfer.slot+1) if valid else "储兵或空位有变化，请重新选择",x+336,405,20,u.GOLD)
		if valid:
			u.button("field/roster/send",Rect2(x+220,465,232,64),"派出 %d 人"%transfer.count,"ice")
	else:
		if u.phase==u.PREP and draft==t.targets and not draft.has(""):
			ui.action(u,"field/team_auto/%d"%active,"auto",Rect2(x+458,475,58,58),t.auto)
			ui.action(u,"field/team_star/%d"%active,"star",Rect2(x+526,475,58,58),t.star)
			if not t.unavailable:
				u.label("自动补员" if t.auto else "手动补员",x+382,505,18,u.ICE if t.auto else u.GOLD)
		var j := 0
		for row in state(u).field.teams:
			u.button("field/roster/open/%d"%row.id,Rect2(x+320+66*j,176,60,54),str(j+1),"ice" if row.id==active else "")
			j += 1
		var cards: Array = city.cards.keys()
		for i in range(offset,mini(cards.size(),offset+PAGE)):
			var id: String = cards[i]
			var l := x+17+(i-offset)*107
			var n: int = draft.get(id,0)
			var vacant: bool = draft.get("",0)>0
			var r := Rect2(l,246,100,91)
			u.panel(r,u.INK,u.RED if id in t.unavailable else (u.ICE if n else u.EDGE))
			u.portrait(u.workshop._resolved(city,id),Rect2(l+4,246,74,83))
			u.label(str(n),l+83,315,19,u.CREAM)
			if vacant:
				u.regions["field/roster/fill/"+id] = r
			ui.action(u,"field/roster/less/"+id,"minus",Rect2(l,342,48,49),false,n>t.occupied.get(id,0))
			ui.action(u,"field/roster/more/"+id,"plus",Rect2(l+52,342,48,49))
			if u.phase==u.BATTLE and t.targets==draft and id in t.missing:
				for slot in city.barracks.size():
					var ready: int = city.barracks[slot].ready.get(id,0)
					if ready>0:
						u.button("field/roster/reserve/%s/%d"%[id,slot],Rect2(l,401,100,54),"补兵 %d"%mini(ready,t.missing[id]),"ice",18)
						break
		if cards.size()>PAGE:
			ui.action(u,"field/roster/page/%d"%(offset+PAGE if offset+PAGE<cards.size() else 0),"next",Rect2(x+16,477,55,55))
		var empty: int = draft.get("",0)
		if empty:
			u.label("空位 %d   点头像替换"%empty,x+219,505,19,u.GOLD)
			ui.action(u,"field/roster/less/","minus",Rect2(x+340,477,55,55))
		elif t.unavailable and t.targets==draft:
			u.label("红框兵种没有兵源，可换兵或调整人数",x+221,506,18,u.GOLD)
		if draft!=t.targets:
			var p: Dictionary = u.field.preview(u,{"op":"team_plan","team":active,"targets":draft})
			if p.ok:
				u.button("field/roster/apply",Rect2(x+455,477,199,56),"更新编制","ice")
			else:
				u.label("请保留已派士兵和至少一个名额",x+335,441,18,u.RED)
	u.regions.blocked = Rect2(x,164,672,392)
	u.regions["field/roster/close/outside"] = Rect2(0,0,u.width,720)
