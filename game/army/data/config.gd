extends RefCounted
## 雾谷首场试算。所有时间以模拟步计，位置以逻辑像素计。
const TICK_HZ := 20 # 步/秒
const STEP := 1.0 / TICK_HZ # 秒/步
const WINDOW := 60 * TICK_HZ # 步，生产窗右开
const MAP_WIDTH := 1000.0 # 像素
const GATE_X := 80.0 # 像素
const BARRACKS_X := 800.0 # 像素
const CAMP_X := 920.0 # 像素
const LANE_TOP := 0 # 路号
const LANE_BOTTOM := 1 # 路号
const LANE_Y := [245.0, 455.0] # 像素
const BRIDGE_LEFT := 450.0 # 像素
const BRIDGE_RIGHT := 550.0 # 像素
const DROP_MIN := 95.0 # 像素
const NEAR_END := 220.0 # 像素
const MID_END := 560.0 # 像素
const DROP_MAX := BARRACKS_X - 40.0 # 像素，留出敌方出生区
const MID_CHANNEL := 2 * TICK_HZ # 步
const FAR_CHANNEL := 4 * TICK_HZ # 步
const FRONT_WIDTH := 4 # 每侧同时近战只数
const ROW_GAP := 18.0 # 像素，候补排间距
const FILE_GAP := 9.0 # 像素，队列纵向间距
const GUARD_RADIUS := 175.0 # 像素，驻守迎敌距离
const MELEE := 32.0 # 像素，贴身距离
const SUPPRESS_LIMIT := 12 * TICK_HZ # 步/路
const GATE_HP := 800 # 点
const CAMP_HP := 1100 # 点
const POST_HP := 160 # 点，摧毁守备后通过
const MANA_CAP := 60 # 点
const START_MANA := 35 # 点
const MANA_PERIOD := 2 * TICK_HZ # 步/点
const KILL_BUDGET := 8 # 每波击杀入账上限，点
const RECYCLE_RATE := 0.10 # 单只参考价比例
const RECYCLE_CAP := 0.10 # 灵力上限比例
const REMOVE_COST := 4 # 灵力点/件
const LOAD_TIME := 25 # 每超载一点的间隔增幅，百分数
const LOAD_COST := 30 # 每超载一点的费用增幅，百分数
const BASE_PERIOD := 6 * TICK_HZ # 步/批
const BASE_COST := 10 # 灵力点/批
const CAPACITY := 1 # 负荷点
const ROOT := 2 * TICK_HZ # 步
const SLOW := 3 * TICK_HZ # 步，定身结束后
const SLOW_SPEED := 0.5 # 移速倍率
const FANG_THRESHOLD := 0.4 # 初始满血比例
const FANG_DAMAGE := 1.5 # 伤害倍率
const WING_SPEED := 1.25 # 移速倍率
const SPLIT_COUNT := 2 # 只/次
# 每行依次为生命（点）、伤害（点）、攻击间隔（步）、移速（像素/秒）、
# 射程（像素）、稳定时间（秒）、每秒衰败（初始生命比例，0 表示无衰败）。
const STATS := {
	"skeleton": [125, 25, 18, 48.0, MELEE, 30, 0.10],
	# 每秒伤害 50.6 → 47.7。脆弱的后排需要保护，白骨蜘蛛近身战死可裂生拦截。
	"spider": [13, 31, 13, 44.0, 155.0, 34, 0.10],
	"bone_thrall": [34, 12, 18, 55.0, MELEE, 9, 0.25],
	"bone_guard": [65, 10, 22, 28.0, MELEE, 0, 0.0],
	"armored": [185, 20, 25, 25.0, MELEE, 0, 0.0],
	"archer": [60, 15, 23, 32.0, 145.0, 0, 0.0],
	# 单蛛五击，缩短接敌时间，同时把攻门间隔放宽到 1 秒。分驻不救援损失 208 点。
	"wolf": [125, 13, 20, 160.0, MELEE, 0, 0.0],
}
