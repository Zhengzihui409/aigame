extends RefCounted
const C = preload("res://army/data/config.gd")
const NAMES := ["雾口初遇", "暗径织袭", "声东击西", "限期破垒", "无冕骨王"]
const SCOUT := [
	"两路骨兵齐出，上路重甲，下路弓手与后续狼群。",
	"下路重甲掩护弓手，上路疾狼与织蛛交替。",
	"上路骨兵、重甲和弓手牵制，下路第32秒起疾狼突袭，随后重甲跟进。",
	"两路巨兵守垒，75 秒内摧毁暗黑要塞。",
	"第12秒骨王从上路入场，下路重甲、弓手和狼群进攻。击败骨王，守住城门。",
]


static func fog_wave(wave_index: int, run_seed: int = C.DEFAULT_SEED) -> Dictionary:
	if wave_index < 1 or wave_index > NAMES.size():
		return {}
	var i := wave_index - 1
	var plan := []
	var count := 0
	# 基础版固定来敌，独立保留敌情种子，奖励抽取不改变出兵表。
	for row in C.PLANS[i]:
		var tick: int = row[0] * C.TICK_HZ
		plan.append({"id": plan.size(), "lane": row[1], "kind": row[2], "count": row[3],
			"plan_tick": tick, "due_tick": tick, "actual_tick": -1, "cancelled": false})
		count += row[3]
	var limit := C.SIEGE_LIMIT if wave_index == 4 else C.WINDOW
	return {"name": NAMES[i], "wave_index": wave_index, "enemy_seed": hash([run_seed, "enemy", i]),
		"wave_type": {4:"timed_siege", 5:"boss_hunt"}.get(wave_index, "normal"),
		"objective": {4:"destroy_fortress", 5:"kill_monarch"}.get(wave_index, "defend_or_breach"),
		"time_limit": limit, "time_limit_ticks": limit, "scout": SCOUT[i], "camp_hp": C.CAMP_HEALTH[i],
		"plan": plan, "enemy_count": count}


static func fog() -> Dictionary:
	var wave := fog_wave(3)
	wave.name = "雾谷 · " + wave.name
	return wave
