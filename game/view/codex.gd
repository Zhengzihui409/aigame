extends RefCounted
## A full-screen book in the HUD's logical 720p canvas. Only the visible page
## contributes hit targets, and a modal replaces the entire hit map.
signal replay_seed(seed_value: int, is_campaign: bool)
const Profile = preload("res://data/profile.gd")
const Cards = preload("res://data/cards.gd")
const Journey = preload("res://data/campaign.gd")
const Watch = preload("res://sim/watch.gd")
const Book = preload("res://view/chronicle.gd")
const Face = preload("res://view/card_face.gd")
const Mark = preload("res://view/emblems.gd")
const TABS := ["造物档案","卡牌与遗物","守夜纪事","守夜勋章"]
const SEALS := [Mark.WEB,Mark.SILK,Mark.WOLF,Book.RUNE.mutate,Mark.KING,Mark.FIRE,Mark.TOWER,Mark.SHIELD]
const GOLD := Color("#ffda90")
const ICE := Color("#9eebff")
const TEXT := Color("#fff1d4")
const MIST := Color("#a9c2d6")
const DIM := Color("#678199")
const EDGE := Color("#35536e")
const DEEP := Color("#091525")
const PANEL := Color("#102538")
const GLOW := Color("#22526a")
const RARE := "rare"
const PAGE_SIZE := 10
const REPORTS := 3
var visible := false
var tab := 0
var page := 0
var subject := Cards.TOWER
var detail := ""
var profile: Profile
var _slots := {}
var _half := 600.0
var _pages := 1
var _total := 0
var _counts := {}

func open(ui, source: Profile) -> void:
	profile = source
	visible = true
	detail = ""
	tab = 0
	page = 0
	subject = Cards.TOWER
	_total = 0
	_counts.clear()
	for body in Profile.bodies():
		_counts[body] = 0
		_total += Profile.abilities(body).size()
	for key in source.data.fusions:
		_counts[key.get_slice("/",0)] += 1
	if _counts[subject]==0:
		for body in _counts:
			if _counts[body]>0:
				subject = body
				break
	_refresh(ui)

func _refresh(ui) -> void:
	ui.cancel_pointer()
	ui._layout()
	ui.queue_redraw()

func back(ui) -> void:
	if detail!="":
		detail = ""
	else:
		visible = false
	_refresh(ui)

func action(ui, id: String) -> void:
	var key := id.get_slice(":",1)
	match id.get_slice(":",0):
		"back":
			back(ui)
			return
		"section":
			tab = key.to_int()
			page = 0
		"body":
			subject = key
			page = 0
		"next": page += 1
		"prev": page -= 1
		"entry": detail = key
		"replay":
			detail = "run/"+key
			if not ui.resume_label.is_empty():
				_refresh(ui)
				return
			_replay(ui)
			return
		"confirm":
			_replay(ui)
			return
	_refresh(ui)

func _replay(ui) -> void:
	var row: Dictionary = profile.data.history[detail.get_slice("/",1).to_int()]
	visible = false
	detail = ""
	_refresh(ui)
	replay_seed.emit(int(row.seed),row.campaign)

func _pager(left: float, size: int, per_page: int) -> void:
	_pages = maxi(1,(size+per_page-1)/per_page)
	var x := (left+_half)*.5
	if page>0:
		_slots.prev = Rect2(x-204,647,126,55)
	if page+1<_pages:
		_slots.next = Rect2(x+78,647,126,55)

func _recipes() -> Array:
	if subject==RARE:
		var keys: Array = profile.data.rare.keys()
		keys.sort()
		return keys
	var keys := []
	for ability in Face.KINDS:
		if ability in Profile.abilities(subject):
			keys.append(subject+"/"+ability)
	return keys

