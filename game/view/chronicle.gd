extends RefCounted
## Camp information and campaign rewards. A choice is only a preview until confirmed.
const Watch = preload("res://sim/watch.gd")
const Cards = preload("res://data/cards.gd")
const Mark = preload("res://view/emblems.gd")
const PANEL := Color("#0c1b2ff7")
const GREY := Color("#4b6781")
const GOLD := Color("#ffdc93")
const ICE := Color("#93ebd8")
const TEXT := Color("#fff3d7")
const SOFT := Color("#b2c8d6")
const CORAL := Color("#ff9a82")
const RUNE := {
	"mirror":preload("res://art/relics/mirror.svg"), "echo":preload("res://art/relics/echo.svg"),
	"mutate":preload("res://art/relics/mutate.svg"), "kit":preload("res://art/relics/kit.svg"),
	"notes":preload("res://art/relics/notes.svg"), "lantern":preload("res://art/relics/lantern.svg"),
	"bounty":preload("res://art/relics/bounty.svg"), "hourglass":preload("res://art/relics/hourglass.svg")
}
const NIGHTS := ["初火","织魂","请君入城","异变","无冕之夜"]
const TRIAL_TITLE := "试炼指南"
const TRIAL_STEPS := [
	[Cards.TOWER,Cards.SPIDER,"蛛网箭塔 · 命中减速","把蜘蛛拖到箭塔上，确认合成"],
	[Cards.SPIDER,Cards.TOWER,"移动蜘蛛 · 边走边射","把箭塔拖到蜘蛛上，确认合成"],
	[Cards.SPIDER,"","首夜邀敌 · 提取能力","邀请织蛛群，守住后选「提取能力」得蛛囊"],
	[Cards.GUARD,Cards.SPIDER,"次夜整备 · 改造驻军","选驻城的普通守卫作主体，蛛囊作副材"]
]
const TIPS := [
	"守住三波，取得完整蜘蛛，下一夜可合成",
	"用箭塔和蜘蛛试配。交换主次会改变结果",
	"额外敌军自选，胜利后才能拿取能力",
	"有二次异变时，选一张成品加一种不同能力",
	"骨王蓄力可以打断，同时留意另一侧的敌军"
]

func draw(ui, s: Watch, compact: bool) -> void:
	var top := 43 if compact else 129
	var title := s.lord_name() if s.is_campaign else TRIAL_TITLE
	ui._words(title,-441,top,30,GOLD,ui.FACE)
	ui._words("种子 %d"%s.run_seed,434,top,22,SOFT)
	ui._words("第 %d / %d 夜    ·    %s"%[s.night,s.night_limit(),NIGHTS[s.night-1] if s.is_campaign else "雾谷"],0,top,24,TEXT,ui.FACE)
	ui._rule(top+36,345)
	var gift := "每夜首次击退重甲时，回复 2 点灵力" if s.is_campaign else "战前进入缝魂工坊，先选主体，再选副材"
	ui._words(gift,0,top+74,23,ICE)
	var acquired := PackedStringArray()
	for kind in s.acquired_cards():
		acquired.append(Cards.NAMES[kind])
	var deck_line := "尚未选取战后卡牌" if acquired.is_empty() else "战后获得    "+"   ·   ".join(acquired)
	ui._fit(deck_line if s.is_campaign else "点「交换」比较两种结果，确认后才消耗卡牌",0,top+114,21,1030,SOFT)
	for i in 4:
		var c := Vector2(-283 if i%2==0 else 283,top+212+135*(i/2))
		var r := Rect2(c-Vector2(270,60),Vector2(540,120))
		if not s.is_campaign:
			var step: Array = TRIAL_STEPS[i]
			ui._plate(r,PANEL,GREY)
			ui.card_face.draw_card(ui,Rect2(c-Vector2(244,50),Vector2(76,100)),step[0],step[1])
			ui._words(step[2],c.x+43,c.y-24,23,GOLD,ui.FACE)
			ui._fit(step[3],c.x+43,c.y+19,20,407,TEXT)
		elif i<s.relics.size():
			var key := s.relics[i]
			var row := s.relic_info(key)
			ui._plate(r,PANEL,GREY)
			ui.card_face.draw_item(ui,Rect2(c-Vector2(244,50),Vector2(76,100)),RUNE[key])
			var tag := ""
			if key=="mutate":
				tag = "  ·  可用" if s.can_mutate() else "  ·  已用"
			elif key=="kit":
				tag = "  ·  可用" if s.repair_cost()==0 else "  ·  本夜已用"
			ui._words(row.name+tag,c.x+39,c.y-24,23,GOLD,ui.FACE)
			ui._fit(row.effect,c.x+43,c.y+19,20,407,TEXT)
		else:
			ui._plate(r,Color("#091423d3"),Color("#324660"))
			ui._words("第 %d 夜后取得遗物"%(i+1),c.x,c.y,20,SOFT)
	var help: String = TIPS[s.night-1] if s.is_campaign else "合成与邀敌要在开战前完成，成品不能再次合成"
	if compact and not s.is_campaign:
		help = "战斗中可以暂停出牌，返回战场后仍保持暂停"
	ui._fit(help,0,top+457,22,1090,TEXT)

