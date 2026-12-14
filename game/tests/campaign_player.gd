extends RefCounted
## Reproducible playtest driver. Uses only visible state and public actions.
const Watch = preload("res://sim/watch.gd")
const Cards = preload("res://data/cards.gd")
var raid := false
var detail := false
var commands := []
var offer := 0
var interval := 58
var used := 0
var counters := {}
var checkpoints := false
var failures := 0
var log_run := false
var passive := false
var trail := []
var telemetry := []
var current: Dictionary

func check(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func restore(s: Watch) -> void:
	if not checkpoints:
		return
	var data := s.dump_state()
	var copy := Watch.new()
	if not copy.restore_state(bytes_to_var(var_to_bytes(data))) or copy.dump_state()!=data:
		check(false,"restore night=%d tick=%d phase=%d" % [s.night,s.tick,s.phase])
		return
	check(s.restore_state(data),"valid into original")
	if s.phase==Watch.Phase.PLAY:
		check(s.paused,"recover paused")
		s.set_paused(false)

func setup(s: Watch) -> void:
	commands.clear()
	counters.clear()
	if s.night==1:
		return
	for id in s.damaged.duplicate():
		if s.repair(id): current.repair.append(id)
	for id in s.stationed.keys():
		if s.needs_repair(id):
			if s.repair(id): current.repair.append(id)
	if s.night==2:
		for id in s.deck + s.hand:
			if s.kind(id)==Cards.SPIDER:
				var target := 0
				if raid and Cards.BELL in s.acquired_cards():
					for choice in s.hand:
						if s.kind(choice)==Cards.BELL:
							target=choice
				var result := s.fuse(target,id)
				if result>=0: current.fuse.append([target,id,result])
				if detail: print("FUSE ",target,"+",id," -> ",result)
				break
		# Free a slot for the first building reward.
		for kind in [Cards.FROST,Cards.BELL,Cards.FURNACE,Cards.MINT]:
			if s.acquired_cards().has(kind):
				if s.recall(5): current.recall.append(5)
				break
	if s.can_mutate():
		for id in s.stationed:
			if s.trait_of(id)==Cards.SPIDER:
				for card in s.hand+s.deck:
					if s.kind(card) in [Cards.GUARD,Cards.TOWER]:
						var result := s.fuse(id,card)
						if result>=0: current.fuse.append([id,card,result])
						if detail: print("SECOND ",id,"+",card," -> ",result)
						break
				break
	if raid and s.can_invite():
		s.choose_offer(offer,0)
		current.offer=[offer,0]
	if s.materials.size()>0:
		for base in s.stationed:
			if s.kind(base)==Cards.TOWER and s.preview(base,s.materials[0]).ok:
				var material := s.materials[0]
				current.fuse.append([base,material,s.fuse(base,material)])
				break
	if detail: print("PREP night=",s.night," hand=",s.hand," stationed=",s.stationed," gold=",s.gold," deck=",s.deck)

func settle(s: Watch) -> void:
	if not s.loot().is_empty():
		current.claim="extract" if s.night==3 else "sell"
		check(s.claim(s.offer_id,current.claim),"claim")
		restore(s)
	var picks := s.card_choices()
	var choices := s.relic_choices()
	var pick := picks[0]
	var relic := choices[0]
	if raid and s.night==1 and Cards.BELL in picks:
		pick=Cards.BELL
	if not raid and s.night==2 and "lantern" in choices:
		relic="lantern"
	current.pick_card=pick
	current.pick_relic=relic
	check(s.pick_card(pick),"card")
	restore(s)
	check(s.pick_relic(relic),"relic")
	restore(s)
	if detail: print("PICK ",pick," / ",relic)
	check(s.advance_night(),"advance")
	restore(s)

func play(s: Watch, id: int, side: int, deploy: bool) -> bool:
	if not s.play(id,side,deploy):
		return false
	commands.append({"tick":s.tick,"id":id,"side":side,"deploy":deploy})
	used+=1
	return true

func act(s: Watch) -> void:
	if s.mana==0:
		return
	var boss := s.boss_status()
	var active := boss.get("alive",false) as bool
	var left := s.enemy_count(0)
	var right := s.enemy_count(1)
	var lane := 0 if left>=right else 1
	if active:
		lane=boss.side
	if boss.get("casting",false):
		for id in s.hand:
			if (s.kind(id) in [Cards.PULSE,Cards.BIND] or Cards.is_fighter(s.kind(id))) and play(s,id,lane,false):
				return
	if s.mana>=2:
		for id in s.hand:
			if s.kind(id) in [Cards.FROST,Cards.BELL,Cards.FURNACE,Cards.MINT]:
				for side in [0,1]:
					if play(s,id,side,true):
						return
		for id in s.hand:
			if Cards.is_building(s.kind(id)):
				var gate := 0 if s.count_at(0,Cards.TOWER)<=s.count_at(1,Cards.TOWER) else 1
				if play(s,id,gate,true):
					return
	if s.night==1 and s.tick<310:
		return
	if s.mana>=2 and (maxi(left,right)>=2 or active or s.night==1):
		for side in [lane,1-lane]:
			for id in s.hand:
				if Cards.is_fighter(s.kind(id)) and play(s,id,side,true):
					return
	if maxi(left,right)>=3 or active or (s.mana>=6 and left+right>0):
		for id in s.hand:
			if not Cards.is_fighter(s.kind(id)) and s.kind(id)!=Cards.HEAL and play(s,id,lane,false):
				return
	if s.fire<=80:
		for id in s.hand:
			if s.kind(id)==Cards.HEAL and play(s,id,lane,false):
				return
	if active or maxi(left,right)>=3:
		for id in s.hand:
			if Cards.is_fighter(s.kind(id)) and play(s,id,lane,false):
				return

func run(value: int, with_raid: bool) -> Watch:
	raid=with_raid
	used=0
	trail.clear()
	telemetry.clear()
	var s := Watch.new()
	s.campaign(value)
	for index in 5:
		current={"seed":value,"raid":raid,"night":s.night,"gold":s.gold,"repair":[],"recall":[],"fuse":[],
			"offer":[-1,0],"hand_before":s.hand.duplicate(),"deck_before":s.deck.duplicate(),
			"claim":"","pick_card":"","pick_relic":""}
		setup(s)
		current.hand=s.hand.duplicate()
		current.deck=s.deck.duplicate()
		current.stationed=s.stationed.duplicate()
		restore(s)
		check(s.begin_night(),"begin")
		for i in 3600:
			if i%interval==0 or (s.night==1 and i in [65,185,305,425,545]) or (i%40==0 and s.boss_status().get("casting",false)):
				if not passive or index==0 and i<=545:
					act(s)
				if s.tick==0:
					restore(s)
			s.step()
			for event in s.events:
				if event.type.begins_with("boss") or event.type in ["mirror","bell","echo","lord"]:
					counters[event.type]=int(counters.get(event.type,0))+1
				if event.type=="boss_warn":
					restore(s)
			if s.phase!=Watch.Phase.PLAY:
				break
			if checkpoints and i%307==25:
				restore(s)
		restore(s)
		trail.append(s.fire)
		current.actions=commands.duplicate(true)
		current.result=Watch.Phase.keys()[s.phase]
		current.tick=s.tick
		current.fire=s.fire
		current.kills=s.kills
		current.events=counters.duplicate()
		current.cards=s.card_choices()
		current.relics=s.relic_choices()
		telemetry.append(current)
		if log_run or detail:
			print("NIGHT seed=",value," raid=",raid," n=",s.night," tick=",s.tick," fire=",s.fire," kills=",s.kills,
				" breaches=",s.breaches," actions=",commands.size()," events=",counters)
		if detail:
			print("ACTIONS ",commands)
		if s.phase!=Watch.Phase.WON or s.is_final():
			break
		settle(s)
	return s

func replay(delay_seed: int, max_delay: int) -> Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=delay_seed
	var s:=Watch.new()
	var misses:=0
	var interrupts:=0
	var hp: Array[int]=[]
	s.campaign(telemetry[0].seed)
	for row in telemetry:
		if s.phase!=Watch.Phase.PREP:
			break
		for id in row.repair:
			s.repair(id)
		for combination in row.fuse:
			if s.fuse(combination[0],combination[1])!=combination[2]: misses+=1
		for id in row.recall:
			if not s.recall(id): misses+=1
		s.choose_offer(row.offer[0],row.offer[1])
		s.begin_night()
		for action in row.actions:
			var when: int=action.tick+rng.randi_range(0,max_delay)
			while s.tick<when and s.phase==Watch.Phase.PLAY:
				s.step()
				for event in s.events:
					if event.type=="boss_interrupt": interrupts+=1
			if s.phase!=Watch.Phase.PLAY:
				break
			if not s.play(action.id,action.side,action.deploy):
				misses+=1
		while s.phase==Watch.Phase.PLAY and s.tick<3600:
			s.step()
			for event in s.events:
				if event.type=="boss_interrupt": interrupts+=1
		hp.append(s.fire)
		if s.phase!=Watch.Phase.WON or s.is_final():
			break
		if row.claim!="":
			s.claim(s.offer_id,row.claim)
		s.pick_card(row.pick_card)
		s.pick_relic(row.pick_relic)
		s.advance_night()
	return {"won":s.is_final() and s.phase==Watch.Phase.WON,"misses":misses,"fire":hp,"interrupts":interrupts}