func layout(ui) -> void:
	_half = minf(750,ui.width*.5-38)
	_slots.clear()
	_slots.back = Rect2(_half-134,20,134,58)
	for i in TABS.size():
		_slots["section:"+str(i)] = Rect2((i-2)*184+18,19,178,60)
	var d := profile.data
	match tab:
		0:
			var left := -_half+224
			_slots["body:"+RARE] = Rect2(_half-250,105,250,56)
			var bodies := Profile.bodies()
			for i in bodies.size():
				_slots["body:"+bodies[i]] = Rect2(-_half,169+i*48,200,46)
			var recipes := _recipes()
			_pager(left,recipes.size(),PAGE_SIZE)
			var pitch := (_half-left)/5
			for i in mini(PAGE_SIZE,recipes.size()-page*PAGE_SIZE):
				var key: String = recipes[page*PAGE_SIZE+i]
				_slots["entry:"+key] = Rect2(left+(i%5+.5)*pitch-77,174+i/5*235,154,200)
		1:
			var pitch := _half*2/8
			for i in Face.KINDS.size():
				_slots["entry:"+Face.KINDS[i]] = Rect2(-_half+(i%8+.5)*pitch-62,151+i/8*171,124,162)
			for i in Book.RUNE.size():
				_slots["entry:"+Book.RUNE.keys()[i]] = Rect2(-_half+(i+.5)*pitch-68,533,136,156)
		2:
			_pager(-_half,d.history.size(),REPORTS)
			for i in mini(REPORTS,d.history.size()-page*REPORTS):
				_slots["replay:"+str(page*REPORTS+i)] = Rect2(_half-193,207+i*162,174,61)
	if detail.begins_with("run/"):
		ui.boxes.back = Rect2(-218,399,190,64)
		ui.boxes.confirm = Rect2(28,399,190,64)
	elif detail!="":
		ui.boxes.back = Rect2(-116,507,232,67)
	else:
		for id in _slots:
			var key: String = id.get_slice(":",1)
			if id.begins_with("entry:") and not (d.fusions.has(key) or d.rare.has(key) or d.cards.has(key) or d.relics.has(key)):
				continue
			ui.boxes[id] = _slots[id]

func _seam(ui, x1: float, x2: float, y: float) -> void:
	if x2<=x1: return
	ui.draw_dashed_line(Vector2(x1,y),Vector2(x2,y),EDGE,1.5,7)
	for x in [x1,x2]:
		ui._gem(x,y,3,ICE)

func _button(ui, id: String, label: String, active := false) -> void:
	var r: Rect2 = _slots[id]
	var p := r.get_center()
	var lit: bool = active or ui.pressed==id
	ui._plate(r,GLOW if lit else PANEL,ICE if lit else EDGE,10)
	ui._words(label,p.x,p.y,23 if r.size.x>=160 else 21,ICE if lit else TEXT,ui.FACE)
	if active:
		ui.draw_line(Vector2(p.x-42,r.end.y),Vector2(p.x+42,r.end.y),ICE,2)
		ui._gem(p.x,r.end.y,5,GOLD)

func draw(ui) -> void:
	ui.draw_rect(Rect2(-960,0,1920,720),Color("#060f1ce8"))
	Mark.image(ui,Mark.HALO,Vector2(0,80),1250,Color(.16,.5,.83,.28))
	Mark.image(ui,Mark.WEB,Vector2(-_half+38,46),84,Color(.65,.93,1,.75))
	ui._words("缝魂录",-_half+137,47,37,GOLD,ui.FACE)
	for i in TABS.size():
		_button(ui,"section:"+str(i),TABS[i],i==tab)
	_button(ui,"back","返回首页")
	_seam(ui,-_half,_half,94)
	match tab:
		0: _wall(ui)
		1: _collection(ui)
		2: _history(ui)
		3: _medals(ui)
	if tab in [0,2] and _pages>1:
		if _slots.has("prev"): _button(ui,"prev","上一页")
		if _slots.has("next"): _button(ui,"next","下一页")
		ui._words("%d  /  %d"%[page+1,_pages],112 if tab==0 else 0,674,21,MIST)
	if detail!="":
		_modal(ui)

