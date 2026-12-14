extends RefCounted
const C = preload("res://army/data/config.gd")
const Organs = preload("res://army/data/organs.gd")
const DEFS := {
	"skeleton": {"name": "骷髅", "batch": 2, "native": "bone_marrow", "capacity": C.CAPACITY},
	"spider": {"name": "蜘蛛", "batch": 1, "native": "web_silk", "capacity": C.CAPACITY},
	"bone_thrall": {"name": "骨卒", "minion": true},
	"bone_guard": {"name": "骨兵"},
	"armored": {"name": "重甲兵"},
	"archer": {"name": "弓手"},
	"wolf": {"name": "疾狼"},
}


static func stats(kind: String) -> Dictionary:
	var s: Array = C.STATS[kind]
	return {"kind": kind, "name": DEFS[kind].name, "batch": DEFS[kind].get("batch", 1),
		"hp": s[0], "damage": s[1], "cooldown": s[2], "speed": s[3], "reach": s[4],
		"stable_ticks": s[5] * C.TICK_HZ, "decay_rate_per_sec": s[6],
		"is_summoned_minion": DEFS[kind].get("minion", false), "organs": [],
		"cost": 0, "interval_ticks": 0, "id": ""}


static func card(id: String, kind: String) -> Dictionary:
	return {"id": id, "kind": kind, "origin": id, "grafts": {}}


static func resolve_card(source: Dictionary, mana_cap: int = C.MANA_CAP) -> Dictionary:
	var d := stats(source.kind)
	var base: Dictionary = DEFS[source.kind]
	d.id = source.id
	d.native = base.native
	d.organs = [base.native] + source.grafts.keys()
	d.sources = source.grafts.duplicate(true)
	d.sources[base.native] = source.get("origin", source.id)
	d.capacity = base.capacity
	d.load = Organs.load_for(d.organs)
	d.overload = maxi(0, d.load - d.capacity)
	d.interval_ticks = ceili(C.BASE_PERIOD * (100 + C.LOAD_TIME * d.overload) / 100.0)
	d.interval_sec = d.interval_ticks * C.STEP
	d.cost = ceili(C.BASE_COST * (100 + C.LOAD_COST * d.overload) / 100.0)
	d.over_mana_cap = d.cost > mana_cap
	if "bat_wing" in d.organs:
		d.speed *= Organs.DEFS.bat_wing.speed
	if d.kind == "skeleton" and "web_silk" in d.organs:
		d.name = "缠丝骷髅"
	if d.kind == "spider" and "bone_marrow" in d.organs:
		d.name = "白骨蜘蛛"
	return d
