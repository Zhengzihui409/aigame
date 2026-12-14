extends RefCounted
const C = preload("res://army/data/config.gd")
const DEFS := {
	"bone_marrow": {"name": "裂生骨髓", "load": 1, "effect": "战死裂生短命骨卒",
		"child": "bone_thrall", "count": C.SPLIT_COUNT},
	"web_silk": {"name": "织网蛛丝", "load": 1, "effect": "首击定身并减速",
		"root": C.ROOT, "slow": C.SLOW, "speed": C.SLOW_SPEED},
	"wolf_fang": {"name": "狼牙", "load": 1, "effect": "对低血目标追伤",
		"threshold": C.FANG_THRESHOLD, "damage": C.FANG_DAMAGE},
	"bat_wing": {"name": "蝠翼", "load": 1, "effect": "提升移速", "speed": C.WING_SPEED},
}


static func load_for(ids: Array) -> int:
	var total := 0
	for id in ids:
		total += DEFS[id].load
	return total
