extends SceneTree
const Watch = preload("res://sim/watch.gd")
const Cards = preload("res://data/cards.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	_matrix()
	_forge()
	_web()
	_mobile()
	_recovery()
	_invalid()
	_routes()
	print("FORGE_TESTS failures=",failures)
	quit(1 if failures else 0)

func _matrix() -> void:
	var outcomes := {}
	for body in [0,2,12]:
		for material in [1,3,4,13]:
			for deploy in [true,false]:
				var s := Watch.new()
				s.prepare()
				var plan := s.preview(body,material)
				check(plan.ok and not plan.effect.is_empty() and plan.effect.length()<=24,"valid preview")
				var id := s.fuse(body,material)
				check(s.kind(id)==plan.kind and s.trait_of(id)==plan["trait"] and s.card_name(id)==plan.name,"preview parity")
				outcomes[plan.name] = true
				s.begin_night()
				s.arrivals = [{"lane":0,"code":"B","at":0}]
				s.step()
				var foe := s.units[0]
				foe.dist = 180.0
				foe.next_attack = 35
				check(s.play(id,0,deploy),"product can be played")
				s.step()
				var tower: bool = plan.kind == Cards.TOWER
				if tower and not deploy:
					check(id in s.discard and s.towers.is_empty(),"one-shot volley")
				elif tower:
					check(s.towers[0].ability == plan["trait"],"tower inherits material")
				else:
					check(s.units[1].ability == plan["trait"] and s.units[1].role == plan.kind,"creature inherits material")
					check((s.units[1].expires > 0) != deploy,"summon duration")
				for i in 9:
					s.step()
				var damage := (12 if deploy else 36) if tower else (11 if plan.kind == Cards.SPIDER else 14)
				match plan["trait"]:
					Cards.TOWER: damage += 12
					Cards.GUARD: damage += 6
					Cards.SPIDER: check(foe.slow_until > s.tick, "web on hit")
					Cards.PULSE: check(foe.next_attack == 43,"attack delayed")
				check(foe.hp == 66-damage, "actual damage for " + plan.name)
	check(outcomes.size()==12,"three bodies by four abilities")
	print("FORGE_MATRIX ",outcomes.keys())

func _forge() -> void:
	var s := Watch.new()
	s.prepare()
	var initial := s.snapshot()
	check(s.hand == [0,1,2,3,4] and s.deck == [12,13,5,6,7,8,9,10,11],"opening")
	check(s.preview(0,12).name == "蛛网箭塔" and s.preview(12,0).name == "移动蜘蛛","reverse")
	check(s.fuse(0,0)==-1 and s.fuse(3,0)==-1 and s.fuse(77,0)==-1,"invalid pairs")
	s.step()
	check(initial==s.snapshot(),"preparation and cancel are free")
	var id := s.fuse(0,12)
	check(id==14 and not s.cards.has(0) and not s.cards.has(12) and s.cards.size()==13,"atomic consumption")
	check(s.hand[0]==id and s.card_name(1)=="箭塔" and s.trait_of(1)=="","same-name isolation")
	var once := s.snapshot()
	check(s.fuse(0,12)==-1 and s.fuse(id,1)==-1 and s.fuse(1,id)==-1 and once==s.snapshot(),"no second use")
	var other := s.fuse(13,5)
	check(s.hand[0]==other and s.hand[1]==id and s.hand.size()==5,"deck materials to opening hand")
	var restored := _roundtrip(s)
	check(restored.snapshot()==s.snapshot(),"prep restore")
	check(s.begin_night() and not s.begin_night() and s.fuse(1,4)==-1,"forge only before play")
	s.prepare()
	check(s.snapshot()==initial,"fresh preparation")
	s.damaged.append(1)
	check(not s.preview(1,2).ok and not s.preview(2,1).ok,"broken cards")
	s.prepare()
	s.hand.erase(0)
	s.stationed[0] = 1
	var tower := Watch.Tower.new()
	tower.id=0
	tower.lane=1
	tower.hp=1
	s.towers.append(tower)
	check(not s.preview(2,0).ok,"stationed card is never a material")
	id=s.fuse(0,12)
	check(tower.id==id and tower.hp==1 and tower.ability==Cards.SPIDER and s.stationed[id]==1,"in-place upgrade")

func _web() -> void:
	var s := Watch.new()
	var control := Watch.new()
	for game in [s,control]:
		game.prepare()
		var id: int = game.fuse(0,12) if game==s else 0
		game.begin_night()
		game.play(id,0,true)
		for i in 60:
			game.step()
	var target := s.units[0]
	check(s.units[0].hp==control.units[0].hp and target.dist > control.units[0].dist,"web slows, damage unchanged")
	check(target.slow_until > s.tick and control.units[0].slow_until==0,"normal tower unaffected")
	s.towers[0].next_attack = s.tick+200
	while s.tick < target.slow_until:
		s.step()
	var before := target.dist
	s.step()
	check(is_equal_approx(before-target.dist,target.speed*Watch.STEP),"slow expires")

func _mobile() -> void:
	var s := Watch.new()
	s.prepare()
	var id := s.fuse(12,0)
	s.begin_night()
	check(s.play(id,0,true) and s.count_at(0,Cards.GUARD)==1,"shared garrison")
	var shot := false
	for i in 65:
		s.step()
		for event in s.events:
			if event.type=="arrow" and event.has("source"):
				var source: Watch.Unit = event.source
				shot = shot or source.role==Cards.SPIDER and source.dist > source.previous and event.unit.dist-source.dist > 76
	check(shot,"moving spider fired before contact")
	check(not s.play(2,0,true) and s.play(2,0,false),"one guard slot plus aid")

func _roundtrip(s: Watch) -> Watch:
	var data: Variant = bytes_to_var(var_to_bytes(s.dump_state()))
	var restored := Watch.new()
	check(restored.restore_state(data),"decode ordinary variants at " + str(s.tick))
	check(not restored.holding and restored.paused==(s.phase==Watch.Phase.PLAY),"resume policy")
	check(restored.dump_state()==s.dump_state(),"full state fidelity")
	return restored

func _recovery() -> void:
	var s := Watch.new()
	s.prepare()
	var web := s.fuse(0,12)
	var mobile := s.fuse(13,1)
	s.begin_night()
	s.play(web,0,true)
	for i in 65:
		s.step()
	s.set_paused(true)
	check(s.play(mobile,1,true),"paid order")
	s.holding=true
	var restored := _roundtrip(s)
	restored.step()
	check(restored.tick==65,"remains frozen")
	s.holding=false
	s.set_paused(false)
	restored.set_paused(false)
	var saved := 0
	for i in 2000:
		if i % 60 == 40 and not s.hand.is_empty():
			var card := s.hand[0]
			var side := 1 if s.enemy_count(1)>s.enemy_count(0) else 0
			check(s.play(card,side,false)==restored.play(card,side,false),"resumed card order")
		s.step()
		restored.step()
		check(s.snapshot()==restored.snapshot(),"same next step at " + str(s.tick))
		if i==0:
			check(restored.units.filter(func(u:Watch.Unit)->bool: return u.card==mobile).size()==1,"paid order fires once")
		if i%95==5:
			restored=_roundtrip(s)
			restored.set_paused(false)
			saved+=1
		if s.phase!=Watch.Phase.PLAY:
			break
	_roundtrip(s)
	print("FORGE_REPLAY tick=",s.tick," fire=",s.fire," restores=",saved)
	var plain := Watch.new()
	plain.start()
	for i in 331:
		plain.step()
	_roundtrip(plain)

func _invalid() -> void:
	var s := Watch.new()
	s.prepare()
	s.begin_night()
	s.play(0,0,true)
	for i in 63:
		s.step()
	s.play(1,1,false)
	var original := s.snapshot()
	for key in s.dump_state().keys():
		var broken := s.dump_state()
		broken[key] = Vector2.ZERO
		check(not s.restore_state(broken),"invalid top-level field " + key)
	var bad := s.dump_state()
	bad.hand.append(0)
	check(not s.restore_state(bad),"duplicate card")
	bad=s.dump_state()
	bad.version+=1
	check(not s.restore_state(bad),"unknown version")
	bad=s.dump_state()
	bad.units[0].dist=NAN
	check(not s.restore_state(bad),"non-finite position")
	bad=s.dump_state()
	bad.towers[0].id=99
	check(not s.restore_state(bad),"missing tower")
	bad=s.dump_state()
	bad.commands.append({"id":0,"side":0,"deploy":true})
	check(not s.restore_state(bad),"already executed order")
	bad=s.dump_state()
	bad.erase("shuffle")
	check(not s.restore_state(null) and not s.restore_state({}) and not s.restore_state(bad),"missing state")
	check(s.snapshot()==original,"reject without mutating live state")

func _routes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1214
	for mobile in [false,true]:
		var minimum := Watch.FIRE_MAX
		var wins := 0
		for trial in 12:
			var s := Watch.new()
			s.prepare()
			var id := s.fuse(12,0) if mobile else s.fuse(0,12)
			s.begin_night()
			var schedule := [[0,id,0,true],[70,1,1,true],[186,5,0,true],[330,7,1,true],
				[435,2,0,true],[555,4,1,true],[655,3,1,false],[715,6,0,false],
				[905,9,1,false],[955,11,0,false],[1020,8,0,false],[1070,10,1,false]]
			for order in schedule:
				var at: int = order[0] + rng.randi_range(0,18)
				while s.tick < at and s.phase == Watch.Phase.PLAY:
					s.step()
				s.play(order[1],order[2],order[3])
			for j in 1000:
				if s.phase != Watch.Phase.PLAY:
					break
				s.step()
			if s.phase == Watch.Phase.WON:
				wins += 1
			minimum = mini(minimum,s.fire)
		print("FORGE_ROUTE mobile=",mobile," wins=",wins," min_fire=",minimum)
