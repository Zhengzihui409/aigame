extends RefCounted
## Only the selected destination and animation clock live here. Campaign owns the route.
const ArmyTheme = preload("res://army/view/army_theme.gd")
const Chart = preload("res://army/view/army_world_ui.gd")
const Ink = preload("res://army/view/army_ink.gd")
const Lords = preload("res://army/data/lords.gd")
const Units = preload("res://army/data/units.gd")
const C = preload("res://army/data/config.gd")
const SECONDS := 1.08
const LANDMARKS := {"n0":Vector2(.142,.56), "n1a":Vector2(.35,.39), "n1b":Vector2(.351,.70),
	"n2a":Vector2(.64,.40), "n2b":Vector2(.652,.70), "n3":Vector2(.864,.52)}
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


func draw(u) -> void:
	var w: float = u.width
	var d: Dictionary = u.run.d
	ArmyTheme.draw_scene(u,"fog_map",Rect2(0,0,w,720))
	u.draw_primitive([Vector2.ZERO,Vector2(w,0),Vector2(w,103),Vector2(0,103)],
		[Color("091522c2"),Color("091522c2"),Color("09152200"),Color("09152200")],[])
	u.button("home",Rect2(24,18,104,50),"← 主城")
	u.label("雾谷",194,42,30,u.CREAM,true)
	u.label("%d/%d 关    ·    %d/%d 波"%[d.stage_index,d.chapter_map.total_stages,d.history.size(),
		d.chapter_map.total_waves],361,43,20)
	u.resources(w-526,43)
	u.button("menu",Rect2(w-80,18,54,50),"")
	u.hud._mark(u,Vector2(w-53,43),"menu",u.CREAM,.8)
	var nodes: Dictionary = d.chapter_map.nodes
	var options: Array = u.run.available_next_nodes()
	var points := {}
	for id in nodes:
		points[id] = Chart.pin(w,LANDMARKS[id])
		if id in options and not waves.has(id):
			waves[id] = u.run.preview_node(id).waves
	for layer in 3:
		for id in nodes:
			for target in nodes[id].next:
				var walked: bool = id in d.visited_nodes and target in d.visited_nodes
				var next: bool = id == d.current_node and target in options
				if layer != (2 if walked else (1 if next else 0)):
					continue
				var lit: bool = next and preview and preview.node.id==target
				Chart.path(u,points[id],points[target],u.GOLD if walked or lit else (u.ICE if next else Color("a8b8c585")),walked)
	for id in nodes:
		_node(u,nodes[id],points[id],id in options)
	if preview:
		_details(u)
	else:
		u.panel(Rect2(w/2-132,621,264,57))
		u.label("选择下一关",w/2,649,23,u.CREAM,true)
	if menu:
		u.menu()


func _node(u,node: Dictionary,p: Vector2,reachable: bool) -> void:
	var done: bool = node.id in u.run.d.visited_nodes
	var chosen: bool = preview and preview.node.id==node.id
	var r := Rect2(p-Vector2(78,24),Vector2(156,48))
	var tint: Color = u.GOLD if chosen or done else (u.ICE if reachable else u.MUTED)
	if reachable:
		u.regions["node/"+node.id] = r.grow_side(SIDE_TOP,90)
		tint = tint.lerp(Color.WHITE,0.14+0.14*sin(3*pulse))
	ArmyTheme.thin_plate(u,r,ArmyTheme.SLATE_GLASS,Color(tint,.84 if reachable else .42),24)
	if node.id==u.run.d.current_node:
		ArmyTheme.draw_building_wc(u,"hall",Rect2(p-Vector2(72,21),Vector2(43,42)))
	elif done:
		Ink.polyline(u,[p+Vector2(-61,0),p+Vector2(-54,6),p+Vector2(-43,-8)],tint,2,true)
	else:
		u.hud._mark(u,p-Vector2(52,0),"flag",tint,.7)
	u.label(node.name,p.x+15,p.y,20,tint,true)
	if chosen:
		u.diamond(p-Vector2(0,24),6,tint)


