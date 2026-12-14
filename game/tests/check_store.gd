extends SceneTree
const Store = preload("res://platform/run_store.gd")
const Watch = preload("res://sim/watch.gd")
const Night = preload("res://view/night.gd")
var failures := 0
var root_path := "user://qa-journal-" + str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())

func verify(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func valid(row: Dictionary) -> bool:
	return Watch.new().restore_state(row)

func purge(path: String) -> void:
	for index in range(2):
		for suffix in ["",".tmp"]:
			var name := "%s-%d.sav%s" % [path,index,suffix]
			if FileAccess.file_exists(name):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(name))

func _journal() -> void:
	var store := Store.new(root_path)
	var w := Watch.new()
	w.prepare()
	var web := w.fuse(0,12)
	var first := w.dump_state()
	verify(store.load_latest().is_empty(), "initially empty")
	verify(store.save(first), "preparation saved")
	w.begin_night()
	w.play(web,0,true)
	var paid := w.dump_state()
	verify(store.save(paid), "paid order saved")
	var run := Store.new(root_path)
	var state := run.load_latest(valid)
	verify(state == paid, "latest snapshot intact")
	var clone := Watch.new()
	verify(clone.restore_state(state), "read snapshot")
	verify(clone.paused and clone.mana==1 and clone.towers.is_empty(), "restore before a paid order")
	clone.set_paused(false)
	clone.step()
	clone.step()
	verify(clone.towers.size()==1 and clone.mana==1, "order paid once")
	verify(run.save(clone.dump_state()), "rotation replaces the older slot")
	var damaged := FileAccess.open("%s-0.sav" % root_path,FileAccess.WRITE)
	damaged.store_32(42)
	damaged.close()
	verify(run.load_latest(valid)==paid and run.recovered, "corrupt primary recovers from other slot")
	var future := paid.duplicate(true)
	future.version = 1000
	verify(run.save(future) and run.load_latest(valid)==paid and run.recovered, "incompatible contents stay isolated")
	verify(run.finish(),"finish writes two empty markers")
	verify(run.load_latest(valid).is_empty(),"no resurrection after completion")
	purge(root_path)

func _ui() -> void:
	var night := Night.new()
	root.add_child(night)
	night.set_process(false)
	night.store = Store.new(root_path)
	night._read_continue()
	night._action("start")
	night._fuse(0,12)
	var hand := night.sim.hand.duplicate()
	night._action("home")
	verify(not night.saved.is_empty(),"return from forge")
	night._action("load")
	verify(night.sim.hand==hand and night.sim.phase==Watch.Phase.PREP,"restore preparation")
	night._action("begin")
	night.curtain.skip()
	night._drop(hand[0],0,true)
	night._process(.05)
	night._process(.20)
	night._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var data := night.sim.dump_state()
	night._action("home")
	night._action("load")
	verify(night.sim.paused and not night.sim.holding and night.sim.dump_state()==data,"background resume")
	night._process(35.0)
	verify(night.sim.dump_state()==data,"no background simulation")
	night.sound.set_muted(true)
	night.queue_free()
	purge(root_path)

func run() -> void:
	_journal()
	_ui()
	await create_timer(.35).timeout
	print("STORE_TESTS failures=",failures)
	quit(1 if failures else 0)
