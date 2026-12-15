extends RefCounted
## The chart is a view over the hall selection. Browsing it never replaces a run.
const Actors = preload("res://army/view/army_actors.gd")
const Chapters = preload("res://army/data/chapters.gd")
const Starters = preload("res://army/data/starters.gd")
const Ink = preload("res://army/view/army_ink.gd")
const BRASS := Color("b28a55")
const DARK := Color("07101e")
const POSITIONS := {
	"hub":Vector2(0,356), "fog_valley":Vector2(0.24,327),
	"corrupted_forest":Vector2(0.50,184), "bone_wastes":Vector2(0.50,472),
	"molten_abyss":Vector2(0.75,352), "sky_sanctuary":Vector2(1,220)}
const TONES := {"hub":Color("86d8e7"), "fog_valley":Color("f2c47a"),
	"corrupted_forest":Color("7fc39c"), "bone_wastes":Color("c7bcaa"),
	"molten_abyss":Color("ee8057"), "sky_sanctuary":Color("93bce9")}
var selected := "fog_valley"


func can_depart(u, id: String) -> bool:
	return Chapters.playable(id) and id in u.profile.d.unlocked_chapters


func difficulty(u, id: String) -> void:
	if u.archive_error:
		u.tell(u.archive_error)
		return
	var previous: String = u.profile.d.selected_difficulty
	if not u.profile.select_difficulty(id):
		u.tell("通关雾谷后解锁")
	elif not u.profile.save(u.profile_slot):
		u.profile.select_difficulty(previous)
		u.tell("难度未能保存")
	else:
		u.message_time = 0
		u.sound.play("relic")


static func _peak(u, p: Vector2, h: float, tone: Color) -> void:
	var a := p-Vector2(h*0.89,0)
	var b := p+Vector2(h*0.94,0)
	var top := p-Vector2(h*0.06,h)
	var cut := p+Vector2(h*0.23,-h*0.29)
	Ink.fill(u,[a,top,b],DARK)
	Ink.fill(u,[a,top,p-Vector2(h*0.19,h*0.48),cut,p-Vector2(h*0.28,h*0.19)],tone.darkened(0.57))
	Ink.polyline(u,[a,top,top.lerp(b,0.4)],tone,1.3,true)
	Ink.polyline(u,[top,p-Vector2(h*0.19,h*0.48),cut],Color(tone,0.45),1,true)


static func _pine(u, p: Vector2, h: float, tone: Color) -> void:
	for i in 3:
		var y := p-Vector2(0,h*(1-i*0.25))
		var side := Vector2(h*(0.14+0.045*i),h*0.46)
		Ink.fill(u,[y,y+side,y+side*Vector2(-1,1)],tone)


static func night(u, t := 0.0) -> void:
	var w: float = u.width
	u.draw_texture_rect(u.VALLEY,Rect2(w*0.19-576,-25,1920,720),false,Color("89b6c6"))
	u.draw_rect(Rect2(0,0,w,720),Color("050e1dcc"))
	for row in 3:
		var y := 279.0+row*117
		for i in range(-1,ceili(w/73)+6):
			var x := i*73.0+row*31-66*t*(row+1)
			_peak(u,Vector2(x,y),63+54*sin(i*5.1+row)+row*22,Color("263c50"))
		u.draw_texture_rect(u.HALO,Rect2(-w*0.6,y-131,w*2.2,197),false,Color("47799083"))
		for i in range(ceili(w/22)+12):
			var x := i*22.0-215*t
			_pine(u,Vector2(x,y+37+17*sin(i*0.5+row)),52+31*cos(i*33.6),Color("0a1725"))
	u.draw_rect(Rect2(0,500,w,220),DARK)
	# Engraved contours fade into blue mist at the edge of the chart.
	for row in 17:
		var line := PackedVector2Array()
		for i in range(-1,ceili(w/10)+2):
			var x := i*10.0
			line.append(Vector2(x,541+row*7+27*sin(x*0.012+row*0.07)+9*sin(x*0.031+row*0.23)))
		u.draw_polyline(line,Color("7098a82b"),1,true)
	u.draw_texture_rect(u.HALO,Rect2(-w*0.25,391,w*1.5,268),false,Color("679fad46"))
	for i in 94:
		var p := Vector2(fposmod(i*337.9-t*298,w),118+fposmod(i*147.7,436))
		u.diamond(p,1+i%3*0.6,Color("bcefff65"))