func _sealed(ui, r: Rect2, icon: Texture2D) -> void:
	var p := r.get_center()
	ui._plate(r.grow(-3),Color("#091523"),Color("#32465c"),14)
	ui._plate(r.grow(-9),Color("#0e2033"),Color("#203952"),10)
	Mark.image(ui,icon,p-Vector2(0,r.size.y*.09),r.size.x*.72,Color(.19,.27,.36,.65))
	var y := r.position.y+r.size.y*.71
	ui.draw_dashed_line(Vector2(r.position.x+20,y),Vector2(r.end.x-20,y),DIM,1.5,5)
	for i in range(-2,3):
		var at := Vector2(p.x+i*14,y)
		ui.draw_line(at+Vector2(-3,4),at+Vector2(3,-4),DIM,1.5,true)
	ui._words("???",p.x,r.position.y+r.size.y*.827,22,MIST,ui.FACE)

func _wall(ui) -> void:
	var d := profile.data
	var rare := subject==RARE
	ui._words("主体    ·    11 种",-_half+100,132,22,MIST,ui.FACE)
	for body in Profile.bodies():
		var id: String = "body:"+body
		var r: Rect2 = _slots[id]
		var p := r.get_center()
		var lit: bool = body==subject or id==ui.pressed
		if lit:
			ui._plate(r,GLOW,ICE,8)
		else:
			ui.draw_line(Vector2(r.position.x+5,r.end.y),Vector2(r.end.x-5,r.end.y),EDGE,1)
		Mark.image(ui,Mark.icon(body),p-Vector2(75,0),36)
		ui._words(Cards.NAMES[body],p.x-9,p.y,20,ICE if lit else TEXT,ui.FACE)
		ui._words(str(_counts[body]),p.x+76,p.y,19,GOLD if _counts[body] else DIM)
	var left := -_half+224
	ui._words("已缝出 %d / %d 种异变"%[d.fusions.size(),_total],left+129,132,23,GOLD,ui.FACE)
	var bar := Rect2(left+275,127,_half-270-left-275,12)
	ui._plate(bar,DEEP,EDGE,4)
	bar = bar.grow(-3)
	bar.size.x *= float(d.fusions.size())/_total
	if bar.size.x>0:
		ui.draw_rect(bar,ICE)
		ui._gem(bar.end.x,133,6,ICE)
	_button(ui,"body:"+RARE,"二次异变珍藏  ·  %d"%d.rare.size(),rare)
	if rare and d.rare.is_empty():
		_empty(ui,112,Book.RUNE.mutate,"尚无二次异变","远征第三夜后选取「二次异变」，再为成品缝入不同能力")
	for id in _slots:
		if not id.begins_with("entry:"): continue
		var key: String = id.get_slice(":",1)
		var parts := key.split("/")
		var r: Rect2 = _slots[id]
		var count := int((d.rare if rare else d.fusions).get(key,0))
		if count:
			ui.card_face.draw_card(ui,r,parts[0],parts[1],parts[2] if rare else "",-1,ui.pressed==id)
		else:
			_sealed(ui,r,Mark.icon(parts[0]))
		var caption := "发现 %d 次"%count if count else "副材 · "+str(Cards.NAMES[parts[1]])
		ui._words(caption,r.get_center().x,r.end.y+12,18,GOLD if count else MIST)

func _collection(ui) -> void:
	var d := profile.data
	ui._words("基础牌    %d / 15"%d.cards.size(),-_half+94,122,22,GOLD,ui.FACE)
	_seam(ui,-_half+208,_half-200,122)
	ui._words("点亮后可查看详情",_half-97,122,19,MIST)
	for kind in Face.KINDS:
		var id: String = "entry:"+kind
		var r: Rect2 = _slots[id]
		if d.cards.has(kind):
			ui.card_face.draw_card(ui,r,kind,"","",-1,id==ui.pressed)
		else:
			_sealed(ui,r,Mark.icon(kind))
	ui._words("遗物    %d / 8"%d.relics.size(),-_half+81,506,22,GOLD,ui.FACE)
	_seam(ui,-_half+178,_half,506)
	for key in Book.RUNE:
		var id: String = "entry:"+key
		var r: Rect2 = _slots[id]
		var p := r.get_center()
		var slot := Rect2(p-Vector2(44,76),Vector2(88,114))
		if d.relics.has(key):
			ui.card_face.draw_item(ui,slot,Book.RUNE[key],ui.pressed==id)
			ui._words(Journey.RELICS[key].name,p.x,p.y+57,20,TEXT,ui.FACE)
		else:
			_sealed(ui,slot,Book.RUNE[key])

