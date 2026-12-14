extends RefCounted
## The title and departure share the HUD's pointer ownership and drawing primitives.
const Mark = preload("res://view/emblems.gd")
const Face = preload("res://view/card_face.gd")
const SOUL := Face.SOUL
const EDGE := Color("#547688")
const INK := Color("#0b192d")
const SEEDS := [1214,1785,6402]
var preparing := false
var campaign := true
var expanded := false
var confirming := false
var selected_seed: int = SEEDS[0]

func next_seed(previous: int) -> void:
	var index := SEEDS.find(previous)+1
	selected_seed = SEEDS[index] if index<SEEDS.size() else randi_range(10000,99999)

func back() -> void:
	if confirming:
		confirming = false
	elif expanded:
		expanded = false
	else:
		preparing = false

func action(id: String, ui) -> void:
	match id:
		"prepare":
			preparing = true
			campaign = true
			expanded = false
			confirming = false
		"return": preparing = false
		"cancel_new": confirming = false
		"campaign","trial": campaign = id == "campaign"
		"seeds": expanded = not expanded
		"codex": ui.note("缝魂录尚未开启")
		_:
			if id.begins_with("seed:"):
				selected_seed = randi_range(10000,99999) if id == "seed:random" else id.get_slice(":",1).to_int()

func layout(ui) -> void:
	var b: Dictionary = ui.boxes
	if confirming:
		b.cancel_new = Rect2(-259,385,244,64)
		b.replace = Rect2(15,385,244,64)
	elif preparing:
		b["return"] = Rect2(-549,38,138,54)
		b.campaign = Rect2(-62,134,610,126)
		b.trial = Rect2(-62,277,610,126)
		b.seeds = Rect2(-62,428,610,60)
		if expanded:
			for i in SEEDS.size()+1:
				var key := str(SEEDS[i]) if i < SEEDS.size() else "random"
				b["seed:"+key] = Rect2(-62+i*155,498,145,56)
		b["journey" if campaign else "start"] = Rect2(-62,590,610,80)
	else:
		var x := roundf(-ui.width*.265)
		var resume: bool = not ui.resume_label.is_empty()
		var y := 249 if resume else 279
		if resume:
			b.load = Rect2(x-188,y,376,100)
			y += 114
		b.prepare = Rect2(x-188,y,376,61 if resume else 80)
		y += 72 if resume else 98
		for key in ["codex","settings","quit"]:
			if key != "quit" or not OS.has_feature("android"):
				b[key] = Rect2(x-188,y,376,60)
			y += 72
		b.sound = Rect2(ui.width*.5-118,20,68,68)

func draw(ui) -> void:
	if not preparing:
		_title(ui)
		return
	ui.draw_rect(Rect2(-960,0,1920,720),Color("#051021db"))
	if confirming:
		ui._plate(Rect2(-340,220,680,280),INK,ui.GOLD,22)
		ui._words("开启新征程？",0,280,34,ui.GOLD,ui.FACE)
		ui._words("出征后将替换当前守夜进度，无法撤销。",0,338,22)
		ui._secondary("cancel_new","保留旧进度")
		ui._primary("replace","确认出征",24)
		return
	ui._secondary("return","返回")
	ui._words("出 征 准 备",0,59,39,ui.BONE,ui.FACE)
	ui._rule(104,189)
	_lord(ui)
	_mode(ui,true)
	_mode(ui,false)
	ui._plate(ui.boxes.seeds,INK,EDGE)
	ui._words("自定义种子",44,458,22,ui.BONE,ui.FACE)
	ui._words(str(selected_seed),406,458,23,SOUL)
	var dy := -5 if expanded else 5
	ui.draw_polyline(PackedVector2Array([Vector2(481,458-dy),Vector2(492,458+dy),Vector2(503,458-dy)]),SOUL,3,true)
	if expanded:
		for value in SEEDS+["random"]:
			var key := str(value)
			var id := "seed:"+key
			var active: bool = selected_seed not in SEEDS if key=="random" else selected_seed==key.to_int()
			var r: Rect2 = ui.boxes[id]
			ui._plate(r,Color("#23485d") if active or ui.pressed==id else INK,SOUL if active else EDGE)
			ui._words("随机" if key=="random" else key,r.get_center().x,526,21,SOUL if active else ui.BONE)
	ui._primary("journey" if campaign else "start","出 发 守 夜",29)

