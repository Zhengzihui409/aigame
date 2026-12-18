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
		"timed_siege": return "%d秒内破营" % (wave.get("time_limit_ticks",C.SIEGE_LIMIT)*C.STEP)
		"timed_hold": return "守住城门%d秒" % (wave.get("time_limit_ticks",C.HOLD_LIMIT)*C.STEP)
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
	ArmyTheme.action(u,"home",Rect2(26,16,64,56),"gate")
	u.label("雾谷",194,42,30,u.CREAM,true)
	u.label("%d/%d 关    %d/%d 波"%[d.stage_index,d.chapter_map.total_stages,d.history.size(),
		d.chapter_map.total_waves],361,43,20)
	u.resources(w-526,43)
	ArmyTheme.action(u,"menu",Rect2(w-80,18,54,50),"menu")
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
		ArmyTheme.expedition_menu(u)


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
		if wave.wave_type=="boss_hunt" and wave.get("boss_kind",""):
			boss = wave.boss_kind
		u.label("%d   %s"%[i+1,_goal(wave)],x-393,y,18,u.CREAM if wave.wave_type=="normal" else u.RED,false,true)
		var counts := {}
		for row in wave.plan:
			counts[row.kind] = counts.get(row.kind,0)+row.count
		# Keep portraits and counts inside the wave column, including six-kind plans.
		var stride := minf(72,322.0/maxi(1,counts.size()))
		var portrait := minf(36,stride-22)
		for j in counts.size():
			var k: String = counts.keys()[j]
			var left := x-194+j*stride
			ArmyTheme.draw_unit_wc(u,k,Rect2(left,y-18,portrait,36),true)
			u.label(str(counts[k]),left+portrait+11,y,18,u.MUTED)
	if boss:
		ArmyTheme.draw_boss_splash(u,boss,Rect2(x-609,577,190,106))
		u.panel(Rect2(x-609,660,190,37))
		u.label(node.name+("   狂怒" if boss=="boss_monarch" and u.run.d.rules_version>=10 else ""),x-514,678,19,u.CREAM,true)
	else:
		u.label(node.name,x-516,637,24,u.CREAM,true)
	for divider in [-408,137,371]:
		u.draw_line(Vector2(x+divider,586),Vector2(x+divider,689),u.EDGE)
	var m: Dictionary = preview.migration
	u.label(_repair(m),x+254,607,19,u.ICE)
	for i in node.organs.size():
		u._draw_organ_badge(u,node.organs[i],Rect2(x+150+46*i,639,42,42))
	if node.get("blueprint_reward","")=="furnace":
		ArmyTheme.draw_resource_wc(u,"blueprint",Rect2(x+245,638,42,44))
	if node.get("stage_trophy_gold",0):
		u.label("+%d金"%node.stage_trophy_gold,x+326,661,19,u.GOLD)
	u.button("migrate",Rect2(x+387,608,211,60),"迁城启程","primary",24)


static func manifest(city: Dictionary) -> Array:
	var list := []
	for id in ["hall","workshop","barrack_0","barrack_1"]+city.plots:
		if id and id in city.buildings:
			var b: Dictionary = city.buildings[id]
			var item := {"id":id,"kind":b.kind,"level":b.level,"plot":b.plot_index}
			if b.kind=="barrack" and not city.has("field"):
				var index: int = city.barracks.find_custom(func(slot): return slot.instance_id==id)
				item.lane = city.barracks[index].lane
			list.append(item)
	return list


static func departure_scene(wide: bool) -> String:
	return "victory_departure" if ArmyTheme.scene_texture("victory_departure",wide)!=null else "migrate_king"


# Source UVs become canvas UVs after the same centered crop as the illustration.
static func deck_for(scene: String,wide: bool,width := 0.0) -> Dictionary:
	var deck := ArmyTheme.caravan_deck(scene,wide)
	if width <= 0 or deck.is_empty():
		return deck
	var tex := ArmyTheme.scene_texture(scene,wide)
	var size := tex.get_size()
	var crop := ArmyTheme.cover_region(tex,Rect2(0,0,width,720))
	deck.center = (deck.center*size-crop.position)/crop.size
	deck.lantern = (deck.lantern*size-crop.position)/crop.size
	deck.span *= size/crop.size
	deck.scale *= size.y/crop.size.y
	return deck


