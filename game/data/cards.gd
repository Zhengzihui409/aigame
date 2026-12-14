extends RefCounted
## Card IDs are permanent indices into this night's ordered pack.
const TOWER := "tower"
const GUARD := "guard"
const PULSE := "pulse"
const NAMES := {TOWER: "箭塔", GUARD: "守卫", PULSE: "震荡"}
const PACK := [
	TOWER, TOWER, GUARD, PULSE, GUARD,
	TOWER, PULSE, TOWER, GUARD, PULSE, GUARD, PULSE
]
const INITIAL_HAND := 5
const HAND_MAX := 8
const INITIAL_MANA := 3
const MANA_MAX := 8
const DRAW_SECONDS := 4
const MANA_SECONDS := 3
const DEPLOY_COST := 2
const TACTIC_COST := 1
const TOWER_LIMIT := 2
const TOWER_HP := 3  # One point lost per breach on its side.
const TOWER_DAMAGE := 12
const TOWER_PERIOD := 38  # Simulation ticks.
const TOWER_RANGE := 490.0
const VOLLEY_DAMAGE := 36
const PULSE_DAMAGE := 24
const KNOCKBACK := 100.0
const RESCUE_SECONDS := 6

static func cost(deploy: bool) -> int:
	return DEPLOY_COST if deploy else TACTIC_COST

static func description(kind: String, deploy: bool) -> String:
	match kind:
		TOWER:
			return "自动射击，每箭 %d 伤害" % TOWER_DAMAGE if deploy else "齐射，全路 %d 伤害" % VOLLEY_DAMAGE
		GUARD:
			return "驻守至阵亡" if deploy else "增援 %d 秒" % RESCUE_SECONDS
		_:
			return "法术无法驻城" if deploy else "震退全路，%d 伤害" % PULSE_DAMAGE
