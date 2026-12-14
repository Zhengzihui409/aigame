extends SceneTree
const Watch = preload("res://sim/watch.gd")
const Cards = preload("res://data/cards.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	_resources()
	_orders()
	_recycle()
	_last_step()
	_compare()
	_replay()
	print("WATCH_TESTS failures=", failures)
	quit(1 if failures else 0)

func _conserve(s: Watch) -> void:
	var ids: Array = []
	for zone in [s.hand, s.deck, s.discard, s.stationed.keys()]:
		ids.append_array(zone)
	ids.sort()
	check(ids == range(12), "all 12 unique card IDs in exactly one zone")
	for id in s.damaged:
		check(id in s.discard, "damage is a flag on discard")
	check(s.mana >= 0 and s.mana <= 8 and s.hand.size() <= 8, "resource bounds")

func _resources() -> void:
	var s := Watch.new()
	s.start()
	check(s.hand == [0,1,2,3,4] and s.deck.size() == 7 and s.mana == 3, "opening")
	for i in 320:
		if i in [59,79,239]:
			s.set_paused(true)
			var frozen := s.snapshot()
			for j in 240:
				s.step()
			check(frozen == s.snapshot(), "pause on resource boundary")
			s.set_paused(false)
		s.step()
		check(s.mana == mini(8,3+s.tick/60), "regen at 3s")
		check(s.hand.size() == mini(8,5+s.tick/80), "draw at 4s")
		_conserve(s)
	check(s.hand.size() == 8 and s.deck == [8,9,10,11], "skip full hand at 16s")
	check(s.play(0,0,true), "make space")
	s.step()
	check(s.hand.size() == 7, "no stored draw")

func _orders() -> void:
	var s := Watch.new()
	s.start()
	var initial := s.snapshot()
	check(not s.play(-1,0,true) and not s.play(0,2,true) and not s.play(3,0,true)
		and not s.play(0,0,false) and s.snapshot() == initial, "invalid target is free")
	s.step()
	s.set_paused(true)
	check(s.play(0,0,true) and not s.play(0,1,true) and not s.play(1,1,true), "reserve card and cost")
	check(s.play(1,0,false) and s.mana == 0 and s.hand.size() == 3 and s.deck.size() == 7
		and s.discard == [1] and s.stationed == {0:0}, "deploy and volley")
	var frozen := s.snapshot()
	for i in 240:
		s.step()
	check(s.snapshot() == frozen and s.towers.is_empty() and s.kills == 0, "orders wait")
	s.set_paused(false)
	s.step()
	check(s.towers.size() == 1 and s.kills == 1 and s.mana == 0, "orders execute once")
	s.step()
	check(s.events.is_empty() and s.towers.size() == 1 and s.kills == 1, "no repeat")
	s.start()
	for i in 180:
		s.step()
	check(s.play(0,0,true) and s.play(1,0,true) and not s.play(5,0,true)
		and s.mana == 2 and 5 in s.hand, "two towers maximum including pending")
	s.start()
	s.step()
	s.units[0].dist = Watch.GATE + 3
	check(s.play(2,0,true), "guard")
	s.step()
	check(s.units[0].dist <= Watch.GATE + 3, "late guard cannot knock back")
	s.units[1].hp = 0
	s.step()
	check(s.stationed.is_empty() and s.discard == [2] and s.damaged.is_empty(), "fallen guard")
	s.start()
	for i in 100:
		s.step()
	check(s.play(2,0,true) and not s.play(4,0,true) and s.play(4,0,false), "one guard plus rescue")
	s.step()
	check(s.count_at(0,Cards.GUARD) == 1 and s.discard == [4], "rescue has no slot")
	s.start()
	check(s.play(2,1,false) and not s.play(4,1,false), "reserve one rescue")
	for i in 120:
		s.step()
	check(s.units.any(func(u: Watch.Unit) -> bool: return u.expires > 0), "rescue lasts 6s")
	s.step()
	check(s.units.all(func(u: Watch.Unit) -> bool: return u.expires < 0)
		and s.discard == [2], "rescue departs without duplicate")
	s.start()
	for i in 110:
		s.step()
	var west := s.units[0]
	var east := s.units[2]
	var distance := west.dist
	check(s.play(3,0,false), "pulse")
	s.step()
	check(west.hp == 10 and west.dist > distance and east.hp == east.max_hp, "pulse only west")

func _recycle() -> void:
	var s := Watch.new()
	s.start()
	s.arrivals = [{"lane":1,"code":"b","at":0},{"lane":1,"code":"b","at":2},
		{"lane":1,"code":"b","at":4},{"lane":0,"code":"s","at":8}]
	check(s.play(0,1,true), "station east")
	for i in 3:
		s.step()
		s.units[0].dist = Watch.GATE + 1
		s.step()
	check(s.damaged == [0] and s.discard == [0] and s.stationed.is_empty(), "three east leaks destroy tower")
	var order: Array = []
	for i in 2:
		s.start()
		s.hand.assign([0,1,2])
		s.deck.clear()
		s.discard.assign([3,4,5,6,7,8,9,11])
		s.damaged.assign([5])
		s.stationed[10] = 0
		for j in 5:
			s._draw_card()
			_conserve(s)
		check(s.discard == [5] and s.deck.size() == 2, "shuffle only eligible cards")
		if i == 0:
			order = s.hand.duplicate()
		else:
			check(order == s.hand, "repeatable independent shuffle")
	s.hand.clear()
	s.deck.clear()
	s._draw_card()
	check(s.hand.is_empty() and s.discard == [5], "damaged only")

func _last_step() -> void:
	var s := Watch.new()
	s.start()
	s.arrivals = [{"lane":0,"code":"b","at":0},{"lane":1,"code":"s","at":0}]
	s.step()
	s.fire = 30
	for u in s.units:
		u.dist = Watch.GATE + 1
	s.step()
	check(s.breaches == 2 and s.fire == 0 and s.phase == Watch.Phase.LOST, "loss beats simultaneous clear")

func _compare() -> void:
	var fires := []
	for deploy in [true,false]:
		var s := Watch.new()
		s.start()
		check(s.play(0,0,true), "west tower")
		for i in 195:
			if i == 120:
				check(s.play(1,0 if deploy else 1,deploy), "tower or volley")
			s.step()
		print("WEST_TOWER deploy_second=",deploy," tick=",s.tick," fire=",s.fire," kills=",s.kills," breaches=",s.breaches)
		fires.append(s.fire)
	check(fires[0] < fires[1], "early volley saves fire")

func _replay() -> void:
	var orders := {0:[0,0,true], 80:[1,1,true], 190:[5,0,true], 310:[7,1,true],
		440:[2,0,true], 560:[4,1,true], 900:[3,1,false], 940:[6,0,false]}
	for strategy in ["NONE", "TOWERS", "ACTIVE"]:
		var s := Watch.new()
		var control := Watch.new()
		s.start()
		control.start()
		var initial := s.snapshot()
		check(s.arrivals.size() == 41 and s.arrivals == control.arrivals,"same 41 arrivals")
		for i in 2000:
			if orders.has(i) and strategy != "NONE" and (strategy == "ACTIVE" or i <= 310):
				var o: Array = orders[i]
				check(s.play(o[0],o[1],o[2]) and control.play(o[0],o[1],o[2]), "scheduled order")
			s.step()
			control.step()
			_conserve(s)
			check(s.snapshot() == control.snapshot(), "replay " + str(i))
			if s.phase != Watch.Phase.PLAY:
				break
		print(strategy," tick=",s.tick," phase=",s.phase," fire=",s.fire," kills=",s.kills," breaches=",s.breaches)
		if strategy == "ACTIVE":
			check(s.phase == Watch.Phase.WON and s.wave == 3 and s.kills+s.breaches == 41,"defended victory")
		else:
			check(s.phase == Watch.Phase.LOST, "idle defeat")
		var done := s.snapshot()
		s.step()
		check(not s.play(2,1,false) and s.snapshot() == done,"terminal lock")
		s.start()
		check(s.snapshot() == initial,"reset")
