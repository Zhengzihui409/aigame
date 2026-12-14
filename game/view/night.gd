extends Node2D

const TOWER := preload("res://art/units/watchtower.svg")
const Watch = preload("res://sim/watch.gd")
const Actor = preload("res://view/unit_sprite.gd")
const SHADOW = preload("res://art/shadow.svg")
const Sfx = preload("res://view/sound.gd")
const Stage = preload("res://view/stage.gd")
const Curtain = preload("res://view/curtain.gd")
const Overlay = preload("res://view/hud.gd")
const Mark = preload("res://view/emblems.gd")
const RunStore = preload("res://platform/run_store.gd")
const Profile = preload("res://data/profile.gd")
var profile := Profile.new("")
const Cards = preload("res://data/cards.gd")
const HALO := preload("res://art/halo.svg")
const EMBER := preload("res://art/ember.svg")
const FLOOR_Y := 495.0
const UNIT_SCALE := 1.4
const FIRE_CENTER := Vector2(0,207)
const SHAKE_SECONDS := .18
const FLIGHT_TICKS := 6.0
const LAND_TICKS := 7.0
const ASH_TICKS := 18.0
var embers: Array[Dictionary] = []
var flights: Array[Dictionary] = []
var _impact := -100
var _ranks := {}
var _rank_tick := -1
var _foreground := Node2D.new()
var _intro_decor := Node2D.new()

var sim := Watch.new()
var sound := Sfx.new()
var hud := Overlay.new()
var curtain := Curtain.new()
var stage := Stage.new()
var actors := {}
var sparks: Array[Dictionary] = []
var bank := 0.0
var speed := 1
var intro_time := 0.0
var mute := false
var last_pulse := [-100, -100]
var arrows: Array[Dictionary] = []
var _skip_delta := false
var _pile_was_paused := false
var last_breach := -100
var view_size := Vector2.ZERO
var reach_scale := 1.0
var _last_probe := 0
const Settings = preload("res://data/settings.gd")
var settings := Settings.new("")
var _exit_until := 0
var _rest_position := Vector2.ZERO
var _last_alert := -100
var store: RunStore
var saved: Dictionary = {}
var _last_write := 0
var _save_failed := false
const BACK_MERGE_MS := 120
var _back_held := false
var _back_block_until := 0
var _fx_atlas: Texture2D
var _spark_frames: Array[Rect2] = []

# Both spark sizes animate on the simulation clock. Pack their 11 poses into
# two rows of growing cells, leaving room below the first cells for projectiles.
const SPARK_FRAMES := 11
# Free space below the short spark cells in each row.
const SEAMS := [Rect2(364,136,190,64),Rect2(364,336,190,64)]
const EMBER_REGION := Rect2(84,96,10,12)
const HEAD_REGION := Rect2(106,94,12,12)
const TRAIL_REGION := Rect2(80,335,85,14)
const GLOW_REGION := Rect2(263,108,72,72)
const RING_REGION := Rect2(170,105,87,87)
const EDGE_REGION := Rect2(176,376,1,23)
const PULSE_REGIONS := [Rect2(0,258,78,142),Rect2(0,58,78,142)]

func _cache_effects() -> void:
	var row_width := 0
	for row in 2:
		row_width = 0
		for age in SPARK_FRAMES:
			var size := 40 + age*16
			_spark_frames.append(Rect2(row_width,row*200,size,size))
			row_width += size
	var cache := SubViewport.new()
	cache.size = Vector2i(row_width,400)
	cache.transparent_bg = true
	cache.disable_3d = true
	cache.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(cache)
	var brush := Node2D.new()
	brush.draw.connect(_paint_effects.bind(brush))
	cache.add_child(brush)
	_fx_atlas = cache.get_texture()

func _paint_effects(brush: Node2D) -> void:
	for row in 2:
		for age in SPARK_FRAMES:
			var cell := _spark_frames[row*SPARK_FRAMES+age]
			var t := float(age)/SPARK_FRAMES
			for j in (16 if row else 6):
				var vec := Vector2.from_angle(j*2.4)
				var p := cell.get_center()+vec*(10+(j%5+2)*14*t)
				brush.draw_line(p,p+vec*7,Color.WHITE,3.0,true)
		Mark.seam(brush,SEAMS[row].get_center(),63,row==1)
	brush.draw_line(Vector2(88,100),Vector2(89,103),Color.WHITE,2.4,true)
	brush.draw_circle(HEAD_REGION.get_center(),4,Color.WHITE,true,-1,true)
	brush.draw_texture_rect(HALO,GLOW_REGION,false)
	brush.draw_arc(RING_REGION.get_center(),40,0,TAU,48,Color.WHITE,3,true)
	for i in 85:
		var a := sqrt(i/85.0)
		brush.draw_rect(Rect2(80+i,336,1,12),Color(1,1,1,.29*a))
		brush.draw_rect(Rect2(80+i,342-2.5*a,1,5*a),Color(1,1,1,a))
	for i in 23:
		brush.draw_rect(Rect2(176,376+i,1,1),Color(1,1,1,pow(1-i/23.0,2)))
	brush.draw_arc(Vector2(78,329),66,.55*PI,1.45*PI,28,Color.WHITE,5,true)
	brush.draw_arc(Vector2(0,129),66,-.45*PI,.45*PI,28,Color.WHITE,5,true)