static func path(u, a: Vector2, b: Vector2, tone: Color, solid: bool) -> void:
	var line := PackedVector2Array()
	for i in 33:
		var t := i/32.0
		line.append(Vector2(lerpf(a.x,b.x,t),lerpf(a.y,b.y,smoothstep(0,1,t))))
	u.draw_polyline(line,Color("030812ce"),8,true)
	u.draw_polyline(line,Color(tone,0.21),5,true)
	if solid:
		u.draw_polyline(line,tone,3,true)
	else:
		for i in range(0,32,2):
			Ink.line(u,line[i],line[i+1],tone,2,true)
	u.hud._gem(u,line[16],5,tone)


static func spire(u, foot: Vector2, h: float, tint: Color) -> void:
	var p := foot-Vector2(0,h*0.55)
	var tip := foot-Vector2(0,h)
	var v := Vector2(h*0.14,0)
	u.draw_rect(Rect2(p-v,Vector2(v.x*2,h*0.55)),DARK)
	Ink.fill(u,[p-v*1.5,tip,p+v*1.5],tint.darkened(0.62))
	Ink.polyline(u,[foot-v,p-v,p-v*1.5,tip,p+v*1.5,p+v,foot+v],tint,1.3,true)
	Ink.line(u,p,p+Vector2(0,h*0.3),tint,2,true)
	u.diamond(p,3,tint)


static func seal(u, id: String, p: Vector2, scale: float, tone: Color) -> void:
	u.draw_set_transform(p,0,Vector2.ONE*scale)
	u.glow(Vector2.ZERO,124,Color(tone,0.38))
	match id:
		"hub","sky_sanctuary":
			for side in [-1,1]:
				spire(u,Vector2(19*side,19),42,tone)
				if id == "sky_sanctuary":
					for i in 3:
						Ink.line(u,Vector2(27*side,i*6),Vector2((39-i*3)*side,-11+i*7),tone,2.4,true)
			spire(u,Vector2(0,23),62,tone)
			u.diamond(Vector2(0,-39),4,tone)
		"fog_valley","molten_abyss":
			if id == "fog_valley":
				Ink.circle(u,Vector2(13,-15),13,tone,true,-1,true)
				_peak(u,Vector2(12,17),32,tone)
				_peak(u,Vector2(-9,18),39,tone)
				for j in 3:
					_pine(u,Vector2(j*9-26,26),15+j*5,tone)
			else:
				_peak(u,Vector2(0,22),41,tone)
				Ink.polyline(u,[Vector2(0,-18),Vector2(10,-6),Vector2(5,2),Vector2(24,21)],tone,3,true)
				for i in 7:
					u.diamond(Vector2(sin(i*6.9)*10,-19-i*3),2,tone)
		"corrupted_forest":
			for i in 5:
				_pine(u,Vector2((i-2)*13,22),58-absf(i-2)*13,tone if i%2==0 else tone.darkened(0.42))
		"bone_wastes":
			for i in 4:
				u.draw_arc(Vector2((i-2)*10,13),28-i*2,PI,4.64,18,tone,3,true)
			u.draw_circle(Vector2(16,5),14,tone)
			u.draw_circle(Vector2(20,2),6,DARK)
			Ink.fill(u,[Vector2(22,3),Vector2(38,19),Vector2(13,17)],tone)
	u.draw_set_transform(Vector2.ZERO)


func draw(u) -> void:
	night(u)
	var w: float = u.width
	var x := w-202
	var points := {}
	for id in POSITIONS:
		var pos: Vector2 = POSITIONS[id]
		points[id] = Vector2(100+pos.x*(w-596),pos.y)
	for edge in Chapters.WORLD_EDGES:
		var lit: bool = edge[0]=="hub" and can_depart(u,edge[1])
		path(u,points[edge[0]],points[edge[1]],u.GOLD if lit else Color("8997a8"),lit)
	_badge(u,"hub",points.hub)
	for id in Chapters.WORLD_CHAPTERS:
		_badge(u,id,points[id])
	u.draw_rect(Rect2(0,0,w,78),Color("060d19f2"))
	Ink.line(u,Vector2(0,77),Vector2(w,77),BRASS,1.5)
	u.button("close",Rect2(26,14,132,50),"返回", "",21)
	u.hub._rule(u,w/2-186,39,65,BRASS)
	u.hub._rule(u,w/2+186,39,65,BRASS)
	u.label("世 界 地 图",w/2,38,32,u.GOLD,true)
	_detail(u,x)


