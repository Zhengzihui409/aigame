extends RefCounted
## Only the selected destination and animation clock live here. Campaign owns the route.
const Actors = preload("res://army/view/army_actors.gd")
const Chart = preload("res://army/view/army_world_ui.gd")
const Ink = preload("res://army/view/army_ink.gd")
const Lords = preload("res://army/data/lords.gd")
const Units = preload("res://army/data/units.gd")
const C = preload("res://army/data/config.gd")
const SECONDS := 1.08
const BRASS := Chart.BRASS
const DARK := Chart.DARK
var preview := {}
var menu := false
var pulse := 0.0
var waves := {}


func select(u, id: String) -> void:
	var quote: Dictionary = u.run.preview_node(id)
	if quote.ok:
		preview = quote
	else:
		u.tell(quote.reason)


func _goal(wave: Dictionary) -> String:
	match wave.wave_type:
		"timed_siege": return "限时攻城 %ds" % (wave.get("time_limit_ticks",C.SIEGE_LIMIT)*C.STEP)
		"timed_hold": return "极限坚守 %ds" % (wave.get("time_limit_ticks",C.HOLD_LIMIT)*C.STEP)
		"boss_hunt": return "斩杀"+wave.get("boss_name","无冕骨王")
	return "守城或破营"


func _repair(m: Dictionary) -> String:
	if not m.repair:
		return "城门完好"
	return "城门 %d → %d  (+%d)" % [m.gate_before, m.gate_after, m.repair]


func _header(u) -> void:
	var w: float = u.width
	var d: Dictionary = u.run.d
	u.draw_rect(Rect2(0,0,w,79),Color("060e1bee"))
	Ink.line(u,Vector2(0,78),Vector2(w,78),BRASS,1.6)
	u.icon("tower",Vector2(54,38),62)
	u.label("雾谷远征",163,37,30,u.GOLD,true)
	u.label("已完成 %d/%d 关"%[d.stage_index,d.chapter_map.total_stages],337,24,20)
	u.label("%d / %d 波"%[d.history.size(),d.chapter_map.total_waves],337,53,18,u.ICE)
	u.hud._bar(u,w/2-176,211,"城门",u.prep.gate_hp,C.GATE_HP,u.hud.FLAME)
	u.icon("gold",Vector2(w/2+103,38),44)
	u.label("%d 金"%u.prep.gold,w/2+164,38,21,u.GOLD)
	u.hud._gem(u,Vector2(w/2+248,38),13,u.ICE)
	u.label("%d 灵"%u.prep.mana,w/2+305,38,21,u.ICE)
	u.button("home",Rect2(w-245,14,146,50),"返回主城","",20)
	u.button("menu",Rect2(w-83,14,57,50),"")
	u.hud._mark(u,Vector2(w-54,39),"menu",u.GOLD,0.87)


func draw(u) -> void:
	Chart.night(u)
	_header(u)
	var d: Dictionary = u.run.d
	var nodes: Dictionary = d.chapter_map.nodes
	var options: Array = u.run.available_next_nodes()
	var points := {}
	var rows := {}
	for id in nodes:
		var node: Dictionary = nodes[id]
		if not rows.has(node.depth):
			rows[node.depth] = []
		rows[node.depth].append(id)
		if id in options and not waves.has(id):
			waves[id] = u.run.preview_node(id).waves
	for id in nodes:
		var node: Dictionary = nodes[id]
		var siblings: Array = rows[node.depth]
		var x: float = 163+(u.width-326)*node.depth/(d.chapter_map.total_stages-1)
		var y: float = 307+(siblings.find(id)-(siblings.size()-1)*0.5)*211+node.offset_y
		points[id] = Vector2(x,y)
	# The gold approach marks the march from the city to the first outpost.
	var start: Vector2 = points[d.chapter_map.start_node]
	Chart.path(u,Vector2(-56,start.y+30),start,BRASS,true)
	# Inactive links sit behind the available links and the solid trail.
	for layer in 3:
		for id in nodes:
			for target in nodes[id].next:
				var walked: bool = id in d.visited_nodes and target in d.visited_nodes
				var next: bool = id == d.current_node and target in options
				if layer != (2 if walked else (1 if next else 0)):
					continue
				var tint: Color = [Color("52647b"),u.ICE,BRASS][layer]
				if next and preview and preview.node.id == target:
					tint = u.GOLD
				Chart.path(u,points[id],points[target],tint,walked)
	for id in nodes:
		_node(u,nodes[id],points[id],id in options)
	_details(u)
	if menu:
		u.menu()


