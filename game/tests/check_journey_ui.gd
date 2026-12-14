extends SceneTree
## Drive real board, pause, hand, camp, forge and reward controls for a whole run.
## The test creates its own scene, so it cannot read or replace a player's slot.
const Night = preload("res://view/night.gd")
const Watch = preload("res://sim/watch.gd")
const Player = preload("res://tests/campaign_player.gd")
const Cards = preload("res://data/cards.gd")
var night: Night
var failures := 0
var visual := false
var shot_dir: String
var saw_cast := false
var saw_king := false
var saw_rage := false
var saved_count := 0
var gray := false

# A test-only canvas. Keep the original hit regions and all simulation input,
# omit label drawing and mask just the printed numbers on the cost tokens.
class SilhouetteFaces extends "res://view/card_face.gd":
	func _token(ui: Node2D, index: int, center: Vector2, span: float) -> void:
		super._token(ui,index,center,span)
		if index>=DEPLOY and index<=TACTIC+BLOCKED:
			ui.draw_circle(center,span*.238,Color("#202832"))

class SilhouetteHUD extends "res://view/hud.gd":
	func _words(_content: String, _x: float, _y: float, _size: int, _col: Color=BONE,
			_face: Font=LABEL, _canvas: Node2D=self) -> void:
		pass

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	gray = "--gray" in OS.get_cmdline_user_args()
	visual = gray or "--visual" in OS.get_cmdline_user_args()
	_run.call_deferred()

func _shot(label: String) -> void:
	if not visual: return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if gray: image.convert(Image.FORMAT_L8)
	var path := shot_dir.path_join(label+".png")
	check(image!=null and image.save_png(path)==OK,"render "+label)
	print("SCENE ",label)

