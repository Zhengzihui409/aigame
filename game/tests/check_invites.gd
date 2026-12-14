extends SceneTree
const Watch = preload("res://sim/watch.gd")
const Cards = preload("res://data/cards.gd")
const ROUTE := [[0,14,0,true],[70,1,1,true],[186,5,0,true],[330,7,1,true],
	[435,2,0,true],[555,4,1,true],[655,3,1,false],[715,6,0,false],
	[905,9,1,false],[955,11,0,false],[1020,8,0,false],[1070,10,1,false]]
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	_plan()
	_loss()
	_routes()
	_rewards()
	_repairs()
	_bonus()
	print("INVITE_TESTS failures=",failures)
	quit(1 if failures else 0)

func _conserve(s: Watch) -> void:
	var actual := []
	for zone in [s.deck,s.hand,s.discard,s.materials,s.stationed.keys()]:
		actual.append_array(zone)
	actual.sort()
	var expected := s.cards.keys()
	expected.sort()
	check(actual == expected,"each live ID belongs to one zone")
	for id in s.damaged:
		check(id in s.discard and id not in s.deck,"damaged towers stay out")

func _reload(s: Watch) -> Watch:
	_conserve(s)
	var copy := Watch.new()
	check(copy.restore_state(bytes_to_var(var_to_bytes(s.dump_state()))),"read at " + str(s.tick))
	check(copy.dump_state()==s.dump_state(),"exact recovery at " + str(s.tick))
	if s.phase==Watch.Phase.PLAY:
		check(copy.paused,"pause after load")
		copy.set_paused(s.paused)
	return copy

func _plan() -> void:
	var s := Watch.new()
	s.prepare()
	var first := s.snapshot()
	var mandatory := s.arrivals.duplicate(true)
	check(mandatory.size()==41 and s.offers().size()==3,"mandatory plus three optional groups")
	check(s.choose_offer(0,0) and s.choose_offer(1,1) and s.choose_offer(-1),"change and cancel")
	check(not s.choose_offer(9) and not s.choose_offer(1,-1) and first==s.snapshot(),"cancel without mutation")
	for id in 3:
		for side in 2:
			s.prepare()
			var plan := s.offers()[id]
			check(s.choose_offer((id+1)%3,1-side) and s.choose_offer(id,side),"last choice")
			check(s.arrivals==mandatory,"no early spawns")
			s=_reload(s)
			check(s.begin_night() and not s.choose_offer(-1) and not s.begin_night(),"locked at begin")
			var base := []
			var extras := 0
			var last := -1
			for row in s.arrivals:
				check(row.at>=last,"arrival order")
				last=row.at
				if row.invited:
					check(row.lane==side and row.code==plan.code and row.at==(plan.time+plan.gap*extras)*Watch.HZ,"advertised add")
					extras+=1
				else:
					base.append(row)
			check(base==mandatory and extras==plan.count,"same 41 plus promised group")
			_reload(s)

func _loss() -> void:
	var s := Watch.new()
	s.prepare()
	s.choose_offer(0,1)
	s.begin_night()
	for i in 400:
		s.step()
	s=_reload(s)
	check(s.phase==Watch.Phase.LOST and s.loot().is_empty(),"no defeat loot")
	check(not s.claim(0,"revive") and not s.advance_night(),"no progression on defeat")

func _play(id: int, side: int, jitter: RandomNumberGenerator = null) -> Watch:
	var s := Watch.new()
	s.prepare()
	s.fuse(0,12)
	s.choose_offer(id,side)
	s.begin_night()
	var index := 0
	var target := 0
	var invited := 0
	var notices := 0
	for step in 1800:
		if index < ROUTE.size() and step == target:
			var order: Array = ROUTE[index]
			s.play(order[1],order[2],order[3])
			index+=1
			if index<ROUTE.size():
				target = ROUTE[index][0] + (jitter.randi_range(0,18) if jitter else 0)
		s.step()
		for e in s.events:
			if e.type=="spawn" and e.unit.invited:
				invited+=1
				check(e.unit.lane==side,"invited unit lane")
				if invited==1 and jitter==null:
					_reload(s)
			if e.type=="invitation":
				notices+=1
				check(e.side==side and e.offer_id==id,"invitation notification")
		if s.phase!=Watch.Phase.PLAY:
			break
	if s.phase==Watch.Phase.WON:
		check(notices==int(id>=0),"one notification")
		check(invited == (s.offers()[id].count if id>=0 else 0),"all promised arrivals")
	return s

func _routes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=1214
	for id in 3:
		for side in 2:
			var s := _play(id,side)
			var wins := 0
			var minimum := 100
			for i in 10:
				var run := _play(id,side,rng)
				wins += int(run.phase==Watch.Phase.WON)
				minimum = mini(run.fire,minimum)
			if id != 0 or side == 0:
				check(wins==10 and s.phase==Watch.Phase.WON,"defended invited route")
			print("INVITE_ROUTE id=",id," side=",side," tick=",s.tick," fire=",s.fire,
				" kills=",s.kills," damaged=",s.damaged," jitter_wins=",wins," min=",minimum)

