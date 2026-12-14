extends SceneTree
## All disk work goes to a disposable directory. Visual mode exercises real
## HUD touch targets and captures only the in-memory demonstration profile.
const Profile = preload("res://data/profile.gd")
const Night = preload("res://view/night.gd")
const Watch = preload("res://sim/watch.gd")
const Player = preload("res://tests/campaign_player.gd")
var failures := 0
var scene: Night
var visual := false
var out_dir := ""
var replayed := []

func _initialize() -> void:
	visual = "--visual" in OS.get_cmdline_user_args()
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _report(night: int, fire := 80, offer := -1, breaches := 0, interrupts := 0) -> Dictionary:
	return {"night":night,"fire":fire,"offer_id":offer,"kills":30,"tick":1400,
		"breaches":breaches,"interrupts":interrupts}

func _disk() -> void:
	var dir := OS.get_user_data_dir().path_join("profile_check_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	var file := dir.path_join("profile.json")
	var backup := dir.path_join("profile.corrupt.bak")
	var sentinel := dir.path_join("save.json")
	_write(sentinel,"untouched")
	var p := Profile.new(file)
	var blocked := Profile.new(dir.path_join("missing/profile.json"))
	blocked.record_card_seen("tower")
	check(not blocked.reset() and blocked.data.cards.has("tower"),"failed reset keeps archive")
	p.begin_run(1214,true)
	p.record_card_seen("guard")
	p.record_relic_seen("echo")
	p.record_enemy_seen("s")
	p.record_fusion("tower","spider")
	p.record_fusion("tower","spider")
	p.record_fusion("spider","tower")
	p.record_fusion("tower","spider","guard")
	p.record_fusion("tower","spider","guard")
	p.record_night_clear(_report(1,100))
	p = Profile.new(file)
	check(not p.failed and not p.recovered and p.data.schema_version==1,"profile reload")
	check(p.data.cards.has("guard") and p.data.relics.has("echo") and p.data.enemies.has("s"),"seen sets")
	check(p.data.fusions.size()==2 and p.data.fusions["tower/spider"]==2,"directed pair count")
	check(p.data.rare.size()==1 and p.data.rare["tower/spider/guard"]==2,"rare count separate")
	var earned := p.record_run_finish(_report(2,0),false,["tower/spider"],["echo"])
	check(earned==["first_fuse","double_mutate","full_fire"],"resumed unlock strip")
	p = Profile.new(file)
	check(p.data.history.size()==1 and p.data.history[0].kills==60 and p.data.history[0].seconds==140,"resumed totals")
	p.record_run_finish(_report(2,0),false,[],[])
	check(p.data.history.size()==1,"settlement idempotent after reload")
	for i in 23:
		p.begin_run(1000+i,false)
		p.record_run_finish(_report(1,0),false,["guard/tower","tower/guard","tower/spider","guard/spider"],[])
	p = Profile.new(file)
	check(p.data.history.size()==20 and p.data.history[0].seed==1022 and p.data.history.back().seed==1003,"last twenty newest first")
	check(p.data.history[0].stars.size()==3,"three signatures")
	var good: Dictionary = p.data.duplicate(true)
	var invalid := ["{broken","[]","{}","null"]
	for field in ["schema_version","history","medals","active","rare","cards","relics","enemies"]:
		var copy := good.duplicate(true)
		copy[field] = "bad"
		invalid.append(JSON.stringify(copy))
	good.history[0].stars = [{"bad":"type"}]
	invalid.append(JSON.stringify(good))
	for broken in invalid:
		_write(file,broken)
		p = Profile.new(file)
		check(p.recovered and p.data.history.is_empty() and p.data.medals.is_empty(),"corrupt file reset")
		check(FileAccess.get_file_as_string(backup)==broken,"backup intact")
		check(not Profile.new(file).recovered,"repaired profile reload")
	# A real five-night save predating the profile must keep all five reports.
	var player := Player.new()
	player.interval = 180
	var run := player.run(1214,true)
	var before := run.dump_state()
	p.resume(run)
	var medals := p.settle(run)
	check(before==run.dump_state(),"archive reads never change simulation")
	check("five_nights" in medals and "flawless_city" in medals,"real campaign finish")
	var kills := 0
	var ticks := 0
	for row in run.history():
		kills += row.kills
		ticks += row.tick
	p = Profile.new(file)
	p.resume(run)
	check(p.settle(run)==medals and p.data.history.size()==1,"reload final report without duplicates")
	check(p.data.history[0].kills==kills and p.data.history[0].seconds==ticks/Watch.HZ,"five-night telemetry")
	check(FileAccess.get_file_as_string(sentinel)=="untouched","save isolation")
	for tmp in [file,backup,sentinel]:
		DirAccess.remove_absolute(tmp)
	DirAccess.remove_absolute(dir)

func _write(file: String, value: String) -> void:
	var stream := FileAccess.open(file,FileAccess.WRITE)
	stream.store_string(value)
	stream.close()

func _milestones() -> void:
	var p := Profile.new("")
	p.begin_run(7,false)
	p.record_fusion("tower","spider")
	check(p.data.medals.keys()==["first_fuse"],"first fuse without extracted material")
	p.record_night_clear(_report(1,99))
	check(p.data.medals.size()==1,"near misses")
	p.record_night_clear(_report(1,99,0))
	check(p.data.medals.has("invite_win"),"offer zero is an invitation")
	p.record_fusion("guard","armor","",true)
	check(p.data.medals.has("tooth_for_tooth"),"extracted donor")
	p.record_night_clear(_report(2,100))
	check(p.data.medals.has("full_fire"),"maximum fire")
	p.record_run_finish(_report(2,100),true,[],[])
	check(p.data.medals.size()==4,"trial cannot unlock campaign")
	p.begin_run(8,true)
	p.record_fusion("tower","spider","guard")
	check(p.data.medals.has("double_mutate"),"second ability")
	for i in 4:
		p.record_night_clear(_report(i+1,80,-1,int(i==0)))
	var medals := p.record_run_finish(_report(5,80,-1,0,1),true,[],[])
	check(medals==["double_mutate","five_nights"],"earlier breach and one interrupt")
	p.begin_run(9,true)
	check(p.record_run_finish(_report(5,0,-1,0,1),false,[],[]).is_empty(),"interrupts cannot accumulate across runs")
	p.begin_run(10,true)
	check(p.record_run_finish(_report(5,0,-1,0,2),false,[],[])==["interrupt_king"],"two interrupts even on loss")
	p.begin_run(11,true)
	for i in 5:
		p.record_night_clear(_report(i+1))
	check(p.record_run_finish(_report(5),true,[],[])==["flawless_city"],"zero breaches across all nights")
	check(p.data.medals.size()==8,"all eight dated")
	for date in p.data.medals.values():
		check(date==Time.get_date_string_from_system(),"unlock date")
	p.begin_run(11,true)
	p.record_fusion("tower","spider")
	check(p.record_run_finish(_report(1,0),false,[],[]).is_empty(),"no repeat notification")

func _demo(p: Profile) -> void:
	for key in ["tower/guard","tower/spider","tower/spider","tower/armor","tower/frost","tower/guard",
			"tower/healer","tower/heal","guard/armor","spider/tower","bell/spider","wolf/guard","tower/spider/guard"]:
		var parts: PackedStringArray = key.split("/")
		p.record_fusion(parts[0],parts[1],parts[2] if parts.size()==3 else "")
	for key in ["pulse","bind","chain","raven"]:
		p.record_card_seen(key)
	for key in ["mirror","echo","notes","mutate","bounty","lantern"]:
		p.record_relic_seen(key)
	for i in 5:
		var campaign := i!=3
		var won := i in [1,4]
		var count := 5 if won else 2 if not campaign else 4
		p.begin_run([1214,6402,18462,1214,1785][i],campaign)
		for n in count-1:
			p.record_night_clear(_report(n+1,100 if n==0 else 76,0 if n==2 else -1,1))
		var stars := ["spider/tower","guard/armor"] if not campaign else ["tower/spider","bell/spider","wolf/guard"]
		if i==4: stars = ["tower/spider/guard","spider/tower","tower/frost"]
		var relics := ["mirror","bounty","mutate","lantern"] if won else ["echo","notes","bounty"]
		p.record_run_finish(_report(count,76 if won else 0),won,stars,relics if campaign else [])

func _tap(key: String) -> void:
	if not scene.hud.boxes.has(key):
		check(false,"missing control "+key)
		return
	var rect: Rect2 = scene.hud.boxes[key]
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.position = scene.hud.to_global(rect.get_center())
		touch.pressed = down
		scene.hud._input(touch)

func _shot(label: String) -> void:
	if not visual: return
	scene.curtain.advance(.2)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := out_dir.path_join("%dx%d-%s.png"%[image.get_width(),image.get_height(),label])
	check(image.save_png(path)==OK,"capture "+label)
	print("CAPTURE ",path)

func _ui() -> void:
	scene = Night.new()
	root.add_child(scene)
	scene.set_process(false)
	scene.curtain.skip()
	scene.sound.set_muted(true)
	scene.hud.codex.replay_seed.connect(func(value: int, campaign: bool): replayed = [value,campaign])
	_tap("codex")
	_tap("section:2")
	check(not scene.hud.boxes.has("replay:0"),"empty archive")
	scene._system_back("notify",1000)
	check(not scene.hud.codex.visible,"system back to title")
	_demo(scene.profile)
	await _shot("home")
	_tap("codex")
	await _shot("wall")
	_tap("next")
	_tap("prev")
	_tap("body:spider")
	_tap("body:rare")
	await _shot("rare")
	_tap("entry:tower/spider/guard")
	_tap("back")
	_tap("section:1")
	check(not scene.hud.boxes.has("entry:mint"),"unknown card is sealed")
	await _shot("collection")
	_tap("entry:spider")
	check(scene.hud.boxes.size()==1,"modal blocks taps")
	await _shot("detail")
	scene._system_back("notify",2000)
	check(scene.hud.codex.visible and scene.hud.codex.detail.is_empty(),"system back to grid")
	_tap("entry:echo")
	await _shot("relic")
	_tap("back")
	_tap("section:2")
	await _shot("history")
	_tap("next")
	_tap("prev")
	_tap("section:3")
	await _shot("medals")
	_tap("section:2")
	scene.hud.resume_label = "test"
	_tap("replay:0")
	_tap("back")
	check(replayed.is_empty() and scene.hud.codex.visible,"preserve old progress")
	_tap("replay:0")
	_tap("confirm")
	check(replayed==[1785,true] and scene.sim.run_seed==1785 and scene.sim.is_campaign,"campaign replay")
	_tap("home")
	_tap("codex")
	_tap("section:2")
	scene.hud.resume_label = ""
	_tap("replay:1")
	check(replayed==[1214,false] and not scene.sim.is_campaign,"trial replay")
	scene.profile = Profile.new("")
	scene.profile.begin_run(1214,false)
	scene._fuse(0,12)
	check(scene.profile.data.fusions.get("tower/spider")==1,"successful fusion hook")
	scene._fuse(0,12)
	check(scene.profile.data.fusions.get("tower/spider")==1,"rejected fusion ignored")
	scene._action("begin")
	for i in 600:
		scene._process(.25)
		if scene.sim.phase!=Watch.Phase.PLAY: break
	check(scene.sim.phase==Watch.Phase.LOST and scene.hud.new_medals==["first_fuse"],"defeat strip")
	check(scene.profile.data.enemies.has("b") and scene.profile.data.history.size()==1,"spawn and loss hooks")
	scene.curtain.skip()
	await _shot("loss")
	scene.queue_free()
	await create_timer(.3).timeout

func _run() -> void:
	if visual:
		out_dir = ProjectSettings.globalize_path("res://../build/verify-g3").simplify_path()
		DirAccess.make_dir_recursive_absolute(out_dir)
	_disk()
	_milestones()
	await _ui()
	print("PROFILE_TESTS failures=",failures)
	quit(1 if failures else 0)
