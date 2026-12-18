extends "res://army/tests/check_opening_chapter.gd"


# 侧队可在中央大军抵达前拆墙。看侦察后留骷髅卫兵，主力继续进攻。
func _choice(c: Campaign, pick: String) -> void:
	super(c,pick)
	if c.d.wave_index in [3,4,9] and c.d.current_node!="n1b" and c.d.difficulty=="normal":
		for row in c.d.wave.plan:
			if row.task=="flank":
				check(c.field_issue({"op":"stance","slot":0,"behavior":"defend","pos":Vector2(206,row.pos.y)}).ok,"guard outside flank")
				break


func _prepare(c: Campaign, n: int, card_id: String) -> void:
	# 先留熔炉升级费，后期再升级兵营。
	if n in [3,4] and c.d.current_node!="n1b":
		var city: Dictionary = c.d.city
		for camp in city.barracks:
			if not city.cards[camp.card_id].grafts and city.cards[camp.card_id].kind!=city.cards[card_id].kind:
				check(c.confirm_fusion(camp.card_id,card_id).ok,"graft recruit")
				break
		while city.gate_hp<650 and City.preview_repair(city).ok:
			City.confirm_repair(city)
		return
	if n==4 and c.d.current_node=="n1b":
		# 蛛巢路线留足下两级熔炉费用。
		return
	super(c,n,card_id)


func _initialize() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	_route(B,1214,"normal","elite",C.WALL_RULES)
	_route(A,1184898622,"normal","elite",C.WALL_RULES)
	check(wins==2,"both wall routes")
	_route(B,1214,"blood_moon","standard",C.WALL_RULES)
	check(wins==3,"blood moon")
	check(profile.save(slot),"archive new rule")
	var loaded := Profile.new()
	check(loaded.load_profile(slot).ok and loaded.d.runs[0].rules_version==C.WALL_RULES,"read archive")
	check(log.problems==0,"no engine errors")
	print("WALL_CHAPTER checks=",checks," failures=",failures," wins=",wins," resumes=",resumes)
	quit(int(failures>0))
