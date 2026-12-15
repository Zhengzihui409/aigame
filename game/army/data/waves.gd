extends RefCounted
const C = preload("res://army/data/config.gd")
const Chapters = preload("res://army/data/chapters.gd")
const Units = preload("res://army/data/units.gd")
const NAMES := ["雾口初遇", "暗径织袭", "声东击西", "限期破垒", "无冕骨王"]
const SCOUT := [
	"两路骨兵齐出，上路重甲，下路弓手与后续狼群。",
	"下路重甲掩护弓手，上路疾狼与织蛛交替。",
	"上路骨兵、重甲和弓手牵制，下路第32秒起疾狼突袭，随后重甲跟进。",
	"两路巨兵守垒，75 秒内摧毁暗黑要塞。",
	"第12秒骨王从%s路入场，%s路重甲、弓手和狼群进攻。击败骨王，守住城门。",
]


# V0.8 出兵表仅供旧远征复原。新局沿用节点名、任务与营血。
const CHAPTER_WAVES := {
	"n0:1":{"name":"哨站残兵", "camp_hp":800, "scout":"两路骨兵先行，重甲随后。",
		"rows":[[0,0,"bone_guard",3], [0,1,"bone_guard",3], [9,0,"armored",1], [12,1,"bone_guard",3],
			[20,1,"armored",1], [26,0,"bone_guard",3], [37,1,"bone_guard",4], [50,0,"armored",2]]},
	"n0:2":{"name":"重甲来袭", "camp_hp":950, "scout":"两路重甲掩护骨兵推进。",
		"rows":[[0,0,"armored",2], [0,1,"bone_guard",4], [6,1,"armored",1], [12,0,"bone_guard",3],
			[18,1,"bone_guard",4], [25,0,"armored",2], [31,1,"armored",2], [40,0,"bone_guard",4],
			[52,1,"bone_guard",4]]},
	"n1a:1":{"name":"峡口狼群", "camp_hp":950, "scout":"疾狼突进，骨弓手跟进。",
		"rows":[[0,0,"wolf",3], [0,1,"archer",2], [4,1,"wolf",3], [9,0,"archer",2],
			[15,0,"wolf",4], [21,1,"wolf",4], [27,1,"archer",3], [34,0,"wolf",4], [48,1,"wolf",5]]},
	"n1a:2":{"name":"双路奔袭", "camp_hp":1100, "scout":"两路疾狼齐出，弓手掩护后续狼群。",
		"rows":[[0,0,"wolf",4], [0,1,"wolf",3], [4,0,"archer",2], [7,1,"archer",3],
			[12,1,"wolf",4], [16,0,"wolf",4], [23,1,"archer",3], [27,0,"wolf",5],
			[33,1,"wolf",5], [39,0,"archer",3], [47,1,"wolf",4], [55,0,"wolf",5]]},
	"n1b:1":{"name":"蛛网伏击", "camp_hp":950, "scout":"骨兵掩护织蛛，蛛丝定身，毒伤持续。",
		"rows":[[0,0,"bone_guard",3], [0,1,"enemy_spider",2], [5,0,"enemy_spider",2],
			[11,1,"bone_guard",4], [17,1,"enemy_spider",2], [24,0,"bone_guard",3],
			[31,0,"enemy_spider",3], [40,1,"enemy_spider",2], [52,0,"bone_guard",4]]},
	"n1b:2":{"name":"毒雾重围", "camp_hp":1100, "scout":"重骨巨兵开路，织蛛交替结网施毒。",
		"rows":[[0,0,"enemy_brute",1], [0,1,"bone_guard",4], [4,1,"enemy_spider",2],
			[8,0,"enemy_spider",2], [15,1,"enemy_brute",1], [20,0,"bone_guard",4],
			[24,1,"enemy_spider",3], [31,0,"enemy_spider",3], [40,1,"bone_guard",4],
			[47,0,"enemy_brute",1], [55,1,"enemy_spider",3]]},
	"n2a:1":{"name":"铁甲前哨", "camp_hp":1200, "scout":"两路重甲交替增援，巨兵压阵。",
		"rows":[[0,0,"armored",2], [0,1,"enemy_brute",1], [6,1,"armored",2], [12,0,"enemy_brute",1],
			[18,1,"armored",2], [24,0,"armored",3], [32,1,"enemy_brute",2], [40,0,"armored",3],
			[48,1,"armored",3], [56,0,"enemy_brute",2]]},
	"n2a:2":{"name":"限期破垒", "camp_hp":1400, "wave_type":"timed_siege",
		"scout":"75 秒内攻破黑铁要塞，超时失败。",
		"rows":[[0,0,"armored",3], [0,1,"armored",2], [6,1,"enemy_brute",1], [11,0,"archer",3],
			[17,1,"armored",2], [22,0,"enemy_brute",1], [28,1,"archer",4], [35,0,"armored",3],
			[43,1,"enemy_brute",2], [50,0,"armored",3], [58,1,"armored",3], [66,0,"enemy_brute",2]]},
	"n2b:1":{"name":"墓园骨潮", "camp_hp":1200, "scout":"骨兵成群涌出，巨兵随行。",
		"rows":[[0,0,"bone_guard",5], [0,1,"bone_guard",5], [4,0,"enemy_brute",1], [8,1,"enemy_brute",1],
			[12,0,"bone_guard",5], [16,1,"bone_guard",5], [20,0,"enemy_brute",1], [26,1,"bone_guard",6],
			[31,0,"bone_guard",6], [38,1,"enemy_brute",2], [46,0,"bone_guard",7], [54,1,"bone_guard",6]]},
	"n2b:2":{"name":"重骨狂潮", "camp_hp":1350, "scout":"巨兵分路进攻，骨潮不断。",
		"rows":[[0,0,"enemy_brute",2], [0,1,"bone_guard",6], [4,1,"enemy_brute",1], [8,0,"bone_guard",6],
			[12,1,"bone_guard",6], [16,0,"enemy_brute",2], [21,1,"enemy_brute",2], [25,0,"bone_guard",7],
			[30,1,"bone_guard",7], [35,0,"enemy_brute",2], [40,1,"enemy_brute",2], [45,0,"bone_guard",7],
			[50,1,"bone_guard",7], [56,0,"bone_guard",7]]},
	"n3:1":{"name":"王陵禁卫", "camp_hp":1400, "scout":"巨兵与重甲护卫王陵，弓手随后。",
		"rows":[[0,0,"enemy_brute",2], [0,1,"armored",3], [6,1,"archer",3], [10,0,"bone_guard",5],
			[16,1,"enemy_brute",2], [20,0,"archer",4], [26,1,"armored",3], [31,0,"enemy_brute",2],
			[37,1,"bone_guard",5], [43,0,"armored",3], [49,1,"enemy_brute",2], [56,0,"archer",4]]},
	"n3:2":{"name":"无冕骨王", "camp_hp":1500, "wave_type":"boss_hunt",
		"scout":"第12秒无冕骨王从%s路入场。守住城门，击败骨王。",
		"rows":[[0,0,"armored",2], [0,1,"enemy_brute",1], [6,1,"archer",3], [12,0,"boss_monarch",1],
			[16,1,"bone_guard",5], [21,0,"archer",2], [27,1,"armored",3], [35,0,"enemy_brute",2],
			[42,1,"archer",4], [49,0,"bone_guard",4], [55,1,"enemy_brute",2]]},
}