func _ready() -> void:
	_cache_effects()
	# Composite the static bridge once. Thousands of individual leaf and stone
	# shapes otherwise cross the emulator graphics bridge on every frame.
	var cache := SubViewport.new()
	cache.size = Vector2i(1920,720)
	cache.disable_3d = true
	cache.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(cache)
	stage.position.x = 960
	cache.add_child(stage)
	var backdrop := Sprite2D.new()
	backdrop.texture = cache.get_texture()
	backdrop.position.y = 360
	backdrop.z_index = -1
	add_child(backdrop)
	_intro_decor.draw.connect(_intro_stage)
	add_child(_intro_decor)
	_foreground.z_index = 6
	_foreground.draw.connect(_draw_foreground)
	add_child(_foreground)
	add_child(sound)
	add_child(hud)
	hud.z_index = 10
	add_child(curtain)
	curtain.z_index = 20
	curtain.hud_opacity.connect(func(alpha: float) -> void: hud.modulate.a = alpha)
	hud.camp.page_changed.connect(sound.play_cue.bind("page"))
	hud.command.connect(_action)
	hud.selected.connect(_select)
	hud.dropped.connect(_drop)
	hud.fuse_requested.connect(_fuse)
	hud.forge.landed.connect(sound.play_cue.bind("stamp"))
	hud.codex.replay_seed.connect(_replay)
	_layout()
	get_viewport().size_changed.connect(_layout)
	# Test instances created by an external SceneTree do not touch the user's slot.
	if get_tree().current_scene == self:
		settings = Settings.new()
		_apply_settings(false)
		profile = Profile.new()
		store = RunStore.new()
		_read_continue()
		if profile.recovered:
			hud.note("档案异常，已备份并重建")
		elif profile.failed:
			hud.note("档案不可用，原件已保留")
	_show_intro()
	curtain.startup()
	print("NIGHTWATCH ready version=",ProjectSettings.get_setting("application/config/version")," platform=", OS.get_name(), " viewport=",view_size)

func _read_continue() -> void:
	saved = store.load_latest(func(row: Dictionary) -> bool:
		var probe := Watch.new()
		return probe.restore_state(row) and probe.phase in [Watch.Phase.PREP,Watch.Phase.PLAY,Watch.Phase.WON])
	if store.recovered:
		hud.note("已恢复至上一份有效进度")
	elif store.broken:
		hud.note("存档不可用，原件已保留")
	hud.resume_label = ""
	if not saved.is_empty():
		var who := sim.lord_name() if saved.journey.enabled else "双夜试炼"
		hud.resume_label = "第 %d / %d 夜  ·  %s  ·  城火 %d" % [saved.night,5 if saved.journey.enabled else 2,who,saved.fire]
	hud.refresh(sim,speed,mute)
	print("NIGHTWATCH title continue=",not saved.is_empty()," recovered=",store.recovered)

func _save() -> bool:
	if not store or sim.phase not in [Watch.Phase.PREP,Watch.Phase.PLAY,Watch.Phase.WON]:
		return true
	var ok := store.save(sim.dump_state())
	if not ok:
		hud.note("保存失败，请检查可用空间")
		if not _save_failed:
			push_warning("Failed to save the current watch")
	_save_failed = not ok
	_last_write = sim.tick
	return ok

func _reset_display() -> void:
	_intro_decor.hide()
	curtain.skip()
	stage.set_night(sim.night)
	for actor in actors.values():
		actor.queue_free()
	actors.clear()
	sparks.clear()
	embers.clear()
	flights.clear()
	_impact = -100
	_ranks.clear()
	_rank_tick = -1
	_foreground.queue_redraw()
	bank = 0.0
	speed = settings.values.speed if settings.values.remember_speed else 1
	_shake(Vector2.ZERO)
	arrows.clear()
	last_pulse.fill(-100)
	_skip_delta = true
	last_breach = -100
	_last_alert = -100
	hud.reset_feedback()
	sound.set_paused(false)
	_last_write = sim.tick

func _enter_camp(suggest: bool) -> void:
	_reset_display()
	curtain.page()
	sound.ambience("camp")
	sound.play_cue("page")
	hud.model = sim
	hud.camp.open(hud,"forge" if sim.can_fuse() else "scout",suggest and sim.is_campaign and sim.night==2)
	hud.forge.open(hud,suggest and sim.can_fuse())
	hud.configure(minf(view_size.x,1920.0),sim)
	hud.refresh(sim,speed,mute)
	print("NIGHTWATCH prep seed=",sim.run_seed," cards=",sim.cards.size()," hand=",sim.hand,
		" night=",sim.night," campaign=",sim.is_campaign," pool=",hud.forge.pool,
		" stationed=",sim.stationed.keys()," damaged=",sim.damaged," gold=",sim.gold)

func _replay(seed_value: int, campaign: bool) -> void:
	# Codex emits only after any required overwrite confirmation.
	hud.expedition.selected_seed = seed_value
	hud.expedition.campaign = campaign
	_new_run(campaign)

func _new_run(campaign: bool=false) -> void:
	if campaign:
		sim.campaign(hud.expedition.selected_seed)
	else:
		sim.prepare(hud.expedition.selected_seed)
	hud.new_medals.clear()
	profile.begin_run(sim.run_seed,campaign)
	profile.observe(sim)
	_enter_camp(true)
	_save()

func _load() -> void:
	if saved.is_empty() or not sim.restore_state(saved):
		hud.note("读取失败，已保留存档")
		return
	profile.resume(sim)
	hud.new_medals.clear()
	if sim.phase==Watch.Phase.WON:
		hud.new_medals = profile.settle(sim)
	if sim.phase in [Watch.Phase.PREP,Watch.Phase.WON]:
		_enter_camp(false)
	else:
		_reset_display()
		_sync_actors()
		curtain.page()
		sound.ambience("boss" if sim.boss_status().get("alive",false) else "battle")
		sound.set_paused(true)
		hud.refresh(sim,speed,mute)
	print("NIGHTWATCH restored phase=",sim.phase," tick=",sim.tick," fire=",sim.fire," mana=",sim.mana," hand=",sim.hand)

func _go_home(save_progress := true) -> void:
	if save_progress and not _save():
		return
	_reset_display()
	sim = Watch.new()
	hud.configure(minf(view_size.x,1920.0),sim)
	if store:
		_read_continue()
	_show_intro()
	curtain.page()
	sound.play_cue("page")

func _complete() -> void:
	if store and not store.finish():
		hud.note("未能保存结算")
		return
	if sim.is_campaign:
		hud.expedition.next_seed(sim.run_seed)
	_go_home(false)

func _apply_settings(persist := true) -> void:
	if not settings.values.shake:
		_shake(Vector2.ZERO)
	mute = settings.values.muted
	sound.set_muted(mute)
	sound.set_bgm_volume(settings.values.music / 100.0)
	sound.set_sfx_volume(settings.values.effects / 100.0)
	if persist and not settings.save():
		hud.note("设置未能保存")

func _shake(offset: Vector2) -> void:
	if not settings.values.shake:
		offset = Vector2.ZERO
	position = _rest_position + offset * scale
	hud.position = -offset

