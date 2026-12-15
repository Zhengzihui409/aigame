extends RefCounted
## 横向解锁。缺少领主字段的旧战局保留原修门和迁城倍率。
const DEFAULT := "warden"
const LEGACY := "warden_classic"
const DEFS := {
	"warden":{"name":"孤城守夜人", "condition":"默认开放", "repair_bonus":25, "migration_ratio":0.40,
		"effect":"修门多补25，迁城修复40%损伤"},
	"stitcher":{"name":"苍白缝魂师", "condition":"造出两种不同造物", "creations":2,
		"detach_discount":1, "load_cost":20, "start_gold":-4,
		"effect":"拆卸少付1灵，超载每点加价20%，开局少4金"},
	"harbinger":{"name":"骸骨先锋", "condition":"雾谷通关", "cap":15, "regen_pct":15,
		"hall_income":-2, "effect":"灵力上限加15，回灵加15%，大厅少收2金"},
}


static func traits(id: String) -> Dictionary:
	return DEFS.get(id, {})
