extends RefCounted
signal page_changed
## Shared camp navigation with a view-only selection and a separate confirmation.
const Watch = preload("res://sim/watch.gd")
const Mark = preload("res://view/emblems.gd")
const Cards = preload("res://data/cards.gd")
const Chronicle = preload("res://view/chronicle.gd")
const INK := Color("#0d1d30f5")
const SEA := Color("#8ce7d4")
const LIGHT := Color("#f3e9cf")
const GOLD := Color("#ffda8a")
const MIST := Color("#b1c3d0")
const GREY := Color("#48617c")
const RED := Color("#ff9481")
const PAGES := ["book","forge","scout","gates"]
const PAGE_NAMES := ["领主遗物","缝魂工坊","侦察邀敌","修复调防"]
const ACTIONS := ["revive","extract","sell"]
const CHOICES := ["完整复活","提取能力","变卖换金"]
const SIDES := ["西门","东门"]
var tab := "forge"
var choice := ""
var page := 0
var _ui
var _s: Watch
var _roster: Array[int] = []
var book := Chronicle.new()
const UNLOCK_SECONDS := 1.4
const ICE := Color("#8fe5ff")
var unlock_time := 0.0
var scouted := false
var _detail := false
var _tags: Array[Vector2] = []
var _pulse := 0.0
var indicators := Node2D.new()

func open(ui, initial: String="forge", unlocked := false) -> void:
	_ui = ui
	_s = ui.model
	_detail = false
	_tags.clear()
	tab = initial
	scouted = tab=="scout"
	unlock_time = UNLOCK_SECONDS if unlocked else 0.0
	choice = ""
	page = 0

func switch_to(where: String) -> void:
	if where=="forge" and not _s.can_fuse():
		_ui.note("第二夜开启缝魂工坊")
		return
	if tab != where:
		_ui.forge.skip()
		page_changed.emit()
		unlock_time = 0.0
	scouted = scouted or where=="scout"
	tab = where
	_ui.flash_time = 0
	page = 0
	_ui._layout()
	_ui.queue_redraw()

func repair_available() -> bool:
	if _s.gold < _s.repair_cost():
		return false
	if not _s.damaged.is_empty():
		return true
	for tower in _s.towers:
		if _s.needs_repair(tower.id):
			return true
	return false

func animate(delta: float) -> void:
	if tab=="forge":
		_ui.forge.advance(delta)
	if unlock_time <= 0 and _s.materials.is_empty() and (tab!="scout" or _s.offer_id<0):
		return
	_pulse = fmod(_pulse+delta*3.5,TAU)
	if unlock_time>0:
		unlock_time = maxf(0,unlock_time-delta)
		if unlock_time==0:
			_ui.queue_redraw()
	indicators.queue_redraw()

func _dot(key: String, color: Color, glow: float) -> void:
	var r: Rect2 = _ui.boxes["tab:"+key]
	var p := Vector2(r.end.x-12,r.position.y+12)
	Mark.image(indicators,Mark.HALO,p,42,Color(color,glow))
	indicators.draw_circle(p,5,color,true,-1,true)

# Redraw only this small overlay during the pulse, not all workshop cards.
func draw_indicators() -> void:
	if not _s or _s.phase!=Watch.Phase.PREP:
		return
	if tab=="scout" and _s.offer_id>=0:
		for tag in _tags:
			Mark.image(indicators,Mark.HALO,tag,94,Color(1,.3,.11,.4+.26*sin(_pulse)))
	if repair_available():
		_dot("gates",GOLD,.56)
	if not scouted:
		_dot("scout",MIST,.36)
	if unlock_time>0 or not _s.materials.is_empty():
		_dot("forge",ICE,.61+.37*sin(_pulse))
	if unlock_time>0:
		var alpha := smoothstep(0,.22,unlock_time)
		var tint := Color(ICE,alpha)
		Mark.image(indicators,Mark.HALO,Vector2(0,410),390,Color(ICE,.18*alpha))
		for side in [-1,1]:
			indicators.draw_line(Vector2(side*137,410),Vector2(side*278,410),tint,1.0)
			_ui._gem(side*128,410,5,tint,indicators)
		_ui._words("缝魂工坊已开启",0,410,26,tint,_ui.FACE,indicators)

