extends "res://army/tests/check_west_wall.gd"
## The sprite is only an optical measurement here. It is never used for movement.
var plate := Image.new()
var density: Vector2


func _run_west() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	root.add_child(stage)
	stage.set_viewport_size(Vector2(1280,720))
	var bytes := FileAccess.get_file_as_bytes("res://army/art/rampart/western_curtain.png")
	if plate.load_png_from_buffer(bytes)!=OK:
		quit(2)
		return
	density = Vector2(plate.get_size())/Vector2(448,1860)
	var origin := Vector2(320,950)
	var scale := Stage.OpenField.SCALE
	# All texture rows, including those between integer simulation points.
	# The gate road and the southern shore belong to the ground layer.
	var top := floori((origin.y+(14-M.GATE.y)*scale.y)*density.y)
	var bottom := floori((origin.y+(1236-M.GATE.y)*scale.y)*density.y)
	var first := floori((origin.x+2)*density.x)
	var deck := floori((origin.x-80)*density.x)
	for row in range(top,bottom+1):
		var clear := true
		for x in range(first,plate.get_width()):
			if plate.get_pixel(x,row).a>=.05:
				clear = false
				break
		check(clear,"outer ground at texture row %d"%row)
		check(plate.get_pixel(deck,row).a>.9,"solid deck at texture row %d"%row)
	for y in range(14,1237):
		var inner := -18. if absf(y-M.GATE.y)>175 else -99.
		var uv := Vector2i((origin+(Vector2(inner,y)-M.GATE)*scale)*density)
		check(plate.get_pixelv(uv).a<.05,"inner stop at world y=%d"%y)
	for y in [1128.125,1190.,1210.625,1236.]:
		for kind in ["skeleton","spider"]:
			await _march(kind,y)
		await _attack(y)
	await _projectiles()
	_cracks()
	if render and OS.get_environment("ARMY_UI_OUT"):
		await _views()
	check(log.problems==0,"no engine errors")
	print("PIER checks=",checks," failures=",failures," render=",render)
	quit(int(failures>0))


func _ground(p: Vector2) -> bool:
	var local := (p-M.GATE)*Stage.OpenField.SCALE
	if local.x<2 or local.x>=128:
		return true
	var texel := Vector2i((local+Vector2(320,950))*density)
	return plate.get_pixelv(texel).a<.05


func _march(kind: String, y: float) -> void:
	var b := quiet()
	var u := add(b,kind,Vector2(-110,y))
	stage.set_overlay({})
	_camera(b,y,1.85)
	var capture := render and y==1236
	if capture:
		await _frame(kind+"-grounded")
	stage.set_overlay({"field_selected":[u.uid]})
	if capture:
		await _frame(kind+"-selected")
	for op in ["move","retreat"]:
		issue(b,{"op":op,"ids":[u.uid],"pos":Vector2(81,y)})
		var crossed := 0
		var valid := true
		for tick in 100:
			var prior := M.point(u)
			stage.consume_events(b.step())
			for sub in 3:
				stage.tick_visual(C.STEP/3.,false)
				var foot := stage.unit_feet(u.uid)
				var p := stage.screen_to_world(foot)
				valid = valid and _ground(p) and absf(p.y-y)<.01 and stage.unit_at_screen(foot).get("id")==u.uid
				valid = valid and p.x>=minf(prior.x,u.x)-.01 and p.x<=maxf(prior.x,u.x)+.01
				if (prior.x<80)!=(p.x<80):
					crossed += 1
					if capture:
						await _frame(kind+"-"+op+"-cross")
				prior = p
			if u.intent.op=="hold":
				break
		check(valid and crossed==1 and stage._overlay.field_selected==[u.uid],"selected "+kind+" "+op+" "+str(y))
		check(u.intent.op=="hold" and absf(u.x-(94 if op=="move" else -18))<5,"stop "+kind+" "+op)
		if capture:
			await _frame(kind+"-"+op+"-hold")


