extends RefCounted
const Actors = preload("res://army/view/army_actors.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")
const Waves = preload("res://army/data/waves.gd")
const C = preload("res://army/data/config.gd")
const W := 364
const F := 484
var wave := Waves.fog()
var base := ""
var mat := ""
var modal := ""
var detail := ""


func back() -> bool:
	if modal != "":
		modal = ""
	elif base != "" or mat != "":
		base = ""
		mat = ""
	else:
		return false
	return true


func act(u, key: String) -> bool:
	var s: Dictionary = u.prep
	var parts := key.split("/")
	var id := parts[1] if parts.size() > 1 else ""
	match parts[0]:
		"scout": modal = "scout"
		"close", "cancel": back()
		"lane": return Forge.set_main_lane(s, int(id), int(parts[2]))
		"assign":
			modal = ""
			return Forge.assign(s, int(id), detail)
		"take": return Forge.assign(s, int(id), "")
		"info":
			detail = id
			modal = "info"
		"detach":
			var detached := Forge.detach(s, detail, id)
			if not detached.ok:
				u.tell(detached.reason)
				return false
			modal = ""
			base = ""
			mat = ""
			return true
		"select":
			modal = ""
			if s.materials.has(id):
				mat = id
			elif base == id:
				base = ""
			elif mat == id:
				mat = ""
			elif base == "":
				base = id
			else:
				mat = id
		"fill0", "fill1":
			modal = key
		"choose":
			if modal == "fill0":
				base = id
			else:
				mat = id
			modal = ""
		"preview":
			for card in s.cards:
				if base == "" and card != mat:
					base = card
				elif mat == "" and card != base:
					mat = card
			if mat == "" and not s.materials.is_empty():
				mat = s.materials.keys()[0]
		"swap":
			var old := base
			base = mat
			mat = old
		"fuse":
			var p := Forge.fuse(s, base, mat)
			if not p.ok:
				u.tell(p.reason)
				return false
			u.sound.play("forge")
			u.tell("缝魂完成 · " + p.after.name)
			base = ""
			mat = ""
			return true
	return false


func draw(u) -> void:
	var mid: float = u.width / 2
	var left := (mid - F / 2 - W) / 2
	var right: float = u.width - left - W
	u.draw_rect(Rect2(0, 0, u.width, 88), Color("071426ed"))
	u.draw_line(Vector2(0, 87), Vector2(u.width, 87), u.GOLD)
	u.icon("tower", Vector2(left + 32, 43), 74)
	u.label(wave.name, left + 78, 30, 30, u.CREAM, true, true)
	u.label("普通波 · 破营或守满清场", left + 78, 64, 18, u.MUTED, false, true)
	u.diamond(Vector2(mid - 180, 44), 10, u.GOLD)
	u.label("金币  %d" % u.prep.gold, mid - 124, 43, 21, u.GOLD)
	u.icon("soul", Vector2(mid - 22, 43), 40)
	u.label("灵力  %d / %d" % [u.prep.mana, u.prep.mana_cap], mid + 70, 43, 21, u.ICE)
	u.button("reset", Rect2(right, 20, 148, 48), "重置初始阵容")
	u.button("start", Rect2(right + 162, 13, 202, 62), "开始交战", "gold", 25)
	for x in [left, right]:
		u.panel(Rect2(x, 104, W, 600), u.PANEL, u.EDGE, true)
	_heading(u, left + W / 2, "兵营编组")
	_heading(u, right + W / 2, "战前侦察")
	_barracks(u, left)
	_forge(u, mid)
	_scout(u, right + W / 2)
	if modal != "":
		u.regions.clear()
		u.draw_rect(Rect2(0, 0, u.width, 720), Color("030919cf"))
		if modal == "scout":
			_plan(u, mid)
		elif modal.begins_with("fill"):
			_choices(u, mid)
		else:
			_details(u, mid)


func _heading(u, x: float, title: String) -> void:
	for sign_x in [-1, 1]:
		u.draw_line(Vector2(x + 72 * sign_x, 138), Vector2(x + 144 * sign_x, 138), u.EDGE)
		u.diamond(Vector2(x + 72 * sign_x, 138), 4, u.GOLD)
	u.label(title, x, 137, 26, u.GOLD, true)