func layout() -> void:
	var boxes: Dictionary = _ui.boxes
	boxes.home = Rect2(-596,22,135,60)
	if _s.phase == Watch.Phase.WON:
		_reward_layout()
		return
	for i in PAGES.size():
		boxes["tab:"+str(PAGES[i])] = Rect2(-440+i*160,22,150,60)
	boxes.begin = Rect2(376,18,216,66)
	match tab:
		"forge": _ui.forge.layout()
		"scout": _scout_layout()
		"gates": _gate_layout()

func release(source: String, dest: String, dragged: bool) -> void:
	if _s.phase == Watch.Phase.PREP and tab=="forge" and (source.begins_with("pick:") or source in ["swap","clear","confirm","body","material","back_page","next_page"]):
		_ui.forge.release(source,dest,dragged)
		return
	if source != dest or source.is_empty():
		return
	if source.begins_with("tab:"):
		switch_to(source.get_slice(":",1))
	elif source == "wave_detail":
		_detail = not _detail
		_ui.queue_redraw()
	elif source == "begin" and tab != "scout":
		switch_to("scout")
	elif source.begins_with("take:"):
		choice = source.get_slice(":",1)
		_ui.queue_redraw()
	elif source == "collect":
		var loot := _s.loot()
		var pick := "claim" if not loot.is_empty() and not loot.claimed else book.draft_type(_s)
		if choice.is_empty():
			_ui.note("请先选择一项")
		elif not pick.is_empty():
			_ui.command.emit(pick+":"+choice)
	elif source in ["next_roster","prev_roster"]:
		page += 1 if source == "next_roster" else -1
		_ui._layout()
		_ui.queue_redraw()
	else:
		_ui.command.emit(source)

func _bar() -> void:
	_ui._secondary("home","保存返回")
	for i in PAGES.size():
		var name: String = "tab:"+str(PAGES[i])
		var label: String = Chronicle.TRIAL_TITLE if PAGES[i]=="book" and not _s.is_campaign else PAGE_NAMES[i]
		if PAGES[i] == tab:
			var r: Rect2 = _ui.boxes[name]
			_ui._plate(r,Color("#17393e"),SEA)
			_ui._words(label,r.get_center().x,52,23,SEA,_ui.FACE)
		else:
			_ui._secondary(name,label,22,PAGES[i]!="forge" or _s.can_fuse())
	_ui._words("金币 %d"%_s.gold,279,51,21,GOLD)
	_ui._primary("begin","开始守夜" if tab=="scout" else "前往侦察",25)

func draw() -> void:
	_ui.draw_rect(Rect2(-960,0,1920,720),Color("#050f20d7"))
	if _s.phase == Watch.Phase.WON:
		_rewards()
	else:
		_bar()
		match tab:
			"book": book.draw(_ui,_s,false)
			"forge": _ui.forge.draw()
			"scout": _scout()
			"gates": _gates()

const ENEMY_ICONS := Chronicle.ENEMY_ICONS
const ENEMY_NAMES := {"b":"骨兵","s":"蜘蛛","B":"重甲","w":"疾狼","K":"首领"}
const DANGER := {Cards.SPIDER:1, Cards.ARMOR:2, Cards.WOLF:3}

func _scout_layout() -> void:
	var boxes: Dictionary = _ui.boxes
	boxes.wave_detail = Rect2(436,91,150,48)
	if not _s.can_invite():
		return
	boxes.skip_raid = Rect2(-90,286,180,54)
	for row in _s.offers():
		var x: int = (row.id-1)*398
		boxes["offer:%d"%row.id] = Rect2(x-188,350,376,274)
		for side in 2:
			boxes["offer:%d:%d"%[row.id,side]] = Rect2(x-171+176*side,624,166,56)

# Preview with the same entry times as combat. On night four the two
# armoured enemies straddle the wave boundary at 30 seconds.
func _forecast() -> Array[Dictionary]:
	var waves: Array[Dictionary] = []
	var starts := _s.wave_starts()
	for start in starts:
		waves.append({"start":start,"count":[0,0],"types":[{},{}],"extra":[0,0]})
	var schedule: Array[Dictionary] = _s.arrivals.duplicate()
	Watch.Raids.merge(schedule,_s.offer_id,_s.offer_side,Watch.HZ)
	for unit in schedule:
		var w := starts.size()-1
		while w>0 and unit.at<starts[w]*Watch.HZ:
			w-=1
		var wave := waves[w]
		if unit.invited:
			wave.extra[unit.lane]+=1
		else:
			wave.count[unit.lane]+=1
			var types: Dictionary = wave.types[unit.lane]
			types[unit.code] = types.get(unit.code,0)+1
	return waves