func _touch(pos: Vector2, down: bool, finger:=0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = night.hud.to_global(pos)
	e.pressed = down
	night.hud._input(e)

func _tap(p: Vector2) -> void:
	_touch(p,true)
	_touch(p,false)

func button(key: String) -> void:
	if not night.hud.boxes.has(key):
		check(false,"missing "+key+" in "+str(night.hud.boxes.keys()))
		return
	_tap(night.hud.boxes[key].get_center())

func _choose_card(id: int) -> void:
	var pool := night.hud.forge.pool
	if id not in pool:
		check(false,"missing fusion card "+str(id))
		return
	var goal := pool.find(id)/night.hud.forge.page_size
	for i in absi(goal-night.hud.forge.page):
		button("next_page" if goal>night.hud.forge.page else "back_page")
	button("pick:%d"%id)

func _advance(goal: int) -> void:
	var w := night.sim
	var watchdog := 0
	while w.phase==Watch.Phase.PLAY and w.tick<goal:
		watchdog+=1
		if watchdog>1000 or w.paused or w.holding:
			check(false,"stuck at tick "+str(w.tick))
			break
		night._process(minf(5,goal-w.tick)*Watch.STEP)
		if w.is_final():
			var king := w.boss_status()
			if king.get("alive",false) and not saw_king:
				saw_king=true
				await _shot("boss")
			if king.get("casting",false) and not saw_cast:
				saw_cast=true
				await _shot("cast")
			if king.get("stage",1)==2 and not saw_rage:
				saw_rage=true
				await _shot("rage")

func _click_order(order: Dictionary) -> void:
	var w := night.sim
	if order.id not in w.hand:
		check(false,"no card for "+str(order))
		return
	var index := w.hand.find(order.id)
	var origin: Vector2 = night.hud.hand_boxes[index].get_center()
	var target: Vector2 = Vector2(-370 if order.side==0 else 370,190 if order.deploy else 290)
	if order.id%2==0:
		_touch(origin,true)
		_touch(target,false)
	else:
		_tap(origin)
		_tap(target)
	check(order.id not in w.hand and not w.holding,"order accepted "+str(order))

func _prepare(row: Dictionary) -> void:
	var w := night.sim
	check(w.phase==Watch.Phase.PREP and w.hand==row.hand_before,"PREP "+str(w.night))
	button("tab:book")
	await _shot("book"+str(w.night))
	if not w.can_fuse():
		button("tab:forge")
		check(night.hud.camp.tab=="book","forge locked on first night")
	for id in row.repair:
		button("tab:gates")
		button("repair:%d"%id)
	for order in row.fuse:
		button("tab:forge")
		button("clear")
		_choose_card(order[0])
		_choose_card(order[1])
		await _shot("mix%d-%d"%[w.night,order[2]])
		button("confirm")
		check(w.cards.has(order[2]),"prepared fusion "+str(order))
	for id in row.recall:
		button("tab:gates")
		button("recall:%d"%id)
	check(w.hand==row.hand,"opening cards "+str(w.night))
	button("tab:scout")
	if row.offer[0]>=0:
		button("offer:1:1")
		if w.night==4:
			var forecast := night.hud.camp._forecast()
			check(forecast[0].extra==[0,1] and forecast[1].extra==[0,1] and forecast[2].extra==[0,0],"split invitation across wave boundary")
			button("wave_detail")
			await _shot("split")
			button("wave_detail")
		button("offer:2:1")
		await _shot("east"+str(w.night))
		button("offer:%d:%d"%row.offer)
	await _shot("scout"+str(w.night))
	button("begin")
	night.curtain.skip()
	check(w.phase==Watch.Phase.PLAY,"battle start")

func _settle(row: Dictionary) -> void:
	if row.claim!="":
		button("take:extract")
		await _shot("loot"+str(row.night))
		button("take:"+row.claim)
		button("collect")
	button("take:"+row.pick_card)
	await _shot("draft"+str(row.night))
	button("collect")
	check(night.sim.chosen_card==row.pick_card,"card pick")
	button("take:"+row.pick_relic)
	await _shot("relic"+str(row.night))
	button("collect")
	check(night.sim.chosen_relic==row.pick_relic and night.sim.ready_next(),"relic pick")
	await _shot("report"+str(row.night))
	button("advance")

func _run() -> void:
	var planner := Player.new()
	planner.interval=180
	var raid := not ("--skip" in OS.get_cmdline_user_args())
	var plan := planner.run(1214,raid)
	check(plan.phase==Watch.Phase.WON and plan.night==5,"playtest plan")
	night = Night.new()
	if gray:
		night.hud.camp.indicators.free()
		night.hud.free()
		night.hud=SilhouetteHUD.new()
		night.hud.card_face=SilhouetteFaces.new()
	root.add_child(night)
	night.hud.forge.instant = true
	night.set_process(false)
	night.curtain.skip()
	night.sound.set_muted(true)
	var prefix := "gray-" if gray else "desktop-"
	shot_dir = ProjectSettings.globalize_path("res://../build/avd-s1/"+prefix+str(int(night.view_size.x)))
	if visual:
		DirAccess.make_dir_recursive_absolute(shot_dir)
		await process_frame
		await _shot("landing")
	button("prepare")
	button("journey")
	for row in planner.telemetry:
		night.curtain.advance(.2)
		if failures>0:
			break
		await _prepare(row)
		if failures>0:
			break
		var w := night.sim
		button("pause")
		button("book")
		await _shot("paused-book"+str(w.night))
		button("close_book")
		button("resume")
		for order in row.actions:
			await _advance(order.tick)
			_click_order(order)
			if failures>0: break
		if failures>0: break
		await _advance(3700)
		night.curtain.advance(.2)
		check(w.phase==Watch.Phase.WON and w.fire==row.fire and w.tick==row.tick,"UI battle parity "+str(w.night))
		if failures>0: break
		if not w.is_final():
			await _settle(row)
		await process_frame
	check(saw_king and saw_cast and saw_rage,"distinct boss stages")
	if failures==0:
		await _shot("ending")
		button("advance")
		check(night.sim.phase==Watch.Phase.READY,"final return")
		button("prepare")
		button("journey")
		check(night.sim.night==1 and night.sim.gold==0 and night.sim.relics.is_empty(),"campaign restarts clean")
	night.queue_free()
	await create_timer(.35).timeout
	print("JOURNEY_UI_TESTS failures=",failures," raid=",raid)
	quit(1 if failures else 0)
