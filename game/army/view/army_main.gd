extends Node2D
const C = preload("res://army/data/config.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Store = preload("res://army/sim/army_store.gd")
const PrepUI = preload("res://army/view/army_prep_ui.gd")
const Hud = preload("res://army/view/army_hud.gd")
const Sound = preload("res://army/view/army_sound.gd")
const STAGE_PATH := "res://army/view/army_stage.gd"
const RECYCLE_SECONDS := 1.8
const SANS = preload("res://art/type/watch-sans.otf")
const SERIF = preload("res://art/type/watch-serif.otf")
const CARDS = preload("res://art/cards/soul_cards.png")
const VALLEY = preload("res://art/valley.svg")
const HALO = preload("res://art/halo.svg")
const ICONS := {
	"skeleton": preload("res://art/units/guard.svg"), "spider": preload("res://art/units/spider.svg"),
	"bone_guard": preload("res://art/units/bone.svg"), "wolf": preload("res://art/units/hound.svg"),
	"armored": preload("res://art/units/iron.svg"), "archer": preload("res://art/units/raven.svg"),
	"bone_thrall": preload("res://art/units/bone.svg"), "web_silk": preload("res://art/units/silk.svg"),
	"bone_marrow": preload("res://art/units/bone.svg"), "tower": preload("res://art/units/watchtower.svg"),
	"gold": preload("res://art/units/mint.svg"), "soul": preload("res://art/ember.svg"),
	"flag": preload("res://art/units/mantle.svg"), "shield": preload("res://art/units/aegis.svg"),
}
const INK := Color("071323")
const PANEL := Color("10243bf7")
const EDGE := Color("507085")
const CREAM := Color("fff1d4")
const MUTED := Color("abbfd1")
const ICE := Color("8ce5fa")
const GOLD := Color("f5ca82")
const RED := Color("ff9386")
const LANES := ["上路", "下路"]
enum { PREP, BATTLE, RESULT }
var phase := PREP
var prep := Forge.initial_state()
var battle: Battle
var view := {}
var workshop := PrepUI.new()
var hud := Hud.new()
var sound := Sound.new()
var stage
var bound_battle: Battle
var width := 1280.0
var slot := "run"
var accumulator := 0.0
var speed := 1
var regions := {}
var pointer := Vector2(-100, -100)
var finger := -1
var origin := Vector2.ZERO
var pressed := ""
var message := ""
var message_time := 0.0
var last_back_ms := -1000
var recycle_time := 0.0


func _ready() -> void:
	add_child(sound)
	if ResourceLoader.exists(STAGE_PATH):
		stage = load(STAGE_PATH).new()
		add_child(stage)
		stage.show_behind_parent = true
	get_viewport().size_changed.connect(_resize)
	_resize()
	var saved := Store.load_run(slot)
	if saved.ok:
		var data: Dictionary = saved.snapshot
		battle = Battle.new()
		battle.restore(data)
		prep = data.get("lineup", prep)
		sound.muted = data.get("muted", false)
		if data.get("screen", BATTLE) != PREP:
			phase = RESULT if battle.battle_summary().result != "" else BATTLE
			hud.menu = phase == BATTLE
		if saved.recovered:
			tell("已恢复上次有效存档")
	elif saved.reason != "missing":
		tell("存档无法读取，已保留原档")
	refresh()


func _resize() -> void:
	width = get_viewport_rect().size.x
	if stage:
		stage.set_viewport_size(get_viewport_rect().size)
	regions.clear()
	queue_redraw()


func save_run(target := "") -> bool:
	var data := Battle.new(prep).snapshot() if phase == PREP else battle.snapshot()
	data.lineup = prep.duplicate(true)
	data.screen = phase
	data.muted = sound.muted
	if Store.save(data, slot if target == "" else target):
		return true
	tell("未能保存进度")
	return false


func transition(next: int, reset := false) -> void:
	if reset:
		prep = Forge.initial_state()
	phase = next
	recycle_time = 0.0
	accumulator = 0
	speed = 1
	workshop = PrepUI.new()
	hud = Hud.new()
	message_time = 0
	if phase == BATTLE:
		battle = Battle.new(prep)
		sound.play("start")
	elif phase == RESULT:
		if stage and battle.battle_summary().result != Battle.DEFEAT:
			recycle_time = RECYCLE_SECONDS
		sound.play("lose" if battle.battle_summary().result == Battle.DEFEAT else "win")
	refresh()
	save_run()


func refresh(sync_stage := true) -> void:
	if stage:
		stage.visible = phase == BATTLE or recycle_time > 0
	if phase != PREP:
		view = battle.ui_state()
		if stage:
			if battle != bound_battle:
				bound_battle = battle
				stage.bind(battle)
			if sync_stage:
				stage.tick_visual(0.0, battle.paused)
			stage.set_overlay(hud.overlay(self))
	queue_redraw()


func interrupt() -> void:
	finger = -1
	pressed = ""
	if phase == BATTLE:
		battle.paused = true
		hud.menu = true
		hud.cancel()
		regions.clear()
		refresh()
	save_run()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			interrupt()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# A single Android gesture can deliver more than one notification.
			var now := Time.get_ticks_msec()
			if now - last_back_ms >= 300:
				last_back_ms = now
				back()


func back() -> void:
	if phase == BATTLE:
		if hud.menu:
			hud.menu = false
		elif hud.mode != "" or hud.lane >= 0:
			hud.cancel()
			hud.lane = -1
		else:
			interrupt()
	elif recycle_time > 0:
		recycle_time = 0.0
	elif phase == RESULT:
		transition(PREP)
	elif not workshop.back():
		save_run()
		get_tree().quit()
	regions.clear()
	refresh()


func _process(delta: float) -> void:
	if recycle_time > 0:
		stage.tick_visual(delta, false)
		recycle_time = maxf(0, recycle_time - delta)
		if recycle_time == 0:
			regions.clear()
			refresh()
		return
	if message_time > 0:
		message_time -= delta
		if message_time <= 0:
			queue_redraw()
	if phase != BATTLE or battle.paused:
		return
	accumulator += delta * speed
	var events := []
	var stepped := false
	while accumulator >= C.STEP:
		accumulator -= C.STEP
		stepped = true
		var batch := battle.step()
		if stage:
			stage.consume_events(batch)
		events.append_array(batch)
		for event in batch:
			if event.type == "summon_cancel":
				tell("%s · 已退回 %d 灵" % [event.reason, event.cost])
			if event.type == "wave_end":
				regions.clear()
				transition(RESULT)
				return
	if stepped:
		sound.consume(events)
		refresh(false)
	if stage:
		stage.tick_visual(delta * speed, battle.paused)


func pick(pos: Vector2) -> int:
	if stage:
		return stage.pick_lane(pos)
	for i in 2:
		if absf(pos.y - C.LANE_Y[i]) < 68:
			return i
	return -1


func world_x(pos: Vector2) -> float:
	if stage:
		return stage.screen_to_world(pos).x
	return (pos.x - 112) * C.MAP_WIDTH / (width - 160)


func hit(pos: Vector2) -> String:
	for key in regions:
		if regions[key].has_point(pos):
			return key
	return "ground"


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.is_pressed() and not e.echo and e.keycode == KEY_ESCAPE:
		# Android already delivers its Back key via WM_GO_BACK_REQUEST.
		if not OS.has_feature("android"):
			back()
		return
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		if e is InputEventScreenDrag and e.index != finger:
			return
		pointer = e.position
		if phase == BATTLE and hud.mode != "" and stage:
			stage.set_overlay(hud.overlay(self))
		queue_redraw()
		return
	if e is InputEventMouseButton:
		if e.button_index != MOUSE_BUTTON_LEFT:
			return
	elif not e is InputEventScreenTouch:
		return
	var id: int = e.index if e is InputEventScreenTouch else -2
	if e.pressed and finger == -1:
		finger = id
		origin = e.position
		pointer = origin
		pressed = hit(origin)
		if stage and phase == BATTLE and hud.mode != "":
			stage.set_overlay(hud.overlay(self))
		queue_redraw()
	elif not e.pressed and finger == id:
		finger = -1
		pointer = e.position
		var action := hit(pointer)
		if not e.canceled and action == pressed and origin.distance_to(pointer) < 22:
			activate(action, pointer)
		pressed = ""
		queue_redraw()


func activate(action: String, pos: Vector2) -> void:
	if regions.is_empty():
		return
	if action != "ground":
		sound.play("click")
	match action:
		"start", "again": transition(BATTLE)
		"skip": recycle_time = 0.0
		"restart":
			if save_run(slot + "_previous"):
				transition(BATTLE)
		"prep": transition(PREP)
		"reset": transition(PREP, true)
		_:
			if phase == PREP:
				if workshop.act(self, action):
					save_run()
			elif phase == BATTLE:
				hud.act(self, action, pos)
				if battle.paused or action == "mute":
					save_run()
	regions.clear()
	refresh()


func tell(s: String) -> void:
	message = s
	message_time = 2.1
	queue_redraw()


func _draw() -> void:
	regions.clear()
	if recycle_time > 0:
		panel(Rect2(width / 2 - 230, 614, 460, 78), PANEL, GOLD, true)
		label("灵魂回收 · 入账 %d 灵" % view.summary.recycle.received, width / 2 - 75, 653, 22, ICE, true)
		button("skip", Rect2(width / 2 + 70, 630, 135, 46), "查看复盘")
		return
	if phase != BATTLE or not stage:
		draw_texture_rect(VALLEY, Rect2(0, 0, width, 720), false)
		draw_rect(Rect2(0, 0, width, 720), Color("061327a6"))
	match phase:
		PREP: workshop.draw(self)
		BATTLE:
			if not stage:
				_debug_field()
			hud.draw(self)
		RESULT: hud.result(self)
	if message_time > 0 and not (phase == BATTLE and hud.mode == "summon" and pick(pointer) >= 0):
		var y := 546 if phase == BATTLE and not hud.menu else 95
		panel(Rect2(width / 2 - 218, y, 436, 44), INK, GOLD)
		label(message, width / 2, y + 22, 18, GOLD)


func label(s: String, x: float, y: float, size := 18, color := CREAM, title := false, left := false) -> void:
	var font: Font = SERIF if title else SANS
	var offset := 0.0 if left else font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	var baseline := (font.get_ascent(size) - font.get_descent(size)) * 0.5
	draw_string(font, Vector2(roundf(x - offset), roundf(y + baseline)), s,
			HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func panel(r: Rect2, fill := PANEL, border := EDGE, stitched := false) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(9 if stitched else 6)
	if stitched:
		box.shadow_size = 9
		box.shadow_color = Color("030916a0")
	draw_style_box(box, r)
	if stitched:
		var inner := r.grow(-6)
		for a in [inner.position, inner.end]:
			for b in [Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y)]:
				draw_dashed_line(a, b, Color(border, 0.57), 1.0, 5)
		for x in [inner.position.x, inner.end.x]:
			for y in [inner.position.y, inner.end.y]:
				diamond(Vector2(x, y), 4, GOLD)


func diamond(p: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * radius, p + Vector2.RIGHT * radius,
		p + Vector2.DOWN * radius, p + Vector2.LEFT * radius]), color)