func guidance(ui, s: Watch) -> void:
	if s.is_final():
		var king := s.boss_status()
		var direction := "西门" if king.side==0 else "东门"
		ui._plate(Rect2(-583,301,1166,306),PANEL,Color("#a75e53"),21)
		Mark.image(ui,Mark.HALO,Vector2(-376,459),309,Color(1,.26,.22,.66))
		Mark.image(ui,Mark.KING,Vector2(-376,455),260)
		ui._words(king.name,150,355,35,GOLD,ui.FACE)
		ui._words("%s  ·  第 %d 秒  ·  %d 生命"%[direction,king.time,king.max_hp],150,416,24,CORAL)
		ui._fit("蓄力 4 秒。向同一侧打出震荡、缚影或临时援军",150,475,22,756,TEXT)
		ui._fit("也可集中伤害打断。半血后攻势更快，骨王突破即败",150,519,21,763,SOFT)
		ui._words("另一门仍有敌军，别把全部守军调走",0,659,21,ICE)
		return
	ui._words("首夜守城" if s.night==1 else "缝魂已开启",0,323,30,GOLD,ui.FACE)
	var samples := [Cards.TOWER,Cards.GUARD,Cards.PULSE] if s.night==1 else [Cards.TOWER,Cards.SPIDER,Cards.ARMOR]
	var titles := ["驻城","战术","持牌自动暂停"] if s.night==1 else ["蛛网箭塔","移动蜘蛛","修复调防"]
	var lines := [
		["起手两张塔，先在一侧驻城","第 3 秒回灵，再建另一侧"],
		["守卫牌可临时增援 6 秒","箭塔牌也能齐射整条路"],
		["点牌再点目标，或直接拖放","松开空白处取消，不花灵力"]
	] if s.night==1 else [
		["蜘蛛作副材，箭塔作主体","被击中的敌人会减速"],
		["交换主次保留蜘蛛步态","移动时也能远射"],
		["建筑受损后可以花金币修复","收回驻军后能重新部署"]
	]
	for i in 3:
		var x := (i-1)*387
		ui._plate(Rect2(x-182,365,364,225),PANEL,GREY)
		var ability: String = "" if s.night==1 or i==2 else samples[1-i]
		ui.card_face.draw_card(ui,Rect2(x-33,375,66,86),samples[i],ability)
		var has_key := s.night==1 and i<2
		if has_key:
			ui.card_face.price_key(ui,Vector2(x-32,483),i==0)
		ui._words(titles[i],x+23 if has_key else x,483,24,ICE,ui.FACE)
		ui._words(lines[i][0],x,526,20,TEXT)
		ui._words(lines[i][1],x,560,20,SOFT)
	ui._words(TIPS[s.night-1],0,654,22,GOLD)

func draft_type(s: Watch) -> String:
	if not s.is_campaign or s.is_final():
		return ""
	if s.chosen_card.is_empty(): return "draft"
	if s.chosen_relic.is_empty(): return "relic"
	return ""

func draft_layout(ui, s: Watch) -> void:
	var kind := draft_type(s)
	var rows := s.card_choices() if kind=="draft" else s.relic_choices()
	for i in rows.size():
		ui.boxes["take:"+rows[i]] = Rect2((i-1)*393-186,248,372,259)
	ui.boxes.collect = Rect2(-163,551,326,77)

func draft(ui, s: Watch, choice: String) -> void:
	var picking_card := draft_type(s)=="draft"
	var rows := s.card_choices() if picking_card else s.relic_choices()
	ui._words("选一张牌带到下一夜" if picking_card else "选一件持续生效的遗物",0,207,26,TEXT,ui.FACE)
	for i in rows.size():
		var key := rows[i]
		var rect: Rect2 = ui.boxes["take:"+key]
		var x := rect.get_center().x
		var active := choice == key
		ui._plate(rect,Color("#1d3543") if active else PANEL,GOLD if active else GREY,16)
		if active:
			ui._plate(rect.grow(-5),Color("#1d3543"),Color("#ac8155"),13)
		if picking_card:
			ui.card_face.draw_card(ui,Rect2(x-56,261,112,146),key,"","",-1,active)
			var deploy := "仅限战术" if Cards.is_spell(key) else "驻 2  "+Cards.description(key,true)
			ui._fit(deploy,x,435,20,337,TEXT)
			ui._fit("术 1  "+Cards.description(key,false),x,473,20,337,ICE)
		else:
			ui.card_face.draw_item(ui,Rect2(x-40,262,80,104),RUNE[key],active)
			var row := s.relic_info(key)
			ui._words(row.name,x,391,27,GOLD,ui.FACE)
			var text: String = row.effect
			var split := text.find("，")
			if split < 4 or split > 15: split = 12
			ui._fit(text.left(split) if text.length()>15 else text,x,430,21,335,TEXT)
			if text.length()>15:
				ui._fit(text.substr(split).trim_prefix("，"),x,467,21,335,TEXT)
	if choice.is_empty():
		ui._secondary("collect","请先选择",25,false)
	else:
		ui._primary("collect","确认取牌" if picking_card else "确认遗物",27)
	var hint := "确认前可改选，本局保留"
	if s.night==1:
		hint = "额外获得一张完整蜘蛛，下一夜可与箭塔合成"
	elif s.night==3 and not picking_card:
		hint = "选二次异变，可以给一件成品再添一种能力"
	ui._fit(hint,0,669,21,990,SOFT)

