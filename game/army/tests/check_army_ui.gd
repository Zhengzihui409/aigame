extends SceneTree
## Run with a window for PNG evidence. Headless runs exercise the same input routes.
const Main = preload("res://army/view/army_main.gd")
const Scene = preload("res://army.tscn")
const B = preload("res://army/sim/army_battle.gd")
const C = preload("res://army/data/config.gd")
const Store = preload("res://army/sim/army_store.gd")
var u: Main
var checks := 0
var failures := 0
var slot := ""
var out := ""
var screen := 0
var renders := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, desc: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", screen, " ", desc)


func frame() -> void:
	await process_frame
	await process_frame


func mount() -> void:
	u = Scene.instantiate()
	u.slot = slot
	root.add_child(u)
	u.set_process(false)
	await frame()


func shot(title: String) -> void:
	await frame()
	if renders:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size() == Vector2i(screen, 720), "actual resolution")
		check(image.save_png(out.path_join("%d-%s.png" % [screen, title])) == OK, title)


func point(route: int, x: float) -> Vector2:
	return u.stage.world_to_screen(Vector2(x, C.LANE_Y[route]))


func tap(p: Vector2, touch := false) -> void:
	for down in [true, false]:
		var e: InputEvent
		if touch:
			e = InputEventScreenTouch.new()
			e.index = 0
		else:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.pressed = down
		root.push_input(e, true)
	await frame()


func click(key: String, touch := false) -> void:
	await frame()
	check(u.regions.has(key), "button " + key)
	if u.regions.has(key):
		var pos: Vector2 = u.regions[key].get_center()
		check(u.hit(pos) == key, "unobstructed " + key)
		await tap(pos, touch)


func advance(seconds: float) -> void:
	# Clock advances only through the real accumulator. Small steps also exercise the visual contract.
	var n := roundi(seconds * C.TICK_HZ)
	for i in n:
		if u.phase != Main.BATTLE:
			break
		u._process(C.STEP)
	await frame()


func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	if out == "":
		out = ProjectSettings.globalize_path("res://../build/verify-army-ui")
	DirAccess.make_dir_recursive_absolute(out)
	for width in [1280, 1600]:
		screen = width
		slot = "ui_%d_%d" % [OS.get_process_id(), width]
		root.size = Vector2i(width, 720)
		await frame()
		await exercise()
		u.free()
		for prefix in [slot, slot + "_previous"]:
			for suffix in ["", ".bak", ".bad", ".tmp"]:
				var path: String = Store.PREFIX + prefix + ".save" + suffix
				if FileAccess.file_exists(path):
					DirAccess.remove_absolute(path)
	print("ARMY_UI checks=", checks, " failures=", failures, " rendered=", renders)
	quit(int(failures > 0))


