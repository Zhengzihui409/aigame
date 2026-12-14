extends SceneTree
## Runs with a private journal and preferences. Add -- --visual to capture the UI.
const Settings = preload("res://data/settings.gd")
const Night = preload("res://view/night.gd")
const Store = preload("res://platform/run_store.gd")
var base := "user://qa-settings-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
var night: Night
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func persistence() -> void:
	var path := base+".json"
	var settings := Settings.new(path)
	var v := settings.values
	check(v.shake and v.auto_pause and not v.muted and not v.remember_speed and v.speed==1,"defaults")
	v.muted = true
	v.music = 0
	v.effects = 90
	v.speed = 2
	v.remember_speed = true
	v.tutorial_seen = true
	check(settings.save(),"write")
	check(JSON.parse_string(FileAccess.get_file_as_string(path)).schema_version==1,"version")
	check(Settings.new(path).values==v,"round trip")
	for bad in ["{", "[]", "{}", '{"schema_version":"1"}', '{"schema_version":2}', '{"schema_version":1,"effects":101}',
			'{"schema_version":1,"speed":1.5}', '{"schema_version":1,"shake":"no"}']:
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		var recovered := Settings.new(path)
		check(recovered.values==Settings.DEFAULTS,"fallback")
		check(FileAccess.get_file_as_string(path+".bak")==bad,"preserve corrupt data")
		check(recovered.save() and Settings.new(path).values==Settings.DEFAULTS,"save after recovery")

func tap(key: String) -> void:
	var ui := night.hud
	check(ui.boxes.has(key),"button "+key)
	if not ui.boxes.has(key): return
	var r: Rect2 = ui.boxes[key]
	check(Rect2(-ui.width*.5,0,ui.width,720).encloses(r),"fits "+key)
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = ui.to_global(r.get_center())
		event.pressed = down
		ui._input(event)

func shot(label: String) -> void:
	night.curtain.advance(.2)
	if "--visual" not in OS.get_cmdline_user_args():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://../build/verify-g1")
	DirAccess.make_dir_recursive_absolute(path)
	var size := image.get_size()
	check(size.y==720 and size.x in [1280,1600],"resolution")
	check(image.save_png(path.path_join("%dx%d-%s.png"%[size.x,size.y,label]))==OK,label)

func run() -> void:
	persistence()
	night = Night.new()
	root.add_child(night)
	night.set_process(false)
	night.settings = Settings.new(base+".json")
	night.curtain.skip()
	for i in 10: night.sound._process(.05)
	night._apply_settings(false)
	check(night.sound._beds.camp.playing and is_equal_approx(night.sound._beds.camp.volume_linear,.6),"music")
	night.store = Store.new(base)
	night._read_continue()
	var ui := night.hud
	await process_frame
	await shot("home")
	check(not ui.boxes.has("load") and not ui.boxes.has("seeds"),"clean title")
	tap("codex")
	check(ui.codex.visible,"open codex")
	tap("back")
	tap("prepare")
	await shot("expedition")
	tap("seeds")
	await shot("seeds")
	for n in [1785,1214,6402]:
		tap("seed:"+str(n))
		check(ui.expedition.selected_seed==n,"seed")
	tap("seed:random")
	check(ui.expedition.selected_seed>=10000,"random")
	tap("seed:1785")
	tap("journey")
	check(night.sim.is_campaign and night.sim.run_seed==1785,"departure")
	tap("home")
	await shot("continue")
	check(ui.boxes.has("load") and not ui.resume_label.is_empty(),"summary")
	tap("prepare")
	tap("trial")
	tap("start")
	check(ui.expedition.confirming,"replace confirmation")
	await shot("replace")
	night._system_back("notify",1000)
	tap("return")
	tap("settings")
	await shot("settings")
	tap("about")
	await shot("about")
	night._system_back("notify",1250)
	check(ui.settings_panel.opened and not ui.settings_panel.about,"back from credits to settings")
	tap("clear")
	await shot("clear")
	night._system_back("notify",1500)
	check(ui.settings_panel.opened and not night.saved.is_empty(),"cancel deletion")
	tap("muted")
	check(night.mute and ui.muted and night.sound._muted and night.sound._beds.camp.volume_linear<.001,"master mute")
	for i in 12:
		tap("music:10")
		tap("effects:-10")
	var v := night.settings.values
	check(v.music==100 and v.effects==0 and night.sound._voices[1].volume_linear<.001,"levels")
	tap("shake")
	tap("remember_speed")
	tap("auto_pause")
	v.tutorial_seen = true
	tap("reset_guide")
	check(v.tutorial_seen,"guide reset requires confirmation")
	tap("erase")
	night._system_back("notify",2000)
	tap("sound")
	check(not v.muted and not v.tutorial_seen and not v.shake and Settings.new(base+".json").values==v,"persist UI")
	tap("load")
	check(night.sim.is_campaign and night.sim.run_seed==1785,"preserved save")
	tap("begin")
	night.curtain.skip()
	tap("speed")
	night.last_breach = night.sim.tick
	night._process(.05)
	check(ui.position==Vector2.ZERO,"shake disabled")
	var stable := ui.global_position
	v.shake = true
	night._process(.05)
	check(ui.position!=Vector2.ZERO and ui.global_position==stable,"shake world only")
	v.shake = false
	ui._down(0,ui.hand_boxes[0].get_center())
	night._process(.1)
	night._process(.1)
	check(ui.held>=0 and night.sim.tick>0 and not night.sim.holding,"real time aim")
	night._system_back("notify",2600)
	check(ui.held<0 and not night.sim.paused,"cancel real time aim")
	tap("pause")
	await shot("pause")
	var before := night.sim.snapshot()
	tap("settings")
	await shot("paused-settings")
	night._system_back("notify",3000)
	check(night.sim.snapshot()==before and ui.boxes.has("resume"),"remain paused")
	tap("home")
	tap("load")
	check(night.speed==2 and night.sim.paused,"remember speed")
	tap("settings")
	tap("clear")
	tap("erase")
	check(night.store.load_latest().is_empty() and not ui.boxes.has("load"),"clear active run")
	night._system_back("notify",3500)
	check(night._exit_until==5500 and ui.flash_time==2.0,"first back")
	night._system_back("notify",5600)
	check(night._exit_until==7600,"expired back")
	tap("prepare")
	check(night._exit_until==0 and ui.flash_time==0,"disarm on navigation")
	tap("journey")
	tap("home")
	tap("prepare")
	tap("trial")
	tap("start")
	tap("replace")
	check(not night.sim.is_campaign and night.sim.run_seed==1785,"confirmed trial")
	tap("home")
	tap("settings")
	tap("clear")
	tap("erase")
	check(night.saved.is_empty() and not ui.boxes.has("load"),"clear from title")
	night.queue_free()
	await create_timer(.35).timeout
	for suffix in [".json",".json.bak","-0.sav","-1.sav"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(base+suffix))
	print("SETTINGS_TESTS failures=",failures)
	quit(1 if failures else 0)