func _barracks(u, x: float) -> void:
	var s: Dictionary = u.prep
	for i in 2:
		var b: Dictionary = s.barracks[i]
		var y := 166 + i * 206
		u.panel(Rect2(x + 15, y, W - 30, 196), u.INK, u.EDGE)
		var id: String = b.card_id
		if id == "":
			u.label("%d 号营 · 空营" % (i + 1), x + W / 2, y + 52, 22, u.MUTED, true)
			u.label("不自动出兵 · 点库存卡编入", x + W / 2, y + 98, 18, u.MUTED)
		else:
			var card := Units.resolve_card(s.cards[id], s.mana_cap)
			u.face(card, x + 78, y + 72, 100)
			u.regions["info/" + id] = Rect2(x + 22, y + 4, 112, 135)
			u.label("%d 号营 · %s" % [i + 1, card.name], x + 141, y + 24, 21, u.CREAM, true, true)
			u.label("%d 只/批   %.1f 秒   %d 灵" % [card.batch, card.interval_sec, card.cost],
				x + 141, y + 61, 18, u.MUTED, false, true)
			var role := "主体" if base == id else ("副材" if mat == id else "")
			u.button("select/" + id, Rect2(x + 141, y + 88, 192, 42), "选作" + role if role else "放入工坊", "ice" if role else "")
			u.button("take/%d" % i, Rect2(x + 214, y + 142, 119, 42), "取回库存")
		for j in 2:
			u.button("lane/%d/%d" % [i, j], Rect2(x + 28 + j * 89, y + 142, 82, 42),
				u.LANES[j], "ice" if b.lane == j else "")
	u.label("库存与闲置器官", x + W / 2, 601, 20, u.GOLD, true)
	var items: Array = s.materials.keys()
	for id in s.cards:
		if Forge.slot_of(s, id) < 0:
			items.append(id)
	if items.is_empty():
		u.label("暂无库存 · 点卡面查看详情", x + W / 2, 653, 18, u.MUTED)
	for i in items.size():
		var id: String = items[i]
		var title: String = Units.resolve_card(s.cards[id]).name if id in s.cards else Organs.DEFS[s.materials[id].organ].name
		u.button("info/" + id, Rect2(x + 24 + i * 161, 630, 154, 48), title, "ice")


func _forge(u, x: float) -> void:
	var s: Dictionary = u.prep
	u.panel(Rect2(x - F / 2, 104, F, 600), Color("0a1c31f2"), Color("628fa7"), true)
	_heading(u, x, "缝魂工坊")
	u.glow(Vector2(x, 280), 410, Color("51b7d832"))
	for radius in [52, 81, 116]:
		u.draw_arc(Vector2(x, 269), radius, 0, TAU, 100, Color("709daf47"), 1.5, true)
	for i in 2:
		var id: String = [base, mat][i]
		var cx := x + (-136 if i == 0 else 136)
		u.label("主体 · 保留形态" if i == 0 else "副材 · 牺牲移植", cx, 180, 18, u.ICE if i == 0 else u.GOLD)
		if id in s.cards:
			var card := Units.resolve_card(s.cards[id], s.mana_cap)
			u.face(card, cx, 266, 104)
			u.label(card.name, cx, 350, 19, u.CREAM)
		elif id in s.materials:
			var organ: String = s.materials[id].organ
			u.icon(organ, Vector2(cx, 267), 95)
			u.label(Organs.DEFS[organ].name, cx, 350)
		else:
			var rect := Rect2(cx - 53, 201, 106, 132)
			u.panel(rect, Color("102439"), u.EDGE, true)
			u.label("+", cx, 261, 43, u.ICE, true)
			u.label("点选兵种" if i == 0 else "兵种或器官", cx, 350, 18, u.MUTED)
			if s.cards.size() + s.materials.size() >= 2:
				u.regions["fill%d" % i] = rect
	u.button("swap", Rect2(x - 58, 243, 116, 50), "⇄ 交换", "ice" if base and mat in s.cards else "off", 20)
	var recipe := Forge.preview_fusion(s, base, mat)
	var possible: bool = s.cards.size() + s.materials.size() >= 2
	u.panel(Rect2(x - 222, 377, 444, 236), Color("081627dc"), u.EDGE)
	if recipe.ok:
		_comparison(u, x, recipe)
	elif possible:
		u.glow(Vector2(x, 450), 216, Color("5bbfda55"))
		u.icon("soul", Vector2(x, 444), 94)
		u.label("缝合两魂，继承器官", x, 513, 23, u.ICE, true)
		u.label("主体保留容量与批量，副材离营消耗", x, 552, 18, u.CREAM)
		u.label("先预览两种缝法，再决定是否合成", x, 583, 18, u.MUTED)
	else:
		var product := Units.resolve_card(s.cards.values()[0], s.mana_cap)
		u.face(product, x - 120, 494, 134)
		u.label(product.name, x + 76, 423, 25, u.ICE, true)
		for i in product.organs.size():
			u.label(Organs.DEFS[product.organs[i]].effect, x + 76, 470 + i * 32)
		u.label("点左侧卡面可拆卸", x + 76, 566, 18, u.MUTED)
	u.button("cancel", Rect2(x - 222, 630, 132, 54), "取消", "" if base or mat else "off")
	u.button("fuse" if recipe.ok else "preview", Rect2(x - 78, 630, 300, 54),
		"确认缝魂" if recipe.ok else ("预览缝魂" if possible else "已完成缝魂"), "ice" if possible else "off", 22)


