extends "res://army/tests/check_field.gd"
## 小遭遇只隔离外部敌军，生产、库存、出门和编队始终走真实规则。
const Q = Field.Squads
const STREET = C.COURTYARD_TICKS
const CYCLE = C.BASE_PERIOD


func advance(b: Battle, steps: int) -> void:
	for i in steps:
		b.step()


func group(b: Battle, id := 1) -> Dictionary:
	return Q.find(b.ui_state().city,id)


func allies(b: Battle, card := "") -> Array:
	var ids := []
	for u in b.d.units:
		if not u.enemy and not u.is_summoned_minion and (not card or u.id == card):
			ids.append(u.uid)
	return ids


func issue(b: Battle, o: Dictionary) -> Dictionary:
	var original := b.state_hash()
	var p := b.field_preview(o)
	check(p.ok and original == b.state_hash(),"preview "+str(o))
	var result := b.field_issue(o)
	check(result.ok,"commit "+str(o))
	return result


func deny(b: Battle, o: Dictionary) -> void:
	var original := b.state_hash()
	check(not b.field_issue(o).ok and original == b.state_hash(),"refuse "+str(o))


func resume(b: Battle) -> Battle:
	var copy := Battle.new()
	check(copy.restore(bytes_to_var(var_to_bytes(b.snapshot()))) and copy.paused and copy.state_hash() == b.state_hash(),"restore without effects")
	copy.paused = false
	return copy


func encounter(city: Dictionary) -> Battle:
	var wave: Dictionary = run14().d.wave.duplicate(true)
	for row in wave.plan:
		row.due_tick += 10000
	return Battle.new(city,wave)


# 先用首批现场编队，再取整备副本配置下波需求。
func prep(targets: Dictionary, auto := true, lord := "warden") -> Dictionary:
	var city: Dictionary = run14("default",lord).d.city
	var b := encounter(city)
	advance(b,STREET+1)
	issue(b,{"op":"team_save","ids":allies(b)})
	city.field = b.d.city.field.duplicate(true)
	if not auto:
		check(City.field_issue(city,{"op":"team_auto","team":1,"enabled":false}).ok,"manual")
	if targets != city.field.teams[0].targets:
		check(City.field_issue(city,{"op":"team_plan","team":1,"targets":targets}).ok,"set targets")
	for camp in city.barracks:
		camp.policy = "stock"
	return city


func commands() -> void:
	var c := run14("archer_vanguard")
	check(c.start_battle() and not c.d.city.has("flags") and c.ui_state().field.teams.is_empty(),"no flags")
	var b := c.battle
	advance(b,STREET+CYCLE+1)
	var ids := allies(b)
	var save := {"op":"team_save","ids":ids.slice(0,3)}
	deny(b,{"op":"team_save","ids":[ids[0],ids[0]]})
	deny(b,{"op":"team_save","ids":[ids[0],-1]})
	var p := issue(b,save)
	p.targets.clear()
	deny(b,save)
	var team := group(b)
	check(team.total == 3 and team.auto and not team.star and team.ids == save.ids and team.cards.size() == 2,"touch contract")
	team.ids.clear()
	check(group(b).ids == save.ids and not c.d.city.field.teams[0].has("ids"),"view detached")
	var move := {"op":"move","ids":ids.slice(0,2),"pos":Vector2(910,90)}
	issue(b,move)
	advance(b,2)
	check(group(b).arrived == 3 and not group(b).en_route and group(b).ids == save.ids,"temporary orders never vacate slots")
	var replacement := {"op":"team_update","team":1,"ids":[ids[0],ids[2],ids[3],ids[4]]}
	issue(b,replacement)
	deny(b,replacement)
	check(group(b).ids == replacement.ids and group(b).total == 4,"replace exact members")
	for i in [1,5,6]:
		issue(b,{"op":"team_save","ids":[ids[i]]})
	deny(b,{"op":"team_save","ids":[ids[7]]})
	deny(b,{"op":"team_update","team":1,"ids":[ids[1]]})
	for id in [2,4]:
		var star := {"op":"team_star","team":id,"enabled":true}
		issue(b,star)
		deny(b,star)
	check(not group(b,2).star and group(b,4).star,"exclusive star")
	issue(b,{"op":"team_star","team":4,"enabled":false})
	var copy := _resume(c)
	check(copy.ui_state().field.teams == c.ui_state().field.teams,"persist four")
	var before := allies(b)
	var intents: Array = b.d.units.map(func(u):return u.intent.duplicate(true))
	for id in [1,2,3,4]:
		issue(b,{"op":"team_disband","team":id})
		deny(b,{"op":"team_disband","team":id})
	check(not b.ui_state().field.teams and before == allies(b) and intents == b.d.units.map(func(u):return u.intent),"dissolve without recall")
	issue(b,save)
	check(group(b,5).total == 3,"no stale id reuse")
	deny(b,{"op":"team_disband","team":1})


