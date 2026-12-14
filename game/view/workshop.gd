extends RefCounted
## Ordered fusion: the source of a drag is the donor, the drop target the host.
const Mark = preload("res://view/emblems.gd")
const Cards = preload("res://data/cards.gd")
const Watch = preload("res://sim/watch.gd")
signal landed
const LOOM := preload("res://art/cards/loom.png")
const CENTER := Vector2(0,229)
const DURATION := 1.0
const IMPACT := .84
const PICK_PITCH := 120.0
const PAGER := 80.0
const BODY := Color("#f6cd84")
const PART := Color("#a7ecff")
const PALE := Color("#eee9ce")
const DIM := Color("#abc2cd")
const NO := Color("#f99489")
const VIOLET := Color("#b498ff")
const ZONES := ["手牌","西门驻城","东门驻城","材料","牌堆"]
const INKS := [PALE,BODY,PART,VIOLET,DIM]

var elapsed := DURATION
var instant := DisplayServer.get_name()=="headless" or "--skip" in OS.get_cmdline_user_args()
var _extracted := false
var _groups := {}

var base := -1
var donor := -1
var last := -1
var page := 0
var page_size := 10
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

func clear() -> void:
	elapsed = DURATION
	base = -1
	donor = -1
	last = -1
	editing = 0
	info = ""
	preview.clear()

func _group(id: int) -> int:
	if id in _s.hand: return 0
	if id in _s.stationed: return 1 + _s.stationed[id]
	return 3 if id in _s.materials else 4

func layout() -> void:
	var boxes: Dictionary = _ui.boxes
	var half: float = _ui.width*.5
	var dx := half*335/640
	boxes.body = Rect2(-dx-82,124,164,212)
	boxes.material = Rect2(dx-82,124,164,212)
	boxes.swap = Rect2(-dx*.54-42,240,84,98)
	boxes.clear = Rect2(-dx-75,428,150,54)
	boxes.confirm = Rect2(-143,426,286,59)
	var anchor := page*page_size
	page_size = maxi(1,floori((_ui.width-PAGER)/PICK_PITCH))
	page = anchor/page_size
	pool.assign(_s.hand)
	pool.append_array(_s.materials)
	for lane in 2:
		for id in _s.stationed:
			if _s.stationed[id]==lane:
				pool.append(id)
	pool.append_array(_s.deck)
	page = clampi(page,0,maxi(0,(pool.size()-1)/page_size))
	var more := (page+1)*page_size < pool.size()
	if page > 0:
		boxes.back_page = Rect2(half-72,551,62,70 if more else 146)
	if more:
		boxes.next_page = Rect2(half-72,627 if page>0 else 551,62,70 if page>0 else 146)
	_groups.clear()
	var count := mini(page_size,pool.size()-page*page_size)
	var pitch := minf(142,floorf((half*2-PAGER)/maxi(count,1)))
	var center := -PAGER*.5 if pool.size()>page_size else 0.0
	for i in count:
		var id := pool[page*page_size+i]
		var area := Rect2(center+(i-count*.5)*pitch,538,pitch,173)
		boxes["pick:%d" % id] = area
		var zone := _group(id)
		_groups[zone] = area if not _groups.has(zone) else _groups[zone].merge(area)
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
	_ui.camp.unlock_time = 0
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
				last = -1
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
				if last>=0:
					return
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

# Only the presentation clock runs here. Watch has already committed both cards.
func completed(id: int, extracted: bool) -> void:
	clear()
	last = id
	page = 0
	_extracted = extracted
	elapsed = 0
	_ui._layout()
	_ui.queue_redraw()
	if instant:
		skip()

func playing() -> bool:
	return elapsed < DURATION

func advance(delta: float) -> void:
	if not playing():
		return
	var before := elapsed
	elapsed = minf(elapsed+delta,DURATION)
	if before < IMPACT and elapsed >= IMPACT:
		landed.emit()
	_ui.queue_redraw()

func skip() -> void:
	advance(DURATION)

