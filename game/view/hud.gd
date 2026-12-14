extends Node2D
## Canvas space is centred on x=0. The same bounds are used for painting and hit-testing.
signal command(id: String)
signal selected(id: int)
signal dropped(id: int, lane: int, deploy: bool)
signal fuse_requested(base: int, material: int)
const Workshop = preload("res://view/workshop.gd")
const Camp = preload("res://view/camp.gd")
const Mark = preload("res://view/emblems.gd")
var forge := Workshop.new()
var camp := Camp.new()
var resume_label := ""
var confirm_new := false
var next_seed := Watch.DEFAULT_SEED
var confirm_restart := false
var show_book := false
const Cards = preload("res://data/cards.gd")
const TOWER := preload("res://art/units/watchtower.svg")
const HALO := preload("res://art/halo.svg")
const NO_POINTER := -2
const MOUSE := -1
const DRAG_DISTANCE := 16.0
var held := -1
var _pointer := NO_POINTER
var _origin := Vector2.ZERO
var _cursor := Vector2.ZERO
var _dragging := false
var _retap := false
var hand_boxes: Array[Rect2] = []
var targets: Array[Rect2] = []
const Watch = preload("res://sim/watch.gd")
const FACE := preload("res://art/type/watch-serif.otf")
const LABEL := preload("res://art/type/watch-sans.otf")
const FLAME := preload("res://art/ember.svg")
const SHIELD := preload("res://art/units/aegis.svg")
const GOLD := Color("#ffdc93")
const BONE := Color("#fff4d5")
const MINT := Color("#92e6d3")
const STONE := Color("#9daec5")
const DARK := Color("#081321")
const RED := Color("#ff8e84")
const WAVE_NAMES := ["一", "二", "三"]
var model: Watch
var vitals: Array = []
var width := 1280.0
var rate := 1
var muted := false
var boxes := {}
var pressed := ""
var flash := ""
var flash_time := 0.0
var loss := 0
var loss_tick := -100
var _shown: Array = []
var _plates := {}

# Each atlas cell includes four pixels for the selection rim and a one-pixel gutter.
const CARD_SIZE := Vector2(126,134)
const CELL := Vector2i(136,144)
const FACES := [Cards.TOWER,Cards.GUARD,Cards.PULSE,Cards.SPIDER,Cards.ARMOR,Cards.WOLF,
	Cards.FROST,Cards.BELL,Cards.MINT,Cards.FURNACE,Cards.HEALER,Cards.RAVEN,Cards.BIND,Cards.HEAL,Cards.CHAIN]
const PRICE_STATES := Cards.DEPLOY_COST + 1
var _faces: Texture2D

func _ready() -> void:
	var cache := SubViewport.new()
	cache.size = CELL * Vector2i(FACES.size(),PRICE_STATES * 2)
	cache.transparent_bg = true
	cache.disable_3d = true
	cache.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(cache)
	var brush := Node2D.new()
	brush.draw.connect(_paint_faces.bind(brush))
	cache.add_child(brush)
	_faces = cache.get_texture()

func _paint_faces(brush: Node2D) -> void:
	for column in FACES.size():
		for row in PRICE_STATES * 2:
			var pos := Vector2(CELL * Vector2i(column,row)) + Vector2(5,5)
			_paint_card(brush,FACES[column],Rect2(pos,CARD_SIZE),row % PRICE_STATES,row >= PRICE_STATES)


func configure(span: float, state: Watch) -> void:
	width = span
	model = state
	_layout()
	queue_redraw()

func refresh(state: Watch, speed: int, silent: bool) -> void:
	model = state
	rate = speed
	muted = silent
	var next := [model.phase,model.paused,held,rate,muted,model.fire,model.wave,model.kills,resume_label,confirm_new,next_seed,
		model.tick / Watch.HZ, model.hand.duplicate(),model.mana,model.deck.size(),model.discard.size(),
		model.damaged.size(),model.stationed.size(),model.cursor,model.units.size(),
		mini(model.tick-loss_tick,18),model.tick/3 if not vitals.is_empty() else 0,show_book,confirm_restart,model.gold]
	if next == _shown:
		return
	_shown = next
	_layout()
	queue_redraw()

