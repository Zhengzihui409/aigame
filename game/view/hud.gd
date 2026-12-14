extends Node2D
## Canvas space is centred on x=0. The same bounds are used for painting and hit-testing.
signal command(id: String)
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

func configure(span: float, state: Watch) -> void:
	width = span
	model = state
	_layout()
	queue_redraw()

func refresh(state: Watch, speed: int, silent: bool) -> void:
	model = state
	rate = speed
	muted = silent
	var next := [model.phase,model.paused,rate,muted,model.fire,model.wave,model.kills,model.tick / 20,
		model.guard_count(0),model.guard_count(1),model.stock,model.charging/20,model.burst_left/5,
		model.cursor,model.units.size(),mini(model.tick-loss_tick,18),model.tick/3 if not vitals.is_empty() else 0]
	if next == _shown:
		return
	_shown = next
	_layout()
	queue_redraw()

func _layout() -> void:
	boxes.clear()
	var right := width * .5 - 50
	boxes.sound = Rect2(right - 68,20,68,68)
	if model.phase == Watch.Phase.READY:
		boxes.start = Rect2(-165,568,330,82)
	elif model.phase == Watch.Phase.PLAY:
		boxes.pause = Rect2(right - 148,20,68,68)
		boxes.speed = Rect2(right - 240,20,78,68)
		var spread := minf(439, width*.29)
		boxes.west = Rect2(-spread-145,568,290,96)
		boxes.east = Rect2(spread-145,568,290,96)
		boxes.burst = Rect2(-139,568,278,96)
		if model.paused:
			boxes.restart = Rect2(-245,287,228,70)
			boxes.resume = Rect2(17,287,228,70)
	else:
		boxes.restart = Rect2(-154,436,308,78)

func reset_feedback() -> void:
	flash_time = 0
	vitals.clear()
	loss_tick = -100
	pressed = ""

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

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := to_local(event.position)
		var hit := ""
		for id in boxes:
			if boxes[id].has_point(p):
				hit = id
				break
		if event.pressed:
			pressed = hit
		else:
			var action := pressed
			pressed = ""
			if action == hit and hit != "" and not event.canceled:
				command.emit("pause" if hit == "resume" else hit)
		queue_redraw()
		if hit != "":
			get_viewport().set_input_as_handled()

