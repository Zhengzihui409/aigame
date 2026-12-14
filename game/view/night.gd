extends Node2D

const Watch = preload("res://sim/watch.gd")
const Actor = preload("res://view/unit_sprite.gd")
const SHADOW = preload("res://art/shadow.svg")
const Sfx = preload("res://view/sound.gd")
const Stage = preload("res://view/stage.gd")
const Overlay = preload("res://view/hud.gd")
const HALO := preload("res://art/halo.svg")
const EMBER := preload("res://art/ember.svg")
const FLOOR_Y := 494.0

var sim := Watch.new()
var sound := Sfx.new()
var hud := Overlay.new()
var actors := {}
var sparks: Array[Dictionary] = []
var bank := 0.0
var speed := 1
var intro_time := 0.0
var mute := false
var last_pulse := -100
var last_breach := -100
var view_size := Vector2.ZERO
var reach_scale := 1.0
var _last_probe := 0

func _ready() -> void:
	# Composite the static bridge once. Thousands of individual leaf and stone
	# shapes otherwise cross the emulator graphics bridge on every frame.
	var cache := SubViewport.new()
	cache.size = Vector2i(1920,720)
	cache.disable_3d = true
	cache.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(cache)
	var stage := Stage.new()
	stage.position.x = 960
	cache.add_child(stage)
	var backdrop := Sprite2D.new()
	backdrop.texture = cache.get_texture()
	backdrop.position.y = 360
	backdrop.z_index = -1
	add_child(backdrop)
	add_child(sound)
	add_child(hud)
	hud.z_index = 10
	hud.command.connect(_action)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_show_intro()
	print("NIGHTWATCH ready version=0.1.0 platform=", OS.get_name(), " viewport=",view_size)

func _layout() -> void:
	var bounds := get_viewport_rect().size
	if bounds.x <= 0 or bounds.y <= 0:
		return
	var zoom := minf(bounds.y / 720.0, bounds.x / 1280.0)
	view_size = bounds / zoom
	position = bounds * .5 - Vector2(0,360) * zoom
	scale = Vector2.ONE * zoom
	var span := minf(view_size.x,1920.0)
	var old_scale := reach_scale
	reach_scale = (span * .5 - 44.0) / Watch.REACH
	# A pause freezes the simulation, not the screen layout.
	var ratio := reach_scale / old_scale
	for actor in actors.values():
		actor.position.x *= ratio
	for data in hud.vitals:
		data[0].x *= ratio
	for fx in sparks:
		fx.p.x *= ratio
	hud.configure(span,sim)

func _show_intro() -> void:
	for side in [-1,1]:
		for slot in 4:
			var actor := Actor.new()
			var role := ["guard", "guard", "bone", "spider"][slot] as String
			actor.position = Vector2(side * float([205,290,464,545][slot]) * reach_scale, FLOOR_Y + (slot%2)*7)
			var facing: int = side if slot < 2 else -side
			var size_factor := 1.06 if slot%2 else .95
			actor.scale = Vector2(facing * size_factor, size_factor)
			actor.z_index = 2 + slot%2
			actor.set_meta("role",role)
			add_child(actor)
			actors[side * (slot+1)] = actor

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if is_node_ready() and sim.phase == Watch.Phase.PLAY and not sim.paused:
			_pause(true)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if sim.phase == Watch.Phase.PLAY:
			_pause(not sim.paused)
		else:
			get_tree().quit()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				_action("pause" if sim.phase == Watch.Phase.PLAY else "start")
			KEY_A, KEY_LEFT: _action("west")
			KEY_D, KEY_RIGHT: _action("east")
			KEY_S: _action("burst")
			KEY_R: _action("restart")
			KEY_F: _action("speed")
			KEY_M: _action("sound")

func _pause(value: bool) -> void:
	sim.set_paused(value)
	sound.set_paused(value)
	hud.refresh(sim, speed, mute)
	print("NIGHTWATCH pause=",value," tick=",sim.tick," state=",hash(sim.snapshot()))