func button(key: String, r: Rect2, s: String, style := "", size := 18) -> void:
	var bg := Color("192f46")
	var border := EDGE
	var fg := CREAM
	match style:
		"gold":
			bg = Color("e9b96e")
			border = CREAM
			fg = Color("2b1a15")
		"ice":
			bg = Color("17445c")
			border = ICE
			fg = ICE
		"off":
			bg = INK
			fg = Color("728497")
	if style != "off":
		regions[key] = r
		if r.has_point(pointer):
			bg = bg.lightened(0.11)
			border = CREAM
		if pressed == key:
			bg = bg.darkened(0.22)
	panel(r, bg, border)
	if style == "gold":
		draw_rect(r.grow(-4), Color("865129"), false, 1)
		for x in [r.position.x + 12, r.end.x - 12]:
			diamond(Vector2(x, r.get_center().y), 4, fg)
	label(s, r.get_center().x, r.get_center().y, size, fg, style == "gold")


func icon(key: String, p: Vector2, span: float) -> void:
	draw_texture_rect(ICONS.get(key, ICONS.soul), Rect2(p - Vector2.ONE * span / 2, Vector2.ONE * span), false)


func glow(p: Vector2, span: float, color: Color) -> void:
	draw_texture_rect(HALO, Rect2(p - Vector2.ONE * span / 2, Vector2.ONE * span), false, color)


