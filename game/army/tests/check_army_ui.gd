extends SceneTree
## Run with a window for PNG evidence. Headless runs exercise the same input routes.
const Campaign = preload("res://army/sim/army_campaign.gd")
const Units = preload("res://army/data/units.gd")
const City = preload("res://army/sim/army_city.gd")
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
	for id in u.regions:
		var r: Rect2 = u.regions[id]
		check(Rect2(0,0,screen,720).encloses(r),title+" inside "+id)
	if renders:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size() == Vector2i(screen, 720), "actual resolution")
		check(image.save_png(out.path_join("%s-%dx720.png" % [title, screen])) == OK, title)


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
		out = ProjectSettings.globalize_path("res://../build/verify-v5-ui")
	DirAccess.make_dir_recursive_absolute(out)
	for width in [1280, 1600]:
		screen = width
		slot = "ui_%d_%d" % [OS.get_process_id(), width]
		root.size = Vector2i(width, 720)
		await frame()
		await exercise()
		u.free()
		for prefix in [slot]:
			for suffix in ["", ".bak", ".bad", ".tmp"]:
				var path: String = Store.PREFIX + prefix + ".save" + suffix
				if FileAccess.file_exists(path):
					DirAccess.remove_absolute(path)
	await create_timer(1.1).timeout
	print("ARMY_UI checks=", checks, " failures=", failures, " rendered=", renders)
	quit(int(failures > 0))


func exercise() -> void:
	await mount()
	check(u.phase == Main.PREP and u.width == screen and not u.startup, "direct prep")
	check(not u.SANS.allow_system_fallback and not u.SERIF.allow_system_fallback,"local fonts")
	await click("page/forge",true)
	await click("select/s1")
	await click("select/p2")
	await click("swap")
	check(u.workshop.base == "p2", "swapped")
	await click("cancel")
	check(u.prep.cards.size() == 2 and u.workshop.base == "", "cancel without loss")
	await click("fill/1")
	await click("fill_card/p2")
	await click("fill/0")
	await click("fill_card/s1")
	await click("fuse")
	check(u.prep.barracks[1].card_id == "" and u.prep.barracks[0].card_id == "c3", "web skeleton in place")
	await click("remove/web_silk")
	await click("detach")
	check(u.prep.mana == 31 and u.prep.materials.size() == 1, "detach")
	await click("select/m4")
	await click("fuse")
	check(u.prep.materials.is_empty() and u.prep.cards.size() == 1, "reuse graft")
	# A donor with both a duplicate and an inheritable organ.
	u.prep.cards.p6 = Units.card("p6","spider")
	u.prep.cards.p6.grafts.giant_heart = "fixture"
	u.prep.next_id = 7
	u.prep.barracks[1].card_id = "p6"
	u.refresh()
	await click("select/p6")
	await shot("prep-forge")
	await click("info/product")
	check(not u.regions.has("fuse"),"modal isolation")
	await shot("prep-forge-detail")
	await click("close")
	await click("fuse")
	await click("close")
	check(u.prep.cards.has("p6"),"cancel discarding conflict")
	await click("fuse")
	await click("discard")
	check(u.prep.cards.c7.grafts.size()==2 and u.prep.barracks[1].card_id=="","explicit discard")
	await click("page/city")
	u.prep.gold = 120
	u.prep.gate_hp -= 14
	u.refresh()
	await click("repair")
	check(u.prep.gate_hp==800 and u.prep.gold==119,"partial repair")
	for i in 3:
		await click("plot/%d"%i)
		await click("build/barrack")
	await click("upgrade/barrack_4")
	await click("upgrade/barrack_4")
	check(not u.regions.has("upgrade/barrack_4"),"max level")
	await click("page/scout")
	await click("start")
	await shot("battle-five-camps")
	check(u.view.city.barracks.size()==5,"all free plots allow a camp")
	await click("pause")
	await click("restart")
	await click("cancel")
	check(u.battle.paused,"restart cancel")
	await click("restart")
	await click("new")
	await four_camps()
	await controls()
	await campaign()
	await loss()
	await recovery()