func _badge(u,id: String,p: Vector2) -> void:
	var home := id == "hub"
	var open := can_depart(u,id)
	var active := selected == id
	var shade: Color = TONES[id]
	var tint: Color = u.GOLD if open or active else Color("5b7284")
	var radius := 63.0 if open else 48.0
	if not home:
		u.regions["chapter/"+id] = Rect2(p.x-74,p.y-radius-12,148,radius*2+101)
	if active or open:
		u.glow(p,328,Color(tint,0.49))
		u.sigil(p,radius+9,tint)
	u.draw_circle(p,radius,DARK,true,-1,true)
	for r in [radius,radius-5]:
		u.draw_arc(p,r,0,TAU,72,tint,1.8,true)
	seal(u,id,p,1.22 if open else 0.88,shade if active or open or home else shade.darkened(0.30))
	if id == "fog_valley" and u.profile.chapter_clears(id)>0:
		var mark := p+Vector2(49,-47)
		u.glow(mark,96,Color(u.GOLD,0.5))
		u.draw_circle(mark,23,DARK,true,-1,true)
		u.draw_arc(mark,22,0,TAU,40,u.GOLD,1.8,true)
		Ink.fill(u,[mark+Vector2(-13,-6),mark+Vector2(-6,-1),mark+Vector2(0,-12),
			mark+Vector2(6,-1),mark+Vector2(13,-6),mark+Vector2(10,7),mark+Vector2(-10,7)],BRASS)
		Ink.line(u,mark+Vector2(-9,10),mark+Vector2(9,10),u.GOLD,2,true)
		u.diamond(mark,4,u.GOLD)
	if not home and not open:
		u.hub._lock(u,p+Vector2(28,28))
	var y := p.y+radius+25
	var title: String = "亡灵主城" if home else Chapters.WORLD_CHAPTERS[id].name
	u.hud._plate(u,Rect2(p.x-70,y-20,140,41),DARK,tint,12)
	u.label(title,p.x,y,24 if open else 21,u.GOLD if open else u.CREAM,true)
	if not open and not home:
		u.label("即将开放",p.x,y+41,18,u.MUTED)


func _detail(u,x: float) -> void:
	var d: Dictionary = u.profile.d
	var info: Dictionary = Chapters.WORLD_CHAPTERS[selected]
	var tone: Color = TONES[selected]
	u.hub._frame(u,Rect2(x-187,104,374,586),BRASS)
	var blood: bool = selected=="fog_valley" and d.selected_difficulty=="blood_moon"
	if blood:
		tone = u.RED
		u.glow(Vector2(x,180),280,Color("b720333f"))
	u.sigil(Vector2(x,181),48,tone)
	seal(u,selected,Vector2(x,181),1.04,tone)
	u.label(info.name,x,254,32,u.GOLD,true)
	u.hub._rule(u,x,284,126,BRASS)
	if not can_depart(u,selected):
		u.label(info.subtitle,x,408,22,tone,true)
		u.hub._lock(u,Vector2(x,516))
		u.label("即将开放" if info.coming_soon else "尚未解锁",x,575,21,u.MUTED)
		return
	u.label("%d关%d波远征 · 通关 %d 次"%[Chapters.STAGES,Chapters.wave_offset(Chapters.STAGES,10),
		u.profile.chapter_clears(selected)],x,310,20,u.CREAM)
	u.Actors.draw_lord_crest(u,d.selected_lord,Rect2(x-121,338,60,60))
	u.label(u.RogueUI.Lords.DEFS[d.selected_lord].name,x+35,368,22,u.GOLD,true)
	for i in 2:
		Actors.draw_portrait(u,Starters.DEF[d.selected_starter].units[i],[],Rect2(x-139+i*51,399,56,59))
	u.label(Starters.DEF[d.selected_starter].name,x+51,431,21,u.ICE,true)
	var locked: bool = "blood_moon" not in d.unlocked_difficulties
	for id in ["normal","blood_moon"]:
		var trial: bool = id == "blood_moon"
		var active: bool = id == d.selected_difficulty
		var r := Rect2(x-31,480,178,52) if trial else Rect2(x-147,480,110,52)
		var tint: Color = u.RED if trial else u.GOLD
		var fill := Color("481823") if trial else Color("382818")
		u.regions["difficulty/"+id] = r
		u.hud._plate(u,r,fill if active else DARK,tint if active else u.EDGE,18)
		if locked and trial:
			u.hub._lock(u,r.position+Vector2(34,23))
		u.label(u.C.DIFFICULTIES[id].name,r.get_center().x+(19 if locked and trial else 0),
			506,21,tint if active else u.MUTED,true)
	if blood:
		var diff: Dictionary = u.C.DIFFICULTIES.blood_moon
		u.hud._plate(u,Rect2(x-174,550,348,39),Color("30161c"),BRASS)
		u.label("敌军+%d%% · 首领+%d%%血 · 金币+%d%%"%[diff.threat-100,diff.boss_hp-100,diff.income-100],x,569,18,u.GOLD)
	u.button("embark",Rect2(x-145,605,290,60),"启程远征","gold",25)