func _words(content: String, x: float, y: float, size: int, col: Color=BONE, face: Font=LABEL) -> void:
	var extent := face.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
	var at := Vector2(round(x-extent.x*.5),round(y + (face.get_ascent(size)-face.get_descent(size))*.5))
	draw_string(face,at,content,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func _gem(x: float,y: float,r: float,c: Color) -> void:
	draw_set_transform(Vector2(x,y),PI/4)
	var d := r / sqrt(2.0)
	draw_rect(Rect2(-d,-d,2*d,2*d), c)
	draw_set_transform(Vector2.ZERO)

func _rule(y: float, half: float) -> void:
	for dir in [-1,1]:
		draw_line(Vector2(13*dir,y),Vector2(half*dir,y),Color("#bc9666"),1.5,true)
		_gem(half*dir,y,3,GOLD)
	_gem(0,y,6,GOLD)

func _plate(rect: Rect2, fill: Color, edge: Color, cut := 12.0) -> void:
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
	draw_texture_rect(_plates[key],rect,false)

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
	_words("第 一 夜    ·    雾 谷",0,39,21,GOLD,FACE)
	var name_text := "长 夜 孤 城"
	var size := 76
	_words(name_text,1,107,size,Color("#0a1123"),FACE)
	_words(name_text,0,103,size,BONE,FACE)
	_rule(167,145)
	_primary("start","开始守夜",33)
	_words("召唤守卫抵挡两侧敌军，守住城火三波即胜",0,688,22,Color("#cee1e4"))

func _top() -> void:
	var x := -width * .5 + 50
	_plate(Rect2(x,20,298,68),Color("#0a1729ec"), Color("#746551"))
	draw_texture_rect(FLAME,Rect2(x+12,28,42,51),false)
	_words("城火",x+88,42,21,GOLD)
	_words("%d / 100"%model.fire,x+216,42,21,BONE)
	draw_rect(Rect2(x+65,65,209,8),Color("#413341"))
	draw_rect(Rect2(x+65,65,209*model.fire/100.0,8),Color("#f89c54") if model.fire>35 else RED)
	if model.tick-loss_tick < 18:
		_words("-%d"%loss,x+141,118-(model.tick-loss_tick),25,RED)
	_words("第%s波  ·  共三波"%WAVE_NAMES[model.wave-1],0,37,28,GOLD,FACE)
	var sec := model.tick / Watch.HZ
	_words("%02d:%02d    ·    击退 %d"%( [sec/60,sec%60,model.kills] ),0,77,21,BONE)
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

func _commands() -> void:
	for lane in 2:
		var id := "west" if lane == 0 else "east"
		var rect: Rect2 = boxes[id]
		var center := rect.get_center()
		var n := model.guard_count(lane)
		var can := n < Watch.GUARD_LIMIT and model.stock>0
		var col := MINT if can else STONE
		_plate(rect,Color("#24535b") if pressed==id else Color("#102e3c") if can else Color("#111e31"),col if can else Color("#465569"))
		draw_texture_rect(SHIELD, Rect2(rect.position + Vector2(21,15), Vector2(57,67)),false,Color.WHITE if can else STONE)
		_words(("西门" if lane==0 else "东门")+"增援",center.x+29,597,28,col,FACE)
		_words("驻守 %d / 2"%n,center.x+29,637,20,BONE)
	var burst: Rect2 = boxes.burst
	var ready := model.burst_left == 0
	_plate(burst,Color("#754632") if pressed=="burst" else Color("#3a2927") if ready else Color("#171e2e"),GOLD if ready else STONE)
	draw_texture_rect(FLAME,Rect2(-123,582,59,69),false,Color.WHITE if ready else Color("#787884"))
	_words("城火震荡",27,597,28,GOLD if ready else STONE,FACE)
	var cd := ceili(model.burst_left * Watch.STEP)
	_words("击退两侧敌人" if ready else "冷却 %d 秒"%cd,27,637,20,BONE)
	if not ready:
		draw_rect(Rect2(-121,655,242*(1.0-float(model.burst_left)/Watch.BURST_TICKS),3),GOLD)
	var stock_text := "待命守卫   %d / %d"%[model.stock,Watch.MAX_STOCK]
	if model.stock < Watch.MAX_STOCK:
		stock_text += "    ·    %d 秒后补充"%ceili((Watch.CHARGE_TICKS-model.charging)*Watch.STEP)
	_words(stock_text,0,696,21,Color("#c4e2df"))
	for side in 2:
		var count := 0
		for u in model.units:
			if u.kind != "guard" and u.lane == side:
				count+=1
		var x: float = boxes["west" if side == 0 else "east"].get_center().x
		if count>0:
			var urgent := model.guard_count(side) == 0
			_words("敌军 %d   ·   无人驻守"%count if urgent else "敌军 %d"%count,x,540,20,RED if urgent else BONE)
		else:
			_words("暂时安全",x,540,19,STONE)

func _pause_panel() -> void:
	draw_rect(Rect2(-960,0,1920,720),Color(0,.03,.08,.24))
	_plate(Rect2(-297,112,594,278),Color("#0a1629f8"),Color("#b39266"),21)
	_words("战术暂停",0,166,41,GOLD,FACE)
	_rule(210,127)
	_words("可以继续下令，恢复时间后生效",0,248,22,BONE)
	_plate(boxes.restart,Color("#27384c"),Color("#88a7b2"))
	_words("重新守夜",-131,322,26,BONE,FACE)
	_primary("resume","继续",27)

func _finish() -> void:
	var won := model.phase == Watch.Phase.WON
	var accent := GOLD if won else RED
	draw_rect(Rect2(-960,0,1920,720),Color(.01,.04,.09,.52))
	_plate(Rect2(-326,115,652,431), Color("#0a182bf7"),accent,22)
	_words("第 一 夜    ·    雾 谷",0,164,21,accent,FACE)
	_words("长夜已尽" if won else "城火熄灭",0,226,57,accent,FACE)
	_rule(283,175)
	_words("三波敌军已退，孤城迎来了黎明" if won else "及时增援空缺的城门，敌人聚集时释放震荡",0,326,23,BONE)
	_words("守住 %d 秒     击退 %d     城火 %d / 100"%[model.tick / Watch.HZ,model.kills,model.fire],0,386,22,MINT)
	_primary("restart","再守一夜" if won else "重新挑战")

func _draw() -> void:
	if not model:
		return
	for data in vitals:
		var p: Vector2 = data[0]
		draw_rect(Rect2(p-Vector2(24,4),Vector2(48,8)),DARK)
		draw_rect(Rect2(p-Vector2(22,2),Vector2(44*float(data[1]),4)),MINT if data[2] else RED)
	match model.phase:
		Watch.Phase.READY:
			_intro()
		Watch.Phase.PLAY:
			_top()
			_commands()
			if model.paused:
				_pause_panel()
			if flash_time>0:
				var y := 536.0 if model.paused else 132.0
				_plate(Rect2(-152,y-24,304,48),Color("#0d1b2ef2"),Color("#907954"))
				_words(flash,0,y,22,GOLD)
		_:
			_finish()
	_sound_button()
