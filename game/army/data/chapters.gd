extends RefCounted
## 世界地图只开放有完整路线的章节。主城是连线端点，不占章节名额。
const WORLD_CHAPTERS := {
	"fog_valley":{"name":"雾谷", "subtitle":"双路平原 · 分支远征",
		"description":"荒废哨站启程，穿行峡谷或蛛巢，攻克要塞或墓园，终结无冕骨王",
		"playable":true, "coming_soon":false},
	"corrupted_forest":{"name":"腐化森林", "subtitle":"毒蛛与林间岔路", "playable":false, "coming_soon":true},
	"bone_wastes":{"name":"白骨荒原", "subtitle":"巨骨与重甲军团", "playable":false, "coming_soon":true},
	"molten_abyss":{"name":"熔岩深渊", "subtitle":"窄桥与熔岩巨兽", "playable":false, "coming_soon":true},
	"sky_sanctuary":{"name":"天空圣域", "subtitle":"羽翼与圣域高墙", "playable":false, "coming_soon":true},
}
const WORLD_EDGES := [
	["hub","fog_valley"], ["fog_valley","corrupted_forest"], ["fog_valley","bone_wastes"],
	["corrupted_forest","molten_abyss"], ["bone_wastes","molten_abyss"], ["molten_abyss","sky_sanctuary"],
]
const STAGES := 4
const WAVES_PER_STAGE := 2 # V0.8 / V0.9
const STAGE_LENGTHS := [2,3,3,2]
const STAGE_BOSS := {"n1a":"boss_alpha_wolf", "n1b":"boss_broodmother",
	"n2a":"boss_iron_colossus", "n2b":"boss_crypt_lich", "n3":"boss_monarch"}
const TROPHY_GOLD := [0,8,10,0]
const BLUEPRINT := ["","furnace","",""]
const FOG_NODES := {
	"n0":{"name":"荒废哨站", "theme":"outpost", "depth":0, "next":["n1a","n1b"],
		"threats":["bone_guard","armored"], "organs":["bone_marrow","iron_plate"]},
	"n1a":{"name":"饿狼峡谷", "theme":"wolf_gorge", "depth":1, "next":["n2a","n2b"],
		"threats":["wolf","archer"], "organs":["wolf_fang","leech_fang"]},
	"n1b":{"name":"腐化蛛巢", "theme":"spider_nest", "depth":1, "next":["n2a","n2b"],
		"threats":["enemy_spider","bone_guard"], "organs":["web_silk","venom_sac"]},
	"n2a":{"name":"黑铁要塞", "theme":"iron_fortress", "depth":2, "next":["n3"],
		"threats":["armored","enemy_brute"], "organs":["iron_plate","thorn_shell"]},
	"n2b":{"name":"亡者墓园", "theme":"bone_crypt", "depth":2, "next":["n3"],
		"threats":["enemy_brute","bone_guard"], "organs":["giant_heart","bone_marrow"]},
	"n3":{"name":"无冕王陵", "theme":"monarch_tomb", "depth":3, "next":[],
		"threats":["boss_monarch","enemy_brute"], "organs":["giant_heart","leech_fang"]},
}


static func playable(chapter_id: String) -> bool:
	return WORLD_CHAPTERS.has(chapter_id) and WORLD_CHAPTERS[chapter_id].playable


static func wave_seed(run_seed: int, node_id: String, stage_wave: int, domain: String) -> int:
	return hash([run_seed, node_id, stage_wave, domain])


static func wave_count(depth: int, rules_version: int) -> int:
	return STAGE_LENGTHS[depth] if rules_version >= 10 else WAVES_PER_STAGE


static func wave_offset(depth: int, rules_version: int) -> int:
	var offset := 0
	for i in depth:
		offset += wave_count(i, rules_version)
	return offset


static func generate_map(chapter_id: String, run_seed: int, rules_version := 10) -> Dictionary:
	if not playable(chapter_id):
		return {}
	var nodes := FOG_NODES.duplicate(true)
	for id in nodes:
		var node: Dictionary = nodes[id]
		node.id = id
		node.wave_count = wave_count(node.depth, rules_version)
		if rules_version >= 10:
			node.stage_boss = STAGE_BOSS.get(id, "")
			node.blueprint_reward = BLUEPRINT[node.depth]
			node.stage_trophy_gold = TROPHY_GOLD[node.depth]
		node.is_boss_node = node.next.is_empty()
		node.offset_y = hash([run_seed, id, "map"]) % 17 - 8 # 逻辑像素，不改变连线
		node.wave_seeds = []
		for i in range(1, node.wave_count + 1):
			node.wave_seeds.append(wave_seed(run_seed, id, i, "enemy"))
	return {"chapter_id":chapter_id, "run_seed":run_seed, "nodes":nodes, "start_node":"n0",
		"total_stages":STAGES, "total_waves":wave_offset(STAGES, rules_version)}