static func fog_wave(wave_index: int, run_seed: int = C.DEFAULT_SEED) -> Dictionary:
	if wave_index < 1 or wave_index > NAMES.size():
		return {}
	var i := wave_index - 1
	var plan := []
	var count := 0
	# 末波按敌情流镜像整个出兵表，保证预告路线与实际来敌一致。
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "enemy", i])
	var flip := rng.randi_range(0, 1) if wave_index == 5 else 0
	var scout: String = SCOUT[i]
	if wave_index == 5:
		scout = scout % (["上","下"] if flip == 0 else ["下","上"])
	for row in C.PLANS[i]:
		var tick: int = row[0] * C.TICK_HZ
		plan.append({"id": plan.size(), "lane": row[1] ^ flip, "kind": row[2], "count": row[3],
			"plan_tick": tick, "due_tick": tick, "actual_tick": -1, "cancelled": false})
		count += row[3]
	var limit := C.SIEGE_LIMIT if wave_index == 4 else C.WINDOW
	return {"name": NAMES[i], "wave_index": wave_index, "enemy_seed": rng.seed,
		"boss_lane": flip if wave_index == 5 else -1,
		"wave_type": {4:"timed_siege", 5:"boss_hunt"}.get(wave_index, "normal"),
		"objective": {4:"destroy_fortress", 5:"kill_monarch"}.get(wave_index, "defend_or_breach"),
		"time_limit": limit, "time_limit_ticks": limit, "scout": scout, "camp_hp": C.CAMP_HEALTH[i],
		"plan": plan, "enemy_count": count}