func assembly() -> void:
	var b := encounter(prep({"s1":4,"p2":3},true,"harbinger"))
	var early := {"op":"team_depart","team":1}
	check(group(b).arrived == 0 and group(b).en_route == 3 and group(b).total == 7,"first march")
	deny(b,early)
	advance(b,STREET)
	check(not allies(b) and not b.field_preview({"op":"skill","pos":M.GATE}).ok,"inside cannot target")
	b.step()
	check(group(b).arrived == 3 and group(b).waiting and not allies(b),"3/7")
	var fork := resume(b)
	fork.paused = true
	var stable := fork.state_hash()
	deny(fork,early)
	advance(fork,15)
	check(stable == fork.state_hash(),"pause in courtyard")
	fork.paused = false
	issue(fork,early)
	deny(fork,early)
	check(group(fork).arrived == 3 and group(fork).total == 7 and not group(fork).waiting,"manual 3/7")
	check(fork.d.units.all(func(u):return u.age == 0 and u.stable_ticks_left == u.stable_ticks),"stability starts at gate")
	var first: Array = group(fork).ids
	check(fork.field_preview({"op":"skill","pos":M.GATE}).ids == first,"skill only outside")
	issue(fork,{"op":"skill","pos":M.GATE})
	issue(fork,{"op":"move","ids":first,"pos":Vector2(850,150)})
	fork = resume(fork)
	deny(fork,early)
	fork.step()
	check(fork.d.units.all(func(u):return u.has("horn_until")) and fork.events.filter(func(e):return e.type=="spawn").size()==3,"one spawn and skill")
	advance(fork,CYCLE-1)
	check(group(fork).ids.size()==6 and fork.d.units.back().intent.get("joining",false),"follow veterans")
	var runner: Dictionary = fork.d.units.back()
	issue(fork,{"op":"hold","ids":[runner.uid],"pos":M.WATCH})
	fork.step()
	check(not runner.intent.has("joining") and runner.intent.pos == M.WATCH and runner.team==1,"take over runner")
	advance(fork,CYCLE)
	check(group(fork).ids.size()==7 and not group(fork).missing,"remaining four")
	advance(b,CYCLE)
	check(group(b).arrived == 6 and not allies(b),"6/7")
	advance(b,CYCLE-1)
	check(group(b).arrived == 6 and group(b).en_route == 1 and not allies(b),"last on street")
	var bad := b.snapshot()
	bad.battle.supply.assembly[0].count += 1
	check(not Battle.new().restore(bad),"reject extra soldier")
	bad = b.snapshot()
	bad.battle.supply.marches.clear()
	check(not Battle.new().restore(bad),"reject lost soldier")
	bad = b.snapshot()
	bad.battle.supply.marches[0].team = 3
	check(not Battle.new().restore(bad),"reject orphaned march")
	var other := resume(b)
	advance(other,1)
	b.step()
	check(other.state_hash()==b.state_hash() and group(b).arrived == 7 and group(b).ids.size()==7 and b.d.units.all(func(u):return u.age==1),"full and only once")
	deny(b,early)
	print("MUSTER 3/7 -> 6/7 + 1 walking -> 7/7 tick=",b.d.tick," mana=",b.d.report.production_mana)
	var six := encounter(prep({"s1":6}))
	advance(six,CYCLE*2+1)
	check(group(six).arrived==4 and group(six).en_route==2 and not six.d.city.barracks[0].stock and six.ui_state().city.barracks[0].capacity==2,"third batch leaves two-batch camp")
	issue(six,early)
	advance(six,STREET)
	check(allies(six).size()==6 and group(six).arrived==6 and Q.valid_battle(six.d),"4+2 without double spend")