func _details(u) -> void:
	var x: float = u.width/2
	var node: Dictionary = preview.node
	ArmyTheme.thin_plate(u,Rect2(x-622,567,1244,142),Color("091421ee"))
	var boss := ""
	for i in preview.waves.size():
		var wave: Dictionary = preview.waves[i]
		var y: float = 637+(i-(preview.waves.size()-1)*.5)*42
		if wave.get("boss_kind",""):
			boss = wave.boss_kind
		u.label("%d   %s"%[i+1,_goal(wave)],x-393,y,18,u.CREAM if wave.wave_type=="normal" else u.RED,false,true)
		var counts := {}
		for row in wave.plan:
			counts[row.kind] = counts.get(row.kind,0)+row.count
		var stride := minf(76,341.0/counts.size())
		for j in counts.size():
			var k: String = counts.keys()[j]
			var left := x-204+j*stride
			ArmyTheme.draw_unit_wc(u,k,Rect2(left,y-19,36,38),true)
			u.label(str(counts[k]),left+46,y,18,u.MUTED)
	if boss:
		ArmyTheme.draw_boss_splash(u,boss,Rect2(x-609,577,190,106))
		u.panel(Rect2(x-609,660,190,37))
		u.label(node.name+(" · 狂怒" if boss=="boss_monarch" and u.run.d.rules_version>=10 else ""),x-514,678,19,u.CREAM,true)
	else:
		u.label(node.name,x-516,637,24,u.CREAM,true)
	var m: Dictionary = preview.migration
	u.label(_repair(m),x+246,606,19,u.ICE)
	for i in node.organs.size():
		u._draw_organ_badge(u,node.organs[i],Rect2(x+148+47*i,639,44,44))
	if node.get("blueprint_reward","")=="furnace":
		ArmyTheme.draw_resource_wc(u,"blueprint",Rect2(x+243,638,45,45))
	if node.get("stage_trophy_gold",0):
		u.label("+%d金"%node.stage_trophy_gold,x+332,661,19,u.GOLD)
	u.button("migrate",Rect2(x+387,608,211,60),"迁城启程","primary",24)


static func manifest(city: Dictionary) -> Array:
	var list := []
	for id in ["hall","workshop","barrack_0","barrack_1"]+city.plots:
		if id and id in city.buildings:
			var b: Dictionary = city.buildings[id]
			list.append({"id":id,"kind":b.kind,"level":b.level})
	return list


static func caravan(u,scene: String,t: float,caption: String,status: String) -> void:
	var x: float = u.width/2
	var canvas := Rect2(0,0,u.width,720)
	ArmyTheme.draw_scene(u,scene,canvas,u.width>1440)
	var list := manifest(u.prep)
	var span := 76*list.size()
	ArmyTheme.thin_plate(u,Rect2(x-span*.5-9,22,span+18,90),Color("0b1421b0"))
	for i in list.size():
		var cx := x+76*(i-(list.size()-1)*.5)
		ArmyTheme.draw_building_wc(u,list[i].kind,Rect2(cx-34,26,68,66))
		for j in list[i].level:
			u.diamond(Vector2(cx+(j-(list[i].level-1)*.5)*11,99),3,u.GOLD)
	u.shade_foot()
	u.label(caption,x,592,34,u.CREAM,true)
	u.icon("shield",Vector2(x-146,648),40)
	u.label(status,x+12,648,21,u.ICE)
	u.draw_rect(Rect2(x-165,688,330,2),u.EDGE)
	u.draw_rect(Rect2(x-165,688,330*t,2),u.GOLD)
	u.label("跳过  →",u.width-78,666,18,u.MUTED)


func migration(u,t: float) -> void:
	var d: Dictionary = u.run.d
	var status := "城门  %d / %d"%[u.prep.gate_hp,C.GATE_HP]
	if d.last_migration and d.stage_wave==1 and d.last_migration.gate_after==u.prep.gate_hp:
		status = _repair(d.last_migration)
	caravan(u,d.current_node,t,"抵达 · "+d.wave.node_name,status)
	u.regions.skip_migration = Rect2(0,0,u.width,720)
