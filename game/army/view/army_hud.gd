extends RefCounted
const C = preload("res://army/data/config.gd")
const Battle = preload("res://army/sim/army_battle.gd")
const Units = preload("res://army/data/units.gd")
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
	var parts := key.split("/")
	var id := parts[1] if parts.size() > 1 else ""
	match parts[0]:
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
					u.tell("%s增援 · 预留 %d 灵 · 引导 %.1f 秒" % [u.LANES[target], p.cost, p.channel_ticks * C.STEP])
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
	u.panel(Rect2(10, 593, w - 20, 117), Color("09182bf7"), u.EDGE, true)
	for i in 2:
		_card(u, v, w - 552 + i * 265, i)
	if lane >= 0:
		_commands(u, v)
	else:
		u.icon("flag", Vector2(64, 651), 62)
		u.label("分路指挥", 106, 631, 22, u.GOLD, true, true)
		u.label("点路线徽章或路面下令，点右侧兵种增援", 106, 670, 18, u.MUTED, false, true)
	if mode == "transfer":
		_transfer(u)
	elif mode != "":
		_guidance(u)
	if menu:
		_pause(u)


func _bar(u, x: float, w: float, title: String, value: int, cap: int, tint: Color, held := 0) -> void:
	u.label(title, x, 25, 18, tint, false, true)
	var text := "%d / %d" % [value, cap]
	if held:
		text += "  +预留 %d" % held
	u.label(text, x + w - u.SANS.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 25, 18, u.CREAM, false, true)
	u.panel(Rect2(x, 44, w, 16), u.INK, u.EDGE)
	var px := (w - 6) / cap
	u.draw_rect(Rect2(x + 3, 47, px * maxi(0, value), 10), tint)
	if held > 0:
		var start := x + 3 + px * value
		u.draw_rect(Rect2(start, 47, px * held, 10), Color("235069"))
		for i in range(0, floori(px * held) - 5, 7):
			u.draw_line(Vector2(start + i, 57), Vector2(start + i + 5, 47), tint, 2)


func _top(u, v: Dictionary, w: float) -> void:
	u.draw_rect(Rect2(0, 0, w, 74), Color("061224f5"))
	u.draw_line(Vector2(0, 73), Vector2(w, 73), u.EDGE, 2)
	var secs := floori(v.tick * C.STEP)
	u.label("雾谷 · 普通波" if v.window_open else "尾段清场", 89, 21, 20, u.GOLD, true)
	u.label("%02d:%02d / 01:00" % [floori(secs / 60.0), secs % 60], 89, 51)
	_bar(u, 184, 190, "城门", v.city.gate_hp, C.GATE_HP, Color("ffb566"))
	_bar(u, (w - 46) / 2 - 150, 300, "灵力", v.available_mana, v.city.mana_cap, u.ICE, v.reserved)
	_bar(u, w - 475, 195, "敌大营", v.camp_hp, C.CAMP_HP, u.RED)
	u.button("speed", Rect2(w - 258, 13, 65, 48), "%d×" % u.speed, "ice" if u.speed == 2 else "", 21)
	u.button("pause", Rect2(w - 184, 13, 81, 48), "菜单" if v.paused else "暂停")
	u.button("mute", Rect2(w - 94, 13, 81, 48), "开声" if u.sound.muted else "静音")
	if v.paused and not menu:
		u.button("resume", Rect2(w - 280, 531, 256, 50), "暂停中 · 继续战斗", "gold", 19)


func _badge(u, v: Dictionary, i: int) -> void:
	var line: Dictionary = v.lanes[i]
	var y := 112 + i * 210
	var r := Rect2(12, y, 157, 91)
	var tint: Color = u.ICE if lane == i else u.CREAM
	u.panel(r, Color("081629eb"), tint if lane == i else u.EDGE)
	u.regions["lane/%d" % i] = r
	u.label("%s   %d 只" % [u.LANES[i], line.count], 91, y + 18, 19, tint, true)
	var p := Vector2(55, y + 46)
	if line.command == Battle.HOLD:
		u.draw_polyline(PackedVector2Array([p + Vector2(-9,-8),p + Vector2(9,-8),p + Vector2(8,3),p + Vector2(0,10),p + Vector2(-8,3),p + Vector2(-9,-8)]), tint, 2)
	else:
		var d := 1 if line.command == Battle.ATTACK else -1
		for offset in [-5, 4]:
			u.draw_polyline(PackedVector2Array([p + Vector2(offset - d * 4,-7),p + Vector2(offset + d * 4,0),p + Vector2(offset - d * 4,7)]), tint, 3)
	u.label(ORDERS[line.command], 110, y + 46, 18, tint)
	var text := "敌营完好"
	if line.post_hp <= 0:
		text = "敌营已破"
	elif line.delay_ticks > 0 or line.post_hp < C.POST_HP:
		text = "累计压制 %.1fs" % (line.delay_ticks * C.STEP)
	u.label(text, 91, y + 73, 18, u.RED if line.post_hp > 0 else u.MUTED)