func _action(id: String) -> void:
	if id == "sound":
		mute = not mute
		sound.set_muted(mute)
		sound.play_cue("tap")
	elif id == "start" or id == "restart":
		for actor in actors.values():
			actor.queue_free()
		actors.clear()
		sparks.clear()
		bank = 0.0
		speed = 1
		last_pulse = -100
		last_breach = -100
		sim.start()
		hud.reset_feedback()
		sound.set_paused(false)
		sound.play_cue("start")
		print("NIGHTWATCH start seed=", sim.run_seed, " initial=",hash(sim.snapshot()))
	elif sim.phase == Watch.Phase.PLAY:
		match id:
			"pause":
				sound.play_cue("tap")
				_pause(not sim.paused)
			"speed":
				speed = 3 - speed
				sound.play_cue("tap")
			"west","east":
				var side := 0 if id == "west" else 1
				if sim.call_guard(side):
					sound.play_cue("tap")
					if sim.paused:
						hud.note("已下令，继续后出阵")
				else:
					hud.note("此处已满员" if sim.guard_count(side) >= Watch.GUARD_LIMIT else "守卫集结中")
			"burst":
				if not sim.burst():
					hud.note("城火蓄力中" if sim.burst_left > 0 else "敌军尚未到达")
				elif sim.paused:
					hud.note("已下令，继续后震退敌军")
	hud.refresh(sim, speed, mute)
	print("NIGHTWATCH input=",id," tick=",sim.tick," west=",sim.guard_count(0)," east=",sim.guard_count(1)," fire=",sim.fire," paused=",sim.paused," speed=",speed)

func _point(u: Watch.Unit, distance: float) -> Vector2:
	var lane_x := (-1 if u.lane == 0 else 1) * reach_scale * distance
	return Vector2(lane_x, FLOOR_Y + ((u.id % 3)-1)*5)

func _consume_events() -> void:
	for e in sim.events:
		var typ: String = e.type
		var u: Watch.Unit = e.get("unit")
		match typ:
			"burst":
				last_pulse = sim.tick
			"breach":
				last_breach = sim.tick
				hud.lost_fire(sim.tick, e.loss)
			"wave":
				hud.note("第 %d 波来袭" % sim.wave)
			"hit","kill","summon":
				var col := Color("65ffde") if u.kind == "guard" else Color("ff8f63")
				sparks.append({"at":sim.tick,"p":_point(u,u.dist)-Vector2(0,36),"c":col,"big":typ!="hit"})
		if typ != "spawn" and typ != "wave":
			sound.play_cue(typ)