func _threat(x: float, wave: Dictionary, side: int, peak: int) -> void:
	var y := 207+44*side
	var count: int = wave.count[side]
	var added: int = wave.extra[side]
	var types: Dictionary = wave.types[side]
	_ui._words(SIDES[side],x-149,y-4,19,LIGHT)
	_ui._words(str(count),x-107,y-4,21,LIGHT)
	var pressure := float(count)/peak
	_ui.draw_rect(Rect2(x-169,y+12,89,5),GREY)
	_ui.draw_rect(Rect2(x-169,y+12,89*pressure,5),Color("#dcad73").lerp(Color("#ff584c"),pressure))
	if added:
		_ui.draw_rect(Rect2(x-169+89*pressure,y+12,89.0*added/peak,5),GOLD)
		var at := Vector2(x+154,y)
		_ui._plate(Rect2(at-Vector2(22,17),Vector2(44,34)),Color("#852835"),GOLD,6)
		_ui._words("+%d"%added,at.x,at.y,21,GOLD)
		_tags.append(at)
	var width := 199 if added else 245
	var step := minf(59.0,float(width)/maxi(1,types.size()))
	var pos := x-70
	var parts := PackedStringArray()
	for code in ENEMY_ICONS:
		if not types.has(code):
			continue
		if _detail:
			parts.append("%s%d"%[ENEMY_NAMES[code],types[code]])
		else:
			Mark.image(_ui,ENEMY_ICONS[code],Vector2(pos+17,y-1),43 if code=="b" else 36)
			_ui.draw_circle(Vector2(pos+38,y+5),11,Color("#080f1b"))
			_ui._words(str(types[code]),pos+38,y+5,18,LIGHT)
		pos+=step
	if _detail:
		_ui._fit(" ".join(parts),x-70+width*.5,y,18,width,LIGHT)

func _scout() -> void:
	_tags.clear()
	var waves := _forecast()
	var peak := 1
	for wave in waves:
		for lane in 2:
			peak = maxi(peak,wave.count[lane]+wave.extra[lane])
	_ui._words("第 %d 夜    ·    城火 %d / 100"%[_s.night,_s.fire],-442,115,22,LIGHT,_ui.FACE)
	var extra := "未邀敌"
	if _s.offer_id>=0:
		var raid := _s.offers()[_s.offer_id]
		extra = "%s   %s +%d"%[SIDES[_s.offer_side],raid.name,raid.count]
	_ui._words("必来 %d 名    ·    %s"%[_s.arrivals.size(),extra],0,115,21,RED if _s.offer_id>=0 else MIST)
	_ui._secondary("wave_detail","图标概览" if _detail else "波次明细",19)
	for w in waves.size():
		var wave := waves[w]
		var x := (w-1)*398
		var hot: bool = wave.extra.max()>0
		_ui._plate(Rect2(x-188,146,376,130),Color("#302130") if hot else INK,RED if hot else GREY)
		_ui._words("第 %d 波    ·    %d 秒起"%[w+1,wave.start],x,167,20,GOLD if hot else MIST,_ui.FACE)
		for side in 2:
			_threat(x,wave,side,peak)
	indicators.queue_redraw()
	if not _s.can_invite():
		book.guidance(_ui,_s)
		return
	_ui._words("赏金契约    ·    限邀一支",-398,312,24,GOLD,_ui.FACE)
	_ui._secondary("skip_raid","跳过邀请",22)
	_ui._words("守住后，复活、提取或变卖三选一",398,312,20,MIST)
	for row in _s.offers():
		_contract(row)

func _skull(p: Vector2) -> void:
	var dark := Color("#361824")
	_ui.draw_circle(p,10,RED,true,-1,true)
	_ui.draw_rect(Rect2(p+Vector2(-6,5),Vector2(12,7)),RED)
	for sign_x in [-1,1]:
		_ui.draw_circle(p+Vector2(4*sign_x,1),3.1,dark,true,-1,true)
		_ui.draw_line(p+Vector2(2*sign_x,9),p+Vector2(2*sign_x,13),dark,1.5)
	_ui.draw_circle(p+Vector2(0,6),1.5,dark)

