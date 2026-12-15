extends RefCounted
## The parked citadel is a view over the profile. It owns no city resources.
const C = preload("res://army/data/config.gd")
const Starters = preload("res://army/data/starters.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")
const Lords = preload("res://army/data/lords.gd")
const City = preload("res://army/sim/army_city.gd")
const Actors = preload("res://army/view/army_actors.gd")
const Citadel = preload("res://army/view/army_citadel.gd")
const GROUND = preload("res://army/art/citadel_ground.png")
const NIGHT := Color("080f1d")
const BRASS := Color("c69458")
const FROST := Color("64bcd7")
const FIRE := Color("ff9347")
const ATLAS := {"units":"兵种", "organs":"器官", "enemies":"敌军"}
const PER_PAGE := 8
const RECORDS := 3
const ATLAS_PAGE := 10
var hall_tab := "lords"
var page := ""
var category := "units"
var sheet := 0
var detail := {}


func back() -> bool:
	if detail:
		detail = {}
	elif page:
		page = ""
		sheet = 0
	else:
		return false
	return true


func act(u, action: String) -> void:
	var id := action.get_slice("/",1)
	match action.get_slice("/",0):
		"close": back()
		"creations","atlas","monument","hall":
			page = action
			sheet = 0
		"atlas_tab":
			category = id
			sheet = 0
		"hall_tab": hall_tab = id
		"organs": u.workshop.organ_page = int(id)
		"sheet": sheet = int(id)
		"entry":
			u.workshop.organ_page = 0
			detail = u.profile.codex_summary()[category][int(id)]
		"creation":
			u.workshop.organ_page = 0
			var found: Dictionary = u.profile.d.creations[id]
			var card := Units.card("",found.kind)
			for part in found.grafts_list:
				card.grafts[part] = ""
			detail = City.resolve_card(City.initial_state("default",u.profile.d.selected_lord,true),card)
			detail.first_seed = found.first_seed
		"lord":
			var old: String = u.profile.d.selected_lord
			if not u.archive_error and u.profile.select_lord(id):
				if not u.profile.save(u.profile_slot):
					u.profile.select_lord(old)
					u.tell("领主未能保存")
				else:
					u.sound.play("relic")
		"starter":
			var old: String = u.profile.d.selected_starter
			if u.profile.has_starter_choice() and not u.archive_error and u.profile.select_starter(id):
				if not u.profile.save(u.profile_slot):
					u.profile.select_starter(old)
					u.tell("起始编组未能保存")
				else:
					u.sound.play("forge")


func draw(u) -> void:
	_night(u)
	if page == "":
		_district(u)
		return
	var x: float = u.width/2
	u.draw_rect(Rect2(0,0,u.width,720),Color("030810bd"))
	_frame(u,Rect2(x-613,26,1226,668),BRASS)
	u.button("close",Rect2(x+481,49,106,49),"返回")
	match page:
		"monument": _monument(u,x)
		"hall": _hall(u,x)
		_: _book(u,x)
	if detail:
		if page == "creations" or category == "units":
			u.workshop._details(u,x,detail)
			if page == "creations":
				u.label("初见种子  %d"%detail.first_seed,x-362,308,18,u.MUTED)
		else:
			_info(u,x,detail)


func _frame(u, r: Rect2, tint: Color, fill := NIGHT) -> void:
	u.hud._plate(u,r,fill,tint,19)
	u.hud._plate(u,r.grow(-6),fill,tint.darkened(0.48),15)
	for sx in [-1,1]:
		for sy in [-1,1]:
			var p := r.get_center()+(r.size/2-Vector2(12,12))*Vector2(sx,sy)
			u.hud._gem(u,p,4,tint)


func _rule(u, x: float, y: float, half: float, color: Color) -> void:
	for side in [-1,1]:
		u.draw_line(Vector2(x+10*side,y),Vector2(x+half*side,y),Color(color,0.54),1)
		u.diamond(Vector2(x+half*side,y),3,color)
	u.hud._gem(u,Vector2(x,y),5,color)


