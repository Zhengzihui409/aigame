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
var _pulse := 0.0
var indicators := Node2D.new()

func open(ui, initial: String="forge", unlocked := false) -> void:
	_ui = ui
	_s = ui.model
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
	if unlock_time <= 0 and _s.materials.is_empty():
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

func _scout_layout() -> void:
	if not _s.can_invite():
		return
	var boxes: Dictionary = _ui.boxes
	boxes.skip_raid = Rect2(-88,291,185,60)
	boxes.west_raid = Rect2(149,291,195,60)
	boxes.east_raid = Rect2(385,291,195,60)
	var rows := _s.offers()
	for i in rows.size():
		boxes["offer:%d"%rows[i].id] = Rect2((i-(rows.size()-1)*.5)*398-188,374,376,273)

func _pill(key: String, label: String, active: bool) -> void:
	var r: Rect2 = _ui.boxes[key]
	_ui._plate(r,Color("#293d4b") if active else INK,GOLD if active else GREY)
	_ui._fit(label,r.get_center().x,r.get_center().y,21,r.size.x-18,GOLD if active else MIST)

func _scout() -> void:
	var selection := _s.offer_id
	var extra := {}
	var offers := _s.offers()
	for row in offers:
		if row.id == selection:
			extra = row
	_ui._words("第 %d 夜    ·    城火 %d / 100"%[_s.night,_s.fire],-413,120,23,GOLD,_ui.FACE)
	_ui._words("必来 %d 名"%_s.arrivals.size(),0,120,21,LIGHT)
	var forecast := "只守基础波次" if extra.is_empty() else "%s额外来敌  +%d 名"%[SIDES[_s.offer_side],extra.count]
	_ui._words(forecast,401,120,21,SEA if extra.is_empty() else RED)
	var starts := _s.wave_starts()
	for w in starts.size():
		var start := int(starts[w])
		var end := int(starts[w+1]) if w+1 < starts.size() else 10000
		var lanes := [0,0]
		var heavy := 0
		var spiders := 0
		var wolves := 0
		var boss := 0
		for arrival in _s.arrivals:
			if arrival.at >= start * Watch.HZ and arrival.at < end * Watch.HZ:
				lanes[arrival.lane] += 1
				heavy += int(arrival.code=="B")
				spiders += int(arrival.code=="s")
				wolves += int(arrival.code=="w")
				boss += int(arrival.code=="K")
		var plus: bool = not extra.is_empty() and extra.time >= start and extra.time < end
		var x := float((w-1)*398)
		_ui._plate(Rect2(x-188,149,376,121),Color("#292538") if plus else INK,RED if plus else GREY)
		_ui._words("第 %d 波    %d 秒起"%[w+1,start],x,175,22,GOLD,_ui.FACE)
		for i in 2:
			var suffix := " +%d"%extra.count if plus and _s.offer_side==i else ""
			_ui._words("%s %d%s"%[SIDES[i],lanes[i],suffix],x+(i-.5)*168,211,21,RED if suffix else LIGHT)
		var parts := PackedStringArray()
		var counts := [lanes[0]+lanes[1]-heavy-spiders-wolves-boss,spiders,heavy,wolves,boss]
		for k in counts.size():
			if counts[k]>0:
				parts.append("%s %d"%[["骨兵","蜘蛛","重甲","疾狼","首领"][k],counts[k]])
		_ui._fit("   ".join(parts),x,245,18,351,MIST)
	if not _s.can_invite():
		book.guidance(_ui,_s)
		return
	_ui._words("额外邀请    ·    至多一支",-394,321,23,GOLD,_ui.FACE)
	_pill("skip_raid","跳过邀请",selection<0)
	_pill("west_raid","引至西门",selection>=0 and _s.offer_side==0)
	_pill("east_raid","引至东门",selection>=0 and _s.offer_side==1)
	for row in offers:
		var r: Rect2 = _ui.boxes["offer:%d"%row.id]
		var x := r.get_center().x
		var picked: bool = selection==row.id
		var accent := Mark.color(row.kind)
		_ui._plate(r,Color("#1d3643") if picked else INK,GOLD if picked else GREY,16)
		if picked:
			_ui._plate(r.grow(-5),Color("#182d3d"),Color("#946c41"),13)
		_ui.card_face.draw_card(_ui,Rect2(x-170,392,112,146),row.kind,"","",-1,picked)
		_ui._words("%s ×%d"%[row.name,row.count],x+60,415,28,accent,_ui.FACE)
		_ui._words("%s  ·  %d 秒起"%[row.risk,row.time],x+60,456,20,LIGHT)
		_ui.draw_line(Vector2(x-37,481),Vector2(x+157,481),GREY,1.5)
		_ui._fit("%s / %s / %d 金币"%[row.reward,row.material,row.gold],x+60,510,20,220,SEA)
		_ui._fit(row.effect,x,563,19,340,MIST)
		_ui._words(("已选    ·    "+SIDES[_s.offer_side]) if picked else "选择这支敌军",x,607,22,GOLD if picked else LIGHT,_ui.FACE)
	_ui._words("守住本夜后，复活、提取或变卖三选一。开战前可改选。",0,683,20,MIST)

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
			_ui.boxes["take:"+str(ACTIONS[i])] = Rect2((i-1)*363-169,265,338,203)
		_ui.boxes.collect = Rect2(-156,518,312,77)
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

func _rewards() -> void:
	_ui._secondary("home","保存返回")
	_ui._words("第 %d 夜    ·    守城成功"%_s.night,0,65,35,GOLD,_ui.FACE)
	_ui._words("城火 %d / 100      本夜击退 %d      突破 %d      金币 %d"%[_s.fire,_s.kills,_s.breaches,_s.gold],0,134,23,SEA)
	_ui._rule(174,275)
	var loot := _s.loot()
	if not loot.is_empty() and not loot.claimed:
		_ui._words("来自%s的战利品   ·   三选一"%loot.name,0,219,25,LIGHT,_ui.FACE)
		for i in 3:
			var key := "take:"+str(ACTIONS[i])
			var rect: Rect2 = _ui.boxes[key]
			var x := rect.get_center().x
			var picked: bool = choice==ACTIONS[i]
			_ui._plate(rect,Color("#1f3940") if picked else INK,GOLD if picked else GREY,18)
			var name := "%d 金币"%loot.gold
			var detail := "在整备时修复损伤"
			if i == 0:
				name = loot.reward
				detail = "作为完整生物牌加入起手"
			elif i == 1:
				name = loot.material
				detail = loot.effect
			_loot_face(Rect2(x-148,279,104,136),loot,ACTIONS[i],picked)
			_ui._words(CHOICES[i],x+58,317,25,LIGHT,_ui.FACE)
			_ui._words(name,x+58,372,31,GOLD if picked else SEA,_ui.FACE)
			_ui._fit(detail,x,438,19,312,MIST)
		if choice.is_empty():
			_ui._secondary("collect","选择战利品",25,false)
		else:
			_ui._primary("collect","确认"+str(CHOICES[ACTIONS.find(choice)]),25)
		_ui._words("只有完整生物能独立出战，提取的材料只能用于合成",0,649,20,MIST)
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
