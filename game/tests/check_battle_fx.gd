extends "res://tests/check_journey_ui.gd"
## Hash every fixed step of both seed 1214 UI replays, including RNG and commands.
# Godot 4.8, shell-integrate 5d65aa3. These are the raw snapshot stream
# digests, not a second simulation running the same revision as the test.
const SKIP := "06c06374137133ddd00784d95895c8c9e834e0e5ec0676b756871e424717f8c3"
const RAID := "9ed2bf205ef163177c8e72bfc787e22c3788d0eab171ebc4a246d43d2e26d46b"
var trace := HashingContext.new()

func _initialize() -> void:
	trace.start(HashingContext.HASH_SHA256)
	_run.call_deferred()

func _run() -> void:
	night = Night.new()
	root.add_child(night)
	night.set_process(false)
	night.sound.set_muted(true)
	night.curtain.skip()
	var w := night.sim
	var h := night.hud
	button("prepare")
	button("journey")
	button("begin")
	night.curtain.skip()
	night._process(.0)
	_tap(h.hand_boxes[0].get_center())
	_tap(h.targets[0].get_center())
	night._process(.0)
	night._process(.05)
	check(night.flights.size()==1 and night.flights[0].deploy,"tower flight")
	await process_frame
	_tap(h.hand_boxes[0].get_center())
	_tap(h.targets[1].get_center())
	night._process(.0)
	night._process(.05)
	check(night.flights.size()==2 and not night.flights[1].deploy,"tactic flight")
	check(night.embers.size()==1 and night.embers[0].count in [3,4,5],"kill embers")
	night._process(.25)
	night._process(.05)
	check(w.tick==8 and not night.flights.is_empty(),"landing rings")
	await process_frame
	for event in ["burst","boss_interrupt","boss_hit","breach"]:
		w.events.clear()
		w.events.append({"type":event,"side":1,"loss":12})
		night._consume_events()
		var anchor := h.global_position
		night._process(.0)
		check(h.position.length()>=3 and h.position.length()<=6 and h.global_position==anchor,event+" world only")
		night._pause(true)
		var frozen := [w.snapshot(),night.bank,h.position,night.embers.duplicate(true),night.flights.duplicate(true)]
		night._process(.25)
		check(frozen==[w.snapshot(),night.bank,h.position,night.embers,night.flights],event+" freeze")
		night.settings.values.shake=false
		night._apply_settings()
		check(h.position==Vector2.ZERO and night.position==anchor,"disable while frozen")
		night._pause(false)
		night._process(0)
		night._process(.05)
		check(h.position==Vector2.ZERO,"no shake")
		night.settings.values.shake=true
		night._process(.20)
		check(h.position==Vector2.ZERO,"shake ends")
	check(night.embers.is_empty() and night.flights.is_empty(),"effects retired")
	night._go_home(false)
	w = night.sim
	night.curtain.skip()
	button("prepare")
	button("journey")
	button("begin")
	night.curtain.skip()
	for i in 49:
		night._process(.25)
	for width in [1280,1600]:
		h.configure(width,w)
		check(h.hand_boxes.size()==8,"full hand")
		for i in [0,7]:
			var edge: Rect2 = h.hand_boxes[i]
			for key in ["draw_pile","discard_pile"]:
				check(not edge.intersects(h.boxes[key]) and edge.size==Vector2(132,172),"pile clearance")
			for side in 2:
				var warning := h.warning_rect(side,true)
				check(not warning.intersects(h.FLAME_ZONE) and (warning.get_center().x>0)==bool(side),"boss side")
			_tap(edge.position+Vector2(1 if i==0 else 131,171))
			check(h.held==w.hand[i],"edge tap")
			for side in 2:
				check(not h.warning_rect(side,true).intersects(h.targets[2*side]),"held targeting")
			night._back(0)
		for key in ["draw_pile","discard_pile"]:
			var before := w.snapshot()
			button(key)
			night._process(.25)
			check(w.paused and h.pile==key and h.hand_boxes.is_empty(),"safe preview")
			await process_frame
			_tap(Vector2(0,650))
			check(h.pile.is_empty() and w.snapshot()==before,"outside tap consumed")
			night._pause(true)
			button(key)
			night._back(0)
			check(w.paused and h.pile.is_empty(),"restore manual pause")
			night._pause(false)
	button("draw_pile")
	night._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	button("close_pile")
	check(w.paused,"focus loss stays paused")
	night.queue_free()
	await process_frame
	await super._run()

func _advance(goal: int) -> void:
	var w := night.sim
	var guard := 0
	while w.phase==Watch.Phase.PLAY and w.tick<goal:
		guard += 1
		if guard>3700 or w.paused or w.holding:
			check(false,"replay stalled")
			return
		var before := w.tick
		night._process(Watch.STEP)
		if w.tick==before:
			continue
		trace.update(var_to_bytes(w.snapshot()))
		if w.is_final():
			var king := w.boss_status()
			saw_king = saw_king or king.get("alive",false)
			saw_cast = saw_cast or king.get("casting",false)
			saw_rage = saw_rage or king.get("stage",1)==2

func _shot(label: String) -> void:
	if label=="ending":
		var digest := trace.finish().hex_encode()
		print("TRACE ",digest)
		check(digest==(SKIP if "--skip" in OS.get_cmdline_user_args() else RAID),"baseline snapshot stream")