func _night(u) -> void:
	var w: float = u.width
	# Align the original valley's moon with the open space above the forge.
	var offset := w*0.251 - 576
	u.draw_texture_rect(u.VALLEY,Rect2(offset,-17,1920,720),false,Color("b7dcf5"))
	for i in ceili(w/46):
		var x := i*46.0
		u.draw_rect(Rect2(x,248,32,17),Color("132234"))
		u.draw_line(Vector2(x,248),Vector2(x+32,248),Color("657d92"),2)
	u.draw_texture_rect_region(GROUND,Rect2(0,262,w,458),Rect2(183,1021,1017,587))
	u.draw_rect(Rect2(0,262,w,458),Color("06122670"))
	u.draw_line(Vector2(0,263),Vector2(w,263),Color("182534"),4)
	u.draw_texture_rect(u.HALO,Rect2(-w*0.5,140,w*2,241),false,Color("90d5ec47"))
	for i in 2:
		var a := Color("030817c9")
		var b := Color("03081700")
		var y := 720.0*i
		var h := y+190 if i == 0 else y-204
		u.draw_primitive([Vector2(0,y),Vector2(w,y),Vector2(w,h),Vector2(0,h)],[a,a,b,b],[])
	for i in 56:
		var p := Vector2(fposmod(i*391.7,w),225+sin(i*33.5)*152)
		u.diamond(p,1.2+i%3*0.57,Color(u.ICE,0.26+0.1*(i%5)))


func _district(u) -> void:
	var w: float = u.width
	var d: Dictionary = u.profile.d
	var counts: Dictionary = u.profile.atlas_counts()
	var count: int = counts.discovered
	var total: int = counts.total
	var x := w*0.46
	var forge := w*0.155
	var stone := w*0.708
	var hall := w*0.876
	u.draw_rect(Rect2(0,0,w,78),Color("060c18e6"))
	u.draw_line(Vector2(0,77),Vector2(w,77),BRASS,1)
	u.icon("tower",Vector2(60,37),65)
	u.label("长 夜 孤 城",198,36,36,u.GOLD,true)
	var stats := ["胜 / 总   %d / %d"%[d.stats.wins,d.stats.total_runs],
		"造物  %d"%d.creations.size(), "图鉴  %d / %d"%[count,total]]
	for i in 3:
		var cx := w*0.54+(i-1)*190
		u.hud._gem(u,Vector2(cx-82,38),6,u.GOLD if not i else u.ICE)
		u.label(stats[i],cx,37,20,u.CREAM)
	u.button("mute",Rect2(w-182,14,61,49),"")
	u.hud._mark(u,Vector2(w-152,39),"silent" if u.sound.muted else "mute",u.GOLD,0.9)
	u.button("exit",Rect2(w-110,14,84,49),"退出")

	_facade(u,Vector2(stone,278),"altar",3,1.60,FROST)
	_obelisk(u,Vector2(stone,231))
	_facade(u,Vector2(hall,502),"hall",2,1.62,FIRE)
	_facade(u,Vector2(forge,418),"workshop",3,1.94,FROST)
	_facade(u,Vector2(x,415),"hall",3,1.99,FIRE)
	for side in [-1,1]:
		var p := Vector2(x+side*75,384)
		u.glow(p,112,Color(FIRE,0.74))
		Citadel._fire(u,p,38,side)
	u.glow(Vector2(x,362),165,Color(FIRE,0.49))
	Citadel._fire(u,Vector2(x,387),70,0.3)
	for i in 24:
		var p := Vector2(x+sin(i*3.51)*(29+i%7),295+i*3.7)
		u.diamond(p,1.4,Color(u.GOLD,0.76))
	_plaque(u,"monument",stone,311,219,"纪念碑","战绩  %d"%d.stats.total_runs,168)
	_plaque(u,"hall",hall,533,253,"领主大厅",Lords.DEFS[d.selected_lord].name,136)
	_plaque(u,"creations",forge,453,289,"缝魂工坊","造物 %d  ·  图鉴 %d/%d"%[d.creations.size(),count,total],228)
	_gate(u,x)
	if u.archive_error:
		u.panel(Rect2(w/2-238,86,476,46),NIGHT,u.RED)
		u.label(u.archive_error,w/2,109,20,u.RED)


