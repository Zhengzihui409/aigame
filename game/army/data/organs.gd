extends RefCounted
const C = preload("res://army/data/config.gd")
const DEFS := {
	"bone_marrow": {"name": "裂生骨髓", "load": 1, "effect": "战死裂生短命骨卒",
		"child": "bone_thrall", "count": C.SPLIT_COUNT},
	"web_silk": {"name": "织网蛛丝", "load": 1, "effect": "首击定身并减速",
		"root": C.ROOT, "slow": C.SLOW, "speed": C.SLOW_SPEED},
	"wolf_fang": {"name": "裂喉狼牙", "load": 1, "effect": "对低血目标追伤",
		"threshold": C.FANG_THRESHOLD, "damage": C.FANG_DAMAGE},
	"bat_wing": {"name": "暗夜蝠翼", "load": 1, "effect": "提升移速", "speed": C.WING_SPEED},
	"iron_plate": {"name": "重铁甲片", "load": 1, "effect": "受击减伤25%"},
	"keen_eye": {"name": "鹰瞳骨眼", "load": 1, "effect": "攻速+15%，射程+45"},
	"giant_heart": {"name": "巨人心脏", "load": 1, "effect": "生命+40%，稳定+8秒"},
	"venom_sac": {"name": "剧毒毒囊", "load": 1, "effect": "普攻施毒3秒"},
	"leech_fang": {"name": "吸血尖牙", "load": 1, "effect": "普攻吸血30%"},
	"thorn_shell": {"name": "荆棘骨壳", "load": 1, "effect": "反弹25%近战伤害"},
}
const PREFIX := {"bone_marrow":"白骨", "web_silk":"缠丝", "wolf_fang":"裂喉", "bat_wing":"飞翼",
	"iron_plate":"重甲", "keen_eye":"鹰瞳", "giant_heart":"巨心", "venom_sac":"剧毒",
	"leech_fang":"吸血", "thorn_shell":"荆棘"}


static func load_for(ids: Array) -> int:
	var total := 0
	for id in ids:
		total += DEFS[id].load
	return total
