extends SceneTree
## Run with a window for PNG evidence. Headless runs exercise the same input routes.
const Campaign = preload("res://army/sim/army_campaign.gd")
const Units = preload("res://army/data/units.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const City = preload("res://army/sim/army_city.gd")
const Main = preload("res://army/view/army_main.gd")
const Scene = preload("res://army.tscn")
const B = preload("res://army/sim/army_battle.gd")
const C = preload("res://army/data/config.gd")
const Store = preload("res://army/sim/army_store.gd")
const Organs = preload("res://army/data/organs.gd")
var u: Main
var checks := 0
var failures := 0
var slot := ""
var out := ""
var screen := 0
var renders := DisplayServer.get_name() != "headless"


# Exercise the optional renderer API even in a checkout without variant artwork.
class VariantFixture:
	static var live := {}
	static var still := {}

	static func available_variants(kind: String,organs: Array) -> Array:
		var groups := []
		if kind=="skeleton":
			for id in ["web_silk","bat_wing"]:
				if id in organs:
					groups.append({"organ":id,"options":[{"id":"a","label":"上"},{"id":"b","label":"下"}]})
		return groups

	static func draw_live_preview(canvas,kind,organs,rect,time,pulse,highlight,strength,choices) -> void:
		live = choices.duplicate()
		Main.Actors.draw_live_preview(canvas,kind,organs,rect,time,pulse,highlight,strength)

	static func draw_portrait(canvas,kind,organs,rect,enemy,enraged,choices) -> void:
		still = choices.duplicate()
		Main.Actors.draw_portrait(canvas,kind,organs,rect,enemy,enraged)


# Record actual draw calls, including non-interactive text which has no hit region.
class WorkshopProbe extends Main:
	var labels := {}
	var panels: Array[Rect2] = []

	func _draw() -> void:
		labels.clear()
		panels.clear()
		super._draw()

	func label(s: String, x: float, y: float, size := 18, color := CREAM, title := false, left := false) -> void:
		var font := SERIF if title else SANS
		var span := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
		labels[s] = Rect2(x if left else x-span.x*.5,y-span.y*.5,span.x,span.y)
		super.label(s,x,y,size,color,title,left)

	func panel(r: Rect2, fill := PANEL, border := EDGE, stitched := false) -> void:
		panels.append(r)
		super.panel(r,fill,border,stitched)


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, desc: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", screen, " ", desc)


func frame() -> void:
	await process_frame
	await process_frame


func mount(probe := false) -> void:
	u = WorkshopProbe.new() if probe else Scene.instantiate()
	u.slot = slot
	u.profile_slot = slot
	root.add_child(u)
	u.set_process(false)
	await frame()


func shot(title: String) -> void:
	await frame()
	for id in u.regions:
		var r: Rect2 = u.regions[id]
		check(Rect2(0,0,screen,720).encloses(r),title+" inside "+id)
	if renders:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size() == Vector2i(screen, 720), "actual resolution")
		check(image.save_png(out.path_join("%s-%dx720.png" % [title, screen])) == OK, title)


func point(route: int, x: float) -> Vector2:
	return u.stage.world_to_screen(Vector2(x, C.LANE_Y[route]))


func tap(p: Vector2, touch := false) -> void:
	for down in [true, false]:
		var e: InputEvent
		if touch:
			e = InputEventScreenTouch.new()
			e.index = 0
		else:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.pressed = down
		root.push_input(e, true)
	await frame()


func click(key: String, touch := false) -> void:
	await frame()
	check(u.regions.has(key), "button " + key)
	if u.regions.has(key):
		var pos: Vector2 = u.regions[key].get_center()
		check(u.hit(pos) == key, "unobstructed " + key)
		await tap(pos, touch)


func advance(seconds: float) -> void:
	# Clock advances only through the real accumulator. Small steps also exercise the visual contract.
	var n := roundi(seconds * C.TICK_HZ)
	for i in n:
		if u.phase != Main.BATTLE:
			break
		u._process(C.STEP)
	await frame()


func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	if out == "":
		out = ProjectSettings.globalize_path("res://../build/verify-v11-ui")
	DirAccess.make_dir_recursive_absolute(out)
	for width in [1280, 1600]:
		var requested := OS.get_environment("ARMY_UI_WIDTH")
		if requested and width!=int(requested):
			continue
		screen = width
		slot = "ui_%d_%d" % [OS.get_process_id(), width]
		root.size = Vector2i(width, 720)
		await frame()
		var legacy_slot := slot
		slot += "_v114"
		await mount(true)
		await _normal_objective()
		await _enemy_camera()
		await _variants()
		u.free()
		cleanup(slot)
		slot = legacy_slot+"_forge"
		await workshop_previews()
		u.free()
		cleanup(slot)
		slot = legacy_slot+"_v10"
		await _v10()
		u.free()
		cleanup(slot)
		slot = legacy_slot+"_rogue"
		await roguelike()
		u.free()
		cleanup(slot)
		slot = legacy_slot
		await exercise()
		u.free()
		slot += "_chapter"
		await chapter()
		await timeout_loss()
		u.free()
		for test_slot in [slot,slot.trim_suffix("_chapter")]:
			cleanup(test_slot)
	# The dummy audio mixer drains in wall time even with --fixed-fps.
	var drain := Time.get_ticks_msec()+1400
	while Time.get_ticks_msec()<drain:
		OS.delay_msec(10)
		await process_frame
	print("ARMY_UI checks=", checks, " failures=", failures, " rendered=", renders)
	quit(int(failures > 0))


func cleanup(test_slot: String) -> void:
	for prefix in [Store.PREFIX,Main.Profile.PREFIX]:
		for suffix in ["", ".bak", ".bad", ".tmp"]:
			var path: String = prefix + test_slot + ".save" + suffix
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)


func _workshop_layout(caption: String,product: String,cost: String,conflicts: int) -> void:
	var title: Rect2 = u.labels.get(product,Rect2())
	var ability: Rect2 = u.labels.get(caption,Rect2())
	var price: Rect2 = u.labels.get(cost,Rect2())
	check(title.has_area() and ability.has_area() and price.has_area(),"draw product, "+caption+" and "+cost)
	check(u.panels.size()==2,"ability and immediate cost panels")
	if u.panels.size()!=2:
		return
	var pill: Rect2 = u.panels[0]
	var banner: Rect2 = u.panels[1]
	check(pill.encloses(ability) and title.end.y<pill.position.y and pill.position.y-title.end.y<25 and
		title.get_center().x==screen*.5 and ability.get_center().x==screen*.5,"centered ability below product")
	check(banner.encloses(price) and pill.end.y<banner.position.y,"immediate cost fits")
	if conflicts:
		var warning: Rect2 = u.labels.get("丢弃重复器官 × %d"%conflicts,Rect2())
		check(warning.has_area() and banner.encloses(warning) and price.end.y<warning.position.y,"separate conflict line")
	var areas := u.regions.duplicate()
	areas.merge({"name":title,"ability":pill,"cost":banner})
	var edge := maxf(22,screen*.5-718)+337
	var center := Rect2(edge,0,screen-2*edge,720)
	var seen := {}
	for key: String in areas:
		var r: Rect2 = areas[key]
		if key.get_slice("/",0) in ["name","ability","cost","swap","part","remove","variant","fuse","cancel"] or key in ["info/product","info/face"]:
			check(center.encloses(r),"between wood panels "+key)
		if key.begins_with("part/") or key.begins_with("remove/"):
			check(pill.end.y<r.position.y and r.end.y<banner.position.y,"organ between caption and cost")
		for other in seen:
			if r.intersects(seen[other]):
				check(false,"workshop overlap "+key+" / "+other)
		seen[key] = r


func _check_preview(expected := "") -> void:
	var w := u.workshop
	var p := Forge.preview_fusion(u.prep,w.base,w.mat)
	check(p.ok and u.regions.has_all(["info/product","info/face","cancel","fuse"]),"active fusion "+w.mat)
	if not p.ok:
		return
	if not expected:
		var id: String = u.prep.materials[w.mat].organ if w.mat in u.prep.materials else p.lost.native
		expected = "新增能力："+Main.PrepUI.EFFECT.get(id,Organs.DEFS[id].effect)
	check(w.preview_ability_text(p)==expected,"inherited ability "+expected)
	var material: String = p.lost.name if p.lost else Organs.DEFS[u.prep.materials[w.mat].organ].name
	var cost := "消耗 "+material+"，不花灵力"
	if p.empty_slot>=0:
		cost += "，%d号营将空"%(p.empty_slot+1)
	_workshop_layout(expected,p.after.name,cost,p.conflicts.size())
	for key in Main.PrepUI.STAT_NAMES:
		check(u.labels.has(Main.PrepUI.STAT_NAMES[key])==(p.before[key]!=p.after[key]),"delta only "+key)
	check(u.labels.has_all(["训练时间","每批增援","负荷"]),"ongoing production costs")
	if p.after.overload:
		check(u.labels.has(w.burden(p.after)),"overload before fusion")
	check(u.labels.has("召援费超过灵力上限")==p.after.over_mana_cap,"mana cap warning")


func _workshop_stock(count: int) -> Campaign:
	var c := Campaign.new(1217,"default","fog_valley","warden",true,"normal",10)
	var s: Dictionary = c.d.city
	if count==1:
		Forge.assign(s,1,"")
		s.cards.erase("p2")
	for i in range(2,count):
		var id := "c%d"%s.next_id
		s.cards[id] = Units.card(id,Units.PLAYABLE[i])
		s.next_id += 1
	for i in count:
		s.materials["m%d"%s.next_id] = {"organ":Organs.DEFS.keys()[i+1],"source":"fixture"}
		s.next_id += 1
	return c


func _workshop_pool(pool: int,count: int) -> void:
	await _show_run(_workshop_stock(count))
	await page("forge")
	var s := u.prep
	var untouched := u.run.snapshot()
	check(u.labels.has_all(["每批 2 人","6秒","增援","10 灵","负荷","1 / 1"]),"idle host summary")
	# A one-card unit tab contains the host itself. Carry a valid organ preview back to it.
	var from_organs := pool==1 or count==1
	var ids: Array = s.materials.keys() if from_organs else s.cards.keys()
	await click("pool/%d"%int(from_organs))
	await click("select/"+ids[mini(5,count-1)],true)
	if count==1 and pool==0:
		await click("pool/0")
	check(u.workshop.pool==pool and u.workshop.mat==ids[mini(5,count-1)],"selected material in pool %d size %d"%[pool,count])
	_check_preview()
	check(u.labels.has_all(["6 → 7.5秒","10 → 13 灵","1 → 2 / 1"]),"future batch cost, interval and load")
	if count==7:
		await click("more/6")
		_check_preview()
		await click("select/"+ids.back())
		check(u.workshop.offset==6 and u.workshop.mat==ids.back(),"selected seventh item on page two")
		_check_preview()
		await click("more/0")
		_check_preview()
		await click("more/6")
	if count>4:
		await click("hosts/1")
		_check_preview()
		await click("hosts/0")
	if renders:
		await shot("v11-forge-pool%d-%d"%[pool,count])
	if not from_organs:
		await click("swap")
		check(u.workshop.base==ids.back() and u.workshop.mat=="s1","swap host and donor")
		_check_preview()
		await click("swap")
		_check_preview()
	await click("cancel")
	check(u.run.snapshot()==untouched and not u.workshop.base and not u.workshop.mat and
		u.panels.is_empty() and "fuse" not in u.regions and u.regions.has_all(["fill/0","fill/1"]),"lossless cancel")
	await click("host/s1")
	if count==1 and pool==0:
		await click("pool/1")
	await click("select/"+ids.back())
	_check_preview()
	var before_id: int = s.next_id
	var mana: int = s.mana
	var plan := Forge.preview_fusion(s,"s1",ids.back())
	var again: Vector2 = u.regions.fuse.get_center()
	await click("fuse",true)
	await skip_reveal()
	check("info/product" in u.regions and u.workshop.burden(plan.after) in u.labels,"idle overload matches preview")
	check(s.mana==mana and s.next_id==before_id+1 and u.run.d.meta_log.created.size()==1 and
		s.barracks[0].card_id==plan.product.id and s.cards.get(plan.product.id)==plan.product and
		s.barracks[1].card_id==("" if count==1 else "p2") and
		ids.back() not in s.cards and ids.back() not in s.materials,"commit only previewed loss")
	var committed := u.run.snapshot()
	await tap(again,true)
	check("fuse" not in u.regions and u.run.snapshot()==committed,"second tap cannot repeat fusion")


func _workshop_effects() -> void:
	var c := _workshop_stock(2)
	var s: Dictionary = c.d.city
	s.cards.p2 = Units.card("p2","iron_guard")
	await _show_run(c)
	await page("forge")
	await click("pool/1")
	await click("host/p2")
	s.materials.m3.organ = "bone_marrow"
	await click("select/m3")
	_check_preview()
	check(u.labels.has_all(["6秒","10 灵","1 → 2 / 2"]),"within capacity, unchanged batch cost and interval")
	await click("host/s1")
	check("重复器官" in u.labels and "fuse" not in u.regions,"duplicate-only material clears preview")
	for id in Organs.DEFS:
		if id!="bone_marrow":
			s.materials.m3.organ = id
			u.refresh()
			await frame()
			_check_preview()
	await click("pool/0")
	s.cards.p2.grafts.web_silk = "fixture"
	await click("select/p2")
	_check_preview("新增 2 项：织网蛛丝、重铁甲片")
	for id in Organs.DEFS:
		if id!="iron_plate":
			s.cards.p2.grafts[id] = "fixture"
	s.mana_cap = s.mana
	u.refresh()
	await frame()
	_check_preview("新增 12 项：织网蛛丝、裂喉狼牙、暗夜蝠翼等")
	check("召援费超过灵力上限" in u.labels,"all organs over cap")
	if renders:
		await shot("v11-forge-all")
	var organs: Array = Forge.preview_fusion(s,"s1","p2").after.organs
	await click("info/product")
	for id in organs:
		await click("trait/"+id)
		check(Organs.DEFS[id].name in u.labels and u.labels.has_all(Main.PrepUI.effect_lines(id,true)),"detail "+id)
	await click("close")
	s.mana_cap = C.MANA_CAP
	var untouched := u.run.snapshot()
	await click("fuse")
	check(u.run.snapshot()==untouched and "discard" in u.regions,"duplicate needs explicit discard")
	await click("discard")
	await skip_reveal()
	check(s.barracks[1].card_id=="" and s.mana==C.START_MANA and u.run.d.meta_log.created.size()==1,"empty only donor camp once")