func _title(ui) -> void:
	var x := roundf(-ui.width*.265)
	# Fade into the live valley on the right, leaving the beacon unobstructed.
	var left: float = -ui.width*.5
	var end := x+330
	var fade_start := x+105
	ui.draw_rect(Rect2(left,0,fade_start-left,720),Color("#04101eea"))
	ui.draw_polygon(PackedVector2Array([Vector2(fade_start,0),Vector2(end,0),Vector2(end,720),Vector2(fade_start,720)]),
		PackedColorArray([Color("#04101eea"),Color("#04101e00"),Color("#04101e00"),Color("#04101eea")]))
	ui._words("雾 谷    ·    无 冕 之 夜",x,70,21,SOUL,ui.FACE)
	ui._words("长 夜 孤 城",x+2,149,77,ui.DARK,ui.FACE)
	ui._words("长 夜 孤 城",x,145,77,Face.IVORY,ui.FACE)
	for d in [-1,1]:
		ui.draw_line(Vector2(x+16*d,216),Vector2(x+180*d,216),Color("#aa9068"),1.5,true)
		ui._gem(x+180*d,216,3,ui.GOLD)
	ui._gem(x,216,8,ui.GOLD)
	ui._gem(x,216,4,INK)
	if ui.boxes.has("load"):
		var r: Rect2 = ui.boxes.load
		ui._plate(r,Color("#a96833"),ui.GOLD)
		ui._plate(r.grow(-5),Color("#dfac63") if ui.pressed=="load" else ui.GOLD,Face.IVORY,8)
		ui._words("继续守夜",x,284,31,Color("#37261a"),ui.FACE)
		ui._words(ui.resume_label,x,321,18,Color("#523420"))
		ui._secondary("prepare","开始新征程",24)
	else:
		ui._primary("prepare","开始守夜",32)
	for key in ["codex","settings","quit"]:
		if not ui.boxes.has(key):
			continue
		var y: float = ui.boxes[key].get_center().y
		if ui.pressed==key:
			ui._plate(ui.boxes[key],Color("#224056"),EDGE)
		ui._words({"codex":"缝 魂 录","settings":"设 置","quit":"退出游戏"}[key],x,y,25,ui.BONE,ui.FACE)
		for d in [-1,1]:
			ui._gem(x+d*90,y,4,SOUL if ui.pressed==key else EDGE)
	ui._words("v"+str(ProjectSettings.get_setting("application/config/version")),left+65,682,18,Color("#8796a9"))

func _lord(ui) -> void:
	var x := -321
	ui._plate(Rect2(-549,134,456,427),INK,Color("#b49368"),22)
	ui._plate(Rect2(-542,141,442,413),Color("#0d2134"),Color("#35516a"),17)
	var center := Vector2(x,262)
	ui.draw_texture_rect(Mark.HALO,Rect2(center-Vector2(185,125),Vector2(370,250)),false,Color("#55cae788"))
	for radius in [88,98]:
		ui.draw_arc(center,radius,0,TAU,96,EDGE,1.6,true)
	for i in 16:
		var p := center + Vector2.from_angle(i*PI/8)*98
		ui._gem(p.x,p.y,7 if i%4==0 else 3,ui.GOLD if i%4==0 else SOUL)
	ui.draw_texture_rect(Mark.SHIELD,Rect2(x-60,201,120,144),false)
	ui.draw_texture_rect(Mark.FIRE,Rect2(x-24,174,48,62),false)
	ui._words(ui.model.lord_name(),x,399,35,ui.GOLD,ui.FACE)
	ui._words("火种未熄，孤城便有人守。",x,445,20,ui.STONE,ui.FACE)
	ui.draw_line(Vector2(x-174,475),Vector2(x+174,475),EDGE,1)
	ui._words("每夜首次击退重甲回 2 灵" if campaign else "双夜试炼不启用领主能力",x,511,22,SOUL)
	for i in 2:
		var sx := -440+238*i
		ui._plate(Rect2(sx-109,590,218,80),INK,Color("#384e67"))
		ui.draw_texture_rect(Mark.HEALER if i==0 else Mark.RAVEN,Rect2(sx-87,600,60,60),false,Color("#354964"))
		ui._words("未解锁",sx+34,630,20,ui.STONE)

func _mode(ui, long_run: bool) -> void:
	var key := "campaign" if long_run else "trial"
	var r: Rect2 = ui.boxes[key]
	var y := r.get_center().y
	var active := campaign == long_run
	var edge := SOUL if active else EDGE
	ui._plate(r,Color("#1d4056") if active or ui.pressed==key else INK,edge,16)
	ui._gem(-18,y,14,edge)
	ui._gem(-18,y,11,INK)
	if active:
		ui._gem(-18,y,7,SOUL)
	ui._words("五夜远征" if long_run else "双夜试炼",91,y-22,29,ui.GOLD if active else ui.BONE,ui.FACE)
	if not long_run:
		ui._plate(Rect2(180,y-39,108,34),Color("#133e44"),ui.MINT,6)
		ui._words("推荐新手",234,y-22,18,ui.MINT)
	var line := "逐夜解锁缝魂与邀敌，迎战无冕骨王。" if long_run else "从第一夜开始缝魂，试试不同的组合。"
	ui._words(line,202,y+25,20,SOUL if active else ui.STONE)
	ui.draw_texture_rect(Mark.KING if long_run else Mark.SILK,Rect2(416,y-46,94,92),false)