func sprite(index: int, r: Rect2) -> void:
	var src := Vector2(index % 8, floori(index / 8.0)) * Vector2(210, 270) + Vector2(6, 6)
	draw_texture_rect_region(CARDS, r, Rect2(src, Vector2(198, 258)))


func face(card: Dictionary, x: float, y: float, w: float) -> void:
	var r := Rect2(x - w / 2, y - w * 0.65, w, w * 1.3)
	var fused: bool = card.organs.size() > 1
	var index := 1 if card.kind == "skeleton" else 3
	glow(r.get_center(), w * 2, Color(ICE, 0.25 if fused else 0.12))
	sprite(index + (15 if fused else 0), r)
	if fused:
		if card.kind == "skeleton":
			sprite(45, r)
		sprite(47, r)
		icon(card.organs[1], Vector2(x + w * 0.31, y - w * 0.38), w * 0.36)
	icon(card.kind, Vector2(x, y + w * 0.43), w * 0.34)


func _debug_field() -> void:
	var scale_x := (width - 160) / C.MAP_WIDTH
	var bridge := 112 + 500 * scale_x
	panel(Rect2(bridge - 44, 245, 88, 210), Color("293953"), EDGE, true)
	for i in 2:
		var y: float = C.LANE_Y[i]
		var line: Dictionary = view.lanes[i]
		panel(Rect2(112, y - 66, width - 160, 132), Color("122537cb"), EDGE, true)
		if hud.mode == "summon" or (hud.mode == "flag" and hud.lane == i):
			var valid := Rect2(112 + C.DROP_MIN * scale_x, y - 56, (line.control_x - C.DROP_MIN) * scale_x, 112)
			draw_rect(valid, Color("5dc4df45"))
			draw_rect(valid, ICE, false, 2)
			for x in range(int(valid.end.x), int(width - 110), 17):
				draw_line(Vector2(x, y + 52), Vector2(x + 48, y - 52), Color("f998932a"), 3)
			if pick(pointer) == i:
				draw_arc(pointer, 28, 0, TAU, 40, ICE if valid.has_point(pointer) else RED, 3)
		if line.command == Battle.HOLD:
			icon("flag", Vector2(112 + line.hold_x * scale_x, y - 36), 52)
		if line.post_hp > 0:
			icon("tower", Vector2(112 + C.BARRACKS_X * scale_x, y), 85)
		label("敌营 %d" % line.post_hp, 112 + C.BARRACKS_X * scale_x, y + 45, 18, RED)
	for x in [C.GATE_X, C.CAMP_X]:
		var center := Vector2(112 + x * scale_x, 350)
		glow(center, 210, Color(ICE if x == C.GATE_X else RED, 0.4))
		icon("tower", center, 116)
		label("城门" if x == C.GATE_X else "大营", center.x, 405)
	for unit in view.units:
		var p := Vector2(112 + unit.x * scale_x, unit.y + (unit.y - C.LANE_Y[unit.lane]) * (1.3 if unit.to_lane < 0 else 0.0))
		var tint := RED if unit.enemy else ICE
		draw_circle(p, 17, INK)
		icon(unit.kind, p, 42)
		draw_rect(Rect2(p.x - 16, p.y - 22, 32 * float(unit.hp) / unit.initial_max_hp, 3), tint)
