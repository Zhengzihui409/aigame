extends RefCounted
## Ordered fusion: the source of a drag is the donor, the drop target the host.
const Mark = preload("res://view/emblems.gd")
const Cards = preload("res://data/cards.gd")
const Watch = preload("res://sim/watch.gd")
const PAGE := 14
const BODY := Color("#f6cd84")
const PART := Color("#8febda")
const PALE := Color("#eee9ce")
const DIM := Color("#abc2cd")
const NO := Color("#f99489")
const PANEL := Color("#0c1a2af2")

var base := -1
var donor := -1
var last := -1
var page := 0
var pool: Array[int] = []
var preview := {}
var editing := 0
var info := ""
var _ui
var _s: Watch

func open(ui, suggest := false) -> void:
	_ui = ui
	_s = ui.model
	clear()
	pool.clear()
	page = 0
	if suggest:
		for id in _s.hand + _s.deck + _s.stationed.keys():
			if _s.kind(id) == Cards.TOWER and _s.trait_of(id).is_empty() and base < 0:
				base = id
			if _s.kind(id) == Cards.SPIDER and id not in _s.stationed and _s.trait_of(id).is_empty() and donor < 0:
				donor = id
		if _s.can_mutate():
			for candidate in _s.stationed.keys()+_s.hand+_s.deck:
				if not _s.trait_of(candidate).is_empty():
					for material in _s.materials+_s.hand+_s.deck:
						if _s.preview(candidate,material).ok:
							base = candidate
							donor = material
							break
					if base==candidate:
						break
		if donor < 0 or base < 0:
			clear()
		else:
			editing = 1
			info = "二次异变试配，确认将消耗本局唯一一次机会" if not _s.trait_of(base).is_empty() else "试配中，确认后才消耗两张牌"

func clear() -> void:
	base = -1
	donor = -1
	last = -1
	editing = 0
	info = ""
	preview.clear()

func layout() -> void:
	var boxes: Dictionary = _ui.boxes
	boxes.body = Rect2(-549,135,180,158)
	boxes.material = Rect2(-249,135,180,158)
	boxes.swap = Rect2(-358,176,98,70)
	boxes.clear = Rect2(-397,314,156,50)
	boxes.confirm = Rect2(308,306,249,61)
	pool.clear()
	for id in _s.hand + _s.materials + _s.stationed.keys() + _s.deck:
		pool.append(id)
	page = clampi(page,0,maxi(0,(pool.size()-1)/PAGE))
	if page > 0:
		boxes.back_page = Rect2(-625,503,54,90)
	if (page+1)*PAGE < pool.size():
		boxes.next_page = Rect2(571,503,54,90)
	for i in mini(PAGE,pool.size()-page*PAGE):
		var id := pool[page*PAGE+i]
		boxes["pick:%d" % id] = Rect2(-562+162*(i%7),441+115*(i/7),152,104)
	preview = _s.preview(base,donor) if base>=0 and donor>=0 else {}

func _choose(id: int) -> void:
	last = -1
	info = ""
	if id == base:
		base = -1
		editing = 0
	elif id == donor:
		donor = -1
		editing = 1
	elif id in _s.materials:
		donor = id
		if base < 0: editing = 0
	elif id in _s.stationed:
		base = id
		editing = 1
	elif editing == 0:
		base = id
		editing = 1
	else:
		donor = id
		if base < 0: editing = 0