func _facade(u,p: Vector2,kind: String,level: int,scale: float,tint: Color) -> void:
	u.draw_set_transform(p,0,Vector2.ONE*scale)
	u.draw_texture_rect(Actors.SHADOW,Rect2(-118,-28,236,68),false)
	u.glow(Vector2(0,-54),240,Color(tint,0.26))
	Citadel.facade(u,Vector2.ZERO,kind,level)
	u.draw_set_transform(Vector2.ZERO)


func _obelisk(u,p: Vector2) -> void:
	for side in [-1,1]:
		var edge := p+Vector2(19*side,0)
		u.draw_colored_polygon([p+Vector2(0,-85),edge,p+Vector2(side*15,26),p+Vector2(0,32)],
			Color("30445e") if side < 0 else NIGHT)
		u.draw_line(p+Vector2(0,-85),edge,u.GOLD,1.5,true)
	u.hud._mark(u,p+Vector2(0,-13),"skull",u.GOLD,0.70)
	u.glow(p+Vector2(0,-55),78,Color(FROST,0.8))
	u.hud._gem(u,p+Vector2(0,-55),8,u.ICE)


func _plaque(u,key: String,x: float,y: float,w: float,title: String,sub: String,h: float) -> void:
	var box := Rect2(x-w/2,y,w,84)
	var hit := box.grow_side(SIDE_TOP,h)
	u.regions[key] = hit
	var hot := hit.has_point(u.pointer)
	var tint: Color = u.ICE if hot or key == "creations" else BRASS
	_frame(u,box,tint,Color("112737") if hot else NIGHT)
	u.hud._gem(u,Vector2(x,y),8,tint)
	u.label(title,x,y+28,24,u.CREAM,true)
	u.label(sub,x,y+58,18,u.ICE if key == "creations" else u.GOLD)


func _gate(u,x: float) -> void:
	var d: Dictionary = u.run.d
	var active: bool = u.unfinished
	var s: Dictionary = Starters.DEF[d.starter_id if active else u.profile.d.selected_starter]
	var key := "continue" if active else "depart"
	u.regions[key] = Rect2(x-185,94,370,490)
	_frame(u,Rect2(x-185,425,370,159),BRASS)
	u.hud._plate(u,Rect2(x-110,405,220,47),Color("251918"),u.GOLD,18)
	u.label("远 征 之 门",x,428,22,u.GOLD,true)
	if active:
		var location: String = u.wave_position(d.wave)
		if d.phase == u.Campaign.MAP:
			location = "%s · 已完成 %d/%d 关 · 选路" % [d.wave.node_name,d.stage_index,d.wave.total_stages]
		elif d.mode == u.Campaign.CLASSIC:
			location += "  ·  "+s.name
		u.label(location,x,470,20,u.CREAM,true)
		u.label("城门 %d    %d 金    %d 灵"%[u.prep.gate_hp,u.prep.gold,u.prep.mana],x,499,18,u.ICE)
		u.button("restart",Rect2(x-118,602,236,52),"开始新局","",20)
	else:
		for i in 2:
			Actors.draw_portrait(u,s.units[i],[],Rect2(x-134+i*64,452,61,58))
		u.label(s.name,x+76,479,21,u.CREAM,true)
	var r := Rect2(x-167,518,334,53)
	var hot: bool = u.regions[key].has_point(u.pointer)
	u.hud._plate(u,r,Color("a97034") if hot else Color("77401e"),u.GOLD,14)
	u.glow(r.get_center(),238,Color("ffbe4a4d"))
	for side in [-1,1]:
		u.hud._gem(u,Vector2(x+side*132,544),8,u.GOLD)
	u.label("继续征程" if active else "出征",x,543,27,u.CREAM,true)
	if u.archive_error:
		u.regions.erase(key)
		u.regions.erase("restart")


