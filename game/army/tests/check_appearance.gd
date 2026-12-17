extends "res://army/tests/check_army_ui.gd"


func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	if renders:
		DirAccess.make_dir_recursive_absolute(out)
	for width in [1280,1600]:
		screen = width
		slot = "appearance_%d_%d" % [OS.get_process_id(),width]
		root.size = Vector2i(width,720)
		await mount(true)
		await _heart()
		u.free()
		cleanup(slot)
	print("APPEARANCE checks=",checks," failures=",failures)
	quit(int(failures > 0))


func _heart() -> void:
	var campaign := _workshop_stock(2)
	var s: Dictionary = campaign.d.city
	s.materials.m3.organ = "web_silk"
	s.materials.m4.organ = "giant_heart"
	await _show_run(campaign)
	await page("forge")
	await click("pool/1")
	await click("select/m3")
	await click("variant/web_silk")
	await click("fuse")
	var single := Main.Profile.creation_key("skeleton",["bone_marrow","web_silk"])
	var wrist := {"web_silk":"wrist"}
	var id: String = u.workshop.base
	await click("pool/1")
	await click("select/m4")
	var p := Forge.preview_fusion(s,id,"m4")
	var pair := Main.Profile.creation_key("skeleton",p.after.organs)
	var previous := campaign.snapshot()
	check("外形 · 挥手放丝" in u.labels,"preview inherits wrist")
	await shot("inherit")
	await click("variant/web_silk")
	check("外形 · 身后丝囊" in u.labels,"cycle starts at inherited option")
	await click("cancel")
	check(previous==campaign.snapshot() and Store.load_run(slot).snapshot.visual_variants=={single:wrist},"cancel")
	await click("host/"+id)
	await click("select/m4")
	await click("fuse")
	check(Store.load_run(slot).snapshot.visual_variants=={single:wrist,pair:wrist},"inherit on confirm")
	id = u.workshop.base
	u.free()
	await mount(true)
	await click("continue")
	check(u.visual_variants=={single:wrist,pair:wrist},"cold resume")
	await click("host/"+id)
	await click("variant/web_silk")
	var saved: Dictionary = u.visual_variants[pair].duplicate()
	check(saved!=wrist and u.visual_variants[single]==wrist,"independent choices")
	var preview := Forge.preview_detach(u.prep,id,"giant_heart")
	await click("remove/giant_heart")
	await click("detach")
	check(u.visual_variants[single]==wrist,"original restored")
	await click("select/"+preview.id)
	check("外形 · 身后丝囊" in u.labels,"recorded pair overrides host")
	await click("variant/web_silk")
	await click("fuse")
	check(u.visual_variants=={single:wrist,pair:wrist},"explicit override")
	await page("city")
	await click("start")
	await advance(9.)
	check(u.stage._visual_variants.get(pair)==wrist,"battle preference")
	check(u.stage._state.units.any(func(unit): return unit.get("pose",{}).get("variants",{}).get("web_silk")=="wrist" and "giant_heart" in unit.organs),"live wrist and heart")
	await shot("deployed")
