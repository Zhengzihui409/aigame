extends RefCounted
## Optional raids are inserted into a completed mandatory schedule. No draw from
## either the spawn or the card RNG can be affected by changing an invitation.
const Cards = preload("res://data/cards.gd")
const GROUPS := [
	{"name":"织蛛群","kind":Cards.SPIDER,"code":"s","count":3,"time":15,"gap":1,
		"risk":"快速集群","gold":2},
	{"name":"重甲队","kind":Cards.ARMOR,"code":"B","count":2,"time":29,"gap":2,
		"risk":"厚甲重击","gold":3},
	{"name":"疾狼群","kind":Cards.WOLF,"code":"w","count":3,"time":43,"gap":1,
		"risk":"高速突袭","gold":4}
]
const MATERIAL_NAMES := {Cards.SPIDER:"蛛囊", Cards.ARMOR:"铁甲片", Cards.WOLF:"狼牙"}
const ACTIONS := ["revive","extract","sell"]

static func valid(id: int, side: int) -> bool:
	return id >= -1 and id < GROUPS.size() and side in [0,1]

static func info(id: int, hz: int) -> Dictionary:
	var row: Dictionary = GROUPS[id].duplicate()
	row.id = id
	row.reward = Cards.NAMES[row.kind]
	row.material = MATERIAL_NAMES[row.kind]
	row.effect = Cards.effect(Cards.TOWER,row.kind,hz)
	return row

static func merge(schedule: Array[Dictionary], id: int, side: int, hz: int) -> void:
	if id == -1:
		return
	var raid: Dictionary = GROUPS[id]
	for i in raid.count:
		var at: int = (raid.time + raid.gap*i)*hz
		var entry := {"at":at,"lane":side,"code":raid.code,"invited":true}
		# All mandatory enemies at the same tick stay ahead of the new group.
		var index := 0
		while index < schedule.size() and schedule[index].at <= at:
			index += 1
		schedule.insert(index,entry)

static func valid_claim(id: int, action: String, card: int, won: bool, cards: Dictionary,
		materials: Array[int], deck: Array[int]) -> bool:
	if action.is_empty():
		return card == -1
	if not won or id < 0 or id >= GROUPS.size() or action not in ACTIONS:
		return false
	if action == "sell":
		return card == -1
	if not cards.has(card) or cards[card].kind != GROUPS[id].kind or not cards[card].ability.is_empty():
		return false
	return card in materials if action == "extract" else card in deck
