extends RefCounted
const Actors = preload("res://army/view/army_actors.gd")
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
const TITLES := {
	Battle.VICTORY_BREACH: "破营大捷 · 进攻胜利",
	Battle.VICTORY_DEFEND: "守城功成 · 防守胜利",
	Battle.DEFEAT: "城门失守 · 败北"
}
var lane := -1
var mode := ""
var summon := ""
var menu := false
var legend := false
var was_paused := false


func close_legend(battle: Battle) -> void:
	legend = false
	battle.paused = was_paused


func cancel() -> void:
	mode = ""
	summon = ""


func overlay(u) -> Dictionary:
	var data := {"show_world_bars": false, "selected_lane": lane, "summon_card_id": summon, "hold_flag_mode": mode == "flag",
		"hover_world": u.stage.screen_to_world(u.pointer)}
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
		"speed": u.speed = 3 - u.speed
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
	_top(u, v, w)
	for i in 2:
		_badge(u, v, i)
	_tray(u, v, w)
	if mode == "transfer":
		_transfer(u)
	elif mode != "":
		_guidance(u)
	elif not menu and not legend and u.message_time <= 0 and u.finger < 0:
		_hover(u, v)
	if menu:
		_pause(u)
	elif legend:
		_legend(u)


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
	u.draw_colored_polygon(shape, fill)
	shape.append(shape[0])
	u.draw_polyline(shape, rim.darkened(0.34), 2.0, true)
	u.draw_polyline(shape.slice(0, 3), rim, 1.5, true)
	u.draw_line(Vector2(x+c,b-3), Vector2(a-c,b-3), BLACK, 3.0)
	u.draw_line(Vector2(x+c,y+3), Vector2(a-c,y+3), Color(rim,0.22))


func _gem(u, p: Vector2, radius: float, tint: Color) -> void:
	u.diamond(p, radius + 2, BLACK)
	u.diamond(p, radius, tint.darkened(0.5))
	u.draw_colored_polygon([p + Vector2.LEFT * radius, p + Vector2.UP * radius,
		p + Vector2.RIGHT * radius, p], tint)
	u.draw_colored_polygon([p + Vector2.LEFT * radius, p, p + Vector2.DOWN * radius], tint.darkened(0.22))
	u.diamond(p, radius * 0.48, tint.lightened(0.52))


