extends Node2D
const Ink = preload("res://army/view/army_ink.gd")
const C = preload("res://army/data/config.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const RewardUI = preload("res://army/view/army_reward_ui.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Store = preload("res://army/sim/army_store.gd")
const Profile = preload("res://army/sim/army_profile.gd")
const Hub = preload("res://army/view/army_hub_ui.gd")
const Starters = preload("res://army/data/starters.gd")
const WorldUI = preload("res://army/view/army_world_ui.gd")
const MapUI = preload("res://army/view/army_map_ui.gd")
const PrepUI = preload("res://army/view/army_prep_ui.gd")
const BattleCity = preload("res://army/view/army_battle_city_ui.gd")
const Hud = preload("res://army/view/army_hud.gd")
const Sound = preload("res://army/view/army_sound.gd")
const Stage = preload("res://army/view/army_stage.gd")
const Actors = preload("res://army/view/army_actors.gd")
const RogueUI = preload("res://army/view/army_roguelike_ui.gd")
const Citadel = preload("res://army/view/army_citadel.gd")
const Units = preload("res://army/data/units.gd")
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
const HUB := "HUB"
const WORLD := "WORLD"
var world: WorldUI
var route := MapUI.new()
var migration_left := 0.0
var profile := Profile.new()
var profile_slot := "profile"
var hub := Hub.new()
var in_hub := true
var has_run := false
var archive_error := ""
var sync_pending := false
var replay := {}
var run := Campaign.new()
var battle: Battle:
	get: return run.battle
var prep: Dictionary:
	get: return run.d.city
var phase: String:
	get: return WORLD if world else (HUB if in_hub else run.d.phase)
var unfinished: bool:
	get: return has_run and run.d.phase in [PREP, BATTLE, Campaign.REWARD, Campaign.MAP]
var confirm_reset := false
var reward := RewardUI.new()
var styles := {}
var view := {}
var workshop := PrepUI.new()
var rogue := RogueUI.new()
var hud := Hud.new()
var sound := Sound.new()
var stage = Stage.new()
var city := BattleCity.new()
const DRAG_THRESHOLD := 16.0
const PAN_SECONDS := 0.22
var drag_started := false
var map_press := false
var pan_elapsed := PAN_SECONDS
var pan_from := 0.0
var pan_to := 0.0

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
	add_child(sound)
	add_child(stage)
	stage.show_behind_parent = true
	get_viewport().size_changed.connect(_resize)
	_resize()
	var archive := profile.load_profile(profile_slot)
	if archive.recovered:
		tell("已从备份恢复领主档案")
	elif not archive.ok and archive.reason != "missing":
		archive_error = "档案版本不兼容" if archive.reason == "incompatible" else "领主档案无法读取"
		archive_error += "，已保留原档"
	sound.muted = profile.d.get("muted", false)
	var saved := Store.load_run(slot)
	if saved.ok and run.restore(saved.snapshot):
		has_run = true
		sound.muted = saved.snapshot.get("muted", sound.muted)
		if saved.snapshot.get("prep_page") in ["forge","city","scout"]:
			workshop.page = saved.snapshot.prep_page
		if battle and battle.d.result != "":
			run.commit_battle_result()
		hud.menu = run.d.phase == BATTLE
		if saved.recovered:
			tell("已从备份恢复远征进度")
		if not archive_error:
			checkpoint()
	elif saved.reason != "missing":
		archive_error = "战局无法读取，已保留原档"
	refresh()
	_trace("ready")


func _trace(action: String) -> void:
	if OS.is_debug_build() and OS.has_feature("android"):
		print("ARMY_UI action=%s phase=%s tick=%d paused=%s legend=%s mode=%s result=%s" % [
			action, phase, view.get("tick", 0), phase == BATTLE and battle.paused,
			hud.legend, hud.mode, view.get("result", "")])
		if action in ["transition","ready","continue","home","recap","fuse","detach","claim","new"]:
			print("ARMY_META seed=%d starter=%s wave=%d gate=%d gold=%d mana=%d camps=%s cards=%d parts=%d creations=%d runs=%d medals=%s unlocked=%s" % [
				run.d.run_seed, run.d.starter_id, run.d.wave_index, prep.gate_hp, prep.gold, prep.mana,
				prep.barracks.map(func(b): return b.card_id), prep.cards.size(), prep.materials.size(),
				profile.d.creations.size(), profile.d.stats.total_runs, profile.d.medals, profile.d.unlocked_starters])
			if run.d.mode == Campaign.CHAPTER:
				print("ARMY_ROUTE phase=%s visited=%s step=%s next=%s plots=%s migration=%s" % [
					run.d.phase, run.d.visited_nodes, run.d.wave.stage_wave_key, run.available_next_nodes(),
					prep.plots, run.d.last_migration])
			if run.d.phase == Campaign.REWARD:
				print("ARMY_DRAFT choices=%s remains=%d picked=%s" % [
					run.d.reward.choices, run.d.reward.remains.size(), run.d.reward.picked])


func _resize() -> void:
	_cancel_press()
	width = get_viewport_rect().size.x
	stage.set_viewport_size(get_viewport_rect().size)
	regions.clear()
	queue_redraw()


func save_run() -> bool:
	if not has_run:
		return true
	if archive_error:
		tell(archive_error)
		return false
	var data := run.snapshot()
	data.muted = sound.muted
	data.prep_page = workshop.page
	if Store.save(data, slot):
		return true
	tell("未能保存进度")
	return false


# The first snapshot fixes the legacy ID and journals the action. Only the
# durable profile can acknowledge it. Replaying either snapshot is safe.
func checkpoint() -> bool:
	if not has_run:
		return true
	sync_pending = true
	if not save_run():
		return false
	var previous: Dictionary = run.d.meta_log.profile_receipt
	if unfinished:
		profile.sync_campaign_progress(run.d)
	else:
		profile.settle_campaign(run.d)
	if not profile.save(profile_slot):
		run.d.meta_log.profile_receipt = previous
		tell("档案未保存，请重试")
		return false
	sync_pending = not save_run()
	return not sync_pending


func wave_position(wave: Dictionary) -> String:
	if wave.get("node_id","classic") == "classic":
		return "第 %d/%d 波" % [wave.wave_index, Campaign.Waves.NAMES.size()]
	return "第 %d/%d 关 · %s · 波 %d/%d" % [
		wave.stage_index, wave.total_stages, wave.node_name, wave.stage_wave, wave.stage_waves]


func route_text(record: Dictionary) -> String:
	var names := PackedStringArray()
	for id in record.route:
		names.append(Campaign.Chapters.FOG_NODES[id].name)
	return " → ".join(names)


func _depart(record := {}, retry := false) -> void:
	if archive_error:
		tell(archive_error)
		return
	if sync_pending and not checkpoint():
		return
	if retry:
		if not run.retry():
			return
	elif record:
		if not run.start(record.seed, record.starter_id, record.chapter_id, RogueUI.lord(record),
				null, record.get("difficulty","normal")):
			return
	elif world == null:
		world = WorldUI.new()
		return
	elif not world.can_depart(self, world.selected) or not run.start(
			Campaign.pick_random_seed(run.d.run_seed), profile.d.selected_starter, "fog_valley",
			profile.d.selected_lord, null, profile.d.selected_difficulty):
		return
	world = null
	in_hub = false
	has_run = true
	hub = Hub.new()
	transition()


func _home() -> void:
	if not checkpoint():
		return
	workshop.modal = ""
	reward.modal = ""
	route.menu = false
	city.close()
	hub = Hub.new()
	in_hub = true
	_cancel_press()


func transition() -> void:
	_cancel_press()
	city.close()
	route = MapUI.new()
	migration_left = 0
	recycle_time = 0
	if phase == BATTLE:
		stage.set_camera_x(_limit(false))
	elif bound_battle:
		travel(false)
	accumulator = 0
	speed = 1
	workshop = PrepUI.new()
	rogue = RogueUI.new()
	rogue.expanded = phase == PREP and rogue.pending(self)
	reward = RewardUI.new()
	hud = Hud.new()
	message_time = 0
	regions.clear()
	if phase == BATTLE:
		next_sample_ms = Time.get_ticks_msec() + 1000
		sound.play("start")
	elif phase in [Campaign.REWARD, Campaign.CAMPAIGN_WIN, Campaign.CAMPAIGN_LOSS]:
		var won := phase != Campaign.CAMPAIGN_LOSS
		recycle_time = RECYCLE_SECONDS if won else 0.0
		sound.play("win" if won else "lose")
	checkpoint()
	refresh()
	_trace("transition")


# Only older art packs need this adapter. Stage mutates its own detached UI
# state for formation drawing. Orders and the HUD always see the real battle.
class StagePreview:
	const SHAPES := {"boss_alpha_wolf":"wolf","boss_broodmother":"enemy_spider",
		"boss_iron_colossus":"enemy_brute","boss_crypt_lich":"enemy_mage"}
	var source: Battle
	var events: Array:
		get: return source.events

	func _init(b: Battle) -> void:
		source = b

	func ui_state() -> Dictionary:
		var state := source.ui_state()
		for unit in state.units:
			if unit.kind in SHAPES and unit.kind not in Actors.ROWS:
				unit.kind = SHAPES[unit.kind]
		if "furnace" not in Citadel.KINDS:
			for b in state.city.buildings.values():
				if b.kind == "furnace":
					b.kind = "altar"
		return state

	func preview_summon(card: String, lane: int, x: float) -> Dictionary:
		return source.preview_summon(card,lane,x)


func _stage_source():
	var wave: Dictionary = view.wave
	if (wave.get("boss_name","") and wave.boss_kind not in Actors.ROWS) or \
			("furnace" not in Citadel.KINDS and "furnace" in view.city.blueprints):
		return StagePreview.new(battle)
	return battle


func refresh(sync_stage := true) -> void:
	stage.visible = phase == BATTLE or recycle_time > 0
	if phase == BATTLE:
		view = battle.ui_state()
		if battle != bound_battle:
			bound_battle = battle
			stage.bind(_stage_source())
		if sync_stage:
			stage.tick_visual(0.0, battle.paused)
		stage.set_overlay(hud.overlay(self))
	elif recycle_time == 0 and bound_battle:
		bound_battle = null
		stage.bind(null)
	queue_redraw()


func _cancel_press() -> void:
	finger = -1
	pressed = ""
	map_press = false
	drag_started = false
	pan_elapsed = PAN_SECONDS


func interrupt() -> void:
	_cancel_press()
	if in_hub:
		return
	city.close()
	if phase == BATTLE:
		battle.paused = true
		hud.menu = true
		hud.legend = false
		hud.cancel()
		regions.clear()
		refresh()
		_trace("background")
	if sync_pending:
		checkpoint()
	else:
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
	_cancel_press()
	if confirm_reset:
		confirm_reset = false
		replay = {}
	elif world:
		world = null
	elif migration_left > 0:
		migration_left = 0
	elif phase == Campaign.MAP:
		if route.menu:
			route.menu = false
		else:
			_home()
	elif in_hub:
		if not hub.back():
			get_tree().quit()
	elif phase == BATTLE:
		if hud.legend:
			hud.close_legend(battle)
		elif hud.menu:
			hud.menu = false
		elif city.open():
			city.close()
		elif hud.mode != "" or hud.lane >= 0:
			hud.cancel()
			hud.lane = -1
		else:
			interrupt()
	elif recycle_time > 0:
		recycle_time = 0.0
	elif phase == PREP:
		if not rogue.back() and not workshop.back():
			workshop.modal = "menu"
	elif not reward.back():
		reward.modal = "menu"
	regions.clear()
	refresh()
	_trace("back")


func _process(delta: float) -> void:
	if pan_elapsed < PAN_SECONDS:
		pan_elapsed = minf(PAN_SECONDS, pan_elapsed + delta)
		stage.set_camera_x(lerpf(pan_from, pan_to, smoothstep(0, PAN_SECONDS, pan_elapsed)))
		if phase == BATTLE:
			stage.set_overlay(hud.overlay(self))
		queue_redraw()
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
	if migration_left > 0:
		migration_left = maxf(0, migration_left - delta)
		if migration_left == 0:
			_cancel_press()
			regions.clear()
		queue_redraw()
		return
	if phase == Campaign.MAP and not route.menu and not confirm_reset:
		route.pulse += delta
		queue_redraw()
	if phase != BATTLE:
		return
	if is_in_city():
		hud.pulse += delta
		if view.lanes[0].danger.level == 2 or view.lanes[1].danger.level == 2:
			queue_redraw()
	var eff := Battle.effective_speed(speed, is_in_city(), battle.paused or hud.legend)
	if eff == 0:
		return
	if OS.is_debug_build() and OS.has_feature("android") and Time.get_ticks_msec() >= next_sample_ms:
		next_sample_ms = Time.get_ticks_msec() + 1000
		print("ARMY_PERF tick=%d fps=%d draws=%d" % [view.tick, Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	hud.enrage_left = maxf(0,hud.enrage_left-delta)
	accumulator += delta * eff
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
			if event.type == "boss_enrage":
				hud.enrage_left = Hud.ENRAGE_SECONDS
			if event.type == "wave_end":
				view = battle.ui_state()
				stage.set_overlay({})
				if run.commit_battle_result():
					transition()
				return
	if stepped:
		sound.consume(events)
		refresh(false)
	stage.tick_visual(delta * eff, battle.paused)


func _limit(left: bool) -> float:
	return stage.min_camera_x() if left else stage.max_camera_x()


func _camera() -> float:
	return stage.camera_x()


func is_in_city() -> bool:
	return stage.in_city()


func travel(left: bool) -> void:
	city.close()
	pan_from = _camera()
	pan_to = _limit(left)
	pan_elapsed = 0


func pick(pos: Vector2) -> int:
	return -1 if world_x(pos) < C.DROP_MIN else stage.pick_lane(pos - stage.position)


func world_x(pos: Vector2) -> float:
	return stage.screen_to_world(pos - stage.position).x


func pick_city_slot(pos: Vector2) -> Dictionary:
	return stage.pick_city_slot(pos)


func _ground(pos: Vector2) -> void:
	if hud.menu or hud.legend:
		hud.act(self, "ground", pos)
		return
	if hud.mode in ["summon", "flag"] and world_x(pos) < C.DROP_MIN:
		return
	if hud.mode == "":
		var item := pick_city_slot(pos)
		if item:
			city.select(item)
			return
		if city.open():
			city.close()
			return
	hud.act(self, "ground", pos)


func hit(pos: Vector2) -> String:
	for key in regions:
		if regions[key].has_point(pos):
			return key
	if phase == BATTLE and not (hud.legend or hud.menu or confirm_reset):
		if pos.y < 74 or pos.y >= Hud.TRAY_Y or city.bounds.has_point(pos) or hud.transfer_rect.has_point(pos):
			return "blocked"
	return "ground"


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.is_pressed() and not e.echo and e.keycode == KEY_ESCAPE:
		# Android already delivers its Back key via WM_GO_BACK_REQUEST.
		if not OS.has_feature("android"):
			back()
		return
	if e is InputEventMouseMotion or e is InputEventScreenDrag:
		if (e is InputEventScreenDrag and e.index != finger) or (e is InputEventMouseMotion and finger >= 0):
			return
		var last := pointer
		pointer = e.position
		if finger != -1 and (drag_started or origin.distance_to(pointer) > DRAG_THRESHOLD):
			if not drag_started:
				last = origin
			drag_started = true
			if map_press:
				city.close()
				var dx := pointer.x - last.x
				stage.pan_camera_by_screen_dx(dx)
				stage.set_overlay(hud.overlay(self))
		elif phase == BATTLE and hud.mode != "":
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
		drag_started = false
		map_press = phase == BATTLE and pressed == "ground" and not (confirm_reset or hud.legend or hud.menu)
		if map_press:
			pan_elapsed = PAN_SECONDS
		if phase == BATTLE and hud.mode != "":
			stage.set_overlay(hud.overlay(self))
		queue_redraw()
	elif not e.pressed and finger == id:
		finger = -1
		pointer = e.position
		var action := hit(pointer)
		if not e.canceled and not drag_started and action != "blocked" and action == pressed and origin.distance_to(pointer) <= DRAG_THRESHOLD:
			activate(action, pointer)
		pressed = ""
		map_press = false
		drag_started = false
		queue_redraw()


func _choose_route(action: String) -> void:
	if action == "menu":
		route.menu = true
	elif action == "close":
		route.menu = false
	elif action.begins_with("node/"):
		route.select(self, action.get_slice("/",1))
	elif action == "migrate" and route.preview:
		if sync_pending and not checkpoint():
			return
		var choice := run.choose_node(route.preview.node.id)
		if choice.ok:
			# transition journals the new PREP before the skippable visual.
			transition()
			migration_left = MapUI.SECONDS
			sound.play("start")
		else:
			tell(choice.reason)


func activate(action: String, pos: Vector2) -> void:
	if regions.is_empty():
		return
	if action != "ground":
		sound.play("click")
	if action == "save_again":
		if checkpoint():
			message_time = 0
	elif migration_left > 0:
		migration_left = 0
	elif world:
		if action == "embark":
			_depart()
		elif action == "close":
			world = null
		elif action.begins_with("difficulty/"):
			world.difficulty(self,action.get_slice("/",1))
		elif action.begins_with("chapter/"):
			world.selected = action.get_slice("/",1)
	elif recycle_time > 0:
		recycle_time = 0
	elif confirm_reset:
		if action == "new":
			_depart(replay)
		replay = {}
		confirm_reset = false
	elif action == "home":
		_home()
	elif action in ["continue", "recap"]:
		in_hub = false
	elif action == "restart":
		confirm_reset = true
	elif action in ["again","depart"]:
		_depart()
	elif action == "retry":
		_depart({},true)
	elif action.begins_with("replay/"):
		var record: Dictionary = profile.d.runs[int(action.get_slice("/",1))]
		if unfinished:
			replay = record
			confirm_reset = true
		else:
			_depart(record)
	elif action == "exit":
		if in_hub or checkpoint():
			get_tree().quit()
	elif action == "mute":
		sound.toggle()
		if not archive_error:
			if has_run:
				save_run()
			else:
				profile.d.muted = sound.muted
				if not profile.save(profile_slot):
					tell("静音设置未保存")
	elif in_hub:
		hub.act(self, action)
	elif phase == Campaign.MAP:
		_choose_route(action)
	elif action.begins_with("rogue/"):
		if rogue.act(self,action):
			checkpoint()
	elif phase == PREP:
		if action == "start" and prep.barracks.all(func(b): return b.card_id == ""):
			workshop.modal = "empty"
		elif (action == "start" or (action == "force_start" and workshop.modal == "empty")) and run.start_battle():
			transition()
		elif workshop.act(self, action):
			checkpoint()
	elif phase == BATTLE:
		var changed := false
		if action == "ground":
			_ground(pos)
		elif action.begins_with("city/"):
			changed = city.act(self, action)
		else:
			if action not in ["speed","mute","help","resume"]:
				city.close()
			hud.act(self, action, pos)
		if changed or battle.paused:
			save_run()
	elif reward.act(self, action):
		if phase in [PREP, Campaign.MAP]:
			transition()
		else:
			checkpoint()
	regions.clear()
	refresh()
	_trace(action)


func blood_tag(p: Vector2) -> void:
	hud._plate(self,Rect2(p-Vector2(36,16),Vector2(72,32)),Color("411421"),Color("af5653"))
	label("血月",p.x,p.y,18,RED,true)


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
	if not in_hub and phase not in [BATTLE, WORLD, Campaign.MAP] and migration_left <= 0:
		draw_texture_rect(VALLEY, Rect2(0, 0, width, 720), false)
		draw_rect(Rect2(0, 0, width, 720), Color("060c1abc"))
	if world:
		world.draw(self)
	elif migration_left > 0:
		route.migration(self, 1.0 - migration_left / MapUI.SECONDS)
	elif in_hub:
		hub.draw(self)
	elif phase == Campaign.MAP:
		route.draw(self)
	elif phase == PREP:
		workshop.draw(self)
	elif phase == BATTLE:
		hud.draw(self)
	else:
		reward.draw(self)
	if sync_pending and phase in [Campaign.MAP, PREP] and not archive_error:
		dialog(448, 214)
		label("远征进度未保存",width/2,321,24,RED,true)
		button("save_again",Rect2(width/2-126,375,252,58),"重试保存","gold",22)
	if confirm_reset:
		dialog(590, 266)
		label("重开将覆盖本局进度", width/2, 297, 28, RED, true)
		if replay.get("difficulty","normal") == "blood_moon":
			blood_tag(Vector2(width/2+209,297))
		var id: String = replay.starter_id if replay else profile.d.selected_starter
		var lord_id: String = RogueUI.lord(replay) if replay else profile.d.selected_lord
		label("%s  ·  %s  ·  "%[RogueUI.Lords.DEFS[lord_id].name,Starters.DEF[id].name] +
			("种子 %d"%replay.seed if replay else "新种子"), width/2, 348, 20)
		button("cancel", Rect2(width/2-235,386,212,58), "取消")
		button("new", Rect2(width/2+23,386,212,58), "同种子再战" if replay else "开始新局", "gold")
	if message_time > 0 and not (phase == BATTLE and hud.mode == "summon" and pick(pointer) >= 0):
		var y := 546 if phase == BATTLE and not hud.menu else 95
		if phase == BATTLE and hud.mode == "transfer":
			y = 164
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
	dialog(442,480)
	label("雾谷远征", width/2, 175, 32, GOLD, true)
	for i in 5:
		button(["close","home","mute","exit","restart"][i], Rect2(width/2-160,222+i*70,320,54),
			["继续","返回主城","开声" if sound.muted else "静音","保存退出","重开本局"][i], "gold" if i == 0 else "")


func sigil(p: Vector2, radius: float, tint: Color) -> void:
	glow(p, radius*3.6, Color(tint, 0.23))
	for r in [radius*0.81,radius*0.94,radius]:
		draw_arc(p,r,0,TAU,96,Color(tint,0.41),1.4,true)
	for i in 32:
		var dir := Vector2.from_angle(i*TAU/32)
		draw_line(p+dir*radius*0.81,p+dir*radius*0.93,Color(tint,0.48),1.2,true)
		if not i%4:
			hud._gem(self,p+dir*radius,6,tint)


func _draw_portrait(canvas, kind: String, organs: Array, rect: Rect2, enemy := false, silhouette := false) -> void:
	if kind in Units.STAGE_BOSSES and kind not in Actors.ROWS:
		# Etched mask, with a different outline for each unavailable portrait.
		var tone := EDGE if silhouette else RED
		var bone := Color("182437") if silhouette else Color("c09d80")
		var span := minf(rect.size.x,rect.size.y)
		canvas.draw_set_transform(rect.get_center(),0,Vector2.ONE*span/100.0)
		canvas.draw_circle(Vector2.ZERO,39,INK)
		canvas.draw_arc(Vector2.ZERO,39,0,TAU,48,tone,1.4,true)
		for sign_x in [-1,1]:
			var side := Vector2(sign_x,1)
			match kind:
				"boss_alpha_wolf":
					Ink.fill(canvas,[side*Vector2(30,-40),side*Vector2(26,13),Vector2(0,34),Vector2(0,-14)],bone)
					Ink.fill(canvas,[side*Vector2(19,-11),side*Vector2(28,-29),side*Vector2(22,-7)],INK)
				"boss_broodmother":
					for i in 3:
						Ink.polyline(canvas,[Vector2.ZERO,side*Vector2(31,-22+17*i),side*Vector2(46,-10+20*i)],bone,4,true)
					canvas.draw_circle(Vector2(0,-8),20,bone)
					Ink.fill(canvas,[Vector2.ZERO,side*Vector2(18,7),side*Vector2(9,30)],bone)
				"boss_iron_colossus":
					Ink.fill(canvas,[Vector2(0,-33),side*Vector2(26,-19),side*Vector2(32,19),Vector2(0,31)],bone)
					for i in 3:
						Ink.line(canvas,side*Vector2(5,8+i*5),side*Vector2(18,6+i*5),INK,2,true)
				"boss_crypt_lich":
					Ink.fill(canvas,[Vector2(0,-41),side*Vector2(19,-15),side*Vector2(33,30),Vector2(0,19)],bone)
					Ink.line(canvas,side*Vector2(19,-12),side*Vector2(30,-26),tone,3,true)
			Ink.fill(canvas,[side*Vector2(2,0),side*Vector2(22,-8),side*Vector2(15,5)],INK)
			if not silhouette:
				canvas.draw_circle(side*Vector2(12,0),2.6,tone)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	Actors.draw_portrait(canvas, kind, organs, rect, enemy, silhouette)


func _draw_organ_badge(canvas, organ_id: String, rect: Rect2, silhouette := false) -> void:
	Actors.draw_organ_icon(canvas, organ_id, rect, silhouette)
