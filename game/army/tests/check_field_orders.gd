extends "res://army/tests/check_field_touch.gd"
## Real root input, UI snapshots and orders. Fixtures change only the initial
## roster / building budget, plus one lethal hit to force a split.
func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	for width in [1280,1600]:
		screen = width
		root.size = Vector2i(width,720)
		slot = "orders_%d_%d"%[OS.get_process_id(),width]
		await frame()
		await mount(true)
		await joined()
		await desktop()
		await sources()
		await muster()
		u.free()
		cleanup(slot)
	print("ORDERS checks=",checks," failures=",failures," rendered=",renders)
	await create_timer(1.5).timeout
	quit(int(failures>0))


func mouse(p: Vector2,key: int,down: bool,shift := false,ctrl := false,canceled := false) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.button_index = key
	e.pressed = down
	e.shift_pressed = shift
	e.ctrl_pressed = ctrl
	e.canceled = canceled
	root.push_input(e,true)


func motion(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	root.push_input(e,true)


func keyboard(key: int,down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = down
	root.push_input(e,true)


func right(p: Vector2,ctrl := false) -> void:
	mouse(p,MOUSE_BUTTON_RIGHT,true,false,ctrl)
	mouse(p,MOUSE_BUTTON_RIGHT,false,false,ctrl)
	await frame()


func new_battle(extra := false) -> void:
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":14})
	if extra:
		u.prep.gold = 60
		for plot in 2:
			check(City.confirm_build(u.prep,plot,"barrack").ok,"build extra camp")
		u.prep.cards.s3 = Units.card("s3","skeleton")
		u.prep.cards.a4 = Units.card("a4","archer")
		u.prep.cards.w5 = Units.card("w5","wolf")
		u.prep.next_id = 6
		u.prep.barracks[2].card_id = "s3"
		u.prep.barracks[3].card_id = "a4"
		u.refresh()
	await frame()
	await click("start")
	await advance(3)


func active(i: int) -> Array:
	var camp: String = u.view.city.barracks[i].instance_id
	var result := []
	for row in u.view.units:
		if not row.enemy and row.hp>0 and not row.is_summoned_minion and row.parent_uid<0 and u.view.batches[row.batch_id].instance_id==camp:
			result.append(row.uid)
	return result


func pick(uid: int) -> Vector2:
	var feet: Vector2 = u.field.foot(u,u.field.by_id[uid])
	for dy in [0,-10,-23,-32,-41,-54]:
		for dx in [0,12,-12,22,-22]:
			var p := feet+Vector2(dx,dy)
			if u.hit(p)=="ground" and u.unit_at(p).get("uid")==uid:
				return p
	check(false,"pickable %d at %s"%[uid,feet])
	return feet


func joined() -> void:
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":15})
	await frame()
	await click("receive/iron_plate",true)
	check(not u.minimap.visible and not u.regions.has("overview"),"no map above receipt")
	await click("keep",true)
	await click("start",true)
	await advance(3)
	var before: String = u.battle.state_hash()
	var seq: int = u.view.sequence
	var ids := active(0)
	var other := active(1)
	var enemy: Dictionary = u.view.units.filter(func(row): return row.enemy)[0]
	var started := Time.get_ticks_msec()
	await click("field/select_camp/0",true)
	var selected := Time.get_ticks_msec()-started
	var point_on_map: Vector2 = u.minimap.position+u.minimap.projection*Vector2(enemy.x,enemy.y)
	touch(u.regions.overview.get_center(),true)
	move(point_on_map)
	touch(point_on_map,false)
	await frame()
	check(u.field.ids==ids and u.battle.state_hash()==before,"only camera changed")
	var seen := Time.get_ticks_msec()-started
	await tap(pick(enemy.uid),true)
	print("JOIN ",screen," ms selected=",selected," seen=",seen," focus=",Time.get_ticks_msec()-started," ids=",ids," enemy=",enemy.uid)
	check(u.view.sequence==seq+1 and ids.size()==2 and other.size()==1,"focus once")
	var mana: int = u.view.city.mana
	await click("field/manage/0",true)
	await click("field/supply/stance/attack",true)
	check(u.view.city.barracks[0].behavior=="attack" and u.view.city.mana==mana and u.view.sequence==seq+2 and u.field.ids==ids,"only future production")
	for uid in ids:
		check(u.field.by_id[uid].intent.op=="focus" and u.field.by_id[uid].intent.target==enemy.uid,"retain target")
	check(u.field.by_id[other[0]].intent.op=="hold","other camp unaffected")
	await shot("00-joined")
	for i in 20:
		await advance(.5)
		if active(0).any(func(uid): return uid not in ids):
			break
	var fresh := active(0).filter(func(uid): return uid not in ids)
	print("NEXT ",fresh," orders=",fresh.map(func(uid): return u.field.by_id[uid].intent))
	check(not fresh.is_empty() and fresh.all(func(uid): return u.field.by_id[uid].intent.op=="attack") and u.field.ids==ids,"new soldiers not selected")


func desktop() -> void:
	await new_battle()
	var f = u.field
	var first := active(0)
	var second := active(1)
	var a := first[0] as int
	var b := second[0] as int
	var before: int = u.view.sequence
	var snapshot: String = u.battle.state_hash()
	var camera: float = u.stage.camera_x()
	await click("field/select_camp/0")
	check(f.ids==first and u.battle.state_hash()==snapshot and u.stage.camera_x()==camera,"camp selects only")
	await shot("01-single")
	await click("help")
	await shot("01-controls")
	await click("dismiss")
	var save: Rect2 = u.regions["field/team_save"]
	var clear: Rect2 = u.regions["field/clear"]
	await tap(pick(a))
	check(f.ids==[a],"mouse replaces")
	var p := pick(b)
	for want in [[a,b],[a]]:
		mouse(p,MOUSE_BUTTON_LEFT,true,true)
		mouse(p,MOUSE_BUTTON_LEFT,false,true)
		check(f.ids==want,"shift toggles")
	var start := Vector2(110,168)
	var end := Vector2(screen-110,522)
	mouse(start,MOUSE_BUTTON_LEFT,true)
	motion(end)
	await shot("02-direct")
	mouse(end,MOUSE_BUTTON_LEFT,false)
	await frame()
	check(f.ids.size()==3 and u.view.sequence==before,"instant box")
	check(save==u.regions["field/team_save"] and clear==u.regions["field/clear"],"stable actions")
	await shot("03-mixed")
	mouse(start,MOUSE_BUTTON_LEFT,true,true)
	motion(end)
	mouse(end,MOUSE_BUTTON_LEFT,false,true)
	check(not f.ids,"shift box removes all")
	await frame()
	await click("field/select_camp/0",true)
	var ground := world(Vector2(384,717))
	var card: Vector2 = u.regions["field/manage/0"].get_center()
	touch(card,true)
	move(ground)
	touch(ground,false)
	mouse(card,MOUSE_BUTTON_LEFT,true)
	motion(ground)
	mouse(ground,MOUSE_BUTTON_LEFT,false)
	await right(card)
	check(not u.city.open() and f.ids==first and u.view.sequence==before,"drag out / right card never leaks")
	await right(ground)
	check(f.by_id[a].intent.op=="move" and u.view.sequence==before+1,"right move once")
	await right(world(Vector2(404,689)),true)
	check(f.by_id[a].intent.op=="attack_move" and u.view.sequence==before+2,"ctrl right attack move")
	before = u.view.sequence
	mouse(ground,MOUSE_BUTTON_RIGHT,true)
	mouse(ground,MOUSE_BUTTON_RIGHT,false,false,false,true)
	mouse(ground,MOUSE_BUTTON_RIGHT,true)
	motion(card)
	mouse(card,MOUSE_BUTTON_RIGHT,false)
	check(before==u.view.sequence,"right cancel")
	await click("field/skill")
	await tap(ground)
	await right(ground)
	check(not f.aim and not u.view.skill.used and before==u.view.sequence and f.ids==first,"skill cancel alone")
	await click("field/manage/0")
	await shot("04-quick")
	await click("field/supply/stance/rally")
	await tap(ground)
	await right(ground)
	check(not f.aim and before==u.view.sequence and f.ids==first,"rally cancel alone")
	await click("field/manage/0")
	await click("field/supply/stance/defend")
	await tap(ground)
	var mana: int = u.view.city.mana
	var orders: Dictionary = f.by_id[a].intent.duplicate(true)
	await click("field/cast")
	check(u.view.sequence==before+1 and f.ids==first and u.view.city.mana==mana and orders==f.by_id[a].intent and u.view.city.barracks[0].pos.distance_to(Vector2(384,717))<1,"stance only")
	await click("field/team_save")
	await click("field/team_star/1")
	await click("field/team_auto/1")
	check(u.view.field.teams[0].star and not u.view.field.teams[0].auto,"star and auto")
	var started := Time.get_ticks_msec()
	await click("field/select_camp/0")
	var selected := Time.get_ticks_msec()-started
	check(f.ids==first and u.view.field.teams[0].ids==first and not f.group,"camp keeps team roster")
	before = u.view.sequence
	mouse(start,MOUSE_BUTTON_MIDDLE,true)
	motion(end)
	mouse(end,MOUSE_BUTTON_MIDDLE,false)
	check(u.stage.camera_x()>camera+200 and f.ids==first,"middle pan")
	var cam: float = u.stage.camera_x()
	keyboard(KEY_D)
	u.field.tick(u,.25)
	keyboard(KEY_D,false)
	check(u.stage.camera_x()>cam,"WASD")
	mouse(start,MOUSE_BUTTON_WHEEL_UP,true)
	mouse(start,MOUSE_BUTTON_WHEEL_UP,false)
	check(u.zoom_level()>1,"wheel")
	var enemy: Dictionary = u.view.units.filter(func(row): return row.enemy)[0]
	# Locate the off-screen enemy with the actual middle button, without
	# making a new selection or changing the command sequence.
	for step in 5:
		var offset: Vector2 = f.foot(u,enemy)-Vector2(screen/2,360)
		if offset.length()<100:
			break
		var center := Vector2(screen/2,360)
		mouse(center,MOUSE_BUTTON_MIDDLE,true)
		motion(center+offset.limit_length(285))
		mouse(center+offset.limit_length(285),MOUSE_BUTTON_MIDDLE,false)
		await frame()
	var seen := Time.get_ticks_msec()-started
	await right(pick(enemy.uid))
	print("ROUTE ",screen," ms after ready: selected=",selected," enemy=",seen," focus=",Time.get_ticks_msec()-started," delta=",u.view.sequence-before)
	check(u.view.sequence==before+1 and f.by_id[a].intent.target==enemy.uid and f.by_id[b].intent.op=="hold","focus enemy only with selected")
	await shot("05-focus")
	var intent: Dictionary = f.by_id[a].intent.duplicate(true)
	await click("field/manage/0")
	await click("field/supply/stance/attack")
	check(u.view.sequence==before+2 and f.by_id[a].intent==intent and f.ids==first,"frontline reroute preserves focus")
	before += 1
	cam = u.stage.camera_x()
	keyboard(KEY_1)
	check(f.ids==first and f.group==1 and u.stage.camera_x()==cam,"number selects")
	keyboard(KEY_1,false)
	keyboard(KEY_1)
	keyboard(KEY_1,false)
	check(u.stage.camera_x()<cam and u.view.sequence==before+1,"repeat locates without command")
	await frame()
	await click("city_view")
	await advance(.45)
	check(u.is_in_city(),"inside")
	await click("field/select_camp/1")
	await shot("06-inside")
	cam = u.stage.camera_x()
	await click("field/manage/1")
	await click("field/supply/stance/rally")
	check(u.stage.camera_x()==cam and u.pan_elapsed==u.PAN_SECONDS and f.ids==second,"inside stance stays")
	await click("front")
	await advance(.45)
	check(not u.is_in_city() and f.aim.get("behavior")=="rally","explicit front keeps aim")
	await right(ground)
	mouse(start,MOUSE_BUTTON_RIGHT,true)
	u.interrupt()
	mouse(start,MOUSE_BUTTON_RIGHT,false)
	await shot("07-interrupt")
	check(u.hud.menu and not f.mode and not f.desktop.button and u.view.sequence==before+1,"lost focus releases")
	await click("resume")
	check(f.ids==second,"resume selection")


func sources() -> void:
	await new_battle(true)
	var f = u.field
	var original := active(0)
	var peers := active(2)
	await click("field/select_camp/2")
	check(f.ids==peers and peers.size()==2 and original[0] not in peers,"identical kind separate camps")
	await click("field/manage/0")
	await click("city/details")
	await click("city/pick/w5")
	await shot("08-switch")
	await click("city/assign")
	await click("city/close")
	await click("field/select_camp/0")
	check(f.ids==original and u.view.city.barracks[0].card_id=="w5","switch keeps old origin")
	await advance(10)
	check(f.ids==original and active(0).size()>original.size(),"new arrivals do not join")
	await click("field/select_camp/0")
	check(f.ids==active(0) and f.groups().size()==2,"refresh mixed origin")
	await shot("09-origin")
	var killed: int = original[0]
	u.battle._casualties({killed:100000})
	u.refresh()
	await frame()
	await click("field/select_camp/0")
	check(killed not in f.ids and u.view.units.any(func(row): return row.parent_uid==killed) and f.ids==active(0),"dead and child omitted")
	for i in 4:
		await click("field/select_camp/%d"%i)
		await click("field/team_save")
	check(u.view.field.teams.size()==4,"four squads")
	for i in 4:
		keyboard(KEY_1+i)
		keyboard(KEY_1+i,false)
		check(f.ids==u.view.field.teams[i].ids,"number %d"%(i+1))
	await shot("10-four")
	for k in u.regions:
		if k.begins_with("field/manage/") or k.begins_with("field/select_camp/"):
			var r: Rect2 = u.regions[k]
			check(r.size.x>=48 and r.size.y>=48,"camp target size")
			for other in u.regions:
				if k!=other:
					check(not r.intersects(u.regions[other]),"card clear "+k+" "+other)
	var sources_before: Dictionary = f.from_camp.duplicate(true)
	await click("pause")
	var copy := Campaign.new()
	check(copy.restore(Store.load_run(slot).snapshot),"restore mixed")
	if copy.battle:
		u.run = copy
		u.transition()
		await frame()
		check(u.field.from_camp==sources_before,"restored origins")
		u.battle.paused = false
		check(u.battle.confirm_build(2,"barrack").ok,"fifth barrack")
		u.refresh()
		await frame()
		await click("field/select_camp/0")
		check(u.regions["field/manage/4"].size.x>=48 and not u.regions["field/manage/4"].intersects(u.regions["field/total"]),"fifth does not cover actions")
		await shot("10-five")
		await click("field/manage/4")
		await click("city/details")
		await click("city/close")
	await new_battle()
	await click("field/manage/0")
	await click("city/details")
	await click("field/supply/policy/stock")
	await advance(6)
	await click("field/supply/teleport")
	await tap(world(Vector2(210,660)),true)
	var old := active(0)
	await click("field/cast")
	check(active(0)==old and u.view.orders.back().status=="pending","pending excluded")
	await advance(.1)
	await click("field/select_camp/0")
	check(u.field.ids==active(0) and u.field.ids.size()==old.size()+1,"teleport selected on landing")
	await click("field/select_camp/1")
	var previous: Array = u.field.ids.duplicate()
	var damage := {}
	for uid in active(0):
		damage[uid] = 100000
	u.battle._casualties(damage)
	u.refresh()
	await frame()
	var before: int = u.view.sequence
	await click("field/select_camp/0")
	check(not active(0) and previous==u.field.ids and before==u.view.sequence,"empty preserves other selection")
	await shot("11-empty")


func muster() -> void:
	# Play the first wave and edit the next wave's targets with actual buttons.
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":14})
	await frame()
	for i in 2:
		await click("camp/%d"%i,true)
		await click("stance/attack",true)
	await click("start",true)
	await advance(2.3)
	mouse(Vector2(110,156),MOUSE_BUTTON_LEFT,true)
	motion(Vector2(screen-110,528))
	mouse(Vector2(screen-110,528),MOUSE_BUTTON_LEFT,false)
	await frame()
	check(u.field.ids.size()==3,"first three")
	await click("field/team_save",true)
	await click("field/team_star/1",true)
	await advance(85)
	check(u.phase==Campaign.REWARD,"first victory")
	if u.phase!=Campaign.REWARD:
		return
	for i in 12:
		u._process(.1)
	await frame()
	await choose("pick/")
	await click("claim",true)
	await click("next",true)
	if "finish" in u.regions:
		await click("finish",true)
	await choose("rogue/pick/")
	await click("field/roster/open/1",true)
	for card in ["s1","s1","p2","p2"]:
		await click("field/roster/more/"+card,true)
	await click("field/roster/apply",true)
	await click("start",true)
	await click("city_view",true)
	await advance(.5)
	await click("field/team/1",true)
	await advance(8)
	check(u.is_in_city() and not u.field.from_camp and u.view.field.teams[0].assembly==3,"three waiting inside")
	await shot("12-muster")
	var before: int = u.view.sequence
	await click("field/team_depart",true)
	check(u.view.sequence==before+1 and active(0).size()==2 and active(1).size()==1 and u.view.field.teams[0].total==7,"exactly one launch by source")
	await shot("13-launch")


func choose(prefix: String) -> void:
	for k in u.regions:
		if k.begins_with(prefix) and k!=prefix:
			await click(k,true)
			return
	check(false,"missing "+prefix)
