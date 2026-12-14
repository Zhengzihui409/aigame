extends SceneTree
## --visual uses a real Window, captures its framebuffer and never opens a save.
const Night = preload("res://view/night.gd")
const Watch = preload("res://sim/watch.gd")
const Stage = preload("res://view/stage.gd")
const HUD = preload("res://view/hud.gd")
const Planner = preload("res://tests/campaign_player.gd")
var night: Night
var failures := 0
var visual := false

func _initialize() -> void:
	visual = "--visual" in OS.get_cmdline_user_args()
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func shot(label: String) -> void:
	if not visual: return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var folder := ProjectSettings.globalize_path("res://../build/verify-g2g4")
	DirAccess.make_dir_recursive_absolute(folder)
	var file := folder.path_join("%dx%d-%s.png"%[image.get_width(),image.get_height(),label])
	check(image.save_png(file)==OK,label)
	print("SHOT ",file)

func tap(point: Vector2, mouse := false) -> void:
	for down in [true,false]:
		var event: InputEvent
		if mouse:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
		else:
			event = InputEventScreenTouch.new()
			event.index = 0
		event.position = night.hud.to_global(point)
		event.pressed = down
		root.push_input(event,true)

func audio() -> void:
	var s := night.sound
	s.set_bgm_volume(.36)
	s.set_sfx_volume(.61)
	for key: String in ["camp","battle","boss"]:
		var wav := s._beds[key].stream as AudioStreamWAV
		check(wav.loop_mode==AudioStreamWAV.LOOP_FORWARD and wav.loop_end==wav.data.size()/2,"loop "+key)
		check(wav.loop_end==s.BED_RATE*s.BED_SECONDS and wav.data.count(0)<wav.data.size()/2,"PCM "+key)
		check(abs(wav.data.decode_s16(0)-wav.data.decode_s16(wav.data.size()-2))<180,"seam "+key)
		s.ambience(key)
		for i in 9: s._process(.05)
		check(is_equal_approx(s._beds[key].volume_linear,.36),"BGM gain "+key)
		check(is_equal_approx(s._voices[0].volume_linear,.61),"independent SFX gain")
	for key: String in ["page","stitch","bell","stamp","defeat"]:
		s.play_cue(key)
		check(s._voices[s.SEAL if key=="stamp" else 0].stream==s._bank[key],"cue "+key)
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	s._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	s._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(s._silent() and not s._beds.boss.playing,"wait for focus")
	s.set_muted(true)
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(s._silent(),"user mute survives focus")
	s.set_muted(false)
	for i in 9: s._process(.05)
	check(s._beds.boss.playing and is_equal_approx(s._beds.boss.volume_linear,.36),"restore")
	s.set_muted(true)

func reasons() -> void:
	var west := {"type":"breach","unit":Watch.Unit.new(1,0,"K",0),"loss":20}
	var east := {"type":"breach","unit":Watch.Unit.new(2,1,"b",0),"loss":18}
	var cast := {"type":"boss_hit","side":1,"loss":20}
	check(HUD.cause_of_defeat([east,west],18)=="东门失守，城火燃尽","first fatal event")
	check(HUD.cause_of_defeat([east,west],38)=="无冕骨王冲破西门，城火燃尽","boss breach")
	east.loss = 0
	check(HUD.cause_of_defeat([east,cast],20).contains("东门蓄力"),"shield then cast")