func _fuse(base: int, material: int) -> void:
	var extracted := material in sim.materials
	var result := sim.fuse(base,material)
	if result < 0:
		hud.note("卡牌已变化，请重新选择")
		return
	hud.camp.unlock_time = 0
	profile.record_fusion(sim.kind(result),sim.trait_of(result),sim.second_of(result),extracted)
	sound.play_cue("stitch")
	hud.forge.completed(result,extracted)
	_save()
	print("NIGHTWATCH fused base=",base," donor=",material," result=",result," name=",sim.card_name(result),
		" cards=",sim.cards.size()," pool=",hud.forge.pool," stationed=",sim.stationed.keys()," damaged=",sim.damaged)

func _layout() -> void:
	var bounds := get_viewport_rect().size
	if bounds.x <= 0 or bounds.y <= 0:
		return
	var zoom := minf(bounds.y / 720.0, bounds.x / 1280.0)
	view_size = bounds / zoom
	curtain.span = view_size
	_rest_position = bounds * .5 - Vector2(0,360) * zoom
	scale = Vector2.ONE * zoom
	_shake(Vector2.ZERO)
	var span := minf(view_size.x,1920.0)
	var old_scale := reach_scale
	reach_scale = (span * .5 - 82.0) / Watch.REACH
	# A pause freezes the simulation, not the screen layout.
	_intro_decor.queue_redraw()
	var ratio := reach_scale / old_scale
	for actor in actors.values():
		actor.position.x *= ratio
	for data in hud.vitals:
		data[0].x *= ratio
	for fx in sparks + embers:
		fx.p.x *= ratio
	_foreground.queue_redraw()
	hud.cancel_pointer()
	hud.configure(span,sim)

# Close-up walkers use the original vector rig. Keep the battle sprite's
# allegiance shader and mounted tower, but avoid stretching the pose atlas.
class IntroActor extends "res://view/unit_sprite.gd":
	var rig: Node2D

	func pose(kind: String, clock: float, moving: bool, swing: float, hurt: float) -> void:
		if kind not in ["guard","spider"]:
			super.pose(kind,clock,moving,swing,hurt)
			return
		if not rig:
			texture = null
			rig = preload("res://view/actors.gd").new()
			rig.use_parent_material = true
			rig.show_behind_parent = true
			add_child(rig)
			if _extra:
				_extra.draw.connect(_stitches)
			# Retain the high-resolution idle silhouette. Rebuilding dozens of
			# antialiased leg meshes each frame stalls the Android GL bridge.
			rig.pose(kind,0.0,false,0.0,0.0)
		rig.scale.y = 1.0-sin(clock*4.5)*.022
		if _extra:
			_extra.position = Vector2(-16,-78+sin(clock*4.5)*1.8)

	func _stitches() -> void:
		var soul := Color("#a7ecff")
		Mark.image(_extra,Mark.HALO,Vector2(0,150),215,Color(soul,.7))
		_extra.draw_dashed_line(Vector2(-70,149),Vector2(70,149),soul,6,12)
		for i in 5:
			var p := Vector2(26*(i-2),149)
			_extra.draw_line(p-Vector2(7,14),p+Vector2(7,14),soul,6,true)

func _show_intro() -> void:
	_intro_decor.show()
	_intro_decor.queue_redraw()
	stage.set_night(1)
	sound.ambience("camp")
	# Only the right road is clear of the title veil. The king floats behind
	# the two raiders, while the tower carrier leads the defence.
	_intro_actor("guard",0,494,1.28,true)
	_intro_actor("spider",160,507,1.58,true,Cards.TOWER)
	_intro_actor("bone",454,447,1.82,false,"","K")
	_intro_actor("wolf",361,506,1.13,false)
	_intro_actor("spider",548,510,1.13,false)

func _intro_actor(role: String, x: float, y: float, factor: float, ally: bool, ability := "", code := "") -> void:
	var actor := IntroActor.new()
	actor.position = Vector2(x*reach_scale,y)
	actor.base_scale = Vector2(factor if ally else -factor,factor)
	actor.scale = actor.base_scale
	actor.z_index = 1 if code=="K" else 3
	actor.set_meta("role",role)
	actor.decorate(role,ally,ability,false,"",code,code=="K",code=="K")
	var key := actors.size()+1
	actor.pose(role,intro_time+key*.7,false,0,0)
	add_child(actor)
	actors[key] = actor

func _intro_stage() -> void:
	var soul := Color("#a7ecff")
	var crown := Vector2(454*reach_scale,227)
	Mark.image(_intro_decor,HALO,crown,520,Color(1,.07,.11,.77))
	for radius in [133,141]:
		_intro_decor.draw_arc(crown,radius,0,TAU,96,Color("#ff705395"),2,true)
	for i in 20:
		var axis := Vector2.from_angle(i*TAU/20.0)
		var length := 163 if i%5==0 else 147
		var foot := crown+axis*134
		_intro_decor.draw_colored_polygon(PackedVector2Array([foot-axis.orthogonal()*4,crown+axis*length,
			foot+axis.orthogonal()*4,crown+axis*128]),Color("#ff996d"))
	for side in [-1,1]:
		var x: int = side*100
		var p := Vector2(x,263)
		Mark.image(_intro_decor,HALO,p,259,Color(soul,.62))
		Mark.image(_intro_decor,TOWER,p,189)
		Mark.image(_intro_decor,Mark.WEB,p+Vector2(0,22),95)
		_intro_decor.draw_dashed_line(p+Vector2(-32,47),p+Vector2(32,29),soul,2,5)
		for i in 5:
			var stitch := p+Vector2(-23+i*11,45-i*3)
			_intro_decor.draw_line(stitch-Vector2(3,5),stitch+Vector2(3,5),soul,2,true)
	Mark.image(_intro_decor,HALO,Vector2(152*reach_scale,391),296,Color(soul,.53))

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if is_node_ready():
			_system_back("focus_out",Time.get_ticks_msec())
			if not hud.pile.is_empty():
				_pile_was_paused = true
			if sim.phase == Watch.Phase.PLAY and not sim.paused:
				curtain.skip()
				_pause(true)
			hud.cancel_pointer()
			_save()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_system_back("notify",Time.get_ticks_msec())