func _outline(r: Rect2, color: Color) -> void:
	var points := [r.position, Vector2(r.end.x,r.position.y), r.end, Vector2(r.position.x,r.end.y)]
	for i in 4:
		_ui.draw_dashed_line(points[i],points[(i+1)%4],color,1.6,5)
		_ui._gem(points[i].x,points[i].y,4,color)

func _slot(id: int, key: String, title: String, tint: Color, active: bool) -> void:
	var r: Rect2 = _ui.boxes[key]
	var x := r.get_center().x
	_ui._plate(r.grow(4),Color("#10192bdd"),Color(tint,.92 if active else .48),15)
	_outline(r.grow(-2),Color(tint,.88))
	if id >= 0:
		_face(id,r.grow(-6))
	else:
		_ui._words("＋",x,216,41,tint)
		_ui._words("点选下方卡牌",x,268,18,DIM)
	_ui._words(title,x,361,24,tint,_ui.FACE)
	var caption: String = ZONES[_group(id)] if id>=0 else ("保留形态" if key=="body" else "赋予能力")
	if id in _s.materials:
		caption = _s.card_name(id)
	_ui._words(caption,x,396,19,PALE)

func _swap() -> void:
	var c: Vector2 = _ui.boxes.swap.get_center()-Vector2(0,11)
	Mark.image(_ui,Mark.HALO,c,138,Color(PART,.49))
	_ui.draw_circle(c,36,BODY,true,-1,true)
	_ui.draw_circle(c,34,Color("#365b72") if _ui.pressed=="swap" else Color("#102134"),true,-1,true)
	_ui.draw_arc(c,30,0,TAU,48,Color("#688595"),1.5,true)
	for side in [-1,1]:
		var tip: Vector2 = c + Vector2(17,-6)*side
		_ui.draw_polyline(PackedVector2Array([c+Vector2(-17,-6)*side,tip,tip-Vector2(8,9)*side]),PALE,3.5,true)
	_ui._words("交换",c.x,c.y+50,18,PALE,_ui.FACE)

func _face(id: int, r: Rect2, selected := false) -> void:
	_ui.card_face.draw_card(_ui,r,_s.kind(id),_s.trait_of(id),_s.second_of(id),-1,selected,
		id in _s.damaged,id in _s.materials)

func _guide() -> void:
	var r := Rect2(-84,120,168,218)
	_ui._plate(r,Color("#0c1a2aed"),Color("#5e8ca2"),18)
	_outline(r.grow(-8),Color(PART,.56))
	Mark.image(_ui,Mark.HALO,CENTER,207,Color(PART,.19))
	Mark.image(_ui,Mark.WEB,CENTER-Vector2(0,22),113,Color(PART,.72))
	_ui._words("成品预览",0,288,23,PART,_ui.FACE)
	var tip := "先选主体，再选副材"
	var detail := "也可以把副材直接拖到主体牌上"
	if not preview.is_empty():
		tip = preview.reason
		detail = "换一张牌，或交换主次再试"
		if donor in _s.stationed:
			detail = "先到修复调防收回该牌，才能当作副材"
		elif base in _s.materials:
			detail = "提取物放在右边的副材栏"
	elif base>=0:
		tip = "选择副材，让主体获得一种能力"
		if Cards.is_spell(_s.kind(base)):
			tip = "法术只能作副材，点交换移到右边"
		elif not _s.trait_of(base).is_empty() and (not _s.can_mutate() or not _s.second_of(base).is_empty()):
			tip = "成品已封口，不能继续合成"
		detail = _s.description(base,true)+"  /  "+_s.description(base,false)
	elif donor>=0:
		tip = "选择主体，保留它的形态"
	_ui._fit(tip,0,366,22,486,NO if not preview.is_empty() else PALE)
	if _ui.camp.unlock_time<=0:
		_ui._fit(detail,0,398,18,480,DIM)
	_ui._words("尚未消耗卡牌",0,456,19,DIM)

