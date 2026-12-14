extends SceneTree
const Night = preload("res://view/night.gd")
const Watch = preload("res://sim/watch.gd")
const JourneyUI = preload("res://tests/check_journey_ui.gd")
var failures := 0
var night: Night
var stamps := 0
var visual := "--visual" in OS.get_cmdline_user_args()
var gray := "--gray" in OS.get_cmdline_user_args()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	_run.call_deferred()

func _press(name: String, down: bool, index:=0, cancel:=false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = night.hud.to_global(night.hud.boxes[name].get_center())
	e.pressed = down
	e.canceled = cancel
	night.hud._input(e)

func _tap(name: String, index := 0) -> void:
	_press(name,true,index)
	_press(name,false,index)

func _shot(label: String) -> void:
	if not visual or (gray and label!="battle"):
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if gray:
		frame.convert(Image.FORMAT_L8)
		label += "-no-text-gray"
	var folder := ProjectSettings.globalize_path("res://../build/verify-s2")
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("%d-%s.png"%[frame.get_width(),label])
	check(frame.get_height()==720 and frame.save_png(path)==OK,"render "+label)
	print("WORKSHOP_FRAME ",path)

func _ritual(span: float) -> void:
	night._action("start")
	night.curtain.skip()
	var w := night.sim
	var hud := night.hud
	var forge := hud.forge
	forge.instant = false
	stamps = 0
	# Assemble a camp with all five zones, including a worn, stationed east tower.
	for lane in 2:
		var tower := Watch.Tower.new()
		tower.id = 5+2*lane
		tower.lane = lane
		tower.hp = 3-lane
		w.deck.erase(tower.id)
		w.towers.append(tower)
		w.stationed[tower.id] = lane
	w.materials.append(w._add_card("wolf"))
	var spare := w._add_card("tower")
	w.deck.insert(2,spare)
	hud.configure(span,w)
	check(forge._groups.size()==5,"five distinct zones")
	for key in hud.boxes:
		var area: Rect2 = hud.boxes[key]
		if key.begins_with("pick:"):
			check(area.size.x>=120,"inventory hit width "+key)
		check(area.size.x>=48 and area.size.y>=48 and absf(area.get_center().x)+area.size.x*.5<=span*.5,
			"touch size and bounds "+key)
	await _shot("web-tower")
	_tap("swap")
	check(forge.preview.name=="移动蜘蛛","swap before committing")
	await _shot("mobile")
	_tap("swap")
	_tap("next_page")
	check(forge.page==1 and hud.boxes.has("pick:11"),"page forward")
	_tap("back_page")
	check(forge.preview.name=="蛛网箭塔" and forge.page==0,"page back keeps recipe")
	_tap("confirm")
	var product := forge.last
	var committed := w.dump_state()
	check(forge.playing() and stamps==0 and w.hand[0]==product,"commit before animation")
	if not night.sound._silent():
		check(night.sound._last_ms.has("stitch"),"stitch on commit")
	hud._process(.49)
	await _shot("stitch")
	hud._process(.24)
	await _shot("flip")
	hud._process(.12)
	check(forge.playing() and stamps==1,"stamp at impact")
	if not night.sound._silent():
		check(night.sound._last_ms.has("stamp"),"stamp cue on landing")
	await _shot("land")
	hud._process(.16)
	check(not forge.playing() and stamps==1 and committed==w.dump_state(),"natural completion once")
	await _shot("result")
	_tap("clear")
	await _shot("empty")
	w.relics.append("mutate")
	_tap("pick:%d"%product)
	_tap("pick:1")
	check(forge.preview.name=="连弩蛛网箭塔","second trait preview")
	await _shot("mutation")
	_tap("confirm")
	var double := forge.last
	hud._process(.49)
	await _shot("double-stitch")
	check(w.second_of(double)=="tower" and not w.can_mutate(),"double graft spent once")
	_press("pick:7",true)
	check(not forge.playing() and stamps==2 and forge.base<0,"skip on press without selecting")
	_press("pick:7",false)
	_tap("pick:7")
	check(forge.base==7,"same-frame touch after skip")
	_tap("pick:14")
	_tap("confirm")
	check(w.towers[1].id==forge.last and w.stationed[forge.last]==1 and w.towers[1].hp==2
		and w.towers[1].ability=="wolf","in-place upgrade keeps lane and damage")
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = hud.to_global(Vector2.ZERO)
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		hud._input(mouse)
	_tap("pick:13")
	_tap("pick:%d"%spare)
	check(forge.preview.name=="移动蜘蛛" and stamps==3,"mouse skip and instant new pair")
	_tap("confirm")
	var spider := forge.last
	hud._process(.86)
	_tap("confirm")
	hud._process(1.0)
	check(stamps==4 and not forge.playing(),"skip after impact never duplicates stamp")
	_tap("tab:scout")
	_tap("begin")
	night.curtain.skip()
	check(w.play(double,0,true),"deploy double tower")
	for i in 15: night._process(.25)
	check(w.play(spider,1,true),"deploy mobile")
	for i in 6: night._process(.25)
	await _shot("battle")

func _run() -> void:
	night = Night.new()
	if gray:
		night.hud.camp.indicators.free()
		night.hud.free()
		night.hud = JourneyUI.SilhouetteHUD.new()
		night.hud.card_face = JourneyUI.SilhouetteFaces.new()
	root.add_child(night)
	night.set_process(false)
	night.hud.set_process(false)
	night.hud.forge.landed.connect(func() -> void: stamps+=1)
	for span in [1280.0,1600.0]:
		if visual and not is_equal_approx(night.view_size.x,span):
			continue
		var hud := night.hud
		night._action("start")
		hud.configure(span,night.sim)
		hud.forge.instant = true
		var w := night.sim
		var start := w.dump_state()
		var forge := hud.forge
		check(forge.preview.name=="蛛网箭塔","suggestion")
		_tap("swap")
		check(forge.preview.name=="移动蜘蛛","reversed")
		_tap("clear")
		_press("pick:12",true)
		_tap("confirm",1)
		_press("pick:0",false,0,true)
		check(w.dump_state()==start and forge.base<0,"cancel and second touch")
		_press("pick:0",true)
		_press("pick:12",false)
		check(forge.base==12 and forge.donor==0 and forge.preview.name=="移动蜘蛛","drag direction")
		_tap("confirm")
		var product := w.hand[0]
		check(w.card_name(product)=="移动蜘蛛" and w.cards.size()==13,"swap result in starting hand")
		var sealed := w.dump_state()
		_tap("confirm")
		check(w.dump_state()==sealed,"no duplicate fusion")
		_tap("pick:1")
		_tap("pick:13")
		check(forge.preview.name=="蛛网箭塔","tap order")
		_tap("confirm")
		_tap("tab:scout")
		_tap("begin")
		night.curtain.skip()
		check(w.cards.size()==12 and w.phase==Watch.Phase.PLAY,"commit then fight")
		check(w.play(w.hand[0],1,true),"deploy tower")
		night._process(.1)
		for i in 13:
			night._process(.25)
		check(w.play(product,0,true),"deploy spider")
		night._process(.2)
		check(w.towers.size()==1 and w.towers[0].ability=="spider","tower independent")
		check(w.units.any(func(u: Watch.Unit)->bool: return u.card==product and u.role=="spider" and u.ability=="tower"),"mobile independent")
		await _ritual(span)
	night.sound.set_muted(true)
	night.queue_free()
	await create_timer(.35).timeout
	print("WORKSHOP_TESTS failures=",failures)
	quit(1 if failures else 0)