func _variant_flow(kind: String,organ: String,group: Dictionary) -> void:
	var c := _workshop_stock(2)
	var s: Dictionary = c.d.city
	s.cards.s1 = Units.card("s1",kind)
	s.materials.m3.organ = organ
	await _show_run(c)
	await page("forge")
	check(not u.regions.keys().any(func(key): return key.begins_with("variant/")),"no switch on a plain host")
	await click("pool/1")
	await click("select/m3")
	var p := Forge.preview_fusion(s,"s1","m3")
	var key := Main.Profile.creation_key(kind,p.after.organs)
	var button: String = "variant/"+group.organ
	var chosen: Dictionary = {group.organ:group.options[1].id}
	var original := c.snapshot()
	var r: Rect2 = u.regions.get(button,Rect2())
	check(r.size.y>=48 and not r.intersects(u.regions["info/face"]),"separate switch hit area")
	_check_preview()
	if u.actors_script == Main.Actors:
		check("外形  "+group.options[0].label in u.labels,"default appearance label")
		await shot("v114-"+organ+"-default")
	await click(button,true)
	if u.actors_script == Main.Actors:
		check("外形  "+group.options[1].label in u.labels,"chosen appearance label")
		await shot("v114-"+organ+"-alternate")
	check(u.workshop.draft_variants==chosen and u.visual_variants.is_empty() and c.snapshot()==original,
		"preview leaves campaign and inventory untouched")
	if u.actors_script==VariantFixture:
		check(VariantFixture.live==chosen,"draft reaches live preview")
		await click("info/product")
		check(VariantFixture.still==chosen,"draft reaches product detail")
		await click("close")
	u.interrupt()
	check(Store.load_run(slot).snapshot.visual_variants.is_empty(),"background save excludes draft")
	await click("cancel")
	check(not u.workshop.draft_variants and not u.visual_variants and c.snapshot()==original,"cancel restores default")
	await click("host/s1")
	await click("select/m3")
	await click(button)
	await click("fuse")
	check(u.creation_variants(kind,p.after.organs)==chosen and not u.workshop.draft_variants and
		Store.load_run(slot).snapshot.visual_variants=={key:chosen},"confirmed variant saved with fusion")
	var id: String = u.workshop.base
	var detach := Forge.preview_detach(s,id,organ)
	var card := City.resolve_card(s,s.cards[id])
	var before := c.snapshot()
	await click(button,true)
	var next: Dictionary = {group.organ:group.options[2%group.options.size()].id}
	check(u.creation_variants(kind,p.after.organs)==next and Store.load_run(slot).snapshot.visual_variants=={key:next},
		"existing host cycles and immediately saves")
	check(before==c.snapshot() and s.gold==original.city.gold and s.mana==original.city.mana and
		City.resolve_card(s,s.cards[id])==card and card==p.after and Forge.preview_detach(s,id,organ)==detach,
		"free switch preserves stats, load, costs and detach result")
	u.free()
	await mount(true)
	await click("continue")
	check(u.workshop.page=="forge" and u.visual_variants=={key:next} and not u.run.d.has("visual_variants"),
		"cold resume keeps appearance outside simulation")
	await page("city")
	await click("start")
	u._process(C.STEP)
	await click("pause")
	var digest := u.battle.state_hash()
	u.free()
	await mount(true)
	await click("continue")
	check(u.visual_variants=={key:next} and u.battle.paused and digest==u.battle.state_hash(),"paused battle restores unchanged")
	await click("resume")
	u.battle.d.camp_hp = 0
	u._process(C.STEP)
	check(u.phase==Campaign.REWARD and Store.load_run(slot).snapshot.visual_variants=={key:next},"reward save")
	check(u.run.finish_reward(true),"advance to second wave")
	_breach(u.run)
	u.transition()
	await frame()
	await click("node/n1a")
	await click("migrate")
	check(u.migration_left>0 and Store.load_run(slot).snapshot.visual_variants=={key:next},"migration save")
	u._depart({},true)
	check(not u.visual_variants and not Store.load_run(slot).snapshot.visual_variants,"new run resets appearance")


func _variants() -> void:
	var start := checks
	var expected := {"web_silk":["身后丝囊","挥手放丝"],"bat_wing":["身后蝠翼","双手连翼"],
		"keen_eye":["额骨鹰瞳","手心骨眼"]}
	var live := u.actors_script == Main.Actors
	check(live,"production appearance registry")
	for organ in expected:
		var groups := u.variant_options("skeleton",["bone_marrow",organ])
		check(groups.size()==1 and groups[0].organ==organ and
			groups[0].options.map(func(option): return option.label)==expected[organ],"registered choices "+organ)
		if groups:
			await _variant_flow("skeleton",organ,groups[0])
	var heart := _workshop_stock(2)
	heart.d.city.materials.m3.organ = "giant_heart"
	await _show_run(heart)
	await page("forge")
	var plain: Rect2 = u.regions["info/face"]
	await click("pool/1")
	await click("select/m3")
	check(not u.regions.keys().any(func(key): return key.begins_with("variant/"))
		and plain == u.regions["info/face"],"heart and plain host reserve no switch area")
	await shot("v114-giant-heart")
	u.actors_script = VariantFixture
	await _variant_flow("skeleton","web_silk",u.variant_options("skeleton",["bone_marrow","web_silk"])[0])
	u.actors_script = VariantFixture
	var c := _workshop_stock(2)
	c.d.city.cards.p2.grafts = {"bone_marrow":"fixture","bat_wing":"fixture"}
	await _show_run(c)
	await page("forge")
	await click("select/p2")
	for action in ["swap","host/p2","select/p2","page/city"]:
		await click("variant/web_silk")
		await click(action)
		check(not u.workshop.draft_variants and not u.visual_variants,"forget draft on "+action)
		if action=="swap":
			await click("swap")
		else:
			await page("forge")
			await click("host/s1")
			await click("select/p2")
	await click("variant/web_silk")
	await click("variant/bat_wing")
	await click("fuse")
	check(u.workshop.modal=="conflict" and not u.visual_variants,"conflict is not a commit")
	await click("discard")
	var key := Main.Profile.creation_key("skeleton",["web_silk","bat_wing"])
	check(u.visual_variants=={key:{"web_silk":"b","bat_wing":"b"}} and not u.workshop.draft_variants and
		Store.load_run(slot).snapshot.visual_variants==u.visual_variants,"discard confirms both choices")
	for legacy in [Campaign.new(1214),Campaign.new(1214,"default","fog_valley")]:
		u.free()
		check(Store.save(legacy.snapshot(),slot) and not Store.load_run(slot).snapshot.has("visual_variants"),"old save fixture")
		await mount(true)
		check(u.has_run and not u.visual_variants and u.run.d.rules_version==legacy.d.rules_version and
			u.run.d.run_id==legacy.d.run_id,"missing appearance map defaults to empty")
	print("V11.4 VARIANTS ",screen," checks=",checks-start," live registry=",live)


func workshop_previews() -> void:
	var start := checks
	await mount(true)
	for pool in [0,1]:
		for count in [1,4,5,6,7]:
			await _workshop_pool(pool,count)
	await _workshop_effects()
	print("V11.1 WORKSHOP ",screen," checks=",checks-start)


func exercise() -> void:
	await mount()
	check(u.phase == Main.HUB and not u.has_run and not u.regions.has("continue"),"fresh hub")
	await shot("v07-hub-fresh")
	check(u.regions["landmark/depart"].has_point(Vector2(screen*.51,357)) and
		not u.regions.depart.intersects(u.regions.monument),"stone book and gate hit areas")
	var chars := {}
	for folder in ["view","sim","data","tests","tools"]:
		var path: String = "res://army/"+folder
		for file in DirAccess.get_files_at(path):
			if file.ends_with(".gd"):
				for letter in FileAccess.get_file_as_string(path.path_join(file)):
					var code: int = letter.unicode_at(0)
					if code>=32 and code!=0x3000:
						chars[code] = true
	for code in chars:
		check(u.SANS.has_char(code) and u.SERIF.has_char(code),"both fonts U+%04X"%code)
	print("V11 runtime font coverage ",chars.size()," script characters")
	await click("hall",true)
	var switches := u.regions.keys().filter(func(key): return not key.begins_with("hall_tab/"))
	check(switches==["close"],"no inactive switches before unlocking")
	await click("hall_tab/starters")
	check(not u.regions.keys().any(func(key): return key.begins_with("starter/")),"no locked starter switches")
	await shot("v07-hall-default")
	await click("close")
	await click("creations")
	await shot("v07-empty")
	await click("atlas")
	await shot("v07-codex-atlas")
	await click("entry/0")
	await click("close")
	await click("atlas_tab/organs")
	await click("entry/0")
	await click("close")
	await click("close")
	await click("depart",true)
	await click("embark",true)
	check(u.phase == Main.PREP and u.width == screen and not u.in_hub, "direct prep from gate")
	check(not u.SANS.allow_system_fallback and not u.SERIF.allow_system_fallback,"local fonts")
	check(u.stage.visible and u.is_in_city() and u._camera()==u._limit(true),"prep city entry")
	await shot("v11-city")
	var untouched := u.run.snapshot()
	await click("journey")
	await shot("v11-migration-n0")
	await click("skip_migration")
	check(untouched==u.run.snapshot(),"first destination view is read-only")
	drag([Vector2(222,320),Vector2(422,320)])
	var rest := u._camera()
	u._process(1.2)
	check(rest>u._limit(true) and is_equal_approx(u._camera(),rest),"manual scouting stays put")
	await swipe(false)
	await shot("v11-scout")
	await swipe(true)
	await prep_site("workshop")
	await click("workshop")
	await click("host/s1")
	await click("select/p2")
	var preview := Forge.preview_fusion(u.prep,"s1","p2")
	check(preview.ok and preview.empty_slot==1 and "超载" in u.workshop.burden(preview.after),"loss and overload preview")
	await shot("v11-forge-preview")
	await click("swap")
	await shot("v11-forge-swap")
	check(u.workshop.base == "p2", "swapped")
	await click("cancel")
	check(u.prep.cards.size() == 2 and u.workshop.base == "", "cancel without loss")
	check(u.profile.d.creations.is_empty(),"preview cancellation not recorded")
	await click("fill/1")
	await click("fill_card/p2")
	await click("fill/0")
	await click("fill_card/s1")
	await click("fuse")
	check(u.reveal_left==0 and u.workshop.stitch_left>0 and u.workshop.stitch_recorded and
		u.workshop.stitch_organs==["web_silk"] and "remove/web_silk" in u.regions and
		"skip_reveal" not in u.regions and u.prep.cards.size()==1,"first discovery stays at the workbench")
	var created := u.run.snapshot()
	u._process(.34)
	await shot("v113-stitch")
	check(created==u.run.snapshot() and u.profile.d.creations["skeleton|web_silk"].created_count==1,
		"stitches never commit a second product")
	check(u.prep.barracks[1].card_id == "" and u.prep.barracks[0].card_id == "c3", "web skeleton in place")
	check(u.profile.d.creations.has("skeleton|web_silk"),"fusion recorded immediately")
	await click("remove/web_silk")
	await click("detach")
	check(u.prep.mana == 31 and u.prep.materials.size() == 1, "detach")
	await click("menu")
	await click("home")
	await click("creations")
	await click("creation/skeleton|web_silk")
	var before_remake := u.run.snapshot()
	await click("remake")
	check(u.workshop.base=="c3" and u.workshop.mat=="m4" and before_remake==u.run.snapshot(),"remake previews existing stock only")
	await shot("v11-remake")
	await click("fuse")
	check(u.reveal_left==0 and u.workshop.stitch_left>0 and not u.workshop.stitch_recorded and
		u.prep.materials.is_empty() and u.prep.cards.size()==1,"repeat graft with immediate feedback")
	u._process(.86)
	check(u.workshop.stitch_left==0 and not u._film(),"stitch settles without dismissal")
	# A donor with both a duplicate and an inheritable organ.
	u.prep.cards.p6 = Units.card("p6","spider")
	u.prep.cards.p6.grafts.giant_heart = "fixture"
	u.prep.next_id = 7
	u.prep.barracks[1].card_id = "p6"
	u.refresh()
	await click("select/p6")
	await shot("prep-forge")
	await click("info/product")
	check(not u.regions.has("fuse"),"modal isolation")
	await shot("prep-forge-detail")
	await click("close")
	await click("fuse")
	await click("close")
	check(u.prep.cards.has("p6"),"cancel discarding conflict")
	await click("fuse")
	await click("discard")
	check(u.reveal_left==0 and u.workshop.stitch_left>0 and u.workshop.stitch_organs==["giant_heart"],
		"discard lights only the inherited organ")
	check(u.prep.cards.c7.grafts.size()==2 and u.prep.barracks[1].card_id=="","explicit discard")
	await page("city")
	u.prep.gold = 120
	u.prep.gate_hp -= 14
	u.refresh()
	await prep_site("hall")
	await click("repair")
	check(u.prep.gate_hp==800 and u.prep.gold==119,"partial repair")
	for i in 3:
		await prep_site("plot/%d"%i)
		await click("build/barrack")
	await upgrade("upgrade/barrack_4")
	await upgrade("upgrade/barrack_4")
	check(not u.regions.has("upgrade/barrack_4"),"max level")
	await page("scout")
	await click("start")
	await shot("battle-five-camps")
	check(u.view.city.barracks.size()==5,"all free plots allow a camp")
	await click("pause")
	await click("restart")
	await click("cancel")
	check(u.battle.paused,"restart cancel")
	await click("restart")
	var seed_before: int = u.run.d.run_seed
	await click("new")
	await click("embark")
	check(u.run.d.run_seed != seed_before,"new seed")
	# 以下现金召援操作专测旧规则。
	u.run.start(u.run.d.run_seed,"default","fog_valley","warden",true,"normal",10)
	u.transition()
	await four_camps()
	await controls()
	await camera_replay()
	await city_controls()
	await rescue()
	await archer_journey()
	u.run.start(1214)
	u.transition()
	await campaign()
	await loss()
	await recovery()
	await protect_saves()


