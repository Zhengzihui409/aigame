extends Node2D
const Ink = preload("res://army/view/army_ink.gd")
const C = preload("res://army/data/config.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Store = preload("res://army/sim/army_store.gd")
const PrepUI = preload("res://army/view/army_prep_ui.gd")
const Hud = preload("res://army/view/army_hud.gd")
const Sound = preload("res://army/view/army_sound.gd")
const Stage = preload("res://army/view/army_stage.gd")
const Actors = preload("res://army/view/army_actors.gd")
const RECYCLE_SECONDS := 1.8
const SANS = preload("res://art/type/watch-sans.otf")
const SERIF = preload("res://art/type/watch-serif.otf")
const VALLEY = preload("res://art/valley.svg")
const HALO = preload("res://art/halo.svg")
const ICONS := {
	"web_silk": preload("res://art/units/silk.svg"),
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
var stage := Stage.new()
var next_sample_ms := 0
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
	_trace("ready")


func _trace(action: String) -> void:
	if OS.is_debug_build() and OS.has_feature("android"):
		print("ARMY_UI action=%s phase=%d tick=%d paused=%s legend=%s mode=%s result=%s" % [
			action, phase, view.get("tick", 0), phase == BATTLE and battle.paused,
			hud.legend, hud.mode, view.get("result", "")])


func _resize() -> void:
	width = get_viewport_rect().size.x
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
		# Match the split formation in the fixed-wave comparison on every fresh start.
		var camps: Array = prep.barracks
		if camps[0].lane == 0 and camps[1].lane == 1 and camps[0].card_id != "" and camps[1].card_id != "":
			battle.set_lane_command(1, Battle.HOLD)
		next_sample_ms = Time.get_ticks_msec() + 1000
		sound.play("start")
	elif phase == RESULT:
		if battle.battle_summary().result != Battle.DEFEAT:
			recycle_time = RECYCLE_SECONDS
		sound.play("lose" if battle.battle_summary().result == Battle.DEFEAT else "win")
	refresh()
	save_run()
	_trace("transition")


func refresh(sync_stage := true) -> void:
	stage.visible = phase == BATTLE or recycle_time > 0
	if phase != PREP:
		view = battle.ui_state()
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
		hud.legend = false
		hud.cancel()
		regions.clear()
		refresh()
		_trace("background")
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
		if hud.legend:
			hud.close_legend(battle)
		elif hud.menu:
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
	_trace("back")


func _process(delta: float) -> void:
	if recycle_time > 0:
		stage.tick_visual(delta, false)
		recycle_time = maxf(0, recycle_time - delta)
		if recycle_time == 0:
			regions.clear()
			refresh()
			_trace("receipt")
		return
	if message_time > 0:
		message_time -= delta
		if message_time <= 0:
			queue_redraw()
	if phase != BATTLE or battle.paused:
		return
	if OS.is_debug_build() and OS.has_feature("android") and Time.get_ticks_msec() >= next_sample_ms:
		next_sample_ms = Time.get_ticks_msec() + 1000
		print("ARMY_PERF tick=%d fps=%d draws=%d" % [view.tick, Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	accumulator += delta * speed
	var events := []
	var stepped := false
	while accumulator >= C.STEP:
		accumulator -= C.STEP
		stepped = true
		var batch := battle.step()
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
	stage.tick_visual(delta * speed, battle.paused)


func pick(pos: Vector2) -> int:
	return stage.pick_lane(pos)


func world_x(pos: Vector2) -> float:
	return stage.screen_to_world(pos).x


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
		if phase == BATTLE and hud.mode != "":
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
		if phase == BATTLE and hud.mode != "":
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
	_trace(action)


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
	if phase != BATTLE:
		draw_texture_rect(VALLEY, Rect2(0, 0, width, 720), false)
		draw_rect(Rect2(0, 0, width, 720), Color("061327a6"))
	match phase:
		PREP: workshop.draw(self)
		BATTLE: hud.draw(self)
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
	Ink.fill(self, PackedVector2Array([p + Vector2.UP * radius, p + Vector2.RIGHT * radius,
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


func face(card: Dictionary, x: float, y: float, w: float) -> void:
	var size := Vector2(w, w * 1.18)
	var center := Vector2(x, y)
	glow(center, w * 1.8, Color(ICE, 0.32 if card.organs.size() > 1 else 0.16))
	Actors.draw_portrait(self, card.kind, card.organs, Rect2(center - size / 2, size))
