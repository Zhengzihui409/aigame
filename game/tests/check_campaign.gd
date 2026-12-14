extends SceneTree
const Watch = preload("res://sim/watch.gd")
const Journey = preload("res://data/campaign.gd")
const Cards = preload("res://data/cards.gd")
const Player = preload("res://tests/campaign_player.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize() -> void:
	_catalog()
	_new_cards()
	_relics()
	_bells()
	_mutation()
	_king()
	_state()
	_full()
	_history_edges()
	print("CAMPAIGN_TESTS failures=",failures)
	quit(1 if failures else 0)

func _catalog() -> void:
	check(Cards.BUILDINGS.size()==5 and Cards.FIGHTER_CODES.size()==6 and Cards.SPELLS.size()==4,"card counts")
	var card_pool := {}
	var relic_pool := {}
	for value in 40:
		var picks: Array[String]=[]
		var relics: Array[String]=[]
		for n in range(1,5):
			var cards := Journey.card_draft(value,n,picks)
			var relics_now := Journey.relic_draft(value,n,relics)
			check(cards.size()==3 and relics_now.size()==3,"three choices")
			if n==3:
				check("mutate" in relics_now,"guaranteed mutation")
			for card in cards:
				card_pool[card]=true
			for key in relics_now:
				relic_pool[key]=true
			picks.append(cards[0])
			relics.append(relics_now[0])
	for card in Cards.PACK:
		card_pool[card]=true
	var s := Watch.new()
	s.campaign()
	for row in s.offers():
		card_pool[row.kind]=true
	check(card_pool.size()==15 and relic_pool.size()==8,"all rewards reachable")
	var previous := 0
	for n in range(1,6):
		var a := Journey.schedule(1214,n,20)
		var b := Journey.schedule(1785,n,20)
		check(a!=b and a==Journey.schedule(1214,n,20),"seeded attack")
		check(a.size()>previous and a.is_same_typed(b),"pressure increases")
		previous=a.size()
		for i in range(1,a.size()):
			check(a[i].at>=a[i-1].at,"schedule sorted")
		check(a.filter(func(v: Dictionary)->bool: return v.code=="K").size()==int(n==5),"one monarch")
	check(not s.can_fuse() and not s.can_invite() and not s.choose_offer(1) and s.fuse(0,1)==-1,"first night limits")
	check(not s.pick_card(Cards.BELL) and not s.pick_relic("mirror"),"no early rewards")

# Small fixed encounters isolate a single mechanic. The full campaigns below
# use only legal player actions and unmodified seeded formations.
func _encounter() -> Watch:
	var s := Watch.new()
	s.campaign()
	s.begin_night()
	s.arrivals.clear()
	for i in 4:
		s.arrivals.append({"code":"B","lane":0,"at":0})
	s.arrivals.append({"code":"B","lane":1,"at":0})
	s.step()
	for u in s.units:
		u.dist=380+u.id*29
	return s

func _give(s: Watch, body: String, ability := "") -> int:
	var id := s._add_card(body,ability)
	s.hand.push_front(id)
	return id

func _new_cards() -> void:
	for body in Journey.NEW_CARDS:
		var s := _encounter()
		var id := _give(s,body)
		var foe := s.units[0]
		if not Cards.is_spell(body):
			check(s.play(id,0,true),"permanent " + body)
			s.step()
			match body:
				Cards.FROST:
					check(foe.hp==58 and foe.slow_until>s.tick and s.units[3].hp==58,"lamp slows all")
				Cards.FURNACE:
					check(foe.hp==52 and foe.burn_left==3,"area burn")
					for i in 20:
						s.step()
					check(foe.hp==49,"burn over time")
				Cards.MINT:
					for i in 180:
						s.step()
					check(s.gold==1,"mint period")
				Cards.RAVEN:
					check(s.units[3].hp==51 and foe.hp==66,"rear enemy selected")
				Cards.HEALER:
					var healer := s.units.back() as Watch.Unit
					healer.hp-=18
					for i in 40:
						s.step()
					check(healer.hp==healer.max_hp-8,"periodic healing")
				Cards.BELL:
					check(foe.hp==66,"bell waits for deaths")
		s=_encounter()
		id=_give(s,body)
		s.fire=55
		check(s.play(id,0,false),"tactic " + body)
		s.step()
		check(id in s.discard and s.stationed.is_empty(),"consumed as tactic")
		match body:
			Cards.BIND: check(s.units[0].root_until>s.tick and s.units[3].hp==54,"bind lane")
			Cards.HEAL: check(s.fire==75,"healing spell")
			Cards.CHAIN: check(s.units[2].hp==30 and s.units[3].hp==66,"chain cap")
			Cards.MINT: check(s.mana==4,"mint mana")
			Cards.HEALER,Cards.RAVEN: check(s.units.back().expires>0,"summoned briefly")
			_: check(s.units[0].hp<66,"tactic hits")

func _relics() -> void:
	var s := _encounter()
	s.relics.append("echo")
	s.play(2,0,false)
	s.step()
	check(s.units.filter(func(u: Watch.Unit)->bool:return u.expires>0).size()==2,"one copy, no recursion")
	s=_encounter()
	s.relics.append("lantern")
	s.units[0].dist=Watch.GATE+1
	s.step()
	check(s.fire==100 and s.mana==4 and s.breaches==1,"first breach shielded")
	s.units[0].dist=Watch.GATE+1
	s.step()
	check(s.fire==72,"second breach costs fire")
	s=_encounter()
	s.relics.append("notes")
	s.mana=8
	for i in 4:
		var count := s.hand.size()
		var id := _give(s,Cards.HEAL)
		s.play(id,0,false)
		s.step()
		check(s.hand.size()==count+int(i<3),"three note draws")
	s=_encounter()
	s.units[0].hp=0
	s.step()
	check(s.mana==5,"lord on first heavy")
	s.units[0].hp=0
	s.step()
	check(s.mana==5,"lord once")
	s.campaign()
	s.relics.append("hourglass")
	s.begin_night()
	s.step()
	check(s.units[0].slow_until==80,"wave slow")
	s.campaign()
	s.relics.append("kit")
	s.hand.erase(0)
	s.hand.erase(1)
	s.damaged.assign([0,1])
	s.discard.assign([0,1])
	check(s.repair(0) and not s.repair(1) and s.repair_cost()==2,"first repair free")
	s.campaign()
	s.night=3
	s.relics.append("bounty")
	s.choose_offer(1,0)
	s.begin_night()
	check(s.mana==4,"raid start bonus")
	s.arrivals=[{"at":0,"code":"s","lane":0}]
	s.step()
	s.units[0].hp=0
	s.step()
	check(s.phase==Watch.Phase.WON and s.gold==6,"raid victory bonus")

func _bells() -> void:
	var s := _encounter()
	var bell := _give(s,Cards.BELL,Cards.SPIDER)
	s.relics.append("mirror")
	s.play(bell,0,true)
	s.step()
	var last := s.units[4]
	var target := s.units[3]
	var times := []
	var t0 := s.tick
	for i in 41:
		if i%20==0: s.units[0].hp=0
		if i==20:
			s.set_paused(true)
			var before := s.snapshot()
			for j in 240: s.step()
			check(s.snapshot()==before,"bell freeze")
			s.set_paused(false)
		s.step()
		for e in s.events:
			if e.type=="bell": times.append(s.tick-1-t0)
	check(times==[0,40] and last.hp==26 and target.hp==26,"one mirrored pulse per cooldown")
	check(last.root_until==s.tick+40 and target.root_until==s.tick+40,"two seconds of roots")
	s=_encounter()
	s.play(_give(s,Cards.BELL),0,true)
	s.step()
	s.play(2,0,false)
	s.step()
	s.units.back().hp=0
	s.step()
	check(s.units[0].hp==66,"allied rescue death ignored")

func _mutation() -> void:
	var s := Watch.new()
	s.campaign()
	s.night=4
	s.relics.append("mutate")
	var base := s.fuse(0,_give(s,Cards.SPIDER))
	var before := s.snapshot()
	check(not s.preview(base,base).ok and s.snapshot()==before,"cancel free")
	var double := s.fuse(base,2)
	check(double>=0 and s.second_of(double)==Cards.GUARD and s.trait_of(double)==Cards.SPIDER,"two traits")
	check(not s.can_mutate() and s.fuse(double,3)==-1 and s.fuse(3,double)==-1,"sealed")
	s.begin_night()
	s.play(double,0,true)
	s.arrivals=[{"code":"B","at":0,"lane":0}]
	s.step()
	var target := s.units[0]
	target.dist=400
	s.step()
	check(target.hp==48 and target.slow_until>s.tick,"both traits hit")
	s.campaign()
	check(s.relics.is_empty() and not s.can_mutate(),"reset mutation")

func _king() -> void:
	var s := Watch.new()
	s.campaign()
	s.night=5
	s.begin_night()
	s.arrivals=[{"code":"K","at":0,"lane":0}]
	s.step()
	var king := s.units[0]
	king.next_cast=s.tick
	s.step()
	check(s.boss_status().casting and s.boss_status().left==4,"telegraph")
	s.play(3,0,false)
	s.step()
	check(not s.boss_status().casting and s.fire==100,"stagger interrupts")
	king.next_cast=s.tick
	s.step()
	king.hp-=48
	s.step()
	check(not s.boss_status().casting,"damage interrupts")
	king.hp=king.max_hp/2
	king.next_cast=s.tick
	s.step()
	check(king.stage==2 and king.cast_end>0,"rage")
	for i in 80: s.step()
	check(s.fire==68 and king.cast_end==0,"unanswered cast hits fire")
	s.relics.append("lantern")
	king.dist=Watch.GATE+1
	s.step()
	check(s.phase==Watch.Phase.LOST and s.fire==0,"monarch cannot be shielded")

func _state() -> void:
	var s:=Watch.new()
	s.campaign()
	s.begin_night()
	s.play(0,0,true)
	for i in 85: s.step()
	var state := s.snapshot()
	for key in s.dump_state().journey:
		var bad := s.dump_state()
		bad.journey[key]=null
		check(not s.restore_state(bad),"bad campaign field " + key)
	var broken:=s.dump_state()
	broken.journey.relics.append("mutate")
	check(not s.restore_state(broken),"unearned relic")
	broken=s.dump_state()
	broken.cards[2].kind=Cards.FROST
	check(not s.restore_state(broken),"unearned card")
	broken=s.dump_state()
	broken.cards[0].secondary=Cards.SPIDER
	check(not s.restore_state(broken),"illegal upgrade")
	broken=s.dump_state()
	broken.units[0].cast_end=100
	check(not s.restore_state(broken),"ordinary unit casting")
	check(s.snapshot()==state,"invalid load leaves run intact")

func _full() -> void:
	var p := Player.new()
	p.interval=180
	p.checkpoints=true
	for raid in [false,true]:
		var result:=p.run(1214,raid)
		check(result.phase==Watch.Phase.WON and result.is_final() and result.night==5,"five nights")
		check(not result.ready_next() and not result.advance_night(),"no sixth night")
		check(result.acquired_cards().size()==4 and result.relics.size()==4 and result._journey.mutated,"progression")
		check(p.counters.get("boss_interrupt",0)>0 and p.counters.get("boss_down",0)==1,"answered boss")
		check(p.counters.get("boss_rage",0)==1,"single rage")
		check(p.failures==0,"all checkpoints")
		var records := result.history()
		check(records.size()==5,"five victorious nights")
		for row in records:
			var sample: Dictionary = p.telemetry[row.night-1]
			check(row.fire==sample.fire and row.tick==sample.tick and row.kills==sample.kills,"reported outcome")
			check(row.offer_id==sample.offer[0] and row.offer_side==sample.offer[1],"reported invitation")
			check(row.interrupts==sample.events.get("boss_interrupt",0),"reported interruptions")
		records[0].fire=0
		check(result.history()[0].fire>0,"history is not a live view")
		var bad := result.dump_state()
		bad.journey.reports[3].night=3
		check(not result.restore_state(bad),"repeated history row")
		bad=result.dump_state()
		bad.journey.reports[4].interrupts=0
		check(not result.restore_state(bad),"inconsistent interrupts")
		bad=result.dump_state()
		bad.journey.reports[0].offer_id=1
		check(not result.restore_state(bad),"impossible invitation")
		bad=result.dump_state()
		bad.journey.reports[1].kills+=1
		check(not result.restore_state(bad),"excess enemies in history")
		bad=result.dump_state()
		bad.journey.reports.pop_back()
		check(not result.restore_state(bad),"truncated history")
		check(result.history().size()==5,"corrupt history did not mutate live run")
		print("FIVE raid=",raid," fire=",p.trail," plays=",p.used," boss=",p.counters)
		result.campaign()
		var fresh:=Watch.new()
		fresh.campaign()
		check(result.snapshot()==fresh.snapshot(),"fresh campaign")
	p.checkpoints=false
	p.passive=true
	var lost:=p.run(1214,false)
	check(lost.phase==Watch.Phase.LOST and not lost.is_final(),"opening garrison alone cannot win")
	check(lost.history().size()==lost.night-1,"loss does not add a victory")

func _history_edges() -> void:
	var s:=Watch.new()
	var p:=Player.new()
	p.checkpoints=true
	s.prepare()
	check(s.history().is_empty(),"trial has no campaign history")
	s.campaign()
	s.begin_night()
	check(s.play(2,0,true) and s.play(4,0,false),"stationed and temporary guards")
	p.restore(s)
	s.step()
	p.restore(s)
	for i in 1000:
		s.step()
		if 2 in s.discard:
			break
	check(2 in s.discard and 4 in s.discard,"fallen guard and expired rescue have separate cards")
	p.restore(s)
	# Pick a reachable mint, accept the relic first and resume between decisions.
	var value := 1
	var none: Array[String]=[]
	while value<100 and Cards.MINT not in Journey.card_draft(value,1,none):
		value+=1
	s.campaign(value)
	s.begin_night()
	for i in 1600:
		if i%100==0 or i in [65,185,305,425,545]:
			p.act(s)
		s.step()
		if s.phase!=Watch.Phase.PLAY:
			break
	check(s.phase==Watch.Phase.WON and s.pick_relic("mirror"),"relic first")
	p.restore(s)
	check(s.pick_card(Cards.MINT),"earned mint")
	p.restore(s)
	check(s.advance_night() and s.history().size()==1,"continue with record")
	var mint := s.hand[0]
	# First-hit bonuses belong to a sealed product. They cannot turn the
	# product into a donor or leak into subsequent nights.
	var result := s.fuse(0,mint)
	check(result>=0 and s.begin_night(),"mint transfer")
	var initial := s.gold
	for i in 1900:
		if i%100==0:
			p.act(s)
		s.step()
		if i==180:
			p.restore(s)
		if s.phase!=Watch.Phase.PLAY:
			break
	check(s.phase==Watch.Phase.WON and s.gold==initial+4,"one mint proc and victory gold")
	check(s.pick_card(s.card_choices()[0]) and s.pick_relic(s.relic_choices()[0]),"card first")
	p.restore(s)
	check(s.advance_night() and s.recall(result) and not s.preview(1,result).ok,"used product cannot become donor")
	p.restore(s)
	check(s._journey.first_hits.is_empty() and s.history().size()==2,"clear proc and keep history")
	check(s.choose_offer(1,0) and s.begin_night(),"third-night raid")
	for i in 2000:
		if i%80==0:
			p.act(s)
		s.step()
		if s.phase!=Watch.Phase.PLAY:
			break
	check(s.phase==Watch.Phase.WON,"raid survived")
	if s.phase==Watch.Phase.WON:
		check(s.pick_relic("mutate") and s.pick_card(s.card_choices()[0]),"rewards before raid decision")
		p.restore(s)
		check(not s.ready_next() and s.claim(1,"revive"),"late raid claim")
		p.restore(s)
		check(s.advance_night() and s.kind(s.hand[0])==Cards.ARMOR,"revival still first")
		p.restore(s)
	check(p.failures==0,"edge checkpoints")