static func fog() -> Dictionary:
	var wave := fog_wave(3)
	wave.name = "雾谷 · " + wave.name
	return wave


# 保持 fog_wave() 原始计划和单波实验接口不变，远征层才补上位置。
static func stage_info(node_id: String, stage_wave: int) -> Dictionary:
	var classic := node_id == "classic"
	var node: Dictionary = {} if classic else Chapters.FOG_NODES[node_id]
	return {"stage_wave_key":"%s:%d" % [node_id, stage_wave], "node_id":node_id,
		"node_name":"雾谷" if classic else node.name, "theme":"fog_valley" if classic else node.theme,
		"stage_index":1 if classic else node.depth + 1, "stage_wave":stage_wave,
		"total_stages":1 if classic else Chapters.STAGES,
		"stage_waves":NAMES.size() if classic else Chapters.WAVES_PER_STAGE}


static func chapter_wave(chapter_id: String, node_id: String, stage_wave_index: int, run_seed: int,
		legacy := false) -> Dictionary:
	if not Chapters.playable(chapter_id) or not Chapters.FOG_NODES.has(node_id) \
			or stage_wave_index < 1 or stage_wave_index > Chapters.WAVES_PER_STAGE:
		return {}
	var wave := stage_info(node_id, stage_wave_index)
	var spec: Dictionary = CHAPTER_WAVES[wave.stage_wave_key]
	var rng := RandomNumberGenerator.new()
	rng.seed = Chapters.wave_seed(run_seed, node_id, stage_wave_index, "enemy")
	var flip := rng.randi_range(0, 1)
	var kind: String = spec.get("wave_type", "normal")
	var limit := C.SIEGE_LIMIT if kind == "timed_siege" else C.WINDOW
	wave.merge({"wave_index":(wave.stage_index - 1) * wave.stage_waves + stage_wave_index,
		"name":spec.name, "enemy_seed":rng.seed, "wave_type":kind, "boss_lane":-1,
		"objective":{"timed_siege":"destroy_fortress", "boss_hunt":"kill_monarch"}.get(kind, "defend_or_breach"),
		"time_limit":limit, "time_limit_ticks":limit, "scout":spec.scout, "camp_hp":spec.camp_hp,
		"plan":[], "enemy_count":0})
	if not legacy:
		_generate(wave, rng, flip, run_seed)
		return wave
	for row in spec.rows:
		var tick: int = row[0] * C.TICK_HZ
		var lane: int = row[1] ^ flip
		if row[2] == "boss_monarch":
			wave.boss_lane = lane
			wave.scout = spec.scout % ["上","下"][lane]
		wave.plan.append({"id":wave.plan.size(), "lane":lane, "kind":row[2], "count":row[3],
			"plan_tick":tick, "due_tick":tick, "actual_tick":-1, "cancelled":false})
		wave.enemy_count += row[3]
	return wave


# 兵种单价和每关两波预算。首领单独预留，绝不会因随机花费挤掉目标。
const THREAT := {"bone_guard":2, "wolf":3, "archer":3, "enemy_spider":4, "armored":6,
	"enemy_brute":11, "enemy_mage":5, "enemy_wraith":4, "boss_monarch":48}
const THEMES := {
	"n0":{"budget":[48,66], "templates":["bone_tide","iron_wall","feint_strike"],
		"weights":{"bone_guard":6,"armored":2,"archer":2}},
	"n1a":{"budget":[78,100], "templates":["wolf_rush","feint_strike"],
		"weights":{"wolf":6,"archer":2,"enemy_wraith":3}},
	"n1b":{"budget":[76,96], "templates":["bone_tide","feint_strike"],
		"weights":{"enemy_spider":5,"bone_guard":5,"enemy_mage":2}},
	"n2a":{"budget":[128,158], "templates":["iron_wall","feint_strike"],
		"weights":{"armored":6,"enemy_brute":3,"enemy_mage":3}},
	"n2b":{"budget":[142,172], "templates":["bone_tide","feint_strike"],
		"weights":{"bone_guard":9,"enemy_brute":3,"enemy_mage":2,"enemy_wraith":2}},
	"n3":{"budget":[166,186], "templates":["iron_wall","feint_strike"],
		"weights":{"armored":5,"enemy_brute":3,"archer":3,"bone_guard":3}},
}
# 批次基准秒数、两路节奏和兵种偏好。镜像整张表，首批后再加小幅时间变化。
const TEMPLATES := {
	"bone_tide":{"name":"骸骨洪流", "times":[0,0,5,10,15,20,24,29,34,39,44,49,55],
		"lanes":[0,1], "favor":["bone_guard"]},
	"wolf_rush":{"name":"狼群奔袭", "times":[0,0,3,5,14,17,20,31,34,38,48,51,55],
		"lanes":[0,1,0,0,1,1], "favor":["wolf","enemy_wraith"]},
	"iron_wall":{"name":"钢铁壁垒", "times":[0,0,4,7,15,20,24,30,36,40,47,51,56],
		"lanes":[0,1,0,1], "favor":["armored","enemy_brute"]},
	"feint_strike":{"name":"声东击西", "times":[0,4,9,14,19,26,29,32,35,40,46,51,56],
		"lanes":[0,0,0,0,0,1,1,1,0,1,1,0,1], "favor":["wolf","enemy_wraith","enemy_spider"]},
}