func _book(u,x: float) -> void:
	for i in 2:
		var key: String = ["creations","atlas"][i]
		u.button(key,Rect2(x-580+i*188,49,178,50),["缝魂录","万灵图鉴"][i],"gold" if page == key else "",22)
	if page == "creations":
		var entries: Array = u.profile.d.creations.values()
		entries.reverse()
		u.label("造物  %d"%entries.size(),x-122,74,20,u.ICE)
		if not entries:
			u.sigil(Vector2(x,320),91,FROST)
			u.icon("soul",Vector2(x,320),111)
			u.label("缝魂后，造物将留在这里",x,474,23,u.MUTED,true)
		for i in range(sheet*PER_PAGE,mini((sheet+1)*PER_PAGE,entries.size())):
			var n := i%PER_PAGE
			var r := Rect2(x-580+(n%4)*293,118+floori(n/4.0)*248,279,235)
			_creation(u,r,entries[i])
		_pager(u,x,645,entries.size(),PER_PAGE)
	else:
		var entries: Dictionary = u.profile.codex_summary()
		var index := 0
		for id in ATLAS:
			u.button("atlas_tab/"+id,Rect2(x+index*143,49,133,50),"%s  %d"%[ATLAS[id],entries[id].size()],
				"ice" if category == id else "",19)
			index += 1
		var count: int = entries[category].size()
		# Keep the four stage bosses together on the second sheet.
		var limit := Units.ENEMIES.size()-Units.STAGE_BOSSES.size() if category=="enemies" else ATLAS_PAGE
		var start := sheet*limit
		var end := mini(count,start+limit)
		if category=="enemies" and sheet==1:
			_rule(u,x,200,229,BRASS)
			u.label("阶段首领",x,158,26,u.GOLD,true)
		var stride := 1168.0/5
		for i in range(start,end):
			var n := i-start
			var row := floori(n/5.0)
			var slots := mini(5,end-start-row*5)
			var y := 120+row*247 if count-start>5 else 236
			var r := Rect2(x+(n%5-slots*0.5)*stride+7,y,stride-14,232)
			_specimen(u,r,entries[category][i],i)
		_pager(u,x,644,count,limit)


func _pager(u,x: float,y: float,count: int,limit: int) -> void:
	var pages := ceili(float(count)/limit)
	if pages < 2:
		return
	u.label("%d / %d"%[sheet+1,pages],x,y,19,u.MUTED)
	for side in [-1,1]:
		var n: int = sheet+side
		u.button("sheet/%d"%n,Rect2(x+side*105-42,y-22,84,44),"<" if side<0 else ">",
			"" if n>=0 and n<pages else "off",22)


func _creation(u,r: Rect2,c: Dictionary) -> void:
	var x := r.get_center().x
	var y := r.position.y
	u.regions["creation/"+c.key] = r
	_frame(u,r,u.GOLD if r.has_point(u.pointer) else FROST,Color("0d1c2b"))
	u.glow(Vector2(x,y+71),229,Color(FROST,0.28))
	Actors.draw_portrait(u,c.kind,c.organs,Rect2(x-97,y+10,194,124))
	u.label(c.name,x,y+148,21,u.GOLD,true)
	var step := minf(34,245.0/c.organs.size())
	for j in c.organs.size():
		u._draw_organ_badge(u,c.organs[j],Rect2(x+(j-c.organs.size()*0.5)*step,y+179-step/2,step,step))
	u.label("初见  第%d波     造出 %d 次"%[c.first_wave,c.created_count],x,y+209,18,u.MUTED)


func _specimen(u,r: Rect2,c: Dictionary,index: int) -> void:
	var p := r.get_center()-Vector2(0,19)
	var known: bool = c.discovered
	var tone: Color = u.RED if category == "enemies" else FROST
	var rim: Color = u.GOLD if r.has_point(u.pointer) else tone
	_frame(u,r,rim if known else u.EDGE,Color("0e1c2e") if known else Color("111c2a"))
	u.glow(p,255,Color(tone if known else u.EDGE,0.32))
	var box := Rect2(p-Vector2(95,78),Vector2(190,156))
	if category == "organs":
		u._draw_organ_badge(u,c.id,box.grow(-11),not known)
	else:
		Actors.draw_portrait(u,c.kind,[],box,category=="enemies",not known)
	if known:
		u.regions["entry/%d"%index] = r
		u.label(c.name,p.x,p.y+98,23,u.CREAM,true)
	else:
		u.label("?",p.x,p.y+98,27,u.MUTED,true)


