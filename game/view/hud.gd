extends Node2D
## Canvas space is centred on x=0. The same bounds are used for painting and hit-testing.
signal command(id: String)
signal selected(id: int)
signal dropped(id: int, lane: int, deploy: bool)
signal fuse_requested(base: int, material: int)
const Workshop = preload("res://view/workshop.gd")
const Camp = preload("res://view/camp.gd")
var forge := Workshop.new()
var camp := Camp.new()
const Codex = preload("res://view/codex.gd")
var codex := Codex.new()
var new_medals: Array[String] = []
var resume_label := ""
var expedition := preload("res://view/expedition.gd").new()
var settings_panel := preload("res://view/settings_panel.gd").new()
var confirm_restart := false
var defeat_reason := ""
var show_book := false
const Cards = preload("res://data/cards.gd")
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

const CardFace = preload("res://view/card_face.gd")
const CARD_SIZE := CardFace.SIZE
const CARD_TOP := 539.0
const LIFT := 14.0
const PITCH := 140.0
var card_face := CardFace.new()

func _ready() -> void:
	add_child(camp.indicators)
	camp.indicators.draw.connect(camp.draw_indicators)
	# The smallest workshop cells use the same atlas as the full-size hand.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func configure(span: float, state: Watch) -> void:
	width = span
	model = state
	_layout()
	queue_redraw()

func refresh(state: Watch, speed: int, silent: bool) -> void:
	model = state
	rate = speed
	muted = silent
	var next := [model.phase,model.paused,held,rate,muted,model.fire,model.wave,model.kills,resume_label,
		model.tick / Watch.HZ, model.hand.duplicate(),model.mana,model.deck.size(),model.discard.size(),
		model.damaged.size(),model.stationed.size(),model.cursor,model.units.size(),
		mini(model.tick-loss_tick,18),model.tick/3 if not vitals.is_empty() else 0,show_book,confirm_restart,model.gold]
	if next == _shown:
		return
	_shown = next
	_layout()
	queue_redraw()

func _layout() -> void:
	camp.indicators.visible = model.phase == Watch.Phase.PREP
	camp.indicators.queue_redraw()
	boxes.clear()
	hand_boxes.clear()
	targets.clear()
	if settings_panel.opened:
		settings_panel.layout(self)
		return
	if codex.visible:
		codex.layout(self)
		return
	var right := width * .5 - 50
	if model.phase in [Watch.Phase.PREP, Watch.Phase.WON]:
		camp.layout()
		return
	if model.phase == Watch.Phase.READY:
		expedition.layout(self)
		return
	boxes.sound = Rect2(right - 68,20,68,68)
	if model.phase == Watch.Phase.PLAY:
		if show_book:
			boxes.close_book = Rect2(-131,608,262,72)
			return
		boxes.pause = Rect2(right - 148,20,68,68)
		boxes.speed = Rect2(right - 240,20,78,68)
		for i in model.hand.size():
			var x := (i - (model.hand.size() - 1) * .5) * PITCH
			var lift := LIFT if held==model.hand[i] else 0.0
			# Also accept a release at the card's original bottom edge after it lifts.
			hand_boxes.append(Rect2(x-CARD_SIZE.x*.5,CARD_TOP-lift,CARD_SIZE.x,CARD_SIZE.y+lift))
		if held >= 0:
			for side in 2:
				for row in 2:
					targets.append(Rect2((-370 if side == 0 else 370)-153,147 + 100*row,306,86))
		elif model.paused:
			boxes.restart = Rect2(-245,287,228,70)
			boxes.resume = Rect2(17,287,228,70)
			boxes.home = Rect2(-295,407,201,61)
			boxes.settings = Rect2(-80,407,160,61)
			boxes.book = Rect2(94,407,201,61)
	else:
		boxes.restart = Rect2(-305,556,337,76)
		boxes.home = Rect2(58,556,247,76)

func reset_feedback() -> void:
	defeat_reason = ""
	flash_time = 0
	vitals.clear()
	loss_tick = -100
	expedition.preparing = false
	expedition.confirming = false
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
	if model and model.phase==Watch.Phase.PREP:
		camp.animate(delta)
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
	if model.phase==Watch.Phase.PREP and forge.playing():
		# No owner for this release. A new press can be handled in the same frame.
		forge.skip()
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
	card_face.draw_card(self,Rect2(rect.position,CARD_SIZE),model.kind(id),model.trait_of(id),
		model.second_of(id),model.mana,held==id,id in model.damaged)