func lifecycle() -> void:
	var c := night.curtain
	var ui := night.hud
	check(c.remaining==.7,"logo")
	tap(Vector2.ZERO,true)
	check(not c.visible,"mouse skip")
	tap(ui.boxes.prepare.get_center())
	tap(ui.boxes.journey.get_center())
	check(c.remaining==.2 and night.sim.phase==Watch.Phase.PREP,"page")
	tap(ui.boxes.begin.get_center())
	var initial := night.sim.snapshot()
	check(c.remaining==1.2,"night")
	night._process(1.19)
	check(c.visible and night.sim.snapshot()==initial and night.bank==0,"no accumulated delta")
	var card := ui.hand_boxes[0].get_center()
	tap(card)
	check(not c.visible and ui.modulate.a==1 and not night.sim.holding,"skip did not pick a card")
	tap(card)
	check(night.sim.holding and ui.held==night.sim.hand[0],"very next tap delivered")
	tap(card)
	check(night.sim.snapshot()==initial,"cancel")
	night._process(.1)
	night._process(Watch.STEP)
	check(night.sim.tick==1,"single fixed step after skip")
	night._action("home")
	night._action("journey")
	night._action("begin")
	night._process(.45)
	await shot("title-1")
	night._process(.75)
	check(not c.visible and ui.modulate.a==1 and night.sim.snapshot()==initial,"natural expiry")
	var control := Watch.new()
	control.campaign(night.sim.run_seed)
	control.begin_night()
	check(control.play(2,0,true) and night.sim.play(2,0,true),"matching guard placement")
	for i in 3500:
		control.step()
		night._process(Watch.STEP)
		if control.tick==80:
			# Freeze the very same encounter. Hide the night counter here,
			# and separately capture live campaign HUDs in campaign().
			night.hud.hide()
			for number in range(1,6):
				night.stage.set_night(number)
				check(night.stage.sky.get_shader_parameter("mist")==Stage.SKIES[number-1],"sky %d"%number)
				check(night.stage.sky.get_shader_parameter("eclipse")==(number==5),"moon %d"%number)
				await shot("sky-%d"%number)
			night.stage.set_night(1)
			night.hud.show()
		if i%100==0:
			check(control.snapshot()==night.sim.snapshot(),"seed parity at %d"%i)
		if control.phase!=Watch.Phase.PLAY:
			break
	check(control.phase==Watch.Phase.LOST and control.snapshot()==night.sim.snapshot(),"deterministic result")
	check(night.hud.defeat_reason.contains("门失守"),"real breach")
	tap(ui.boxes.restart.get_center())
	check(night.sim.phase==Watch.Phase.PREP and night.sim.run_seed==control.run_seed,"same seed retry")

func campaign() -> void:
	var plan := Planner.new()
	plan.interval = 180
	plan.run(1214,true)
	var s := night.sim
	# Replay a real campaign, recalling two defenders before the king arrives.
	for row in plan.telemetry:
		if s.night==2:
			var camp := night.hud.camp
			check(camp.unlock_time==1.4 and not camp.scouted,"first workshop visit")
			var hp := s.towers[0].hp
			s.towers[0].hp = 1 # Exercise all three indicators together.
			check(camp.repair_available(),"can repair")
			night.curtain.advance(.3)
			camp.animate(.4)
			await shot("workshop")
			s.towers[0].hp = hp
			camp.animate(1.1)
			camp.switch_to("scout")
			check(camp.scouted and camp.unlock_time==0,"hints cleared")
		for id in row.repair: s.repair(id)
		for pair in row.fuse: night._fuse(pair[0],pair[1])
		for id in row.recall: s.recall(id)
		if s.is_final():
			check(s.recall(1) and s.recall(2),"recall east tower and guard")
		s.choose_offer(row.offer[0],row.offer[1])
		night._action("begin")
		if visual:
			night.curtain.skip()
			await shot("battle-%d"%s.night)
			night.curtain.enter_night(s.night)
		if s.is_final():
			night._process(.4)
			await shot("title-5")
			night.curtain.skip()
			break
		night.curtain.skip()
		for order in row.actions:
			while s.tick<order.tick and s.phase==Watch.Phase.PLAY: s.step()
			check(s.play(order.id,order.side,order.deploy),"planned order")
		while s.phase==Watch.Phase.PLAY and s.tick<3600: s.step()
		check(s.phase==Watch.Phase.WON,"setup win")
		if row.claim!="": s.claim(s.offer_id,row.claim)
		s.pick_card(row.pick_card)
		s.pick_relic(row.pick_relic)
		night._action("advance")
	var drums := false
	for i in 740:
		night._process(.25)
		if night.sound._scene=="boss": drums = true
		if s.phase!=Watch.Phase.PLAY: break
	check(drums,"boss music on arrival")
	check(night.hud.defeat_reason.contains("无冕骨王冲破东门"),"actual cause")
	check("first_fuse" in night.hud.new_medals,"earned medal on loss")
	check(s.phase==Watch.Phase.LOST and s.history().size()==4,"fifth night defeat")
	night.curtain.advance(.2)
	await shot("defeat")
	if s.phase==Watch.Phase.LOST:
		tap(night.hud.boxes.home.get_center())
		check(s!=night.sim and night.sim.phase==Watch.Phase.READY,"back home")

func run() -> void:
	night = Night.new()
	root.add_child(night)
	night.set_process(false)
	night.hud.set_process(false)
	audio()
	reasons()
	await lifecycle()
	await campaign()
	night.queue_free()
	await create_timer(.35).timeout
	print("FLOW_AUDIO_TESTS failures=",failures)
	quit(1 if failures else 0)