func archer_journey() -> void:
	u.run.start(1214)
	u.transition()
	var id: String = u.run.d.run_id
	await click("start")
	await advance(3)
	await click("pause")
	var hash_before := u.battle.state_hash()
	await click("home",true)
	check(u.phase == Main.HUB and u.unfinished and not u.stage.visible,"parked battle")
	await shot("v07-hub-continue")
	await click("restart")
	await click("cancel")
	await click("continue")
	check(u.battle.paused and u.hud.menu and u.battle.state_hash()==hash_before,"pause and return")
	await click("resume")
	await advance(120)
	await end_animation()
	var reward: Dictionary = u.run.d.reward.duplicate(true)
	await click("menu")
	await click("home")
	await click("continue")
	check(u.phase==Campaign.REWARD and u.run.d.reward==reward,"locked choices through hub")
	await click("pick/archer")
	await click("claim")
	check("archer" in u.profile.d.discoveries.units,"recruit unlocked in atlas")
	await click("next")
	await click("finish")
	await page("forge")
	await click("host/c3")
	await click("select/p2")
	await click("cancel")
	var key := "archer|web_silk"
	check(not u.profile.d.creations.has(key),"archer preview stays private")
	await click("host/c3")
	await click("select/p2")
	await click("fuse")
	await skip_reveal()
	check(u.profile.d.creations[key].first_wave==2 and not u.profile.has_starter_choice(),"fusion before clear")
	var saved := Store.load_run(slot)
	check(saved.snapshot.meta_log.profile_receipt.new_creations==[key],"receipt persisted")
	await page("city")
	await click("camp/1")
	await click("assign/c4")
	await page("forge")
	await click("menu")
	await click("home")
	u.free()
	await mount()
	await click("continue")
	check(u.run.d.run_id==id and u.workshop.page=="forge" and u.prep.barracks[1].card_id=="c4","cold prep resume")
	await page("scout")
	await click("start")
	await advance(120)
	check(u.phase==Campaign.REWARD and u.profile.has_starter_choice(),"deployed creation clears second wave")
	if u.phase!=Campaign.REWARD:
		return
	await end_animation()
	await click("next")
	await click("finish")
	await page("forge")
	await click("host/c4")
	await click("remove/web_silk")
	await click("detach")
	await page("city")
	for i in 2:
		await click("camp/%d"%i)
		await click("assign/")
	await page("scout")
	await click("start")
	await click("force_start")
	u.profile_slot = "unwritable-test"
	await advance(120)
	check(u.phase==Campaign.CAMPAIGN_LOSS and u.profile.d.runs[0].run_id==id,"loss after disassembly")
	await end_animation()
	await click("again")
	check(u.sync_pending and u.run.d.run_id==id and Store.load_run(slot).snapshot.phase==Campaign.CAMPAIGN_LOSS,
		"durable terminal snapshot protected if archive save fails")
	u.profile_slot = slot
	check(u.checkpoint() and not u.sync_pending and u.profile.d.stats.total_runs==1,"retry interrupted write once")
	u.message_time = 0
	u.refresh()
	var before := u.profile.d.duplicate(true)
	await shot("v07-recap-unlock")
	await click("findings")
	await shot("v07-findings")
	await click("close")
	await click("home")
	u.free()
	await mount()
	check(not u.unfinished and u.profile.d==before and before.creations[key].created_count==1,"persistent disassembled creation")
	for i in 2:
		await click("monument")
		await click("recap")
		await click("home")
		check(before==u.profile.d,"reopening the same recap changes nothing")
	await click("hall")
	await click("hall_tab/starters")
	check(not u.regions.has("starter/wolf_pack"),"wolf still locked")
	await click("starter/archer_vanguard",true)
	await shot("v07-hall-unlock")
	u.free()
	await mount(true)
	check(u.profile.d.selected_starter=="archer_vanguard","starter selection persisted")
	await click("depart")
	await click("embark")
	var fresh := Campaign.start_chapter("fog_valley",u.run.d.run_seed,"archer_vanguard","warden",null,"normal",C.FIELD_RULES)
	fresh.d.city.precise = u.profile.d.get("precise",true)
	check(u.run.d.run_seed != 1214 and u.run.d.run_id!=id and u.prep == fresh.d.city,
		"horizontal start without legacy assets")
	await click("menu")
	await click("home")
	await click("monument")
	await click("replay/0")
	check(u.confirm_reset and not u.regions.has("replay/0"),"record retry also protects current run")
	await click("cancel")
	await click("replay/0")
	await click("new")
	check(u.run.d.run_seed==1214 and u.run.d.run_id!=id and u.run.d.starter_id=="default" and
		u.prep==City.initial_state(),"replay original seed and starter")
	await click("start")
	await advance(120)
	check(u.run.d.reward==reward,"identical reward roll on replay")
	await end_animation()
	await click("menu")
	await click("home")
	await click("hall")
	await click("hall_tab/starters")
	await click("starter/default")
	await click("close")
	await click("continue")
	print("V07 JOURNEY ",screen," replay=1214 cleared=2 disassembled, cold archive, retry and starter OK")


func four_camps() -> void:
	u.prep.gold = 40
	for i in 2:
		check(City.confirm_build(u.prep,i,"barrack").ok,"extra slot")
		var id := "c%d"%u.prep.next_id
		u.prep.next_id += 1
		u.prep.cards[id] = Units.card(id,["bat","iron_guard"][i])
		u.prep.barracks[2+i].card_id = id
	await click("start")
	await advance(1)
	await shot("battle-four-camps")
	var previous := Rect2()
	for b in u.view.city.barracks:
		var r: Rect2 = u.regions["summon/"+b.card_id]
		check(r.position.x>0 and r.end.x<u.regions["lane/0"].position.x and not previous.intersects(r),"deck separation")
		previous = r
	# Current card pool cannot naturally exceed the cap. Exercise the UI on a detached view.
	u.view.city.barracks[3].card.over_mana_cap = true
	u.view.city.barracks[3].card.cost = 61
	u.queue_redraw()
	await frame()
	check(not u.regions.has("summon/c4"),"unaffordable above cap disabled")
	await shot("battle-over-cap")
	await click("pause")
	await click("restart")
	await click("new")
	await click("embark")


func controls() -> void:
	u.run.start(u.run.d.run_seed,"default","fog_valley","warden",true,"normal",10)
	u.transition()
	await click("start")
	check(u.phase == Main.BATTLE,"start")
	check("command/HOLD" not in u.regions,"collapsed commands")
	check(u.hud.lane == -1 and u.view.lanes[0].command == B.ATTACK, "no implicit order")
	await shot("v11-hud-collapsed")
	for key in u.regions:
		if u.regions[key].position.y>=Main.Hud.TRAY_Y:
			check(key.begins_with("lane/") or key.begins_with("summon/"),"avatars and standards only")
	await click("lane/0", true)
	for key in ["command/HOLD","command/RETREAT","command/ATTACK","flag"]:
		var r: Rect2 = u.regions[key]
		check(r.size.x>=48 and r.size.y>=48,"command target "+key)
	await click("lane/1", true)
	check(u.hud.lane == 1, "tray switches lane")
	await click("lane/1")
	check(u.hud.lane == -1, "badge collapses selection")
	await click("speed")
	await advance(0.5)
	check(u.view.tick == 20, "2x")
	await click("speed")
	await click("mute")
	check(u.sound.muted, "mute")
	await click("lane/0")
	await click("command/RETREAT")
	check(u.view.lanes[0].command == B.RETREAT and u.view.lanes[1].command == B.ATTACK, "independent lanes")
	await click("lane/0")
	await click("flag")
	await tap(point(1, 180))
	check(u.view.lanes[0].hold_x == C.NEAR_END, "reject other lane flag")
	await tap(point(0, 180), true)
	check(absf(u.view.lanes[0].hold_x - 180) < 0.1 and u.view.lanes[0].command == B.HOLD, "hold flag")
	await click("lane/0")
	await click("command/ATTACK")
	await advance(12)
	await click("lane/1")
	await shot("v11-hud-one-lane")
	await tap(blank_ground())
	check("command/HOLD" not in u.regions,"tap dismisses single lane")
	await inspect_gestures()
	check(not u.stage._overlay.show_world_bars, "no duplicate health bars")
	await click("help", true)
	var before_help := u.battle.state_hash()
	await advance(1)
	await tap(Vector2(screen / 2.0, 200), true)
	check(u.hud.legend and u.battle.paused and not u.regions.has("transfer") and
		before_help == u.battle.state_hash(), "modal blocks commands and clock")
	await shot("legend")
	await tap(Vector2(35, 250), true)
	check(not u.hud.legend and not u.battle.paused, "outside restores clock")
	await click("summon/s1")
	await click("help")
	await click("dismiss")
	check(u.hud.summon == "s1" and not u.battle.paused, "keep summons after reading")
	await tap(point(1, 870))
	check(u.view.reserved == 0 and u.hud.mode == "summon", "invalid target")
	await tap(blank_ground())
	check(u.hud.mode == "", "blank cancel")
	await click("summon/s1")
	await tap(point(0, 275))
	check(u.view.reserved == 10, "reserved")
	await click("pause")
	check(u.battle.paused and u.hud.menu, "pause")
	await click("observe")
	await click("help")
	u.back()
	await frame()
	check(not u.hud.legend and u.battle.paused and not u.hud.menu, "back preserves manual pause")
	await click("lane/0")
	check(not u.regions["resume"].intersects(u.regions["ratio/all"]), "paused transfer clear of resume")
	await tap(blank_ground())
	check(u.hud.lane<0,"blank closes orders")
	await click("lane/1")
	await click("command/HOLD")
	var tick: int = u.view.tick
	await advance(1)
	check(tick == u.view.tick and u.view.lanes[1].command == B.HOLD, "paused command")
	await click("summon/p2")
	await tap(point(1, 165))
	check(u.view.reserved == 20, "paused reservation")
	await click("help")
	u.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frame()
	check(u.hud.menu and not u.hud.legend, "background replaces legend")
	var digest := u.battle.state_hash()
	u.free()
	await mount()
	await shot("startup-resume")
	await click("continue")
	check(u.battle.paused and u.battle.state_hash() == digest and u.hud.menu, "restore frozen snapshot")
	await click("resume")
	await advance(2.1)
	check(u.view.reserved == 0 and u.view.summary.mana_spent == 20, "land once")
	await click("pause")
	await click("restart")
	await click("new")
	await click("embark")
	# This transfer regression needs a two-lane record, even after a fresh
	# departure defaults to the open field.
	check(u.run.d.rules_version==C.FIELD_RULES,"restart uses field")
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":C.TACTICS_RULES})
	await click("start")
	await click("lane/0")
	check(not u.regions.has("ratio/third"), "no troops disabled")
	await click("lane/0")
	for key in ["third","half","all"]:
		await advance(6.1)
		await click("lane/0")
		var p := u.battle.preview_transfer(0,key)
		await click("ratio/"+key)
		var moved := 0
		for unit in u.view.units:
			if unit.to_lane == 1 and unit.uid in p.uids:
				moved += 1
		check(moved > 0 and moved == p.count, "transfer "+key)
	await click("lane/1")
	u.back()
	check(u.hud.lane == -1 and not u.hud.menu, "back first clears command lane")
	u.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	u.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(u.hud.menu and u.battle.paused, "duplicate back keeps menu")
	await click("restart")
	await click("new")
	await click("embark")


func campaign() -> void:
	await page("city")
	await shot("prep-city")
	await prep_site("plot/0")
	await shot("prep-build")
	await click("build/mine")
	check(u.prep.gold == 8 and u.prep.income == 24,"income and cost")
	var additions := []
	for wave in range(1,6):
		check(u.run.d.wave_index==wave,"wave carry")
		if wave==2:
			await page("city")
			await prep_site("plot/1")
			await click("build/barrack")
			await page("city")
			await click("camp/2")
			await click("assign/"+additions.pop_front())
			await click("lane/2")
		if wave>=2:
			await page("forge")
			for id in additions:
				if u.workshop.base!=u.prep.barracks[2].card_id:
					await click("host/"+u.prep.barracks[2].card_id)
				if id in u.prep.materials:
					await click("pool/1")
				await click("select/"+id)
				await click("fuse")
				await skip_reveal()
			additions.clear()
			if wave in [3,4]:
				await page("city")
				await upgrade("upgrade/barrack_2" if wave==3 else "upgrade/hall")
		await page("scout")
		if wave==5:
			await shot("prep-scout")
			await click("enemy/boss_monarch/0")
			await click("close")
		await click("start")
		check(u.phase==Campaign.BATTLE and Store.load_run(slot).snapshot.phase==Campaign.BATTLE,"auto-save start")
		if wave==4:
			await advance(12)
			for step in 260:
				var preview := u.battle.preview_transfer(0,"all")
				if preview.blocked_count and preview.eligible_count:
					break
				u._process(C.STEP)
			await click("lane/0")
			var t := u.battle.preview_transfer(0,"all")
			check(t.blocked_count>0 and t.lane_total==t.eligible_count+t.blocked_count,"transfer accounting")
			await shot("battle-w4-siege")
			await click("lane/0")
		if wave==5:
			await advance(6)
			await shot("battle-w5-arrival")
			await advance(15.5)
			await shot("battle-w5-boss")
		await advance(140)
		if not check_wave(wave):
			return
		var history: Array = u.run.d.history
		if wave%2:
			await end_animation()
		else:
			u._process(1.9)
			await frame()
		check(history.size()==wave and u.stage.visible==(wave<5) and not u.run.commit_battle_result(),"exactly once")
		if wave==5:
			break
		var r: Dictionary = u.run.d.reward
		if wave==4:
			await shot("reward")
			await click("next")
			check(u.reward.modal=="skip" and r.remains.size()==2,"skip consequence")
			await click("close")
		await click("ledger")
		await click("close")
		var pick: String = r.choices[0]
		if wave==1:
			pick = "brute"
		else:
			var card := Units.resolve_card(u.prep.cards[u.prep.barracks[2].card_id])
			for k in r.choices:
				if Units.DEFS[k].native not in card.organs:
					pick = k
					break
		await click("pick/"+pick)
		additions.append("c%d"%u.prep.next_id)
		await click("claim")
		check(r.picked==pick and not u.regions.has("claim"),"single draft")
		var pending: Array = r.remains.duplicate()
		var initial_gold: int = u.prep.gold
		if wave==4:
			var first: String = pending[0].id
			var second: String = pending[1].id
			var before_focus := u.run.snapshot()
			check(u.reward.active_remain==first and "remain/"+first+"/abandon" in u.regions and
				"remain/"+second+"/abandon" not in u.regions and u.regions["focus_remain/"+second].size.y==74,
				"one expanded remain, one strip")
			await click("focus_remain/"+second,true)
			check(u.reward.active_remain==second and "remain/"+second+"/abandon" in u.regions and
				"remain/"+first+"/abandon" not in u.regions and before_focus==u.run.snapshot(),"focus without resolving")
			await shot("v113-remains-switched")
			pending.reverse()
		for item in pending:
			var action := "extract" if wave==1 else "abandon"
			if wave==1:
				additions.append("m%d"%u.prep.next_id)
			check(not u.regions.has("remain/"+item.id+"/store"),"no morgue")
			await click("remain/"+item.id+"/"+action)
			await click("accept")
			if wave==4:
				check(u.prep.gold==initial_gold+C.ABANDON*r.receipts.size() and
					u.reward.active_remain==("" if not r.remains else r.remains.front().id),
					"advance after resolution, one compensation per receipt")
		await click("next")
	await shot("recap-win")
	await click("home")
	await click("creations")
	await shot("v07-codex-creations")
	var key: String = u.profile.d.creations.keys().back()
	await click("creation/"+key)
	await shot("v07-creation-detail")
	await click("close")
	await click("atlas")
	await click("atlas_tab/enemies")
	await shot("v07-enemies")
	await click("entry/0")
	await shot("v07-enemy-detail")
	await click("close")
	await click("close")
	await click("monument")
	await shot("v07-monument")
	# Only extend the in-memory view, then restore it before any save.
	var records: int = u.profile.d.runs.size()
	for i in 3:
		u.profile.d.runs.append(u.profile.d.runs[1].duplicate(true))
	u.refresh()
	await click("sheet/1")
	check("replay/3" in u.regions and "sheet/2" not in u.regions,"record pagination")
	await click("sheet/0")
	u.profile.d.runs.resize(records)
	await click("recap")
	await shot("v06-recap-seeds")
	await click("rank/organ_amounts")
	await _recap_rows(5)
	await click("again")
	await click("embark")
	check(u.run.d.run_seed!=1214,"again randomizes")
	check(u.prep.gold==20 and u.prep.cards.size()==2 and u.run.d.history.is_empty(),"fresh campaign")