func release(source: String, dest: String, dragged: bool) -> void:
	if source.begins_with("pick:"):
		var id := source.get_slice(":",1).to_int()
		if source == dest and not dragged:
			_choose(id)
		elif dest.begins_with("pick:") and source != dest:
			base = dest.get_slice(":",1).to_int()
			donor = id
			editing = 1
			last = -1
			info = ""
		elif dest in ["body","material"]:
			editing = 0 if dest=="body" else 1
			_choose(id)
		else:
			return
	elif source == dest and not source.is_empty():
		match source:
			"swap":
				var tmp := base
				base = donor
				donor = tmp
				editing = 0 if base<0 else 1
				info = ""
			"body", "material":
				editing = 0 if source=="body" else 1
				info = "从下方挑选%s" % ("主体" if editing==0 else "副材")
				last = -1
			"clear": clear()
			"back_page": page -= 1
			"next_page": page += 1
			"confirm":
				if preview.get("ok",false):
					_ui.fuse_requested.emit(base,donor)
					return
				info = preview.get("reason","请先选齐主体和副材")
			_:
				_ui.command.emit(source)
				return
	else:
		return
	_ui._layout()
	_ui.queue_redraw()

func completed(id: int) -> void:
	clear()
	last = id
	page = 0
	_ui._layout()
	_ui.queue_redraw()

func _thumbnail(id: int, center: Vector2, width: int, selected := false) -> void:
	var size := Vector2(width,roundf(width * 172.0 / 132.0))
	_ui.card_face.draw_card(_ui,Rect2(center-size*.5,size),_s.kind(id),_s.trait_of(id),
		_s.second_of(id),-1,selected,id in _s.damaged,id in _s.materials)

func _tile(id: int, name: String, title: String, color: Color, chosen: bool) -> void:
	var r: Rect2 = _ui.boxes[name]
	var c := r.get_center()
	_ui._plate(r,Color("#15283b") if chosen else Color("#102133"),color if chosen else Color("#496275"),15)
	_ui._words(title,c.x,c.y-57,19,color)
	if id < 0:
		_ui._words("＋",c.x,c.y+4,44,DIM)
		_ui._words("点选下方卡牌",c.x,c.y+54,18,DIM)
		return
	_thumbnail(id,c,64)
	_ui._fit(_s.card_name(id),c.x,c.y+55,24,155,PALE,_ui.FACE)

func _result() -> void:
	_ui._plate(Rect2(-20,107,611,277),PANEL,Color("#536f76"),20)
	var ok: bool = preview.get("ok",false)
	var finished := last >= 0 and _s.cards.has(last)
	if ok or finished:
		var label: String = _s.card_name(last) if finished else preview.name
		var kind: String = _s.kind(last) if finished else preview.kind
		var upgraded := not finished and not str(preview.get("previous","")).is_empty()
		var ability: String = _s.trait_of(last) if finished else _s.trait_of(base) if upgraded else preview["trait"]
		var secondary: String = _s.second_of(last) if finished else preview["trait"] if upgraded else ""
		Mark.image(_ui,Mark.HALO,Vector2(81,213),208,Color(Mark.color(kind),.34))
		_ui.card_face.draw_card(_ui,Rect2(12,122,132,172),kind,ability,secondary)
		_ui._fit(label,363,145,32,380,BODY,_ui.FACE)
		if finished:
			_ui._words("已合成",78,322,22,PART)
			_ui._fit("驻城   " + _s.description(last,true),363,201,21,404,PALE)
			_ui._fit("战术   " + _s.description(last,false),363,238,21,404,PALE)
			_ui._words("已升级驻城单位" if last in _s.stationed else "已放入起手牌",363,312,23,PART)
		else:
			if upgraded:
				_ui._fit(preview.previous,363,182,19,401,BODY)
			_ui._fit(preview.effect,363,212 if upgraded else 187,20,400,PART)
			_ui._fit("驻城 2   "+str(preview.deploy),363,242 if upgraded else 226,19,400,PALE)
			_ui._fit("战术 1   "+str(preview.tactic),363,272 if upgraded else 258,19,400,PALE)
			var period := str(preview.period)
			_ui._fit("%s  ·  %s" % [preview.slot,period if period.begins_with("冷却") else "间隔 "+period],137,321,19,273,DIM)
			_ui._words("消耗两张  ·  生成一张",137,351,19,DIM)
			_ui._primary("confirm","二次异变" if upgraded else "确认合成",25)
	else:
		_ui._words("合成预览",285,163,30,BODY,_ui.FACE)
		if not preview.is_empty():
			_ui._fit(preview.reason,285,225,23,557,NO)
			var suggested := "换一张牌，或交换主次再试"
			if donor in _s.stationed:
				suggested = "先到修复调防收回该牌，才能当作副材"
			elif donor in _s.materials or base in _s.materials:
				suggested = "试试把提取物放在右边的副材栏"
			_ui._fit(suggested,285,276,20,550,DIM)
		elif base >= 0:
			var tip := "选择副材，让主体获得一种能力"
			if Cards.is_spell(_s.kind(base)):
				tip = "法术只能作副材，点交换移到右边"
			elif not _s.trait_of(base).is_empty() and (not _s.can_mutate() or not _s.second_of(base).is_empty()):
				tip = "成品已封口，不能继续合成"
			_ui._fit(tip,285,211,22,550,PALE)
			_ui._fit(_s.description(base,true),285,255,20,550,DIM)
			_ui._fit(_s.description(base,false),285,289,20,550,DIM)
		else:
			_ui._words("先选主体，再选副材",285,221,23,PALE)
			_ui._words("也可以把副材直接拖到主体牌上",285,273,20,DIM)
		_ui._words("尚未消耗卡牌",285,333,18,DIM)