# Unit-size heraldry in a 36 px local coordinate system, independent of font glyphs.
func _mark(u, p: Vector2, action: String, color: Color, scale := 1.0) -> void:
	u.draw_set_transform(p, 0, Vector2.ONE * scale)
	match action:
		Battle.ATTACK:
			for side in [-1, 1]:
				u.draw_set_transform(p, side * PI * 0.25, Vector2.ONE * scale)
				u.draw_colored_polygon([Vector2(0,-23),Vector2(3,-16),Vector2(3,8),Vector2(-3,8),Vector2(-3,-16)], color)
				u.draw_line(Vector2(0,-15), Vector2(0,7), color.darkened(0.45), 1.5)
				u.draw_line(Vector2(-8,9), Vector2(8,9), color, 3)
				u.draw_line(Vector2(0,10), Vector2(0,17), color, 3)
				u.diamond(Vector2(0,18), 3, color)
		Battle.HOLD:
			var shield := PackedVector2Array([Vector2(0,-18),Vector2(16,-12),Vector2(13,5),
				Vector2(8,13),Vector2(0,19),Vector2(-8,13),Vector2(-13,5),Vector2(-16,-12),Vector2(0,-18)])
			u.draw_colored_polygon(shield.slice(0,8), color.darkened(0.65))
			u.draw_polyline(shield, color, 2.5, true)
			u.draw_line(Vector2(0,-12),Vector2(0,12),color,2.5)
			u.draw_line(Vector2(-10,-4),Vector2(10,-4),color,2.5)
		"flag":
			u.draw_line(Vector2(-10,-16), Vector2(-10,17), color, 3)
			u.diamond(Vector2(-10,-17), 4, color)
			u.draw_colored_polygon([Vector2(-7,-14),Vector2(1,-16),Vector2(10,-11),Vector2(18,-12),
				Vector2(13,-4),Vector2(17,4),Vector2(9,5),Vector2(0,1),Vector2(-7,3)], color)
			u.diamond(Vector2(4,-6), 4, color.darkened(0.6))
			u.draw_line(Vector2(-17,17),Vector2(-3,17),color,2)
		Battle.RETREAT:
			u.draw_arc(Vector2(4,3), 11, -PI * 0.5, PI * 0.5, 18, color, 5, true)
			u.draw_line(Vector2(4,14),Vector2(-8,14),color,5)
			u.draw_line(Vector2(5,-8),Vector2(-9,-8),color,5)
			u.draw_colored_polygon([Vector2(-19,-8), Vector2(-5,-18), Vector2(-5,2)], color)
		"transfer":
			for d in [-1, 1]:
				u.draw_line(Vector2(-16*d,-6*d),Vector2(12*d,-6*d),color,4)
				u.draw_colored_polygon([Vector2(20*d,-6*d),Vector2(9*d,-14*d),Vector2(9*d,2*d)],color)
		"skull":
			u.draw_circle(Vector2(0,-4), 15, color, true, -1, true)
			u.draw_rect(Rect2(-9,2,18,13), color)
			for side in [-1,1]:
				u.draw_circle(Vector2(side*6,-3), 4.5, BLACK)
				u.draw_line(Vector2(side*3,10),Vector2(side*3,16),BLACK,2)
				u.draw_colored_polygon([Vector2(11*side,-11), Vector2(21*side,-19),
					Vector2(18*side,-7),Vector2(11*side,-2)],color)
			u.draw_colored_polygon([Vector2(0,1),Vector2(3,7),Vector2(-3,7)],BLACK)
		"pause":
			for side in [-1,1]:
				u.draw_rect(Rect2(7*side-3,-12,6,24),color)
		"menu":
			for y in [-9,0,9]:
				u.draw_line(Vector2(-13,y),Vector2(13,y),color,3)
		"mute", "silent":
			u.draw_colored_polygon([Vector2(-15,-5),Vector2(-9,-5),Vector2(0,-13),
				Vector2(0,13),Vector2(-9,5),Vector2(-15,5)],color)
			if action == "mute":
				for radius in [8,14]:
					u.draw_arc(Vector2.ZERO,radius,-0.83,0.83,18,color,2.5,true)
			else:
				for side in [-1,1]:
					u.draw_line(Vector2(4,side*6),Vector2(16,-side*6),color,3)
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
		u.draw_line(Vector2(x,y),Vector2(end,y),STEEL,5)
		for k in 11:
			var tick := Vector2(x + span * k / 10, y)
			var h := 6 if k % 5 == 0 else 3
			u.draw_line(tick - Vector2(0,h),tick + Vector2(0,h),BRONZE,1.5)
		var a := x + span * clampf(inverse_lerp(C.GATE_X, C.CAMP_X, line.front_x),0,1)
		var b := x + span * clampf(inverse_lerp(C.GATE_X, C.CAMP_X, enemy[i]),0,1)
		var contact: bool = line.count > 0 and is_finite(enemy[i]) and absf(a - b) < 16
		if line.count > 0:
			u.draw_line(Vector2(x,y),Vector2(a,y),CYAN,3)
			var p := Vector2(a, y - 7 if contact else y)
			u.glow(p, 34, Color(CYAN,0.66))
			u.draw_circle(p, 8, BLACK)
			u.draw_circle(p, 6, CYAN)
			u.draw_circle(p, 2.5, Color.WHITE)
		if is_finite(enemy[i]):
			u.draw_line(Vector2(b,y),Vector2(end,y),CRIMSON,3)
			var p := Vector2(b, y + 7 if contact else y)
			u.glow(p, 36, Color(CRIMSON,0.67))
			_gem(u, p, 7, CRIMSON)