static func _pick_enemy(rng: RandomNumberGenerator, weights: Dictionary, favored: Array, points: int) -> String:
	var pool := []
	for kind in weights:
		if THREAT[kind] <= points:
			for i in weights[kind] * (2 if kind in favored else 1):
				pool.append(kind)
	return "" if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]


static func _generate(wave: Dictionary, rng: RandomNumberGenerator, flip: int, run_seed: int) -> void:
	var theme: Dictionary = THEMES[wave.node_id]
	var options: Array = theme.templates.duplicate()
	if wave.stage_wave == 2:
		var previous := RandomNumberGenerator.new()
		previous.seed = Chapters.wave_seed(run_seed, wave.node_id, 1, "enemy")
		previous.randi_range(0, 1)
		options.remove_at(previous.randi_range(0, options.size() - 1))
	wave.template_id = options[rng.randi_range(0, options.size() - 1)]
	var template: Dictionary = TEMPLATES[wave.template_id]
	wave.template_name = template.name
	wave.threat_budget = theme.budget[wave.stage_wave - 1]
	var left: int = wave.threat_budget
	var rows := []
	if wave.wave_type == "boss_hunt":
		wave.boss_lane = flip
		rows.append([12,flip,"boss_monarch",1])
		left -= THREAT.boss_monarch
	var count := mini(template.times.size(), floori(left / 6.0))
	var weights: Dictionary = theme.weights
	var opening := [weights.keys()[0], weights.keys()[1]]
	match wave.template_id:
		"iron_wall": opening = ["armored", "armored", "archer" if weights.has("archer") else "enemy_mage"]
		"bone_tide": opening = ["bone_guard", "bone_guard", weights.keys()[0] if wave.node_id == "n1b" else weights.keys()[1]]
		"wolf_rush": opening = ["wolf", "archer", "enemy_wraith"]
	var minimum: int = THREAT[weights.keys()[0]]
	for kind in weights:
		minimum = mini(minimum, THREAT[kind])
	var last := [-1,-1]
	for i in count:
		var lane: int = template.lanes[i % template.lanes.size()] ^ flip
		var second: int = template.times[i]
		if second > 0:
			second += rng.randi_range(-1,1)
			if wave.wave_type == "timed_siege":
				second = roundi(second * 1.2)
			second = maxi(last[lane] + 1, second)
			if wave.boss_lane == lane and second == 12:
				second += 1
		last[lane] = second
		var available := left - (count - i - 1) * minimum
		var kind: String = opening[i] if i < opening.size() else _pick_enemy(rng, weights, template.favor, available)
		var price: int = THREAT[kind]
		var share := float(left) / (count - i)
		var batch := clampi(roundi(share * rng.randf_range(0.8,1.2) / price), 1, floori(float(available) / price))
		rows.append([second,lane,kind,batch])
		left -= batch * price
	rows.sort_custom(func(a, b): return a[0] < b[0])
	wave.threat_spent = wave.threat_budget - left
	for row in rows:
		var tick: int = row[0] * C.TICK_HZ
		wave.plan.append({"id":wave.plan.size(), "lane":row[1], "kind":row[2], "count":row[3],
			"plan_tick":tick, "due_tick":tick, "actual_tick":-1, "cancelled":false})
		wave.enemy_count += row[3]
	var lead := "%s路%s先行" % [["上","下"][flip], Units.DEFS[rows[0][2]].name]
	if wave.wave_type == "boss_hunt":
		wave.scout = wave.scout % ["上","下"][wave.boss_lane]
	elif wave.wave_type == "normal":
		wave.scout = "%s，%s。" % [wave.template_name, lead]
		if wave.template_id == "feint_strike":
			wave.scout += "%s路第%d秒突袭。" % [["下","上"][flip], rows[5][0]]
