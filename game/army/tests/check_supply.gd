extends SceneTree
const Campaign = preload("res://army/sim/army_campaign.gd")
const Store = preload("res://army/sim/army_store.gd")
const City = preload("res://army/sim/army_city.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Units = preload("res://army/data/units.gd")
const C = preload("res://army/data/config.gd")
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func reload_run(c: Campaign) -> Campaign:
	var slot := "supply_%d_%d"%[OS.get_process_id(),checks]
	check(Store.save(c.snapshot(),slot),"save %s"%slot)
	var copy := Campaign.new()
	var restored := Store.load_run(slot)
	check(restored.ok and copy.restore(restored.snapshot),"read "+slot)
	if restored.ok:
		DirAccess.remove_absolute(Store._path(slot))
	return copy if restored.ok else c


func storage() -> void:
	var c := Campaign.new(1214,"default","fog_valley")
	var s: Dictionary = c.d.city
	check(c.d.rules_version == C.TACTICS_RULES and City.confirm_upgrade(s,"barrack_0").ok,"new rules + upgrade")
	s.barracks[0].policy = "stock"
	s.barracks[1].policy = "stop"
	s.cards.w = Units.card("w","wolf")
	c = reload_run(c)
	check(c.start_battle(),"begin")
	var b := c.battle
	s = b.d.city
	var a: Dictionary = s.barracks[0]
	var id: String = a.card_id
	check(a.stock[id]==2 and b.d.report.free_batches==2 and s.mana==C.START_MANA,"opening")
	check(not b.issue_summon(id,0,C.NEAR_END).ok,"no direct summon")
	check(not b.preview_dispatch(0,"w",1,0).ok,"empty stock")
	for i in 350:
		b.step()
	check(a.stock[id]==6 and b.d.report.paid_batches==2 and not b.d.units.any(func(u):return not u.enemy),"full, no phantom departures")
	check(b.ui_state().city.barracks[0].status=="满营","full indicator")
	check(b.confirm_assign_barrack(0,"w").ok and a.stock[id]==6,"switch preserves old cards")
	check(b.confirm_assign_barrack(0,id).ok and b.d.report.free_batches==2,"no free reroll")
	check(b.configure_supply(0,"stop",1),"stop")
	var walk := b.issue_dispatch(0,0,id,4,0)
	check(walk.ok and a.stock[id]==2 and b.d.supply.marches.size()==1 and not b.issue_dispatch(0,0,id,1,0).ok,"walk once")
	b.d.lanes[1].control_x = 550.0
	var fee := 2*C.TELEPORT_PER_UNIT
	var before: int = s.mana
	var p := b.issue_dispatch(1,0,id,2,1,500.0,true)
	check(p.ok and b.d.reserved==fee and a.stock[id]==2 and b.ui_state().city.barracks[0].total==0,"locked")
	check(not b.issue_dispatch(2,0,id,1,1).ok and b.cancel_dispatch(p.seq) and not b.cancel_dispatch(p.seq),"cancel once")
	check(s.mana==before and b.d.reserved==0 and a.stock[id]==2,"no refund exploit")
	p = b.issue_dispatch(2,0,id,2,1,500.0,true)
	b.step()
	check(p.ok and b.d.orders.back().status=="cancelled" and b.d.reserved==0 and a.stock[id]==2,"lost control")
	s.mana = fee
	b.set_floor_mana(fee)
	p = b.issue_dispatch(3,0,id,2,1,C.NEAR_END,true)
	check(p.ok and not b.issue_dispatch(3,0,id,2,1,C.NEAR_END,true).ok,"active can spend floor once")
	var broken := c.snapshot()
	broken.battle.battle.reserved = 0
	check(not Campaign.new().restore(broken),"reject broken reservation")
	var hash_before := b.state_hash()
	c = reload_run(c)
	b = c.battle
	check(b.paused and b.step().is_empty() and hash_before==b.state_hash(),"paused in transit exact")
	b.paused = false
	b.step()
	check(b.d.report.teleport_mana==fee and b.d.reserved==0 and not b.d.city.barracks[0].stock,"land once")
	for i in C.COURTYARD_TICKS:
		b.step()
	var friends: Array = b.d.units.filter(func(u):return not u.enemy)
	check(friends.size()==6 and b.d.supply.marches.is_empty() and b.d.report.teleport_mana==fee,"4 walk + 2 teleport")
	check(friends[0].age>friends[-1].age and friends[-1].age<5,"age starts at gate")
	print("STOCK walk=4 teleport=2 friends=",friends.size()," charged=",b.d.report.teleport_mana)
	b.d.camp_hp = 0
	b.step()
	check(c.commit_battle_result() and c.d.city.barracks.all(func(slot):return slot.stock.is_empty()),"no carry")
	check(reload_run(c).d.phase==Campaign.REWARD,"reward saved")


func queues() -> void:
	var c := Campaign.new(1214,"default","fog_valley")
	var city: Dictionary = c.d.city
	city.cards.g = Units.card("g","brute")
	city.barracks[1].card_id = "g"
	city.barracks[1].priority = 2
	city.gold = 200
	c.start_battle()
	var b := c.battle
	city = b.d.city
	var a: Dictionary = city.barracks[0]
	var g: Dictionary = city.barracks[1]
	for i in 120:
		b.step()
	city.mana = 17
	b.d.regen = 0
	b.step()
	check(b.d.report.production_mana==0 and b.ui_state().city.barracks[1].status=="差5灵","expensive head blocks cheaper")
	b.configure_supply(1,"advance",0)
	b.step()
	check(city.mana==10 and b.d.report.production_mana==7,"reorder immediately")
	b.configure_supply(1,"advance",1)
	b.step()
	a.next_tick = b.d.tick
	city.mana = 17
	b.step()
	check(city.mana==17,"equal waiting head stays")
	city.mana = 22
	b.step()
	check(city.mana==10 and g.next_tick>b.d.tick,"expensive served")
	g.next_tick = b.d.tick
	city.mana = 22
	b.step()
	check(city.mana==15 and a.next_tick>b.d.tick,"same priority rotates")
	b.set_floor_mana(city.mana_cap)
	check(b.ui_state().city.barracks[1].status=="降低保留","cap warning")
	b.set_floor_mana(0)
	b.configure_supply(1,"stop",2)
	city.mana = 0
	for i in 60:
		b.step()
	check(city.mana>=7,"recover from empty")
	check(b.confirm_build(0,"barrack").ok and b.confirm_assign_barrack(2,"p2").ok,"new camp")
	check(b.d.report.free_batches==2 and city.barracks[2].next_tick>b.d.tick,"no gift midwave")
	check(b.confirm_upgrade(a.instance_id).ok and b.confirm_upgrade(a.instance_id).ok and City.stock_cap(city,a)==4,"third level")
	check(b.confirm_build(1,"altar").ok and city.regen_pct>100,"altar")
	check(reload_run(c).battle.paused,"city changes persist")


func mixed_stock() -> void:
	var c := Campaign.new(1214,"default","fog_valley")
	var s: Dictionary = c.d.city
	s.barracks[0].policy = "stock"
	s.barracks[0].priority = 2
	s.cards.w = Units.card("w","brute")
	c.start_battle()
	var b := c.battle
	s = b.d.city
	var a: Dictionary = s.barracks[0]
	check(b.issue_dispatch(0,0,"s1",1,0).ok and b.confirm_assign_barrack(0,"w").ok,"half batch retained")
	for i in 250:
		b.step()
	check(a.stock == {"s1":1,"w":1} and City.stock_used(s,a)==1.5,"mixed fractional capacity")
	check(b.d.report.paid_batches==3 and b.ui_state().city.barracks[0].status=="满营","full yields to lower")
	check(b.issue_dispatch(1,0,"s1",1,1).ok,"release old card")
	for i in 121:
		b.step()
	check(a.stock == {"w":2},"resume only one cycle")
	var march: Dictionary = b.issue_dispatch(2,0,"w",1,0)
	check(march.ok and not b.issue_dispatch(2,0,"w",1,0).ok and a.stock.w==1,"ticket rejects second walk with stock left")
	var p := b.issue_dispatch(3,0,"w",1,0,C.NEAR_END,true)
	check(p.ok and b.d.reserved==C.TELEPORT_PER_UNIT,"reserve last")
	b.d.tick = b.d.wave.time_limit_ticks
	b.step()
	check(b.d.reserved==0 and a.stock.w==1 and b.d.orders.back().status=="cancelled","window releases pending")
	check(not b.preview_dispatch(0,"w",1,0,C.NEAR_END,true).ok,"no post-window teleport")


func economy() -> void:
	var c := Campaign.new(1214,"default","fog_valley")
	var s: Dictionary = c.d.city
	var heavy := Units.card("h","skeleton")
	heavy.grafts = {"web_silk":"spider","bat_wing":"bat","keen_eye":"archer"}
	var warden := City.resolve_card(s,heavy)
	var stitcher := City.resolve_card(Campaign.new(1,"default","fog_valley","stitcher").d.city,heavy)
	check(warden.cost>stitcher.cost and warden.interval_ticks>C.BASE_PERIOD,"overload and lord")
	check(Campaign.new(1,"default","fog_valley","harbinger").d.city.regen_pct==115,"lord regen")
	s.blueprints.append("furnace")
	s.gold = 200
	check(City.confirm_build(s,0,"furnace").ok and City.confirm_upgrade(s,"plot_0").ok and City.confirm_upgrade(s,"plot_0").ok,"furnace")
	for kind in C.SUPPLY_COST:
		check(C.SUPPLY_COST[kind]>s.furnace_mana*Units.DEFS[kind].batch,"no self-funding "+kind)
	s.roguelike.relics.append("lantern_path")
	s.barracks[0].policy = "stock"
	c.start_battle()
	var b := c.battle
	b.d.lanes[1].control_x = 550.0
	var p := b.issue_dispatch(0,0,"s1",1,1,500.0,true)
	check(p.ok and p.lantern_path and p.channel_ticks<p.base_channel_ticks and b.cancel_dispatch(p.seq),"lantern cancel")
	check(not b.preview_dispatch(0,"s1",1,1,500.0,true).lantern_path,"lamp spent")
	b.step()
	var u: Dictionary = b.d.units.filter(func(unit):return not unit.enemy)[0]
	b._casualties({u.uid:9999})
	check(b.d.furnace_mana_gained==3,"death credit")
	c = Campaign.new(1214,"default","fog_valley")
	c.start_battle()
	b = c.battle
	for i in 2500:
		b.step()
		if b.d.result:
			break
	print("WAVE ",b.d.result," mana=",b.d.city.mana," gate=",b.d.city.gate_hp," production=",b.d.report.production_mana)
	check(c.commit_battle_result() and c.d.phase==Campaign.REWARD and c.d.city.mana>=C.REVIVE,"normal wave budget")
	if c.d.phase==Campaign.REWARD and c.d.reward.remains:
		var id: String = c.d.reward.remains[0].id
		check(c.preview_remains(id,"extract").ok and c.confirm_remains(id,"revive").ok and not c.confirm_remains(id,"revive").ok,"reward spend once")


func _initialize() -> void:
	for version in [8,9,10,11,12,13]:
		var c := Campaign.new(1214,"default","fog_valley","warden",true,"normal",version)
		c.start_battle()
		c.battle.step()
		c = reload_run(c)
		check(c.battle.issue_summon("s1",0,110.0).ok==(version<11),"summon version")
		check(c.retry() and c.d.rules_version==version and c.d.run_seed==1214,"retry version")
	var classic := Campaign.new()
	classic.start_battle()
	check(reload_run(classic).battle.issue_summon("s1",0,110.0).ok,"classic")
	storage()
	queues()
	mixed_stock()
	economy()
	print("SUPPLY checks=",checks," failures=",failures)
	quit(int(failures>0))