func _commands(u, v: Dictionary) -> void:
	var x := 34
	u.label(u.LANES[lane] + "指挥", x, 623, 21, u.GOLD, true, true)
	var pending := "敌军已全部出动"
	for row in v.wave.plan:
		if row.lane == lane and row.actual_tick < 0 and not row.cancelled:
			pending = "敌军下批  %s × %d   %.1f 秒后" % [Units.DEFS[row.kind].name, row.count, (row.due_tick - v.tick) * C.STEP]
			break
	u.label(pending, x + 146, 623, 18, u.MUTED, false, true)
	for action in [Battle.ATTACK, Battle.HOLD, "flag", Battle.RETREAT, "transfer"]:
		var title: String = ORDERS.get(action, "设守旗" if action == "flag" else "跨路调兵")
		var width := 138 if action == "transfer" else 114
		var active: bool = action == v.lanes[lane].command or action == mode
		u.button("command/" + action if action in ORDERS else action, Rect2(x, 647, width, 45), title, "ice" if active else "")
		x += width + 10


func _card(u, v: Dictionary, x: float, i: int) -> void:
	var b: Dictionary = v.city.barracks[i]
	var r := Rect2(x, 605, 255, 93)
	if not b.card:
		u.panel(r, u.INK, u.EDGE)
		u.label("%d 号营 · 空营" % (i + 1), x + 127, 652, 20, u.MUTED)
		return
	var card: Dictionary = b.card
	var selected: bool = summon == card.id
	u.panel(r, Color("17445c") if selected else Color("142b41"), u.ICE if selected else u.EDGE)
	u.regions["summon/" + card.id] = r
	u.face(card, x + 42, 652, 68)
	u.label("%d 营 · %s" % [i + 1, card.name], x + 84, 626, 19, u.CREAM, true, true)
	var ticks: int = maxi(0, b.next_tick - v.tick)
	var auto: bool = v.window_open and b.next_tick < v.wave.time_limit
	u.label("下批 %.1fs" % (ticks * C.STEP) if auto else "已停产", x + 84, 661, 18, u.MUTED, false, true)
	var tint: Color = u.ICE if v.available_mana >= card.cost and v.window_open else u.RED
	u.diamond(Vector2(x + 194, 661), 8, tint)
	u.label(str(card.cost), x + 223, 661, 20, tint)
	u.draw_rect(Rect2(x + 84, 683, 155, 5), u.INK)
	if auto:
		u.draw_rect(Rect2(x + 84, 683, 155 * (1.0 - float(ticks) / card.interval_ticks), 5), u.ICE)


func _transfer(u) -> void:
	u.panel(Rect2(184, 279, 542, 290), u.PANEL, u.GOLD, true)
	u.label("%s → %s · 跨路调兵" % [u.LANES[lane], u.LANES[1 - lane]], 397, 317, 22, u.GOLD, true)
	u.button("cancel", Rect2(614, 296, 92, 42), "取消")
	var y := 352
	for key in RATIOS:
		var p: Dictionary = u.battle.preview_transfer(lane, key)
		var desc: String = "调走 %d 只 · 留下 %d 只 · 约 %.1fs 抵达" % [p.count, p.left, p.eta_sec] if p.ok else p.reason
		u.button("ratio/" + key, Rect2(205, y, 500, 57), "%s      %s" % [RATIOS[key], desc], "ice" if p.ok else "off", 19)
		y += 67


func _guidance(u) -> void:
	var mid: float = u.width / 2
	var hint := "点%s己控区插旗并驻守 · 点空白取消" % u.LANES[maxi(0, lane)]
	if mode == "summon":
		hint = "点击上下路己方控制区召唤 · 城门即时 / 中段 2s / 远端 4s · 点空白取消"
	u.panel(Rect2(mid - 424, 82, 848, 46), u.INK, u.EDGE)
	u.label(hint, mid - 45, 105, 18, u.ICE)
	u.button("cancel", Rect2(mid + 333, 84, 88, 42), "取消")
	var target: int = u.pick(u.pointer)
	if mode == "summon" and target >= 0:
		var p: Dictionary = u.battle.preview_summon(summon, target, u.world_x(u.pointer))
		var info: String = "%s · %d 灵 · 引导 %.1fs · 预计 %.1fs 接敌 · 失控全退" % [u.LANES[target], p.cost, p.channel_ticks * C.STEP, p.eta_sec] if p.ok else p.reason
		u.panel(Rect2(mid - 288, 533, 576, 47), u.INK, u.EDGE)
		u.label(info, mid, 556, 18, u.CREAM if p.ok else u.RED)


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
			u.face(b.card, cx, 337, 112)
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
