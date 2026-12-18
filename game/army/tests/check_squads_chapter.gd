extends "res://army/tests/check_field_chapter.gd"
## 两条真实远征路线。只用玩家指令保存/派出，目标随合成变化。
const Squads = Battle.Field.Squads
var rebuilt := 0
var forged := 0


func _choice(c: Campaign, pick: String) -> void:
	var teams: Array = c.ui_state().field.teams
	if c.d.wave_index == 1:
		check(teams.is_empty(),"start empty")
	else:
		check(teams.size() == 1 and teams[0].star and teams[0].auto and teams[0].total == 3 and teams[0].arrived == 0 and not teams[0].en_route,"roster only at prep")
		check(teams[0].cards.size() == 2 and teams[0].missing == teams[0].targets,"portraits before departure")
		if teams[0].cards.any(func(card): return card.organs.size() > 1):
			forged += 1
	super(c,pick)


func _on_battle_step(c: Campaign, tick: int) -> void:
	var b := c.battle
	if tick == 0 and c.d.wave_index > 1:
		var t: Dictionary = b.ui_state().field.teams[0]
		check(t.arrived == 0 and t.waiting and t.en_route == 3 and not t.missing,"rebuild from opening")
		check(b.d.report.production_mana == 0 and not c.field_issue({"op":"team_depart","team":1}).ok,"no phantom departure")
	if tick == C.COURTYARD_TICKS+1:
		if c.d.wave_index == 1:
			var ids := []
			for u in b.d.units:
				if not u.enemy:
					ids.append(u.uid)
			check(ids.size() == 3 and c.field_issue({"op":"team_save","ids":ids}).ok,"save first real group")
			check(c.field_issue({"op":"team_star","team":1,"enabled":true}).ok,"star once")
		else:
			rebuilt += 1
		var t: Dictionary = c.ui_state().field.teams[0]
		check(t.ids.size() == 3 and not t.waiting and not t.en_route and t.arrived == t.total,"field group")
	if tick % 100 == 0:
		check(Squads.valid_battle(b.d),"soldier ledger %d/%d" % [c.d.wave_index,tick])


func _initialize() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	_route(A,1184898622,"normal","elite",C.FIELD_RULES)
	_route(B,1214,"normal","elite",C.FIELD_RULES)
	check(wins==2 and rebuilt==18 and forged>0,"two field routes with merged teams")
	check(log.problems==0,"no engine errors")
	print("SQUADS_CHAPTER checks=",checks," failures=",failures," wins=",wins," resumes=",resumes," rebuilds=",rebuilt," waves_after_fusion=",forged)
	quit(int(failures>0))