# Fixed plot coordinates leave a gap where the player has not built yet.
static func shell_slots(city: Dictionary,deck: Dictionary,width: float,t: float) -> Array:
	var size := Vector2(width,720)
	var span: Vector2 = deck.span*size
	var center: Vector2 = deck.center*size
	var stride := sin(t*PI*4.0)
	var scale := minf(deck.scale,span.x/330.0)
	var list := manifest(city)
	for item in list:
		var offset: float = {"hall":-.13,"barrack_0":-.26,"barrack_1":.26,"workshop":0.0}.get(item.id,0.0)
		if item.plot>=0:
			offset = [-.39,.13,.39][item.plot]
		var crest: bool = item.kind in ["hall","mine","furnace"]
		var depth := -.78 if crest else (-.23 if item.plot>=0 else .88)
		var y := (depth+offset*offset*2.7)*span.y + absf(stride)*4.5 + stride*offset*2.4
		var foot := center+Vector2(offset*span.x*deck.dir,y)
		var src: Rect2 = ArmyTheme.CELLS.buildings_wc[item.kind][0]
		var w: float = (89 if item.kind=="hall" else 73)*scale*(1+.17*(item.level-1))
		var extent := Vector2(w,w/src.size.aspect())
		item.rect = Rect2(foot-extent*Vector2(.5,1),extent)
	list.sort_custom(func(a,b): return a.rect.end.y<b.rect.end.y)
	return list


static func _banner(u,p: Vector2,scale: float,dir: float,tint: Color,time: float) -> void:
	var tip := p-Vector2(0,21*scale)
	Ink.line(u,p,tip,Color("22202a"),2*scale,true)
	var fold := sin(5*time+p.x)*3
	var tail := tip+Vector2(-dir*23,fold)*scale
	var mid := tip+Vector2(-dir*14,4-fold)*scale
	Ink.fill(u,[tip,tail,mid,tail+Vector2(0,10*scale),tip+Vector2(0,9*scale)],tint)
	Ink.line(u,tip,tail,Color("f4d79d"),scale,true)
	u.diamond(tip,2*scale,u.GOLD)