func exercise() -> void:
	await mount()
	check(u.phase == Main.PREP and u.width == screen, "prep size")
	await shot("01-prep")
	await click("scout", true)
	check(u.workshop.modal == "scout" and not u.regions.has("start"), "modal isolation")
	await shot("02-scout")
	await click("close")
	await click("lane/0/1")
	check(u.prep.barracks[0].lane == 1, "main lane")
	await click("lane/0/0")
	await click("take/0")
	check(u.prep.barracks[0].card_id == "", "inventory")
	await click("info/s1")
	await click("assign/0")
	await click("select/s1")
	await click("select/p2")
	check(u.workshop.base == "s1" and u.workshop.mat == "p2", "two selections")
	await shot("03-web")
	await click("swap")
	check(u.workshop.base == "p2", "swapped")
	await shot("04-bone")
	await click("cancel")
	check(u.prep.cards.size() == 2 and u.workshop.base == "", "cancel without loss")
	await click("fill1")
	await click("choose/s1")
	await click("fill0")
	await click("choose/p2")
	check(u.workshop.base == "p2" and u.workshop.mat == "s1", "manual reverse selection")
	await click("cancel")
	await click("preview")
	await click("swap")
	await click("fuse")
	check(u.prep.barracks[0].card_id == "" and u.prep.barracks[1].card_id == "c3", "bone spider in place")
	await click("info/c3")
	await click("detach/bone_marrow")
	check(u.prep.mana == 31 and u.prep.materials.size() == 1, "detach")
	await click("preview")
	await click("fuse")
	check(u.prep.materials.is_empty() and u.prep.cards.size() == 1, "reuse graft")
	await click("reset")
	await click("start")
	check(u.phase == Main.BATTLE, "start")
	await click("command/HOLD")
	check(u.hud.lane == -1 and u.view.lanes[0].command == B.ATTACK, "no implicit order")
	await click("tab/0", true)
	await click("tab/1", true)
	check(u.hud.lane == 1, "tray switches lane")
	await click("lane/1")
	check(u.hud.lane == -1, "badge collapses selection")
	await click("speed")
	await advance(0.5)
	check(u.view.tick == 20, "2x")
	await click("speed")
	await click("mute")
	check(u.sound.muted, "mute")
	await click("lane/0")
	await click("command/RETREAT")
	check(u.view.lanes[0].command == B.RETREAT and u.view.lanes[1].command == B.HOLD, "independent lanes")
	await click("flag")
	await tap(point(1, 180))
	check(u.view.lanes[0].hold_x == C.NEAR_END, "reject other lane flag")
	await tap(point(0, 180), true)
	check(absf(u.view.lanes[0].hold_x - 180) < 0.1 and u.view.lanes[0].command == B.HOLD, "hold flag")
	await click("command/ATTACK")
	await advance(12)
	await shot("05-command")
	check(not u.stage._overlay.show_world_bars, "no duplicate health bars")
	await click("help", true)
	var before_help := u.battle.state_hash()
	await advance(1)
	await tap(Vector2(screen / 2.0, 200), true)
	check(u.hud.legend and u.battle.paused and not u.regions.has("transfer") and
		before_help == u.battle.state_hash(), "modal blocks commands and clock")
	await shot("11-legend")
	await tap(Vector2(35, 250), true)
	check(not u.hud.legend and not u.battle.paused, "outside restores clock")
	await click("help")
	await click("help")
	check(not u.hud.legend and not u.battle.paused, "toggle legend")
	await click("transfer")
	await shot("06-transfer")
	await click("cancel")
	await click("summon/s1")
	var motion := InputEventMouseMotion.new()
	motion.position = point(0, 275)
	root.push_input(motion, true)
	check(u.battle.preview_summon("s1", 0, 275).ok, "midpoint available")
	await shot("07-summon")
	await click("help")
	await click("dismiss")
	check(u.hud.summon == "s1" and not u.battle.paused, "keep summons after reading")
	await tap(point(1, 870))
	check(u.view.reserved == 0 and u.hud.mode == "summon", "invalid target")
	await tap(Vector2(screen * 0.75, 350))
	check(u.hud.mode == "", "blank cancel")
	await click("summon/s1")
	await tap(point(0, 275))
	check(u.view.reserved == 10, "reserved")
	await click("pause")
	check(u.battle.paused and u.hud.menu, "pause")
	await shot("08-pause")
	await click("observe")
	await click("help")
	u.back()
	await frame()
	check(not u.hud.legend and u.battle.paused and not u.hud.menu, "back preserves manual pause")
	await click("transfer")
	check(not u.regions["resume"].intersects(u.regions["ratio/all"]), "paused transfer clear of resume")
	await click("cancel")
	await shot("10-reserved")
	await tap(point(1, 190))
	await click("command/HOLD")
	var tick: int = u.view.tick
	await advance(1)
	check(tick == u.view.tick and u.view.lanes[1].command == B.HOLD, "paused command")
	await click("summon/p2")
	await tap(point(1, 165))
	check(u.view.reserved == 20, "paused reservation")
	await shot("12-instant")
	await click("help")
	u.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frame()
	check(u.hud.menu and not u.hud.legend, "background replaces legend")
	var digest := u.battle.state_hash()
	u.free()
	await mount()
	check(u.battle.paused and u.battle.state_hash() == digest and u.hud.menu, "restore frozen snapshot")
	await click("resume")
	await advance(2.1)
	check(u.view.reserved == 0 and u.view.summary.mana_spent == 20, "land once")
	await click("pause")
	await click("restart")
	check(Store.load_run(slot + "_previous").ok and u.view.tick == 0, "archive and restart")
	await click("lane/0")
	await click("transfer")
	check(not u.regions.has("ratio/third"), "no troops disabled")
	await click("cancel")
	for key in ["third", "half", "all"]:
		await advance(6.1)
		await click("transfer")
		var p := u.battle.preview_transfer(0, key)
		await click("ratio/" + key)
		var moved := 0
		for unit in u.view.units:
			if unit.to_lane == 1 and unit.uid in p.uids:
				moved += 1
		check(moved > 0 and moved == p.count, "transfer " + key)
	await click("pause")
	await click("restart")
	for i in 3:
		await click("summon/s1")
		await tap(point(1, 170))
	await click("summon/s1")
	check(u.view.reserved == 30 and u.message == "可用灵力不足", "insufficient")
	u.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	u.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(u.hud.menu and u.battle.paused, "duplicate back keeps menu")
	await click("reset")
	await click("start")
	await advance(55)
	check(u.phase == Main.RESULT and u.view.result == B.VICTORY_BREACH, "breach")
	check(u.view.summary.gate_hp == C.GATE_HP, "split formation keeps wolves off the gate")
	check(u.view.summary.recycle.has("received"), "receipt")
	if u.stage:
		var digest_after := u.battle.state_hash()
		u._process(0.42)
		await shot("13-recycle")
		await click("skip")
		check(u.battle.state_hash() == digest_after, "skip without new settlement")
	await shot("09-result")
	await click("again")
	await click("lane/1")
	await click("command/HOLD")
	await advance(29)
	await click("lane/0")
	await click("transfer")
	await click("ratio/half")
	await advance(6)
	await click("command/HOLD")
	await advance(26)
	check(not u.view.window_open and u.phase == Main.BATTLE, "tail")
	await advance(25)
	check(u.view.result == B.VICTORY_DEFEND, "defend")
	if u.stage:
		u._process(1.9)
		await frame()
		check(u.recycle_time == 0 and not u.stage.visible, "recycle finished")
	await click("prep")
	await click("preview")
	await click("fuse")
	await click("start")
	await click("lane/1")
	await click("command/HOLD")
	await advance(35)
	await click("lane/0")
	await click("command/HOLD")
	await advance(25)
	check(u.view.result == B.DEFEAT and u.view.summary.recycle.is_empty(), "defeat")
	await click("again")
	await click("pause")
	await click("prep")
	check(u.phase == Main.PREP and u.prep.cards.size() == 1 and u.prep.mana == 35, "back to original lineup")