func _commands() -> void:
	draw_rect(Rect2(-960,492,1920,228),Color("#0b1321ed"))
	draw_rect(Rect2(-960,492,1920,2),Color("#aa8a62"))
	_words("灵力  %d / %d" % [model.mana, Cards.MANA_MAX],-169,509,19,MINT)
	for i in Cards.MANA_MAX:
		_gem(-90+i*26,509,9,MINT if i < model.mana else Color("#465977"))
	var regen := Cards.MANA_SECONDS - (model.tick / Watch.HZ) % Cards.MANA_SECONDS
	var draw := Cards.DRAW_SECONDS - (model.tick / Watch.HZ) % Cards.DRAW_SECONDS
	_words("已满" if model.mana == Cards.MANA_MAX else "%d 秒回灵"%regen,154,509,18,MINT)
	_words("满手" if model.hand.size()==Cards.HAND_MAX else "%d 秒抽牌"%draw,262,509,18,GOLD)
	_words("手 %d/%d    抽 %d    弃 %d" % [model.hand.size(),Cards.HAND_MAX,model.deck.size(),
		model.discard.size()-model.damaged.size()],-461,509,19,BONE)
	_words("驻城 %d    损坏 %d" % [model.stationed.size(),model.damaged.size()],464,509,19,BONE)
	for i in hand_boxes.size():
		if model.hand[i]!=held:
			_card(model.hand[i],hand_boxes[i])
	if held>=0 and held in model.hand:
		_card(held,hand_boxes[model.hand.find(held)])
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
	_fit("%s   ·   %s" % [model.card_name(held),"战术暂停" if model.paused else "持牌暂停" if model.holding else "实时选牌"],0,123,23,340,GOLD,FACE)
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
	_secondary("settings","设置")
	_secondary("book","查看遗物" if model.is_campaign else camp.book.TRIAL_TITLE)

static func cause_of_defeat(events: Array, fire_before: int) -> String:
	# There can be several breaches in one tick, including a shielded one.
	for e in events:
		if e.type not in ["boss_hit","breach"] or e.loss<=0:
			continue
		fire_before -= e.loss
		if fire_before>0:
			continue
		var gate: String = Camp.SIDES[e.side if e.type=="boss_hit" else e.unit.lane]
		if e.type=="boss_hit":
			return "无冕骨王在%s蓄力，震灭城火"%gate
		if e.unit.boss:
			return "无冕骨王冲破%s，城火燃尽"%gate
		return "%s失守，城火燃尽"%gate
	return "城火燃尽"

func _defeat_lineup() -> void:
	var builds: Array[int] = []
	for id in model.cards:
		if not model.trait_of(id).is_empty():
			builds.append(id)
	var count := model.relics.size()+builds.size()
	if count==0:
		_words("尚未获得遗物或合成造物",0,447,23,STONE)
		return
	var pitch := minf(142,880.0/count)
	for i in count:
		var x := (i-(count-1)*.5)*pitch
		var w := minf(79,pitch-6)
		var rect := Rect2(x-w*.5,430-w*.65,w,w*1.3)
		if i < model.relics.size():
			var key := model.relics[i]
			card_face.draw_item(self,rect,camp.book.RUNE[key])
			_fit(model.relic_info(key).name,x,509,19,pitch-4,GOLD)
		else:
			var id := builds[i-model.relics.size()]
			card_face.draw_card(self,rect,model.kind(id),model.trait_of(id),model.second_of(id),-1,false,id in model.damaged)
			_fit(model.card_name(id),x,509,19,pitch-4,MINT)

func _defeat() -> void:
	var kills := model.kills
	var breaches := model.breaches
	for row in model.history():
		kills += row.kills
		breaches += row.breaches
	draw_rect(Rect2(-960,0,1920,720),Color("#020710ca"))
	_plate(Rect2(-497,44,994,627),Color("#091425f8"),Color("#965950"),30)
	_plate(Rect2(-489,52,978,611),Color("#0b1524"),Color("#432e35"),26)
	draw_texture_rect(Camp.Mark.HALO,Rect2(-234,55,468,207),false,Color("#e160453a"))
	_words("第 %d 夜   ·   第 %d 波     /     种子 %d"%[model.night,model.wave,model.run_seed],0,94,21,GOLD,FACE)
	_words("城火熄灭",0,156,54,RED,FACE)
	_words(defeat_reason,0,218,26,BONE)
	_rule(254,390)
	_words("本局击退   %d"%kills,-177,294,26,MINT,FACE)
	_words("突破   %d"%breaches,177,294,26,RED,FACE)
	_gem(0,294,4,STONE)
	_words("遗 物   ·   核 心 造 物",0,347,20,STONE,FACE)
	_defeat_lineup()
	_primary("restart","同种子重试本局",26)
	_secondary("home","返回首页",25)
	codex.medal_strip(self,new_medals)

func _draw() -> void:
	if not model:
		return
	if codex.visible:
		codex.draw(self)
		return
	if settings_panel.opened or model.phase == Watch.Phase.READY:
		if settings_panel.opened:
			settings_panel.draw(self)
		else:
			expedition.draw(self)
			if boxes.has("sound"):
				_sound_button()
		if flash_time > 0:
			var x := 0.0 if settings_panel.opened or expedition.preparing else 100.0
			_plate(Rect2(x-225,650,450,48),DARK,GOLD)
			_fit(flash,x,674,21,425,GOLD)
		return
	if model.phase in [Watch.Phase.PREP, Watch.Phase.WON]:
		camp.draw()
		if model.phase==Watch.Phase.WON and model.is_final():
			codex.medal_strip(self,new_medals)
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
			_defeat()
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
