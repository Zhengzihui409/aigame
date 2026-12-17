extends "res://army/tests/check_army_v10.gd"


func _initialize() -> void:
	_route(A,1184898622,"normal","elite",C.FLAG_RULES)
	_route(B,1214,"normal","elite",C.FLAG_RULES)
	_route(A,1184898622,"normal","elite",C.SUPPLY_RULES)
	_route(B,1214,"normal","elite",C.SUPPLY_RULES)
	check(wins==4,"four complete routes without paid summons")
	for suffix in ["",".tmp",".bak",".bad"]:
		var path: String = Store.PREFIX + slot + ".save" + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("SUPPLY_CHAPTER checks=",checks," failures=",failures," wins=",wins," resumes=",resumes)
	quit(int(failures>0))