func _result() -> void:
	var finished := last >= 0
	if not finished and not preview.get("ok",false):
		_guide()
		return
	var kind: String = _s.kind(last) if finished else preview.kind
	var first: String = _s.trait_of(last) if finished else _s.trait_of(base)
	var extra: String = _s.second_of(last) if finished else preview["trait"]
	if first.is_empty():
		first = extra
		extra = ""
	var mutated := not extra.is_empty()
	if playing():
		_ritual(kind,first,extra)
	else:
		_product(kind,first,extra)
	var ability := Cards.effect(kind,first,Watch.HZ)
	if mutated:
		_ui._fit(ability,0,356,18,480,PART)
		_ui._fit(Cards.effect(kind,extra,Watch.HZ),0,381,20,480,Color("#d7caff"),_ui.FACE)
	else:
		_ui._fit(ability,0,366,22,482,PART,_ui.FACE)
	if _ui.camp.unlock_time<=0:
		_ui._fit("驻城  "+Cards.description(kind,true)+"   /   战术  "+Cards.description(kind,false),
			0,407 if mutated else 399,18,488,PALE)
	if playing():
		_ui._words("轻触跳过",0,456,19,DIM)
	elif finished:
		_ui._words("已升级驻城单位" if last in _s.stationed else "已放入起手牌",0,456,24,BODY,_ui.FACE)
	else:
		_ui._primary("confirm","二次异变" if mutated else "确认缝魂",26)
		var period := str(preview.period)
		var x: float = _ui.boxes.material.get_center().x
		_ui._fit("%s  ·  %s" % [preview.slot,period if period.begins_with("冷却") else "间隔 "+period],
			x,440,18,303,DIM)
		var cost := "原位升级" if base in _s.stationed else "消耗两张  ·  生成一张"
		_ui._words("本局仅一次  ·  "+cost if mutated else cost,x,467,18,BODY)

func _product(kind: String, first: String, extra: String, scale := Vector2.ONE, y := 0.0) -> void:
	var size := Vector2(176,229)
	var c := CENTER+Vector2(0,y)
	Mark.image(_ui,Mark.HALO,c,378,Color(PART if extra.is_empty() else VIOLET,.55))
	_ui.draw_set_transform(c,0,scale)
	_ui.card_face.draw_card(_ui,Rect2(-size*.5,size),kind,first,extra)
	_ui.draw_set_transform(Vector2.ZERO)

func _ritual(kind: String, first: String, extra: String) -> void:
	var mutated := not extra.is_empty()
	var tint := VIOLET if mutated else PART
	var pulse := sin(PI*smoothstep(.13,.89,elapsed))
	Mark.image(_ui,Mark.HALO,CENTER,550,Color(Color("#6125ef") if mutated else Color("#1984ed"),pulse))
	if elapsed < .66:
		var pull := smoothstep(0,.27,elapsed)
		var fold := 1.0-smoothstep(.54,.66,elapsed)
		var dx: float = lerpf(_ui.boxes.material.get_center().x,80,pull)
		var size := Vector2(152*fold,200)
		for side in [-1,1]:
			var center := CENTER+Vector2(side*dx*fold,-10*sin(PI*pull))
			var body := kind if side<0 else extra if mutated else first
			var graft := first if mutated and side<0 else ""
			_ui.card_face.draw_card(_ui,Rect2(center-size*.5,size),body,graft,"",-1,false,false,
				side>0 and _extracted,fold>.85,false)
		if elapsed>.20:
			_stitches(clampf((elapsed-.20)/.37,0,1),mutated)
	if elapsed>=.52:
		_burst((elapsed-.52)/.48,tint)
	if elapsed>.64:
		var flip := smoothstep(.64,IMPACT,elapsed)
		var bounce := sin(PI*smoothstep(IMPACT,DURATION,elapsed))
		_product(kind,first,extra,Vector2(flip,1.08-.08*flip+.03*bounce),-12*(1-flip)-6*bounce)