func _top(u, v: Dictionary, w: float) -> void:
	u.draw_rect(Rect2(0,0,w,74), Color("070d18fa"))
	u.draw_rect(Rect2(0,70,w,4),Color("423329"))
	u.draw_line(Vector2(0,70),Vector2(w,70),BRONZE,1.5)
	var secs := floori(v.tick * C.STEP)
	u.label("雾谷 · 普通波" if v.window_open else "尾段清场", 76, 20, 19, RIM, true)
	u.label("%02d:%02d / 01:00" % [floori(secs / 60.0), secs % 60], 76, 48)
	_bar(u, 156, 171, "城门", v.city.gate_hp, C.GATE_HP, FLAME)
	_bar(u, w - 441, 171, "敌大营", v.camp_hp, C.CAMP_HP, CRIMSON)
	var fire := Vector2(363,36)
	var skull := Vector2(w - 478,36)
	for p in [fire, skull]:
		var tint := FLAME if p == fire else CRIMSON
		u.glow(p, 86, Color(tint,0.36))
		u.draw_circle(p,25,BLACK)
		u.draw_arc(p,25,0,TAU,36,BRONZE,2,true)
		u.diamond(p + Vector2(0,25),4,RIM)
	u.icon("soul", fire, 36)
	_mark(u, skull, "skull", CRIMSON, 0.95)
	_fronts(u, v, fire.x + 62, skull.x - 37)
	for i in 4:
		var key: String = ["speed","pause","mute","help"][i]
		var r := Rect2(w - 257 + i * 63, 10, 56, 51)
		var active: bool = [u.speed == 2,v.paused,u.sound.muted,legend][i]
		var tint: Color = CYAN if active else RIM
		u.regions[key] = r
		_plate(u, r, SLATE.lightened(0.09) if r.has_point(u.pointer) else SLATE, tint)
		if i == 0:
			u.label("%d×" % u.speed, r.get_center().x, 35, 22, tint)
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
		u.draw_line(Vector2(0,TRAY_Y+i*3), Vector2(w,TRAY_Y+i*3), [BRONZE,BLACK,STEEL][i], 2)
	u.draw_line(Vector2(0,715),Vector2(w,715),BRONZE,2)
	var extra := w - 1280
	var mana_end := 238 + extra * 0.17
	var deck_end := 778 + extra * 0.63
	for x in [mana_end,deck_end]:
		u.draw_line(Vector2(x,588),Vector2(x,712),BLACK,5)
		u.draw_line(Vector2(x,588),Vector2(x,712),BRONZE,1)
		for y in [588,650,712]:
			_gem(u, Vector2(x,y),5,RIM)
	_mana(u, v, mana_end)
	var step := (deck_end - mana_end - 12) * 0.5
	for i in 2:
		_card(u, v, Rect2(mana_end + 11 + i * step, 593, step - 10, 115), i)
	_commands(u, v, deck_end+13, w-deck_end-26)


func _liquid(u, p: Vector2, fraction: float, tint: Color) -> void:
	# A circular segment capped by a horizontal meniscus. Full and empty need no fan.
	const R := 42.0
	if fraction >= 1:
		u.draw_circle(p, R, tint, true, -1, true)
	elif fraction > 0:
		var angle := acos(1 - 2 * fraction)
		var arc := PackedVector2Array()
		for i in 49:
			arc.append(p + Vector2.from_angle(PI/2 - angle + 2 * angle * i / 48) * R)
		u.draw_colored_polygon(arc, tint)
		u.draw_line(arc[0], arc[-1], tint.lightened(0.45), 2, true)


