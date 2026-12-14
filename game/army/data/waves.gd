extends RefCounted
const C = preload("res://army/data/config.gd")
# 秒、主路、种类、只数。同路计划严格递增。
const FEINT := [
	[0, 0, "bone_guard", 4], [0, 1, "bone_guard", 1], [6, 0, "bone_guard", 3],
	[11, 0, "armored", 2], [18, 0, "armored", 1], [21, 0, "archer", 3],
	[26, 0, "archer", 2], [30, 0, "bone_guard", 4], [32, 1, "wolf", 5],
	[36, 1, "wolf", 3], [43, 1, "armored", 2], [52, 0, "bone_guard", 2],
	[58, 1, "wolf", 3],
]


static func fog() -> Dictionary:
	var plan := []
	var count := 0
	for row in FEINT:
		var tick: int = row[0] * C.TICK_HZ
		plan.append({"id": plan.size(), "lane": row[1], "kind": row[2], "count": row[3],
			"plan_tick": tick, "due_tick": tick, "actual_tick": -1, "cancelled": false})
		count += row[3]
	return {"name": "雾谷 · 声东击西", "wave_type": "normal", "objective": "defend_or_breach",
		"time_limit": C.WINDOW, "scout": "上路骨兵、重甲和弓手牵制，下路第32秒起疾狼突袭，随后重甲跟进。",
		"plan": plan, "enemy_count": count}
