extends "res://army/tests/check_army_v10.gd"


# 后续路线使用真实战斗输入。对照局只从开战快照复制，不改变远征。
func _on_battle_step(c: Campaign,tick: int) -> void:
	if c.d.rules_version!=C.TACTICS_RULES:
		return
	var n: int = c.d.wave_index
	if tick==0:
		check(not c.battle.d.skill.used and not c.battle.d.skill.pending,"fresh single charge")
	if c.d.run_seed!=1184898622 or n not in [1,10]:
		return
	if tick==0:
		var results := []
		for when in ([-1,1,205,320] if n==1 else [-1,1,330,700]):
			results.append(_replay(c.battle.snapshot(),when))
		check(results[0]==results[1] and results[2].losses<results[0].losses and results[3].losses>=results[2].losses,"compare timing")
		if n==10:
			check(results[2].enrage==1 and results[2].result==Battle.VICTORY_BOSS,"timely boss clear")
	if n==10 and tick==330:
		var lane: int = c.d.wave.boss_lane
		check(c.battle.issue_skill({"lane":lane,"x":c.battle.d.lanes[lane].control_x}),"protect at slam warning")


func _replay(data: Dictionary,when: int) -> Dictionary:
	var b := Battle.new()
	check(b.restore(data),"fork battle")
	b.paused = false
	var d := b.d
	var lane: int = d.wave.boss_lane if d.wave.wave_index==10 else d.wave.plan[0].lane
	var stats := {"losses":0,"enrage":0}
	var x := -1.0
	for k in 4000:
		if d.result:
			break
		if k==when:
			x = d.lanes[lane].control_x
			check(b.issue_skill({"lane":lane,"x":x}),"valid skill timing")
		for event in b.step():
			if event.type=="kill" and not event.enemy:
				stats.losses += 1
			if event.type=="boss_enrage":
				stats.enrage += 1
			if event.type=="boss_warning" and k==320:
				print("WARN tick=",k," slam=",event.due_tick)
	stats.merge({"result":d.result,"gate":d.city.gate_hp,"tick":d.tick})
	print("COMPARE wave=",d.wave.wave_index," cast=",when," lane=",lane," x=",x," ",stats)
	return stats


func _initialize() -> void:
	_route(A,1184898622,"normal","elite",C.TACTICS_RULES)
	_route(B,1214,"normal","elite",C.TACTICS_RULES)
	_route(A,1184898622,"normal","elite",C.FLAG_RULES)
	_route(B,1214,"normal","elite",C.FLAG_RULES)
	_route(A,1184898622,"normal","elite",C.SUPPLY_RULES)
	_route(B,1214,"normal","elite",C.SUPPLY_RULES)
	check(wins==6,"six complete routes without paid summons")
	for suffix in ["",".tmp",".bak",".bad"]:
		var path: String = Store.PREFIX + slot + ".save" + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("SUPPLY_CHAPTER checks=",checks," failures=",failures," wins=",wins," resumes=",resumes)
	quit(int(failures>0))
