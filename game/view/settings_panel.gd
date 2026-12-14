extends RefCounted
const SOUL := Color("#a7ecff")
const INK := Color("#0b192d")
const EDGE := Color("#496277")
const SWITCHES := {"muted":"总静音","shake":"屏幕震动","auto_pause":"选牌自动暂停","remember_speed":"记住战斗倍速"}
var opened := false
var about := false
const ARCHIVES := {"reset_guide":"重置新手引导","clear":"清除续玩存档","reset_profile":"重置缝魂录"}
var confirming := ""
var prefs: Dictionary

func back() -> void:
	if not confirming.is_empty():
		confirming = ""
	elif about:
		about = false
	else:
		opened = false

func action(id: String, night) -> void:
	var ui = night.hud
	ui.flash_time = 0
	match id:
		"settings":
			prefs = night.settings.values
			opened = true
			ui.confirm_restart = false
		"close_settings":
			about = false
			opened = false
		"cancel_clear": back()
		"general","about": about = id=="about"
		"reset_guide","clear","reset_profile":
			if id=="clear" and (not night.store or (night.saved.is_empty() and not night.sim.paused)):
				ui.note("暂无续玩存档")
			else:
				confirming = id
		"erase":
			match confirming:
				"reset_guide":
					prefs.tutorial_seen = false
					ui.note("已重置新手引导")
					night._apply_settings()
				"reset_profile":
					if night.profile.reset():
						ui.new_medals.clear()
						if night.sim.paused:
							night.profile.begin_run(night.sim.run_seed,night.sim.is_campaign)
						ui.note("已重置缝魂录")
					else:
						ui.note("重置失败，已保留原档案")
				"clear":
					if night.store.finish():
						opened = false
						night._go_home(false)
						ui.note("已清除续玩存档")
					else:
						ui.note("清除失败，请检查可用空间")
			confirming = ""
		_:
			if id in SWITCHES:
				prefs[id] = not prefs[id]
				if id=="remember_speed":
					prefs.speed = night.speed if prefs.remember_speed else 1
			elif id.get_slice(":",0) in ["music","effects"]:
				var key := id.get_slice(":",0)
				prefs[key] = clampi(prefs[key]+id.get_slice(":",1).to_int(),0,100)
			else:
				return
			night._apply_settings()
			night.sound.play_cue("tap")

func layout(ui) -> void:
	var b: Dictionary = ui.boxes
	if not confirming.is_empty():
		b.cancel_clear = Rect2(-259,392,244,66)
		b.erase = Rect2(15,392,244,66)
		return
	b.general = Rect2(-232,114,224,54)
	b.about = Rect2(8,114,224,54)
	b.close_settings = Rect2(326,52,115,54)
	if about:
		return
	for i in 2:
		var key := "music" if i==0 else "effects"
		b[key+":-10"] = Rect2(66,190+i*57,56,50)
		b[key+":10"] = Rect2(363,190+i*57,56,50)
	var y := 308
	for key in SWITCHES:
		b[key] = Rect2(-123,y,542,50)
		y += 56
	var x := -171
	for key in ARCHIVES:
		b[key] = Rect2(x,562,190,62)
		x += 200

func draw(ui) -> void:
	ui.draw_rect(Rect2(-960,0,1920,720),Color("#020915c9"))
	if not confirming.is_empty():
		ui._plate(Rect2(-360,220,720,280),INK,ui.GOLD,22)
		ui._words(ARCHIVES[confirming]+"？",0,282,34,ui.GOLD,ui.FACE)
		var detail := "本局将立即结束并返回首页，进度无法恢复。" if ui.model.paused else "当前进度将永久清除，无法恢复。"
		if confirming=="reset_guide":
			detail = "恢复新手引导提示，保留存档和缝魂录。"
		elif confirming=="reset_profile":
			detail = "永久清除图鉴、战绩和勋章，保留续玩存档。"
		ui._words(detail,0,342,22)
		ui._primary("cancel_clear","取消",24)
		ui._secondary("erase","确认清除" if confirming=="clear" else "确认重置",24)
		return
	ui._plate(Rect2(-484,27,968,646),INK,Color("#ae9168"),22)
	ui._plate(Rect2(-477,34,954,632),Color("#0e1e31"),Color("#32485d"),16)
	ui._words("设 置",0,74,36,ui.GOLD,ui.FACE)
	ui._secondary("close_settings","关闭",21)
	for key in ["general","about"]:
		var active: bool = about == (key=="about")
		var r: Rect2 = ui.boxes[key]
		ui._plate(r,Color("#23465b") if active or ui.pressed==key else INK,SOUL if active else EDGE)
		ui._words("常规" if key=="general" else "关于与署名",r.get_center().x,141,22,SOUL if active else ui.STONE,ui.FACE)
	if about:
		_credits(ui)
		return
	for y in [185,361,539]:
		ui.draw_line(Vector2(-423,y),Vector2(423,y),EDGE,1)
	for row in [["音频",215],["体验与舒适度",389],["档案管理",593]]:
		ui._gem(-413,row[1],5,ui.GOLD)
		ui._words(row[0],-310,row[1],23,ui.GOLD,ui.FACE)
	for i in 2:
		var key := "music" if i==0 else "effects"
		var y := 215+i*57
		ui._words("背景音乐" if i==0 else "战斗音效",-66,y,21)
		ui._secondary(key+":-10","-",26)
		ui._secondary(key+":10","+",26)
		for j in 10:
			ui.draw_rect(Rect2(139+j*13,y-8,10,16),SOUL if j*10 < prefs[key] else EDGE)
		ui._words(str(prefs[key])+"%",312,y,20,SOUL)
	for key in SWITCHES:
		var r: Rect2 = ui.boxes[key]
		var y := r.get_center().y
		var on: bool = prefs[key]
		var label: String = SWITCHES[key]
		ui._words(label,-108+label.length()*10.5,y,21)
		if key=="remember_speed" and on:
			ui._words("%d×"%prefs.speed,243,y,21,SOUL)
		ui._plate(Rect2(300,y-20,119,40),Color("#174153") if on or ui.pressed==key else INK,SOUL if on else EDGE,9)
		ui._gem(395 if on else 324,y,10,SOUL if on else ui.STONE)
		ui._words("开" if on else "关",343 if on else 377,y,20,SOUL if on else ui.STONE)
	for key in ARCHIVES:
		ui._secondary(key,ARCHIVES[key],21)

func _credits(ui) -> void:
	ui._words("长 夜 孤 城",0,236,41,ui.BONE,ui.FACE)
	ui._words("v%s    ·    离线单机    ·    进度保存在本机"%ProjectSettings.get_setting("application/config/version"),0,293,21,SOUL)
	ui._rule(342,255)
	ui._words("字体署名",0,393,25,ui.GOLD,ui.FACE)
	ui._words("Noto Serif CJK SC Bold    ·    © 2017-2024 Adobe",0,444,21)
	ui._words("Noto Sans CJK SC Medium    ·    © 2014-2021 Adobe",0,481,21)
	ui._words("字体经裁剪并更名为 Nightwatch Serif 与 Nightwatch Sans",0,531,19,ui.STONE)
	ui._words("SIL Open Font License 1.1  (SIL OFL 1.1)",0,577,20,SOUL)
	ui._words("完整许可与版权声明随游戏附于 art/type/OFL.txt",0,616,18,ui.STONE)
