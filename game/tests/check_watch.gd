extends SceneTree
const Watch = preload("res://sim/watch.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	var s := Watch.new()
	_queued_orders(s)
	_last_step(s)
	s.start()
	var initial := s.snapshot()
	check(s.call_guard(0) and s.call_guard(1) and not s.call_guard(1), "starting stock")
	for i in 87:
		s.step()
	s.set_paused(true)
	var frozen := s.snapshot()
	for i in 240:
		s.step()
	check(frozen == s.snapshot(), "pause did not advance 12 seconds")
	check(s.burst() and not s.burst(), "one queued pulse")
	s.set_paused(false)
	s.step()
	check(s.events.filter(func(e: Dictionary) -> bool: return e.type == "burst").size() == 1, "single pulse")
	s.step()
	check(not s.events.any(func(e: Dictionary) -> bool: return e.type == "burst"), "no duplicate")
	s.start()
	check(s.snapshot() == initial, "reset")
	var control := Watch.new()
	control.start()
	check(s.arrivals == control.arrivals, "same seed schedule")
	var left := false
	var right := false
	for i in 2000:
		s.step()
		control.step()
		check(s.snapshot() == control.snapshot(), "replay " + str(i))
		for u in s.units:
			left = left or u.lane == 0
			right = right or u.lane == 1
		if s.phase != Watch.Phase.PLAY:
			break
	check(left and right and s.fire == 0 and s.phase == Watch.Phase.LOST, "unattended defeat")
	print("NO_INPUT tick=", s.tick, " breaches=", s.breaches)
	var done := s.snapshot()
	s.step()
	check(not s.call_guard(0) and not s.burst() and s.snapshot() == done, "terminal lock")
	for strategy in ["west","initial","both","active","optimal"]:
		s.start()
		for i in 2100:
			if i % 120 == 0 and (strategy != "initial" or i <= 240):
				if strategy == "west":
					s.call_guard(0)
				else:
					var side := 1 if s.guard_count(0) > s.guard_count(1) else 0
					s.call_guard(side)
					s.call_guard(1 - side)
			if strategy == "active" and i % 300 == 120:
				s.burst()
			if strategy == "optimal" and i % 20 == 0 and s.units.size() >= 5:
				s.burst()
			s.step()
			if s.phase != Watch.Phase.PLAY:
				break
		print(strategy, " tick=",s.tick," phase=",s.phase," fire=",s.fire," kills=",s.kills," breaches=",s.breaches)
		if strategy == "west":
			check(s.phase == Watch.Phase.LOST, "abandoning the east loses")
		if strategy == "active":
			check(s.phase == Watch.Phase.WON and s.wave == 3 and s.kills + s.breaches == s.arrivals.size(), "defended victory")
		s.start()
		check(s.snapshot() == initial, "repeat reset")
	print("WATCH_TESTS failures=", failures)
	quit(1 if failures else 0)

func _queued_orders(s: Watch) -> void:
	s.start()
	s.set_paused(true)
	check(not s.call_guard(-1) and not s.call_guard(2) and not s.burst(), "invalid commands")
	check(s.call_guard(0) and s.call_guard(0) and s.guard_count(0) == 2, "two west orders")
	s.step()
	check(s.units.is_empty() and s.stock == 0 and s.tick == 0, "orders wait under pause")
	s.set_paused(false)
	s.step()
	check(s.guard_count(0) == 2 and s.events.size() == 3, "two orders and first foe")
	check(s.units[1].dist - s.units[2].dist >= 47.9, "guard spacing")
	for i in Watch.CHARGE_TICKS - 2:
		s.step()
	check(s.stock == 0, "no early recharge")
	s.step()
	check(s.stock == 1 and not s.call_guard(0) and s.stock == 1, "full lane keeps charge")
	check(s.call_guard(1), "charge available to east")
	s.start()
	s.step()
	s.units[0].dist = Watch.GATE + 3
	s.call_guard(0)
	s.step()
	check(s.units[0].dist <= Watch.GATE + 3, "late guard cannot cause knockback")

func _last_step(s: Watch) -> void:
	s.start()
	s.arrivals = [{"lane":0,"code":"b","at":0},{"lane":1,"code":"s","at":0}]
	s.step()
	s.fire = 30
	for u in s.units:
		u.dist = Watch.GATE + 1
	s.step()
	check(s.breaches == 2 and s.fire == 0 and s.phase == Watch.Phase.LOST, "fire loss beats simultaneous clear")
