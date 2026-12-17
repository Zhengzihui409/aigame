extends "res://army/tests/check_flags_ui.gd"


func run() -> void:
	out = OS.get_environment("ARMY_UI_OUT")
	for width in [1280,1600]:
		screen = width
		root.size = Vector2i(width,720)
		slot = "tactics_%d_%d"%[OS.get_process_id(),width]
		await frame()
		await mount()
		for lord in ["warden","stitcher","harbinger"]:
			u._depart({"chapter_id":"fog_valley","seed":1184898622,"starter_id":"default","lord_id":lord,"rules_version":13})
			await click("page/scout",true)
			for i in 7:
				u._process(.05)
			if lord=="warden":
				await shot("01-scout")
			await click("start",true)
			await advance(9.5)
			check(u.view.has("skill") and u.view.tick>180,"new battle")
			var lane: int = u.view.wave.plan[0].lane
			var p := point(lane,u.view.lanes[lane].control_x-12)
			if lord!="warden":
				p = u.regions["banner/1"].get_center()
			await click("speed",true)
			await click("skill/open",true)
			touch(p,true)
			check(u.playback_speed()==.35,"precision")
			touch(p,false,0,true)
			check(not u.tactics.active and u.playback_speed()==2,"canceled")
			await click("skill/open",true)
			touch(p,true)
			touch(p+Vector2(60,0),true,1)
			touch(p,false)
			touch(p+Vector2(60,0),false,1)
			check(not u.tactics.active and u.playback_speed()==2,"pinch interrupted")
			await click("skill/open",true)
			touch(p,true)
			u.interrupt()
			touch(p,false)
			check(not u.view.skill.pending and not u.tactics.active and u.playback_speed()==0,"interrupted")
			await click("team/assist",true)
			await click("resume",true)
			await click("skill/open",true)
			touch(p,true)
			check(u.playback_speed()==2,"assist off")
			touch(p,false)
			await click("skill/cancel",true)
			check(not u.view.skill.used and not u.view.skill.pending,"cancel is free")
			await click("pause",true)
			await click("team/assist",true)
			await click("resume",true)
			await click("skill/open",true)
			if lord=="warden":
				await tap(point(lane,740),true)
				check(not u.regions.has("skill/cast"),"restricted ground")
				await shot("02-invalid")
			touch(p,true)
			await shot("03-aim-"+lord)
			touch(p,false)
			check(u.playback_speed()==2,"released")
			await click("skill/cast",true)
			check(not u.view.skill.used and not u.view.skill.pending.is_empty(),"pending")
			await advance(.1)
			check(u.view.skill.used and not u.regions.has("skill/open"),"cast")
			await shot("04-cast-"+lord)
			await click("pause",true)
			var restored := Campaign.new()
			check(restored.restore(Store.load_run(slot).snapshot) and restored.battle.d.skill.used,"restore")
			await click("resume",true)
			await advance(3)
			check(u.view.skill.used and u.view.tick>=u.view.skill.until,"no refresh")
		u.free()
		cleanup(slot)
	var drain := Time.get_ticks_msec()+1400
	while Time.get_ticks_msec()<drain:
		OS.delay_msec(10)
		await process_frame
	print("TACTICS_UI checks=",checks," failures=",failures," rendered=",renders)
	quit(int(failures>0))