func _contract(row: Dictionary) -> void:
	var r: Rect2 = _ui.boxes["offer:%d"%row.id]
	var x := r.get_center().x
	var picked: bool = _s.offer_id==row.id
	r.size.y = 346
	book.frame(_ui,r,picked,true)
	var center := Vector2(x-94,418)
	Mark.image(_ui,Mark.HALO,center,204,Color("#ee303daa"))
	_ui.draw_arc(center,54,0,TAU,48,Color("#f465514f"),1.5,true)
	if row.kind==Cards.WOLF:
		Mark.portrait(_ui,Cards.WOLF,"",center,134)
	elif row.kind==Cards.ARMOR:
		Mark.image(_ui,ENEMY_ICONS.b,center+Vector2(-14,1),124)
		Mark.image(_ui,Mark.ARMOR,center+Vector2(24,23),68)
	else:
		Mark.image(_ui,ENEMY_ICONS.s,center,139)
	_ui._words("%s ×%d"%[row.name,row.count],x+75,387,28,LIGHT,_ui.FACE)
	var danger: int = DANGER[row.kind]
	for i in danger:
		_skull(Vector2(x+75+(i-(danger-1)*.5)*28,422))
	_ui._words("%s  ·  %d 秒起"%[row.risk,row.time],x+75,456,19,RED)
	_ui.draw_line(Vector2(x-155,481),Vector2(x+155,481),GREY,1)
	_ui.card_face.draw_card(_ui,Rect2(x-145,490,58,76),row.kind)
	_ui.card_face.draw_card(_ui,Rect2(x-29,490,58,76),row.kind,"","",-1,false,false,true)
	book.coins(_ui,Vector2(x+116,529),.39)
	_ui._words(row.reward,x-116,576,18,SEA)
	_ui._words(row.material,x,576,18,ICE)
	_ui._words("%d 金币"%row.gold,x+116,576,18,GOLD)
	_ui._fit(row.effect,x,605,19,336,LIGHT)
	for side in 2:
		var key := "offer:%d:%d"%[row.id,side]
		if picked and _s.offer_side==side:
			_ui._primary(key,"已引至"+str(SIDES[side]),21)
		else:
			_ui._secondary(key,"引至"+str(SIDES[side]),21)

func _gate_layout() -> void:
	_roster.clear()
	_roster.append_array(_s.stationed.keys())
	_roster.append_array(_s.damaged)
	page = clampi(page,0,maxi(0,(_roster.size()-1)/6))
	for i in mini(6,_roster.size()-page*6):
		var id := _roster[page*6+i]
		var key := "repair:" if _s.needs_repair(id) else "recall:"
		_ui.boxes[key+str(id)] = Rect2(-243+582*(i%2),214+126*(i/2),211,66)
	if page>0: _ui.boxes.prev_roster = Rect2(-235,600,161,60)
	if (page+1)*6<_roster.size(): _ui.boxes.next_roster = Rect2(74,600,161,60)

func _gates() -> void:
	_ui._words("城门调防",0,136,30,GOLD,_ui.FACE)
	_ui._words("完好驻军可收回起手，受损建筑须先修复",0,175,20,MIST)
	if _roster.is_empty():
		_ui._words("还没有驻城单位或损坏的牌",0,380,26,LIGHT)
	for i in mini(6,_roster.size()-page*6):
		var id := _roster[page*6+i]
		var center := Vector2(-301 + 582*(i%2),247+126*(i/2))
		_ui._plate(Rect2(center-Vector2(274,53),Vector2(553,106)),INK,GREY)
		_ui.card_face.draw_card(_ui,Rect2(center-Vector2(258,44),Vector2(68,88)),
			_s.kind(id),_s.trait_of(id),_s.second_of(id),-1,false,_s.needs_repair(id))
		_ui._fit(_s.card_name(id),center.x-70,center.y-18,23,202,Mark.color(_s.kind(id)),_ui.FACE)
		var state := "已损坏"
		if id in _s.stationed:
			state = SIDES[_s.stationed[id]]
			for tower in _s.towers:
				if tower.id == id:
					state += "  ·  耐久 %d/%d"%[tower.hp,Cards.TOWER_HP]
		_ui._fit(state,center.x-70,center.y+19,19,200,MIST)
		if _s.needs_repair(id):
			_ui._secondary("repair:"+str(id),"免费修复" if _s.repair_cost()==0 else "修复  %d 金币"%_s.repair_cost(),21,_s.gold>=_s.repair_cost())
		else:
			_ui._secondary("recall:"+str(id),"收回",22)
	if page>0: _ui._secondary("prev_roster","上一页")
	if (page+1)*6<_roster.size(): _ui._secondary("next_roster","下一页")
	_ui._words("第 %d 夜    ·    城火 %d    ·    金币 %d"%[_s.night,_s.fire,_s.gold],0,686,21,SEA)