func _layout() -> void:
	boxes.clear()
	hand_boxes.clear()
	targets.clear()
	var right := width * .5 - 50
	if model.phase in [Watch.Phase.PREP, Watch.Phase.WON]:
		camp.layout()
		return
	boxes.sound = Rect2(right - 68,20,68,68)
	if model.phase == Watch.Phase.READY:
		if resume_label.is_empty() or confirm_new:
			boxes.start = Rect2(-520,570,250,75)
			boxes.journey = Rect2(-193,562,386,89)
			boxes.seed = Rect2(270,570,250,75)
			if confirm_new:
				boxes.load = Rect2(-101,491,202,55)
		else:
			boxes.start = Rect2(-306,568,275,82)
			boxes.load = Rect2(8,568,300,82)
	elif model.phase == Watch.Phase.PLAY:
		if show_book:
			boxes.close_book = Rect2(-131,608,262,72)
			return
		boxes.pause = Rect2(right - 148,20,68,68)
		boxes.speed = Rect2(right - 240,20,78,68)
		for i in model.hand.size():
			var x := (i - (model.hand.size() - 1) * .5) * 140
			hand_boxes.append(Rect2(Vector2(x-CARD_SIZE.x*.5,571),CARD_SIZE))
		if held >= 0:
			for side in 2:
				for row in 2:
					targets.append(Rect2((-370 if side == 0 else 370)-153,147 + 100*row,306,86))
		elif model.paused:
			boxes.restart = Rect2(-245,287,228,70)
			boxes.resume = Rect2(17,287,228,70)
			boxes.home = Rect2(-244,407,227,61)
			boxes.book = Rect2(17,407,227,61)
	else:
		boxes.restart = Rect2(-154,436,308,78)
		boxes.home = Rect2(-107,545,214,63)

func reset_feedback() -> void:
	flash_time = 0
	vitals.clear()
	loss_tick = -100
	confirm_new = false
	confirm_restart = false
	show_book = false
	cancel_pointer()

func lost_fire(at: int, amount: int) -> void:
	loss = amount
	loss_tick = at

func note(message: String) -> void:
	flash = message
	flash_time = 1.4
	queue_redraw()

func _process(delta: float) -> void:
	if flash_time > 0:
		flash_time = maxf(0.0, flash_time-delta)
		if flash_time == 0.0:
			queue_redraw()

func cancel_pointer() -> void:
	_pointer = NO_POINTER
	pressed = ""
	_dragging = false
	if held >= 0:
		held = -1
		selected.emit(-1)
	queue_redraw()

func _button(p: Vector2) -> String:
	for id in boxes:
		if boxes[id].has_point(p):
			return id
	return ""

func _hit(items: Array[Rect2], p: Vector2) -> int:
	for i in items.size():
		if items[i].has_point(p):
			return i
	return -1

func _down(pointer: int, p: Vector2) -> void:
	if _pointer != NO_POINTER:
		return
	_pointer = pointer
	_cursor = p
	_origin = p
	_dragging = false
	_retap = false
	var slot := _hit(hand_boxes, p)
	if slot >= 0:
		_retap = held == model.hand[slot]
		held = model.hand[slot]
		flash_time = 0
		selected.emit(held)
	elif held < 0:
		pressed = _button(p)
	queue_redraw()

func _move(pointer: int, p: Vector2) -> void:
	if _pointer == pointer and (held >= 0 or pressed.begins_with("pick:")):
		_cursor = p
		_dragging = _dragging or _origin.distance_to(p) >= DRAG_DISTANCE
		queue_redraw()