func competing() -> void:
	var city := prep({"s1":6})
	var b := encounter(run14().d.city)
	advance(b,STREET+1)
	var ids := allies(b)
	for uid in ids.slice(0,2):
		issue(b,{"op":"team_save","ids":[uid]})
		issue(b,{"op":"team_plan","team":group_id(b,uid),"targets":{"s1":6}})
	city.field = b.d.city.field.duplicate(true)
	city.barracks[0].priority = 0
	city.barracks[1].priority = 2
	b = encounter(city)
	# 两队均由实际生产逐人分配，起始同缺额，先补第 1 队。
	check(group(b).en_route==2 and group(b,2).en_route==0,"tie then nearest")
	advance(b,CYCLE+STREET+1)
	check(group(b).arrived==4 and not group(b,2).arrived,"nearest")
	var starred := resume(b)
	issue(starred,{"op":"team_star","team":2,"enabled":true})
	advance(b,CYCLE)
	advance(starred,CYCLE)
	check(group(b).arrived==6 and not group(b).waiting and group(starred).arrived==4 and group(starred,2).arrived==2,"star moves allocation only")
	check(b.d.report.production_mana == starred.d.report.production_mana and b.d.supply.cursor == starred.d.supply.cursor and b.d.city.mana == starred.d.city.mana,"priorities and price unchanged")
	var exact := resume(starred)
	issue(exact,{"op":"team_star","team":2,"enabled":false})
	var priority := resume(exact)
	issue(priority,{"op":"team_star","team":2,"enabled":true})
	advance(exact,CYCLE)
	advance(priority,CYCLE)
	check(group(exact).arrived==6 and group(exact,2).arrived==2 and group(priority).arrived==4 and group(priority,2).arrived==4,"4/6 vs 2/6")
	issue(starred,{"op":"team_plan","team":2,"targets":{"s1":3}})
	advance(starred,CYCLE)
	check(group(starred,2).arrived==3 and group(starred).arrived==5,"spill excess")
	var close := resume(starred)
	issue(close,{"op":"team_plan","team":2,"targets":{"s1":6}})
	issue(close,{"op":"team_star","team":2,"enabled":false})
	check(group(close).arrived==5 and group(close,2).arrived==3,"two partial groups")
	advance(close,CYCLE)
	check(group(close).arrived==6 and group(close,2).arrived==4,"nearer then remainder")
	var bad := starred.snapshot()
	bad.battle.city.field.teams[0].star = true
	check(not Battle.new().restore(bad),"reject two stars")


func group_id(b: Battle, uid: int) -> int:
	for u in b.d.units:
		if u.uid==uid:
			return u.team
	return 0


