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

func _run() -> void:
	night = Night.new()
	root.add_child(night)
	night.set_process(false)
	for span in [1280.0,1600.0]:
		var hud := night.hud
		hud.configure(span,night.sim)
		night._action("start")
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
	night.sound.set_muted(true)
	night.queue_free()
	await create_timer(.35).timeout
	print("WORKSHOP_TESTS failures=",failures)
	quit(1 if failures else 0)