func check_wave(wave: int) -> bool:
	print("UI W",wave," ",u.phase," tick=",u.view.tick," result=",u.view.result)
	var ok: bool = u.phase==(Campaign.REWARD if wave<5 else Campaign.CAMPAIGN_WIN)
	check(ok and Store.load_run(slot).snapshot.phase==u.phase,"settled and saved")
	check(u.finale_left>0 if wave==5 else (not u._film() and "next" in u.regions),"ordinary reward is immediate")
	return ok


func loss() -> void:
	# Exercise the original per-lane warning and defeat/retry UI on its save version.
	u._depart({"chapter_id":"fog_valley","seed":1214,"starter_id":"default","lord_id":"warden","rules_version":C.TACTICS_RULES})
	await frame()
	await click("camp/0")
	await click("assign/")
	await click("camp/1")
	await click("assign/")
	await click("start")
	check(u.phase==Main.PREP and u.workshop.modal=="empty","empty force confirm")
	await shot("v06-empty-confirm")
	await click("regroup")
	check(u.workshop.modal=="camp" and "assign/s1" in u.regions,"regroup directly at empty camp")
	await click("close")
	await page("scout")
	await click("start")
	await click("force_start")
	await swipe(true)
	var critical := -1
	for i in 1800:
		if u.phase!=Main.BATTLE:
			break
		critical = u.view.lanes.find_custom(func(line): return line.danger.level==2)
		if critical>=0:
			break
		u._process(C.STEP*4)
	await frame()
	var warning := "danger/%d"%critical
	check(u.phase==Main.BATTLE and critical>=0 and warning in u.regions,"actual critical lane")
	await shot("v06-city-critical")
	await click(warning,true)
	await advance(.3)
	check(not u.is_in_city() and is_equal_approx(u._camera(),u._limit(false)),"critical defense returns to front")
	await advance(130)
	check(u.phase==Campaign.CAMPAIGN_LOSS and not u.recycle_time,"lost without recycling")
	u._process(.9)
	await shot("v11-final-loss")
	check((u as WorkshopProbe).labels.has_all(["城门失守","城门  0 / %d"%C.GATE_HP]),"gate collapse caption")
	check(u.prep.gate_hp==0 and Main.RewardUI._gate_fallen(u.run.d.history.back(),u.prep.gate_hp),
		"fallen gate uses the collapsing battlefield gatehouse")
	await end_animation()
	await shot("recap-loss")
	check("wave/0" in u.regions and "waves_ledger" not in u.regions,"loss shows breach rows")
	var previous: int = u.run.d.run_seed
	await click("retry")
	check(u.run.d.run_seed==previous and u.phase==Main.PREP,"retry same seed")


