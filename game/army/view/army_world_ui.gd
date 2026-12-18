extends RefCounted
## The chart is a view over the hall selection. Browsing it never replaces a run.
const ArmyTheme = preload("res://army/view/army_theme.gd")
const Chapters = preload("res://army/data/chapters.gd")
const Starters = preload("res://army/data/starters.gd")
const Ink = preload("res://army/view/army_ink.gd")
const POSITIONS := {
	"hub":Vector2(.133,.68), "fog_valley":Vector2(.321,.565),
	"corrupted_forest":Vector2(.535,.475), "bone_wastes":Vector2(.52,.66),
	"molten_abyss":Vector2(.728,.58), "sky_sanctuary":Vector2(.87,.43)}
var selected := "fog_valley"
var loadout := false


func act(u, key: String) -> void:
	if loadout:
		if key == "close":
			loadout = false
		elif key.get_slice("/",0) in ["hall_tab","lord","starter"]:
			u.hub.act(u,key)
	elif key == "loadout":
		loadout = true


func can_depart(u, id: String) -> bool:
	var d: Dictionary = u.profile.d
	return Chapters.playable(id) and id in d.unlocked_chapters and d.selected_lord in d.unlocked_lords \
		and d.selected_starter in d.unlocked_starters and d.selected_difficulty in d.unlocked_difficulties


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


# Account for the vertical crop of both 16:9 charts on a wider display.
static func pin(w: float, uv: Vector2) -> Vector2:
	return Vector2(w*.5,360)+(uv-Vector2(.5,.5))*Vector2(16,9)*maxf(w/16.0,80)


static func path(u,a: Vector2,b: Vector2,tint: Color,solid: bool) -> void:
	var line := PackedVector2Array()
	for i in 41:
		var t := i/40.0
		line.append(Vector2(lerpf(a.x,b.x,t),lerpf(a.y,b.y,smoothstep(0,1,t))))
	u.draw_polyline(line,Color("07132377"),4,true)
	if solid:
		u.draw_polyline(line,tint,2.5,true)
	else:
		for i in range(0,40,2):
			Ink.line(u,line[i],line[i+1],tint,1.8,true)


func draw(u) -> void:
	var w: float = u.width
	ArmyTheme.draw_scene(u,"world_map",Rect2(0,0,w,720))
	if loadout:
		u.draw_rect(Rect2(0,0,w,720),Color("030810ca"))
		ArmyTheme.action(u,"close",Rect2(w/2+533,47,54,54),"back")
		u.hub._hall(u,w/2)
		return
	ArmyTheme.action(u,"close",Rect2(30,22,62,56),"gate")
	u.label("世界地图",232,48,31,u.CREAM,true)
	for edge in Chapters.WORLD_EDGES:
		var lit: bool = edge[0]=="hub" and can_depart(u,edge[1])
		path(u,pin(w,POSITIONS[edge[0]]),pin(w,POSITIONS[edge[1]]),u.GOLD if lit else Color("95a8b99c"),lit)
	for id in POSITIONS:
		_badge(u,id,pin(w,POSITIONS[id]))
	_detail(u,w/2)


func _badge(u,id: String,p: Vector2) -> void:
	var home := id=="hub"
	var open := can_depart(u,id)
	var lit := selected==id
	var tint: Color = u.GOLD if open else (u.ICE if lit else u.MUTED)
	var title: String = "主城" if home else Chapters.WORLD_CHAPTERS[id].name
	var size := Vector2(106 if home else 148,48)
	var r := Rect2(p-size/2,size)
	u.regions["landmark/close" if home else "chapter/"+id] = r.grow_side(SIDE_TOP,52)
	ArmyTheme.thin_plate(u,r,ArmyTheme.SLATE_GLASS,tint if lit else u.EDGE,23)
	if home or open:
		ArmyTheme.draw_building_wc(u,"hall" if home else "gate",Rect2(r.position+Vector2(7,5),Vector2(42,38)))
		if open and u.profile.chapter_clears(id)>0:
			Ink.polyline(u,[p+Vector2(40,-7),p+Vector2(44,6),p+Vector2(60,6),p+Vector2(63,-7),
				p+Vector2(57,-1),p+Vector2(52,-10),p+Vector2(47,-1),p+Vector2(40,-7)],u.GOLD,2,true)
	else:
		u.hub._lock(u,p-Vector2(48,3))
	u.label(title,p.x+(15 if not open else 0),p.y,21,tint,true)


func _detail(u,x: float) -> void:
	var d: Dictionary = u.profile.d
	var info: Dictionary = Chapters.WORLD_CHAPTERS[selected]
	ArmyTheme.thin_plate(u,Rect2(x-607,558,1214,139),Color("0b1523ed"))
	u.label(info.name,x-514,602,28,u.CREAM,true)
	if not can_depart(u,selected):
		u.label(info.subtitle,x,628,23,u.MUTED,true)
		u.label("尚未开放",x-514,657,20,u.MUTED)
		return
	u.label("%d关   %d波"%[Chapters.STAGES,Chapters.wave_offset(Chapters.STAGES,10)],x-514,653,19,u.ICE)
	u.button("loadout",Rect2(x-439,573,353,110),"")
	ArmyTheme.draw_lord_art(u,d.selected_lord,Rect2(x-428,589,134,76))
	ArmyTheme.action_icon(u,"swap",Rect2(x-138,581,40,40),u.GOLD)
	u.label(u.RogueUI.Lords.DEFS[d.selected_lord].name,x-212,603,21,u.CREAM,true)
	for i in 2:
		ArmyTheme.draw_unit_wc(u,Starters.DEF[d.selected_starter].units[i],Rect2(x-269+i*69,622,56,55))
	var trial: bool = d.selected_difficulty=="blood_moon"
	var locked: bool = "blood_moon" not in d.unlocked_difficulties
	u.button("difficulty/normal",Rect2(x-56,577,156,52),"普通","" if trial else "ice",20)
	u.button("difficulty/blood_moon",Rect2(x+108,577,198,52),"血月试炼","danger" if trial else "",20)
	if locked:
		u.hub._lock(u,Vector2(x+137,601))
	var diff: Dictionary = u.C.DIFFICULTIES.blood_moon
	var caption := "敌军+%d%%   首领血量+%d%%   金币+%d%%"%[diff.threat-100,diff.boss_hp-100,diff.income-100]
	u.label(caption if trial else "雾谷通关 %d 次"%u.profile.chapter_clears(selected),x+126,658,19,u.RED if trial else u.MUTED)
	u.button("embark",Rect2(x+354,596,219,62),"覆盖并启程" if u.unfinished else "启 程","primary",24)