func recap(ui, s: Watch) -> void:
	if s.is_final():
		var history := s.history()
		var kills := 0
		var breaches := 0
		var ticks := 0
		var interrupts := 0
		for row in history:
			kills += int(row.kills)
			breaches += int(row.breaches)
			ticks += int(row.tick)
			interrupts += int(row.interrupts)
		var constructs: Array[int] = []
		for id in s.cards:
			if not s.trait_of(id).is_empty():
				constructs.append(id)
		_lineup(ui,s,constructs)
		Mark.image(ui,Mark.HALO,Vector2(-477,396),116,Color(1,.64,.25,.58))
		Mark.image(ui,Mark.FIRE,Vector2(-477,396),56)
		ui._words("五夜守成",-324,396,49,GOLD,ui.FACE)
		ui._words("无冕骨王已陨，雾谷重见天日",-356,460,22,TEXT)
		ui._plate(Rect2(-134,203,685,280),PANEL,GREY)
		ui._words("战报    ·    击退 %d    突破 %d    打断 %d"%[kills,breaches,interrupts],207,239,22,ICE)
		for i in history.size():
			var row := history[i]
			var extra := "未邀敌" if row.offer_id<0 else str(s.offers()[row.offer_id].name)
			if i==4: extra = s.boss_name()
			var y := 292 + i*39
			ui._words("第 %d 夜"%(i+1),-63,y,20,GOLD)
			ui._words(extra,95,y,20,SOFT)
			ui._words("击退 %d"%row.kills,276,y,20,TEXT)
			ui._words("城火 %d"%row.fire,451,y,20,TEXT)
		var seconds := int(ticks*Watch.STEP)
		ui._words("种子 %d    ·    战斗 %02d:%02d    ·    遗物 %d 件    ·    现有造物 %d 件"%[s.run_seed,seconds/60,seconds%60,s.relics.size(),constructs.size()],0,533,21,ICE)
		ui._primary("advance","结束远征",26)
		return
	ui._plate(Rect2(-450,222,900,261),PANEL,GREY,16)
	ui.card_face.draw_card(ui,Rect2(-420,266,132,172),s.chosen_card)
	ui.card_face.draw_item(ui,Rect2(288,266,132,172),RUNE[s.chosen_relic])
	ui._words("第 %d 夜战果"%s.night,0,270,30,GOLD,ui.FACE)
	ui._words("新牌  "+Cards.NAMES[s.chosen_card]+"     ·     遗物  "+str(s.relic_info(s.chosen_relic).name),0,333,25,ICE)
	var result := "本夜未邀请额外敌军"
	var loot := s.loot()
	if not loot.is_empty():
		result = {"revive":"复活 "+loot.reward,"extract":"获得 "+loot.material,"sell":"变卖获得 %d 金币"%loot.gold}[loot.action]
	elif s.night==1:
		result = "获得完整蜘蛛，缝魂工坊已解锁"
	elif s.night==2:
		result = "侦察时可额外邀请一支敌军"
	ui._words(result,0,394,22,TEXT)
	ui._words("城火与驻军生命回满，建筑耐久与牌组保留",0,448,19,SOFT)
	ui._primary("advance","第 %d 夜整备"%(s.night+1),26)

func _lineup(ui, s: Watch, constructs: Array[int]) -> void:
	# Up to three recent constructs fit beside the history. Runs without
	# fusion still have real card picks from the preceding nights.
	var picks := s.acquired_cards()
	var count := mini(3,picks.size() if constructs.is_empty() else constructs.size())
	for i in count:
		var x := -356 + (i-(count-1)*.5)*135
		var rect := Rect2(x-60,194,120,156)
		if constructs.is_empty():
			ui.card_face.draw_card(ui,rect,picks[picks.size()-count+i])
		else:
			var id := constructs[constructs.size()-count+i]
			ui.card_face.draw_card(ui,rect,s.kind(id),s.trait_of(id),s.second_of(id),-1,false,id in s.damaged)
