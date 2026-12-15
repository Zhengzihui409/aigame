extends RefCounted
const C = preload("res://army/data/config.gd")
const Chapters = preload("res://army/data/chapters.gd")
const NAMES := ["雾口初遇", "暗径织袭", "声东击西", "限期破垒", "无冕骨王"]
const SCOUT := [
	"两路骨兵齐出，上路重甲，下路弓手与后续狼群。",
	"下路重甲掩护弓手，上路疾狼与织蛛交替。",
	"上路骨兵、重甲和弓手牵制，下路第32秒起疾狼突袭，随后重甲跟进。",
	"两路巨兵守垒，75 秒内摧毁暗黑要塞。",
	"第12秒骨王从%s路入场，%s路重甲、弓手和狼群进攻。击败骨王，守住城门。",
]


# 章节专用。每批按秒、路号、兵种、只数配置。镜像两路时同时更新侦察文字与首领路线。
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


static func chapter_wave(chapter_id: String, node_id: String, stage_wave_index: int, run_seed: int) -> Dictionary:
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
