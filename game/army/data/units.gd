extends RefCounted
const C = preload("res://army/data/config.gd")
const Organs = preload("res://army/data/organs.gd")
const Lords = preload("res://army/data/lords.gd")
const DEFS := {
	"skeleton": {"name": "骷髅", "batch": 2, "native": "bone_marrow", "capacity": C.CAPACITY},
	"spider": {"name": "蜘蛛", "batch": 1, "native": "web_silk", "capacity": C.CAPACITY},
	"bone_thrall": {"name": "骨卒", "minion": true},
	"bone_guard": {"name": "骨兵"},
	"armored": {"name": "重甲兵"},
	"archer": {"name": "骨弓手", "batch": 2, "native": "keen_eye", "capacity": 1},
	"wolf": {"name": "疾狼", "batch": 2, "native": "wolf_fang", "capacity": 1},
	"bat": {"name": "夜蝠", "batch": 2, "native": "bat_wing", "capacity": 1},
	"iron_guard": {"name": "重甲骨卫", "batch": 1, "native": "iron_plate", "capacity": 2},
	"brute": {"name": "巨骨魔像", "batch": 1, "native": "giant_heart", "capacity": 2},
	"necromancer": {"name":"死灵术士", "batch":1, "native":"soul_siphon", "capacity":2},
	"wraith": {"name":"幽冥怨灵", "batch":2, "native":"frost_touch", "capacity":1},
	"enemy_mage": {"name":"敌亡灵法师", "abilities":["soul_siphon"]},
	"enemy_wraith": {"name":"敌寒霜怨灵", "abilities":["frost_touch"]},
	"enemy_spider": {"name": "敌织蛛"}, "enemy_brute": {"name": "敌重骨巨兵"},
	"boss_alpha_wolf": {"name":"噬月狼王", "abilities":["wolf_fang"]},
	"boss_broodmother": {"name":"毒巢蛛后", "abilities":["web_silk","venom_sac"]},
	"boss_iron_colossus": {"name":"黑铁巨像", "abilities":["iron_plate","thorn_shell"]},
	"boss_crypt_lich": {"name":"墓园巫妖", "abilities":["soul_siphon","frost_touch"]},
	"boss_monarch": {"name": "无冕骨王"},
}
const CLASSIC := ["skeleton", "spider", "wolf", "bat", "iron_guard", "archer", "brute"]
const PLAYABLE := CLASSIC + ["necromancer", "wraith"]
const STAGE_BOSSES := ["boss_alpha_wolf","boss_broodmother","boss_iron_colossus","boss_crypt_lich"]
const BOSSES := STAGE_BOSSES + ["boss_monarch"]
const ENEMIES := ["bone_guard", "armored", "wolf", "archer", "enemy_spider", "enemy_brute",
	"boss_monarch", "enemy_mage", "enemy_wraith"] + STAGE_BOSSES
const FOG_COMMON := ["bone_guard", "armored", "wolf", "archer", "enemy_spider", "enemy_mage", "enemy_wraith"]
const REMAINS := {
	"boss_alpha_wolf": ["wolf", ["wolf_fang","leech_fang","bat_wing"]],
	"boss_broodmother": ["spider", ["web_silk","venom_sac","thorn_shell"]],
	"boss_iron_colossus": ["iron_guard", ["iron_plate","thorn_shell","giant_heart"]],
	"boss_crypt_lich": ["necromancer", ["soul_siphon","frost_touch","volatile_core"]],
	"bone_guard": ["skeleton", ["bone_marrow", "thorn_shell"]],
	"armored": ["iron_guard", ["iron_plate", "thorn_shell"]],
	"wolf": ["wolf", ["wolf_fang", "leech_fang"]],
	"archer": ["archer", ["keen_eye", "bat_wing"]],
	"enemy_spider": ["spider", ["web_silk", "venom_sac"]],
	"enemy_brute": ["brute", ["giant_heart", "leech_fang"]],
	"enemy_mage": ["necromancer", ["soul_siphon", "volatile_core"]],
	"enemy_wraith": ["wraith", ["frost_touch", "volatile_core"]],
}


static func stats(kind: String) -> Dictionary:
	var s: Array = C.STATS[kind]
	return {"kind": kind, "name": DEFS[kind].name, "batch": DEFS[kind].get("batch", 1),
		"is_boss": kind in BOSSES, "hp": s[0], "damage": s[1], "cooldown": s[2], "speed": s[3], "reach": s[4],
		"stable_ticks": s[5] * C.TICK_HZ, "decay_rate_per_sec": s[6],
		"is_summoned_minion": DEFS[kind].get("minion", false), "organs": DEFS[kind].get("abilities", []).duplicate(),
		"cost": 0, "interval_ticks": 0, "id": ""}


static func card(id: String, kind: String) -> Dictionary:
	return {"id": id, "kind": kind, "origin": id, "grafts": {}}


static func scaled_interval_ticks(base_ticks: int, interval_pct: int) -> int:
	return ceili(base_ticks * interval_pct / 100.0)


static func resolve_card(source: Dictionary, mana_cap: int = C.MANA_CAP, interval_pct: int = 100,
		lord_id := "warden") -> Dictionary:
	var d := stats(source.kind)
	var base: Dictionary = DEFS[source.kind]
	if C.FRIENDLY_DECAY.has(d.kind):
		d.stable_ticks = C.FRIENDLY_DECAY[d.kind][0] * C.TICK_HZ
		d.decay_rate_per_sec = C.FRIENDLY_DECAY[d.kind][1]
	d.id = source.id
	d.native = base.native
	d.organs = [base.native] + source.grafts.keys()
	d.sources = source.grafts.duplicate(true)
	d.sources[base.native] = source.get("origin", source.id)
	d.capacity = base.capacity
	d.load = Organs.load_for(d.organs)
	d.overload = maxi(0, d.load - d.capacity)
	var base_interval := ceili(C.BASE_PERIOD * (100 + C.LOAD_TIME * d.overload) / 100.0)
	d.interval_ticks = scaled_interval_ticks(base_interval, interval_pct)
	d.interval_sec = d.interval_ticks * C.STEP
	var load_cost: int = Lords.traits(lord_id).get("load_cost", C.LOAD_COST)
	d.cost = ceili(C.BASE_COST * (100 + load_cost * d.overload) / 100.0)
	d.over_mana_cap = d.cost > mana_cap
	if "bat_wing" in d.organs:
		d.speed *= Organs.DEFS.bat_wing.speed
	if "keen_eye" in d.organs:
		d.cooldown = maxi(1, roundi(d.cooldown / C.EYE_RATE))
		d.reach += C.EYE_RANGE
	if "giant_heart" in d.organs:
		d.hp = roundi(d.hp * C.HEART_HP)
		d.stable_ticks += C.HEART_STABLE
	d.abilities = []
	for organ in d.organs:
		d.abilities.append(Organs.DEFS[organ].name)
	if not source.grafts.is_empty():
		d.name = Organs.PREFIX[d.organs[1]] + d.name
		if source.grafts.size() > 1:
			d.name += "+%d" % (source.grafts.size() - 1)
	return d