# Android can deliver two WM notifications around one key press, in either
# order. Keep the latch across screen changes, including a return to the title.
func _system_back(kind: String, now_ms: int) -> bool:
	match kind:
		"up","focus_out":
			if kind=="focus_out": _exit_until = 0
			if _back_held or kind=="up":
				_back_block_until = now_ms + BACK_MERGE_MS
			_back_held = false
			return false
		"echo":
			return false
		"down","notify":
			if _back_held:
				return false
			# Latch even when a preceding notification already took the action.
			_back_held = kind=="down"
			if now_ms < _back_block_until:
				return false
		_:
			return false
	_back_block_until = now_ms + BACK_MERGE_MS
	_back(now_ms)
	return true

func _back(now_ms: int) -> void:
	if curtain.mode in [Curtain.Mode.TITLE,Curtain.Mode.LOGO]:
		curtain.skip()
	elif sim.phase==Watch.Phase.PREP and hud.forge.playing():
		hud.forge.skip()
	elif hud.settings_panel.opened or hud.expedition.preparing or hud.codex.visible:
		_action("back")
	elif not hud.pile.is_empty():
		_action("close_pile")
	elif hud.confirm_restart:
		hud.confirm_restart = false
		hud.flash_time = 0
		hud.refresh(sim,speed,mute)
	elif hud.show_book:
		_action("close_book")
	elif hud.held >= 0:
		hud.cancel_pointer()
	elif sim.phase == Watch.Phase.PLAY:
		_pause(not sim.paused)
	elif sim.phase != Watch.Phase.READY:
		_go_home()
	elif now_ms < _exit_until:
		get_tree().quit()
	else:
		_exit_until = now_ms+2000
		hud.note("再按一次退出孤城")
		hud.flash_time = 2.0

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_BACK:
		var kind := "up" if not event.pressed else "echo" if event.echo else "down"
		_system_back(kind,Time.get_ticks_msec())
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_back(Time.get_ticks_msec())
			return
		if hud.codex.visible or hud.settings_panel.opened or not hud.pile.is_empty():
			return
		if hud.expedition.preparing:
			if event.keycode == KEY_SPACE and not hud.expedition.confirming:
				_action("journey" if hud.expedition.campaign else "start")
			return
		match event.keycode:
			KEY_SPACE:
				if hud.show_book:
					_action("close_book")
					return
				if sim.phase == Watch.Phase.PREP:
					if hud.camp.tab=="scout":
						_action("begin")
					else:
						hud.camp.switch_to("scout")
				elif sim.phase == Watch.Phase.WON:
					return
				elif sim.phase == Watch.Phase.READY and not saved.is_empty():
					_action("load")
				elif sim.phase == Watch.Phase.READY:
					_action("prepare")
				elif sim.phase == Watch.Phase.LOST:
					_action("restart")
				else:
					_action("pause")
			KEY_R:
				if sim.phase in [Watch.Phase.PLAY,Watch.Phase.LOST]:
					_action("restart")
			KEY_F: _action("speed")
			KEY_M: _action("sound")

func _select(id: int) -> void:
	sim.holding = id >= 0 and settings.values.auto_pause
	if id >= 0:
		hud.confirm_restart = false
	if settings.values.auto_pause:
		_skip_delta = true
	sound.set_paused(sim.paused or sim.holding)
	hud.refresh(sim,speed,mute)
	print("NIGHTWATCH select=",id," tick=",sim.tick," mana=",sim.mana," hand=",sim.hand.size()," paused=",sim.paused)

func _drop(id: int, side: int, deploy: bool) -> void:
	var issue := sim.issue(id,side,deploy)
	var slot := sim.hand.find(id)
	if sim.play(id,side,deploy):
		var start := hud.hand_boxes[slot].get_center() if slot>=0 and slot<hud.hand_boxes.size() else Vector2(0,620)
		flights.append({"at":sim.tick+bank/Watch.STEP,"p":start,"side":side,"deploy":deploy})
		sound.play_cue("tap")
		_save()
		if sim.paused:
			hud.note("已下令，继续后生效")
	else:
		hud.note(issue)
	_select(-1)
	print("NIGHTWATCH play=",id," side=",side," deploy=",deploy," ok=",issue.is_empty(),
		" tick=",sim.tick," mana=",sim.mana," hand=",sim.hand.size()," deck=",sim.deck.size(),
		" discard=",sim.discard.size()," stationed=",sim.stationed.size()," paused=",sim.paused)

func _pause(value: bool) -> void:
	_skip_delta = true
	hud.confirm_restart = false
	hud.show_book = false
	sim.set_paused(value)
	sound.set_paused(value)
	hud.refresh(sim, speed, mute)
	if value:
		_save()
	print("NIGHTWATCH pause=",value," tick=",sim.tick," state=",hash(sim.snapshot()))