func _node(u, node: Dictionary, p: Vector2, reachable: bool) -> void:
	var here: bool = node.id == u.run.d.current_node
	var done: bool = node.id in u.run.d.visited_nodes
	var chosen: bool = preview and preview.node.id == node.id
	var r := Rect2(p-Vector2(109,82),Vector2(218,164))
	var tint: Color = BRASS if done else u.EDGE
	if reachable:
		u.regions["node/"+node.id] = r
		var light: Color = u.GOLD if chosen else u.ICE
		tint = light.lerp(Color.WHITE,0.18+0.18*sin(3*pulse))
		u.glow(p,380,Color(light,0.27+0.09*sin(3*pulse)))
		u.hud._plate(u,r.grow(4),DARK,tint,21)
	if here:
		u.glow(p,364,Color(u.GOLD,0.33))
	var fill := Color("20212a") if chosen else Color("0d1b2b")
	u.hub._frame(u,r,tint,fill)
	u.label(node.name,p.x,p.y-51,23,u.GOLD if here or chosen else u.CREAM,true)
	if done:
		var mark := p+Vector2(82,-51)
		Ink.polyline(u,[mark+Vector2(-8,0),mark+Vector2(-2,6),mark+Vector2(9,-8)],u.GOLD,3,true)
		if here:
			_carrier(u,p+Vector2(-6,35),0.43,0)
		else:
			u.sigil(p+Vector2(0,20),33,BRASS)
			u.hud._mark(u,p+Vector2(0,20),"flag",u.GOLD,1.12)
		return
	# Distant nodes only advertise the fixed objective, never roll a future plan.
	var boss: String = node.get("stage_boss","boss_monarch" if node.is_boss_node else "")
	var timed := {}
	for i in node.wave_count:
		var spec: Dictionary = waves[node.id][i] if reachable else u.Campaign.Waves.chapter_spec(
			"%s:%d"%[node.id,i+1],u.run.d.rules_version)
		if spec.get("wave_type","") in ["timed_siege","timed_hold"]:
			timed = spec
	var gold: int = node.get("stage_trophy_gold",0)
	if boss:
		Actors.draw_portrait(u,boss,[],Rect2(p.x-92,p.y-40,42,42),true)
		u.label("首领 · "+Units.DEFS[boss].name,p.x+21,p.y-19,18,u.RED,true)
	if timed:
		u.hud._mark(u,p+Vector2(-79,15),"HOLD" if timed.wave_type=="timed_hold" else "ATTACK",u.ICE,0.65)
		u.label(_goal(timed),p.x+15,p.y+15,19,u.ICE)
	else:
		var y := p.y+(17 if gold else (26 if boss else 0))
		var size := 36 if gold else 48
		for i in 2:
			var x := p.x-74+49*i
			Actors.draw_portrait(u,node.threats[i],[],Rect2(x-size/2.0,y-size/2.0,size,size),true)
			u._draw_organ_badge(u,node.organs[i],Rect2(x+97-size/2.0,y-size/2.0,size,size))
		Ink.line(u,Vector2(p.x,y-14),Vector2(p.x,y+14),BRASS,1.2)
	if gold:
		var blueprint := "血肉熔炉蓝图 · " if node.blueprint_reward=="furnace" else ""
		u.label(blueprint+"+%d金"%gold,p.x,p.y+51,18,u.GOLD,true)
	elif not boss and not timed:
		u.label("敌军",p.x-50,p.y+52,18,u.MUTED)
		u.label("可掉落",p.x+49,p.y+52,18,u.MUTED)
	if chosen:
		u.hud._gem(u,p-Vector2(0,84),10,u.GOLD)
	if not reachable:
		u.hud._plate(u,r.grow(-2),Color("040b182c"),Color("3f5066"),19)


func _details(u) -> void:
	var x: float = u.width/2
	u.hub._frame(u,Rect2(28,530,u.width-56,163),BRASS)
	if not preview:
		u.hub._rule(u,x,585,218,BRASS)
		u.label("选择下一关",x,633,26,u.GOLD,true)
		return
	u.label(preview.node.name,x-485,586,28,u.GOLD,true)
	for i in 2:
		Actors.draw_portrait(u,preview.node.threats[i],[],Rect2(x-582+46*i,609,49,59),true)
		u._draw_organ_badge(u,preview.node.organs[i],Rect2(x-481+46*i,618,42,42))
	Ink.line(u,Vector2(x-485,620),Vector2(x-485,658),BRASS,1.2)
	for i in preview.waves.size():
		var wave: Dictionary = preview.waves[i]
		var y: float = 611+(i-(preview.waves.size()-1)*0.5)*42
		u.hud._gem(u,Vector2(x-373,y),6,u.ICE)
		u.label("%d  %s"%[i+1,wave.name],x-355,y,20,u.CREAM,true,true)
		u.label(_goal(wave),x-101,y,19,u.RED if wave.wave_type!="normal" else u.MUTED)
	Ink.line(u,Vector2(x-14,564),Vector2(x-14,657),BRASS)
	var m: Dictionary = preview.migration
	var ratio: float = Lords.traits(u.run.d.lord_id).get("migration_ratio",C.MIGRATION_REPAIR_RATIO)
	u.label("整城随行" + ("  ·  修复损伤 %d%%" % roundi(ratio*100) if m.repair else ""),
		x+154,584,20,u.CREAM,true)
	u.label(_repair(m),x+154,632,21,u.ICE)
	u.button("migrate",Rect2(x+322,575,256,72),"迁城启程","gold",26)


