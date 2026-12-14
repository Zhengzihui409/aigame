extends SceneTree
## Boundaries are exercised through the same touch path as a normal hand.
const Face = preload("res://view/card_face.gd")
const Night = preload("res://view/night.gd")
const Cards = preload("res://data/cards.gd")
var night: Night
var errors := 0
var visual := false
var dest: String

func _initialize() -> void:
	visual="--visual" in OS.get_cmdline_user_args()
	run.call_deferred()

func check(value: bool, description: String) -> void:
	if not value:
		errors+=1
		printerr("FAIL ",description)

func tap(p: Vector2, release: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position=night.hud.to_global(p if down else release)
		event.pressed=down
		event.index=0
		night.hud._input(event)

func shot(name: String) -> void:
	if not visual: return
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.save_png(dest.path_join(name+".png"))==OK,"capture "+name)

func layers() -> void:
	check(Face.SHEET.get_size()==Face.CELL*Vector2(8,7),"sheet grid")
	check(Face.KINDS.size()==15 and Face.KINDS.size()==Cards.NAMES.size(),"coverage")
	check(Cards.DEPLOY_COST==2 and Cards.TACTIC_COST==1,"rebake printed price gems after cost changes")
	for kind: String in Cards.NAMES:
		check(kind in Face.KINDS,"present in atlas "+kind)
		check(Face.title(kind,"","")==Cards.NAMES[kind],"unmodified name")
		for price in [-1,0,1,2,8]:
			var pair := Face.cost_cells(kind,price)
			check((pair.x==-1)==Cards.is_spell(kind),"spell uses a single gem")
			if not Cards.is_spell(kind):
				check((pair.x==Face.DEPLOY)==(price<0 or price>=Cards.DEPLOY_COST),"deploy threshold")
			check((pair.y==Face.TACTIC)==(price<0 or price>=Cards.TACTIC_COST),"tactic threshold")
	for i in 56:
		var crop := Rect2(Face.origin(i),Face.SIZE*Face.SCALE)
		check(Rect2(Vector2.ZERO,Face.SHEET.get_size()).encloses(crop),"contained region")
	check(Face.title(Cards.SPIDER,Cards.TOWER,"")=="移动蜘蛛","directional name")
	check(Face.title(Cards.TOWER,Cards.SPIDER,"")=="蛛网箭塔","web attachment")
	var parts:=Face.title_rows(Cards.TOWER,Cards.SPIDER,Cards.TOWER,97)
	check(parts==PackedStringArray(["连弩蛛网","箭塔"]),"name wraps on a word boundary")
	for body: String in Cards.BUILDINGS + Cards.FIGHTER_CODES.keys():
		for graft: String in Cards.NAMES:
			for next: String in Cards.NAMES:
				if next==graft: continue
				var lines:=Face.title_rows(body,graft,next,97)
				check("".join(lines)==Face.title(body,graft,next),"two grafts in title")
				for part in lines:
					check(not part.is_empty() and part.length()*18<=97,"legible wrapped card")

func run() -> void:
	layers()
	night=Night.new()
	root.add_child(night)
	night.set_process(false)
	night.sound.set_muted(true)
	var ui:=night.hud
	dest=ProjectSettings.globalize_path("res://../build/cards-"+str(int(night.view_size.x)))
	if visual:
		DirAccess.make_dir_recursive_absolute(dest)
	for width in [1280,1600]:
		night._action("journey")
		night._action("begin")
		night.curtain.skip()
		ui.configure(width,night.sim)
		var w:=night.sim
		for i in 49: night._process(.25)
		check(w.hand.size()==8 and ui.hand_boxes.size()==8,"max hand")
		var before:=w.snapshot()
		if int(night.view_size.x)==width: await shot("full")
		for i in 8:
			var r: Rect2=ui.hand_boxes[i]
			check(r.size==Vector2(132,172) and r.end.y<=720,"real size and bottom margin")
			check(r.position.x>=-width*.5 and r.end.x<=width*.5,"viewport contains hand")
			for j in i:
				check(not r.intersects(ui.hand_boxes[j]),"non-overlap")
		for i in [0,7]:
			var resting: Rect2=ui.hand_boxes[i]
			var low:=resting.get_center()+Vector2(0,84)
			tap(low,low)
			var lifted: Rect2=ui.hand_boxes[i]
			check(ui.held==w.hand[i] and lifted.position.y<resting.position.y,"bottom-edge tap and lift")
			check(lifted.position.y-3>=522 and lifted.size.x>=120,"clear of status ribbon")
			for target in ui.targets:
				check(not target.intersects(lifted),"target stays clear")
			if int(night.view_size.x)==width: await shot("raised-"+str(i))
			var high:=lifted.position+Vector2(60,2)
			tap(high,high)
			check(ui.held==-1 and w.snapshot()==before,"tap raised lip to cancel")
			tap(resting.get_center(),Vector2(0,429))
			check(ui.held==-1 and w.snapshot()==before,"edge drag cancellation")
	night.queue_free()
	await process_frame
	if visual:
		var board := preload("res://view/hud.gd").new()
		board.draw.connect(draw_board.bind(board))
		root.add_child(board)
		await shot("faces")
		board.queue_free()
	await create_timer(.3).timeout
	print("CARD_FACE_TESTS failures=",errors)
	quit(1 if errors else 0)

func draw_board(ui) -> void:
	for i in 15:
		var rect := Rect2(22+(i%8)*158,20+(i/8)*200,132,172)
		ui.card_face.draw_card(ui,rect,Face.KINDS[i])
	for i in 8:
		var rect := Rect2(22+i*158,436,132,172)
		var body: String = [Cards.TOWER,Cards.TOWER,Cards.GUARD,Cards.TOWER,Cards.TOWER,Cards.SPIDER,Cards.BELL,Cards.SPIDER][i]
		var ability: String = ["","","","",Cards.SPIDER,Cards.TOWER,Cards.SPIDER,""][i]
		ui.card_face.draw_card(ui,rect,body,ability,Cards.TOWER if i==6 else "",[0,1,2,8,8,8,8,8][i],i==2,i==3,i==7)
