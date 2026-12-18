extends "res://army/tests/check_field_chapter.gd"


func _choice(c: Campaign, pick: String) -> void:
	if c.d.wave_index==1:
		check(c.claim_opening_organ(c.d.opening_offer.options[0]),"keep opening part")
	check(not c.opening_pending() and not c.claim_opening_organ(c.d.opening_offer.picked),"no repeat")
	super(c,pick)


func _initialize() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	_route(B,1214,"normal","elite",C.OPENING_RULES)
	check(profile.save(slot),"save first win for replay")
	_route(A,1184898622,"normal","elite",C.OPENING_RULES)
	check(wins==2,"settle both routes")
	var loaded := Profile.new()
	check(loaded.load_profile(slot).ok and loaded.d.runs[0].rules_version==C.OPENING_RULES,"read rule 15 archive")
	check(log.problems==0,"no engine errors")
	print("PROFILE ",slot)
	print("OPENING_CHAPTER checks=",checks," failures=",failures," wins=",wins," resumes=",resumes)
	quit(int(failures>0))