# Articulated bone struts carry a cluster of towers. Time here never advances simulation.
func _carrier(u,p: Vector2,scale: float,t: float) -> void:
	u.draw_set_transform(p,0,Vector2.ONE*scale)
	var bone := Color("cabda7")
	var steel := Color("536677")
	u.glow(Vector2(0,-52),312,Color("55d6ff73"))
	for side in [-1,1]:
		for i in 4:
			var x := -86+i*54.0
			var stride: float = t*TAU*2+i*PI+side*PI*0.5
			var knee := Vector2(x-25+sin(stride)*13,32)
			var foot := Vector2(x+cos(stride)*21,74-maxf(0,sin(stride))*15)
			var leg := PackedVector2Array([Vector2(x,0),knee,foot])
			var color := bone if side==1 else steel
			Ink.polyline(u,leg,DARK,14,true)
			Ink.polyline(u,leg,color,7,true)
			Ink.circle(u,knee,7,color,true,-1,true)
			Ink.circle(u,knee,3,DARK)
			Ink.fill(u,[foot-Vector2(7,5),foot+Vector2(16,5),foot+Vector2(-6,5)],color)
	# Closed parapet and tiny lit windows keep the silhouette readable at map scale.
	u.draw_rect(Rect2(-108,-55,193,41),DARK)
	for i in 7:
		var h: float = [60,103,74,134,82,107,53][i]
		Chart.spire(u,Vector2(-96+i*29,-16),h,u.GOLD if i%2 else steel.lightened(0.48))
	for i in 17:
		var a := Vector2(-114+i*12,-46)
		u.draw_rect(Rect2(a,Vector2(8,18)),Color("24354b"))
		Ink.line(u,a+Vector2(4,5),a+Vector2(4,13),u.GOLD if i%3 else u.ICE,2,true)
	Ink.fill(u,[Vector2(-137,-20),Vector2(92,-20),Vector2(103,8),Vector2(-72,28)],DARK)
	Ink.line(u,Vector2(-137,-20),Vector2(98,-20),u.GOLD,4,true)
	for i in 9:
		var x := -102+i*21
		Ink.polyline(u,[Vector2(x,-15),Vector2(x-6,2),Vector2(x+5,24)],steel,9,true)
		Ink.line(u,Vector2(x,-15),Vector2(x-6,2),bone,4,true)
	# Long horn, hollow eye, angular jaw and a row of ivory teeth.
	Ink.fill(u,[Vector2(65,-68),Vector2(102,-28),Vector2(133,-16),Vector2(156,13),
		Vector2(112,12),Vector2(91,24),Vector2(69,2),Vector2(83,-22)],bone)
	Ink.fill(u,[Vector2(68,-57),Vector2(90,-23),Vector2(78,0),Vector2(110,15),
		Vector2(89,28),Vector2(64,1),Vector2(81,-22)],steel)
	Ink.fill(u,[Vector2(94,-15),Vector2(127,-9),Vector2(104,6)],DARK)
	Ink.line(u,Vector2(102,-5),Vector2(118,-8),u.ICE,4,true)
	u.glow(Vector2(109,-6),60,Color("16d9ffce"))
	for i in 5:
		var a := Vector2(111+i*9,11)
		Ink.fill(u,[a,a+Vector2(8,0),a+Vector2(4,10+i%2*5)],bone)
	Ink.polyline(u,[Vector2(89,16),Vector2(112,36),Vector2(148,29)],steel,7,true)
	u.draw_set_transform(Vector2.ZERO)


func migration(u,t: float) -> void:
	Chart.night(u,t)
	var x: float = u.width/2
	var stop := x+366
	var m: Dictionary = u.run.d.last_migration
	var target := Vector2(stop,319)
	u.glow(target,300,Color(u.GOLD,0.46))
	u.sigil(target,72,u.GOLD)
	u.hud._mark(u,target,"flag",u.GOLD,1.86)
	u.draw_line(Vector2(0,452),Vector2(u.width,452),Color("060b14"),8)
	u.draw_line(Vector2(0,448),Vector2(stop,448),BRASS,2)
	for i in 12:
		u.diamond(Vector2(stop-i*72,448),5,u.GOLD)
	var cx := lerpf(x-382,stop-191,smoothstep(0,0.87,t))
	_carrier(u,Vector2(cx,352+sin(t*TAU*4)*4),1.21,t)
	u.glow(Vector2(cx,454),312,Color("4ac3ff3b"))
	u.hub._rule(u,x,523,228,BRASS)
	u.label("抵达 · "+u.run.d.wave.node_name,x,579,38,u.GOLD,true)
	u.label(_repair(m),x,639,24,u.ICE)
	u.label("点按跳过",u.width-98,667,18,u.MUTED)
	u.regions.skip_migration = Rect2(0,0,u.width,720)