func _info(u,x: float,c: Dictionary) -> void:
	u.dialog(824,476)
	u.label(c.name,x,183,32,u.GOLD,true)
	var box := Rect2(x-340,234,218,206)
	u.glow(box.get_center(),359,Color(FROST,0.22))
	if category == "organs":
		u._draw_organ_badge(u,c.id,box.grow(-22))
		u.label("负荷  %d"%c.load,x+124,259,21,u.GOLD)
		u.label(u.workshop.EFFECT.get(c.id,c.effect),x+124,318,22)
		var names := []
		for kind in c.sources:
			names.append(Units.DEFS[kind].name)
		u.label("提取  ·  "+" / ".join(names),x+124,393,20,u.ICE)
	else:
		Actors.draw_portrait(u,c.kind,[],box,true)
		u.label("遭遇 %d    击杀 %d"%[c.seen,c.kills],x+124,246,22,u.RED)
		u.label("生命 %s    攻击 %s    射程 %s"%[c.hp,c.damage,c.reach],x+124,296,20)
		u.label("攻间 %ss    移速 %s"%[c.cooldown*C.STEP,c.speed],x+124,337,20)
		if c.is_boss:
			u.label(u.workshop.boss_trait(c.kind),x+124,379,19,u.RED)
		if c.pool:
			u.label("复活  ·  "+Units.DEFS[c.revive_kind].name,x+124,416 if c.is_boss else 387,20,u.GOLD)
			u.label("提取",x-81,459,19,u.MUTED)
			for i in c.pool.size():
				u._draw_organ_badge(u,c.pool[i],Rect2(x-46+143*i,437,44,44))
				u.label(Organs.DEFS[c.pool[i]].name,x+42+143*i,459,19,u.ICE)
		else:
			u.label("首领  ·  无遗骸",x+124,434,20,u.GOLD)
	u.button("close",Rect2(x-107,501,214,55),"返回","ice",21)


func _monument(u,x: float) -> void:
	var d: Dictionary = u.profile.d
	u.label("纪 念 碑",x-497,72,29,u.GOLD,true)
	u.label("胜 %d    败 %d    最远通过 %d 波"%[d.stats.wins,d.stats.losses,d.stats.best_wave],x-214,74,20,u.CREAM)
	var medals := Starters.medals()
	u.label("探索勋章    %d / %d"%[d.medals.size(),medals.size()],x+312,73,23,u.GOLD,true)
	_rule(u,x-250,111,326,BRASS)
	_rule(u,x+344,111,233,BRASS)
	if d.runs.is_empty():
		u.sigil(Vector2(x-211,315),92,BRASS)
		u.hud._mark(u,Vector2(x-211,315),"flag",u.GOLD,2.4)
		u.label("远征结束后在此留名",x-211,463,23,u.MUTED,true)
	for i in range(sheet*RECORDS,mini((sheet+1)*RECORDS,d.runs.size())):
		var r: Dictionary = d.runs[i]
		var y := 130.0+i%RECORDS*160
		var won: bool = r.outcome == "win"
		var tone: Color = u.GOLD if won else u.RED
		_frame(u,Rect2(x-584,y,664,149),BRASS if won else Color("884955"),Color("101c2b"))
		var medal := Vector2(x-534,y+51)
		u.glow(medal,96,Color(tone,0.22))
		u.draw_arc(medal,29,0,TAU,40,tone,1.4,true)
		u.hud._mark(u,medal,"HOLD" if won else "skull",tone,1.12)
		u.label("胜" if won else "败",x-534,y+106,23,tone,true)
		u.label(Starters.DEF[r.starter_id].name,x-428,y+30,20,u.CREAM,true)
		var progress: String = r.stages_cleared+("关" if r.route else "波")
		u.label("%s  %.1fs  %d杀  门血%d"%[progress,r.total_ticks*C.STEP,r.kills,r.gate_hp],x-238,y+30,18,u.MUTED)
		if r.get("difficulty","normal")=="blood_moon":
			u.blood_tag(Vector2(x-57,y+30))
		if r.route:
			u.label(u.route_text(r),x-315,y+63,18,u.GOLD)
		if not r.lineup:
			u.label("空营",x-441,y+108,20,u.MUTED)
		for j in r.lineup.size():
			var card: Dictionary = r.lineup[j]
			var p := Vector2(x-474+j*49,y+110)
			u.glow(p,87,Color(FROST,0.18))
			Actors.draw_portrait(u,card.kind,card.organs,Rect2(p-Vector2(25,27),Vector2(50,54)))
		var new_lords: Array = r.get("new_lords",[])
		u.label(Lords.DEFS[u.RogueUI.lord(r)].name,x-181,y+94 if new_lords else y+110,18,u.GOLD,true)
		if new_lords:
			u.label("新",x-226,y+121,18,u.ICE)
			for j in new_lords.size():
				Actors.draw_lord_crest(u,new_lords[j],Rect2(x-208+j*36,y+105,32,32))
		var unlocked: bool = "blood_moon" in r.get("new_difficulties",[])
		if unlocked:
			u.label("新解锁：血月试炼",x-33,y+68,18,u.RED,true)
		else:
			u.label("种子 %d"%r.seed,x-33,y+68,18,u.MUTED)
		u.button("replay/%d"%i,Rect2(x-104,y+90,165,44),"再战 %d"%r.seed if unlocked else "同种子再战","ice",18)
		if u.has_run and not u.unfinished and r.run_id == u.run.d.run_id:
			u.button("recap",Rect2(x-12,y+10,76,42),"战报")
	_pager(u,x-251,640,d.runs.size(),RECORDS)
	var short := {"archer_fusion":["骨弓主体","首次缝魂"],"collector_3":["三种造物"],
		"first_graft":["首次缝魂"],"flawless_gate":["满门通关"],"third_barrack":["战中增营"],
		"stage_hunter":["猎两种首领","雾谷通关"],"furnace_master":["建造熔炉","雾谷通关"]}
	for i in medals.size():
		var id: String = medals.keys()[i]
		var p := Vector2(x+154+122*(i%4),210+floori(i/4.0)*248)
		var earned: bool = id in d.medals
		badge(u,p,id,earned)
		u.label(medals[id].name,p.x,p.y+70,21,u.GOLD if earned else u.MUTED,true)
		var lines: Array = short.get(id,[medals[id].condition])
		for j in lines.size():
			u.label(lines[j],p.x,p.y+107+j*25,18,u.ICE if earned else Color("8998ad"))