func _stitches(progress: float, mutated: bool) -> void:
	var tint := VIOLET if mutated else PART
	var count := 11
	var head := Vector2.ZERO
	for i in count:
		var amount := clampf(progress*count-i,0,1)
		if amount<=0: break
		var y := CENTER.y-93+i*17
		for j in (2 if mutated else 1):
			var x := (24.0 if i%2==0 else -24.0)*(1 if j==0 else -1)
			var a := Vector2(-x,y)
			head = a.lerp(Vector2(x,y+16),amount)
			_ui.draw_line(a,head,Color(tint,.25),9,true)
			_ui.draw_line(a,head,PART if j==0 else tint,2.8,true)
			_ui._gem(a.x,a.y,4,Color.WHITE)
			Mark.image(_ui,Mark.HALO,a,38,Color(tint,.7))
	Mark.image(_ui,Mark.HALO,head,127,tint)
	var eye := head + Vector2(88,-49)
	_ui.draw_line(head,eye,Color("#3b618e"),6,true)
	_ui.draw_line(head,eye,Color.WHITE,2,true)
	_ui.draw_circle(eye,4,BODY,false,2,true)
	_ui._gem(head.x,head.y,9,Color.WHITE)

func _burst(progress: float, tint: Color) -> void:
	var alpha := 1.0-progress
	var radius := sqrt(progress)*210
	Mark.image(_ui,Mark.HALO,CENTER,564,Color(tint,alpha))
	Mark.image(_ui,Mark.HALO,CENTER,322,Color(Color.WHITE,alpha))
	for i in 36:
		var axis := Vector2.from_angle(i*2.4)
		var p := CENTER + axis*radius*(.68+.13*(i%5))*Vector2(1.24,.54)
		_ui.draw_line(p-axis*20*alpha,p,Color(tint,alpha),2,true)
		_ui._gem(p.x,p.y,(3+i%5)*alpha,Color(Color.WHITE,alpha))

func _tray() -> void:
	var boxes: Dictionary = _ui.boxes
	for zone in _groups:
		var area: Rect2 = _groups[zone]
		var ink: Color = INKS[zone]
		var c := area.get_center().x
		var label: String = ZONES[zone]
		_ui._fit(label,c,519,19,area.size.x-2,ink,_ui.FACE)
		for sign_x in [-1,1]:
			var length := area.size.x*.5-9
			var start := label.length()*10.0+12
			if length>start:
				_ui.draw_line(Vector2(c+start*sign_x,519),Vector2(c+length*sign_x,519),Color(ink,.5),1)
				_ui._gem(c+length*sign_x,519,3,ink)
	if pool.size()>page_size:
		_ui._words("%d / %d"%[page+1,ceili(pool.size()/float(page_size))],_ui.width*.5-45,519,18,DIM)
	for key in ["back_page","next_page"]:
		if boxes.has(key):
			_ui._secondary(key,"<" if key=="back_page" else ">",26)
	for id in pool:
		var key := "pick:%d" % id
		if not boxes.has(key):
			continue
		var r: Rect2 = boxes[key]
		var c := r.get_center()
		var selected := id==base or id==donor or id==last
		var hover: bool = _ui._dragging and r.has_point(_ui._cursor)
		var external := id in _s.materials
		var width := 88.0 if external else minf(112,r.size.x-14)
		var size := Vector2(width,width*172/132)
		var rect := Rect2(Vector2(c.x,609 if external else 629)-size*.5,size)
		_face(id,rect,selected or hover)
		if selected:
			var tint := BODY if id==base else PART
			_ui._plate(Rect2(c.x-31,538,62,26),Color("#14293e"),tint,6)
			_ui._words("主体" if id==base else "副材" if id==donor else "成品",c.x,551,18,tint)
		if external:
			_ui._fit(_s.card_name(id),c.x,685,19,r.size.x,PALE,_ui.FACE)
	if _ui._dragging and _ui.pressed.begins_with("pick:"):
		var src: int = _ui.pressed.get_slice(":",1).to_int()
		_face(src,Rect2(_ui._cursor-Vector2(45,115),Vector2(90,117)),true)

func draw() -> void:
	_ui.draw_texture_rect(LOOM,Rect2(-_ui.width*.5,96,_ui.width,624),false)
	if not playing():
		_slot(base,"body","主体",BODY,editing==0)
		_slot(donor,"material","副材",PART,editing==1)
		_swap()
		_ui._secondary("clear","重新选择",19)
		if not preview.get("ok",false) and not info.is_empty():
			_ui._fit(info,_ui.boxes.material.get_center().x,454,18,310,DIM)
	_result()
	_tray()
