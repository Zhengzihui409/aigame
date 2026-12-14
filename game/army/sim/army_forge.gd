extends RefCounted
## 只有整备期能改卡。cards 中未被任何营引用的实例即库存。
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")


static func initial_state() -> Dictionary:
	return {"phase": "prep", "next_id": 3, "mana": C.START_MANA, "mana_cap": C.MANA_CAP,
		"gold": 0, "gate_hp": C.GATE_HP, "materials": {},
		"cards": {"s1": Units.card("s1", "skeleton"), "p2": Units.card("p2", "spider")},
		"barracks": [{"card_id": "s1", "lane": 0, "next_tick": 0},
			{"card_id": "p2", "lane": 1, "next_tick": 0}]}


static func slot_of(state: Dictionary, id: String) -> int:
	for i in state.barracks.size():
		if state.barracks[i].card_id == id and not id.is_empty():
			return i
	return -1


static func assign(state: Dictionary, slot: int, id: String) -> bool:
	if state.phase != "prep" or slot < 0 or slot >= state.barracks.size():
		return false
	if id != "" and not state.cards.has(id):
		return false
	var old := slot_of(state, id)
	if old >= 0:
		state.barracks[old].card_id = ""
	state.barracks[slot].card_id = id
	return true


static func set_main_lane(state: Dictionary, slot: int, lane: int) -> bool:
	if state.phase != "prep" or slot < 0 or slot >= state.barracks.size() or lane not in [0, 1]:
		return false
	state.barracks[slot].lane = lane
	return true


static func _reject(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


static func preview_fusion(state: Dictionary, base_id: String, mat_id: String) -> Dictionary:
	if state.phase != "prep":
		return _reject("仅限整备")
	if base_id == mat_id:
		return _reject("同一实例")
	if not state.cards.has(base_id):
		return _reject("主体必须是兵种卡")
	var before := Units.resolve_card(state.cards[base_id], state.mana_cap)
	var lost := {}
	var incoming := {}
	if state.cards.has(mat_id):
		lost = Units.resolve_card(state.cards[mat_id], state.mana_cap)
		incoming = lost.sources
	elif state.materials.has(mat_id):
		var part: Dictionary = state.materials[mat_id]
		if not Organs.DEFS.has(part.organ):
			return _reject("未知器官")
		incoming[part.organ] = part.source
	else:
		return _reject("副材不存在")
	var product: Dictionary = state.cards[base_id].duplicate(true)
	product.id = "c%d" % state.next_id
	var conflicts := []
	for organ in incoming:
		if organ in before.organs:
			conflicts.append(str(organ))
		else:
			product.grafts[organ] = incoming[organ]
	if conflicts.size() == incoming.size():
		return _reject("重复器官")
	var after := Units.resolve_card(product, state.mana_cap)
	return {"ok": true, "reason": "", "conflicts": conflicts, "lost": lost,
		"empty_slot": slot_of(state, mat_id), "base_slot": slot_of(state, base_id),
		"before": before, "after": after, "product": product}


static func fuse(state: Dictionary, base_id: String, mat_id: String, discard_conflicts := false) -> Dictionary:
	var p := preview_fusion(state, base_id, mat_id)
	if not p.ok:
		return p
	if not p.conflicts.is_empty() and not discard_conflicts:
		return _reject("请先拆卸或确认放弃重复器官")
	if p.empty_slot >= 0:
		state.barracks[p.empty_slot].card_id = ""
	if p.base_slot >= 0:
		state.barracks[p.base_slot].card_id = p.product.id
	state.cards.erase(base_id)
	state.cards.erase(mat_id)
	state.materials.erase(mat_id)
	state.cards[p.product.id] = p.product.duplicate(true)
	state.next_id += 1
	return p


static func preview_detach(state: Dictionary, id: String, organ: String) -> Dictionary:
	if state.phase != "prep" or not state.cards.has(id):
		return _reject("仅可整备已有卡")
	var product: Dictionary = state.cards[id].duplicate(true)
	if not product.grafts.has(organ):
		return _reject("只能拆卸移植器官")
	if state.mana < C.REMOVE_COST:
		return _reject("灵力不足")
	var part := {"organ": organ, "source": product.grafts[organ]}
	product.grafts.erase(organ)
	return {"ok": true, "reason": "", "cost": C.REMOVE_COST, "product": product,
		"after": Units.resolve_card(product, state.mana_cap), "part": part, "id": "m%d" % state.next_id}


static func detach(state: Dictionary, id: String, organ: String) -> Dictionary:
	var p := preview_detach(state, id, organ)
	if p.ok:
		state.cards[id] = p.product.duplicate(true)
		state.materials[p.id] = p.part.duplicate()
		state.mana -= p.cost
		state.next_id += 1
	return p