func four_camps() -> void:
	u.prep.gold = 40
	for i in 2:
		check(City.confirm_build(u.prep,i,"barrack").ok,"extra slot")
		var id := "c%d"%u.prep.next_id
		u.prep.next_id += 1
		u.prep.cards[id] = Units.card(id,["bat","iron_guard"][i])
		u.prep.barracks[2+i].card_id = id
	await click("start")
	await advance(1)
	await shot("battle-four-camps")
	var previous := Rect2()
	for b in u.view.city.barracks:
		var r: Rect2 = u.regions["summon/"+b.card_id]
		check(r.position.x>238 and r.end.x<u.regions["tab/0"].position.x and not previous.intersects(r),"deck separation")
		previous = r
	# Current card pool cannot naturally exceed the cap. Exercise the UI on a detached view.
	u.view.city.barracks[3].card.over_mana_cap = true
	u.view.city.barracks[3].card.cost = 61
	u.queue_redraw()
	await frame()
	check(not u.regions.has("summon/c4"),"unaffordable above cap disabled")
	await shot("battle-over-cap")
	await click("pause")
	await click("restart")
	await click("new")


func controls() -> void:
	await click("start")
	check(u.phase == Main.BATTLE,"start")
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
	check(u.view.lanes[0].command == B.RETREAT and u.view.lanes[1].command == B.ATTACK, "independent lanes")
	await click("flag")
	await tap(point(1, 180))
	check(u.view.lanes[0].hold_x == C.NEAR_END, "reject other lane flag")
	await tap(point(0, 180), true)
	check(absf(u.view.lanes[0].hold_x - 180) < 0.1 and u.view.lanes[0].command == B.HOLD, "hold flag")
	await click("command/ATTACK")
	await advance(12)
	check(not u.stage._overlay.show_world_bars, "no duplicate health bars")
	await click("help", true)
	var before_help := u.battle.state_hash()
	await advance(1)
	await tap(Vector2(screen / 2.0, 200), true)
	check(u.hud.legend and u.battle.paused and not u.regions.has("transfer") and
		before_help == u.battle.state_hash(), "modal blocks commands and clock")
	await shot("legend")
	await tap(Vector2(35, 250), true)
	check(not u.hud.legend and not u.battle.paused, "outside restores clock")
	await click("summon/s1")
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
	await click("observe")
	await click("help")
	u.back()
	await frame()
	check(not u.hud.legend and u.battle.paused and not u.hud.menu, "back preserves manual pause")
	await click("transfer")
	check(not u.regions["resume"].intersects(u.regions["ratio/all"]), "paused transfer clear of resume")
	await click("cancel")
	await tap(point(1, 190))
	await click("command/HOLD")
	var tick: int = u.view.tick
	await advance(1)
	check(tick == u.view.tick and u.view.lanes[1].command == B.HOLD, "paused command")
	await click("summon/p2")
	await tap(point(1, 165))
	check(u.view.reserved == 20, "paused reservation")
	await click("help")
	u.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frame()
	check(u.hud.menu and not u.hud.legend, "background replaces legend")
	var digest := u.battle.state_hash()
	u.free()
	await mount()
	await shot("startup-resume")
	await click("continue")
	check(u.battle.paused and u.battle.state_hash() == digest and u.hud.menu, "restore frozen snapshot")
	await click("resume")
	await advance(2.1)
	check(u.view.reserved == 0 and u.view.summary.mana_spent == 20, "land once")
	await click("pause")
	await click("restart")
	await click("new")
	await click("start")
	await click("lane/0")
	await click("transfer")
	check(not u.regions.has("ratio/third"), "no troops disabled")
	await click("cancel")
	for key in ["third","half","all"]:
		await advance(6.1)
		await click("transfer")
		var p := u.battle.preview_transfer(0,key)
		await click("ratio/"+key)
		var moved := 0
		for unit in u.view.units:
			if unit.to_lane == 1 and unit.uid in p.uids:
				moved += 1
		check(moved > 0 and moved == p.count, "transfer "+key)
	u.back()
	check(u.hud.lane == -1 and not u.hud.menu, "back first clears command lane")
	u.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	u.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(u.hud.menu and u.battle.paused, "duplicate back keeps menu")
	await click("restart")
	await click("new")