func _mana(u, v: Dictionary, w: float) -> void:
	var p := Vector2(65 + (w-238)*0.25, 650)
	var cap := float(v.city.mana_cap)
	u.glow(p, 173, Color("478dc45e"))
	for side in [-1,1]:
		var d := float(side)
		u.draw_colored_polygon([p + Vector2(24*d,-34),p + Vector2(53*d,-57),
			p + Vector2(47*d,-25),p + Vector2(59*d,-33),p + Vector2(47*d,10),
			p + Vector2(45*d,35),p + Vector2(23*d,46)],BRONZE)
		u.draw_line(p + Vector2(52*d,-52), p + Vector2(43*d,-25), RIM,2,true)
	for layer in [[53,BLACK],[51,BRONZE],[48,SLATE],[44,STEEL],[42,BLACK]]:
		u.draw_circle(p, layer[0], layer[1], true, -1, true)
	if v.reserved > 0:
		_liquid(u, p, v.city.mana / cap, VIOLET)
	_liquid(u, p, v.available_mana / cap, Color("117ba4"))
	if v.available_mana > 0:
		u.glow(p + Vector2(0,23), 66, Color("46e8ff89"))
		for i in 6:
			var bubble := p + Vector2(sin(i*11.0)*24, 29 - fposmod(i*13 + v.tick*0.42,56))
			if bubble.y > p.y + 42 - 84*v.available_mana/cap:
				u.draw_circle(bubble,1.5 + (i%2),Color("9df8ffd2"),true,-1,true)
	u.draw_arc(p,39,3.52,4.42,24,Color("bcefff85"),4,true)
	u.draw_arc(p,44,0.37,1.78,24,CYAN,2,true)
	for i in 8:
		var dir := Vector2.from_angle(i*PI/4)
		_gem(u,p + dir*50,6 if i%2 == 0 else 3, CYAN if i%2 == 0 else RIM)
	var x := (w + p.x + 46) * 0.5
	u.label("灵力",x,617,19,RIM,true)
	u.label("%d / %d" % [v.available_mana,v.city.mana_cap],x,650,25,u.ICE)
	if v.reserved:
		u.label("预留 %d" % v.reserved,x,684,18,Color("ccaff9"))
	else:
		u.draw_line(Vector2(x-33,684),Vector2(x+33,684),BRONZE)
		_gem(u,Vector2(x,684),5,CYAN)


func _card(u, v: Dictionary, r: Rect2, i: int) -> void:
	var b: Dictionary = v.city.barracks[i]
	var x := r.position.x
	var end := r.end.x
	if not b.card:
		_plate(u, r, BLACK, STEEL, 14)
		u.icon("tower", Vector2(x+51,650),76)
		u.draw_rect(Rect2(x+10,609,86,82),Color("050a12a9"))
		u.label("空营", r.get_center().x+35,650,20,u.MUTED,true)
		return
	var card: Dictionary = b.card
	var selected: bool = summon == card.id
	var key: String = "summon/" + card.id
	var ready: bool = u.battle.preview_summon(card.id,b.lane,C.NEAR_END).ok
	var tint: Color = CYAN if ready else STEEL
	var border: Color = RIM if selected else tint
	u.regions[key] = r
	if ready:
		u.glow(Vector2(x+58,650),175, Color(tint, 0.3))
	var fill := Color("153348") if selected else Color("101f30")
	if r.has_point(u.pointer) or u.pressed == key:
		fill = fill.lightened(0.08)
	_plate(u, r, fill, border, 12)
	if selected:
		_plate(u,r.grow(-4),fill,RIM,9)
	var portrait := Rect2(x + 14, 600, r.size.x * 0.55, 88)
	u.glow(portrait.get_center(), 142, Color(tint, 0.22))
	Actors.draw_portrait(u, card.kind, card.organs, portrait)
	var center := Vector2(end - r.size.x * 0.23, 642)
	var fee: Color = CYAN if ready else u.RED
	_gem(u, center, 32, fee)
	u.diamond(center, 27, Color("0b1a2b"))
	u.label(str(card.cost), center.x, center.y, 23, fee)
	var left := x + 15
	var ticks: int = maxi(0,b.next_tick - v.tick)
	var auto: bool = v.window_open and b.next_tick < v.wave.time_limit
	var length := end - left - 14
	u.draw_rect(Rect2(left,689,length,9),BLACK)
	if auto:
		var charge: float = length * (1.0 - float(ticks) / card.interval_ticks)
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
			u.draw_line(Vector2(r.position.x+10,628),Vector2(r.end.x-10,628),CYAN,2)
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
		u.draw_circle(counter,17,RIM,true,-1,true)
		u.draw_circle(counter,15,BLACK,true,-1,true)
		u.label(str(n),counter.x,counter.y,18,RIM)