func _empty(ui, x: float, texture: Texture2D, title: String, hint: String) -> void:
	Mark.image(ui,texture,Vector2(x,310),165,Color(.56,.76,.93,.75))
	ui._words(title,x,444,32,TEXT,ui.FACE)
	ui._words(hint,x,508,21,MIST)

func _history(ui) -> void:
	var rows: Array = profile.data.history
	ui._words("最近 %d 局"%rows.size(),-_half+90,127,23,GOLD,ui.FACE)
	_seam(ui,-_half+191,_half-222,127)
	ui._words("仅保留最近 20 局",_half-107,127,19,MIST)
	if rows.is_empty():
		_empty(ui,0,Book.RUNE.notes,"尚无战报","完成远征或试炼后，可在这里复刻种子")
	for i in mini(REPORTS,rows.size()-page*REPORTS):
		var index := page*REPORTS+i
		var row: Dictionary = rows[index]
		var y := 237+i*162
		var accent := GOLD if row.won else Color("#fb9a90")
		ui._plate(Rect2(-_half,y-74,_half*2,148),PANEL,EDGE,16)
		var p := Vector2(-_half+65,y)
		Mark.image(ui,Mark.HALO,p,112,Color(accent,.24))
		for radius in [39,45]:
			ui.draw_arc(p,radius,0,TAU,64,accent,1.5,true)
		ui._words("胜" if row.won else "负",p.x,y,41,accent,ui.FACE)
		var x := -_half+202
		ui._words("五夜远征" if row.campaign else "双夜试炼",x,y-37,25,TEXT,ui.FACE)
		ui._words("第 %d 夜"%row.night,x,y,21,ICE)
		ui._words(row.date,x,y+37,18,MIST)
		var seconds := int(row.seconds)
		ui._words("击退  %d"%row.kills,x+155,y-37,21,TEXT)
		ui._words("耗时  %02d:%02d"%[seconds/60,seconds%60],x+155,y,20,MIST)
		ui._words("种子  %d"%row.seed,x+155,y+37,19,MIST)
		var center := 26.0
		if row.stars.is_empty():
			ui._words("未合成造物",center,y,20,MIST)
		for j in row.stars.size():
			var parts: PackedStringArray = row.stars[j].split("/")
			var left: float = center+(j-(row.stars.size()-1)*.5)*92-42
			ui.card_face.draw_card(ui,Rect2(left,y-55,84,110),parts[0],parts[1],parts[2] if parts.size()==3 else "")
		var relic_x := _half-328
		ui._words("领主遗物" if row.relics else "无遗物",relic_x,y-32 if row.relics else y,19,MIST)
		for j in row.relics.size():
			var spot := Vector2(relic_x+(j-(row.relics.size()-1)*.5)*48,y+17)
			Mark.image(ui,Book.RUNE[row.relics[j]],spot,46)
		var id := "replay:"+str(index)
		if detail=="":
			ui._primary(id,"复刻此局",22)
		else:
			_button(ui,id,"复刻此局")

