extends "res://army/tests/check_wall_chapter.gd"
## 从真实前两波和迁城取得同一份战前档。分支只改变玩家操作。
const M = Battle.M


func _third() -> Dictionary:
	var c: Campaign = Campaign.start_chapter(FOG,1184898622,"default",profile.d.selected_lord,true,"normal",C.WALL_RULES)
	for n in [1,2]:
		_choice(c,"elite")
		check(c.start_battle(),"begin")
		if n==1:
			check(c.battle.confirm_build(0,"barrack").ok,"extra camp")
		for k in 3000:
			if c.battle.d.result:
				break
			c.battle.step()
		check(c.commit_battle_result() and c.d.phase==Campaign.REWARD,"play first waves")
		var id := _recruit(c)
		check(c.finish_reward(true),"reward")
		if n==2:
			check(c.choose_node("n1a").ok,"north")
		_prepare(c,n,id)
	_choice(c,"elite")
	return _resume(c).snapshot()


func _branch(snap: Dictionary, mode: String) -> Dictionary:
	var c := Campaign.new()
	check(c.restore(snap),"same prep")
	var forest: Vector2 = c.d.wave.plan[0].pos
	for slot in c.d.city.barracks.size():
		if mode=="empty":
			c.d.city.barracks[slot].policy = "stock"
			continue
		var intercept: bool = slot==0 and mode in ["forest","leave"]
		var pos := Vector2(206,forest.y) if intercept else Vector2(820,630)
		check(c.field_issue({"op":"stance","slot":slot,"behavior":"defend","pos":pos}).ok,"assign")
	check(c.start_battle(),"begin third wave")
	var b := c.battle
	var first := {}
	var contact := {}
	var positions := {}
	var withdrawn := -1
	var data := FileAccess.open("user://"+mode+".csv",FileAccess.WRITE)
	data.store_line("tick,uid,batch,task,x,y,target,hp")
	for tick in 2200:
		if b.d.result:
			break
		if mode=="leave" and contact.has("flank") and withdrawn<0:
			var ids := []
			for u in b.d.units:
				if not u.enemy and u.y<300:
					ids.append(u.uid)
			if ids:
				check(b.field_issue({"op":"retreat","ids":ids}).ok,"retreat")
				check(b.field_issue({"op":"stance","slot":0,"behavior":"defend","pos":Vector2(820,630)}).ok,"redirect")
				withdrawn = tick
		var events := b.step()
		for e in events:
			if e.type=="spawn" and e.enemy:
				var batch: Dictionary = b.d.batches[e.batch_id]
				var row: Dictionary = b.d.wave.plan[batch.plan_id]
				positions[e.uid] = row.task
				check(Vector2(e.x,e.y).distance_to(row.pos)<105,"same entrance")
			if e.type=="gate_hit" and not first.has(positions[e.uid]):
				first[positions[e.uid]] = [tick,e.uid,e.pos]
				if not b.d.result:
					check(b.ui_state().field.dangers.any(func(m):return m.pos==e.pos and m.level==2),"matching alert")
		for u in b.d.units:
			if u.enemy and u.engaged and not contact.has(u.task):
				contact[u.task] = [tick,u.uid,M.point(u),u.target]
			data.store_line("%d,%d,%d,%s,%.3f,%.3f,%d,%d"%[tick,u.uid,u.batch_id,u.get("task","ally"),u.x,u.y,u.target,u.hp])
	data.close()
	print("CASE ",mode," contact=",contact," leave=",withdrawn," hit=",first," result=",b.d.result," gate=",b.d.city.gate_hp," path=",OS.get_user_data_dir())
	check(not b.d.result.is_empty(),"resolved battle")
	return {"contact":contact,"hit":first,"leave":withdrawn}


func _initialize() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	var prep := _third()
	check(Store.save(prep,slot),"preserve control save")
	print("THIRD SLOT ",slot)
	print("LOCKED ",prep.wave.plan)
	var empty := _branch(prep,"empty")
	var middle := _branch(prep,"middle")
	var forest := _branch(prep,"forest")
	var leave := _branch(prep,"leave")
	check(empty.hit.has("flank") and middle.hit.has("flank") and empty.hit.flank[0]==middle.hit.flank[0] and empty.hit.flank[2]==middle.hit.flank[2] and empty.hit.flank[2].y<220,"midfield does not attract flank")
	check(forest.contact.has("flank") and forest.contact.flank[2].y<220 and (not forest.hit.has("flank") or forest.hit.flank[0]>middle.hit.flank[0]),"intercept delays assault")
	check(leave.leave>0 and leave.hit.has("flank") and leave.hit.flank[0]>leave.leave and leave.hit.flank[2].y<220,"local resumption")
	check(log.problems==0,"no engine errors")
	print("FRONTS checks=",checks," failures=",failures)
	quit(int(failures>0))
