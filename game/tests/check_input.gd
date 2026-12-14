extends SceneTree
const Night = preload("res://view/night.gd")
const Watch = preload("res://sim/watch.gd")
var failures := 0
var night: Night

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	_run.call_deferred()

func _touch(index: int, p: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = night.hud.to_global(p)
	event.index = index
	event.pressed = down
	event.canceled = canceled
	night.hud._input(event)

func _tap(p: Vector2, index := 0) -> void:
	_touch(index,p,true)
	_touch(index,p,false)

func _move(index: int, p: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = night.hud.to_global(p)
	event.index = index
	night.hud._input(event)

func _mouse(p: Vector2, emulated: bool) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = night.hud.to_global(p)
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.device = InputEvent.DEVICE_ID_EMULATION if emulated else 0
		night.hud._input(event)

func _back_inputs(now: int) -> void:
	var s := night.sim
	var hud := night.hud
	var before := s.snapshot()
	_tap(hud.boxes.pause.get_center())
	var paused := s.snapshot()
	_tap(hud.boxes.book.get_center())
	# One physical press crosses two Android frames. The notification can
	# precede the key, follow it, or arrive again at release.
	check(night._system_back("down",now),"back closes guide")
	check(not night._system_back("notify",now),"first duplicate")
	check(not night._system_back("notify",now+25),"next frame duplicate")
	night._system_back("up",now+26)
	check(not hud.show_book and s.snapshot()==paused, "one back keeps the game paused")
	_tap(hud.hand_boxes[0].get_center())
	check(s.holding and night._system_back("notify",now+350),"notification first cancels hand")
	check(not night._system_back("down",now+353),"duplicate press")
	check(not night._system_back("notify",now+755),"long press notification")
	check(not night._system_back("echo",now+756),"long press repeat")
	night._system_back("up",now+757)
	check(not night._system_back("notify",now+758),"notification after release")
	check(not s.holding and s.snapshot()==paused,"long press does not spend a card or resume")
	check(night._system_back("notify",now+1050) and s.snapshot()==before,"separate system gesture")
	check(night._system_back("down",now+1400) and s.paused,"new press")
	night._system_back("focus_out",now+1410)
	check(night._system_back("notify",now+1900) and s.snapshot()==before,"focus loss without key release")

func _run() -> void:
	night = Night.new()
	root.add_child(night)
	night.set_process(false)
	var s := night.sim
	var hud := night.hud
	for width in [1280,1600]:
		hud.configure(width,s)
		if s.phase == Watch.Phase.READY:
			_tap(hud.boxes.prepare.get_center())
			_tap(hud.boxes.trial.get_center())
			_tap(hud.boxes.start.get_center())
		else:
			night._action("restart")
		_tap(hud.boxes["tab:scout"].get_center())
		_tap(hud.boxes.begin.get_center())
		night.curtain.skip()
		var initial := s.snapshot()
		var first := Vector2(-280,638)
		var west := Vector2(-370,190)
		var east := Vector2(370,190)
		var blank := Vector2(0,400)
		check(hud.hand_boxes[0].has_point(first) and hud.hand_boxes.size() == 5,"centred opening")
		_back_inputs(width*100)
		_touch(0,first,true)
		_move(0,west)
		_tap(east,1)
		_mouse(east,true)
		for i in 60:
			night._process(.25)
			s.step()
		check(s.holding and s.tick == 0 and s.hand.size() == 5 and s.mana == 3,"owner and pause")
		_touch(0,blank,false)
		check(s.snapshot()==initial,"drag blank restores")
		_touch(2,first,true)
		_touch(2,west,false,true)
		check(s.snapshot()==initial,"interrupted touch")
		_mouse(first,true)
		check(s.snapshot()==initial,"emulated mouse ignored")
		_mouse(first,false)
		_mouse(blank,false)
		check(s.snapshot()==initial,"mouse tap cancellation")
		_tap(first)
		_tap(Vector2(370,290))
		check(s.snapshot()==initial,"empty lane no cost")
		_tap(hud.boxes.pause.get_center())
		_tap(first)
		_tap(blank)
		check(s.paused and not s.holding and s.mana==3,"manual pause retained")
		_touch(0,first,true)
		_move(0,west)
		_tap(east,1)
		_touch(0,west,false)
		_touch(1,east,false)
		check(s.paused and s.towers.is_empty() and s.hand.size()==4 and s.stationed=={0:0}
			and s.mana==1,"only owner commits, pending")
		check(hud.hand_boxes[0].has_point(Vector2(-210,638)), "recentred after play")
		_tap(Vector2(-210,638))
		_tap(east)
		check(s.paused and s.mana==1 and s.hand.size()==4,"unaffordable stays paused")
		_tap(hud.boxes.resume.get_center())
		night._process(30.0)
		check(s.tick == 0 and not s.paused,"no catch-up")
		night._process(.05)
		check(s.towers.size()==1 and s.tick==1,"single execution")
		_tap(Vector2(-210,638))
		_tap(Vector2(-370,290))
		night._process(.1)
		night._process(.05)
		check(s.kills==1 and s.mana==0 and s.discard==[1],"tap target volley")
		_tap(hud.hand_boxes[0].get_center())
		night._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		_touch(0,west,false)
		night._process(30.0)
		check(s.paused and not s.holding and s.tick==2 and s.hand.size()==3,"background clears gesture")
		_tap(hud.boxes.restart.get_center())
		_tap(hud.boxes["tab:scout"].get_center())
		_tap(hud.boxes.begin.get_center())
		night.curtain.skip()
		check(initial==s.snapshot() and hud.held==-1 and night.arrows.is_empty(),"clean restart")
		for code in [KEY_A,KEY_D,KEY_S,KEY_LEFT,KEY_RIGHT]:
			var key := InputEventKey.new()
			key.keycode = code
			key.pressed = true
			night._unhandled_key_input(key)
		check(s.snapshot()==initial,"old keys do not bypass mana")
		# The transition from the workshop intentionally drops one rendered frame.
		for i in 49:
			night._process(.25)
		check(hud.hand_boxes.size()==8 and hud.hand_boxes[0].position.x > -width*.5
			and hud.hand_boxes[7].end.x < width*.5, "full hand fits")
		print("INPUT width=",width," cards=",s.hand.size()," mana=",s.mana)
	_tap(hud.hand_boxes[0].get_center())
	night.sound.set_muted(true)
	await create_timer(.4).timeout
	night.queue_free()
	await process_frame
	print("INPUT_TESTS failures=",failures)
	quit(1 if failures else 0)
