extends RefCounted
const Squads = preload("res://army/sim/army_squads.gd")
## 只有整备期能改卡。cards 中未被任何营引用的实例即库存。
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")

const City = preload("res://army/sim/army_city.gd")
const Lords = preload("res://army/data/lords.gd")
const Relics = preload("res://army/data/relics.gd")


static func initial_state() -> Dictionary:
	return City.initial_state()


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
	var base_slot := slot_of(state, base_id)
	var interval_pct := 100
	if base_slot >= 0:
		interval_pct = state.buildings[state.barracks[base_slot].instance_id].interval_pct
	var before := City.resolve_card(state, state.cards[base_id], interval_pct)
	var lost := {}
	var incoming := {}
	if state.cards.has(mat_id):
		lost = City.resolve_card(state, state.cards[mat_id])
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
	var after := City.resolve_card(state, product, interval_pct)
	var preview := {"ok": true, "reason": "", "conflicts": conflicts, "lost": lost,
		"empty_slot": slot_of(state, mat_id), "base_slot": base_slot,
		"before": before, "after": after, "product": product}
	if state.has("field"):
		preview.team_changes = Squads.fusion(state,base_id,mat_id,product.id)
	return preview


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
	for change in p.get("team_changes",[]):
		Squads.find(state,change.team).targets = change.targets.duplicate()
	state.next_id += 1
	return p


static func preview_detach(state: Dictionary, id: String, organ: String) -> Dictionary:
	if state.phase != "prep" or not state.cards.has(id):
		return _reject("仅可整备已有卡")
	var product: Dictionary = state.cards[id].duplicate(true)
	if organ == Units.DEFS[product.kind].native or not product.grafts.has(organ):
		return _reject("只能拆卸移植器官")
	var price := maxi(1, C.REMOVE_COST - Lords.traits(state.lord_id).get("detach_discount", 0))
	var discount := Relics.discount(state, "stitch_needle", price)
	var cost := price - discount
	if state.mana < cost:
		return {"ok":false, "reason":"灵力不足", "cost":cost, "discount":discount}
	var part := {"organ": organ, "source": product.grafts[organ]}
	product.grafts.erase(organ)
	var slot := slot_of(state, id)
	var pct: int = 100 if slot < 0 else state.buildings[state.barracks[slot].instance_id].interval_pct
	return {"ok":true, "reason":"", "cost":cost, "discount":discount, "product":product,
		"after":City.resolve_card(state, product, pct), "part":part, "id":"m%d" % state.next_id}


static func detach(state: Dictionary, id: String, organ: String) -> Dictionary:
	var p := preview_detach(state, id, organ)
	if p.ok:
		state.cards[id] = p.product.duplicate(true)
		state.materials[p.id] = p.part.duplicate()
		state.mana -= p.cost
		Relics.spend_discount(state, "stitch_needle", p.discount)
		state.next_id += 1
	return p
