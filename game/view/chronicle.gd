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
const ENEMY_ICONS := {
	"b":preload("res://art/units/bone.svg"), "s":preload("res://art/units/spider.svg"),
	"B":Mark.ARMOR, "w":Mark.WOLF, "K":Mark.KING
}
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

const COLLECT := Rect2(-163,570,326,74)

static func choice_rect(index: int) -> Rect2:
	return Rect2((index-1)*398-188,177,376,374)

# One cut-cloth surround for contracts, rewards and the final collection.
func frame(ui, rect: Rect2, selected: bool, contract := false) -> void:
	var trim := GOLD if selected else Color("#82606a") if contract else GREY
	var fill := Color("#202439") if contract else Color("#0e2135")
	if selected:
		Mark.image(ui,Mark.HALO,rect.get_center(),rect.size.x*1.65,Color(GOLD,.5))
		ui._plate(rect.grow(3),Color("#8c2531") if contract else Color("#744725"),GOLD,21)
		trim = Color("#ff7060") if contract else GOLD
	ui._plate(rect,fill,trim,18)
	var a := rect.position
	var b := rect.end
	for y in [a.y+7,b.y-7]:
		ui.draw_dashed_line(Vector2(a.x+20,y),Vector2(b.x-20,y),Color(trim,.65),1.5,5)
	for x in [a.x+7,b.x-7]:
		ui.draw_dashed_line(Vector2(x,a.y+20),Vector2(x,b.y-20),Color(trim,.65),1.5,5)
		for y in [a.y+15,b.y-15]:
			ui._gem(x+(6 if x<a.x+10 else -6),y,4,trim)
	if selected:
		Mark.image(ui,Mark.HALO,rect.get_center(),rect.size.x*1.12,Color(trim,.28))

func coins(ui, center: Vector2, scale: float) -> void:
	Mark.image(ui,Mark.HALO,center,272*scale,Color("#ffa6278c"))
	for stack in 3:
		var pos := center+Vector2([-53,1,47][stack],[35,24,53][stack])*scale
		var n: int = [5,9,4][stack]
		for i in n:
			ui.draw_set_transform(pos-Vector2(0,10*i)*scale,0,Vector2(1,.38)*scale)
			ui.draw_circle(Vector2(0,8),38,Color("#642e21"),true,-1,true)
			ui.draw_circle(Vector2(0,4),36,Color("#cc722b"),true,-1,true)
			ui.draw_circle(Vector2(0,-5),36,Color("#ffda74"),true,-1,true)
		ui.draw_circle(Vector2(0,-5),29,Color("#cb7229"),true,-1,true)
		ui.draw_circle(Vector2(0,-5),24,GOLD,true,-1,true)
	ui.draw_set_transform(center+Vector2(-10,21)*scale,.22,Vector2.ONE*scale)
	for pair in [[42,"#753f22"],[39,"#fff0a4"],[35,"#ec9a32"],[30,"#a95426"],[27,"#ffc249"]]:
		ui.draw_circle(Vector2.ZERO,pair[0],Color(pair[1]),true,-1,true)
	ui.draw_circle(Vector2.ZERO,32,Color("#fff2b3"),false,2,true)
	ui.draw_set_transform(Vector2.ZERO)
	Mark.image(ui,Mark.FIRE,center+Vector2(-10,21)*scale,43*scale)
	for offset in [Vector2(-54,-33),Vector2(36,-73),Vector2(76,4)]:
		var p: Vector2 = center+offset*scale
		ui.draw_line(p-Vector2(0,10)*scale,p+Vector2(0,10)*scale,TEXT,2,true)
		ui.draw_line(p-Vector2(7,0)*scale,p+Vector2(7,0)*scale,TEXT,2,true)

func draft_layout(ui, s: Watch) -> void:
	var rows := s.card_choices() if draft_type(s)=="draft" else s.relic_choices()
	for i in rows.size():
		ui.boxes["take:"+rows[i]] = choice_rect(i)
	ui.boxes.collect = COLLECT

func draft(ui, s: Watch, choice: String) -> void:
	var picking_card := draft_type(s)=="draft"
	var rows := s.card_choices() if picking_card else s.relic_choices()
	ui._words("选一张牌带到下一夜" if picking_card else "选一件持续生效的遗物",0,145,26,TEXT,ui.FACE)
	for key in rows:
		var rect: Rect2 = ui.boxes["take:"+key]
		var x := rect.get_center().x
		var active := choice == key
		frame(ui,rect,active)
		if picking_card:
			ui.card_face.draw_card(ui,Rect2(x-94,200,188,245),key,"","",-1,active)
			var deploy := "仅限战术" if Cards.is_spell(key) else "驻 2  "+Cards.description(key,true)
			ui._fit(deploy,x,472,20,337,TEXT)
			ui._fit("术 1  "+Cards.description(key,false),x,511,20,337,ICE)
		else:
			var p := Vector2(x,304)
			Mark.image(ui,Mark.HALO,p,320,Color(GOLD,.65 if active else .35))
			for radius in [91,98]:
				ui.draw_arc(p,radius,0,TAU,72,Color(GOLD,.72 if active else .36),1.5,true)
			for i in 12:
				var point := p+Vector2.from_angle(TAU*i/12)*98
				ui._gem(point.x,point.y,6 if i%3==0 else 3,GOLD)
			Mark.image(ui,RUNE[key],p,169)
			var row := s.relic_info(key)
			ui._words(row.name,x,436,29,GOLD,ui.FACE)
			var text: String = row.effect
			var split := text.find("，")
			if split < 4 or split > 15: split = 12
			ui._fit(text.left(split) if text.length()>15 else text,x,476 if text.length()>15 else 492,21,335,TEXT)
			if text.length()>15:
				ui._fit(text.substr(split).trim_prefix("，"),x,510,21,335,TEXT)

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
		_victory(ui,s)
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