func _comparison(u, x: float, p: Dictionary) -> void:
	var a: Dictionary = p.after
	var b: Dictionary = p.before
	u.face(a, x - 152, 474, 118)
	u.label(a.name, x + 55, 404, 24, u.ICE, true)
	for organ in a.organs:
		if organ not in b.organs:
			u.label("继承 · " + Organs.DEFS[organ].effect, x + 55, 438, 18, u.ICE)
	u.label("每批 %d → %d 只    %.1f → %.1f 秒" % [b.batch, a.batch, b.interval_sec, a.interval_sec], x + 55, 472)
	u.label("增援 %d → %d 灵" % [b.cost, a.cost] + (" · 超灵力上限" if a.over_mana_cap else ""),
		x + 55, 505, 18, u.RED if a.over_mana_cap else u.CREAM)
	u.label("负荷 %d/%d → %d/%d" % [b.load, b.capacity, a.load, a.capacity] + (" · 超载" if a.overload else ""),
		x + 55, 538, 18, u.RED if a.overload else u.CREAM)
	var loss: String = "失去" + p.lost.name if p.lost else "消耗闲置器官"
	if p.empty_slot >= 0:
		loss += "  ·  %d 号营将变空" % (p.empty_slot + 1)
	u.label(loss, x, 583, 19, u.GOLD)


func _scout(u, x: float) -> void:
	u.panel(Rect2(x - 164, 166, 328, 117), u.INK, u.EDGE)
	u.icon("shield", Vector2(x - 119, 199), 48)
	u.label("守满 60 秒并清场", x + 22, 198, 21, u.CREAM, true)
	u.icon("tower", Vector2(x - 119, 251), 48)
	u.label("或提前攻破敌大营", x + 22, 250, 21, u.GOLD, true)
	for lane in 2:
		var y := 316 + lane * 142
		var color: Color = u.GOLD if lane == 0 else u.RED
		Actors.draw_portrait(u, "bone_guard" if lane == 0 else "wolf", [], Rect2(x - 164, y - 24, 76, 70))
		u.label("上路 · 先压" if lane == 0 else "下路 · 突袭", x + 12, y, 22, color, true)
		u.label("骨兵、重甲与弓手牵制" if lane == 0 else "32 秒起疾狼高速突袭", x + 14, y + 35, 18, u.CREAM)
		var bins := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
		for row in wave.plan:
			if row.lane == lane:
				bins[floori(row.plan_tick * C.STEP / 5)] += row.count
		for i in bins.size():
			var h: int = 4 + bins[i] * 6
			u.draw_rect(Rect2(x - 148 + i * 25, y + 89 - h, 21, h), color if bins[i] else u.EDGE)
		for i in 3:
			u.label(["0 秒", "30 秒", "60 秒"][i], x - 128 + i * 128, y + 109, 18, u.MUTED)
	u.button("scout", Rect2(x - 152, 622, 304, 56), "展开波次明细", "", 20)