func _action(id: String) -> void:
	if id in ["draw_pile","discard_pile","close_pile"] and sim.phase==Watch.Phase.PLAY:
		hud.cancel_pointer()
		if id=="close_pile":
			if hud.pile.is_empty():
				return
			hud.pile = ""
			sim.set_paused(_pile_was_paused)
		else:
			_pile_was_paused = sim.paused
			hud.pile = id
			sim.set_paused(true)
		_skip_delta = true
		sound.set_paused(sim.paused)
		hud.refresh(sim,speed,mute)
		return
	if _exit_until or (sim.phase==Watch.Phase.READY and id=="prepare"):
		hud.flash_time = 0
	_exit_until = 0
	if hud.codex.visible:
		sound.play_cue("page")
		hud.codex.action(hud,id)
		if not hud.codex.visible and sim.phase == Watch.Phase.READY:
			curtain.page()
		return
	if id=="codex":
		hud.flash_time = 0
		hud.codex.open(hud,profile)
		curtain.page()
		sound.play_cue("page")
		return
	if id in ["back","prepare","return","settings","close_settings","general","about"]:
		sound.play_cue("page")
	if id=="back":
		hud.cancel_pointer()
		hud.flash_time = 0
		if hud.settings_panel.opened:
			hud.settings_panel.back()
		else:
			hud.expedition.back()
	elif id=="settings" or hud.settings_panel.opened:
		hud.settings_panel.action(id,self)
	elif id=="quit":
		get_tree().quit()
	elif id == "sound":
		settings.values.muted = not mute
		_apply_settings()
		sound.play_cue("tap")
	elif id == "home":
		_go_home()
	elif id in ["book","close_book"]:
		sound.play_cue("page")
		hud.show_book = id=="book"
		hud.confirm_restart = false
	elif id == "load":
		_load()
	elif id.begins_with("offer:") or id in ["west_raid","east_raid","skip_raid"]:
		_choose_raid(id)
	elif id.begins_with("claim:"):
		var action := id.get_slice(":",1)
		if sim.claim(sim.offer_id,action):
			profile.observe(sim)
			hud.camp.choice = ""
			hud._layout()
			hud.queue_redraw()
			_save()
			sound.play_cue("summon")
			print("NIGHTWATCH claimed action=",action," card=",sim.loot().card," gold=",sim.gold)
	elif id.begins_with("draft:") or id.begins_with("relic:"):
		var key := id.get_slice(":",1)
		var ok := sim.pick_card(key) if id.begins_with("draft:") else sim.pick_relic(key)
		if ok:
			profile.observe(sim)
			hud.camp.choice = ""
			hud._layout()
			hud.queue_redraw()
			_save()
			sound.play_cue("summon")
			print("NIGHTWATCH picked ",id," night=",sim.night," relics=",sim.relics)
	elif id.begins_with("repair:") or id.begins_with("recall:"):
		var card := id.get_slice(":",1).to_int()
		var ok := sim.repair(card) if id.begins_with("repair:") else sim.recall(card)
		if ok:
			sound.play_cue("tap")
			hud.forge.clear()
			hud._layout()
			_save()
		else:
			hud.note("金币不足" if sim.needs_repair(card) else "无法收回")
		hud.queue_redraw()
		print("NIGHTWATCH service=",id," ok=",ok," hand=",sim.hand," gold=",sim.gold)
	elif id == "advance":
		if sim.advance_night():
			_enter_camp(sim.is_campaign and (sim.night==2 or sim.can_mutate()))
			_save()
			print("NIGHTWATCH advanced night=",sim.night," gold=",sim.gold," materials=",sim.materials," stationed=",sim.stationed)
		elif sim.phase==Watch.Phase.WON and sim.is_final():
			_complete()
	elif id == "restart":
		if sim.is_campaign and sim.phase==Watch.Phase.PLAY and not hud.confirm_restart:
			if hud.held >= 0: hud.cancel_pointer()
			_pause(true)
			hud.confirm_restart = true
			hud.note("从第一夜重新开始？再点一次确认")
		else:
			hud.expedition.selected_seed = sim.run_seed
			_new_run(sim.is_campaign)
	elif id in ["start","journey","replace"]:
		if id=="replace" and not hud.expedition.confirming:
			return
		if id!="replace" and sim.phase == Watch.Phase.READY and not saved.is_empty():
			hud.expedition.preparing = true
			hud.expedition.campaign = id=="journey"
			hud.expedition.confirming = true
		else:
			_new_run(hud.expedition.campaign if id=="replace" else id=="journey")
	elif sim.phase == Watch.Phase.READY:
		hud.expedition.action(id,hud)
	elif id == "begin" and sim.begin_night():
		_reset_display()
		_sync_actors()
		queue_redraw()
		_save()
		curtain.enter_night(sim.night)
		sound.ambience("battle")
		sound.play_cue("bell")
		print("NIGHTWATCH start seed=", sim.run_seed, " initial=",hash(sim.snapshot()))
		print("NIGHTWATCH forecast night=",sim.night," raid=",sim.offer_id," side=",sim.offer_side," count=",sim.arrivals.size())
	elif sim.phase == Watch.Phase.PLAY:
		match id:
			"pause":
				if hud.held >= 0:
					hud.cancel_pointer()
					return
				sound.play_cue("tap")
				_pause(not sim.paused)
			"speed":
				speed = 3 - speed
				if settings.values.remember_speed:
					settings.values.speed = speed
					_apply_settings()
				sound.play_cue("tap")
	if sim.phase == Watch.Phase.READY or id in ["settings","back","close_settings"] or hud.settings_panel.opened:
		hud._layout()
		hud.queue_redraw()
	hud.refresh(sim, speed, mute)
	print("NIGHTWATCH input=",id," tick=",sim.tick," fire=",sim.fire," paused=",sim.paused," speed=",speed,
		" mana=",sim.mana," hand=",sim.hand)

func _choose_raid(id: String) -> void:
	var offer := sim.offer_id
	var side := sim.offer_side
	if id.begins_with("offer:"):
		offer = id.get_slice(":",1).to_int()
		if id.get_slice_count(":")==3:
			side = id.get_slice(":",2).to_int()
	elif id=="skip_raid":
		offer = -1
	elif offer < 0:
		hud.note("请先选择额外敌军")
		return
	else:
		side = int(id=="east_raid")
	if sim.choose_offer(offer,side):
		_save()
		sound.play_cue("tap")
		hud.flash_time = 0
		hud.queue_redraw()
		print("NIGHTWATCH invitation id=",sim.offer_id," side=",sim.offer_side)

# Pack congested waves into staggered rows inside the visible bridge.
# The view offsets are shared by actors, hit markers and missile endpoints.
func _rank_foes() -> void:
	if _rank_tick==sim.tick:
		return
	_rank_tick = sim.tick
	var lanes := [[],[]]
	for u in sim.units:
		if u.kind!="guard" and not u.boss:
			lanes[u.lane].append(u)
	var king := sim._boss() if sim.is_final() else null
	var previous := _ranks
	_ranks = {}
	for side in 2:
		var line: Array = lanes[side]
		line.sort_custom(func(a,b): return a.dist>b.dist or (a.dist==b.dist and a.id>b.id))
		var with_boss := king!=null and king.lane==side
		var limit := 590.0
		if with_boss and line.size()==1:
			limit = 446
		var gap := minf(103,(limit-369)/maxi(1,line.size()-1))
		for i in line.size():
			var u: Watch.Unit = line[i]
			var x := _road(u.dist)
			var dx := clampf(limit-x,minf(0,103-x),0)
			var rise := -48.0 if i%2 and dx<-18 and (not with_boss or line.size()>3) else 0.0
			var shift := Vector2(dx,rise)
			var old: Vector2 = previous.get(u.id,shift)
			_ranks[u.id] = old.move_toward(shift,19)
			limit = x+dx-gap