func _attack(y: float) -> void:
	var b := quiet()
	var foe := add(b,"bone_guard",Vector2(288,y),true)
	stage.set_overlay({})
	_camera(b,y,1.85)
	for i in 100:
		var events := b.step()
		stage.consume_events(events)
		for sub in 3:
			stage.tick_visual(C.STEP/3.,false)
			var p := stage.screen_to_world(stage.unit_feet(foe.uid))
			check(p.x>=93.99 and absf(p.y-y)<.01 and _ground(p),"approach "+str(p))
		if b.d.report.gate_hits:
			var hit: Dictionary = b.d.report.gate_hits.front()
			check(hit.tick==56 and hit.pos==Vector2(80,y) and hit.from==M.point(foe)
				and absf(hit.from.x-111.6003)<.01 and hit.amount==10,"unchanged first contact "+str(hit))
			check(b.d.city.gate_hp==C.GATE_HP-10 and hit.pos in stage._open.wall.hits,"real damage")
			_check_contact(hit.pos,"slash")
			print("CONTACT ",hit)
			if render and y==1236:
				await _frame("bone-guard-hit")
			return
	check(false,"missing contact "+str(y))


func _check_contact(mark: Vector2, strike: String) -> void:
	var wall := stage._open.wall
	var seen := []
	var offset := wall.IMPACT_OFFSET
	for slot in stage._fx._active:
		var f: Dictionary = stage._fx.pool[slot]
		if f.siege!="gate":
			continue
		var point: Vector2 = f.p if f.type=="spark" else f.q
		check(point==mark and f.impact_offset==offset,"projected "+f.type+" lands on crack")
		seen.append(f.type)
	check(seen==["spark",strike],"single contact "+strike)
	var texel := Vector2i(((mark-M.GATE)*Stage.OpenField.SCALE+offset+Vector2(320,950))*density)
	check(plate.get_pixelv(texel).a>.9,"contact on solid stone")
	check(offset.distance_to(Vector2(-16,-36))<1.,"bone guard spear tip")


func _projectiles() -> void:
	var b := quiet()
	add(b,"archer",Vector2(265,209),true)
	_camera(b,209,1.85)
	stage.consume_events(b.step())
	var mark := Vector2(80,209)
	check(b.d.report.gate_hits.size()==1 and b.d.report.gate_hits[0].pos==mark,"archer simulation contact")
	_check_contact(mark,"arrow")
	if render and OS.get_environment("ARMY_UI_OUT"):
		stage.tick_visual(.177,false)
		await _frame("archer-hit")
	# Earlier campaigns use the lane anchors and must not inherit a wall offset.
	var fx := Stage.Effects.new()
	fx.consume([{"type":"gate_hit","uid":1,"lane":0,"tick":0,"pos":mark}])
	check(fx.pool[0].p==Stage.Effects.siege_anchor("gate",0) and fx.pool[0].impact_offset==Vector2.ZERO,
		"legacy gate anchor")


func _cracks() -> void:
	var wall := stage._open.wall
	var mark := Vector2(80,625)
	wall.reset_impacts()
	for n in 5:
		wall.record([{"type":"gate_hit","pos":mark}],n)
		check(wall._hit_levels[mark]==mini(n,3),"successive crack level %d"%n)
	wall.record([{"type":"gate_hit","pos":mark}],13.)
	check(wall._hit_levels[mark]==0,"expired crack")
	wall.repair(14.)
	check(wall.hits.is_empty() and wall._hit_levels.is_empty(),"repaired cracks")
	var saved := {"tick":20,"report":{"gate_hits":[{"pos":mark,"tick":12},{"pos":mark,"tick":15}]}}
	for i in 2:
		wall.restore(saved)
		check(wall._hit_levels[mark]==1,"restore two contacts without duplicating damage")
	wall.reset_impacts()


func _views() -> void:
	var b := quiet()
	stage.bind(b)
	stage.set_overlay({})
	for zoom in [.515,1.,1.85]:
		stage.set_view_zoom(zoom)
		stage.browse_world(M.GATE)
		await _frame("gate-%d"%roundi(zoom*1000))
	stage.set_view_zoom(1.)
	stage.browse_world(Vector2(80,305))
	await _frame("walk-1000")
	stage.browse_world(Vector2(-270,432))
	await _frame("yard-1000")
	stage.browse_world(b.d.city.field.exits[0])
	await _frame("pines-1000")