func _transfer(u) -> void:
	var x: float = u.width - 558
	u.panel(Rect2(x, 279, 542, 290), u.PANEL, u.GOLD, true)
	u.label("%s → %s · 跨路调兵" % [u.LANES[lane], u.LANES[1-lane]], x+213, 317, 22, u.GOLD, true)
	u.button("cancel", Rect2(x+430, 296, 92, 42), "取消")
	var y := 352
	for key in RATIOS:
		var p: Dictionary = u.battle.preview_transfer(lane, key)
		var desc: String = "调走 %d 只 · 留下 %d 只 · 约 %.1fs 抵达" % [p.count, p.left, p.eta_sec] if p.ok else p.reason
		u.button("ratio/" + key, Rect2(x+21, y, 500, 57), "%s      %s" % [RATIOS[key], desc], "ice" if p.ok else "off", 19)
		y += 67


func _guidance(u) -> void:
	var hint: String = "控区落点" if mode == "summon" else u.LANES[lane] + "插旗"
	u.button("cancel", Rect2(u.width / 2 - 85, 81, 170, 42), hint + " · 取消", "ice")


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
		["跨路调兵", "选路后调走三分之一、半数或全部可调兵，到达后听新令。"],
		["普通波", "攻破敌大营，或守住城门满 60 秒并清掉余敌。"],
	]
	for i in rows.size():
		var p := Vector2(x - 339, 178 + i * 69)
		u.draw_line(Vector2(x - 372, p.y - 34), Vector2(x + 372, p.y - 34), STEEL)
		match i:
			0:
				for j in 3:
					_gem(u, p + Vector2(22 * (j - 1), 0), 9, [Color("7de9b6"), CYAN, Color("4884ff")][j])
			1:
				for j in 3:
					u.draw_rect(Rect2(p.x - 33 + 22 * j, p.y - 6, 22, 12),
						[Color("49f2be"), Color("12504e"), Color("59376e")][j])
				for j in 4:
					u.draw_line(p + Vector2(11 + 5*j, 5), p + Vector2(15 + 5*j, -5), Color("b088cc"), 2)
			2:
				for j in range(-2, 3):
					u.draw_set_transform(p + Vector2(12*j, 0), 0.0, Vector2(1, 0.5 if j%2 else 0.9))
					u.draw_arc(Vector2.ZERO, 9, 0, TAU, 24, CYAN if j%2 else RIM, 3, true)
				u.draw_set_transform(Vector2.ZERO)
			3: _mark(u, p, "transfer", CYAN)
			4:
				_mark(u, p + Vector2(-17, 0), Battle.ATTACK, RIM, 0.78)
				_mark(u, p + Vector2(17, 0), Battle.HOLD, CYAN, 0.78)
		u.label(rows[i][0], x - 284, p.y, 19, u.ICE, true, true)
		u.label(rows[i][1], x - 165, p.y, 17, u.CREAM, false, true)
	var cards := []
	for slot in u.view.city.barracks:
		if slot.card:
			var c: Dictionary = slot.card
			cards.append("%s · %s  %d只 / %.1f秒" % [u.LANES[slot.lane], c.name, c.batch, c.interval_sec])
	u.label("菱形为召唤费用，蓝条为自动出兵进度", x, 509, 17, u.MUTED)
	u.label("      ".join(cards), x, 541, 19, u.ICE)
	u.button("dismiss", Rect2(x - 112, 575, 224, 50), "返回战场", "gold", 20)
	u.regions["legend_panel"] = panel