static func badge(u,p: Vector2,id: String,earned := true,scale := 1.0) -> void:
	var edge: Color = u.GOLD if earned else u.EDGE
	var hue: Color = u.ICE if earned else Color("5b6b7d")
	if earned:
		u.glow(p,161*scale,Color(FROST,0.44))
	u.draw_circle(p,43*scale,NIGHT)
	for radius in [36,42]:
		u.draw_arc(p,radius*scale,0,TAU,60,edge,1.5,true)
	for i in 8:
		u.hud._gem(u,p+Vector2.from_angle(i*TAU/8)*41*scale,scale*(6 if i%2==0 else 3),hue)
	match id:
		"stage_hunter":
			for side in [-1,1]:
				var base := p+Vector2(19*side,20)*scale
				var tip := p-Vector2(23*side,24)*scale
				u.draw_line(base,tip,edge,3*scale,true)
				u.diamond(tip,5*scale,hue)
			u.hud._mark(u,p,"skull",hue,1.04*scale)
		"furnace_master":
			for i in 3:
				var q := p+Vector2((i-1)*13,5)*scale
				u.diamond(q,(23 if i==1 else 13)*scale,edge)
				u.diamond(q,(14 if i==1 else 7)*scale,hue)
			u.draw_arc(p,25*scale,0.12,PI-0.12,28,edge,4*scale,true)
		"third_barrack":
			u.draw_texture_rect(u.ICONS.tower,Rect2(p-Vector2.ONE*29*scale,Vector2.ONE*58*scale),false,
				Color.WHITE if earned else Color("52657b"))
		"collector_3":
			for i in 3:
				u.hud._gem(u,p+Vector2.from_angle(i*TAU/3-PI/2)*16*scale,11*scale,hue)
		"archer_fusion":
			Actors.draw_organ_icon(u,"keen_eye",Rect2(p-Vector2.ONE*28*scale,Vector2.ONE*56*scale),not earned)
		_:
			var icon: String = {"first_graft":"skull","fog_clear":"flag","flawless_gate":"HOLD"}[id]
			u.hud._mark(u,p,icon,hue,1.28*scale)


