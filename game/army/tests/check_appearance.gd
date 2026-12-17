extends "res://army/tests/check_army_ui.gd"


func run() -> void:
	_render_caches()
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
		if renders:
			await _silhouettes()
	print("APPEARANCE checks=",checks," failures=",failures)
	quit(int(failures > 0))


func _render_caches() -> void:
	var fx := Main.Stage.Effects.new()
	for i in fx.LIMIT+12:
		fx._add("slash",Vector2.ZERO,.5 if i%2 else .2)
	check(fx._active.size()==fx.LIMIT,"overflow replaces in place")
	fx.advance(.3)
	for i in fx.LIMIT/2:
		check(fx._active[i]==2*i+1,"ring order after expiry")
	fx.advance(.3)
	check(fx._active.is_empty(),"no inactive effects submitted")
	var slot_info := {"instance_id":"barrack_0","lane":0,"next_tick":40,"remaining_ticks":2,
		"interval_ticks":100,"card":{"speed":60,"batch":2}}
	var cache := {}
	var spot := Vector2(-243,253)
	var xf := Transform2D.IDENTITY
	for i in 6:
		match i:
			1: slot_info.lane = 1
			2: slot_info.cycle_ticks = 35
			3: slot_info.card.speed = 490
			4: spot.x -= 75
			5: xf = xf.scaled(Vector2(1.25,1.25))
		var cached := []
		var fresh := []
		Main.Stage.Citadel._rally(cached,slot_info,spot,xf,.01,cache)
		Main.Stage.Citadel._rally(fresh,slot_info,spot,xf,.01)
		check(cached==fresh and cached.size()==2 and cache.size()==1,"invalidate route %d"%i)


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


# Compare the ten single transplants at the actual 720p battle scale.
# A blend, blink or outline alone should not pass for a visible organ.
func _silhouettes() -> void:
	var sheet := Node2D.new()
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(sheet)
	for kind in Main.Actors.NEAR_CUTS:
		var parts: Array = [""]+Main.Actors.NEAR_CUTS[kind]
		sheet.draw.connect(_paint_samples.bind(sheet,kind,parts),CONNECT_ONE_SHOT)
		sheet.queue_redraw()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		for row in 3:
			for i in range(1,parts.size()):
				for j in i:
					var changed := 0
					for y in range(160*row,160*(row+1)):
						for x in 180:
							var a := image.get_pixel(180*i+x,y)
							var b := image.get_pixel(180*j+x,y)
							if maxi(abs(a.r8-b.r8),maxi(abs(a.g8-b.g8),abs(a.b8-b.b8)))>=20:
								changed += 1
					check(changed>=65,"%s %s vs %s pose %d pixels %d"%[kind,parts[i],parts[j],row,changed])
	sheet.free()


func _paint_samples(sheet: Node2D,kind: String,parts: Array) -> void:
	sheet.draw_rect(Rect2(0,0,screen,720),Color("172531"))
	for row in 3:
		for i in parts.size():
			var ids := [Units.DEFS[kind].native]
			if i:
				ids.append(parts[i])
			var pose := {"pos":Vector2(78+180*i,140+160*row),"height":float(Main.Actors.HEIGHT[kind]),
				"organs":ids,"time":.39,"move_weight":.84,"walk_phase":.24,"attack_hit":.8 if row==2 else .0,
				"attack_wind":.85 if row==1 else .0,"hurt":.0,"enemy":false,"mounts":Main.Actors._mounts(kind,ids)}
			Main.Actors._body_wc(sheet,kind,pose,Main.Actors._region(kind,false,false))