func _up(pointer: int, p: Vector2, canceled: bool) -> void:
	if pointer != _pointer:
		return
	if canceled:
		cancel_pointer()
		return
	_move(pointer, p)
	_pointer = NO_POINTER
	if model.phase in [Watch.Phase.PREP, Watch.Phase.WON]:
		camp.release(pressed,_button(p),_dragging)
	elif held >= 0:
		var target := _hit(targets, p)
		var from_hand := _hit(hand_boxes, _origin) >= 0
		if target >= 0 and (from_hand or _hit(targets, _origin) == target):
			var card := held
			held = -1
			dropped.emit(card, target / 2, target % 2 == 0)
		elif not from_hand or _dragging or _retap or _hit(hand_boxes, p) < 0:
			cancel_pointer()
	elif pressed != "" and pressed == _button(p):
		command.emit("pause" if pressed == "resume" else pressed)
	pressed = ""
	_dragging = false
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_down(event.index, to_local(event.position))
		else:
			_up(event.index, to_local(event.position), event.canceled)
	elif event is InputEventScreenDrag:
		_move(event.index, to_local(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down(MOUSE, to_local(event.position))
		else:
			_up(MOUSE, to_local(event.position), event.canceled)
	elif event is InputEventMouseMotion:
		_move(MOUSE, to_local(event.position))
	else:
		return
	get_viewport().set_input_as_handled()

func _words(content: String, x: float, y: float, size: int, col: Color=BONE, face: Font=LABEL, canvas: Node2D=self) -> void:
	var extent := face.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
	var at := Vector2(round(x-extent.x*.5),round(y + (face.get_ascent(size)-face.get_descent(size))*.5))
	canvas.draw_string(face,at,content,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func _fit(content: String, x: float, y: float, point: int, limit: float, col: Color=BONE, face: Font=LABEL) -> void:
	var length := face.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x
	if length > limit:
		point = maxi(14,floori(point * limit / length))
	_words(content,x,y,point,col,face)

func _secondary(id: String, label: String, point := 22, enabled := true) -> void:
	var r: Rect2 = boxes[id]
	var center := r.get_center()
	_plate(r,Color("#273e50") if pressed==id else Color("#122438"),Color("#8fb3b9") if enabled else Color("#334863"))
	_fit(label,center.x,center.y,point,r.size.x-12,BONE if enabled else STONE,FACE)

func _gem(x: float,y: float,r: float,c: Color, canvas: Node2D=self) -> void:
	canvas.draw_set_transform(Vector2(x,y),PI/4)
	var d := r / sqrt(2.0)
	canvas.draw_rect(Rect2(-d,-d,2*d,2*d), c)
	canvas.draw_set_transform(Vector2.ZERO)

func _rule(y: float, half: float) -> void:
	for dir in [-1,1]:
		draw_line(Vector2(13*dir,y),Vector2(half*dir,y),Color("#bc9666"),1.5,true)
		_gem(half*dir,y,3,GOLD)
	_gem(0,y,6,GOLD)

func _plate(rect: Rect2, fill: Color, edge: Color, cut := 12.0, canvas: Node2D=self) -> void:
	# The small set of panel styles never changes size. Reuse textures when a
	# counter or health bar changes instead of uploading new polygon meshes.
	var key := [rect.size, fill, edge, cut]
	if not _plates.has(key):
		var w := int(rect.size.x)
		var h := int(rect.size.y)
		var image := Image.create(w,h,false,Image.FORMAT_RGBA8)
		image.fill(edge)
		image.fill_rect(Rect2i(2,2,w-4,h-4),fill)
		for i in int(cut)+2:
			for j in int(cut)+2-i:
				var col := Color.TRANSPARENT if i+j < cut-1 else edge
				for x in [i,w-1-i]:
					image.set_pixel(x,j,col)
					image.set_pixel(x,h-1-j,col)
		_plates[key] = ImageTexture.create_from_image(image)
	canvas.draw_texture_rect(_plates[key],rect,false)

func _primary(id: String, label: String, size: int=30) -> void:
	var rect: Rect2 = boxes[id]
	var center := rect.get_center()
	_plate(rect,Color("#9b5d27"),GOLD,15)
	_plate(rect.grow(-5),Color("#dfac63") if pressed==id else Color("#ffdc93"),Color("#ffe4aa"),11)
	_words(label,center.x,center.y,size,Color("#37261a"),FACE)
	_gem(rect.position.x+25,center.y,5,Color("#aa6e32"))
	_gem(rect.end.x-25,center.y,5,Color("#aa6e32"))

func _sound_button() -> void:
	var rect: Rect2 = boxes.sound
	var p := rect.get_center()
	_plate(rect, Color("#28394e") if pressed=="sound" else Color("#0c1b30e8"), Color("#627786"))
	var c := STONE if muted else BONE
	draw_set_transform(p)
	draw_rect(Rect2(-16,-6,9,12),c)
	for x in 9:
		draw_rect(Rect2(x-9,-6-x,1,12+x*2),c)
	if muted:
		draw_line(Vector2(6,-6),Vector2(17,6),c,3,true)
		draw_line(Vector2(17,-6),Vector2(6,6),c,3,true)
	else:
		for r in [9,16]:
			for j in 8:
				var start := -.86 + j * .215
				draw_line(Vector2.from_angle(start)*r,Vector2.from_angle(start+.215)*r,c,2.6,true)
	draw_set_transform(Vector2.ZERO)

func _intro() -> void:
	_words("雾 谷    ·    无 冕 之 夜",0,39,21,GOLD,FACE)
	var name_text := "长 夜 孤 城"
	var size := 76
	_words(name_text,1,107,size,Color("#0a1123"),FACE)
	_words(name_text,0,103,size,BONE,FACE)
	_rule(167,145)
	if resume_label.is_empty() or confirm_new:
		_secondary("start","双夜试炼",27)
		_primary("journey","五夜远征",34)
		_secondary("seed","换种子  ·  %d"%next_seed,23)
		if confirm_new:
			_secondary("load","保留旧进度",20)
			_words("选择任一模式将替换已保存的进度",0,685,22,RED)
		else:
			_words("远征逐夜解锁合成与邀敌，试炼可直接体验两者",0,688,22,Color("#cee1e4"))
	else:
		_secondary("start","另开新局",27)
		_primary("load","继续守夜",28)
		_words(resume_label,0,688,22,MINT)

func _top() -> void:
	var x := -width * .5 + 50
	_plate(Rect2(x,20,298,68),Color("#0a1729ec"), Color("#746551"))
	draw_texture_rect(FLAME,Rect2(x+12,28,42,51),false)
	_words("城火",x+88,42,21,GOLD)
	_words("%d / 100"%model.fire,x+216,42,21,BONE)
	draw_rect(Rect2(x+65,65,209,8),Color("#413341"))
	draw_rect(Rect2(x+65,65,209*model.fire/100.0,8),Color("#f89c54") if model.fire>35 else RED)
	if model.tick-loss_tick < 18:
		_words("-%d"%loss,x+338,61-(model.tick-loss_tick),25,RED)
	_words("第 %d / %d 夜  ·  第%s波"%[model.night,model.night_limit(),WAVE_NAMES[model.wave-1]],0,37,26,GOLD,FACE)
	var sec := model.tick / Watch.HZ
	_words("%02d:%02d   ·   击退 %d   ·   %d 金"%( [sec/60,sec%60,model.kills,model.gold] ),0,77,21,BONE)
	for id in ["pause","speed"]:
		var rect: Rect2 = boxes[id]
		_plate(rect,Color("#2d465a") if pressed==id else Color("#0c1b30e8"),Color("#627786"))
		var p := rect.get_center()
		if id=="speed":
			_words("%d×"%rate,p.x,p.y,28,GOLD)
		elif not model.paused:
			for dx in [-10,3]:
				draw_rect(Rect2(p+Vector2(dx,-13),Vector2(7,26)),BONE)
		else:
			draw_colored_polygon(PackedVector2Array([p+Vector2(-9,-13),p+Vector2(-9,13),p+Vector2(12,0)]),GOLD)

func _card(id: int, rect: Rect2) -> void:
	var row := mini(model.mana,PRICE_STATES-1) + (PRICE_STATES if held == id else 0)
	var body := model.kind(id)
	var ability := model.trait_of(id)
	if not ability.is_empty():
		var c := rect.get_center()
		_plate(rect.grow(4 if held==id else 0),Color("#2e2746"),BONE if held==id else Color("#c2a0e7"))
		_plate(rect.grow(-5),Color("#231f38"),Color("#725b96"),9)
		_words("驻2",c.x-24,c.y-48,18,MINT if model.mana >= 2 else RED)
		_words("术1",c.x+24,c.y-48,18,MINT if model.mana >= 1 else RED)
		Mark.portrait(self,body,ability,c+Vector2(0,-2),68,model.second_of(id))
		_fit(model.card_name(id),c.x,c.y+45,21,117,Color("#eadaff"),FACE)
		return
	var origin := Vector2(CELL * Vector2i(FACES.find(body),row))
	draw_texture_rect_region(_faces,rect.grow(4),Rect2(origin+Vector2.ONE,rect.grow(4).size))

func _paint_card(brush: Node2D, kind: String, rect: Rect2, mana: int, active: bool) -> void:
	var cx := rect.get_center().x
	var y := rect.position.y
	var accent := Mark.color(kind)
	var fill := Color("#272335") if kind == Cards.TOWER else Color("#10343f") if kind == Cards.GUARD else Color("#402431")
	if active:
		_plate(rect.grow(4),accent,BONE,12,brush)
	_plate(rect,fill,accent if active else accent.darkened(.25),12,brush)
	_plate(rect.grow(-5),fill,accent.darkened(.58),8,brush)
	brush.draw_texture_rect(HALO, Rect2(cx-48,y+16,96,86),false,Color(accent,.6))
	for dir in [-1,1]:
		_gem(cx+dir*45,y+62,3,accent,brush)
		brush.draw_line(Vector2(cx+dir*45,y+40),Vector2(cx+dir*45,y+53),accent.darkened(.4),1.5)
		brush.draw_line(Vector2(cx+dir*45,y+71),Vector2(cx+dir*45,y+84),accent.darkened(.4),1.5)
	match kind:
		Cards.SPIDER, Cards.WOLF, Cards.ARMOR, Cards.HEALER, Cards.RAVEN, Cards.BIND, Cards.HEAL, Cards.CHAIN:
			Mark.portrait(brush,kind,"",Vector2(cx,y+65),70)
		Cards.FROST,Cards.BELL,Cards.MINT,Cards.FURNACE:
			Mark.portrait(brush,kind,"",Vector2(cx,y+65),73)
		Cards.TOWER:
			brush.draw_texture_rect(TOWER,Rect2(cx-23,y+27,46,73),false)
		Cards.GUARD:
			brush.draw_texture_rect(SHIELD,Rect2(cx-28,y+31,56,67),false)
		Cards.PULSE:
			brush.draw_texture_rect(FLAME,Rect2(cx-26,y+29,52,62),false)
			brush.draw_arc(Vector2(cx,y+67),32,.21,PI-.21,24,accent,2,true)
			brush.draw_arc(Vector2(cx,y+67),25,.21,PI-.21,24,GOLD,2,true)
	var tactic_color := MINT if mana >= Cards.TACTIC_COST else RED
	if Cards.is_spell(kind):
		_words("战术 %d" % Cards.TACTIC_COST,cx,y+18,18,tactic_color,LABEL,brush)
	else:
		_words("驻%d" % Cards.DEPLOY_COST,cx-25,y+18,18,MINT if mana >= Cards.DEPLOY_COST else RED,LABEL,brush)
		_words("/",cx,y+18,17,STONE,LABEL,brush)
		_words("术%d" % Cards.TACTIC_COST,cx+25,y+18,18,tactic_color,LABEL,brush)
	_words(Cards.NAMES[kind],cx,y+112,23,accent,FACE,brush)

func _commands() -> void:
	draw_rect(Rect2(-960,516,1920,204),Color("#071424ca"))
	_words("灵力 %d / %d" % [model.mana, Cards.MANA_MAX],-508,541,21,MINT)
	for i in Cards.MANA_MAX:
		_gem(-429+i*18,541,7,MINT if i < model.mana else Color("#33445c"))
	var regen := Cards.MANA_SECONDS - (model.tick / Watch.HZ) % Cards.MANA_SECONDS
	var draw := Cards.DRAW_SECONDS - (model.tick / Watch.HZ) % Cards.DRAW_SECONDS
	_words("已满" if model.mana == Cards.MANA_MAX else "%d 秒回灵"%regen,-220,541,19,MINT)
	_words("满手" if model.hand.size()==Cards.HAND_MAX else "%d 秒抽牌"%draw,-77,541,19,GOLD)
	_words("手 %d/%d    抽 %d    弃 %d    驻 %d    损坏 %d" % [
		model.hand.size(),Cards.HAND_MAX,model.deck.size(),model.discard.size()-model.damaged.size(),
		model.stationed.size(),model.damaged.size()],265,541,20,BONE)
	for i in hand_boxes.size():
		_card(model.hand[i],hand_boxes[i])
	if model.hand.is_empty():
		_words("等待抽牌",0,632,26,STONE,FACE)
	for side in 2:
		var x := -370 if side == 0 else 370
		var foes := model.enemy_count(side)
		var towers := model.count_at(side, Cards.TOWER)
		var guards := model.count_at(side, Cards.GUARD)
		_plate(Rect2(x-153,98,306,40),Color("#081628dd"),Color("#43576c"),9)
		_words("西门" if side==0 else "东门",x-112,117,21,GOLD,FACE)
		_words("塔 %d/2   卫 %d/1"%[towers,guards],x-6,117,19,MINT)
		_words("敌 %d"%foes,x+109,117,20,RED if foes else STONE)

func _aim() -> void:
	var kind: String = model.kind(held)
	_plate(Rect2(-183,103,366,74),Color("#0a192ef4"),Color("#927550"))
	_fit("%s   ·   %s" % [model.card_name(held),"战术暂停" if model.paused else "持牌暂停"],0,123,23,340,GOLD,FACE)
	_words("选择一侧目标，空白处取消",0,155,19,BONE)
	var hover := _hit(targets, _cursor) if _pointer != NO_POINTER else -1
	for i in targets.size():
		var rect := targets[i]
		var p := rect.get_center()
		var deploy := i % 2 == 0
		var issue := model.issue(held,i/2,deploy)
		var ok := issue.is_empty()
		var color := (MINT if deploy else GOLD) if ok else STONE
		var fill := Color("#10323c") if deploy else Color("#392427")
		if not ok:
			fill = Color("#101b2def")
		elif hover == i:
			fill = fill.lightened(.05)
			_plate(rect.grow(4),color,BONE)
		_plate(rect,fill,color)
		var action := "驻城" if deploy else "战术"
		if Cards.is_spell(kind) and deploy:
			action = "仅限战术"
		else:
			action += "   ·   %d 灵" % Cards.cost(deploy)
		_words(action,p.x,p.y-17,23,color,FACE)
		_fit(model.description(held,deploy) if ok else issue,p.x,p.y+17,20,291,BONE if ok else RED)
	var traits := [model.trait_of(held),model.second_of(held)]
	if not str(traits[0]).is_empty():
		var second := not str(traits[1]).is_empty()
		_plate(Rect2(-189,184,378,82 if second else 47),Color("#141b31f5"),Color("#735e9c"))
		for i in (2 if second else 1):
			_fit(Cards.effect(kind,traits[i],Watch.HZ),0,207+i*34,19,359,Color("#e6d6fa"))
	elif not model.issue(held,0,false).is_empty() and not model.issue(held,1,false).is_empty():
		_plate(Rect2(-189,184,378,47),Color("#141b31f5"),Color("#735e9c"))
		_fit("战术  "+model.description(held,false),0,207,19,359,GOLD)
	if _dragging and hover < 0:
		draw_arc(_cursor,26,0,TAU,32,GOLD,3,true)
		_gem(_cursor.x, _cursor.y,6,BONE)

func _pause_panel() -> void:
	if show_book:
		draw_rect(Rect2(-960,0,1920,720),Color("#040d1eeb"))
		camp.book.draw(self,model, true)
		_primary("close_book","返回战场",24)
		return
	draw_rect(Rect2(-960,0,1920,720),Color(0,.03,.08,.24))
	_plate(Rect2(-297,150,594,232),Color("#0a1629f8"),Color("#b39266"),21)
	_words("战术暂停",0,188,38,GOLD,FACE)
	_rule(224,127)
	if flash_time > 0:
		_words(flash,0,254,22,GOLD)
	else:
		_words("可以继续下令，恢复时间后生效",0,254,22,BONE)
	_plate(boxes.restart,Color("#27384c"),Color("#88a7b2"))
	_words("确认重开" if confirm_restart else "重开全局",-131,322,26,RED if confirm_restart else BONE,FACE)
	_primary("resume","继续",27)
	_secondary("home","保存并返回")
	_secondary("book","查看遗物" if model.is_campaign else camp.book.TRIAL_TITLE)

func _finish() -> void:
	var won := model.phase == Watch.Phase.WON
	var accent := GOLD if won else RED
	draw_rect(Rect2(-960,0,1920,720),Color(.01,.04,.09,.52))
	_plate(Rect2(-326,115,652,431), Color("#0a182bf7"),accent,22)
	_words("第 %d 夜    ·    雾 谷"%model.night,0,164,21,accent,FACE)
	_words("长夜已尽" if won else "城火熄灭",0,226,57,accent,FACE)
	_rule(283,175)
	_fit("骨王蓄力时，用同侧震荡、缚影或临时援军打断" if model.is_campaign and model.is_final() else "两门都要设防，敌军聚集时用齐射或震荡",0,326,23,590,BONE)
	_words("守住 %d 秒     击退 %d     城火 %d / 100"%[model.tick / Watch.HZ,model.kills,model.fire],0,386,22,MINT)
	_primary("restart","同种子重开",26)
	_secondary("home","返回首页")

func _draw() -> void:
	if not model:
		return
	if model.phase in [Watch.Phase.PREP, Watch.Phase.WON]:
		camp.draw()
		if flash_time > 0:
			_plate(Rect2(-194,23,388,61),DARK,GOLD)
			_fit(flash,0,52,22,365,GOLD)
		return
	for data in vitals:
		var p: Vector2 = data[0]
		if data[1] < 0:
			_gem(p.x,p.y,10,DARK)
			_gem(p.x,p.y,7,GOLD)
			_gem(p.x,p.y,3,RED)
			continue
		draw_rect(Rect2(p-Vector2(24,4),Vector2(48,8)),DARK)
		draw_rect(Rect2(p-Vector2(22,2),Vector2(44*float(data[1]),4)),MINT if data[2] else RED)
	match model.phase:
		Watch.Phase.READY:
			_intro()
			if flash_time > 0:
				_plate(Rect2(-225,501,450,48),DARK,GOLD)
				_fit(flash,0,525,21,425,GOLD)
		Watch.Phase.PLAY:
			if show_book:
				_pause_panel()
				return
			_top()
			_commands()
			if held >= 0:
				_aim()
			elif model.paused:
				_pause_panel()
			elif flash_time > 0:
				_plate(Rect2(-152,108,304,48),Color("#0d1b2ef2"),Color("#907954"))
				_words(flash,0,132,22,GOLD)
			if not model.paused or held>=0:
				_boss_warning()
		_:
			_finish()
	_sound_button()

func _boss_warning() -> void:
	var boss := model.boss_status()
	if boss.is_empty():
		return
	var gate := "西门" if boss.side == 0 else "东门"
	var y := 282 if held >= 0 else 165
	if not boss.alive and int(boss.time) - model.tick/Watch.HZ > 12:
		return
	if not boss.alive:
		_plate(Rect2(-185, y,370,47),DARK,RED)
		_words("%s  ·  骨王将在 %d 秒后入场"%[gate,maxi(0,boss.time-model.tick/Watch.HZ)],0,y+23,21,RED)
		return
	var dim := 384 if held>=0 else 510
	var color := RED if boss.casting else GOLD
	_plate(Rect2(-dim/2, y,dim,102 if boss.casting else 64),Color("#1f1524f9"),color)
	var phase := "狂怒" if boss.stage == 2 else "降临"
	var alert := "蓄力 %d 秒"%boss.left if boss.casting else phase
	_fit("%s · %s   %d/%d   %s"%[gate,boss.name,boss.hp,boss.max_hp,alert],0,y+22,22,dim-16,color,FACE)
	draw_rect(Rect2(-dim/2+18,y+43,dim-36,8),Color("#492338"))
	draw_rect(Rect2(-dim/2+18,y+43,(dim-36)*float(boss.hp)/boss.max_hp,8),Color("#fb6b61"))
	if boss.casting:
		_fit("同门打断  "+str(boss.counter),0,y+76,20,dim-15,BONE)