func _road(distance: float) -> float:
	if distance<=Watch.LINE+56:
		return remap(distance,Watch.GATE,Watch.LINE+56,104,387)
	return remap(distance,Watch.LINE+56,Watch.REACH,387,600)

func _point(u: Watch.Unit, distance: float) -> Vector2:
	var x := distance*1.10 if u.kind=="guard" else _road(distance)
	var y := FLOOR_Y - (u.id%3)*4
	if u.boss:
		x = minf(557,x+48)
		y -= 17
	elif _ranks.has(u.id):
		var rank: Vector2 = _ranks[u.id]
		x += rank.x
		y += rank.y
	return Vector2((-1 if u.lane==0 else 1)*reach_scale*x,y)

func _target(u: Watch.Unit, distance: float) -> Vector2:
	var height := 129 if u.boss or u.role==Cards.RAVEN else 68 if u.heavy else 53
	return _point(u,distance)-Vector2(0,height)

func _consume_events() -> void:
	for e in sim.events:
		var typ: String = e.type
		var u: Watch.Unit = e.get("unit")
		match typ:
			"spawn":
				if u.boss:
					sound.ambience("boss")
				profile.record_enemy_seen(u.code)
			"boss_warn","boss_interrupt","boss_hit","boss_rage","boss_down":
				if typ=="boss_down":
					sound.ambience("battle")
				var notice := {"boss_interrupt":"成功打断","boss_hit":"城火受创",
					"boss_rage":"骨王狂怒","boss_down":"无冕骨王已陨"}
				if typ!="boss_warn":
					hud.note(notice[typ])
				else:
					hud.flash_time = 0
					hud.queue_redraw()
				if typ=="boss_interrupt":
					_impact = sim.tick
				_last_alert = sim.tick
				sound.play_cue("breach" if typ=="boss_hit" else "start" if typ=="boss_warn" else "burst")
				if typ=="boss_hit":
					last_breach = sim.tick
					hud.lost_fire(sim.tick,e.loss)
				print("NIGHTWATCH boss=",typ," tick=",sim.tick," fire=",sim.fire)
			"lord","mirror","bell","restore","echo":
				if sim.tick-_last_alert > 42 and typ in ["lord","echo"]:
					hud.note("领主赐灵" if typ=="lord" else "复生回声")
				if typ=="bell":
					sound.play_cue("tap")
				if typ=="mirror":
					_impact = sim.tick
					last_pulse[e.side] = sim.tick
			"invitation":
				hud.note(("西门" if e.side==0 else "东门")+" · "+str(sim.offers()[e.offer_id].name)+"抵达")
				sound.play_cue("start")
			"burst":
				_impact = sim.tick
				last_pulse[e.side] = sim.tick
			"volley":
				hud.note(("西门" if e.side == 0 else "东门") + " · 齐射")
				sound.play_cue("burst")
			"arrow":
				arrows.append({"at":sim.tick, "tower":e.tower, "unit":u, "dist":u.dist,"source":e.get("source")})
			"build":
				sound.play_cue("summon")
				print("NIGHTWATCH built id=",e.tower.id," lane=",e.tower.lane," ability=",e.tower.ability)
			"ruin":
				hud.note(("西门" if e.tower.lane == 0 else "东门") + "建筑损坏")
			"breach":
				if e.loss>0:
					last_breach = sim.tick
					hud.lost_fire(sim.tick, e.loss)
				else:
					hud.note("守夜灯抵消了这次突破")
			"wave":
				hud.note("第 %d 波来袭" % sim.wave)
			"hit","kill","summon","depart":
				if typ=="summon" and u.card >= 0:
					print("NIGHTWATCH garrison id=",u.card," role=",u.role," lane=",u.lane," ability=",u.ability)
				var col := Color("65ffde") if u.kind == "guard" else Color("ff8f63")
				if typ=="kill" and u.kind!="guard":
					embers.append({"at":sim.tick,"p":_target(u,u.dist),"count":3+u.id%3})
				sparks.append({"at":sim.tick,"p":_target(u,u.dist),"c":col,"big":typ!="hit"})
		if typ not in ["spawn","wave","bell"]:
			sound.play_cue(typ)