func _medals(ui) -> void:
	var earned: Dictionary = profile.data.medals
	ui._words("已获勋章    %d / 8"%earned.size(),-_half+112,130,24,GOLD,ui.FACE)
	_seam(ui,-_half+248,_half,130)
	var pitch := _half*.5
	for i in Profile.MEDALS.size():
		var key: String = Profile.MEDALS.keys()[i]
		var lit := earned.has(key)
		var col := GOLD if lit else DIM
		var edge := Color("#a58858") if lit else EDGE
		var p := Vector2((i%4-1.5)*pitch,281+268*(i/4))
		ui._plate(Rect2(p-Vector2(pitch*.5-7,126),Vector2(pitch-14,252)),PANEL if lit else DEEP,edge,17)
		var seal := p-Vector2(0,48)
		if lit:
			Mark.image(ui,Mark.HALO,seal,215,Color(.51,.88,1,.56))
		for radius in [51,58]:
			ui.draw_arc(seal,radius,0,TAU,72,edge,1.5,true)
		for j in 12:
			var point := seal+Vector2.from_angle(j*PI/6)*58
			ui._gem(point.x,point.y,5 if j%3==0 else 2,col)
		Mark.image(ui,SEALS[i],seal,80,Color.WHITE if lit else Color(.31,.36,.44,.8))
		ui._words(Profile.MEDALS[key][0],p.x,p.y+36,27,GOLD if lit else MIST,ui.FACE)
		ui._words(Profile.MEDALS[key][1],p.x,p.y+73,18,TEXT if lit else MIST)
		ui._words(earned.get(key,"未解锁"),p.x,p.y+103,18,ICE if lit else DIM)

func _modal(ui) -> void:
	ui.draw_rect(Rect2(-960,0,1920,720),Color("#020813d9"))
	if detail.begins_with("run/"):
		ui._plate(Rect2(-340,214,680,292),PANEL,GOLD,19)
		ui._words("复刻种子 %d"%profile.data.history[detail.get_slice("/",1).to_int()].seed,0,273,31,GOLD,ui.FACE)
		ui._words("将替换当前续玩进度，从第一夜开始",0,341,23,TEXT)
		ui._secondary("back","保留进度")
		ui._primary("confirm","确认复刻",22)
		return
	ui._plate(Rect2(-500,112,1000,496),DEEP,GOLD,24)
	ui._plate(Rect2(-492,120,984,480),PANEL,EDGE,18)
	var r := Rect2(-437,173,229,298)
	if Book.RUNE.has(detail):
		var relic: Dictionary = Journey.RELICS[detail]
		ui.card_face.draw_item(ui,r,Book.RUNE[detail])
		ui._words(relic.name,132,236,36,GOLD,ui.FACE)
		_seam(ui,-143,407,296)
		ui._words(relic.effect,132,366,22,TEXT)
	else:
		var parts := detail.split("/")
		var body := parts[0]
		var a := parts[1] if parts.size()>1 else ""
		var b := parts[2] if parts.size()>2 else ""
		ui.card_face.draw_card(ui,r,body,a,b)
		ui._words(Face.title(body,a,b),125,196,35,GOLD,ui.FACE)
		_seam(ui,-155,406,243)
		var lines := [["驻城",Cards.description(body,true)],["战术",Cards.description(body,false)]]
		if a=="":
			lines.append(["作副材",Cards.effect(Cards.GUARD,body,Watch.HZ)])
			if body==Cards.TOWER:
				lines.append(["给建筑",Cards.effect(Cards.TOWER,body,Watch.HZ)])
			elif body==Cards.SPIDER:
				lines.append(["给钟楼",Cards.effect(Cards.BELL,body,Watch.HZ)])
		else:
			lines.append([Cards.PREFIX[a],Cards.effect(body,a,Watch.HZ)])
			if b!="": lines.append([Cards.PREFIX[b],Cards.effect(body,b,Watch.HZ)])
		for i in lines.size():
			ui._words(lines[i][0],-100,285+i*55,21,ICE,ui.FACE)
			ui._fit(lines[i][1],188,285+i*55,21,517,TEXT)
	ui._primary("back","收起详情",24)

func medal_strip(ui, keys: Array[String]) -> void:
	if keys.is_empty(): return
	var names := PackedStringArray()
	for key in keys:
		names.append(Profile.MEDALS[key][0])
	var text := "新勋章    "+"  ·  ".join(names)
	var w: float = ui.FACE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+86
	ui._plate(Rect2(-w*.5,662,w,46),DEEP,GOLD,10)
	ui._words(text,0,685,21,GOLD,ui.FACE)