func reserves() -> void:
	var city := prep({"s1":2},false)
	var b := encounter(city)
	var manual := {"op":"team_reinforce","slot":0,"card_id":"s1","count":1,"team":1}
	var off := {"op":"team_auto","team":1,"enabled":false}
	deny(b,off)
	deny(b,manual)
	manual.ticket = b.field_preview(manual).ticket
	issue(b,manual)
	deny(b,manual)
	deny(b,{"op":"team_reinforce","slot":1,"team":1,"card_id":"p2","count":1})
	advance(b,STREET+1)
	check(group(b).assembly == 1 and b.ui_state().city.barracks[0].ready.s1 == 1,"manual reserve")
	var teleport := {"op":"dispatch","slot":0,"card_id":"s1","count":1,"teleport":true,"pos":M.GATE}
	teleport.ticket = b.field_preview(teleport).ticket
	var order := issue(b,teleport)
	var auto := {"op":"team_auto","team":1,"enabled":true}
	issue(b,auto)
	var other := resume(b)
	other.step()
	check(group(other).arrived == 1 and not group(other).en_route and other.d.report.teleport_mana == 3 and other.d.units.back().team==0,"never steal locked reserve")
	check(b.cancel_dispatch(order.seq),"cancel")
	b.step()
	check(group(b).en_route==1 and not b.d.report.teleport_mana and not b.d.reserved and b.d.report.paid_batches==0,"reuse unlocked immediately")
	issue(b,off)
	advance(b,STREET)
	check(group(b).arrived==2 and group(b).ids.size()==2,"in flight stays allocated")
	var victim: Dictionary = b.d.units[0]
	b._casualties({victim.uid:99999})
	check(group(b).arrived==1 and b.d.units.size()==3,"split children excluded")
	var shadow: Dictionary = b.d.units.back()
	deny(b,{"op":"team_save","ids":[shadow.uid]})
	var bad := b.snapshot()
	bad.battle.units.back().team=1
	check(not Battle.new().restore(bad),"reject summoned team")
	var last: Dictionary = b.d.units[0]
	b._casualties({last.uid:99999})
	check(group(b).arrived==0 and group(b).waiting,"wipe")
	advance(b,CYCLE)
	check(group(b).en_route==0 and group(b).arrived==0 and b.ui_state().city.barracks[0].ready.s1==2,"off")
	issue(b,auto)
	b.step()
	check(group(b).en_route==2 and not b.d.city.barracks[0].stock,"reserve first")
	var fork := resume(b)
	advance(b,STREET)
	advance(fork,STREET)
	check(b.state_hash()==fork.state_hash() and group(b).arrived==2 and not group(b).waiting,"rebuild exactly once")
	var weak := prep({"s1":6})
	weak.mana_floor = weak.mana_cap
	var empty := encounter(weak)
	advance(empty,3*CYCLE)
	check(group(empty).arrived==2 and not empty.d.report.production_mana and not empty.d.report.paid_batches,"no mana no recruits")
	issue(empty,{"op":"team_depart","team":1})
	check(group(empty).ids.size()==2 and group(empty).total==6,"blocked team can go")
	var released := encounter(prep({"s1":6}))
	advance(released,CYCLE+1)
	var leave := {"op":"team_disband","team":1}
	check(released.field_preview(leave).released==4,"both inside and walking")
	issue(released,leave)
	released = resume(released)
	advance(released,STREET)
	check(allies(released).size()==4 and not released.ui_state().field.teams and Q.valid_battle(released.d),"dissolve keeps real soldiers")


