extends Node2D
const Ink = preload("res://army/view/army_ink.gd")
const C = preload("res://army/data/config.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const RewardUI = preload("res://army/view/army_reward_ui.gd")
const Organs = preload("res://army/data/organs.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Store = preload("res://army/sim/army_store.gd")
const PrepUI = preload("res://army/view/army_prep_ui.gd")
const Hud = preload("res://army/view/army_hud.gd")
const Sound = preload("res://army/view/army_sound.gd")
const Stage = preload("res://army/view/army_stage.gd")
const Actors = preload("res://army/view/army_actors.gd")
const RECYCLE_SECONDS := 1.8
var SANS := preload("res://art/type/watch-sans.otf").duplicate() as FontFile
var SERIF := preload("res://art/type/watch-serif.otf").duplicate() as FontFile
const VALLEY = preload("res://art/valley.svg")
const HALO = preload("res://art/halo.svg")
const ICONS := {
	"bone_marrow": preload("res://art/units/bone.svg"), "tower": preload("res://art/units/watchtower.svg"),
	"gold": preload("res://art/units/mint.svg"), "soul": preload("res://art/ember.svg"),
}
const INK := Color("071323")
const PANEL := Color("101b2df7")
const EDGE := Color("53617a")
const CREAM := Color("fff1d4")
const MUTED := Color("abbfd1")
const ICE := Color("8ce5fa")
const GOLD := Color("f5ca82")
const RED := Color("ff9386")
const LANES := ["上路", "下路"]
const BATTLE := Campaign.BATTLE
const PREP := Campaign.PREP
var run := Campaign.new()
var battle: Battle:
	get: return run.battle
var prep: Dictionary:
	get: return run.d.city
var phase: String:
	get: return run.d.phase
var startup := false
var confirm_reset := false
var reward := RewardUI.new()
var styles := {}
var side_portrait := Callable()
var organ_icon := Callable()
var view := {}
var workshop := PrepUI.new()
var hud := Hud.new()
var sound := Sound.new()
var stage := Stage.new()
var next_sample_ms := 0
var bound_battle: Battle
var width := 1280.0
var slot := "campaign"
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
	SANS.allow_system_fallback = false
	SERIF.allow_system_fallback = false
	var atlas: Script = Actors
	for method in atlas.get_script_method_list():
		if method.name == "draw_portrait":
			if method.args.size() >= 5:
				side_portrait = Callable(atlas,"draw_portrait")
		if method.name == "draw_organ_icon":
			organ_icon = Callable(atlas,"draw_organ_icon")
	if not Actors.BOUNDS.has("boss_monarch"):
		stage._actors = InterimActors.new()
	add_child(sound)
	add_child(stage)
	stage.show_behind_parent = true
	get_viewport().size_changed.connect(_resize)
	_resize()
	var saved := Store.load_run(slot)
	if saved.ok and run.restore(saved.snapshot):
		sound.muted = saved.snapshot.get("muted", false)
		if battle and battle.d.result != "":
			run.commit_battle_result()
			save_run()
		startup = phase in [PREP, BATTLE, Campaign.REWARD]
		hud.menu = phase == BATTLE
		if saved.recovered:
			tell("已恢复上次有效存档")
	elif saved.reason != "missing":
		tell("存档无法读取，已保留原档")
	refresh()
	_trace("ready")


func _trace(action: String) -> void:
	if OS.is_debug_build() and OS.has_feature("android"):
		print("ARMY_UI action=%s phase=%s tick=%d paused=%s legend=%s mode=%s result=%s" % [
			action, phase, view.get("tick", 0), phase == BATTLE and battle.paused,
			hud.legend, hud.mode, view.get("result", "")])


func _resize() -> void:
	width = get_viewport_rect().size.x
	stage.set_viewport_size(get_viewport_rect().size)
	regions.clear()
	queue_redraw()


func save_run() -> bool:
	var data := run.snapshot()
	data.muted = sound.muted
	if Store.save(data, slot):
		return true
	tell("未能保存进度")
	return false


func transition() -> void:
	accumulator = 0
	speed = 1
	workshop = PrepUI.new()
	reward = RewardUI.new()
	hud = Hud.new()
	message_time = 0
	regions.clear()
	if phase == BATTLE:
		next_sample_ms = Time.get_ticks_msec() + 1000
		sound.play("start")
	elif phase != PREP:
		var won := phase != Campaign.CAMPAIGN_LOSS
		recycle_time = RECYCLE_SECONDS if won else 0.0
		sound.play("win" if won else "lose")
	save_run()
	refresh()
	_trace("transition")


func refresh(sync_stage := true) -> void:
	stage.visible = not startup and (phase == BATTLE or recycle_time > 0)
	if phase == BATTLE:
		view = battle.ui_state()
		if battle != bound_battle:
			bound_battle = battle
			stage.bind(battle)
		if sync_stage:
			stage.tick_visual(0.0, battle.paused)
		stage.set_overlay(hud.overlay(self))
	elif recycle_time == 0 and bound_battle:
		bound_battle = null
		stage.bind(null)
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
	if confirm_reset:
		confirm_reset = false
	elif startup:
		get_tree().quit()
	elif phase == BATTLE:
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
	elif phase == PREP:
		if not workshop.back():
			workshop.modal = "menu"
	elif not reward.back():
		reward.modal = "menu"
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
				view = battle.ui_state()
				stage.set_overlay({})
				if run.commit_battle_result():
					transition()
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
	if recycle_time > 0:
		recycle_time = 0
	elif confirm_reset:
		if action == "new":
			startup = false
			run.start()
			transition()
		confirm_reset = false
	elif action == "continue":
		startup = false
	elif action == "restart":
		confirm_reset = true
	elif action == "again":
		run.start()
		transition()
	elif action == "exit":
		if save_run():
			get_tree().quit()
	elif action == "mute":
		sound.toggle()
		save_run()
	elif phase == PREP:
		if action == "start" and run.start_battle():
			transition()
		elif workshop.act(self, action):
			save_run()
	elif phase == BATTLE:
		hud.act(self, action, pos)
		if battle.paused:
			save_run()
	elif reward.act(self, action):
		if phase == PREP:
			transition()
		else:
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
		button("skip", Rect2(width / 2 + 70, 630, 135, 46), "继续")
		return
	if startup or phase != BATTLE:
		draw_texture_rect(VALLEY, Rect2(0, 0, width, 720), false)
		draw_rect(Rect2(0, 0, width, 720), Color("060c1abc"))
	if startup:
		_title()
	elif phase == PREP:
		workshop.draw(self)
	elif phase == BATTLE:
		hud.draw(self)
	else:
		reward.draw(self)
	if confirm_reset:
		dialog(590, 266)
		label("重开将覆盖本局进度", width/2, 310, 28, RED, true)
		button("cancel", Rect2(width/2-235,386,212,58), "取消")
		button("new", Rect2(width/2+23,386,212,58), "开始新局", "gold")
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
	var key := [fill, border, stitched]
	if not styles.has(key):
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = border
		box.set_border_width_all(1)
		box.set_corner_radius_all(9 if stitched else 5)
		if stitched:
			box.shadow_size = 9
			box.shadow_color = Color("030916a0")
		styles[key] = box
	draw_style_box(styles[key], r)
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
		"green":
			bg = Color("144237")
			border = Color("77e7b8")
			fg = Color("aeffdb")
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
	_draw_portrait(self, card.kind, card.organs, Rect2(center - size / 2, size))


func dialog(w: float, h: float) -> void:
	regions.clear()
	draw_rect(Rect2(0,0,width,720), Color("020611d9"))
	panel(Rect2(width/2-w/2,360-h/2,w,h), PANEL, GOLD, true)


func menu() -> void:
	dialog(442,430)
	label("雾谷远征", width/2, 207, 32, GOLD, true)
	for i in 4:
		button(["close","mute","exit","restart"][i], Rect2(width/2-160,260+i*70,320,54),
			["继续","开声" if sound.muted else "静音","保存退出","重开本局"][i], "gold" if i == 0 else "")


func sigil(p: Vector2, radius: float, tint: Color) -> void:
	glow(p, radius*3.6, Color(tint, 0.23))
	for r in [radius*0.81,radius*0.94,radius]:
		draw_arc(p,r,0,TAU,96,Color(tint,0.41),1.4,true)
	for i in 32:
		var dir := Vector2.from_angle(i*TAU/32)
		draw_line(p+dir*radius*0.81,p+dir*radius*0.93,Color(tint,0.48),1.2,true)
		if not i%4:
			hud._gem(self,p+dir*radius,6,tint)


func _title() -> void:
	var x := width/2
	sigil(Vector2(x,228),154,GOLD)
	icon("tower", Vector2(x,175),154)
	label("长 夜 孤 城",x,289,54,GOLD,true)
	panel(Rect2(x-371,368,742,80),PANEL,EDGE,true)
	label("雾谷   第 %d / 5 波" % run.d.wave_index,x-246,408,22,CREAM,true)
	label("城门  %d / %d" % [prep.gate_hp,C.GATE_HP],x-48,408,20)
	label("%d 金" % prep.gold,x+111,408,21,GOLD)
	label("%d / %d 灵" % [prep.mana,prep.mana_cap],x+252,408,21,ICE)
	button("continue",Rect2(x-178,487,356,68),"继续征程","gold",26)
	button("restart",Rect2(x-178,572,356,56),"开始新局")


# Removed from the render path automatically when the extended atlas is present.
class InterimActors extends Actors:
	var original := Actors.new()

	func render(canvas: Node2D, unit: Dictionary, feet: Vector2, time: float, tick: int,
			moving: bool, attack: float, hurt: float) -> void:
		if BOUNDS.has(ALIAS.get(unit.kind,unit.kind)):
			original.call("render",canvas,unit,feet,time,tick,moving,attack,hurt)
			return
		var size := 118 if unit.is_boss else (58 if unit.kind in ["bat","enemy_spider"] else 78)
		var center := feet + Vector2(0,-size*0.5 + 2*sin(time*8+unit.uid))
		silhouette(canvas,unit.kind,Rect2(center-Vector2.ONE*size/2,Vector2.ONE*size),unit.enemy)
		canvas.draw_rect(Rect2(feet.x-24,feet.y-size,48,5),INK)
		canvas.draw_rect(Rect2(feet.x-24,feet.y-size,48.0*unit.hp/unit.initial_max_hp,4),RED if unit.enemy else SOUL)

	static func silhouette(canvas, kind: String, rect: Rect2, enemy: bool) -> void:
		if kind in ["iron_guard","enemy_spider"]:
			Actors.draw_portrait(canvas,"armored" if kind=="iron_guard" else "spider",[],rect)
			var eye := rect.get_center()+rect.size*Vector2(-0.04,-0.23) if kind=="iron_guard" else rect.get_center()+rect.size*Vector2(0.18,0.04)
			canvas.draw_texture_rect(HALO,Rect2(eye-rect.size*0.24,rect.size*0.48),false,RED if enemy else ICE)
			return
		var tint := RED if enemy else ICE
		var p := rect.get_center()
		var scale := minf(rect.size.x,rect.size.y)/100
		canvas.draw_set_transform(p,0,Vector2.ONE*scale)
		for side in [-1,1]:
			var d := float(side)
			var wing := [Vector2(0,-5),Vector2(26*d,-33),Vector2(49*d,-38),Vector2(42*d,5),
				Vector2(29*d,1),Vector2(25*d,17),Vector2(12*d,10),Vector2(0,24)]
			var arm := [Vector2(0,-22),Vector2(29*d,-26),Vector2(46*d,-10),Vector2(42*d,24),
				Vector2(26*d,20),Vector2(18*d,3),Vector2(22*d,40),Vector2(6*d,40),Vector2(0,14)]
			var shape := PackedVector2Array(wing if kind == "bat" else arm)
			Ink.fill(canvas,shape,Color("273145") if kind != "iron_guard" else Color("4c5460"))
			Ink.polyline(canvas,shape,tint.darkened(0.28),2,true)
			if kind != "bat":
				Ink.fill(canvas,[Vector2(24*d,-13),Vector2(34*d,-33),Vector2(47*d,-13),Vector2(43*d,0)],Color("667389"))
				Ink.fill(canvas,[Vector2(27*d,6),Vector2(44*d,0),Vector2(43*d,19),Vector2(30*d,16)],Color("455264"))
				for j in 3:
					Ink.line(canvas,Vector2(d*4,5+j*6),Vector2(d*(20-j*2),2+j*5),BONE,3,true)
			if kind == "boss_monarch":
				Ink.fill(canvas,[Vector2(0,-48),Vector2(12*d,-31),Vector2(26*d,-45),Vector2(18*d,-18),Vector2(0,-18)],Color("d69542"))
		Ink.fill(canvas,[Vector2(-18,-13),Vector2(-13,-26),Vector2(0,-30),Vector2(13,-26),Vector2(18,-13),Vector2(10,-4),Vector2(7,2),Vector2(-7,2),Vector2(-10,-4)],BONE)
		for d in [-1,1]:
			Ink.circle(canvas,Vector2(d*7,-12),6,INK)
			Ink.circle(canvas,Vector2(d*7,-12),3,tint)
			Ink.line(canvas,Vector2(d,-16),Vector2(d*15,-21),INK,3,true)
		Ink.fill(canvas,[Vector2(0,9),Vector2(7,17),Vector2(0,29),Vector2(-7,17)],tint)
		canvas.draw_set_transform(Vector2.ZERO)


func _draw_portrait(canvas, kind: String, organs: Array, rect: Rect2, enemy := false) -> void:
	if side_portrait.is_valid() and (kind in Actors.ROWS or Actors.BOUNDS.has(Actors.ALIAS.get(kind,kind))):
		side_portrait.call(canvas,kind,organs,rect,enemy)
	elif Actors.BOUNDS.has(Actors.ALIAS.get(kind, kind)):
		Actors.draw_portrait(canvas, kind, organs, rect)
	else:
		InterimActors.silhouette(canvas,kind,rect,enemy)


func _draw_organ_badge(canvas, organ_id: String, rect: Rect2) -> void:
	if organ_icon.is_valid():
		organ_icon.call(canvas,organ_id,rect)
		return
	var i := Organs.DEFS.keys().find(organ_id)
	var tint: Color = [CREAM,ICE,GOLD,Color("d5a9ff"),MUTED,ICE,RED,Color("9ade89"),RED,GOLD][i]
	var p := rect.get_center()
	var r := rect.size.x/2
	Ink.circle(canvas,p,r,INK)
	Ink.arc(canvas,p,r-1,0,TAU,24,tint,1.6,true)
	canvas.draw_string(SERIF,p+Vector2(-0.55,0.41)*r,["骨","丝","牙","翼","甲","瞳","心","毒","血","棘"][i],
		HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(r*1.1),tint)
