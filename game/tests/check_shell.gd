extends SceneTree
## Exercise the complete input stack and journal, using an isolated player directory.
const Night = preload("res://view/night.gd")
const Watch = preload("res://sim/watch.gd")
const Profile = preload("res://data/profile.gd")
const Settings = preload("res://data/settings.gd")
const Store = preload("res://platform/run_store.gd")
var night: Night
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func touch(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = night.hud.to_global(point)
		event.pressed = down
		root.push_input(event,true)

func tap(key: String) -> void:
	check(night.hud.boxes.has(key),"missing "+key)
	if night.hud.boxes.has(key):
		touch(night.hud.boxes[key].get_center())

func escape() -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event,true)

func shot(label: String) -> void:
	if "--visual" not in OS.get_cmdline_user_args(): return
	night.curtain.advance(.2)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://../build/verify-shell")
	DirAccess.make_dir_recursive_absolute(path)
	check(image.save_png(path.path_join("%dx%d-%s.png"%[image.get_width(),image.get_height(),label]))==OK,label)

func run() -> void:
	var dir := OS.get_user_data_dir().path_join("shell_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	var archive := dir.path_join("profile.json")
	var prefs := dir.path_join("settings.json")
	night = Night.new()
	root.add_child(night)
	night.set_process(false)
	night.profile = Profile.new(archive)
	night.settings = Settings.new(prefs)
	night.store = Store.new(dir.path_join("run"))
	night._apply_settings(false)
	var ui := night.hud
	var previous := Watch.new()
	previous.campaign(1785)
	night.profile.begin_run(1785,true)
	for ability in ["spider","guard","bone"]:
		night.profile.record_fusion("tower",ability)
	previous.begin_night()
	while previous.phase == Watch.Phase.PLAY and previous.tick<3600:
		previous.step()
	check(previous.phase==Watch.Phase.LOST,"history fixture")
	night.profile.settle(previous)
	previous.prepare(1214)
	check(night.store.save(previous.dump_state()),"existing trial")
	night._read_continue()
	tap("codex")
	check(not ui.codex.visible and not night.curtain.visible,"logo absorbs just the skip")
	await shot("home")
	tap("codex")
	check(ui.codex.visible and night.sound._voices[0].stream==night.sound._bank.page,"open archive")
	await shot("wall")
	tap("entry:tower/spider")
	check(ui.codex.detail=="tower/spider","recipe")
	escape()
	check(ui.codex.visible and ui.codex.detail=="","dismiss detail")
	escape()
	check(ui.boxes.has("load") and night.curtain.visible,"fade home")
	tap("codex")
	tap("section:2")
	tap("replay:0")
	escape()
	check(ui.codex.visible and night.store.load_latest().run_seed==1214,"cancel overwrite")
	tap("replay:0")
	tap("confirm")
	var s := night.sim
	check(s.phase==Watch.Phase.PREP and s.is_campaign and s.run_seed==1785,"confirmed replay")
	check(night.store.load_latest().run_seed==1785,"replaced trial")
	tap("begin")
	check(night.sound._voices[0].stream==night.sound._bank.bell,"bell")
	var card := ui.hand_boxes[0].get_center()
	touch(card)
	check(not night.curtain.visible and ui.held<0,"title skip")
	touch(card)
	check(s.holding and s.tick==0,"immediate pick")
	escape()
	tap("pause")
	var before := s.snapshot()
	tap("settings")
	tap("music:-10")
	tap("effects:-10")
	tap("muted")
	check(night.sound._silent(),"mute")
	tap("muted")
	check(is_equal_approx(night.sound._bgm_volume,.5) and is_equal_approx(night.sound._sfx_volume,.9),"two gains")
	tap("reset_profile")
	escape()
	check(ui.settings_panel.opened and Profile.new(archive).data.history.size()==1,"cancel reset")
	escape()
	check(s.paused and ui.boxes.has("resume") and s.snapshot()==before,"back to pause")
	tap("book")
	escape()
	check(s.paused and ui.boxes.has("resume") and not ui.show_book,"back from relics")
	tap("restart")
	escape()
	check(s.paused and not ui.confirm_restart,"cancel restart")
	tap("resume")
	for i in 800:
		night._process(.25)
		if s.phase!=Watch.Phase.PLAY: break
	var rows: Array = Profile.new(archive).data.history
	check(s.phase==Watch.Phase.LOST and rows.size()==2 and rows[0].seed==1785 and not rows[0].won,"persistent loss")
	check(night.sound._voices[0].stream==night.sound._bank.defeat,"defeat")
	tap("home")
	tap("settings")
	await shot("settings")
	tap("reset_profile")
	check(ui.boxes.size()==2 and Profile.new(archive).data.history.size()==2,"reset confirmation")
	tap("erase")
	var cleared := Profile.new(archive)
	check(FileAccess.file_exists(archive) and not cleared.recovered and not cleared.failed,"valid reset file")
	check(night.profile.data==Profile.EMPTY,"archive reset in memory")
	for key in Profile.EMPTY:
		check(cleared.data[key]==Profile.EMPTY[key],"archive reset on disk "+key)
	check(Settings.new(prefs).values.music==50 and ui.flash_time>0,"keep settings and show feedback")
	escape()
	tap("prepare")
	escape()
	check(ui.boxes.has("codex"),"departure back")
	escape()
	check(night._exit_until>0,"first Esc arms exit")
	night.queue_free()
	await create_timer(.35).timeout
	for name in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	print("SHELL_TESTS failures=",failures)
	quit(1 if failures else 0)
