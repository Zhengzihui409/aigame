extends "res://army/tests/check_minimap.gd"
## Desktop frame-post-draw wall time, no readback in the measured loop.
## Same campaign snapshot and camera sequence in each ABBA pair.
const N := 90
const WARM := 12

class Off extends Map:
	func reserve(_u) -> void:
		pass
	func sync(_u) -> void:
		pass


func run() -> void:
	if not renders:
		quit(2)
		return
	out = OS.get_environment("ARMY_UI_OUT")
	screen = 1600
	root.size = Vector2i(screen,720)
	await frame()
	slot = "lens_perf_%d"%OS.get_process_id()
	await mount()
	await start()
	var prep := u.run.snapshot()
	for i in 2:
		await click("camp/%d"%i,true)
		await click("stance/attack",true)
	await click("start",true)
	await advance(3)
	var march := u.run.snapshot()
	var combat := sample_data("dense")
	if not combat:
		quit(2)
		return
	for scene in ["still","pan","march","combat"]:
		var data: Dictionary = {"still":prep,"pan":prep,"march":march,"combat":combat}[scene]
		var hashes := {}
		for on in [false,true,true,false]:
			var digest := await sample(scene,data,on)
			hashes[digest] = true
		check(hashes.size()==1,scene+" identical final simulation")
	u.free()
	cleanup(slot)
	print("MAP_BENCH checks=",checks," failures=",failures)
	quit(int(failures>0))


func sample(scene: String,data: Dictionary,on: bool) -> String:
	u.minimap.free()
	u.minimap = Map.new() if on else Off.new()
	u.add_child(u.minimap)
	check(u.run.restore(data),"restore "+scene)
	u.transition()
	if u.battle:
		u.battle.paused = false
		u.refresh()
	var focus: Vector2 = u.prep.field.bounds.get_center()
	if u.battle:
		var army: Array = u.view.units.filter(func(a): return a.engaged if scene=="combat" else not a.enemy)
		focus = Vector2.ZERO
		for row in army:
			focus += Vector2(row.x,row.y)/army.size()
	u.stage.focus_world(focus)
	await frame()
	check(u.minimap.visible==on,"visibility")
	var ms := []
	var calls := 0.0
	var paint := [0,0,0,0]
	u.minimap.draw.connect(func(): paint[0]+=1)
	u.minimap.marks.draw.connect(func(): paint[1]+=1)
	u.minimap.lens.draw.connect(func(): paint[2]+=1)
	var tally := func(): paint[3]+=1
	u.draw.connect(tally)
	var start_tick: int = u.view.tick if u.battle else -1
	var units: int = u.view.units.size() if u.battle else 0
	var last := Time.get_ticks_usec()
	for i in N+WARM:
		if i==WARM:
			paint.fill(0)
		if scene=="pan":
			u.stage.focus_world(focus+Vector2(700*sin(.075*i),430*cos(.075*i)))
		u._process(1.0/60)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i>=WARM:
			ms.append((now-last)/1000.)
			calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		last = now
	u.draw.disconnect(tally)
	ms.sort()
	print("SAMPLE ",JSON.stringify({"scene":scene,"on":on,"tick":start_tick,"units":units,"frames":N,
		"mean":ms.reduce(func(a,b): return a+b)/N,"p50":ms[N/2],"p95":ms[floori(.95*N)],"calls":calls/N,"paint":paint}))
	check(u.phase in [Main.PREP,Main.BATTLE],"still active")
	return u.battle.state_hash() if u.phase==Main.BATTLE else str(u.run.d.run_seed)
