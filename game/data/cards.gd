extends RefCounted
## The opening recipe is immutable. Watch allocates an independent ID for every copy.
const TOWER := "tower"
const GUARD := "guard"
const PULSE := "pulse"
const SPIDER := "spider"
const WOLF := "wolf"
const ARMOR := "armor"
const FIGHTER_CODES := {GUARD:"g", SPIDER:"a", ARMOR:"h", WOLF:"f"}
const NAMES := {WOLF:"疾狼", ARMOR:"重甲兵", SPIDER: "蜘蛛", TOWER: "箭塔", GUARD: "守卫", PULSE: "震荡"}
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
const GUARD_PERIOD := 19
const SPIDER_PERIOD := 14
const WEB_SECONDS := 2
const WEB_SPEED := 0.5
const GUARD_BONUS := 6
const STAGGER_STEPS := 8
const RANGED_REACH := 360.0
const WOLF_PERIOD := 12
const ARMOR_PERIOD := 24
const WOLF_BONUS := 12
const ARMOR_BONUS := 18
const PREFIX := {WOLF:"追击", ARMOR:"穿甲", SPIDER:"蛛网", TOWER:"连弩", PULSE:"震击", GUARD:"重刃"}

static func is_fighter(kind: String) -> bool:
	return FIGHTER_CODES.has(kind)

static func title(kind: String, ability: String) -> String:
	if ability == TOWER and kind == SPIDER:
		return "移动蜘蛛"
	return str(PREFIX.get(ability,"")) + str(NAMES.get(kind,""))

static func period(kind: String) -> int:
	match kind:
		TOWER: return TOWER_PERIOD
		SPIDER: return SPIDER_PERIOD
		WOLF: return WOLF_PERIOD
		ARMOR: return ARMOR_PERIOD
		_: return GUARD_PERIOD

static func effect(kind: String, ability: String, hz: int) -> String:
	match ability:
		ARMOR:
			return "对重甲额外造成 %d 伤害" % ARMOR_BONUS
		WOLF:
			return "对半血及以下敌人额外造成 %d 伤害" % WOLF_BONUS
		SPIDER:
			return "命中减速 %d%%，持续 %d 秒" % [roundi((1.0-WEB_SPEED)*100), WEB_SECONDS]
		TOWER:
			if kind == TOWER:
				return "箭矢和齐射额外造成 %d 伤害" % TOWER_DAMAGE
			return "移动中也能远射，每 %.1f 秒造成 %d 伤害" % [float(TOWER_PERIOD)/hz, TOWER_DAMAGE]
		GUARD:
			return "命中额外造成 %d 伤害" % GUARD_BONUS
		PULSE:
			return "命中推迟敌人出手 %.1f 秒" % [float(STAGGER_STEPS)/hz]
		_:
			return ""


static func cost(deploy: bool) -> int:
	return DEPLOY_COST if deploy else TACTIC_COST

static func description(kind: String, deploy: bool) -> String:
	match kind:
		TOWER:
			return "自动射击，每箭 %d 伤害" % TOWER_DAMAGE if deploy else "齐射，全路 %d 伤害" % VOLLEY_DAMAGE
		GUARD, SPIDER, WOLF, ARMOR:
			return "驻守至阵亡" if deploy else "增援 %d 秒" % RESCUE_SECONDS
		_:
			return "法术无法驻城" if deploy else "震退全路，%d 伤害" % PULSE_DAMAGE