func forge_and_revive() -> void:
	var c := run14()
	for i in 2:
		check(c.field_issue({"op":"stance","slot":i,"behavior":"attack"}).ok,"set attack")
	check(c.start_battle(),"start")
	advance(c.battle,STREET+1)
	issue(c.battle,{"op":"team_save","ids":allies(c.battle)})
	issue(c.battle,{"op":"team_auto","team":1,"enabled":false})
	issue(c.battle,{"op":"team_star","team":1,"enabled":true})
	for i in 2400:
		if c.battle.d.result:
			break
		c.battle.step()
	check(c.commit_battle_result() and c.d.phase==Campaign.REWARD,"real reward")
	var before: Dictionary = c.d.city.field.teams[0].duplicate(true)
	check(not c.d.reward.remains.is_empty(),"remains available")
	if c.d.reward.remains.is_empty():
		return
	var item: Dictionary = c.d.reward.remains[0]
	var r := c.confirm_remains(item.id,"revive")
	check(r.ok and not c.confirm_remains(item.id,"revive").ok and c.d.city.field.teams[0]==before,"revival is a new card")
	check(c.finish_reward(true),"prep")
	c = _resume(c)
	var city: Dictionary = c.d.city
	var snap := c.snapshot()
	var preview := Forge.preview_fusion(city,"s1","p2")
	check(preview.ok and preview.team_changes.size()==1 and preview.team_changes[0].changed==2 and preview.team_changes[0].emptied==1,"preview changed and empty")
	check(c.snapshot()==snap,"cancel")
	var result := c.confirm_fusion("s1","p2")
	check(result.ok and not c.confirm_fusion("s1","p2").ok,"one fusion")
	var id: String = result.product.id
	var t: Dictionary = c.ui_state().field.teams[0]
	check(t.star and not t.auto and t.targets == {id:2,"":1} and t.cards.size()==1 and "web_silk" in t.cards[0].organs,"new body and empty slot")
	result.team_changes[0].targets.clear()
	c = _resume(c)
	check(c.d.city.field.teams[0].targets=={id:2,"":1},"product detached from quote")
	check(c.field_issue({"op":"team_plan","team":1,"targets":{id:2,r.card_id:1}}).ok,"replace empty explicitly")
	check(c.field_issue({"op":"team_auto","team":1,"enabled":true}).ok,"on")
	check(c.start_battle(),"start after graft")
	var b := c.battle
	advance(b,STREET+1)
	check(group(b).arrived==2 and group(b).unavailable==[r.card_id] and group(b).waiting,"idle source unavailable")
	issue(b,{"op":"team_depart","team":1})
	check(allies(b,id).size()==2 and b.d.units.back().organs.has("web_silk"),"actual product")
	check(b.confirm_assign_barrack(1,r.card_id).ok,"activate recovered card")
	advance(b,b.barrack_interval_ticks(1)+STREET+1)
	check(group(b).ids.size()==3 and not group(b).missing and Q.valid_battle(b.d),"restored card recruited on first paid batch")
	_resume(c)
	var old := prep({"s1":2,"p2":1})
	old.cards.twin = Units.card("twin","skeleton")
	check(City.field_issue(old,{"op":"team_plan","team":1,"targets":{"s1":2,"p2":1,"twin":1}}).ok,"distinct twins")
	var f := Forge.fuse(old,"s1","p2")
	check(f.ok and old.field.teams[0].targets=={f.product.id:2,"":1,"twin":1},"same kind is not same instance")
	check(Forge.detach(old,f.product.id,"web_silk").ok and M.valid(old),"detach preserves source")
	var next := encounter(old)
	advance(next,STREET+1)
	check(group(next).arrived==2 and group(next).total==4 and group(next).waiting and group(next).missing=={"":1,"twin":1},"no substitution")
	var bad := next.snapshot()
	bad.battle.city.field.teams[0].targets={"p2":3}
	check(not Battle.new().restore(bad),"reject stale material id")
	var migrated: Array = old.field.teams.duplicate(true)
	M.migrate(old)
	check(old.field.teams==migrated and M.valid(old),"migration keeps vacancies")
	print("REVIVE ",r.card_id," ",item.revive_kind," FUSION ",id," retained=",group(b).targets)


