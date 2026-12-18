extends "res://army/tests/check_field_first.gd"
## Exercise the same buttons used by real players, including stored soldiers.
func opening() -> void:
	await start_default()
	for i in 2:
		await button("camp/%d"%i)
		await button("stance/attack")
	await button("page/scout")
	await button("start")
	await rest(2.3)
	await sweep(Vector2(95,150),Vector2(screen-110,575),true)
	print("box ",u.field.ids)
	check(u.field.ids.size()==3,"first three selected")
	if u.field.ids.size()!=3:
		return
	await button("field/team_save")
	await button("field/team_star/1")
	await shot("01-squad")
	check(u.view.field.teams[0].star,"real star")
	await button("field/skill")
	await point_at(Vector2(560,380))
	await button("field/cancel")
	check(not u.view.skill.used,"skill retained")
	for i in 120:
		if u.phase!=Main.BATTLE:
			break
		await rest(.7)
	check(u.phase==Campaign.REWARD,"real victory")
	if u.phase!=Campaign.REWARD:
		return
	await rest(.7)
	await pick_one("pick/")
	await button("claim")
	await button("next")
	if "finish" in u.regions:
		await button("finish")
	await pick_one("rogue/pick/")
	await button("page/forge")
	await button("host/s1")
	await button("select/p2")
	await shot("02-inherit")
	await button("cancel")
	await button("page/city")
	check(u.prep.field.teams[0].targets=={"s1":2,"p2":1},"cancel preserves targets")
	if scenario=="fusion":
		await button("page/forge")
		await button("host/s1")
		await button("select/p2")
		await button("fuse")
		await rest(1.4)
		await button("page/city")
		print("after ",u.prep.field.teams)
		await button("field/roster/open/1")
		await shot("03-empty")
		await pick_one("field/roster/fill/")
		await button("field/roster/apply")
		check(not u.prep.field.teams[0].targets.has(""),"vacancy filled")
		return
	await button("field/roster/open/1")
	for card in ["s1","s1","p2","p2"]:
		await button("field/roster/more/"+card)
	await shot("03-plan")
	await button("field/roster/apply")
	check(u.prep.field.teams[0].targets=={"s1":4,"p2":3},"new targets")
	if scenario=="manual":
		await button("field/roster/open/1")
		await button("field/team_auto/1")
		await button("field/roster/close")
		await button("camp/0")
		await button("prep_policy/stock")
		await button("stance/attack")
	await button("start")
	if not u.is_in_city():
		await button("city_view")
	await button("field/team/1")
	await shot("04-marching")
	for key in u.regions:
		if key.begins_with("field/select_camp/") or key.begins_with("field/manage/"):
			for other in u.regions:
				if other.begins_with("field/roster/") or other.begins_with("field/team_") or other=="field/clear":
					check(not u.regions[key].intersects(u.regions[other]),"city controls separated "+key+" "+other)
	if scenario=="manual":
		await button("field/roster/open/1")
		await button("field/roster/reserve/s1/0")
		await button("field/roster/count/1")
		await shot("05-reserve")
		await button("field/roster/send")
		check(u.view.supply.ticket==1,"one transfer")
	# Members walk from different barracks. The first arrival is only
	# one soldier, so wait for the requested party before clicking.
	var count := 2 if scenario=="manual" else 3
	for i in 45:
		if u.view.field.teams[0].assembly>=count:
			break
		await rest(.3)
	print("waiting ",u.view.field.teams)
	await shot("06-gate")
	check(not u.field.from_camp.has("barrack_0") and not u.field.ids,"assembly is not deployed")
	if scenario=="manual":
		check(u.field.from_camp.has("barrack_1"),"other camp still deploys independently")
	await button("field/select_camp/0")
	check(not u.field.ids and u.field.group==1,"empty card keeps waiting squad")
	check(u.view.field.teams[0].assembly==count,"actual assembly")
	if scenario!="full":
		await button("field/team_depart")
		check(u.view.field.teams[0].ids.size()==count and u.view.field.teams[0].total==7,"early launch")
	else:
		await button("front")
		for i in 70:
			if u.view.field.teams[0].ids:
				break
			await rest(.3)
		check(u.view.field.teams[0].ids.size()==7,"full launch")
	check(u.field.from_camp.has("barrack_0"),"deployed members keep their camp")
	await shot("07-launch")
	print("launched ",u.view.field.teams)
	await rest(.8)