func draw() -> void:
	_ui._plate(Rect2(-591,107,544,277),PANEL,Color("#536f76"),20)
	_tile(base,"body","主体  ·  保留形态",BODY,editing==0)
	_tile(donor,"material","副材  ·  赋予能力",PART,editing==1)
	_ui._secondary("swap","交换",21)
	_ui._secondary("clear","重新选择",20)
	_result()
	var hint := info if not info.is_empty() else "点选主体和副材，或把副材拖到主体上"
	if _s.can_mutate() and info.is_empty(): hint = "本局可再改造一张成品，限一次"
	if _ui.camp.unlock_time<=0:
		_ui._fit(hint,0,410,21,720,PALE)
	_ui._words("可选 %d 张"%pool.size(),-505,410,19,DIM)
	_ui._words("%d / %d 页"%[page+1,maxi(1,ceili(pool.size()/float(PAGE)))],503,410,18,DIM)
	for key in ["back_page","next_page"]:
		if _ui.boxes.has(key):
			_ui._secondary(key,"<" if key=="back_page" else ">",26)
	for id in pool:
		var key := "pick:%d" % id
		if not _ui.boxes.has(key):
			continue
		var r: Rect2 = _ui.boxes[key]
		var c := r.get_center()
		var flag := "起手" if id in _s.hand else "牌堆"
		if id in _s.materials:
			flag = "材料"
		if id in _s.stationed:
			flag = "西门" if _s.stationed[id]==0 else "东门"
		var selected := id==base or id==donor
		if selected: flag = "主体" if id==base else "副材"
		var line := BODY if id==base else PART if id==donor else Color("#52657a")
		if _ui._dragging and _ui._button(_ui._cursor)==key:
			line = BODY
		_ui._plate(r,Color("#283342") if selected else Color("#0e2033"),line,11)
		_thumbnail(id,c+Vector2(-40,0),56,selected)
		var label := _s.card_name(id)
		var ink := Mark.color(_s.kind(id))
		var x := c.x+30
		_ui._words(flag,x,c.y-25,18,line if selected else DIM)
		if label.length() <= 4:
			_ui._fit(label,x,c.y+13,21,78,ink,_ui.FACE)
		else:
			# Keep the two-character ability prefixes intact on long names.
			var split := 4 if label.length() >= 7 else 2
			_ui._fit(label.left(split),x,c.y+4,19,78,ink,_ui.FACE)
			_ui._fit(label.substr(split),x,c.y+27,19,78,ink,_ui.FACE)
	if _ui._dragging and _ui.pressed.begins_with("pick:"):
		var src: int = _ui.pressed.get_slice(":",1).to_int()
		var fallback: Vector2 = _ui._cursor + Vector2(0,-58)
		_thumbnail(src,fallback,76,true)