func touch_event(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = p
	e.pressed = down
	root.push_input(e,true)


func drag(path: Array) -> void:
	touch_event(path[0],true)
	for i in range(1,path.size()):
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = path[i]
		e.relative = path[i]-path[i-1]
		root.push_input(e,true)
	touch_event(path.back(),false)


func swipe(left: bool) -> void:
	var a := Vector2(42,151)
	var b := Vector2(screen-42,151)
	for i in (4 if left and u.prep.has("field") else 2):
		drag([b,a] if left else [a,b])
	# Free panning can pass the gate camera and stop at any field coordinate.
	var arrived := u._camera()>=u._limit(false) if not left and u.prep.has("field") else is_equal_approx(u._camera(),u._limit(left))
	check(u.is_in_city() == left and arrived,"swipe endpoint")
	await frame()


func city_point(key: String) -> Vector2:
	# Locate the public picking target in either stage, without assuming the art layout.
	for y in range(94,558,16):
		for x in range(12,screen-10,16):
			var item := u.pick_city_slot(Vector2(x,y))
			if not item:
				continue
			var name: String = "plot/%d"%item.plot if item.type == "plot" else item.id
			if key == name:
				return item.screen_rect.get_center()
	check(false,"visible city target "+key)
	return Vector2.ZERO


func inspect_city(key: String) -> void:
	var p := city_point(key)
	check(u.hit(p) == "ground","city unobstructed "+key)
	await tap(p,true)
	check(u.city.open() and (u.city.id == key or "plot/%d"%u.city.plot == key),"city selection "+key)
	for edge in ["front","danger/0","danger/1","resume"]:
		if edge in u.regions:
			check(not u.city.bounds.intersects(u.regions[edge]),"panel clears "+edge)


func camera_replay() -> void:
	u.run.start(1214)
	u.transition()
	var still := B.new(u.prep,u.run.d.wave)
	await click("start")
	var moving := u.battle
	check(still.state_hash()==moving.state_hash(),"same initial state")
	for tick in 2400:
		if u.phase != Main.BATTLE or still.d.result:
			break
		if tick%40 == 0:
			await swipe(tick%80 == 0)
		for n in (4 if u.is_in_city() else 1):
			u._process(C.STEP)
		still.step()
		check(still.state_hash()==moving.state_hash(),"camera invariant step %d"%tick)
	check(still.d.result.begins_with("VICTORY") and u.phase==Campaign.REWARD,"identical through settlement")
	print("UI REPLAY ",screen," matched ticks=",still.d.tick," result=",still.d.result)
	await end_animation()


func city_controls() -> void:
	u.run.start(1214)
	u.transition()
	u.prep.gold = 250
	u.prep.gate_hp -= 14
	await page("city")
	await upgrade("upgrade/barrack_0")
	await page("forge")
	await click("host/s1")
	await click("select/p2")
	var p := Forge.preview_fusion(u.prep,"s1","p2")
	check(u.workshop.interval_text(p)=="5.3 → 6.6s" and is_equal_approx(u.workshop._resolved(u.prep,"s1").interval_sec,5.3),"level two exact periods")
	await shot("v06-forge-cycle")
	await click("cancel")
	u.prep.cards.c3 = Units.card("c3","archer")
	u.prep.next_id = 4
	await page("scout")
	await click("start")
	await advance(3)
	var digest := u.battle.state_hash()
	for pos in [Vector2(500,16),Vector2(80,640),u.regions["lane/0"].get_center(),point(1,220)]:
		drag([pos,pos-Vector2(78,0),pos])
		check(u.hud.lane == -1 and digest==u.battle.state_hash(),"out and back no command")
	await click("lane/0")
	for key in ["flag","summon/s1"]:
		await click(key)
		var pos := point(0,180)
		drag([pos,pos-Vector2(39,0),pos])
		await tap(point(0,60),true)
		await swipe(true)
		await tap(city_point("hall"),true)
		check(not u.city.open() and u.hud.mode != "" and u.view.reserved==0 and u.battle.state_hash()==digest,"drag and wall reject "+key)
		await swipe(false)
		await click("cancel")
	await click("pause")
	await click("observe")
	await swipe(true)
	await advance(2)
	check(u.view.tick == 60 and digest==u.battle.state_hash(),"paused pan")
	var plot := city_point("plot/0")
	drag([plot,plot+Vector2(60,0),plot])
	check(not u.city.open() and digest==u.battle.state_hash(),"no accidental building")
	await inspect_city("plot/0")
	var build: Vector2 = u.regions["city/build/mine"].get_center()
	var camera := u._camera()
	drag([build,build+Vector2(92,0),build])
	check(camera==u._camera() and digest==u.battle.state_hash(),"card consumes drag, no cost")
	touch_event(build,true)
	u.interrupt()
	touch_event(build,false)
	await frame()
	check(not u.city.open() and u.battle.paused and u.battle.state_hash()==digest,"interrupt cancels unconfirmed")
	await click("observe")
	await click("resume")
	await click("speed")
	check(u.speed==2,"set return speed")
	await advance(4)
	check(u.view.tick==80,"resume already in city 0.25x")
	await inspect_city("hall")
	await click("city/repair")
	await click("city/upgrade")
	check(u.view.city.gate_hp==C.GATE_HP and u.view.city.buildings.hall.level==2,"hall and repair")
	u.back()
	await frame()
	await inspect_city("workshop")
	check(not u.regions.has("city/upgrade") and not u.regions.has("fuse"),"forge locked")
	await click("city/close")
	for i in 3:
		var kind: String = ["mine","altar","morgue"][i]
		await inspect_city("plot/%d"%i)
		await click("city/build/"+kind)
		await click("city/upgrade")
		check(u.view.city.buildings[u.view.city.plots[i]].level==2,"upgrade "+kind)
		await click("city/close")
	await inspect_city("barrack_0")
	await click("city/pick/c3")
	await click("city/assign")
	check(u.view.city.barracks[0].pending_card_id=="c3","queue")
	await shot("v06-city-barrack-queue")
	await click("city/cancel")
	check(u.view.city.barracks[0].pending_card_id=="" and "c3" in u.view.idle_cards,"cancel production")
	await click("city/upgrade")
	check(not u.regions.has("city/upgrade") and u.view.city.barracks[0].next_tick==106,"max grade, live cycle preserved")
	await click("front")
	await advance(0.3)
	check(not u.is_in_city() and not u.city.open(),"back to front")
	await click("city_view")
	await advance(0.3)
	check(u.is_in_city(),"city anchor")
	await inspect_city("barrack_1")
	await click("city/pick/c3")
	await advance(320)
	check(u.phase==Campaign.REWARD and not u.city.open() and u.prep.barracks[1].card_id=="p2","wave end discards preview")
	u._process(0.3)
	check(u.is_in_city() and u.stage.visible,"wave end preserves location")
	await end_animation()


func rescue() -> void:
	u.run.start(1214)
	u.transition()
	for wave in [1,2]:
		await click("start")
		await advance(130)
		await end_animation()
		if wave==1:
			await click("pick/archer")
			await click("claim")
		await click("next")
		await click("finish")
	await click("start")
	await click("lane/1")
	await click("command/HOLD")
	await click("speed")
	await advance(15.05)
	var gold: int = u.view.city.gold
	var archer: String = u.view.idle_cards[0]
	check(u.view.tick==602 and u.view.city.cards[archer].kind=="archer","rescue setup")
	await shot("v06-frontline-edge")
	await swipe(true)
	check(u.speed==2 and B.effective_speed(u.speed,u.is_in_city(),false)==0.25,"slow while keeping 2x")
	await inspect_city("plot/1")
	await shot("v06-third-camp-preview")
	await click("city/build/barrack",true)
	check(u.view.city.gold==gold-20 and u.city.id=="barrack_2" and u.view.city.barracks.size()==3,"pay once, new camp selected")
	await click("city/lane")
	await click("city/pick/"+archer)
	await click("city/assign",true)
	var slot3: Dictionary = u.view.city.barracks[2]
	check(slot3.lane==1 and slot3.card_id==archer and slot3.next_tick==722,"assign lower, full first cycle")
	var restored := Campaign.new()
	check(restored.restore(Store.load_run(slot).snapshot) and restored.battle.state_hash()==u.battle.state_hash(),"saved immediately after assigning")
	await advance(19.6)
	check(u.view.tick==700 and u.view.lanes[1].danger.level==1 and u.view.lanes[1].danger.enemy_count==5,"lower alert")
	check(u.view.city.barracks[2].remaining_ticks==22 and not u.city.bounds.intersects(u.regions["danger/1"]),"alert above inspector")
	await shot("v06-city-barrack-assign")
	await click("city/close")
	await shot("v06-city-slow")
	await inspect_city("plot/0")
	await shot("v06-city-build-plot")
	await click("city/close")
	await inspect_city("barrack_2")
	await click("danger/1",true)
	await advance(0.3)
	check(not u.city.open() and not u.is_in_city() and u.speed==2,"alert returns to 2x")
	var tick: int = u.view.tick
	await advance(0.15)
	check(u.view.tick==tick+6,"front runs at 2x")
	await advance(0.35)
	for id in ["s1","p2",archer]:
		var batches: Array = u.battle.d.batches.filter(func(row): return row.card_id==id and row.source=="auto")
		check(not batches.is_empty() and batches.back().tick==(722 if id==archer else 720),"departure "+id)
		if id==archer and batches:
			check(batches.size()==1 and batches[0].lane==1 and batches[0].count==2 and batches[0].x==C.GATE_X,"two archers leave lower gate")
	await shot("v06-lower-gate")
	await advance(90)
	check(u.phase==Campaign.REWARD and u.prep.plots[1]=="barrack_2" and u.prep.gold==gold-20+u.prep.income and
		u.prep.barracks[2].card_id==archer and u.prep.barracks[2].lane==1,"third camp and cash inherited")
	print("UI RESCUE ",screen," tick=",u.view.tick," gold=",gold," - 20 + ",u.prep.income," = ",u.prep.gold)
	await end_animation()


func recovery() -> void:
	var run := Campaign.new()
	check(City.confirm_build(run.d.city,0,"morgue").ok and run.start_battle(),"morgue fixture")
	while not run.battle.d.result:
		run.battle.step()
	check(Store.save(run.snapshot(),slot),"uncommitted snapshot")
	u.free()
	await mount()
	check(u.phase==Main.HUB and u.run.d.phase==Campaign.REWARD and u.run.d.history.size()==1,"auto commit")
	await click("continue")
	var reward: Dictionary = u.run.d.reward.duplicate(true)
	var initial: int = u.prep.gold
	var snapshot := u.run.snapshot()
	await click("next")
	await click("finish")
	check(u.prep.gold==initial+C.ABANDON*reward.remains.size() and u.run.d.wave_index==2,"skip compensation")
	check(Store.save(snapshot,slot),"reward fixture")
	u.free()
	await mount()
	await click("continue")
	check(u.run.d.reward==reward,"locked draft restored")
	var id: String = u.run.d.reward.remains[0].id
	await click("remain/"+id+"/store")
	await click("accept")
	await click("next")
	await click("finish")
	await page("city")
	await prep_site("plot_0")
	await shot("prep-morgue")
	await click("remain/"+id+"/revive")
	await click("accept")
	check(not u.prep.morgue and u.prep.cards.size()==3,"stored revival")


func _map_step(id: String, step: int) -> void:
	var before := u.run.snapshot()
	var options := u.run.available_next_nodes()
	check(u.phase == Campaign.MAP and u.unfinished and not u.stage.visible and u.recycle_time == 0,"quiet junction")
	check(Store.load_run(slot).snapshot.phase == Campaign.MAP and not u.sync_pending,"saved before choice")
	check(not u.profile.d.runs and not u.regions.has("migrate"),"no early settlement or default move")
	for key in u.run.d.chapter_map.nodes:
		check(("node/"+key in u.regions) == (key in options),"only accessible "+key)
	for option in options:
		await click("node/"+option,true)
		check(u.route.preview.node.id == option and u.run.snapshot()==before,"pure preview "+option)
		check(u.route.waves[option].size()==2,"both objectives")
		check(u.route.waves[option]==u.route.preview.waves and not u.route.preview.waves[0].has("template_name"),"legacy wave preview")
	if step == 1:
		await click("node/n1a")
		check(u.route.preview.migration.repair==24 and u.prep.gate_hp==720,"real repair preview")
		await shot("v08-branch-map")
		await click("menu")
		await click("close")
		await click("home")
		check(u.unfinished and not u.profile.d.runs,"map at home")
		await click("restart")
		await click("new")
		await click("close")
		check(u.run.snapshot()==before and u.in_hub,"browsing does not overwrite")
		u.free()
		await mount()
		await click("continue",true)
		# The saved envelope also carries the two presentation preferences.
		before.muted = u.sound.muted
		before.prep_page = "city"
		check(u.phase==Campaign.MAP and u.run.available_next_nodes()==options and u.run.snapshot()==before,
			"cold map route, assets and receipt")
	await click("node/"+id,true)
	if step == 2:
		await shot("v08-branch-trail")
	var gate: int = u.route.preview.migration.gate_after
	if step==3:
		u.profile_slot = "unwritable-test"
	await click("migrate",true)
	if step==3:
		check(u.sync_pending and "save_again" in u.regions and "migrate" not in u.regions,"retry only the interrupted write")
		var moved := u.run.snapshot()
		u.profile_slot = slot
		await click("save_again")
		check(not u.sync_pending and moved==u.run.snapshot(),"write retry never moves or repairs twice")
	var arrived := u.run.snapshot()
	var saved: Dictionary = Store.load_run(slot).snapshot
	check(u.migration_left > 0 and u.regions.size()==1 and "skip_migration" in u.regions and not u.sync_pending,"isolated travel")
	check(saved.phase==Main.PREP and saved.current_node==id and saved.city.gate_hp==gate,"save before animation")
	var city: Dictionary = before.city.duplicate(true)
	city.phase = "prep"
	city.gate_hp = gate
	check(city==u.prep and saved.city==city and saved.history==before.history,"whole city, rewards and gate")
	if step==1:
		u._process(0.60)
		await shot("v08-migration")
		await _skip_at(Vector2(screen*.5,644))
		check(u.prep.gate_hp==gate and u.run.d.last_migration==arrived.last_migration,"no second repair on skip")
	elif step==2:
		u.free()
		await mount()
		await click("continue")
	else:
		u._process(1.1)
		await frame()
	check(u.run.snapshot()==arrived and u.phase==Main.PREP and u.run.d.stage_wave==1 and
		u.workshop.page=="city" and u.is_in_city() and not u.migration_left and "start" in u.regions,"skip, cold arrival or timeout")


func chapter() -> void:
	await mount()
	await click("depart",true)
	check(u.phase == Main.WORLD and not u.has_run,"world before seed")
	await shot("v08-world-map")
	for id in Campaign.Chapters.WORLD_CHAPTERS:
		if id == "fog_valley":
			continue
		await click("chapter/"+id,true)
		check(not u.has_run and not u.regions.has("embark") and u.world.selected==id,"teaser only "+id)
	await shot("v08-world-locked")
	await click("chapter/fog_valley")
	u.profile.d.unlocked_chapters.clear()
	u.refresh()
	await frame()
	check("embark" not in u.regions,"chapter also requires profile unlock")
	u.profile.d.unlocked_chapters.append("fog_valley")
	u.refresh()
	await click("embark",true)
	check(u.run.d.chapter_id=="fog_valley" and u.run.d.mode==Campaign.CHAPTER and
		u.run.d.starter_id==u.profile.d.selected_starter and u.run.d.stage_wave==1,"embark")
	# Fixed mirror and card rolls, live combat and only player actions from here.
	check(u.run.restore(preload("res://army/tests/v08_fixture.gd").chapter(1214)), "V0.8 fixed chapter fixture")
	u.transition()
	var branch := ["n1b","n2b","n3"] if screen==1280 else ["n1a","n2a","n3"]
	await page("city")
	await prep_site("plot/0")
	await click("build/mine")
	await page("scout")
	for i in range(1,9):
		var wave: Dictionary = u.run.d.wave
		check(wave.wave_index==i and wave.stage_wave==(i-1)%2+1,"chapter wave "+str(i))
		if i in [6,8]:
			await shot("v08-scout-"+str(i))
		await click("start",true)
		if i in [3,5,6,8]:
			await advance(15)
			var tag: String = {"spider_nest":"spider","wolf_gorge":"wolf","bone_crypt":"crypt",
				"monarch_tomb":"tomb","iron_fortress":"fortress"}[wave.theme]
			await shot("v08-theme-"+tag+("-2" if i==6 else ""))
			if i==3:
				await click("pause")
				await click("resume")
		await advance(130)
		print("V08 UI ",screen," ",wave.stage_wave_key," ",u.phase," gate=",u.prep.gate_hp," gold=",u.prep.gold)
		check(u.phase==(Campaign.CAMPAIGN_WIN if i==8 else Campaign.REWARD),"chapter result "+str(i))
		if u.phase==Campaign.CAMPAIGN_LOSS:
			return
		await end_animation()
		if i==8:
			break
		var rw: Dictionary = u.run.d.reward
		var card := "c%d"%u.prep.next_id
		await click("pick/"+("archer" if i==1 else rw.choices[0]))
		await click("claim")
		if i==1:
			await click("remain/"+rw.remains[0].id+"/extract")
			await click("accept")
		await click("next")
		if u.reward.modal=="skip":
			await click("finish")
		if i%2==0:
			var step := floori(i/2.0)
			await _map_step(branch[step-1],step)
		await page("city")
		if i==1:
			await upgrade("upgrade/barrack_0")
			await page("forge")
			await click("host/s1")
			await click("select/"+card)
			await click("fuse")
			await skip_reveal()
			await page("city")
			await click("lane/0")
		elif i<=3:
			await prep_site("plot/%d"%(i-1))
			await click("build/barrack")
			await page("city")
			await click("camp/%d"%i)
			await click("assign/"+card)
			if i==2:
				await click("lane/0")
				await click("lane/2")
		else:
			await upgrade("upgrade/barrack_%d"%((i-3)%4))
		await page("scout")
	var report: Dictionary = u.run.d.report
	var expected := ["n0"]+branch
	check(report.stages_cleared=="4/4" and report.route==expected and report.waves.size()==8,"whole route")
	check(u.profile.d.runs.size()==1 and u.profile.d.runs[0].route==expected,"single chapter record")
	await shot("v08-recap-route")
	check("wave/0" in u.regions and "waves_ledger" not in u.regions,"damaged win keeps wave table")
	await _recap_rows(8)
	await click("home")
	await click("monument")
	await shot("v08-monument-route")
	await click("recap")
	var old: String = u.run.d.run_id
	await click("retry")
	check(u.run.d.chapter_id=="fog_valley" and u.run.d.run_id!=old and u.run.d.run_seed==1214,"chapter retry")
	await click("menu")
	await click("home")
	await click("monument")
	await click("replay/0")
	await click("new")
	check(u.run.d.chapter_id=="fog_valley" and u.run.d.run_seed==1214 and
		u.run.d.visited_nodes==["n0"] and u.profile.d.runs.size()==1,"chapter replay from monument")
	# Seven drafts and multiple revivals can exceed the old two-row picker.
	for i in 15:
		var key := "extra%d"%i
		u.prep.cards[key] = Units.card(key,"wolf")
	await click("camp/1")
	await click("picker/14")
	check("assign/extra14" in u.regions and not u.regions.has("assign/s1"),"late expedition picker")
	await click("picker/0")
	await click("close")


func _show_run(c: Campaign) -> void:
	u.run = c
	u.has_run = true
	u.in_hub = false
	u.transition()
	await frame()
	check(not u.sync_pending,"fixture checkpoint")


# Keep all production rules for rolls, payouts, migration, usage and saves.
# Shorten the two opening battles by triggering their breach result.
func _breach(c: Campaign) -> void:
	check(c.start_battle(),"fixture deploy")
	c.battle.d.camp_hp = 0
	c.battle.step()
	check(c.commit_battle_result() and c.finish_reward(true),"fixture reward")


func _fork(event: String) -> Campaign:
	var c := Campaign.new(1214,"default","fog_valley")
	if event != "fog_lantern":
		Forge.set_main_lane(c.d.city,1,0)
	_breach(c)
	_breach(c)
	var s: Dictionary = c.d.city
	s.gold = 0
	match event:
		"gatekeeper_bet": s.gold = 40
		"mine_iou":
			s.gold = 9
			c.d.roguelike.seen_events.append("gatekeeper_bet")
		"blind_bonesmith":
			for organ in ["web_silk","keen_eye","bat_wing","wolf_fang","iron_plate","bone_marrow","giant_heart"]:
				s.materials["m%d"%s.next_id] = {"organ":organ,"source":"fixture"}
				s.next_id += 1
	return c


func _event_run(event: String) -> Campaign:
	var c := _fork(event)
	check(c.choose_node("n1a").ok and c.extra_choice().get("event_id")==event,"locked "+event)
	return c


func _v09_archive() -> void:
	await mount()
	for kind in ["necromancer","wraith","enemy_mage","enemy_wraith"]:
		check(kind in Main.Actors.ROWS and kind in Main.Actors.BOUNDS,"atlas "+kind)
	for id in Main.RogueUI.Relics.DEFS:
		check(id in Main.Actors.RELICS,"relic icon "+id)
	for id in Main.RogueUI.Lords.DEFS:
		check(id in Main.Actors.LORDS,"lord crest "+id)
	for id in Main.RogueUI.Organs.DEFS:
		check(id in Main.Actors.PARTS,"organ icon "+id)
	await click("hall")
	check(not u.regions.has("lord/stitcher") and not u.regions.has("lord/harbinger"),"locked lords")
	await shot("v09-hall-locked")
	u.profile.d.unlocked_lords.append_array(["stitcher","harbinger"])
	u.profile.d.unlocked_starters.append_array(["wolf_pack","archer_vanguard"])
	u.refresh()
	await click("lord/harbinger",true)
	u.profile_slot = "unwritable-test"
	await click("lord/stitcher")
	check(u.profile.d.selected_lord=="harbinger","failed lord save rolls back")
	u.message_time = 0
	u.profile_slot = slot
	await click("lord/stitcher")
	check(u.profile.d.selected_lord=="stitcher" and "lord/warden" in u.regions,"select any unlocked lord")
	await shot("v09-hall-lords")
	await click("hall_tab/starters")
	await click("starter/wolf_pack",true)
	await shot("v09-hall-starters")
	u.free()
	await mount()
	check(u.profile.d.selected_lord=="stitcher" and u.profile.d.selected_starter=="wolf_pack","cold independent loadouts")
	await click("depart")
	await shot("v09-world-lord")
	await click("embark")
	check(u.run.d.lord_id=="stitcher" and u.prep.gold==16 and u.run.d.starter_id=="wolf_pack","world uses both choices")
	check(u.run.d.wave.has("template_name"),"chapter tactics")
	await click("menu")
	await click("home")
	var found: Dictionary = u.profile.d.discoveries
	found.units = Units.PLAYABLE.duplicate()
	found.organs = preload("res://army/data/organs.gd").DEFS.keys()
	for kind in Units.ENEMIES:
		found.enemies[kind] = {"seen":2,"kills":1}
	await click("creations")
	await click("atlas")
	var total := 0
	for key in ["units","organs","enemies"]:
		await click("atlas_tab/"+key)
		var entries: Array = u.profile.codex_summary()[key]
		check(entries.size()==(9 if key=="units" else 13) and u.hub.sheet==0,"atlas tab "+key)
		await shot("v09-atlas-"+key)
		for i in entries.size():
			if i==(9 if key=="enemies" else 10):
				await click("sheet/1",true)
				check(not u.regions.has("entry/%d"%(i-1)),"no stale hit regions")
				await shot("v10-atlas-"+key+"-p2")
				if key=="enemies":
					check("entry/12" in u.regions and "entry/9" in u.regions,"four stage bosses together")
					await shot("v10-atlas-35")
			await click("entry/%d"%i,true)
			check(u.hub.detail.name==entries[i].name and u.regions.has("close"),"atlas detail "+entries[i].name)
			if key=="enemies" and entries[i].kind in Units.STAGE_BOSSES:
				var pool: Array = Units.REMAINS[entries[i].kind]
				check(u.hub.detail.revive_kind==pool[0] and u.hub.detail.pool==pool[1],"full boss pool")
				await shot("v10-atlas-"+entries[i].kind)
			await click("close")
			total += 1
	check(total==35,"all entries reached")
	await click("atlas_tab/relics")
	await shot("v11-guide-relics")
	for i in 6:
		await click("entry/%d"%i)
		check(u.hub.detail.id==Main.RogueUI.Relics.DEFS.keys()[i],"relic guide")
		await click("close")
	await click("close")
	await click("continue")


func _v09_relics() -> void:
	var c := Campaign.new(1214,"default","fog_valley")
	check(City.confirm_build(c.d.city,0,"mine").ok,"mine for deed")
	_breach(c)
	var options: Array = c.extra_choice().options
	check(options.size()==3,"three offers")
	await _show_run(c)
	await shot("v09-relic-pick")
	check(not u.regions.has("start") and u.regions.has("rogue/pick/"),"choice isolation")
	u.back()
	await frame()
	check(u.regions.has("rogue/show") and u.regions.has("start"),"minimize")
	await page("city")
	await prep_site("plot/1")
	await click("close")
	await page("forge")
	await click("pool/1")
	await page("scout")
	await click("menu")
	await click("home")
	u.free()
	await mount()
	await click("continue")
	check(u.run.extra_choice().options==options and not u.run.extra_choice().resolved,"choice stable after browsing and cold load")
	await click("rogue/show")
	var before := u.run.snapshot()
	await click("rogue/pick/"+options[0],true)
	var saved: Dictionary = Store.load_run(slot).snapshot
	check(saved.roguelike.relics==[options[0]] and saved.roguelike.choice.resolved and not u.rogue.pending(u),"claim checkpoint")
	await click("rogue/info/"+options[0])
	check(u.rogue.detail==options[0] and not u.regions.has("start"),"inspect worn relic")
	await click("rogue/close")
	for n in [1,2,3]:
		check(u.run.restore(before),"restore pending")
		u.run.d.roguelike.choice.options = options.slice(0,n)
		u.transition()
		await frame()
		check(u.regions.size()==n+2,"exactly %d cards"%n)
		if n==3:
			await click("rogue/close")
			await click("start")
			check(u.phase==Main.BATTLE and Store.load_run(slot).snapshot.roguelike.choice.result.skipped,"deploy implicitly declines")
		else:
			await click("rogue/pick/")
			check(Store.load_run(slot).snapshot.roguelike.choice.result.relic_id=="" and u.prep.gold==before.city.gold,"skip checkpoint")


func _v09_events() -> void:
	var c := _fork("fog_lantern")
	c.d.city.gate_hp = 720
	await _show_run(c)
	await click("node/n1b")
	check(u.route.preview.waves==c.preview_node("n1b").waves and u.route.preview.migration.repair==32,"warden migration")
	await shot("v09-map-warden")
	await click("migrate")
	await click("skip_migration")
	await shot("v09-event-lantern")
	await click("rogue/event/upper",true)
	check(c.preview_opening().lineup[0].speed==1.5 and c.preview_opening().lineup[1].speed==0.75,"lit and dark opening")
	await click("lane/1")
	check(c.preview_opening().lineup[1].speed==1.5,"live lineup after lantern")
	await shot("v09-opening-lantern")
	c = _event_run("blind_bonesmith")
	await _show_run(c)
	check(not c.extra_choice().has("hidden") and not u.regions.has("rogue/part/m9") and not u.regions.has("rogue/event/trade"),"no hidden or elite targets")
	await click("rogue/page/5")
	await click("rogue/part/m8")
	await click("rogue/page/0")
	await click("rogue/close")
	await page("forge")
	await click("host/s1")
	await click("pool/1")
	await click("select/m3")
	await click("rogue/show")
	await click("rogue/part/m3")
	await shot("v09-event-bonesmith")
	var mana: int = u.prep.mana
	var trade := c.preview_event("trade","m3")
	await click("rogue/event/trade",true)
	var saved: Dictionary = Store.load_run(slot).snapshot
	check(saved.city.mana==mana-2 and not saved.city.materials.has("m3") and u.workshop.mat=="" and
		saved.roguelike.choice.result.organ in trade.candidates,"traded existing preview once")
	c = _event_run("mine_iou")
	await _show_run(c)
	var loan := c.preview_event("borrow")
	check(loan.ok and loan.fixed_after==8 and loan.projects.size()>1,"legal project quotes")
	await shot("v09-event-iou")
	await click("rogue/event/borrow")
	check(Store.load_run(slot).snapshot.city.gold==loan.gold_after and u.prep.gold==15,"borrow once")
	await click("start")
	u.battle.d.camp_hp = 0
	await advance(0.05)
	await end_animation()
	check(c.d.history.back().roguelike.mine_iou==-8,"income settled")
	await shot("v09-reward-iou")
	c = _event_run("mine_iou")
	await _show_run(c)
	await click("rogue/close")
	await page("city")
	await prep_site("plot/0")
	await click("build/morgue")
	await click("close")
	await click("rogue/show")
	check(not u.regions.has("rogue/event/borrow") and u.regions.has("rogue/event/skip"),"revalidate loan after building")
	await click("rogue/event/skip")
	c = _event_run("gatekeeper_bet")
	await _show_run(c)
	await shot("v09-event-bet")
	await click("rogue/event/bet")
	check(Store.load_run(slot).snapshot.city.gold==36,"stake on disk")
	for id in ["fog_lantern","gatekeeper_bet","mine_iou","blind_bonesmith"]:
		c = _event_run(id)
		await _show_run(c)
		var initial: int = u.prep.gold
		await click("rogue/event/skip",true)
		check(Store.load_run(slot).snapshot.roguelike.choice.result.option_id=="skip" and u.prep.gold==initial,"declined "+id)

func _v09_prices() -> void:
	var c := Campaign.new(1214,"default","fog_valley","stitcher",true,"normal",10)
	_breach(c)
	_breach(c)
	check(c.choose_node("n1a").ok and c.resolve_event("skip").ok,"skip before price fixture")
	var s: Dictionary = c.d.city
	s.gold = 80
	s.mana = 40
	check(City.confirm_build(s,0,"mine").ok and City.confirm_build(s,1,"morgue").ok,"price buildings")
	s.morgue.append({"id":"r1_2","wave_index":1,"stored_wave":1,"uid":2,"kind":"wolf",
		"revive_kind":"wolf","pool":["wolf_fang","leech_fang"],"roll":0})
	s.cards.s1.grafts.web_silk = "fixture"
	c.d.roguelike.relics = ["blank_deed","stitch_needle","vigil_candle","empty_coffin_drum"]
	Forge.assign(s,1,"")
	await _show_run(c)
	check(u.workshop._resolved(s,"s1").cost==12 and c.preview_opening().advance_ticks==40,"stitcher and drum")
	check(Main.RogueUI.discounts(u).size()==3,"only live discounts")
	await shot("v09-prep-discounts")
	await page("city")
	await prep_site("plot_1")
	await shot("v09-city-discounts")
	await click("remain/r1_2/revive")
	await shot("v09-candle-revive")
	await click("accept")
	check(s.mana==25 and not s.morgue,"revive cost")
	await upgrade("upgrade/plot_0")
	check(s.gold==46 and Main.RogueUI.used(c.d.roguelike,"blank_deed",false),"14 gold upgrade")
	await page("forge")
	await click("host/s1")
	await click("remove/web_silk")
	await shot("v09-needle-detach")
	await click("detach")
	check(s.mana==24 and Store.load_run(slot).snapshot.roguelike.prep_used.size()==3 and Main.RogueUI.discounts(u).is_empty(),"three discounts consumed")
	await page("scout")
	check(c.preview_opening().reason!="","drum status after detaching")
	await shot("v09-prep-spent")


func _v09_battle() -> void:
	var c := Campaign.new(1214,"default","fog_valley","harbinger",true,"normal",10)
	# Earn a fresh lord without changing the two deployed cards.
	u.profile.select_lord("warden")
	u.profile.d.unlocked_lords.erase("stitcher")
	for kind in ["necromancer","wraith"]:
		c.d.city.cards[kind] = Units.card(kind,kind)
		c.d.city.materials.part = {"organ":"web_silk","source":"fixture"}
		check(c.confirm_fusion(kind,"part").ok,"unique creation "+kind)
	c.d.roguelike.relics = ["soul_bell","lantern_path","stitch_needle","blank_deed"]
	await _show_run(c)
	await click("start")
	await advance(2)
	var b := u.battle
	check(u.stage._battle == b,"stage bound to live battle")
	for unit in b.d.units:
		if not unit.enemy and unit.lane==0:
			unit.x = 500.0
			unit.y = C.LANE_Y[0]
			unit.speed = 35.0
		elif not unit.enemy:
			unit.x = 650.0
	b._update_lines()
	u.refresh()
	await click("rogue/info/soul_bell")
	check(not b.paused and "渡魂铃" in u.message and "pause" in u.regions,"passive battle detail")
	u.message_time = 0
	await click("lane/0")
	check("渡魂铃 · 4.0s" in u.hud.transfer_text(b.preview_transfer(0,"all")),"bell eta")
	await shot("v09-battle-relics")
	await click("ratio/all")
	check(Main.RogueUI.used(u.view.roguelike,"soul_bell",true),"first order darkens bell")
	await click("summon/s1")
	u.pointer = point(1,620)
	u.refresh()
	check("异路灯 · 3.0s" in u.hud.lantern_hint(u),"lamp channel")
	await shot("v09-battle-lantern")
	await tap(point(1,620),true)
	check(Main.RogueUI.used(u.view.roguelike,"lantern_path",true) and b.d.reserved==10,"lamp spent once")
	await click("pause")
	u.free()
	await mount()
	await click("continue")
	check(u.battle.paused and u.view.roguelike.battle_used.size()==2,"cold paused charges")
	await click("resume")
	# Exercise both portrait fallbacks and the detached stage adapter without changing simulation IDs.
	b = u.battle
	b._batch(Units.stats("enemy_mage"),0,704,"enemy",1)
	b._batch(Units.stats("enemy_wraith"),1,679,"enemy",1)
	u.refresh()
	await shot("v09-battle-spent")
	check(b.d.units.back().kind=="enemy_wraith","no simulation alias")
	b.d.city.gate_hp = 0
	await advance(0.1)
	check(u.phase==Campaign.CAMPAIGN_LOSS and u.profile.d.runs[0].lord_id=="harbinger","lord persisted in record")
	check("stitcher" in u.profile.d.runs[0].new_lords and "stitcher" in u.run.d.meta_log.profile_receipt.new_lords,
		"new lord in both receipts")
	await end_animation()
	await shot("v09-lord-report")
	await click("findings")
	await shot("v09-lord-findings")
	await click("close")
	await click("retry")
	check(u.run.d.lord_id=="harbinger" and u.prep.mana_cap==75 and u.run.d.run_seed==1214,"retry keeps lord")
	await click("menu")
	await click("home")
	await click("monument")
	await shot("v09-lord-monument")
	await click("replay/0")
	await click("new")
	check(u.run.d.lord_id=="harbinger","monument replay ignores current selection")
	await click("menu")
	await click("home")
	u.profile.d.runs[0].erase("lord_id")
	await click("monument")
	await click("replay/0")
	await click("new")
	check(u.run.d.lord_id=="warden" and Main.RogueUI.lord({"lord_id":"warden_classic"})=="warden","legacy lord fallback")


func roguelike() -> void:
	await _v09_archive()
	await _v09_relics()
	await _v09_events()
	await _v09_prices()
	await _v09_battle()
	print("V09 UI ",screen," choices, discounts, lords, 35 entries and passive HUD complete")


# Reproduce the upper-only opening from the V0.11.3 review, including real dispatch delays.
func _normal_objective() -> void:
	var c := Campaign.new(84203205,"default","fog_valley")
	check(c.confirm_fusion("s1","p2").ok and c.start_battle(),"upper lane web skeleton")
	await _show_run(c)
	var b := c.battle
	var before := {}
	while b.pending_count()>0 and not b.d.result:
		if b.pending_count()==1:
			before = b.ui_state()
		b.step()
	check(before.tick+1==b.d.tick and before.summary.pending==1 and
		Main.Hud.objective_label(before)=="敌营    %d / %d"%[before.camp_hp,before.wave.camp_hp],"before last dispatch")
	u.refresh()
	await frame()
	var alive: int = u.view.units.filter(func(unit): return unit.enemy).size()
	var label := Main.Hud.objective_label(u.view)
	check(u.view.window_open and u.view.summary.pending==0 and alive>0 and
		label=="清场 · 剩余 %d 敌"%alive and label in u.labels,"last batch changes goal")
	var meter := Main.Hud._objective_state(u.view)
	check(meter.value==alive and meter.cap==u.view.summary.plan_total,"enemy count drives meter")
	while b.d.camp_hp>0 and not b.d.result:
		b.step()
	u.refresh()
	await frame()
	alive = u.view.units.filter(func(unit): return unit.enemy).size()
	label = Main.Hud.objective_label(u.view)
	check(not b.d.result and u.view.camp_hp==0 and u.view.window_open and alive>0 and
		label=="清场 · 剩余 %d 敌"%alive and label in u.labels,"broken camp still needs cleanup")
	await shot("v114-cleanup")
	# Finish the losing replay with controlled casualties, preserving the actual victory check.
	var enemies: Array = b.d.units.filter(func(unit): return unit.enemy)
	var last: Dictionary = enemies.pop_back()
	var damage := {}
	for unit in enemies:
		damage[unit.uid] = unit.hp
	b._casualties(damage)
	check(Main.Hud.objective_label(b.ui_state())=="清场 · 剩余 1 敌","one enemy left")
	b._casualties({last.uid:last.hp})
	b.step()
	check(b.d.result==B.VICTORY_DEFEND and Main.Hud.objective_label(b.ui_state())=="清场 · 剩余 0 敌","final kill")

	var v := {"wave":{"wave_type":"timed_siege","time_limit_ticks":100,"camp_hp":800},"units":[],
		"tick":50,"summary":{"pending":0},"window_open":true,"camp_hp":210}
	check(Main.Hud.objective_label(v)=="破垒  2.5s    210 / 800","siege still shows timed camp")
	v.wave.wave_type = "timed_hold"
	check(Main.Hud.objective_label(v)=="坚守   3 秒","hold rounds up")
	v.wave = {"wave_type":"boss_hunt","boss_lane":1,"plan":[{"kind":"boss_monarch","due_tick":100}]}
	check(Main.Hud.objective_label(v)=="无冕骨王  3s · 下路","boss arrival")
	v.units = [{"kind":"boss_monarch","is_boss":true,"hp":410,"initial_max_hp":1850,"enraged":true,"slam_tick":60}]
	check(Main.Hud.objective_label(v)=="无冕骨王 · 狂怒 · 重击   410 / 1850","boss health and warnings")


func _enemy_camera() -> void:
	var choice := _event_run("fog_lantern")
	_breach(choice)
	var before := choice.snapshot()
	for action in ["rogue/keep","rogue/enemy/"+choice.extra_choice().options[1].option_id]:
		check(choice.restore(before),"reset pending enemy choice")
		await _show_run(choice)
		u.stage.set_camera_x(u._limit(true)+125)
		var camera := u._camera()
		check(u.phase==Main.PREP and choice.d.wave_index==4 and u.is_in_city(),"wave four courtyard")
		for key in ["rogue/close","rogue/show",action]:
			await click(key,true)
			u._process(.3)
			await frame()
			check(u.is_in_city() and u.workshop.page=="city" and u._camera()==camera and
				u.pan_elapsed==Main.PAN_SECONDS,"stay in city "+key)
			if key=="rogue/show" or key.begins_with("rogue/enemy/"):
				await shot("v114-choice-open" if key=="rogue/show" else "v114-choice-done")
		await page("scout")
		check(not u.is_in_city() and u._camera()!=camera,"manual scout after choice")
	check(choice.restore(before),"reset for manual scouting")
	await _show_run(choice)
	await click("rogue/close")
	await swipe(false)
	u.stage.set_camera_x(u._limit(false)-130)
	var scout := u._camera()
	await click("rogue/show")
	await click("rogue/keep")
	u._process(.3)
	await frame()
	check(not u.is_in_city() and u.workshop.page=="scout" and u._camera()==scout,"preserve current scouting position")


# Isolate choice receipts from the two complete V0.10 campaigns.
func _v10_choices() -> void:
	for id in ["lost_quiver","lost_fang","lost_silk"]:
		var c := _fork(id)
		check(c.choose_node("n1b").ok,"arrival gift")
		c.d.roguelike.choice = Campaign.Rogue._event_offer(c.d,id)
		c.d.roguelike.seen_events = [id]
		await _show_run(c)
		var offer := c.extra_choice()
		check(offer.event_id==id and offer.has("organ") and "rogue/event/take" in u.regions,"legacy "+id)
		if id=="lost_quiver":
			await shot("v10-event-legacy")
		await click("rogue/event/skip" if id=="lost_silk" else "rogue/event/take",true)
		var saved := Campaign.new()
		check(saved.restore(Store.load_run(slot).snapshot) and saved.extra_choice().resolved,"gift receipt saved")
		if id=="lost_silk":
			check(saved.d.city.materials.is_empty(),"leave gift")
		else:
			check(saved.d.city.materials.values()[0].organ==offer.organ and "入库" in u.message,"gift in stock")
	var choice := _event_run("fog_lantern")
	_breach(choice)
	var before := choice.snapshot()
	for action in ["rogue/keep","start"]:
		check(choice.restore(before),"fresh choice fixture")
		await _show_run(choice)
		if action=="start":
			await click("rogue/close")
		await click(action,true)
		var result: Dictionary = choice.d.roguelike.choice.result
		check(result.option_id=="standard" and result.skipped==(action=="start"),"keep or implicitly skip")
		check(choice.d.wave==choice.d.roguelike.choice.options[0].wave,"unmodified standard plan")
		if action=="start":
			check(u.phase==Main.BATTLE and u.view.wave.enemy_option=="standard","default deployment")


func _compare_shells() -> void:
	var real: Dictionary = u.run.d.city
	var deck := Main.MapUI.deck_for("migrate_wolf",screen>1440,screen)
	var starter := City.initial_state()
	var full := starter.duplicate(true)
	full.gold = 1000
	full.blueprints.append("furnace")
	for plot in 3:
		check(City.confirm_build(full,plot,["barrack","mine","furnace"][plot]).ok,"build shell fixture")
	var low := Main.MapUI.shell_slots(full,deck,screen,.5)
	for id in ["plot_1","plot_2"]:
		for grade in 2:
			check(City.confirm_upgrade(full,id).ok,"upgrade travelling structure")
	var bare := Main.MapUI.shell_slots(starter,deck,screen,.5)
	var built := Main.MapUI.shell_slots(full,deck,screen,.5)
	check(bare.size()==4 and built.size()==7 and built.filter(func(item): return item.kind=="barrack").size()==3,
		"empty plots remain empty on the same route")
	check(Main.MapUI.manifest(starter)!=Main.MapUI.manifest(full),"different cities have different manifests")
	for i in built.size():
		var item: Dictionary = built[i]
		if i>0:
			check(item.rect.end.y>=built[i-1].rect.end.y,"shell depth order")
		if item.kind in ["mine","furnace"]:
			check(item.level==3 and item.rect.size.y>low[i].rect.size.y and
				is_equal_approx(item.rect.end.y,low[i].rect.end.y),"growth on the same plot "+item.kind)
		check(item.rect.position.y>50 and item.rect.end.y<550,"building on shell, outside HUD")
	check(built!=Main.MapUI.shell_slots(full,deck,screen,.125),"step moves the occupied deck")
	for scene in Main.MapUI.ArmyTheme.CARAVAN_DECK:
		var wide := screen>1440
		var source := Main.MapUI.ArmyTheme.caravan_deck(scene,wide)
		var texture := Main.MapUI.ArmyTheme.scene_texture(scene,wide).get_size()
		for w in [screen,1500 if wide else 1400]:
			var size := Vector2(w,720)
			var zoom := maxf(size.x/texture.x,size.y/texture.y)
			var origin := (size-texture*zoom)*.5
			var projected := Main.MapUI.deck_for(scene,wide,w)
			for key in ["center","lantern"]:
				var pixel: Vector2 = projected[key]*size
				check(pixel.is_equal_approx(origin+source[key]*texture*zoom),"cover "+scene+" "+key)
			var span: Vector2 = projected.span*size
			check(span.is_equal_approx(source.span*texture*zoom),"covered span "+scene)
			for item in Main.MapUI.shell_slots(full,projected,w,.125):
				var foot := Vector2(item.rect.get_center().x,item.rect.end.y)
				var delta: Vector2 = (foot-projected.center*size)/span
				check(absf(delta.x)<=.4 and absf(delta.y)<1.5,"terrace "+scene+" "+item.id)
	for city in [starter,full]:
		u.run.d.city = city
		u.refresh()
		await shot("v113-shell-starter" if city==starter else "v113-shell-full")
	u.run.d.city = real
	u.refresh()
	await frame()


func _v10_branch(id: String) -> void:
	var original := u.run.snapshot()
	for option in u.run.available_next_nodes():
		await click("node/"+option,true)
		var p: Dictionary = u.route.preview
		check(p.waves.size()==(2 if option=="n3" else 3) and p.waves.back().boss_kind==p.node.stage_boss,
			"variable branch and boss "+option)
		if option.begins_with("n2"):
			var target := "75秒内破营" if option=="n2a" else "守住城门55秒"
			check(u.route._goal(p.waves[1])==target and p.node.stage_trophy_gold==10,target)
		elif option.begins_with("n1"):
			check(p.node.blueprint_reward=="furnace" and p.node.stage_trophy_gold==8,"blueprint preview")
		var last_y := 570.0
		for i in p.waves.size():
			var key := "%d   %s"%[i+1,u.route._goal(p.waves[i])]
			var bounds: Rect2 = (u as WorkshopProbe).labels.get(key,Rect2())
			check(bounds.has_area() and bounds.position.y>last_y and bounds.end.y<708 and
				bounds.end.x<screen*.5-194,"route goal clears adjacent waves and portraits "+key)
			last_y = bounds.end.y
		check(original==u.run.snapshot(),"map preview unchanged")
	await click("node/"+id)
	if id!="n3":
		await shot({"n1a":"v10-branch-3wave","n1b":"v10-branch-nest",
			"n2a":"v10-branch-siege","n2b":"v10-branch-hold"}[id])
	await click("migrate",true)
	var manifest := Main.MapUI.manifest(u.prep)
	check(manifest.size()==original.city.buildings.size(),"each travelling building")
	for entry in manifest:
		var b: Dictionary = original.city.buildings[entry.id]
		check(entry.kind==b.kind and entry.level==b.level,"same grade "+entry.id)
	u._process(.48)
	await shot("v11-migration-"+id)
	var arrived := u.run.snapshot()
	if id=="n1a":
		await _compare_shells()
	if id=="n3":
		check(Main.ArmyTheme.DESTINATIONS[id]=="king","arrival faces the tomb")
	await click("skip_migration")
	check(arrived==u.run.snapshot() and Main.MapUI.manifest(Store.load_run(slot).snapshot.city)==manifest,
		"travel retains the saved city and commits once")
	check(u.run.d.current_node==id and u.phase==Main.PREP,"arrived "+id)


func _v10_offer(blood: bool) -> void:
	var offer := u.run.extra_choice()
	match offer.kind:
		"relic": await click("rogue/pick/"+offer.options[0])
		"event":
			if offer.has("organ"):
				await shot("v10-event-"+offer.event_id)
				await click("rogue/event/take")
			else:
				await click("rogue/event/skip")
		"enemy_choice":
			check(not offer.has("event_id") and "start" not in u.regions,"enemy modal isolation")
			await shot("v10-enemy-nest" if blood else "v10-enemy-choice")
			await click("rogue/close")
			await page("city")
			check(u.run.extra_choice()==offer,"browse with unchanged dossiers")
			await click("rogue/show",true)
			var selected: Dictionary = offer.options[0 if blood else 1]
			await click("rogue/enemy/"+selected.option_id,true)
			u._process(.3)
			await frame()
			var saved := Campaign.new()
			check(saved.restore(Store.load_run(slot).snapshot) and saved.d.wave==selected.wave,"locked plan persisted")
			check(u.run.d.wave==selected.wave and u.is_in_city() and u.workshop.page=="city" and "rogue/show" not in u.regions,
				"stay in the courtyard after pick")
			await page("scout")
			for row in selected.wave.plan:
				check("enemy/%s/%d"%[row.kind,row.lane] in u.regions,"scout roster "+row.kind)
			await shot("v10-scout-standard" if blood else "v10-scout-elite")


# Spend a copy of the earned blueprint to test consecutive upgrades and all
# three prices in both inspectors without changing the live chapter's economy.
func _v10_furnace() -> void:
	var live := u.run
	for combat in [false,true]:
		var c := Campaign.new()
		check(c.restore(live.snapshot()),"fork furnace fixture")
		c.d.city.gold = 66
		if "blank_deed" not in c.d.roguelike.relics:
			c.d.roguelike.relics.append("blank_deed")
		c.d.roguelike.previous_vacant = true
		await _show_run(c)
		if u.rogue.expanded:
			await click("rogue/close")
		if combat:
			await click("start")
			await swipe(true)
			await inspect_city("plot/2")
			await advance(1)
			check(u.view.tick==5 and u.is_in_city(),"quarter speed inspector")
		else:
			await page("city")
			await prep_site("plot/2")
		var tag := "v10-battle-furnace" if combat else "v10-city-furnace"
		var prefix := "city/" if combat else ""
		await shot(tag)
		for kind in Main.PrepUI.CityUI.OPTIONS:
			check(prefix+"build/"+kind in u.regions,"offered "+kind)
		await click(prefix+"build/furnace",true)
		for level in range(1,4):
			var s: Dictionary = u.view.city if combat else u.prep
			check(s.furnace_mana==level and s.furnace_cap==[12,20,28][level-1] and s.gold==[48,26,0][level-1],
				"paid full price Lv%d"%level)
			var upgrade := "city/upgrade" if combat else "upgrade/plot_2"
			check((upgrade in u.regions)==(level<3),"max furnace level")
			await shot(tag+"-lv%d"%level)
			if level<3:
				await click(upgrade,true)
		check("blank_deed" not in c.d.roguelike.prep_used,"special leaves deed unused")
		var saved := Campaign.new()
		check(saved.restore(Store.load_run(slot).snapshot) and saved.d.city.furnace_cap==28,"Lv3 checkpoint")
	await _show_run(live)


func _v10_prepare(n: int,card_id: String) -> void:
	var s: Dictionary = u.prep
	if n<=2:
		if n==2:
			check(City.confirm_build(s,1,"barrack").ok,"fourth camp")
		check(Forge.assign(s,n+1,card_id) and Forge.set_main_lane(s,n+1,2-n),"balanced lanes")
	elif n<=5:
		for kind in ["archer","skeleton","wolf","spider","bat"]:
			var i: int = s.barracks.find_custom(func(b): return s.cards[b.card_id].kind==kind and \
				s.cards[b.card_id].grafts.is_empty() and s.cards[card_id].kind!=kind)
			if i>=0:
				check(u.run.confirm_fusion(s.barracks[i].card_id,card_id).ok,"chapter graft")
				break
	if n in [5,6,7]:
		await page("city")
		if n==5:
			await prep_site("plot/2")
			await click("build/furnace")
		else:
			await upgrade("upgrade/plot_2")
		check(s.furnace_mana==n-4,"chapter furnace level")
		await page("scout")
	elif n>2:
		City.confirm_upgrade(s,"barrack_%d"%((n-3)%4))
	u.refresh()
	await frame()


func _v10_prize(n: int,blood: bool) -> String:
	var h: Dictionary = u.run.d.history.back()
	var reward: Dictionary = u.run.d.reward
	if n==4 and not blood:
		check(h.bounty_gold==6 and reward.remains.size()>0,"elite bounty")
		await shot("v10-reward-elite")
	if n in [5,8]:
		check(h.stage_trophy_gold==(8 if n==5 else 10) and h.blueprint_unlocked==("furnace" if n==5 else ""),
			"stage prize")
		if not blood:
			await shot("v10-reward-blueprint" if n==5 else "v10-reward-trophy")
	var pick: String = reward.choices[0]
	for kind in ["archer","skeleton","wolf","bat","spider"]:
		if kind in reward.choices:
			pick = kind
			break
	await click("pick/"+pick)
	await click("claim")
	var id: String = u.prep.cards.keys().back()
	if reward.remains:
		var remains: Dictionary = reward.remains[0]
		if u.run.preview_remains(remains.id,"extract").ok:
			await click("remain/"+remains.id+"/extract")
			if n==5 and not blood:
				check(remains.pool.size()==3,"boss three-part preview")
				await shot("v10-boss-extract")
			await click("accept")
	await click("next")
	if u.reward.modal=="skip":
		await click("finish")
	return id


# Fast-forward between observations through Battle.step. The boss entrance,
# hold timer and enrage are sampled with the real UI accumulator.
func _v10_fight(n: int,blood: bool) -> void:
	var wave: Dictionary = u.run.d.wave
	await page("scout")
	var suffix := "-trial" if n==10 and blood else ""
	if wave.boss_name:
		var enemy: String = "enemy/%s/%d"%[wave.boss_kind,wave.boss_lane]
		check(enemy in u.regions,"boss in correct lane")
		await shot("v10-scout-"+wave.boss_kind+suffix)
		await click(enemy,true)
		await click("close")
	elif wave.wave_type=="timed_hold":
		await shot("v10-scout-hold")
	await click("start",true)
	var b := u.battle
	if n==1:
		await swipe(true)
		await inspect_city("plot/0")
		check("city/build/furnace" not in u.regions,"no blueprint in combat")
		await shot("v10-battle-locked-trial" if blood else "v10-battle-locked")
		await click("city/build/barrack")
		await swipe(false)
	if wave.wave_type=="timed_hold":
		check(u.hud.hold_seconds(u.view)==55,"55 seconds")
		await shot("v10-battle-hold")
		await click("pause")
		await advance(1)
		check(u.view.tick==0,"paused hold")
		await click("resume")
		await swipe(true)
		await advance(4)
		check(u.hud.hold_seconds(u.view)==54 and u.view.tick==20,"slow hold")
		await swipe(false)
		await click("speed")
		await advance(1)
		check(u.hud.hold_seconds(u.view)==52,"2x hold")
		await click("speed")
		await shot("v10-battle-hold-ticking")
	var rage_tick := -1
	for tick in range(b.d.tick,4000):
		if b.d.result:
			break
		if n in [8,10] and tick>=80 and tick%60==20:
			var s: Dictionary = b.d.city
			var i: int = s.barracks.find_custom(func(c): return s.cards[c.card_id].kind=="archer")
			b.issue_summon(s.barracks[i if i>=0 else 1].card_id,wave.boss_lane,C.NEAR_END)
		if wave.boss_name and tick==220:
			u.refresh()
			await shot("v10-arrival-"+wave.boss_kind+suffix)
		if (wave.boss_name and tick in [240,300]) or (n==10 and tick>300):
			u._process(C.STEP)
		else:
			b.step()
		if wave.boss_name and tick==300:
			var boss: Dictionary = u.view.units.filter(func(unit): return unit.is_boss)[0]
			var hp := ceili(Units.stats(boss.kind).hp*(1.2 if blood else 1.0))
			check(boss.kind==wave.boss_kind and boss.initial_max_hp==hp,"honest boss HP")
			check(boss.kind in Main.Actors.ROWS and u.stage._battle==b and b.d.wave.boss_name==wave.boss_name,"stage binds real boss battle")
			var hash_before := b.state_hash()
			await shot("v10-battle-"+boss.kind+suffix)
			check(hash_before==b.state_hash(),"draw never changes combat")
		if rage_tick>=0 and b.d.tick==rage_tick+45:
			check(u.hud.enrage_left==0 and not b.paused,"enrage faded while fighting")
		if u.hud.enrage_left>0 and rage_tick<0:
			rage_tick = b.d.tick
			check(is_equal_approx(u.hud.enrage_left,2.2) and not b.paused and "pause" in u.regions,
				"nonmodal enrage")
			await shot("v10-battle-boss-enrage" if blood else "v10-battle-enrage-normal")
	check(b.d.result.begins_with("VICTORY") and (rage_tick>=0)==(n==10),"wave won and unique enrage "+wave.stage_wave_key)
	if u.phase==Main.BATTLE:
		u.refresh()
		check(u.run.commit_battle_result(),"settle fast-forward")
		u.transition()
	if n==10:
		check(u.finale_left>0 and u.recycle_time==0,"only departure at victory")
	elif n in [5,8]:
		check(u.recycle_time>0 and u.first_boss==wave.boss_kind,"reliable first defeat of each stage boss")
	else:
		check(not u._film(),"ordinary victories bypass the recycle film")
	if u.recycle_time>0 or u.finale_left>0:
		if n==10:
			await shot("v11-final-victory")
			var caption := "雾谷既平，孤城再迁" if blood else "无冕骨王伏诛，雾谷既平，孤城再迁"
			check(u.phase==Campaign.CAMPAIGN_WIN and u.finale_left>0 and u.recycle_time==0 and
				u.first_boss==("" if blood else "boss_monarch") and caption in (u as WorkshopProbe).labels,
				"monarch first win and departure share a single film")
			var wide := screen>1440
			var available := Main.ArmyTheme.scene_texture("victory_departure",wide)!=null
			check(Main.MapUI.departure_scene(wide)==("victory_departure" if available else "migrate_king"),
				"dedicated departure painting when available")
		elif n==5 and not blood:
			check(u.first_boss==wave.boss_kind,"first boss highlight")
			await shot("v11-first-boss")
		await end_animation()
	if n<10:
		check(u.stage.visible and u.bound_battle==b,"draft retains resolved battlefield")
		if n==1:
			await shot("v11-draft")
	print("V10 UI ",screen," ",wave.difficulty," ",wave.stage_wave_key," ",b.d.result," tick=",b.d.tick)


func _v10_route(blood: bool) -> void:
	var diff := "blood_moon" if blood else "normal"
	var path := ["n0","n1b","n2b","n3"] if blood else ["n0","n1a","n2a","n3"]
	await click("depart")
	if not blood:
		await shot("v10-world-locked")
		await click("difficulty/blood_moon")
		await shot("v10-world-locked-hint")
		check(u.message=="通关雾谷后解锁" and u.profile.d.selected_difficulty=="normal","locked trial")
	else:
		u.profile_slot = "unwritable-test"
		await click("difficulty/blood_moon")
		check(u.profile.d.selected_difficulty=="normal","failed choice write rolls back")
		u.profile_slot = slot
		await click("difficulty/blood_moon",true)
		var profile := Main.Profile.new()
		check(profile.load_profile(slot).ok and profile.d.selected_difficulty==diff and profile.chapter_clears("fog_valley")==1,
			"trial persisted with victory seal")
		await shot("v10-world-bloodmoon")
		await click("difficulty/normal")
		check(u.profile.d.selected_difficulty=="normal","return to normal")
		await click("difficulty/blood_moon")
	await click("embark")
	check(u.run.d.difficulty==diff and u.run.d.chapter_map.total_waves==10,"new campaign difficulty")
	var fixed := 1214 if blood else 1184898622
	check(u.run.start(fixed,u.run.d.starter_id,"fog_valley",u.run.d.lord_id,null,diff,10),"fix seed")
	u.transition()
	await page("city")
	await prep_site("plot/0")
	check("build/furnace" not in u.regions,"blueprint locked on restart")
	await shot("v10-city-locked-trial" if blood else "v10-city-locked")
	await click("close")
	await page("scout")
	for n in range(1,11):
		check(u.run.d.wave_index==n and not u.sync_pending,"numbered wave")
		await _v10_fight(n,blood)
		if u.phase==Campaign.CAMPAIGN_LOSS:
			return
		if n==10:
			break
		var card := await _v10_prize(n,blood)
		if n in [2,5,8]:
			await _v10_branch(path[u.run.d.stage_index])
		if n==5 and not blood:
			await _v10_furnace()
		if u.rogue.expanded:
			await click("rogue/close")
		await _v10_prepare(n,card)
		if u.rogue.pending(u):
			await click("rogue/show")
			await _v10_offer(blood)
	check(u.phase==Campaign.CAMPAIGN_WIN and u.run.d.report.route==path and u.run.d.report.waves.size()==10,"ten waves")
	check(u.profile.d.runs[0].difficulty==diff and u.profile.d.runs[0].bosses_defeated.size()==3,"three bosses")
	await shot("v10-recap-bloodmoon" if blood else "v10-recap-unlocked")
	await _recap_rows(10)
	await _compare_recaps()
	if not blood:
		check("blood_moon" in u.run.d.meta_log.profile_receipt.new_difficulties,"first victory unlock")
		await click("findings")
		await shot("v10-findings")
		await click("close")
	await click("home")
	if not blood:
		await click("hall")
		await click("lord/harbinger")
		await click("hall_tab/starters")
		await click("starter/archer_vanguard")
		await click("close")


func _recap_rows(count: int) -> void:
	var ledger := "waves_ledger" in u.regions
	if ledger:
		await click("waves_ledger")
		check(u.reward.modal=="waves_ledger" and "retry" not in u.regions,"ledger blocks recap actions")
		await shot("v113-waves-ledger")
	for i in count:
		await click("wave/%d"%i)
		check(u.reward.modal=="wave" and u.reward.target==str(i),"individual wave detail")
		await click("close")
		check(u.reward.modal==("waves_ledger" if ledger else ""),"return to wave list")
	if ledger:
		await click("close")


func _compare_recaps() -> void:
	# Only replace the presentation copy. Keep history and saved results intact.
	var real: Dictionary = u.run.d.report
	var report := real.duplicate(true)
	u.run.d.report = report
	for wave in report.waves:
		wave.gate_damage_by_lane = [0,0]
		wave.gate_damage_by_kind = {}
		wave.first_gate_hit_tick = -1
	u.refresh()
	await shot("v113-lossless")
	var probe := u as WorkshopProbe
	check("主力造物军团" in probe.labels and "器官排行" in probe.labels and "本局新发现" in probe.labels and
		"waves_ledger" in u.regions and "wave/0" not in u.regions,"lossless spotlights the actual lineup")
	for slot_info in report.lineup:
		if slot_info.card:
			check(slot_info.card.name in probe.labels,"hero "+slot_info.card.name)
	await _recap_rows(10)
	report.waves[1].gate_damage_by_lane = [0,1]
	u.refresh()
	await frame()
	check("wave/1" in u.regions and "waves_ledger" not in u.regions and "主力造物军团" not in probe.labels,
		"one lower-lane point before repairs restores the damage table")
	u.run.d.report = real
	u.refresh()
	await frame()


func _v10() -> void:
	await mount(true)
	await click("creations")
	await click("atlas")
	await click("atlas_tab/enemies")
	await click("sheet/1")
	check("entry/9" not in u.regions,"unknown bosses disabled")
	await shot("v10-atlas-locked")
	await click("close")
	await _v10_route(false)
	await _v10_route(true)
	await click("monument")
	check(u.profile.d.medals.size()==8 and u.profile.d.runs.size()==2,"full monument")
	await shot("v10-monument-8medals")
	await click("recap")
	var id: String = u.run.d.run_id
	await click("retry")
	check(u.run.d.run_id!=id and u.run.d.difficulty=="blood_moon" and u.run.d.run_seed==1214 and
		u.prep.blueprints.is_empty(),"retry preserves trial and resets blueprint")
	await click("menu")
	await click("home")
	await click("monument")
	await click("replay/1")
	await click("new")
	check(u.run.d.difficulty=="normal" and u.run.d.run_seed==1184898622,"record overrides profile")
	await click("menu")
	await click("home")
	await click("monument")
	await click("replay/0")
	await click("cancel")
	check(u.run.d.difficulty=="normal","keep existing run")
	await click("replay/0")
	await click("new")
	check(u.run.d.difficulty=="blood_moon" and u.run.d.run_seed==1214,"replay trial")
	await _v10_choices()
	print("V10 UI complete ",screen)


func protect_saves() -> void:
	u.free()
	var legacy := Campaign.new(1214).snapshot()
	for key in ["starter_id","run_id","meta_log"]:
		legacy.erase(key)
	check(Store.save(legacy,slot),"legacy snapshot")
	await mount()
	var id: String = u.run.d.run_id
	check(id.begins_with("legacy_") and Store.load_run(slot).snapshot.run_id==id,"pin normalized legacy run")
	u.free()
	await mount()
	check(u.run.d.run_id==id,"legacy identity survives cold read")
	for kind in ["bat","wolf","brute"]:
		var test_card := Units.card("test_"+kind,kind)
		test_card.grafts.web_silk = "spider"
		check(u.profile.record_creation(Units.resolve_card(test_card),id,1214,1),"pagination fixture "+kind)
	await click("creations")
	await click("sheet/1")
	check("creation/skeleton|web_silk" in u.regions and "sheet/2" not in u.regions,"creation pagination")
	await click("sheet/0")
	await click("close")
	u.free()
	var path := Main.Profile.PREFIX+slot+".save"
	var bad := "test-corruption".to_utf8_buffer()
	for suffix in ["",".bak"]:
		var file := FileAccess.open(path+suffix,FileAccess.WRITE)
		file.store_buffer(bad)
		file.close()
	await mount()
	u.interrupt()
	check(u.archive_error!="" and not u.regions.has("continue") and FileAccess.get_file_as_bytes(path)==bad,
		"unrecoverable archive protected")
	check(Store.load_run(slot).snapshot.run_id==id,"no unintended replacement")


func _skip_at(pos: Vector2) -> void:
	var before := u.run.snapshot()
	touch_event(pos,true)
	touch_event(pos,false)
	check(not u._film() and u.regions.is_empty() and u.pressed=="" and u.finger==-1,"skip clears input immediately")
	await process_frame
	# Some platforms synthesize a matching mouse pair on the new frame.
	await tap(pos)
	check(before==u.run.snapshot() and not u.in_hub and not u.world,"no skip penetration or repeated settlement")


func end_animation() -> void:
	await frame()
	if u.finale_left>0:
		var id: String = u.run.d.run_id
		check(u.regions.size()==1 and "skip_finale" in u.regions,"exclusive finale")
		var pos := Vector2(screen*.5+140,671)
		if u.phase==Campaign.CAMPAIGN_WIN:
			pos.x = screen*.5+(-165 if screen==1280 else 422)
		await _skip_at(pos)
		check(u.run.d.run_id==id and "retry" in u.regions and not u.in_hub,"final tap consumed")
	elif u.recycle_time>0:
		check(u.first_boss!="" and u.regions.size()==1,"only a first boss interrupts the draft")
		await _skip_at(Vector2(screen*.5+360,631))
		check(not u.reward.modal and "next" in u.regions,"skip does not also skip rewards")
	else:
		check(u.phase==Campaign.REWARD and "next" in u.regions,"directly to draft")


func skip_reveal() -> void:
	if u.reveal_left>0:
		var before := u.run.snapshot()
		await tap(Vector2(screen*.5+80,663),true)
		check(u.reveal_left==0 and before==u.run.snapshot(),"reveal cannot confirm again")


func page(id: String) -> void:
	await frame()
	if u.workshop.city.modal or u.workshop.modal=="camp":
		await click("close")
	if u.workshop.page=="forge" and id!="forge":
		await click("page/city")
		u._process(.25)
		await frame()
	if u.workshop.page!=id:
		await click("page/"+id,true)
		u._process(.25)
		await frame()
	check(u.workshop.page==id,"page "+id)


func prep_site(id: String) -> void:
	await page("city")
	var p := city_point(id)
	check(u.hit(p)=="ground","real prep footprint "+id)
	await tap(p,true)
	if id.begins_with("barrack_") and u.prep.has("mana_floor"):
		check(u.workshop.modal=="camp" and u.prep.barracks[u.workshop.camp].instance_id==id,"prep camp "+id)
	else:
		check(u.workshop.city.modal==("build" if id.begins_with("plot/") else "site"),"prep site "+id)


func upgrade(action: String) -> void:
	await prep_site(action.get_slice("/",1))
	await click(action)


# Projection, zoom and formation can all move the roads or a unit under a
# fixed pixel. A cancel must test genuinely empty ground on either stage.
func blank_ground() -> Vector2:
	for y in range(118,502,23):
		for x in range(355,screen-244,32):
			var at := Vector2(x,y)
			if u.hit(at)=="ground" and u.world_x(at)>=C.DROP_MIN and u.pick(at)<0 and not u.unit_at(at) and not u.pick_city_slot(at):
				return at
	check(false,"available blank ground")
	return Vector2.ZERO


func inspect_gestures() -> void:
	var digest := u.battle.state_hash()
	var p := Vector2(screen*.5,165)
	var wheel := InputEventMouseButton.new()
	wheel.position = p
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	root.push_input(wheel,true)
	await frame()
	check(u.zoom_level()>1 and "zoom_reset" in u.regions,"wheel zoom")
	await click("zoom_reset")
	check(is_equal_approx(u.zoom_level(),1),"reset control")
	for down in [true,false]:
		for i in 2:
			var finger := InputEventScreenTouch.new()
			finger.index = i
			finger.position = p+Vector2(160*i,0)
			finger.pressed = down
			root.push_input(finger,true)
		if down:
			var move := InputEventScreenDrag.new()
			move.index = 1
			move.position = p+Vector2(220,0)
			root.push_input(move,true)
	await frame()
	check(u.zoom_level()>1 and not u.pinching and u.finger==-1,"two-finger zoom and release")
	drag([p,p+Vector2(35,26)])
	p = blank_ground()
	await tap(p,true)
	await tap(p,true)
	check(is_equal_approx(u.zoom_level(),1),"double tap reset")
	await click("pause")
	await click("health")
	await click("shake")
	check(u.hp_mode=="always" and not u.shaking,"pause preferences")
	await shot("v11-pause")
	await click("health")
	await click("health")
	await click("shake")
	await click("observe")
	var found := false
	for y in range(152,554,12):
		for x in range(120,screen-130,12):
			var at := Vector2(x,y)
			if u.hit(at)=="ground" and u.unit_at(at):
				await tap(at,true)
				found = true
				break
		if found:
			break
	check(found and not u.hud.inspected.is_empty() and "inspect_panel" in u.regions,"unit in paused field")
	await shot("v11-inspected")
	await tap(blank_ground(),true)
	check(not u.hud.inspected,"blank clears inspector")
	await click("resume")
	check(u.battle.state_hash()==digest,"camera and settings leave battle untouched")


func timeout_loss() -> void:
	u.free()
	await mount(true)
	var c := Campaign.new(1214)
	for i in 3:
		_breach(c)
	await _show_run(c)
	await click("start")
	check(u.view.wave.wave_type=="timed_siege","real siege clock")
	var hp: int = u.view.city.gate_hp
	u.battle.d.tick = u.battle.d.wave.time_limit_ticks-1
	await advance(C.STEP)
	check(not Main.RewardUI._gate_fallen(u.run.d.history.back(),hp),"timeout leaves the gate standing")
	check(u.phase==Campaign.CAMPAIGN_LOSS and u.prep.gate_hp==hp and hp>0 and
		u.run.d.history.back().result==B.DEFEAT_TIMEOUT,"timeout preserves the gate")
	u._process(.82)
	await shot("v11-final-timeout")
	check((u as WorkshopProbe).labels.has_all(["攻城超时","城门  %d / %d"%[hp,C.GATE_HP]]) and
		"城门失守" not in (u as WorkshopProbe).labels,"timeout caption and exact nonzero gate HP")
	var id: String = u.run.d.run_id
	var retry := Vector2(screen*.5+140,671)
	touch_event(retry,true)
	u._process(Main.LOSS_SECONDS+.05)
	await frame()
	touch_event(retry,false)
	await frame()
	check(u.run.d.run_id==id and u.phase==Campaign.CAMPAIGN_LOSS and "retry" in u.regions,"held tap cannot restart after auto finish")
	await shot("v11-recap-timeout")
	check("wave/3" in u.regions and "waves_ledger" not in u.regions and u.run.d.report.city.gate_hp==hp,
		"timeout recap keeps nonzero HP and the table")
