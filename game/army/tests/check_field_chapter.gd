extends "res://army/tests/check_army_v10.gd"


func _choice(c: Campaign, pick: String) -> void:
	super(c,pick)
	for i in c.d.city.barracks.size():
		check(City.field_issue(c.d.city,{"op":"stance","slot":i,"behavior":"attack"}).ok,"attack from barrack")


func _initialize() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	_route(A,1184898622,"normal","elite",C.FIELD_RULES)
	_route(B,1214,"normal","elite",C.FIELD_RULES)
	check(wins==2,"two field routes")
	check(log.problems==0,"no engine errors")
	print("FIELD_CHAPTER checks=",checks," failures=",failures," wins=",wins," resumes=",resumes)
	quit(int(failures>0))
