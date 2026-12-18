extends SceneTree
## Isolated controller contract. No campaign is loaded, no saves, no simulated
## combat. Exercise the exact touch routes while the team economy is separate.
const Controller = preload("res://army/view/army_field_touch.gd")
const Main = preload("res://army/view/army_main.gd")
const Units = preload("res://army/data/units.gd")


class Orders extends Controller:
	var calls := []
	var camera := Vector2.INF

	func issue(_u,o: Dictionary) -> bool:
		calls.append(o.duplicate(true))
		return true

	func focus(_u,p: Vector2) -> void:
		camera = p

	func redraw(u) -> void:
		u.queue_redraw()


class SquadPanel extends Main:
	func _ready() -> void:
		field = Orders.new()
		set_process(false)
		run.start(1214,"default","fog_valley")
		run.start_battle()
		in_hub = false
		view = {"field":{"teams":[],"gate":Vector2(80,625)},"supply":{"assembly":[]}}
		var units := []
		for uid in range(1,7):
			var row := Units.stats("skeleton" if uid<5 else "archer")
			row.merge({"enemy":false,"uid":uid,"x":1100,"y":320})
			units.append(row)
		view.units = units
		field.sync(self)
		field.replace([1,2,3,4,5])

	func _draw() -> void:
		regions.clear()
		hud.field_ui._selection(self)
		hud.field_ui._squads(self)

	func _input(e: InputEvent) -> void:
		field.input(self,e)

	func activate(key: String,_pos: Vector2) -> void:
		field.act(self,key)

	func _notification(_what: int) -> void:
		pass

	func _exit_tree() -> void:
		stage.free()
		sound.free()


var panel: SquadPanel
var checks := 0
var errors := 0


func test(value: bool,description: String) -> void:
	checks += 1
	if not value:
		errors += 1
		printerr("FAIL ",description)


func press(key: String) -> void:
	test(panel.regions.has(key),key)
	if not panel.regions.has(key):
		return
	var p: Vector2 = panel.regions[key].get_center()
	test(panel.hit(p)==key,"hit "+key)
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = p
		root.push_input(e,true)


func update() -> void:
	panel.queue_redraw()
	await process_frame
	await process_frame


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(1280,720)
	panel = SquadPanel.new()
	root.add_child(panel)
	await update()
	var c: Orders = panel.field
	test(not panel.regions.has("field/team/1"),"no empty squads")
	press("field/team_save")
	test(c.calls==[{"op":"team_save","ids":[1,2,3,4,5]}],"save actual selection")
	var teams: Array = panel.view.field.teams
	var row := {"id":1,"ids":[1,2,3,4,5],"total":5,"auto":true,"star":false,
		"waiting":false,"arrived":5,"pos":Vector2(1100,320)}
	teams.append(row)
	c.replace([1,3])
	await update()
	press("field/team/1")
	test(c.ids==row.ids and not c.camera.is_finite(),"single only selects")
	press("field/team/1")
	test(c.camera==row.pos and c.calls.size()==1,"double only focuses")
	await update()
	press("field/team_auto/1")
	press("field/team_star/1")
	test(c.calls[-2]=={"op":"team_auto","team":1,"enabled":false},"disable auto")
	test(c.calls[-1]=={"op":"team_star","team":1,"enabled":true},"star")
	c._tap_ally(panel,c.by_id[5])
	c._tap_ally(panel,c.by_id[6])
	await update()
	test(row.ids==[1,2,3,4,5],"not edited yet")
	press("field/team_update")
	test(c.calls.size()==3,"update must confirm")
	press("field/team_update")
	test(c.calls[-1]=={"op":"team_update","team":1,"ids":[1,2,3,4,6]},"replace")
	row.waiting = true
	row.arrived = 3
	row.ids = []
	row.cards = [Units.stats("skeleton"),Units.stats("archer")]
	await update()
	press("field/team/1")
	press("field/team_depart")
	test(c.calls[-1]=={"op":"team_depart","team":1},"early departure")
	for i in range(2,5):
		var next := row.duplicate(true)
		next.id = i
		teams.append(next)
	c.replace([1,2])
	await update()
	test(not panel.regions.has("field/team_save"),"no overwrite")
	press("field/team/4")
	await update()
	press("field/team_disband")
	press("field/team_disband")
	test(c.calls[-1]=={"op":"team_disband","team":4},"disband")
	teams.clear()
	await update()
	test(not panel.regions.has("field/team/4"),"last removed")
	panel.free()
	print("FIELD_SQUAD_CONTRACT checks=",checks," failures=",errors)
	quit(int(errors>0))
