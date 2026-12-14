extends SceneTree
const Night = preload("res://view/night.gd")
const Watch = preload("res://sim/watch.gd")
const Store = preload("res://platform/run_store.gd")
const ORDERS := [[0,14,0,true],[70,1,1,true],[186,5,0,true],[330,7,1,true],[435,2,0,true],[555,4,1,true],[655,3,1,false],[715,6,0,false],[905,9,1,false],[955,11,0,false],[1020,8,0,false],[1070,10,1,false]]
var night: Night
var mistakes := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		mistakes += 1
		printerr("FAIL ",label)

func tap(key: String) -> void:
	if not night.hud.boxes.has(key):
		check(false,"missing control "+key)
		return
	var pos: Vector2 = night.hud.boxes[key].get_center()
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.index = 0
		e.position = night.hud.to_global(pos)
		night.hud._input(e)

func advance(target: int) -> void:
	while night.sim.phase == Watch.Phase.PLAY and night.sim.tick < target and not night.sim.paused:
		night._process(.05)

func run() -> void:
	night = Night.new()
	root.add_child(night)
	night.set_process(false)
	night.sound.set_muted(true)
	for width in [1280,1600]:
		night.hud.configure(width, night.sim)
		night._action("start")
		var before_guide := night.sim.snapshot()
		tap("tab:book")
		check(night.hud.camp.tab=="book" and night.sim.snapshot()==before_guide,"read guide without using cards")
		tap("tab:forge")
		tap("confirm")
		tap("begin")
		var sim := night.sim
		var initial := sim.snapshot()
		tap("offer:1")
		tap("offer:1:1")
		check(sim.offer_id==1 and sim.offer_side==1,"east on selected contract")
		tap("offer:0:0")
		check(sim.offer_id==0 and sim.offer_side==0,"switch contract and side in one tap")
		tap("wave_detail")
		check(night.hud.camp._detail,"show wave details")
		tap("wave_detail")
		tap("skip_raid")
		check(sim.snapshot()==initial,"skip after preview")
		tap("offer:2")
		tap("offer:2:1")
		tap("begin")
		check(sim.arrivals.size()==44 and sim.offer_side==1,"44 enemies, east")
		night.curtain.skip()
		tap("pause")
		var frozen := sim.snapshot()
		tap("book")
		check(night.hud.show_book and sim.paused, "guide stays paused")
		tap("close_book")
		check(not night.hud.show_book and sim.snapshot()==frozen, "guide doesn't advance battle")
		tap("resume")
		for order in ORDERS:
			advance(order[0])
			night._drop(order[1],order[2],order[3])
		advance(2000)
		check(sim.phase==Watch.Phase.WON and not sim.ready_next(),"victory with unclaimed wolf")
		tap("take:sell")
		tap("take:revive")
		tap("take:extract")
		check(sim.materials.is_empty(),"changing reward commits nothing")
		tap("collect")
		check(sim.materials.size()==1 and sim.gold==0,"only one reward")
		tap("advance")
		check(sim.night==2 and sim.phase==Watch.Phase.PREP,"advance once")
		tap("pick:15")
		tap("pick:1")
		tap("confirm")
		check(sim.materials.is_empty() and sim.stationed.has(16),"equipped collected organ")
		tap("tab:gates")
		tap("recall:14")
		check(14 in sim.hand and not sim.stationed.has(14),"recall")
		tap("tab:scout")
		tap("begin")
		check(sim.arrivals.size()==41 and sim.offer_id == -1,"fresh choice")
		advance(350)
		check(sim.tick==350,"second battle runs")
	night.queue_free()
	await create_timer(.4).timeout
	print("CAMP_TESTS failures=",mistakes)
	quit(1 if mistakes else 0)