func _rewards() -> void:
	var plain := _play(-1,0)
	check(plain.loot().is_empty() and not plain.claim(0,"sell") and plain.gold==0,"skip without reward")
	check(plain.advance_night() and plain.night==2,"skip permits rematch")
	for id in 3:
		var s := _reload(_play(id,0))
		var offer := s.offers()[id]
		var stock := s.cards.size()
		check(s.loot().reward==offer.reward and not s.loot().claimed,"promised drop")
		check(not s.ready_next() and not s.advance_night(),"cannot bypass pending reward")
		check(not s.claim((id+1)%3,"sell") and not s.claim(id,"discard"),"invalid claim")
		var before := s.dump_state()
		for action in ["revive","extract","sell"]:
			check(s.restore_state(before),"replay same settlement")
			check(s.claim(id,action),"accepted choice")
			var card: int = s.loot().card
			var garrison := s.stationed.duplicate()
			s = _reload(s)
			var once := s.snapshot()
			check(not s.claim(id,"sell") and not s.claim(id,"extract") and not s.claim(id,"revive")
				and once==s.snapshot(),"no double payment after load")
			check(s.cards.size()==stock+int(action!="sell"),"single card or gold")
			check(s.ready_next() and s.advance_night() and not s.advance_night(),"advance once")
			check(s.night==2 and s.stationed==garrison and s.fire==100 and s.tick==0
				and s.mana==3 and s.arrivals.size()==41 and s.offer_id==-1,"preserved garrison, fresh clocks")
			s = _reload(s)
			match action:
				"revive":
					check(s.hand.front()==card and s.card_name(card)==offer.reward,"revival enters opening hand")
					for old in s.stationed.keys():
						if Cards.is_fighter(s.kind(old)) and s.stationed[old]==0:
							check(s.recall(old),"recall old guard")
					check(s.begin_night() and s.play(card,0,true),"revived card deploys next night")
					s.step()
					s = _reload(s)
					check(s.units.any(func(u: Watch.Unit) -> bool: return u.card==card),"revived unit on field")
				"extract":
					check(s.materials==[card] and s.card_name(card)==offer.material,"unique organ")
					check(not s.preview(card,1).ok and card not in s.hand and card not in s.deck,"material only")
					var preview := s.preview(1,card)
					check(preview.ok and preview.effect == offer.effect,"advertised material")
					var result := s.fuse(1,card)
					check(result>=0 and result in s.stationed and s.materials.is_empty() and s.trait_of(result)==offer.kind,"in-place extraction")
					check(not s.cards.has(card) and s.fuse(5,card)==-1,"material consumed once")
					check(s.begin_night() and not s.play(card,0,true),"material cannot be played")
					s.step()
					_reload(s)
				"sell":
					check(s.gold==offer.gold and card==-1 and s.materials.is_empty(),"payment only")
			s.prepare()
			var fresh := Watch.new()
			fresh.prepare()
			check(s.snapshot()==fresh.snapshot(),"new run has no previous rewards")

func _repairs() -> void:
	var s := _play(2,0)
	check(s.claim(2,"sell") and s.gold==4,"repair budget")
	# Keep an intact tower, one wounded tower and one ruin for the next preparation.
	var worn := s.towers[0]
	worn.hp=1
	var ruined := s.towers.pop_back() as Watch.Tower
	s.stationed.erase(ruined.id)
	s.discard.append(ruined.id)
	s.damaged.append(ruined.id)
	check(not s.repair(ruined.id) and s.advance_night(),"repair in preparation only")
	s = _reload(s)
	check(s.needs_repair(worn.id) and s.needs_repair(ruined.id),"retain both conditions")
	check(not s.recall(worn.id) and s.gold==4,"no free repair via recall")
	check(s.repair(worn.id) and not s.repair(worn.id) and s.gold==2,"wounded tower paid once")
	check(s.recall(worn.id) and not s.recall(worn.id) and worn.id in s.hand,"recall once")
	check(s.repair(ruined.id) and s.gold==0 and ruined.id in s.hand and ruined.id not in s.discard,"rebuild ruin")
	check(s.damaged.is_empty(),"no obsolete damage markers")
	s = _reload(s)
	check(s.begin_night() and s.play(ruined.id,0,true),"repaired card deployable")
	s.step()
	_reload(s)

func _bonus() -> void:
	var s := Watch.new()
	s.prepare()
	var target := Watch.Unit.new(1,0,"B",0)
	check(s._on_hit(Cards.ARMOR,target)==18 and s._on_hit(Cards.WOLF,target)==0,"heavy bonus")
	target.hp=33
	check(s._on_hit(Cards.WOLF,target)==12,"wolf half-health threshold")
	check(s._on_hit(Cards.ARMOR,Watch.Unit.new(2,0,"b",0))==0,"no armor bonus on light enemies")
