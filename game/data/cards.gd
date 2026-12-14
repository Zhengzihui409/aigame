extends RefCounted
## The opening recipe is immutable. Watch allocates an independent ID for every copy.
const TOWER := "tower"
const GUARD := "guard"
const PULSE := "pulse"
const SPIDER := "spider"
const WOLF := "wolf"
const ARMOR := "armor"
const FROST := "frost"
const BELL := "bell"
const MINT := "mint"
const FURNACE := "furnace"
const HEALER := "healer"
const RAVEN := "raven"
const BIND := "bind"
const HEAL := "heal"
const CHAIN := "chain"
const BUILDINGS := [TOWER,FROST,BELL,MINT,FURNACE]
const SPELLS := [PULSE,BIND,HEAL,CHAIN]
const FIGHTER_CODES := {HEALER:"m",RAVEN:"r",GUARD:"g", SPIDER:"a", ARMOR:"h", WOLF:"f"}
const NAMES := {FROST:"霜灯", BELL:"送葬钟楼", MINT:"铸币坊", FURNACE:"熔炉",
	HEALER:"愈师", RAVEN:"渡鸦", BIND:"缚影", HEAL:"愈火", CHAIN:"连锁",
	WOLF:"疾狼", ARMOR:"重甲兵", SPIDER: "蜘蛛", TOWER: "箭塔", GUARD: "守卫", PULSE: "震荡"}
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
const PERIODS := {TOWER:TOWER_PERIOD,FROST:44,BELL:40,MINT:60,FURNACE:54,
	GUARD:GUARD_PERIOD,SPIDER:SPIDER_PERIOD,WOLF:WOLF_PERIOD,ARMOR:ARMOR_PERIOD,
	HEALER:24,RAVEN:18}
const PREFIX := {FROST:"寒霜", BELL:"丧钟", MINT:"镀金", FURNACE:"炽热",
	HEALER:"圣佑", RAVEN:"鸦羽", BIND:"缠绕", HEAL:"回春", CHAIN:"雷鸣",
	WOLF:"追击", ARMOR:"穿甲", SPIDER:"蛛网", TOWER:"连弩", PULSE:"震击", GUARD:"重刃"}

static func is_building(kind: String) -> bool:
	return kind in BUILDINGS

static func is_spell(kind: String) -> bool:
	return kind in SPELLS

static func is_fighter(kind: String) -> bool:
	return FIGHTER_CODES.has(kind)

static func title(kind: String, ability: String) -> String:
	if ability == TOWER and kind == SPIDER:
		return "移动蜘蛛"
	return str(PREFIX.get(ability,"")) + str(NAMES.get(kind,""))

static func period(kind: String) -> int:
	return PERIODS.get(kind,GUARD_PERIOD)

static func effect(kind: String, ability: String, hz: int) -> String:
	if kind == BELL and ability == SPIDER:
		return "响钟时定身同路敌人 2 秒"
	match ability:
		FROST: return "命中减速 50%，持续 1 秒"
		BELL: return "命中首个目标时同路再受 3 伤害"
		MINT: return "每夜首次命中获得 2 金"
		FURNACE: return "命中额外灼烧 3 秒，共 9 伤害"
		HEALER: return "命中使同路驻军回复 4 生命"
		RAVEN: return "命中时对另一名敌人造成 8 伤害"
		BIND: return "命中定身 0.5 秒"
		HEAL: return "每夜首次命中恢复 15 城火"
		CHAIN: return "命中同时对另一路前敌造成 5 伤害"
		ARMOR:
			return "对重甲额外造成 %d 伤害" % ARMOR_BONUS
		WOLF:
			return "对半血及以下敌人额外造成 %d 伤害" % WOLF_BONUS
		SPIDER:
			return "命中减速 %d%%，持续 %d 秒" % [roundi((1.0-WEB_SPEED)*100), WEB_SECONDS]
		TOWER:
			if is_building(kind):
				return "命中额外造成 %d 伤害" % TOWER_DAMAGE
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
		FROST: return "全路 8 伤并减速" if deploy else "冰封全路 3 秒并伤 14"
		BELL: return "敌亡响钟，全路 20 伤" if deploy else "全路 26 伤并定身 2 秒"
		MINT: return "每 3 秒射击，每 9 秒赚 1 金" if deploy else "全路 16 伤并回 2 灵"
		FURNACE: return "全路 14 伤并灼烧" if deploy else "全路 32 伤并灼烧"
		HEALER: return "迎敌并治疗同路友军" if deploy else "治疗并增援 6 秒"
		RAVEN: return "远射后排敌人" if deploy else "远射增援 6 秒"
		BIND: return "法术无法驻城" if deploy else "定身全路 4 秒，12 伤"
		HEAL: return "法术无法驻城" if deploy else "恢复 20 城火与同路 36 生命"
		CHAIN: return "法术无法驻城" if deploy else "前 3 名敌人各受 36 伤"
		GUARD, SPIDER, WOLF, ARMOR:
			return "驻守至阵亡" if deploy else "增援 %d 秒" % RESCUE_SECONDS
		_:
			return "法术无法驻城" if deploy else "震退全路，%d 伤害" % PULSE_DAMAGE