func _pause(u) -> void:
	u.regions.clear()
	u.draw_rect(Rect2(0, 0, u.width, 720), Color("030916ad"))
	var x: float = u.width / 2
	u.panel(Rect2(x - 236, 95, 472, 530), u.PANEL, u.GOLD, true)
	u.label("战局暂停", x, 152, 34, u.GOLD, true)
	u.label("时间冻结 · 观察时可下令", x, 204, 18, u.MUTED)
	var y := 245
	var actions := {"resume": "继续战斗", "observe": "观察战场并下令", "restart": "保存并重开", "prep": "返回整备改缝法", "reset": "重置初始阵容"}
	for key in actions:
		u.button(key, Rect2(x - 172, y, 344, 54), actions[key], "gold" if key == "resume" else "", 21)
		y += 70


func result(u) -> void:
	var v: Dictionary = u.view
	var s: Dictionary = v.summary
	var x: float = u.width / 2
	var accent: Color = u.RED if s.result == Battle.DEFEAT else u.GOLD
	u.glow(Vector2(x, 110), 580, Color(accent, 0.12))
	u.label("雾谷 · 声东击西", x, 50, 21, u.CREAM)
	u.label(TITLES[s.result], x, 113, 44, accent, true)
	var active := 0
	var total := 0
	for batch in v.batches:
		if batch.source != "enemy":
			total += batch.count
			active += int(batch.source == "active")
	_column(u, x - 397, "战局复盘", [
		["耗时", "%.2f 秒" % (s.tick * C.STEP)], ["城门余血", str(s.gate_hp)],
		["敌大营余血", str(s.camp_hp)], ["敌军击杀", str(s.kills)],
		["取消出兵", str(s.cancelled_enemies)], ["敌军撤离", str(s.withdrawn)]])
	u.panel(Rect2(x - 181, 179, 362, 395), u.PANEL, u.EDGE, true)
	u.label("出战编组", x, 223, 25, u.GOLD, true)
	for i in 2:
		var b: Dictionary = v.city.barracks[i]
		var cx := x - 81 + 162 * i
		if b.card:
			Actors.draw_portrait(u, b.card.kind, b.card.organs, Rect2(cx - 74, 267, 148, 140))
		u.label(b.card.name if b.card else "空营", cx, 434, 20, u.CREAM, true)
		u.label("%d 营 · %s" % [i + 1, u.LANES[b.lane]], cx, 469, 18, u.MUTED)
	u.label("出兵 %d 只 · 消耗 %d 灵" % [total, s.mana_spent], x, 514, 19, u.ICE)
	u.label("自动 %d 批 · 增援 %d 批" % [s.auto_batches, active], x, 544, 18, u.MUTED)
	var r: Dictionary = s.recycle
	var rows := [["失守无回收", "+0 灵"]]
	if r:
		rows = [["幸存原兵", "%d 只" % r.eligible], ["理论回收", "%.2f" % r.theoretical],
			["上限截断", "%.2f" % r.cap_loss], ["储满溢出", "%.2f" % r.overflow],
			["向下取整损失", "%.2f" % r.rounding], ["实际入账", "+%d 灵" % r.received]]
	_column(u, x + 397, "灵魂回收账单", rows)
	u.button("prep", Rect2(x - 418, 612, 395, 66), "返回整备换编组对比", "", 22)
	u.button("again", Rect2(x + 23, 612, 395, 66), "同阵容再战一次", "gold", 24)


func _column(u, x: float, heading: String, rows: Array) -> void:
	u.panel(Rect2(x - 181, 179, 362, 395), u.PANEL, u.EDGE, true)
	u.label(heading, x, 223, 25, u.GOLD, true)
	var y := 288
	for row in rows:
		u.draw_line(Vector2(x - 141, y - 23), Vector2(x + 141, y - 23), u.EDGE)
		u.label(row[0], x - 137, y, 19, u.MUTED, false, true)
		u.label(row[1], x + 87, y, 21, u.ICE if row[0] == "实际入账" else u.CREAM)
		y += 49
