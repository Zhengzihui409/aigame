extends RefCounted
const Actors = preload("res://army/view/army_actors.gd")
const Ink = preload("res://army/view/army_ink.gd")
const C = preload("res://army/data/config.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Units = preload("res://army/data/units.gd")
const BRONZE := Color("aa7b49")
const RIM := Color("e4bb7b")
const BLACK := Color("050a12")
const SLATE := Color("142033")
const STEEL := Color("45546b")
const CYAN := Color("69dcf3")
const CRIMSON := Color("e54a52")
const VIOLET := Color("79509e")
const FLAME := Color("ed9551")
const TRAY_Y := 580
const ORDERS := {Battle.ATTACK: "进攻", Battle.HOLD: "驻守", Battle.RETREAT: "撤退"}
const RATIOS := {"third": "1/3", "half": "1/2", "all": "全部"}
var lane := -1
var mode := ""
var summon := ""
var menu := false
var legend := false
var was_paused := false
var transfer_rect := Rect2()
var pulse := 0.0
const ENRAGE_SECONDS := 2.2
var enrage_left := 0.0


func close_legend(battle: Battle) -> void:
	legend = false
	battle.paused = was_paused


func cancel() -> void:
	mode = ""
	summon = ""


func overlay(u) -> Dictionary:
	var data := {"show_world_bars": false, "selected_lane": lane, "summon_card_id": summon, "hold_flag_mode": mode == "flag",
		"selected_city_id": u.city.id, "selected_city_plot": u.city.plot,
		"hover_world": u.stage.screen_to_world(u.pointer - u.stage.position)}
	if mode == "transfer":
		var key: String = u.hit(u.pointer)
		if key.begins_with("ratio/"):
			data.transfer_preview = u.battle.preview_transfer(lane, key.get_slice("/", 1))
	return data


func act(u, key: String, pos: Vector2) -> void:
	var b: Battle = u.battle
	if legend:
		if key in ["help", "ground", "dismiss"]:
			close_legend(b)
		return
	var parts := key.split("/")
	var id := parts[1] if parts.size() > 1 else ""
	if lane < 0 and parts[0] in ["command", "flag", "transfer"]:
		u.tell("点路线徽章或切换上、下路后指挥")
		return
	match parts[0]:
		"help":
			was_paused = b.paused
			b.paused = true
			legend = true
			u.message_time = 0
		"city_view": u.travel(true)
		"front", "danger": u.travel(false)
		"speed":
			u.speed = 3 - u.speed
			if u.is_in_city():
				u.tell("回防 %d×" % u.speed)
		"pause":
			cancel()
			u.message_time = 0
			b.paused = true
			menu = true
		"resume":
			b.paused = false
			menu = false
		"observe": menu = false
		"mute": u.sound.toggle()
		"cancel": cancel()
		"tab":
			cancel()
			lane = int(id)
		"lane":
			cancel()
			lane = -1 if lane == int(id) else int(id)
		"command":
			cancel()
			b.set_lane_command(lane, id)
		"flag", "transfer":
			var old := mode
			cancel()
			if key != old:
				mode = key
		"ratio":
			var p := b.issue_transfer(lane, id)
			if p.ok:
				u.tell("调往%s %d 只 · 留下 %d 只" % [u.LANES[p.to_lane], p.count, p.left])
				cancel()
			else:
				u.tell(p.reason)
		"summon":
			if summon == id:
				cancel()
				return
			var p := b.preview_summon(id, 0, C.NEAR_END)
			if not p.ok:
				u.tell(p.reason)
				return
			mode = "summon"
			summon = id
			u.message_time = 0
		"ground":
			if menu:
				return
			var target: int = u.pick(pos)
			var x: float = u.world_x(pos)
			if target < 0 or mode == "transfer":
				if mode == "":
					lane = -1
				cancel()
			elif mode == "summon":
				var p := b.issue_summon(summon, target, x)
				if p.ok:
					u.message_time = 0
					cancel()
				else:
					u.tell(p.reason)
			elif mode == "flag":
				if target == lane and b.set_lane_hold_x(lane, x):
					b.set_lane_command(lane, Battle.HOLD)
					u.tell(u.LANES[lane] + "已设旗驻守")
					cancel()
				else:
					u.tell("请在%s己控区设旗" % u.LANES[lane])
			else:
				lane = -1 if lane == target else target


func draw(u) -> void:
	var v: Dictionary = u.view
	var w: float = u.width
	transfer_rect = Rect2()
	_top(u, v, w)
	u.rogue.strip(u,v.roguelike,Vector2(w-216,81),true)
	if not u.is_in_city():
		for i in 2:
			_badge(u, v, i)
	_tray(u, v, w)
	if mode == "transfer":
		_transfer(u)
	elif mode != "":
		_guidance(u)
	elif not menu and not legend and u.message_time <= 0 and u.finger < 0:
		_hover(u, v)
	if enrage_left > 0:
		var p := Vector2(w/2,105)
		u.glow(p,237,Color("eb142c49"))
		_plate(u,Rect2(p-Vector2(178,24),Vector2(356,48)),Color("420e1af5"),CRIMSON,19)
		for side in [-1,1]:
			_gem(u,p+Vector2(side*144,0),7,u.RED)
		u.label("血月狂怒 · 禁卫现身",p.x,p.y,23,u.RED,true)
	u.city.draw(u)
	_edges(u, v, w)
	if menu:
		_pause(u)
	elif legend:
		_legend(u)


func _coin(u, p: Vector2, amount: int) -> void:
	Ink.circle(u,p,11,RIM)
	Ink.circle(u,p,9,Color("894827"))
	u.diamond(p,7,u.GOLD)
	u.diamond(p,3,BLACK)
	u.label(str(amount),p.x,p.y+24,18,u.GOLD)


func _edges(u, v: Dictionary, w: float) -> void:
	if not u.is_in_city():
		var r := Rect2(0,281,69,94)
		u.regions.city_view = r
		_plate(u,r,Color("07111be6"),RIM,12)
		Ink.fill(u,[Vector2(7,307),Vector2(17,299),Vector2(17,315)],RIM)
		u.label("城内",41,307,19,u.GOLD,true)
		_coin(u,Vector2(34,332),v.city.gold)
		return
	var back := Rect2(w-102,300,102,55)
	u.regions.front = back
	_plate(u,back,Color("07111bf0"),CYAN,13)
	u.label("战场",w-61,327,21,u.ICE,true)
	Ink.fill(u,[Vector2(w-16,327),Vector2(w-28,318),Vector2(w-28,336)],CYAN)
	for i in 2:
		var d: Dictionary = v.lanes[i].danger
		if not d.level:
			continue
		var y := 217 if not i else 438
		var r := Rect2(w-124,y-28,124,56)
		var critical: bool = d.level == 2
		var tint := CRIMSON.lightened(0.22+0.22*sin(pulse*7)) if critical else Color("ffb545")
		u.regions["danger/%d"%i] = r
		u.glow(r.get_center(),160,Color(tint,0.52))
		_plate(u,r,Color("471221") if critical else Color("372214"),tint)
		u.diamond(Vector2(w-104,y),16,tint)
		u.label("!",w-104,y,20,BLACK,true)
		var text: String = ("上" if not i else "下") + (" 攻门" if critical else "  %d"%d.enemy_count)
		u.label(text,w-49,y,20,tint.lightened(0.32),true)


func _hover(u, v: Dictionary) -> void:
	var key: String = u.hit(u.pointer)
	if key in ["mute", "pause"]:
		var tip := "菜单" if v.paused else "暂停"
		if key == "mute":
			tip = "开声" if u.sound.muted else "静音"
		var x: float = u.regions[key].get_center().x
		_plate(u,Rect2(x-33,78,66,33),BLACK,BRONZE,6)
		u.label(tip,x,94,18,RIM)
	elif key.begins_with("lane/"):
		var i := int(key.get_slice("/",1))
		var line: Dictionary = v.lanes[i]
		var status := "敌营已破" if line.post_hp <= 0 else "累计压制 %.1fs" % (line.delay_ticks * C.STEP)
		var next := "已全部出动"
		for row in v.wave.plan:
			if row.lane == i and row.actual_tick < 0 and not row.cancelled:
				next = "下批 %s × %d  %.1fs" % [Units.DEFS[row.kind].name, row.count, (row.due_tick-v.tick)*C.STEP]
				break
		var y: float = u.regions[key].get_center().y
		_plate(u,Rect2(134,y-18,385,36),BLACK,BRONZE,7)
		u.label(status + "   ·   " + next,326,y,18,u.CREAM)


# Chamfered, double-lipped cast metal. The visible bevel stays inside the hit rectangle.
func _plate(u, r: Rect2, fill: Color, rim: Color, cut := 9.0) -> void:
	var x := r.position.x
	var y := r.position.y
	var a := r.end.x
	var b := r.end.y
	var c := minf(cut, minf(r.size.x, r.size.y) * 0.4)
	var shape := PackedVector2Array([Vector2(x+c,y), Vector2(a-c,y), Vector2(a,y+c),
		Vector2(a,b-c), Vector2(a-c,b), Vector2(x+c,b), Vector2(x,b-c), Vector2(x,y+c)])
	Ink.fill(u, shape, fill)
	shape.append(shape[0])
	Ink.polyline(u, shape, rim.darkened(0.34), 2.0, true)
	Ink.polyline(u, shape.slice(0, 3), rim, 1.5, true)
	Ink.line(u, Vector2(x+c,b-3), Vector2(a-c,b-3), BLACK, 3.0)
	Ink.line(u, Vector2(x+c,y+3), Vector2(a-c,y+3), Color(rim,0.22))


func _gem(u, p: Vector2, radius: float, tint: Color) -> void:
	u.diamond(p, radius + 2, BLACK)
	u.diamond(p, radius, tint.darkened(0.5))
	Ink.fill(u, [p + Vector2.LEFT * radius, p + Vector2.UP * radius,
		p + Vector2.RIGHT * radius, p], tint)
	Ink.fill(u, [p + Vector2.LEFT * radius, p, p + Vector2.DOWN * radius], tint.darkened(0.22))
	u.diamond(p, radius * 0.48, tint.lightened(0.52))


# Unit-size heraldry in a 36 px local coordinate system, independent of font glyphs.
func _mark(u, p: Vector2, action: String, color: Color, scale := 1.0) -> void:
	u.draw_set_transform(p, 0, Vector2.ONE * scale)
	match action:
		Battle.ATTACK:
			for side in [-1, 1]:
				u.draw_set_transform(p, side * PI * 0.25, Vector2.ONE * scale)
				Ink.fill(u, [Vector2(0,-23),Vector2(3,-16),Vector2(3,8),Vector2(-3,8),Vector2(-3,-16)], color)
				Ink.line(u, Vector2(0,-15), Vector2(0,7), color.darkened(0.45), 1.5)
				Ink.line(u, Vector2(-8,9), Vector2(8,9), color, 3)
				Ink.line(u, Vector2(0,10), Vector2(0,17), color, 3)
				u.diamond(Vector2(0,18), 3, color)
		Battle.HOLD:
			var shield := PackedVector2Array([Vector2(0,-18),Vector2(16,-12),Vector2(13,5),
				Vector2(8,13),Vector2(0,19),Vector2(-8,13),Vector2(-13,5),Vector2(-16,-12),Vector2(0,-18)])
			Ink.fill(u, shield.slice(0,8), color.darkened(0.65))
			Ink.polyline(u, shield, color, 2.5, true)
			Ink.line(u, Vector2(0,-12),Vector2(0,12),color,2.5)
			Ink.line(u, Vector2(-10,-4),Vector2(10,-4),color,2.5)
		"flag":
			Ink.line(u, Vector2(-10,-16), Vector2(-10,17), color, 3)
			u.diamond(Vector2(-10,-17), 4, color)
			Ink.fill(u, [Vector2(-7,-14),Vector2(1,-16),Vector2(10,-11),Vector2(18,-12),
				Vector2(13,-4),Vector2(17,4),Vector2(9,5),Vector2(0,1),Vector2(-7,3)], color)
			u.diamond(Vector2(4,-6), 4, color.darkened(0.6))
			Ink.line(u, Vector2(-17,17),Vector2(-3,17),color,2)
		Battle.RETREAT:
			Ink.arc(u, Vector2(4,3), 11, -PI * 0.5, PI * 0.5, 18, color, 5, true)
			Ink.line(u, Vector2(4,14),Vector2(-8,14),color,5)
			Ink.line(u, Vector2(5,-8),Vector2(-9,-8),color,5)
			Ink.fill(u, [Vector2(-19,-8), Vector2(-5,-18), Vector2(-5,2)], color)
		"transfer":
			for d in [-1, 1]:
				Ink.line(u, Vector2(-16*d,-6*d),Vector2(12*d,-6*d),color,4)
				Ink.fill(u, [Vector2(20*d,-6*d),Vector2(9*d,-14*d),Vector2(9*d,2*d)],color)
		"skull":
			Ink.circle(u, Vector2(0,-4), 15, color, true, -1, true)
			u.draw_rect(Rect2(-9,2,18,13), color)
			for side in [-1,1]:
				Ink.circle(u, Vector2(side*6,-3), 4.5, BLACK)
				Ink.line(u, Vector2(side*3,10),Vector2(side*3,16),BLACK,2)
				Ink.fill(u, [Vector2(11*side,-11), Vector2(21*side,-19),
					Vector2(18*side,-7),Vector2(11*side,-2)],color)
			Ink.fill(u, [Vector2(0,1),Vector2(3,7),Vector2(-3,7)],BLACK)
		"pause":
			for side in [-1,1]:
				u.draw_rect(Rect2(7*side-3,-12,6,24),color)
		"menu":
			for y in [-9,0,9]:
				Ink.line(u, Vector2(-13,y),Vector2(13,y),color,3)
		"mute", "silent":
			Ink.fill(u, [Vector2(-15,-5),Vector2(-9,-5),Vector2(0,-13),
				Vector2(0,13),Vector2(-9,5),Vector2(-15,5)],color)
			if action == "mute":
				for radius in [8,14]:
					Ink.arc(u, Vector2.ZERO,radius,-0.83,0.83,18,color,2.5,true)
			else:
				for side in [-1,1]:
					Ink.line(u, Vector2(4,side*6),Vector2(16,-side*6),color,3)
	u.draw_set_transform(Vector2.ZERO)


func _bar(u, x: float, w: float, title: String, value: int, cap: int, tint: Color) -> void:
	u.label(title, x, 21, 18, tint.lightened(0.28), true, true)
	var text := "%d / %d" % [value, cap]
	var text_width: float = u.SANS.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	u.label(text, x + w - text_width, 21, 18, u.CREAM, false, true)
	_plate(u, Rect2(x, 39, w, 20), BLACK, BRONZE, 5)
	var length := (w - 8) * clampf(float(value) / cap, 0, 1)
	if length > 0:
		u.draw_rect(Rect2(x + 4, 43, length, 12), tint.darkened(0.32))
		u.draw_rect(Rect2(x + 4, 43, length, 7), tint)
		u.draw_rect(Rect2(x + 4, 43, length, 2), tint.lightened(0.35))
	for i in range(1, 5):
		u.draw_rect(Rect2(x + w * i / 5, 42, 2, 14), Color("100c17a8"))


func _fronts(u, v: Dictionary, x: float, end: float) -> void:
	# Only troops already on the road count. Orders in transit belong to neither front.
	var enemy := [INF, INF]
	for unit in v.units:
		if unit.enemy and unit.to_lane < 0:
			enemy[unit.lane] = minf(enemy[unit.lane], unit.x)
	var span := end - x
	for i in 2:
		var line: Dictionary = v.lanes[i]
		var y := 23 + i * 28
		u.label("上" if i == 0 else "下", x - 19, y, 18, CYAN if i == lane else u.MUTED)
		Ink.line(u, Vector2(x,y),Vector2(end,y),STEEL,5)
		for k in 11:
			var tick := Vector2(x + span * k / 10, y)
			var h := 6 if k % 5 == 0 else 3
			Ink.line(u, tick - Vector2(0,h),tick + Vector2(0,h),BRONZE,1.5)
		var a := x + span * clampf(inverse_lerp(C.GATE_X, C.CAMP_X, line.front_x),0,1)
		var b := x + span * clampf(inverse_lerp(C.GATE_X, C.CAMP_X, enemy[i]),0,1)
		var contact: bool = line.count > 0 and is_finite(enemy[i]) and absf(a - b) < 16
		if line.count > 0:
			Ink.line(u, Vector2(x,y),Vector2(a,y),CYAN,3)
			var p := Vector2(a, y - 7 if contact else y)
			u.glow(p, 34, Color(CYAN,0.66))
			Ink.circle(u, p, 8, BLACK)
			Ink.circle(u, p, 6, CYAN)
			Ink.circle(u, p, 2.5, Color.WHITE)
		if is_finite(enemy[i]):
			Ink.line(u, Vector2(b,y),Vector2(end,y),CRIMSON,3)
			var p := Vector2(b, y + 7 if contact else y)
			u.glow(p, 36, Color(CRIMSON,0.67))
			_gem(u, p, 7, CRIMSON)


func hold_seconds(v: Dictionary) -> int:
	return ceili(maxi(0,v.wave.time_limit_ticks-v.tick)/float(C.TICK_HZ))


func _top(u, v: Dictionary, w: float) -> void:
	u.draw_rect(Rect2(0,0,w,74), Color("070d18fa"))
	u.draw_rect(Rect2(0,70,w,4),Color("423329"))
	Ink.line(u, Vector2(0,70),Vector2(w,70),BRONZE,1.5)
	var secs := floori(v.tick * C.STEP)
	u.label(u.wave_position(v.wave), 129, 20, 18, RIM, true)
	u.label("%s   %02d:%02d" % [v.wave.name if v.window_open else "尾段清场",floori(secs/60.0),secs%60],129,48)
	_bar(u, 263, 148, "城门", v.city.gate_hp, C.GATE_HP, FLAME)
	var hold: bool = v.wave.wave_type=="timed_hold"
	if hold:
		var remaining := hold_seconds(v)
		u.label("坚守 %ds"%remaining,w-372,35,30,u.RED if remaining<=10 else u.ICE,true)
	else:
		_bar(u, w - 455, 167, "要塞" if v.wave.wave_type=="timed_siege" else "敌大营", v.camp_hp, v.wave.camp_hp, CRIMSON)
	var skull := Vector2(w - 492,36)
	_coin(u, Vector2(444,23), v.city.gold)
	u.glow(skull, 86, Color(CRIMSON,0.36))
	Ink.circle(u, skull,25,BLACK)
	Ink.arc(u, skull,25,0,TAU,36,BRONZE,2,true)
	u.diamond(skull + Vector2(0,25),4,RIM)
	_mark(u,skull,"HOLD" if hold else "skull",CYAN if hold else CRIMSON,0.95)
	if v.wave.wave_type == "timed_siege":
		var left: float = maxf(0,v.wave.time_limit_ticks-v.tick)*C.STEP
		var tint := CRIMSON.lightened(0.18+sin(v.tick*0.38)*0.18 if left<=15 else 0.17)
		u.glow(Vector2(w/2,36),178,Color(tint,0.31))
		u.label("破垒",w/2-97,35,23,RIM,true)
		u.label("%.1fs"%left,w/2+14,34,37,tint,true)
	elif v.wave.wave_type == "boss_hunt":
		var title: String = v.wave.get("boss_name","无冕骨王")
		var lane_name: String = u.LANES[v.wave.boss_lane]
		var boss := {}
		for unit in v.units:
			if unit.is_boss:
				boss = unit
				break
		if boss:
			var lead := C.COLOSSUS_WARNING if boss.kind=="boss_iron_colossus" else C.SLAM_WARNING
			var warning: bool = boss.kind in C.SLAM_BOSSES and boss.slam_tick-v.tick<=lead
			var tint := CRIMSON.lightened(0.34+sin(v.tick)*0.27) if warning else Color("c23348")
			_bar(u,w/2-163,269,title+" · "+("重击" if warning else lane_name),boss.hp,boss.initial_max_hp,tint)
		else:
			for row in v.wave.plan:
				if row.kind in Units.BOSSES:
					u.label("%s  %ds · %s"%[title,ceili((row.due_tick-v.tick)*C.STEP),lane_name],w/2-28,36,23,u.RED,true)
					break
	else:
		_fronts(u, v, 509, skull.x - 37)
	for i in 4:
		var key: String = ["speed","pause","mute","help"][i]
		var r := Rect2(w - 257 + i * 63, 10, 56, 51)
		if i == 0:
			r = r.grow_side(SIDE_LEFT, 19)
		var active: bool = [u.speed == 2 or u.is_in_city(),v.paused,u.sound.muted,legend][i]
		var tint: Color = CYAN if active else RIM
		u.regions[key] = r
		_plate(u, r, SLATE.lightened(0.09) if r.has_point(u.pointer) else SLATE, tint)
		if i == 0:
			u.label("0.25×" if u.is_in_city() else "%d×" % u.speed, r.get_center().x, 35, 21, tint)
		elif i == 1:
			_mark(u,r.get_center(),"menu" if v.paused else "pause",tint)
		elif i == 3:
			u.label("?", r.get_center().x, 35, 26, tint, true)
		else:
			_mark(u,r.get_center(),"silent" if active else "mute",tint)
	if v.paused and not menu:
		var resume_x := 146.0 if mode == "transfer" else w - 280
		u.button("resume", Rect2(resume_x, 526, 256, 49), "暂停中 · 继续战斗", "gold", 19)


func _badge(u, v: Dictionary, i: int) -> void:
	# Clear of both gatehouses, even with the isometric projection at 1280.
	var y := 105 if i == 0 else 547
	var line: Dictionary = v.lanes[i]
	var tint: Color = CYAN if lane == i else RIM
	u.regions["lane/%d" % i] = Rect2(0,y-24,128,48)
	_plate(u, Rect2(-8,y-18,132,36), Color("07111bf2"), tint, 16)
	u.label(u.LANES[i], 28, y, 18, tint, true)
	_mark(u, Vector2(68, y), line.command, tint, 0.61)
	u.label(str(line.count), 99, y, 20, u.CREAM)


func _tray(u, v: Dictionary, w: float) -> void:
	u.draw_rect(Rect2(0, TRAY_Y, w, 140), BLACK)
	u.draw_rect(Rect2(0, TRAY_Y + 5, w, 126), Color("0e1726"))
	for i in 3:
		Ink.line(u, Vector2(0,TRAY_Y+i*3), Vector2(w,TRAY_Y+i*3), [BRONZE,BLACK,STEEL][i], 2)
	Ink.line(u, Vector2(0,715),Vector2(w,715),BRONZE,2)
	var extra := w - 1280
	var mana_end := 238 + extra * 0.17
	var deck_end := 778 + extra * 0.63
	for x in [mana_end,deck_end]:
		Ink.line(u, Vector2(x,588),Vector2(x,712),BLACK,5)
		Ink.line(u, Vector2(x,588),Vector2(x,712),BRONZE,1)
		for y in [588,650,712]:
			_gem(u, Vector2(x,y),5,RIM)
	_mana(u, v, mana_end)
	var step: float = (deck_end - mana_end - 12) / v.city.barracks.size()
	for i in v.city.barracks.size():
		_card(u, v, Rect2(mana_end + 11 + i * step, 593, step - 10, 115), i)
	_commands(u, v, deck_end+13, w-deck_end-26)


func _liquid(u, p: Vector2, fraction: float, tint: Color) -> void:
	# A circular segment capped by a horizontal meniscus. Full and empty need no fan.
	const R := 42.0
	if fraction >= 1:
		Ink.circle(u, p, R, tint, true, -1, true)
	elif fraction > 0:
		var angle := acos(1 - 2 * fraction)
		var arc := PackedVector2Array()
		for i in 49:
			arc.append(p + Vector2.from_angle(PI/2 - angle + 2 * angle * i / 48) * R)
		Ink.fill(u, arc, tint)
		Ink.line(u, arc[0], arc[-1], tint.lightened(0.45), 2, true)


func _mana(u, v: Dictionary, w: float) -> void:
	var p := Vector2(65 + (w-238)*0.25, 650)
	var cap := float(v.city.mana_cap)
	u.glow(p, 173, Color("478dc45e"))
	for side in [-1,1]:
		var d := float(side)
		Ink.fill(u, [p + Vector2(24*d,-34),p + Vector2(53*d,-57),
			p + Vector2(47*d,-25),p + Vector2(59*d,-33),p + Vector2(47*d,10),
			p + Vector2(45*d,35),p + Vector2(23*d,46)],BRONZE)
		Ink.line(u, p + Vector2(52*d,-52), p + Vector2(43*d,-25), RIM,2,true)
	for layer in [[53,BLACK],[51,BRONZE],[48,SLATE],[44,STEEL],[42,BLACK]]:
		Ink.circle(u, p, layer[0], layer[1], true, -1, true)
	if v.reserved > 0:
		_liquid(u, p, v.city.mana / cap, VIOLET)
	_liquid(u, p, v.available_mana / cap, Color("117ba4"))
	if v.available_mana > 0:
		u.glow(p + Vector2(0,23), 66, Color("46e8ff89"))
		for i in 6:
			var bubble := p + Vector2(sin(i*11.0)*24, 29 - fposmod(i*13 + v.tick*0.42,56))
			if bubble.y > p.y + 42 - 84*v.available_mana/cap:
				Ink.circle(u, bubble,1.5 + (i%2),Color("9df8ffd2"),true,-1,true)
	Ink.arc(u, p,39,3.52,4.42,24,Color("bcefff85"),4,true)
	Ink.arc(u, p,44,0.37,1.78,24,CYAN,2,true)
	for i in 8:
		var dir := Vector2.from_angle(i*PI/4)
		_gem(u,p + dir*50,6 if i%2 == 0 else 3, CYAN if i%2 == 0 else RIM)
	var x := (w + p.x + 46) * 0.5
	u.label("灵力",x,617,19,RIM,true)
	u.label("%d / %d" % [v.available_mana,v.city.mana_cap],x,650,25,u.ICE)
	if v.reserved:
		u.label("预留 %d" % v.reserved,x,684,18,Color("ccaff9"))
	elif v.city.get("furnace_cap",0):
		u.label("熔炉 %d/%d"%[v.furnace_mana_gained,v.city.furnace_cap],x,684,18,RIM)
	else:
		Ink.line(u, Vector2(x-33,684),Vector2(x+33,684),BRONZE)
		_gem(u,Vector2(x,684),5,CYAN)


func _card(u, v: Dictionary, r: Rect2, i: int) -> void:
	var b: Dictionary = v.city.barracks[i]
	var x := r.position.x
	var end := r.end.x
	if not b.card:
		_plate(u, r, BLACK, STEEL, 14)
		u.icon("tower", Vector2(r.get_center().x,632),62)
		u.label("空营", r.get_center().x,680,19,u.MUTED,true)
		return
	var card: Dictionary = b.card
	var selected: bool = summon == card.id
	var key: String = "summon/" + card.id
	var ready: bool = u.battle.preview_summon(card.id,b.lane,C.NEAR_END).ok
	var tint: Color = CYAN if ready else STEEL
	var border: Color = RIM if selected else tint
	if not card.over_mana_cap:
		u.regions[key] = r
	if ready:
		u.glow(Vector2(x+58,650),175, Color(tint, 0.3))
	var fill := Color("153348") if selected else Color("101f30")
	if r.has_point(u.pointer) or u.pressed == key:
		fill = fill.lightened(0.08)
	_plate(u, r, fill, border, 12)
	if selected:
		_plate(u,r.grow(-4),fill,RIM,9)
	var compact := r.size.x < 210
	var portrait := Rect2(x + 5, 608, r.size.x - 47, 77) if compact else Rect2(x+14,600,r.size.x*0.55,88)
	u.glow(portrait.get_center(), 142, Color(tint, 0.22))
	Actors.draw_portrait(u, card.kind, card.organs, portrait)
	var center := Vector2(end - r.size.x * 0.23, 642)
	if compact:
		center = Vector2(end-29,621)
	var fee: Color = CYAN if ready else u.RED
	_gem(u, center, 23 if compact else 32, fee)
	u.diamond(center, 20 if compact else 27, Color("0b1a2b"))
	u.label(str(card.cost), center.x, center.y, 18 if compact else 23, fee)
	if card.over_mana_cap:
		u.draw_rect(Rect2(x+4,653,r.size.x-8,30),BLACK)
		u.label("超上限",r.get_center().x,668,18,u.RED)
	var left := x + 15
	var auto: bool = v.window_open and b.next_tick < v.wave.time_limit_ticks
	var length := end - left - 14
	u.draw_rect(Rect2(left,689,length,9),BLACK)
	if auto:
		var charge: float = length * b.progress
		u.draw_rect(Rect2(left,689,charge,9),CYAN.darkened(0.32))
		u.draw_rect(Rect2(left,689,charge,3),CYAN)
		u.draw_rect(Rect2(left+charge-1,687,2,13),u.ICE)


func _commands(u, v: Dictionary, x: float, width: float) -> void:
	var gap := 8.0
	var stride := width * 0.18
	var transfer_x := x + stride * 4
	for i in 2:
		var r := Rect2(x+i*stride*2,590,stride*2-gap,42)
		var selected := lane == i
		var tint: Color = CYAN if selected else RIM
		u.regions["tab/%d" % i] = r
		_plate(u,r,Color("15354a") if selected else SLATE,tint,7)
		_mark(u,r.get_center()-Vector2(33,0),v.lanes[i].command,tint,0.58)
		u.label(u.LANES[i],r.get_center().x+12,611,20,tint,true)
		if selected:
			Ink.line(u, Vector2(r.position.x+10,628),Vector2(r.end.x-10,628),CYAN,2)
	var actions := [Battle.ATTACK, Battle.HOLD, "flag", Battle.RETREAT]
	for i in 4:
		var action: String = actions[i]
		var key := "command/" + action if action in ORDERS else action
		var r := Rect2(x+i*stride,638,stride-gap,72)
		var active: bool = lane >= 0 and (action == v.lanes[lane].command or action == mode)
		var tint: Color = CYAN if active else (RIM if lane >= 0 else u.MUTED)
		var fill := Color("17384b") if active else SLATE
		if r.has_point(u.pointer):
			fill = fill.lightened(0.1)
		_plate(u,r,fill,tint if active else BRONZE,11)
		u.regions[key] = r
		var center := Vector2(r.get_center().x,661)
		if active:
			u.glow(center,74,Color(CYAN,0.29))
		_mark(u,center,action,tint,0.94)
		u.label(ORDERS.get(action,"插旗"),center.x,693,18,tint)
	var r := Rect2(transfer_x,590,x+width-transfer_x,120)
	u.regions["transfer"] = r
	var selected := mode == "transfer"
	var center := r.get_center()
	_plate(u,r,Color("103047") if lane >= 0 else SLATE,RIM,15)
	_plate(u,r.grow(-5),Color("15425a") if selected or r.has_point(u.pointer) else Color("0c2234"),CYAN if selected else BRONZE,11)
	u.glow(center-Vector2(0,19),110,Color(CYAN,0.33))
	_mark(u,center-Vector2(0,18),"transfer",u.ICE,1.23)
	u.label("跨路调兵",center.x,680,20,u.ICE,true)
	if lane >= 0:
		var n: int = u.battle.preview_transfer(lane,"all").get("count",0)
		var counter := Vector2(r.end.x-18,607)
		Ink.circle(u, counter,17,RIM,true,-1,true)
		Ink.circle(u, counter,15,BLACK,true,-1,true)
		u.label(str(n),counter.x,counter.y,18,RIM)


func _transfer(u) -> void:
	var x: float = u.width - (686 if u.is_in_city() else 558)
	transfer_rect = Rect2(x, 240, 542, 329)
	u.panel(transfer_rect, u.PANEL, u.GOLD, true)
	u.label("%s → %s · 跨路调兵" % [u.LANES[lane], u.LANES[1-lane]], x+213, 276, 22, u.GOLD, true)
	u.button("cancel", Rect2(x+430, 258, 92, 42), "取消")
	var data: Dictionary = u.battle.preview_transfer(lane,"all")
	u.label("可调 %d / 在场 %d"%[data.eligible_count,data.lane_total], x+176,319,20,u.ICE)
	if data.blocked_count:
		var lock := Vector2(x+326,320)
		Ink.arc(u,lock+Vector2(0,-4),6,PI,TAU,16,u.RED,2,true)
		u.draw_rect(Rect2(lock-Vector2(9,3),Vector2(18,13)),u.RED)
		u.label("受限 %d"%data.blocked_count,x+381,319,19,u.RED)
	var y := 352
	for key in RATIOS:
		var p: Dictionary = u.battle.preview_transfer(lane, key)
		var desc := transfer_text(p)
		u.button("ratio/" + key, Rect2(x+21, y, 500, 57), "%s      %s" % [RATIOS[key], desc], "ice" if p.ok else "off", 19)
		y += 67


static func transfer_text(p: Dictionary) -> String:
	if not p.ok:
		return p.reason
	var bell := "渡魂铃 · " if p.get("soul_bell",false) else ""
	return "调 %d   留 %d     %s%.1fs 抵达" % [p.count, p.left, bell, p.eta_sec]


func lantern_hint(u) -> String:
	var to: int = u.pick(u.pointer)
	if mode != "summon" or to < 0:
		return ""
	var p: Dictionary = u.battle.preview_summon(summon,to,u.world_x(u.pointer))
	if not p.get("lantern_path",false):
		return ""
	return "异路灯 · %.1fs   失控退灵不返灯"%[p.channel_ticks*C.STEP]


func _guidance(u) -> void:
	var hint: String = "控区落点" if mode == "summon" else u.LANES[lane] + "插旗"
	u.button("cancel", Rect2(u.width / 2 - 85, 81, 170, 42), hint + " · 取消", "ice")
	var lamp := lantern_hint(u)
	if lamp:
		_plate(u,Rect2(u.width/2-412,81,313,42),BLACK,RIM)
		u.label(lamp,u.width/2-256,102,18,RIM)


func _legend(u) -> void:
	var x: float = u.width / 2
	var help: Rect2 = u.regions.help
	u.regions.clear()
	u.draw_rect(Rect2(0, 0, u.width, 720), Color("030916c9"))
	u.regions.help = help
	_plate(u, help, SLATE, RIM)
	u.label("?", help.get_center().x, 35, 26, RIM, true)
	var panel := Rect2(x - 411, 69, 822, 582)
	u.panel(panel, Color("0c1b2dfc"), RIM, true)
	u.label("战场图例与机制速查", x, 117, 29, RIM, true)
	var rows := [
		["控制区", "近门即时 · 中段 2 秒 · 远端 4 秒。引导中失控会退灵。"],
		["生命与衰败", "亮绿是余血，暗绿可治疗，紫纹是衰败损失的上限。"],
		["封锁兵营", "攻击敌兵营可推迟该路出兵，每路累计最多 12 秒。"],
		["跨路调兵", "接敌、定身或在途受限。抵达后听目标路命令。"],
		["普通波", "提前破营，或守住城门并清掉全部来敌。"],
	]
	for i in rows.size():
		var p := Vector2(x - 339, 178 + i * 69)
		Ink.line(u, Vector2(x - 372, p.y - 34), Vector2(x + 372, p.y - 34), STEEL)
		match i:
			0:
				for j in 3:
					_gem(u, p + Vector2(22 * (j - 1), 0), 9, [Color("7de9b6"), CYAN, Color("4884ff")][j])
			1:
				for j in 3:
					u.draw_rect(Rect2(p.x - 33 + 22 * j, p.y - 6, 22, 12),
						[Color("49f2be"), Color("12504e"), Color("59376e")][j])
				for j in 4:
					Ink.line(u, p + Vector2(11 + 5*j, 5), p + Vector2(15 + 5*j, -5), Color("b088cc"), 2)
			2:
				for j in range(-2, 3):
					u.draw_set_transform(p + Vector2(12*j, 0), 0.0, Vector2(1, 0.5 if j%2 else 0.9))
					Ink.arc(u, Vector2.ZERO, 9, 0, TAU, 24, CYAN if j%2 else RIM, 3, true)
				u.draw_set_transform(Vector2.ZERO)
			3: _mark(u, p, "transfer", CYAN)
			4:
				_mark(u, p + Vector2(-17, 0), Battle.ATTACK, RIM, 0.78)
				_mark(u, p + Vector2(17, 0), Battle.HOLD, CYAN, 0.78)
		u.label(rows[i][0], x - 284, p.y, 19, u.ICE, true, true)
		u.label(rows[i][1], x - 165, p.y, 18, u.CREAM, false, true)
	u.label("攻城须限时破垒   ·   坚守须守到计时结束   ·   讨伐须击杀首领", x, 491, 19, u.RED)
	u.label("菱形为增援费，蓝条为自动出兵进度",x,519,18,u.MUTED)
	u.label("左划入城（0.25× 可建/升/调产）· 右划或点告警回防",x,550,18,u.ICE)
	for i in 4:
		var cx := x-280+i*160
		_mark(u,Vector2(cx,578),[Battle.ATTACK,Battle.HOLD,"flag",Battle.RETREAT][i],RIM,0.69)
		u.label(["进攻","驻守","插旗","撤退"][i],cx+53,578,18,u.CREAM)
	u.button("dismiss", Rect2(x - 112, 597, 224, 43), "返回战场", "gold", 20)
	u.regions["legend_panel"] = panel


func _pause(u) -> void:
	u.regions.clear()
	u.draw_rect(Rect2(0, 0, u.width, 720), Color("030916ad"))
	var x: float = u.width / 2
	u.panel(Rect2(x - 236, 70, 472, 580), u.PANEL, u.GOLD, true)
	u.label("战局暂停", x, 124, 34, u.GOLD, true)
	u.label("时间冻结 · 观察时可下令", x, 174, 18, u.MUTED)
	var y := 209
	var actions := {"resume":"继续战斗","observe":"观察战场","home":"返回主城","exit":"保存退出","restart":"重开本局","mute":"开声" if u.sound.muted else "静音"}
	for key in actions:
		u.button(key, Rect2(x - 172, y, 344, 54), actions[key], "gold" if key == "resume" else "", 21)
		y += 70
