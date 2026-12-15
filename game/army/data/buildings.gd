extends RefCounted
const C = preload("res://army/data/config.gd")
const NAMES := {"hall":"领主大厅", "workshop":"缝魂工坊", "barrack":"兵营",
	"mine":"骨矿场", "altar":"灵魂祭坛", "morgue":"停尸房", "furnace":"血肉熔炉"}
const PRICES := C.PRICES
const SPECIAL := ["furnace"]
const FURNACE_MANA := [1, 2, 3] # 每具战死的本军个体
const FURNACE_CAP := [12, 20, 28] # 每波上限
const FREE := ["mine", "altar", "barrack", "morgue"]


static func grade(kind: String, level: int) -> Dictionary:
	if not NAMES.has(kind) or level < 1 or level > C.PRICES[kind].size():
		return {}
	var i := level - 1
	var g := {"kind":kind, "level":level, "name":NAMES[kind], "cost":C.PRICES[kind][i],
		"branch_id":"", "next_grades":[level + 1] if level < C.PRICES[kind].size() else []}
	match kind:
		"hall": g.income = C.HALL_INCOME[i]
		"mine": g.income = C.MINE_INCOME[i]
		"altar":
			g.cap = C.ALTAR_CAP[i]
			g.regen_pct = C.ALTAR_REGEN[i]
		"furnace":
			g.furnace_mana = FURNACE_MANA[i]
			g.furnace_cap = FURNACE_CAP[i]
		"morgue": g.capacity = C.MORGUE_SIZE[i]
		"barrack": g.interval_pct = C.BARRACK_RATE[i]
	return g


static func building(id: String, kind: String, plot := -1, level := 1) -> Dictionary:
	var b := grade(kind, level)
	b.instance_id = id
	b.plot_index = plot
	return b