func _reward_layout() -> void:
	var reward := _s.loot()
	if not reward.is_empty() and not reward.claimed:
		for i in ACTIONS.size():
			_ui.boxes["take:"+str(ACTIONS[i])] = Chronicle.choice_rect(i)
		_ui.boxes.collect = Chronicle.COLLECT
	elif book.draft_type(_s)!="":
		book.draft_layout(_ui,_s)
	elif _s.is_campaign:
		_ui.boxes.advance = Rect2(-154,574 if _s.is_final() else 539,308,76)
	else:
		_ui.boxes.advance = Rect2(-153,460,306,75)

func _loot_face(rect: Rect2, loot: Dictionary, action: String, selected: bool) -> void:
	if action == "sell":
		_ui.card_face.draw_item(_ui,rect,Chronicle.RUNE["bounty"],selected)
	else:
		_ui.card_face.draw_card(_ui,rect,loot.kind,"","",-1,selected,false,action=="extract",false)

func _bounty(loot: Dictionary) -> void:
	_ui._words("来自%s的战利品    ·    三选一"%loot.name,0,145,27,LIGHT,_ui.FACE)
	for i in ACTIONS.size():
		var rect: Rect2 = _ui.boxes["take:"+str(ACTIONS[i])]
		var x := rect.get_center().x
		var selected: bool = choice==ACTIONS[i]
		book.frame(_ui,rect,selected)
		_ui._words(CHOICES[i],x,216,27,GOLD if selected else LIGHT,_ui.FACE)
		var detail := "加入起手，可独立出战或作主体"
		var color := SEA
		if i==2:
			book.coins(_ui,Vector2(x,340),1.15)
			_ui._words("+%d 金币"%loot.gold,x,465,35,GOLD,_ui.FACE)
			detail = "整备时修复建筑或留作后手"
			color = GOLD
		elif i==1:
			_loot_face(Rect2(x-82,245,164,214),loot,"extract",selected)
			_ui._words(loot.material,x,479,24,ICE,_ui.FACE)
			detail = loot.effect
			color = ICE
		else:
			_ui.card_face.draw_card(_ui,Rect2(x-94,247,188,245),loot.kind,"","",-1,selected)
		_ui._fit(detail,x,520,20,338,color)
	if choice.is_empty():
		_ui._secondary("collect","选择战利品",25,false)
	else:
		_ui._primary("collect","确认"+str(CHOICES[ACTIONS.find(choice)]),25)
	_ui._words("提取的材料只能用于合成，确认前可改选",0,678,20,MIST)

func _rewards() -> void:
	_ui._secondary("home","保存返回")
	if _s.is_campaign and _s.is_final():
		book.recap(_ui,_s)
		return
	_ui._words("第 %d 夜    ·    守城成功"%_s.night,0,43,32,GOLD,_ui.FACE)
	_ui._words("城火 %d / 100      本夜击退 %d      突破 %d      金币 %d"%[_s.fire,_s.kills,_s.breaches,_s.gold],0,87,21,SEA)
	_ui._rule(114,275)
	var loot := _s.loot()
	if not loot.is_empty() and not loot.claimed:
		_bounty(loot)
	elif book.draft_type(_s)!="":
		book.draft(_ui,_s,choice)
	elif _s.is_campaign:
		book.recap(_ui,_s)
	else:
		_ui._plate(Rect2(-364,219,728,187),INK,GREY,18)
		var x := 0 if loot.is_empty() else 60
		_ui._words("本夜没有邀请敌人" if loot.is_empty() else "战利品已收取",x,273,29,LIGHT,_ui.FACE)
		var result := "守住了两侧必来的敌军"
		if not loot.is_empty():
			_loot_face(Rect2(-301,236,116,151),loot,loot.action,false)
			result = ["获得 "+str(loot.reward),"获得 "+str(loot.material),"获得 %d 金币"%loot.gold][ACTIONS.find(loot.action)]
		_ui._words(result,x,344,25,SEA)
		_ui._primary("advance","次夜整备" if _s.ready_next() else "结束试炼",27)
