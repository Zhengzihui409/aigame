extends "res://army/tests/check_west_wall.gd"
## The sprite is only an optical measurement here. It is never used for movement.
var plate := Image.new()


func _run_west() -> void:
	var log := TestLog.new()
	OS.add_logger(log)
	root.add_child(stage)
	stage.set_viewport_size(Vector2(1280,720))
	var bytes := FileAccess.get_file_as_bytes("res://army/art/rampart/western_curtain.png")
	if plate.load_png_from_buffer(bytes)!=OK:
		quit(2)
		return
	# Scan every half-pixel row along the final stretch. Exclude the ink
	# outline of the wall itself. No pier silhouette may enter the field.
	var top := floori((950+(1050-625)*1.04)*2)
	var bottom := floori((950+(1236-625)*1.04)*2)
	for row in range(top,bottom+1):
		var clear := true
		for x in range(644,plate.get_width()):
			if plate.get_pixel(x,row).a>=.5:
				clear = false
				break
		check(clear,"outer ground at texture row %d"%row)
		check(plate.get_pixel(480,row).a>.9,"solid deck at texture row %d"%row)
	for y in [1128.125,1190.,1210.625,1236.]:
		for kind in ["skeleton","spider"]:
			await _march(kind,y)
		await _attack(y)
	check(log.problems==0,"no engine errors")
	print("PIER checks=",checks," failures=",failures," render=",render)
	quit(int(failures>0))


func _ground(p: Vector2) -> bool:
	var local := (p-M.GATE)*Stage.OpenField.SCALE
	if local.x<2 or local.x>=128:
		return true
	var texel := Vector2i((local+Vector2(320,950))*2)
	return plate.get_pixelv(texel).a<.5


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
			print("CONTACT ",hit)
			if render and y==1236:
				await _frame("bone-guard-hit")
			return
	check(false,"missing contact "+str(y))