func campaign() -> void:
	await click("page/city")
	await shot("prep-city")
	await click("plot/0")
	await shot("prep-build")
	await click("build/mine")
	check(u.prep.gold == 8 and u.prep.income == 24,"income and cost")
	var additions := []
	for wave in range(1,6):
		check(u.run.d.wave_index==wave,"wave carry")
		if wave==2:
			await click("page/city")
			await click("plot/1")
			await click("build/barrack")
			await click("page/forge")
			await click("camp/2")
			await click("assign/"+additions.pop_front())
			await click("lane/2")
		if wave>=2:
			await click("page/forge")
			for id in additions:
				if not u.workshop.base:
					await click("select/"+u.prep.barracks[2].card_id)
				if id in u.prep.materials:
					await click("pool/1")
				await click("select/"+id)
				await click("fuse")
			additions.clear()
			if wave in [3,4]:
				await click("page/city")
				await click("upgrade/barrack_2" if wave==3 else "upgrade/hall")
		await click("page/scout")
		if wave==5:
			await shot("prep-scout")
			await click("enemy/boss_monarch/0")
			await click("close")
		await click("start")
		check(u.phase==Campaign.BATTLE and Store.load_run(slot).snapshot.phase==Campaign.BATTLE,"auto-save start")
		if wave==4:
			await advance(12)
			for step in 260:
				var preview := u.battle.preview_transfer(0,"all")
				if preview.blocked_count and preview.eligible_count:
					break
				u._process(C.STEP)
			await click("tab/0")
			await click("transfer")
			var t := u.battle.preview_transfer(0,"all")
			check(t.blocked_count>0 and t.lane_total==t.eligible_count+t.blocked_count,"transfer accounting")
			await shot("battle-w4-siege")
			await click("cancel")
		if wave==5:
			await advance(6)
			await shot("battle-w5-arrival")
			await advance(15.5)
			await shot("battle-w5-boss")
		await advance(140)
		if not check_wave(wave):
			return
		var history: Array = u.run.d.history
		if wave%2:
			await click("skip")
		else:
			u._process(1.9)
			await frame()
		check(history.size()==wave and not u.stage.visible and not u.run.commit_battle_result(),"exactly once")
		if wave==5:
			break
		var r: Dictionary = u.run.d.reward
		if wave==4:
			await shot("reward")
			await click("next")
			check(u.reward.modal=="skip" and r.remains.size()==2,"skip consequence")
			await click("close")
		await click("ledger")
		await click("close")
		var pick: String = r.choices[0]
		if wave==1:
			pick = "brute"
		else:
			var card := Units.resolve_card(u.prep.cards[u.prep.barracks[2].card_id])
			for k in r.choices:
				if Units.DEFS[k].native not in card.organs:
					pick = k
					break
		await click("pick/"+pick)
		additions.append("c%d"%u.prep.next_id)
		await click("claim")
		check(r.picked==pick and not u.regions.has("claim"),"single draft")
		for item in r.remains.duplicate():
			var action := "extract" if wave==1 else "abandon"
			if wave==1:
				additions.append("m%d"%u.prep.next_id)
			check(not u.regions.has("remain/"+item.id+"/store"),"no morgue")
			await click("remain/"+item.id+"/"+action)
			await click("accept")
		await click("next")
	await shot("recap-win")
	await click("rank/organ_amounts")
	await click("wave/4")
	await click("close")
	await click("again")
	check(u.prep.gold==20 and u.prep.cards.size()==2 and u.run.d.history.is_empty(),"fresh campaign")


func check_wave(wave: int) -> bool:
	print("UI W",wave," ",u.phase," tick=",u.view.tick," result=",u.view.result)
	var ok: bool = u.phase==(Campaign.REWARD if wave<5 else Campaign.CAMPAIGN_WIN)
	check(ok and u.recycle_time>0 and Store.load_run(slot).snapshot.phase==u.phase,"settled and saved")
	return ok


func loss() -> void:
	await click("camp/0")
	await click("assign/")
	await click("camp/1")
	await click("assign/")
	await click("start")
	await advance(130)
	check(u.phase==Campaign.CAMPAIGN_LOSS and not u.recycle_time,"lost without recycling")
	await shot("recap-loss")
	await click("again")


func recovery() -> void:
	var run := Campaign.new()
	check(City.confirm_build(run.d.city,0,"morgue").ok and run.start_battle(),"morgue fixture")
	while not run.battle.d.result:
		run.battle.step()
	check(Store.save(run.snapshot(),slot),"uncommitted snapshot")
	u.free()
	await mount()
	check(u.phase==Campaign.REWARD and u.run.d.history.size()==1,"auto commit")
	await click("continue")
	var reward: Dictionary = u.run.d.reward.duplicate(true)
	var initial: int = u.prep.gold
	var snapshot := u.run.snapshot()
	await click("next")
	await click("finish")
	check(u.prep.gold==initial+C.ABANDON*reward.remains.size() and u.run.d.wave_index==2,"skip compensation")
	check(Store.save(snapshot,slot),"reward fixture")
	u.free()
	await mount()
	await click("continue")
	check(u.run.d.reward==reward,"locked draft restored")
	var id: String = u.run.d.reward.remains[0].id
	await click("remain/"+id+"/store")
	await click("accept")
	await click("next")
	await click("finish")
	await click("page/city")
	await shot("prep-morgue")
	await click("remain/"+id+"/revive")
	await click("accept")
	check(not u.prep.morgue and u.prep.cards.size()==3,"stored revival")