func _plan(u, x: float) -> void:
	u.panel(Rect2(x - 380, 48, 760, 624), u.PANEL, u.GOLD, true)
	u.label("雾谷 · 敌军出兵计划", x, 99, 29, u.GOLD, true)
	u.label("共 %d 只 · 压制敌兵营可推迟该路出兵" % wave.enemy_count, x, 145, 19, u.MUTED)
	for lane in 2:
		var cx := x - 174 + lane * 348
		u.label(u.LANES[lane], cx, 202, 23, u.ICE if lane == 0 else u.RED, true)
		var y := 249
		for row in wave.plan:
			if row.lane == lane:
				u.panel(Rect2(cx - 156, y - 19, 312, 38), u.INK, u.EDGE)
				u.label("%02d 秒" % (row.plan_tick * C.STEP), cx - 100, y)
				Actors.draw_portrait(u, row.kind, [], Rect2(cx - 62, y - 18, 42, 36))
				u.label(Units.DEFS[row.kind].name, cx + 18, y)
				u.label("× %d" % row.count, cx + 105, y, 19, u.GOLD)
				y += 43
	u.button("close", Rect2(x - 132, 594, 264, 51), "返回整备", "gold", 21)


func _choices(u, x: float) -> void:
	var s: Dictionary = u.prep
	var options: Array = s.cards.keys()
	var primary := modal == "fill0"
	if not primary:
		options.append_array(s.materials.keys())
	options.erase(mat if primary else base)
	u.panel(Rect2(x - 273, 130, 546, 460), u.PANEL, u.GOLD, true)
	u.label("选择主体 · 保留形态与容量" if primary else "选择副材 · 消耗并移植器官", x, 183, 24, u.GOLD, true)
	for i in options.size():
		var id: String = options[i]
		var cx := x + (i - (options.size() - 1) * 0.5) * 212
		var title: String
		if id in s.cards:
			var card := Units.resolve_card(s.cards[id], s.mana_cap)
			u.face(card, cx, 318, 133)
			title = card.name
		else:
			var organ: String = s.materials[id].organ
			u.icon(organ, Vector2(cx, 318), 119)
			title = Organs.DEFS[organ].name
		u.button("choose/" + id, Rect2(cx - 87, 420, 174, 46), title, "ice")
		u.regions["choose/" + id] = Rect2(cx - 87, 225, 174, 241)
	u.button("close", Rect2(x - 100, 500, 200, 52), "取消")


func _details(u, x: float) -> void:
	var s: Dictionary = u.prep
	u.panel(Rect2(x - 296, 115, 592, 490), u.PANEL, u.GOLD, true)
	if detail in s.cards:
		var c := Units.resolve_card(s.cards[detail], s.mana_cap)
		u.face(c, x - 165, 283, 169)
		u.label(c.name, x + 90, 176, 26, u.GOLD, true)
		u.label("生命 %d   攻击 %d   射程 %d" % [c.hp, c.damage, c.reach], x + 90, 227)
		u.label("稳定 %d 秒   负荷 %d/%d" % [c.stable_ticks * C.STEP, c.load, c.capacity], x + 90, 263)
		for i in c.organs.size():
			var org: Dictionary = Organs.DEFS[c.organs[i]]
			u.label(org.name + " · " + org.effect, x + 90, 312 + i * 40, 18, u.ICE)
		if c.organs.size() > 1 and Forge.slot_of(s, detail) >= 0:
			u.button("detach/" + c.organs[1], Rect2(x - 220, 424, 440, 52), "拆卸移植器官 · %d 灵" % C.REMOVE_COST)
		if Forge.slot_of(s, detail) < 0:
			for i in 2:
				u.button("assign/%d" % i, Rect2(x - 219 + i * 225, 409, 213, 46), "编入 %d 号营" % (i + 1))
	else:
		var part: Dictionary = Organs.DEFS[s.materials[detail].organ]
		u.label(part.name, x, 197, 29, u.GOLD, true)
		u.icon(s.materials[detail].organ, Vector2(x, 305), 134)
		u.label(part.effect, x, 415, 22, u.ICE)
	u.button("close", Rect2(x - 225, 511, 194, 54), "返回")
	u.button("select/" + detail, Rect2(x - 12, 511, 238, 54), "放入工坊", "ice")
