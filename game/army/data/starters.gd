extends RefCounted
## 编组只规定上、下路的基础卡。营级、地块和资源统一由 City 创建。
const DEF := {
	"default": {"name":"骸骨与织蛛", "units":["skeleton","spider"],
		"condition":"默认开放", "requires":""},
	"archer_vanguard": {"name":"骸骨与骨弓", "units":["skeleton","archer"],
		"condition":"骨弓主体造物通关一波", "requires":"archer_fused_cleared"},
	"wolf_pack": {"name":"疾狼与织蛛", "units":["wolf","spider"],
		"condition":"雾谷五波通关", "requires":"fog_clear"},
}
const RESERVED := {"chapters":[], "lords":[], "blueprints":[]}
const MEDALS := {
	"first_graft": {"name":"初试缝魂", "condition":"首次确认融合"},
	"archer_fusion": {"name":"骨弓异变", "condition":"首次以骨弓手为主体融合"},
	"fog_clear": {"name":"雾谷破晓", "condition":"雾谷五波通关"},
	"flawless_gate": {"name":"满门凯旋", "condition":"通关时城门满血"},
	"third_barrack": {"name":"战中奇兵", "condition":"战斗中增建兵营"},
	"collector_3": {"name":"缝魂学徒", "condition":"累计造出三种不同造物"},
}