static func _rooftop(u,item: Dictionary,dir: float,time: float) -> void:
	var r: Rect2 = item.rect
	var kind: String = item.kind
	var level: int = item.level
	var k := r.size.x/80.0
	var foot := Vector2(r.get_center().x,r.end.y)
	var roof := r.position+Vector2(.5,.1)*r.size
	u.draw_set_transform(foot-Vector2(0,4*k),0,Vector2(1,.23))
	u.glow(Vector2.ZERO,r.size.x*1.5,Color("121e27d9"))
	u.draw_set_transform(Vector2.ZERO)
	ArmyTheme.draw_building_wc(u,kind,r)
	# The building helper exposes only a locked flag. Tint within the same alpha mask.
	u.draw_texture_rect_region(ArmyTheme.atlas("buildings_wc"),r,ArmyTheme.CELLS.buildings_wc[kind][0],Color("dce6f2",.6))
	var light := .8+.15*sin(time*6.0+foot.x)
	var window := r.position+Vector2(.67,.61)*r.size
	if level>=2:
		u.glow(window,36*k,Color(1,.58,.19,light))
		u.draw_rect(Rect2(window-Vector2(2,3)*k,Vector2(4,6)*k),Color("ffe6a2"))
		_banner(u,roof+Vector2(10,6)*k,k,dir,Color("965041"),time)
	if level>=3:
		var tip := roof-Vector2(0,28*k)
		Ink.fill(u,[roof-Vector2(4,0)*k,tip,roof+Vector2(4,0)*k],Color("162531"))
		Ink.line(u,tip-Vector2(5,-9)*k,tip+Vector2(5,9)*k,Color("292637"),2*k,true)
		u.diamond(tip,2.5*k,u.GOLD)
		u.glow(foot-Vector2(0,20*k),56*k,Color(1,.58,.23,.7*light))
	match kind:
		"barrack":
			var cloth := Color("306994") if item.get("lane",0)==0 else Color("ad423c")
			_banner(u,r.position+Vector2(.31,.14)*r.size,k,dir,cloth,time)
		"mine":
			u.glow(r.position+r.size*Vector2(.76,.49),54*k,Color(1,.65,.18,light))
		"furnace":
			var hearth := r.position+r.size*Vector2(.58,.68)
			u.glow(hearth,86*k,Color(1,.18,.04,light))
			u.glow(hearth,39*k,Color("ffb231"))
			u.diamond(hearth,4*k,Color("fff5b2"))
		"altar","morgue":
			var soul := r.get_center()
			var tint := Color("7affee") if kind=="altar" else Color("8dbbff")
			u.glow(soul,69*k,Color(tint,light))
			for i in 5:
				var f := fposmod(time*.42+i*.2,1)
				var p := soul+Vector2(23*sin(i*12+f),12-52*f)*k
				u.glow(p,15*k,Color(tint,1-f))
				u.diamond(p,2*k,Color(tint,1-f))
	if kind in ["mine","workshop","furnace"] or level>=3:
		var stack := roof
		if kind=="workshop":
			stack = r.position+r.size*Vector2(.27,.05)
		elif kind=="mine":
			stack = r.position+r.size*Vector2(.35,.08)
		elif kind=="furnace":
			stack = r.position+r.size*Vector2(.48,.03)
		var height := (98 if kind=="furnace" else 54)*k
		for i in 12:
			var f := fposmod(time*.54+stack.x+i/12.0,1)
			var p := stack+Vector2(-dir*(f*34+sin(f*8+time)*7)*k,-height*f)
			u.glow(p,(14+42*f)*k,Color(.8,.84,.88,.48*(1-f)))


static func draw_caravan(u,scene: String,t: float,departure: bool) -> void:
	var canvas := Rect2(0,0,u.width,720)
	var wide: bool = u.width>1440
	var deck := deck_for(scene,wide,u.width)
	var time: float = u.visual_time
	ArmyTheme.draw_scene(u,scene,canvas,wide)
	for item in shell_slots(u.prep,deck,u.width,t):
		_rooftop(u,item,deck.dir,time)
	var lamp: Vector2 = deck.lantern*canvas.size+Vector2(6*sin(t*TAU*2+time),2*cos(time*5))
	u.glow(lamp,76*deck.scale,Color(1,.59,.16,.7+.15*sin(time*6)))
	u.glow(lamp,23*deck.scale,Color("ffe9ac"))
	for i in 8:
		var x := fposmod(237*i-time*27*deck.dir,u.width+250)-125
		u.draw_set_transform(Vector2(x,465+97*sin(i*8+time*.3)),0,Vector2(1,.17))
		u.glow(Vector2.ZERO,420,Color("c2d8e929"))
	u.draw_set_transform(Vector2.ZERO)
	if departure:
		for i in 24:
			var f := fposmod(i/24.0+time*.28,1.0)
			var ember := Vector2(deck.center.x*u.width-deck.dir*(156+395*f),571-27*f+21*sin(i*7+time))
			u.glow(ember,24,Color(1,.61,.18,.64*(1-f)))
			u.diamond(ember,2,Color(u.GOLD,1-f))


static func caravan(u,scene: String,t: float,caption: String,status: String,departure := false) -> void:
	var x: float = u.width/2
	draw_caravan(u,scene,t,departure)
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
	caravan(u,"migrate_"+ArmyTheme.DESTINATIONS[d.current_node],t,"抵达"+d.wave.node_name,status)
	u.regions.skip_migration = Rect2(0,0,u.width,720)