func _hall(u,x: float) -> void:
	var d: Dictionary = u.profile.d
	u.label("领主大厅",x-493,73,29,u.GOLD,true)
	for i in 2:
		var tab: String = ["lords","starters"][i]
		u.button("hall_tab/"+tab,Rect2(x-196+i*202,49,190,50),["领主","起手编组"][i],"gold" if hall_tab==tab else "",22)
	_rule(u,x,120,416,BRASS)
	var lords := hall_tab=="lords"
	var catalog: Dictionary = Lords.DEFS if lords else Starters.DEF
	var owned_ids: Array = d.unlocked_lords if lords else d.unlocked_starters
	var selection: String = d.selected_lord if lords else d.selected_starter
	for i in catalog.size():
		var id: String = catalog.keys()[i]
		var cx := x+(i-1)*391
		var r := Rect2(cx-182,159,364,457)
		var owned := id in owned_ids
		var selected := selection == id
		var tint: Color = u.GOLD if selected else (FROST if owned else u.EDGE)
		_frame(u,r,tint,Color("142234") if selected else NIGHT)
		u.label(catalog[id].name,cx,211,26,tint if owned else u.MUTED,true)
		if lords:
			_lord(u,cx,id,owned,tint)
		else:
			_pair(u,cx,336,id,1)
			_resources(u,cx,461)
		_rule(u,cx,499,137,tint)
		if not owned:
			_lock(u,Vector2(cx-128,553))
			u.label(catalog[id].condition,cx+18,554,18,u.MUTED)
		elif selected:
			u.hud._gem(u,Vector2(cx,159),11,u.GOLD)
			u.label("已选",cx,551,23,u.GOLD,true)
		else:
			var key := ("lord/" if lords else "starter/")+id
			u.button(key,Rect2(cx-117,525,234,55),"选用","ice",21)
			u.regions[key] = r
	u.label(("起手  ·  "+Starters.DEF[d.selected_starter].name) if lords else Lords.DEFS[d.selected_lord].name,x,649,20,u.MUTED)


func _lord(u,x: float,id: String,owned: bool,tint: Color) -> void:
	var def := Lords.traits(id)
	var good := ""
	var trade := ""
	match id:
		"warden":
			good = "修门 +%d  ·  迁城修复 %d%%损伤"%[C.REPAIR_HP+def.repair_bonus,roundi(def.migration_ratio*100)]
			trade = "开局 %d金"%C.START_GOLD
		"stitcher":
			good = "拆件 %d灵  ·  超载每点加价 %d%%"%[C.REMOVE_COST-def.detach_discount,def.load_cost]
			trade = "开局 %d金"%[C.START_GOLD+def.start_gold]
		"harbinger":
			good = "灵限 %d  ·  回灵 +%d%%"%[C.MANA_CAP+def.cap,def.regen_pct]
			trade = "大厅 %d金/波"%def.hall_income
	u.sigil(Vector2(x,324),81,tint)
	Actors.draw_lord_crest(u,id,Rect2(x-75,249,150,150))
	if not owned:
		u.draw_circle(Vector2(x,324),78,Color("07132488"))
	u.label(good,x,432,20,u.ICE if owned else u.MUTED)
	u.label(trade,x,467,20,(u.GOLD if id=="warden" else u.RED) if owned else u.MUTED)


func _pair(u,x: float,y: float,id: String,scale: float) -> void:
	for i in 2:
		var kind: String = Starters.DEF[id].units[i]
		var p := Vector2(x+(i-0.5)*158*scale,y)
		u.sigil(p,69*scale,FROST)
		Actors.draw_portrait(u,kind,[],Rect2(p-Vector2(68,64)*scale,Vector2(136,128)*scale))
		u.label(Units.DEFS[kind].name,p.x,y+85*scale,19,u.CREAM)


func _resources(u,x: float,y: float) -> void:
	var gold: int = C.START_GOLD+Lords.traits(u.profile.d.selected_lord).get("start_gold",0)
	u.label("%d 金      %d 灵      %d 门血"%[gold,C.START_MANA,C.GATE_HP],x,y,20,u.ICE)


func _lock(u,p: Vector2) -> void:
	u.draw_arc(p+Vector2(0,-4),10,PI,TAU,20,u.MUTED,3,true)
	u.panel(Rect2(p-Vector2(15,3),Vector2(30,22)),u.EDGE,u.MUTED)
	u.diamond(p+Vector2(0,7),4,NIGHT)