func _victory(ui, s: Watch) -> void:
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
	var seconds := int(ticks*Watch.STEP)
	var trophy := Vector2(-162,54)
	Mark.image(ui,Mark.HALO,trophy,168,Color("#ff8a38be"))
	ui.draw_circle(trophy,41,GOLD,false,2,true)
	Mark.image(ui,Mark.KING,trophy,75)
	ui._words("五 夜 守 成",12,47,46,GOLD,ui.FACE)
	ui._words("无冕骨王已陨，雾谷重见天日",34,96,21,TEXT,ui.FACE)
	ui._words("种子 %d     ·     战斗 %02d:%02d"%[s.run_seed,seconds/60,seconds%60],427,56,20,SOFT)
	ui._rule(128,488)
	_lineup(ui,s)
	ui._words("累计击退 %d    ·    突破 %d    ·    打断 %d"%[kills,breaches,interrupts],306,165,22,ICE)
	var offers := s.offers()
	for i in history.size():
		var row := history[i]
		var y := 224+i*75
		var boss: bool = row.night==Watch.Journey.NIGHTS
		ui._plate(Rect2(24,y-33,566,66),Color("#322432") if boss else PANEL,Color("#b88154") if boss else GREY)
		if i>0:
			ui.draw_line(Vector2(58,y-56),Vector2(58,y-17),GOLD,2,true)
		ui._gem(58,y,20,GOLD)
		ui._gem(58,y,17,PANEL)
		ui._words(str(row.night),58,y,19,GOLD)
		ui._words(NIGHTS[row.night-1],133,y,21,TEXT,ui.FACE)
		if boss or row.offer_id>=0:
			var icon: Texture2D = Mark.KING if boss else ENEMY_ICONS[offers[row.offer_id].code]
			Mark.image(ui,icon,Vector2(213,y),47)
			ui._words(s.boss_name() if boss else offers[row.offer_id].name,282,y,19,GOLD if boss else CORAL)
		else:
			ui._words("未邀敌",263,y,19,SOFT)
		ui._words("击退 %d"%row.kills,382,y,20,TEXT)
		Mark.image(ui,Mark.FIRE,Vector2(461,y),34)
		ui._words(str(row.fire),523,y-8,20,GOLD)
		ui.draw_rect(Rect2(484,y+9,78,6),GREY)
		ui.draw_rect(Rect2(484,y+9,78.0*row.fire/Watch.FIRE_MAX,6),GOLD)
	ui._words("终夜击退 %d    ·    突破 %d"%[s.kills,s.breaches],-375,611,21,SOFT)
	ui._words("城火 %d / %d    ·    金币 %d"%[s.fire,Watch.FIRE_MAX,s.gold],375,611,21,SOFT)
	ui._primary("advance","结束远征",26)

func _lineup(ui, s: Watch) -> void:
	var builds: Array[int] = []
	for id in s.cards:
		if not s.trait_of(id).is_empty():
			builds.append(id)
	var picks := s.acquired_cards()
	var count := mini(4,picks.size() if builds.is_empty() else builds.size())
	var caption := "本局选牌    ·    未缝合" if builds.is_empty() else "本局缝合阵容    ·    %d 件"%builds.size()
	frame(ui,Rect2(-594,150,596,411),false)
	ui._words(caption,-296,185,26,GOLD,ui.FACE)
	var width := 134 if count==4 else 162
	for i in count:
		var x := -296 + (i-(count-1)*.5)*(width+8)
		var rect := Rect2(x-width*.5,319-width*.65,width,width*1.3)
		if builds.is_empty():
			ui.card_face.draw_card(ui,rect,picks[picks.size()-count+i])
		else:
			var id := builds[builds.size()-count+i]
			ui.card_face.draw_card(ui,rect,s.kind(id),s.trait_of(id),s.second_of(id),-1,false,id in s.damaged,false,true,false)
	ui.draw_line(Vector2(-558,438),Vector2(-34,438),GREY,1.5)
	ui._words("领主遗物",-509,482,21,GOLD,ui.FACE)
	ui._words("%d 件"%s.relics.size(),-509,513,19,SOFT)
	for i in s.relics.size():
		var key := s.relics[i]
		var x := -394+i*101
		Mark.image(ui,Mark.HALO,Vector2(x,481),94,Color(GOLD,.29))
		Mark.image(ui,RUNE[key],Vector2(x,479),61)
		ui._fit(s.relic_info(key).name,x,524,18,96,TEXT)