func formations() -> void:
	var city: Dictionary = run14("wolf_pack").d.city
	city.cards.p2 = Units.card("p2","archer")
	var b := encounter(city)
	advance(b,STREET+1)
	var ids := allies(b)
	issue(b,{"op":"team_save","ids":ids})
	var dest := Vector2(1010,650)
	issue(b,{"op":"attack_move","ids":ids,"pos":dest})
	var wolf: Dictionary = b.d.units[0]
	var bow: Dictionary = b.d.units[2]
	check(wolf.intent.slot.x > bow.intent.slot.x and wolf.intent.group == bow.intent.group,"melee forward")
	advance(b,80)
	var gap: float = wolf.x-bow.x
	check(gap>C.REAR_GAP/2 and gap<C.REAR_GAP+M.PITCH,"archer stays behind over four seconds")
	print("MIX ",M.point(wolf)," ",M.point(bow)," stride=",Combat._stride(b,wolf,b.d.units,{},dest))
	var speed := Combat._stride(b,wolf,b.d.units,{},dest)
	check(speed <= bow.speed*C.STEP and speed < wolf.speed*C.STEP,"mixed speed")
	issue(b,{"op":"move","ids":ids,"pos":dest})
	check(is_equal_approx(Combat._stride(b,wolf,b.d.units,{},dest),wolf.speed*C.STEP),"manual full speed")
	issue(b,{"op":"stance","slot":0,"behavior":"rally","pos":M.ALTAR})
	advance(b,CYCLE-80)
	check(wolf.intent.pos==dest and b.d.units[-4].intent.op=="rally" and b.d.units[-4].intent.pos==M.ALTAR and group(b).ids==ids,"new rally only affects later soldiers")
	var original := b.snapshot()
	original.battle.supply.erase("made")
	original.battle.city.field.teams.clear()
	original.battle.city.field.erase("next_team")
	for u in original.battle.units:
		u.team = 0
	var old := Battle.new()
	check(old.restore(original),"A first-field snapshot")
	old.paused = false
	issue(old,{"op":"team_save","ids":ids})
	check(Q.valid_battle(old.d),"create ledger once on first team")
	resume(old)


func four_plus_one() -> void:
	var city: Dictionary = run14("archer_vanguard").d.city
	var b := encounter(city)
	advance(b,CYCLE+STREET+1)
	var ids := allies(b,"s1")
	ids.append(allies(b,"a2")[0])
	issue(b,{"op":"team_save","ids":ids})
	check(group(b).targets=={"s1":4,"a2":1},"four plus one")
	var detour := ids.slice(0,2)
	issue(b,{"op":"move","ids":detour,"pos":Vector2(820,90)})
	advance(b,3)
	check(group(b).ids.size()==5 and ids.all(func(uid):return uid in group(b).ids) and group(b).arrived==5 and not group(b).en_route,"find all five")
	var rest := ids.slice(2)
	issue(b,{"op":"team_update","team":1,"ids":rest})
	check(group(b).targets=={"s1":2,"a2":1} and group_id(b,ids[0])==0,"permanent removal")
	issue(b,{"op":"team_update","team":1,"ids":ids})
	check(group(b).targets=={"s1":4,"a2":1},"explicit restore")
	var before := b.snapshot()
	var invalid := b.snapshot()
	invalid.battle.city.field.teams[0].ids = [1,2]
	check(not Battle.new().restore(invalid),"never persist presentation rows")
	invalid = b.snapshot()
	invalid.battle.units[0].organs.append("web_silk")
	check(not Battle.new().restore(invalid),"wrong form")
	check(b.snapshot()==before,"reject does not mutate")
	var held := encounter(prep({"s1":4}))
	advance(held,STREET+1)
	# 占满城门可用落脚点，确认不会扣兵或在场外建立战斗单位。
	while true:
		var foot := Combat.berth(held.d.units,M.GATE,M.GATE,M.GATE_RADIUS)
		if foot == Vector2.INF:
			break
		add(held,"bone_guard",foot,true)
	deny(held,{"op":"team_depart","team":1})
	check(group(held).arrived==2 and not allies(held),"blocked at gate")

func _initialize() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	commands()
	assembly()
	competing()
	reserves()
	forge_and_revive()
	formations()
	four_plus_one()
	check(log.problems==0,"no engine errors")
	print("SQUADS checks=",checks," failures=",failures," engine_errors=",log.problems)
	quit(int(failures>0))