func _process(delta: float) -> void:
	var waiting := curtain.mode == Curtain.Mode.TITLE
	curtain.advance(delta)
	if waiting:
		# Never feed the card's elapsed time into the fixed-step bank.
		_skip_delta = false
		return
	if OS.is_debug_build() and Time.get_ticks_msec() - _last_probe >= 5000:
		_last_probe = Time.get_ticks_msec()
		print("NIGHTWATCH sample tick=",sim.tick," fps=",Engine.get_frames_per_second(),
			" draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," units=",sim.units.size())
	if sim.phase == Watch.Phase.READY:
		intro_time += delta
		for key in actors:
			var actor: Node2D = actors[key]
			actor.pose(actor.get_meta("role"), intro_time+key*.7, false, 0.0, 0.0)
	elif sim.phase == Watch.Phase.PLAY and not sim.paused and not sim.holding:
		if _skip_delta:
			_skip_delta = false
			return
		bank += minf(delta,.25) * speed
		while bank + 0.000001 >= Watch.STEP:
			bank -= Watch.STEP
			var fire_before := sim.fire
			sim.step()
			_consume_events()
			if sim.tick - _last_write >= 5*Watch.HZ:
				_save()
			if sim.phase != Watch.Phase.PLAY:
				hud.cancel_pointer()
				var medals_before: int = profile.data.medals.size()
				hud.new_medals = profile.settle(sim)
				if sim.phase == Watch.Phase.WON:
					hud.flash_time = 0
					hud.camp.open(hud)
					_save()
				else:
					hud.defeat_reason = Overlay.cause_of_defeat(sim.events,fire_before)
					if store and not store.finish():
						hud.note("未能保存结算")
				curtain.page()
				sound.ambience("camp")
				if sim.phase == Watch.Phase.LOST:
					sound.play_cue("defeat")
				if sim.phase == Watch.Phase.WON or profile.data.medals.size() > medals_before:
					sound.play_cue("stamp")
				print("NIGHTWATCH result=",Watch.Phase.keys()[sim.phase]," tick=",sim.tick," fire=",sim.fire," kills=",sim.kills," breaches=",sim.breaches)
				if sim.phase==Watch.Phase.WON:
					print("NIGHTWATCH rewards night=",sim.night," cards=",sim.card_choices()," relics=",sim.relic_choices()," gold=",sim.gold)
				break
		_sync_actors()
		hud.refresh(sim, speed, mute)
	if not settings.values.shake or sim.phase!=Watch.Phase.PLAY:
		if hud.position!=Vector2.ZERO:
			_shake(Vector2.ZERO)
	elif not sim.paused and not sim.holding:
		var age := (sim.tick-maxi(last_breach,_impact))*Watch.STEP+bank
		if age>=0 and age<SHAKE_SECONDS:
			_shake(Vector2(-4.5*cos(age*73),2*cos(age*95))*(1-age/SHAKE_SECONDS))
		elif hud.position!=Vector2.ZERO:
			_shake(Vector2.ZERO)
	queue_redraw()
	_foreground.queue_redraw()

func _sync_actors() -> void:
	_rank_foes()
	var alive := {}
	for u in sim.units:
		alive[u.id] = true
		if not actors.has(u.id):
			var fresh := Actor.new()
			var facing := (-1 if u.lane == 0 else 1) * (1 if u.kind == "guard" else -1)
			var factor := UNIT_SCALE*(1.24 if u.heavy and not u.boss else 1.0)
			fresh.base_scale = Vector2(factor * facing,factor)
			fresh.z_index = 1 if u.boss else 3 if u.kind=="guard" else 2
			add_child(fresh)
			actors[u.id] = fresh
		var a: Node2D = actors[u.id]
		a.position = _point(u,lerpf(u.previous, u.dist, clampf(bank / Watch.STEP,0,1)))
		if not u.boss and u.kind!="guard":
			a.z_index = 2 if a.position.y>460 else 1
		a.decorate(u.role,u.kind == "guard",u.ability,u.slow_until > sim.tick or u.root_until > sim.tick,
			u.secondary,u.code,u.cast_end>0,u.stage==2)
		a.pose(u.role, sim.tick * Watch.STEP + bank + u.id*.29, absf(u.dist-u.previous) > .01,
			maxf(0, 1.0-(sim.tick-1-u.swing + bank/Watch.STEP)/7.0),
			maxf(0, 1.0-(sim.tick-1-u.hurt + bank/Watch.STEP)/4.0))
	for key in actors.keys():
		if not alive.has(key):
			actors[key].queue_free()
			actors.erase(key)
	while not embers.is_empty() and sim.tick-int(embers[0].at)>=ASH_TICKS:
		embers.pop_front()
	while not flights.is_empty() and sim.tick-float(flights[0].at)>=FLIGHT_TICKS+LAND_TICKS:
		flights.pop_front()
	while not sparks.is_empty() and sim.tick - int(sparks[0].at) >= SPARK_FRAMES:
		sparks.pop_front()
	while not arrows.is_empty() and sim.tick - int(arrows[0].at) >= 8:
		arrows.pop_front()
	hud.vitals.clear()
	for u in sim.units:
		if u.invited:
			var marker: Vector2 = actors[u.id].position - Vector2(0,186 if u.heavy else 148)
			hud.vitals.append([marker,-1.0,false])
		if u.hp < u.max_hp and not u.boss:
			var pos: Vector2 = actors[u.id].position
			pos.y -= 218.0 if u.role==Cards.RAVEN or u.code=="h" else 153.0 if u.heavy or u.kind=="guard" else 124.0
			hud.vitals.append([pos,float(u.hp)/u.max_hp,u.kind == "guard"])

func _tower_x(tower: Watch.Tower) -> float:
	return (-1 if tower.lane == 0 else 1) * (164 + 128*tower.slot) * reach_scale

func _defences() -> void:
	for tower in sim.towers:
		var x := _tower_x(tower)
		draw_texture_rect(Mark.icon(sim.kind(tower.id)),Rect2(x-73,222,146,250),false)
		if not tower.ability.is_empty():
			var region: Rect2 = SEAMS[0 if tower.secondary.is_empty() else 1]
			draw_texture_rect_region(_fx_atlas,Rect2(Vector2(x,450)-region.size*.5,region.size),region)
			Mark.image(self,Mark.WEB if tower.ability == Cards.SPIDER else Mark.icon(tower.ability),
				Vector2(x,334),113 if tower.ability == Cards.SPIDER else 62)
		if not tower.secondary.is_empty():
			Mark.image(self,Mark.icon(tower.secondary),Vector2(x,413),56)
		for i in Watch.Cards.TOWER_HP:
			draw_rect(Rect2(x-28+19*i,215,18,8),Color("131225"))
			draw_rect(Rect2(x-27+19*i,216,16,6),Color("#ffdc93") if i<tower.hp else Color("#533544"))

func _trails() -> void:
	for arrow in arrows:
		var t := (sim.tick - int(arrow.at) + bank / Watch.STEP) / 8.0
		var tip := _target(arrow.unit,arrow.dist)
		var source := Vector2(tip.x-76,175)
		var volley: bool = arrow.tower == null and arrow.source == null
		if arrow.source != null:
			source = _target(arrow.source,arrow.source.dist)-Vector2(0,30)
		elif not volley:
			source = Vector2(_tower_x(arrow.tower),312)
		for index in (3 if volley else 1):
			var offset := Vector2((index-1)*25, (index%2)*15) if volley else Vector2.ZERO
			var head := source.lerp(tip,minf(1,.12+t*1.65)) + offset
			var tail := source.lerp(tip,maxf(0,t*1.4-.4)) + offset
			var tint := Color(1,.77,.33,1-t*t) if volley else Color(.53,.95,1,1-t*t)
			var axis := head-tail
			var length := axis.length()
			_foreground.draw_set_transform(tail,axis.angle())
			if length>0:
				_foreground.draw_texture_rect_region(_fx_atlas,Rect2(0,-7,length,14),TRAIL_REGION,tint)
			_foreground.draw_texture_rect_region(_fx_atlas,Rect2(length-6,-6,12,12),HEAD_REGION,Color(1,1,.84,1-t*t))
	if not arrows.is_empty():
		_foreground.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var clock := intro_time if sim.phase == Watch.Phase.READY else sim.tick*Watch.STEP + bank
	var intensity := .45 + .55 * sim.fire / Watch.FIRE_MAX
	var recoil := maxf(0,1.0-(sim.tick-last_breach+bank/Watch.STEP)/8)
	intensity *= 1-.46*recoil
	var glow := Color(1,.44,.11,.86*intensity)
	draw_texture_rect(HALO,Rect2(-204,10,408,408),false,glow)
	if sim.fire > 0:
		var fire_height := (132 + 5*sin(clock*5.1) + 4*cos(clock*9.6))*intensity
		draw_texture_rect(EMBER,Rect2(-65+sin(clock*6)*3+recoil*9*cos(clock*91),241-fire_height,130,fire_height),false,
			Color.WHITE.darkened(.57*recoil))
		for i in 22:
			var k := fposmod(i*.376+clock*(.38+i*.008),1.0)
			var p := Vector2(sin(i*13.7 + 3*k)*(25+k*32),217-117*k)
			draw_texture_rect_region(_fx_atlas,Rect2(p-Vector2(4,4),EMBER_REGION.size),EMBER_REGION,Color(1,.79,.34,1.0-k))
	if sim.phase == Watch.Phase.READY:
		_intro_decor.modulate.a = .92+.08*sin(intro_time*2.1)
	else:
		_defences()
	for u in sim.units:
		if u.kind!="guard" and actors.has(u.id):
			var feet: Vector2 = actors[u.id].position
			var area := Vector2(276,310) if u.boss else Vector2(194,180)
			draw_texture_rect(HALO,Rect2(feet-area*Vector2(.5,.86),area),false,Color("ff193cd9"))
			draw_texture_rect(HALO,Rect2(feet-Vector2(96,24),Vector2(192,44)),false,Color("ff072ea8"))
	for value in actors.values():
		var pos: Vector2 = value.position
		draw_texture_rect(SHADOW,Rect2(pos-Vector2(49,8),Vector2(98,16)),false)

func _draw_foreground() -> void:
	# Projectiles and embers travel above actors, below the HUD.
	_trails()
	_souls()
	for fx in sparks:
		var age := sim.tick - int(fx.at)
		var t := float(age)/SPARK_FRAMES
		var c: Color = fx.c
		c.a = 1-t
		var region := _spark_frames[age + (SPARK_FRAMES if fx.big else 0)]
		var top_left: Vector2 = fx.p + Vector2(0,32*t*t) - region.size*.5
		_foreground.draw_texture_rect_region(_fx_atlas,Rect2(top_left,region.size),region,c)
	for i in 2:
		var side := -1 if i == 0 else 1
		var pulse := (sim.tick-int(last_pulse[i]))/14.0
		if pulse < 1.0:
			var p := Vector2(side * (80 + pulse*Watch.REACH*reach_scale),441)
			_foreground.draw_texture_rect(HALO,Rect2(p-Vector2(144,144),Vector2(288,288)),false,Color(1,.65,.19,1-pulse))
			var arc := Rect2(p-Vector2(78 if i==0 else 0,71),PULSE_REGIONS[i].size)
			_foreground.draw_texture_rect_region(_fx_atlas,arc,PULSE_REGIONS[i],Color(1,.86,.38,1-pulse))
	var hurt := sim.tick-last_breach+bank/Watch.STEP
	if hurt<8:
		var tint := Color(.64,.015,.06,.84*(1-hurt/8))
		for i in 4:
			var half := hud.width*.5 if i%2==0 else 360.0
			var origin: Vector2 = hud.position+Vector2(0,360)+Vector2.UP.rotated(i*PI*.5)*(360 if i%2==0 else hud.width*.5)
			_foreground.draw_set_transform(origin,i*PI*.5)
			_foreground.draw_texture_rect_region(_fx_atlas,Rect2(-half,0,2*half,112),EDGE_REGION,tint)
		_foreground.draw_set_transform(Vector2.ZERO)

func _souls() -> void:
	var now := sim.tick+bank/Watch.STEP
	for fx in embers:
		for i in fx.count:
			var t := clampf((now-fx.at-i)/(ASH_TICKS-4),0,1)
			var p: Vector2 = fx.p.lerp(FIRE_CENTER,t)
			p.y -= (69+i*12)*sin(PI*t)
			var tint := Color("ffcc62") if i%2==0 else Color("ff6842")
			tint.a = minf(1,4*(1-t))
			_foreground.draw_texture_rect_region(_fx_atlas,Rect2(p-Vector2(24,24),Vector2(48,48)),GLOW_REGION,tint)
			_foreground.draw_texture_rect_region(_fx_atlas,Rect2(p-Vector2(10,10),Vector2(20,20)),HEAD_REGION,tint)
			_foreground.draw_texture_rect_region(_fx_atlas,Rect2(p-Vector2(4,4),Vector2(8,8)),HEAD_REGION,Color(1,1,.8,tint.a))
	for fx in flights:
		var age := now-float(fx.at)
		if age<=0:
			continue
		var end := Vector2((fx.side*2-1)*reach_scale*265,441)
		var tint := Color("a7ecff") if fx.deploy else Color("ffad54")
		if age<FLIGHT_TICKS:
			var t := age/FLIGHT_TICKS
			var p: Vector2 = fx.p.lerp(end,t)-Vector2(0,80*sin(t*PI))
			var trail: Vector2 = p-fx.p
			_foreground.draw_set_transform(p,trail.angle())
			_foreground.draw_texture_rect_region(_fx_atlas,Rect2(-trail.length(),-10,trail.length(),20),TRAIL_REGION,tint)
			_foreground.draw_set_transform(p,t*PI)
			_foreground.draw_rect(Rect2(-12,-16,24,32),tint)
			_foreground.draw_rect(Rect2(-10,-14,20,28),Color("182a40"))
			_foreground.draw_rect(Rect2(-5,-5,10,10),tint)
			_foreground.draw_set_transform(Vector2.ZERO)
		else:
			var t := minf(1,(age-FLIGHT_TICKS)/LAND_TICKS)
			var size := Vector2(180,89)*(.25+t)
			tint.a = 1-t
			_foreground.draw_texture_rect_region(_fx_atlas,Rect2(end-size*.5,size),RING_REGION,tint)