func _process(delta: float) -> void:
	if OS.is_debug_build() and Time.get_ticks_msec() - _last_probe >= 5000:
		_last_probe = Time.get_ticks_msec()
		print("NIGHTWATCH sample tick=",sim.tick," fps=",Engine.get_frames_per_second(),
			" draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," units=",sim.units.size())
	if sim.phase == Watch.Phase.READY:
		intro_time += delta
		for key in actors:
			var actor: Node2D = actors[key]
			actor.pose(actor.get_meta("role"), intro_time+key*.7, false, 0.0, 0.0)
	elif sim.phase == Watch.Phase.PLAY and not sim.paused:
		bank += minf(delta,.25) * speed
		while bank + 0.000001 >= Watch.STEP:
			bank -= Watch.STEP
			sim.step()
			_consume_events()
			if sim.phase != Watch.Phase.PLAY:
				sound.play_cue("win" if sim.phase == Watch.Phase.WON else "lose")
				print("NIGHTWATCH result=",Watch.Phase.keys()[sim.phase]," tick=",sim.tick," fire=",sim.fire," kills=",sim.kills," breaches=",sim.breaches)
				break
		_sync_actors()
		hud.refresh(sim, speed, mute)
	queue_redraw()

func _sync_actors() -> void:
	var alive := {}
	for u in sim.units:
		alive[u.id] = true
		if not actors.has(u.id):
			var fresh := Actor.new()
			var facing := (-1 if u.lane == 0 else 1) * (1 if u.kind == "guard" else -1)
			var factor := 1.24 if u.heavy else 1.0
			fresh.scale = Vector2(factor * facing,factor)
			fresh.z_index = 2
			add_child(fresh)
			actors[u.id] = fresh
		var a: Node2D = actors[u.id]
		a.position = _point(u,lerpf(u.previous, u.dist, clampf(bank / Watch.STEP,0,1)))
		a.pose(u.kind, sim.tick * Watch.STEP + bank + u.id*.29, absf(u.dist-u.previous) > .01,
			maxf(0, 1.0-(sim.tick-1-u.swing + bank/Watch.STEP)/7.0),
			maxf(0, 1.0-(sim.tick-1-u.hurt + bank/Watch.STEP)/4.0))
	for key in actors.keys():
		if not alive.has(key):
			actors[key].queue_free()
			actors.erase(key)
	while not sparks.is_empty() and sim.tick - int(sparks[0].at) > 10:
		sparks.pop_front()
	hud.vitals.clear()
	for u in sim.units:
		if u.hp < u.max_hp:
			var pos: Vector2 = actors[u.id].position
			pos.y -= 113.0 if u.heavy or u.kind == "guard" else 92.0
			hud.vitals.append([pos,float(u.hp)/u.max_hp,u.kind == "guard"])

func _draw() -> void:
	var clock := intro_time if sim.phase == Watch.Phase.READY else sim.tick*Watch.STEP + bank
	var intensity := .45 + .55 * sim.fire / Watch.FIRE_MAX
	var glow := Color(1,.44,.11,.82*intensity)
	draw_texture_rect(HALO,Rect2(-166,92,332,332),false,glow)
	if sim.fire > 0:
		var fire_height := (112 + 5*sin(clock*5.1) + 4*cos(clock*9.6))*intensity
		draw_texture_rect(EMBER,Rect2(-50+sin(clock*6)*3,306-fire_height,100,fire_height),false)
		for i in 22:
			var k := fposmod(i*.376+clock*(.38+i*.008),1.0)
			var p := Vector2(sin(i*13.7 + 3*k)*(25+k*32),274-119*k)
			draw_line(p,p+Vector2(1,3),Color(1,.79,.34,1.0-k),2.4,true)
	for value in actors.values():
		var pos: Vector2 = value.position
		draw_texture_rect(SHADOW,Rect2(pos-Vector2(38,7),Vector2(76,14)),false)
	for fx in sparks:
		var t := (sim.tick - int(fx.at)) / 11.0
		var c: Color = fx.c
		c.a = 1-t
		for j in (16 if fx.big else 6):
			var vec := Vector2.from_angle(j*2.4)
			var p: Vector2 = fx.p + vec*(10+(j%5+2)*14*t)+Vector2(0,32*t*t)
			draw_line(p,p+vec*7,c,3.0,true)
	var pulse := (sim.tick-last_pulse)/14.0
	if pulse < 1.0:
		for side in [-1,1]:
			var p := Vector2(side * (80 + pulse*Watch.REACH*reach_scale),441)
			draw_texture_rect(HALO,Rect2(p-Vector2(144,144),Vector2(288,288)),false,Color(1,.65,.19,1-pulse))
			draw_arc(p,66,(-.45 if side==1 else .55)*PI,(.45 if side==1 else 1.45)*PI,28,Color(1,.86,.38,1-pulse),5,true)
	if sim.tick-last_breach < 6:
		draw_rect(Rect2(-960,0,1920,720),Color(1,.18,.05,.22*(1-(sim.tick-last_breach)/6.0)))
