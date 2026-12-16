extends RefCounted
const ArmyTheme = preload("res://army/view/army_theme.gd")
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const City = preload("res://army/sim/army_city.gd")
const Lords = preload("res://army/data/lords.gd")
const Organs = preload("res://army/data/organs.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const Hub = preload("res://army/view/army_hub_ui.gd")
const Starters = preload("res://army/data/starters.gd")
const RESULTS := {"VICTORY_BREACH":"提前破营","VICTORY_DEFEND":"守城功成","VICTORY_SIEGE":"攻破要塞",
	"VICTORY_HOLD":"坚守功成","VICTORY_BOSS":"骨王伏诛","DEFEAT":"城门失守","DEFEAT_TIMEOUT":"攻城超时"}
var selected := ""
var modal := ""
var target := ""
var choice := ""
var rank_by := "organ_triggers"
var discovery_page := 0


func back() -> bool:
	if not modal:
		return false
	modal = ""
	return true


func act(u,key: String) -> bool:
	var id := key.get_slice("/",1)
	var p := {}
	match key.get_slice("/",0):
		"menu","ledger": modal = key
		"findings":
			discovery_page = 0
			modal = key
		"find_more": discovery_page = int(id)
		"close": back()
		"pick": selected = id
		"claim": p = u.run.choose_unit(selected)
		"pass": modal = "pass"
		"pass_yes": p = u.run.choose_unit("")
		"remain":
			target = id
			choice = key.get_slice("/",2)
			modal = "confirm"
		"accept": p = u.run.confirm_remains(target,choice)
		"next":
			if u.run.finish_reward(false):
				return true
			modal = "skip"
		"finish": return u.run.finish_reward(true)
		"rank": rank_by = id
		"wave":
			target = id
			modal = "wave"
	if p:
		if not p.ok:
			u.tell(p.reason)
		else:
			u.sound.play("forge" if p.has("organ") else "summon")
			modal = ""
		return p.ok
	return false


static func receipt(p: Dictionary) -> String:
	match p.action:
		"revive": return "获得 "+Units.DEFS[p.revive_kind].name
		"extract": return "获得 "+Organs.DEFS[p.organ].name
		"store": return "已寄存"
	return "+%d金"%p.gold_gain


static func fee(u,action: String,p: Dictionary) -> String:
	match action:
		"revive": return "复活 "+u.RogueUI.price(p,"灵")
		"extract": return "提取 "+u.RogueUI.price(p,"灵")
		"abandon": return "放弃 +%d金"%p.gold_gain
	return "寄存"


static func remains(u,item: Dictionary,r: Rect2,stored := false) -> void:
	var x := r.position.x
	var y: float = r.position.y
	u.hud._plate(u,r,u.INK,u.hud.BRONZE)
	ArmyTheme.draw_unit_wc(u,item.kind,Rect2(x+14,y+9,86,79),true)
	u.label(Units.DEFS[item.kind].name,x+164,y+48,19,u.CREAM,true)
	var span := 36 if stored and item.pool.size()>2 else 48
	for i in item.pool.size():
		u._draw_organ_badge(u,item.pool[i],Rect2(x+(213 if stored else 333)+i*(span+4),y+48-span/2.0,span,span))
	var actions := ["revive","extract","abandon"] if stored else ["revive","extract","store","abandon"]
	for i in actions.size():
		var key: String = actions[i]
		var p: Dictionary = u.run.preview_remains(item.id,key)
		var rect := Rect2(x+13+121*i,y+102,114,51)
		if stored:
			rect = Rect2(x+333+[0,157,274][i],y+22,[150,110,112][i],55)
		u.button("remain/"+item.id+"/"+key,rect,fee(u,key,p),("ice" if i<2 else "") if p.ok else "off")


static func confirm(u,id: String,action: String) -> void:
	var p: Dictionary = u.run.preview_remains(id,action)
	var x: float = u.width/2
	u.dialog(648,340)
	u.label(Units.DEFS[p.revive_kind].name+" · 遗骸",x,246,26,u.GOLD,true)
	var text := ""
	match action:
		"extract":
			var names := PackedStringArray()
			for part in p.pool:
				names.append(Organs.DEFS[part].name)
			text = "随机获得  "+" / ".join(names)
		"revive": text = "获得 "+Units.DEFS[p.revive_kind].name
		"store": text = "停尸 %d / %d"%[u.prep.morgue.size()+1,u.prep.morgue_capacity]
		"abandon": text = "放弃遗骸"
	u.label(text,x,333,22,u.CREAM)
	if p.cost:
		u.label("余 %d 灵"%(u.prep.mana-p.cost),x,382,19,u.ICE)
	u.button("close",Rect2(x-268,431,240,60),"取消")
	u.button("accept",Rect2(x+28,431,240,60),fee(u,action,p),"gold" if p.ok else "off",22)


func _outcome(h: Dictionary) -> String:
	if h.result=="VICTORY_BOSS" and h.get("boss_kind","") in Units.STAGE_BOSSES:
		return h.boss_name+"伏诛"
	return RESULTS[h.result]


func _first(r: Dictionary) -> String:
	return "无" if r.first_gate_hit_tick < 0 else "%.1fs"%(r.first_gate_hit_tick*C.STEP)


func draw(u) -> void:
	var x: float = u.width/2
	var d: Dictionary = u.run.d
	if d.phase == Campaign.REWARD:
		if not u.bound_battle:
			ArmyTheme.draw_scene(u,"battle_valley",Rect2(0,0,u.width,720))
		u.draw_rect(Rect2(0,0,u.width,720),Color("030c18a0"))
		_reward(u,x,d.reward,d.history.back())
	else:
		ArmyTheme.draw_scene(u,"migrate_king" if d.phase==Campaign.CAMPAIGN_WIN else "battle_valley",Rect2(0,0,u.width,720),u.width>1440)
		u.draw_rect(Rect2(0,0,u.width,720),Color("020c19c4"))
		_recap(u,x,d.report)
	match modal:
		"findings": _findings(u,x)
		"confirm": confirm(u,target,choice)
		"menu": u.menu()
		"ledger":
			var r: Dictionary = d.history.back().recycle
			u.dialog(634,330)
			u.label("灵魂回收",x,252,28,u.GOLD,true)
			for i in 4:
				var cx: float = x+(i-1.5)*133
				u.label(["理论","上限","空余","实收"][i],cx,323,19,u.MUTED)
				u.label("%.2f"%[r.theoretical,r.cap,r.space,r.received][i],cx,370,24,u.ICE)
			u.button("close",Rect2(x-117,435,234,52),"返回")
		"skip","pass":
			var rw: Dictionary = d.reward
			var parts := []
			if not rw.picked:
				parts.append("跳过未选兵种")
			if modal=="skip" and rw.remains:
				parts.append("放弃剩余遗骸  +%d金"%(C.ABANDON*rw.remains.size()))
			u.dialog(702,274)
			u.label("，".join(parts),x,310,23,u.RED,true)
			u.button("close",Rect2(x-273,389,243,60),"取消")
			u.button("finish" if modal=="skip" else "pass_yes",Rect2(x+30,389,243,60),"确认跳过","gold",22)
		"wave":
			var r: Dictionary = d.history[int(target)]
			u.dialog(650,532)
			u.label(r.name+" · "+_outcome(r),x,156,27,u.GOLD,true)
			u.label("上路 %d    下路 %d    首损 %s"%[r.gate_damage_by_lane[0],r.gate_damage_by_lane[1],_first(r)],x,218,21)
			var kinds: Array = r.gate_damage_by_kind.keys()
			for i in kinds.size():
				var kind: String = kinds[i]
				var cx := x if kinds.size()<=5 else x+(i%2-0.5)*265
				var row := i if kinds.size()<=5 else floori(i/2.0)
				u.label(Units.DEFS[kind].name+"    门伤 %d"%r.gate_damage_by_kind[kind],cx,266+row*38,20,u.RED)
			u.label(_ledger(r),x,487,20,u.GOLD)
			u.button("close",Rect2(x-110,542,220,54),"返回")


func _ledger(h: Dictionary) -> String:
	var r: Dictionary = h.get("roguelike",{})
	var e: Dictionary = r.get("effect",{})
	match e.get("event_id",""):
		"mine_iou": return "借据 +%d金   ·   偿还 %d金   ·   本波收入 %d金"%[e.advance,-r.mine_iou,h.gold_income]
		"gatekeeper_bet": return "押 %d金   ·   返 %d金   ·   本波收入 %d金"%[e.stake,r.gatekeeper_bet,h.gold_income]
	return ""


func _reward(u,x: float,r: Dictionary,h: Dictionary) -> void:
	u.panel(Rect2(x-609,19,1218,81))
	u.label("第 %d 波 · "%u.run.d.wave_index+_outcome(h),x-472,58,22,u.CREAM,true)
	var ledger := _ledger(h)
	var prize: int = h.get("stage_trophy_gold",0)
	var bounty: int = h.get("bounty_gold",0)
	u.icon("gold",Vector2(x-310,57),44)
	u.label("+%d"%h.gold_income,x-248,43 if prize or bounty else 57,24,u.GOLD)
	if prize or bounty:
		u.label("含赏金 %d"%(prize+bounty),x-239,76,18,u.MUTED)
	u.icon("soul",Vector2(x-149,57),43)
	u.button("ledger",Rect2(x-121,33,132,52),"回收 +%d"%h.recycle.received,"ice",19)
	if ledger:
		u.label(ledger,x+271,57,18,u.CREAM)
	else:
		u.label("门伤 %d   ·   击杀 %d"%[h.gate_damage_by_lane[0]+h.gate_damage_by_lane[1],h.kills],x+255,57,20)
	u.button("menu",Rect2(x+520,33,72,52),"菜单")
	u.label("援军 · 三选一",x-488,145,24,u.CREAM,true)
	if h.get("blueprint_unlocked","")=="furnace":
		u.icon("blueprint",Vector2(x-321,144),58)
		u.label("血肉熔炉蓝图",x-194,144,22,u.GOLD,true)
		ArmyTheme.draw_building_wc(u,"furnace",Rect2(x-97,105,86,76))
	u.label("遗骸  %d"%r.remains.size(),x+183,145,23,u.CREAM,true)
	u.label("%d 金"%u.prep.gold,x+375,145,20,u.GOLD)
	u.label("%d / %d 灵"%[u.prep.mana,u.prep.mana_cap],x+535,145,20,u.ICE)
	for i in r.choices.size():
		var k: String = r.choices[i]
		var cx: float = x-496+229*i
		var card := City.resolve_card(u.prep,Units.card("",k))
		var active: bool = k == (r.picked if r.picked else selected)
		var rect := Rect2(cx-109,189,218,360)
		if active:
			rect.position.y -= 10
			u.diamond(Vector2(cx,rect.position.y-4),9,u.ICE)
		ArmyTheme.parchment_card(u,rect,active)
		var y := rect.position.y
		var ink := ArmyTheme.PARCHMENT_INK
		u.label(card.name,cx,y+37,24,ink,true)
		u.portrait(card,Rect2(cx-89,y+62,178,153),active)
		u._draw_organ_badge(u,card.native,Rect2(cx-79,y+228,47,47))
		u.label(Organs.DEFS[card.native].name,cx+29,y+251,19,ink,true)
		u.hud._mark(u,Vector2(cx-74,y+300),"HOLD",Color("325664"),.55)
		u.hud._mark(u,Vector2(cx+20,y+300),"ATTACK",Color("873627"),.55)
		u.label(str(card.hp),cx-35,y+300,19,ink)
		u.label(str(card.damage),cx+60,y+300,19,ink)
		u.label("每批 %d   ·   召援 %d灵"%[card.batch,card.cost],cx,y+333,18,ink)
		if not r.picked:
			u.regions["pick/"+k] = rect
		elif not active:
			u.draw_rect(rect.grow(-5),Color("060918ae"))
	for i in r.remains.size():
		remains(u,r.remains[i],Rect2(x+106,189+i*188,504,172))
	for i in r.receipts.size():
		var p: Dictionary = r.receipts[i]
		var y: int = 189+(i+r.remains.size())*188
		u.panel(Rect2(x+106,y,504,172),u.PANEL,u.EDGE,true)
		u.label(receipt(p),x+358,y+85,25,u.ICE,true)
	if not r.remains and not r.receipts:
		u.icon("bone_marrow",Vector2(x+358,334),97)
		u.label("无遗骸",x+358,422,22,u.MUTED,true)
	if not r.picked:
		u.button("pass",Rect2(x-595,598,171,65),"跳过")
		u.button("claim",Rect2(x-406,598,453,65),"免费招募","gold" if selected else "off",23)
	else:
		u.label("已跳过" if r.picked=="skip" else "获得 "+Units.DEFS[r.picked].name,x-261,630,24,u.ICE,true)
	var junction: bool = u.run.d.mode == Campaign.CHAPTER and h.stage_wave == h.stage_waves
	u.button("next",Rect2(x+106,598,504,65),"选择路线" if junction else "下一波整备","primary" if r.picked and not r.remains else "",23)


func _recap(u,x: float,d: Dictionary) -> void:
	var won: bool = d.phase == Campaign.CAMPAIGN_WIN
	var tint: Color = u.GOLD if won else u.RED
	var chapter: bool = d.mode == Campaign.CHAPTER
	u.sigil(Vector2(x-548,67),39,tint)
	u.hud._mark(u,Vector2(x-548,67),"HOLD" if won else "skull",tint,1.25)
	u.label("雾谷通关" if won else RESULTS[d.waves.back().result],x-383,63,39,tint,true)
	if d.get("difficulty","normal")=="blood_moon":
		u.blood_tag(Vector2(x-237,63))
	var progress: String = d.stages_cleared+(" 关" if chapter else " 波")
	u.label("通过 %s     耗时 %.1fs     击杀 %d     城门 %d / %d"%[progress,d.total_ticks*C.STEP,d.kills,d.city.gate_hp,C.GATE_HP],x+161,44 if chapter else 63,22)
	if chapter:
		u.label(u.route_text(d),x+161,91,23,u.GOLD,true)
	u.panel(Rect2(x-607,132,702,365),u.PANEL,u.EDGE,true)
	u.label("战线",x-526,159,21,u.GOLD,true)
	u.label("首损",x-348,159,19,u.MUTED)
	u.label("门伤   上 / 下",x-192,159,19,u.MUTED)
	u.label("首要威胁",x-23,159,19,u.MUTED)
	var stride := minf(39.0,307.0/d.waves.size())
	for i in d.waves.size():
		var r: Dictionary = d.waves[i]
		var y: float = 178+(i+0.5)*stride
		var a: Dictionary = r.gate_damage_by_kind
		var top := ""
		for k in a:
			if a[k]>a.get(top,0):
				top = k
		u.regions["wave/%d"%i] = Rect2(x-589,y-stride/2,661,stride)
		var number: String = "%d-%d"%[r.stage_index,r.stage_wave] if chapter else str(i+1)
		u.label("%s   %s"%[number,r.name.trim_prefix("血月 · ")],x-514,y,19,u.CREAM,true)
		u.label(_first(r),x-348,y,18,u.MUTED)
		u.label("%d / %d"%r.gate_damage_by_lane,x-192,y,19,u.RED if top else u.MUTED)
		u.label("%s %d"%[Units.DEFS[top].name,a[top]] if top else "无",x-23,y,18,u.RED if top else u.MUTED)
	u.panel(Rect2(x+113,132,494,365),u.PANEL,u.EDGE,true)
	for i in 2:
		var key: String = ["organ_triggers","organ_amounts"][i]
		u.button("rank/"+key,Rect2(x+139+i*226,153,216,43),["触发次数","收益点数"][i],"ice" if rank_by==key else "")
	var stats: Dictionary = d[rank_by]
	var ids := stats.keys()
	ids.sort_custom(func(a,b): return stats[a]>stats[b])
	if not ids:
		u.label("暂无记录",x+360,339,20,u.MUTED)
	for i in ids.size():
		var id: String = ids[i]
		var rows := maxi(5,ceili(ids.size()/2.0))
		var cx: float = x+145+floori(float(i)/rows)*226
		var y: float = 209+(i%rows+0.5)*270/rows
		u._draw_organ_badge(u,id,Rect2(cx,y-17,34,34))
		u.label(Organs.DEFS[id].name,cx+88,y)
		u.label(str(stats[id]),cx+173,y,19,u.ICE)
	var step := minf(324,1220.0/d.lineup.size())
	for i in d.lineup.size():
		var c: Dictionary = d.lineup[i].card
		var cx: float = x+step*(i-(d.lineup.size()-1)*0.5)
		if c:
			u.face(c,cx-77,546,73)
			u.label(c.name,cx+44,519,19,u.CREAM,true)
			for j in c.organs.size():
				u._draw_organ_badge(u,c.organs[j],Rect2(cx-23+(j%5)*28,532+floori(j/5.0)*29,28,28))
		else:
			u.label("空营",cx,542,21,u.MUTED,true)
	_discoveries(u,x)
	var lord_id: String = u.RogueUI.lord(u.run.d)
	ArmyTheme.draw_lord_art(u,lord_id,Rect2(x-596,649,54,54))
	u.label(Lords.DEFS[lord_id].name,x-443,662,19,u.GOLD,true)
	u.label("种子 %d"%u.run.d.run_seed,x-443,689,18,u.MUTED)
	u.button("home",Rect2(x-325,648,310,56),"返回主城","gold",24)
	u.button("retry",Rect2(x+8,648,256,56),"同种子重试","",21)
	u.button("again",Rect2(x+288,648,283,56),"再来一局","",21)


func _discoveries(u,x: float) -> void:
	var receipt: Dictionary = u.run.d.meta_log.profile_receipt
	var keys: Array = receipt.get("new_creations",[])
	var medals: Array = receipt.get("new_medals",[])
	var starters: Array = receipt.get("new_unlocks",[])
	var lords: Array = receipt.get("new_lords",[])
	var blood: bool = "blood_moon" in receipt.get("new_difficulties",[])
	if not (keys or medals or starters or lords or blood):
		return
	var r := Rect2(x-604,595,1208,46)
	u.hud._plate(u,r,Color("112236"),u.GOLD)
	u.regions.findings = r
	if keys:
		u.label("新造物  %d"%keys.size(),x-532,617,19,u.ICE,true)
		for i in mini(3,keys.size()):
			u.face(u.profile.d.creations[keys[i]],x-447+i*46,617,37)
	if lords:
		u.label("新领主",x-285,617,18,u.ICE)
		for i in lords.size():
			ArmyTheme.draw_lord_art(u,lords[i],Rect2(x-246+i*43,597,40,40))
	if blood:
		u.blood_tag(Vector2(x-70,617))
		u.label("新解锁：血月试炼",x+64,617,20,u.GOLD,true)
	elif starters:
		var names := []
		for id in starters:
			names.append(Starters.DEF[id].name)
		u.label("解锁  "+" / ".join(names),x+10,616,20,u.GOLD,true)
	if medals:
		u.label("勋章  %d"%medals.size(),x+230,617,19,u.ICE)
		var step := minf(44,244.0/maxi(1,medals.size()-1))
		for i in medals.size():
			Hub.badge(u,Vector2(x+287+i*step,617),medals[i],true,minf(0.43,step/98))
	u.label("?",x+572,617,22,u.GOLD,true)


func _findings(u,x: float) -> void:
	u.dialog(1000,584)
	var receipt: Dictionary = u.run.d.meta_log.profile_receipt
	var lords: Array = receipt.get("new_lords",[])
	u.label("本局新发现",x-318 if lords else x,123,29,u.GOLD,true)
	for i in lords.size():
		var cx := x+46+i*236
		ArmyTheme.draw_lord_art(u,lords[i],Rect2(cx-109,89,58,58))
		u.label(Lords.DEFS[lords[i]].name,cx+21,120,21,u.GOLD,true)
	var keys: Array = receipt.get("new_creations",[])
	for index in range(discovery_page*12,mini(keys.size(),(discovery_page+1)*12)):
		var i := index%12
		var card: Dictionary = u.profile.d.creations[keys[index]]
		var cx := x-398+(i%6)*159
		var y := 198+floori(i/6.0)*108
		u.face(card,cx,y,69)
		u.label(card.name,cx,y+53,18,u.CREAM)
	var medals: Array = receipt.get("new_medals",[])
	for i in medals.size():
		var cx := x+(i-(medals.size()-1)*0.5)*minf(153,947.0/medals.size())
		Hub.badge(u,Vector2(cx,433),medals[i],true,0.87)
		u.label(Starters.medals()[medals[i]].name,cx,492,19,u.GOLD,true)
	var names := []
	for id in receipt.get("new_unlocks",[]):
		names.append(Starters.DEF[id].name)
	if "blood_moon" in receipt.get("new_difficulties",[]):
		names.append(C.DIFFICULTIES.blood_moon.name)
	if names:
		u.label("新解锁："+" / ".join(names),x,538,21,u.ICE)
	u.button("close",Rect2(x-110,573,220,51),"返回","ice",21)
	if keys.size()>12:
		for side in [-1,1]:
			var n: int = discovery_page+side
			u.button("find_more/%d"%n,Rect2(x+208*side-50,573,100,51),"<" if side<0 else ">",
				"" if n>=0 and n*12<keys.size() else "off",22)

func finale(u) -> void:
	var screen := Rect2(0,0,u.width,720)
	var x: float = u.width/2
	var row: Dictionary = u.run.d.history.back()
	if u.phase==Campaign.CAMPAIGN_WIN:
		u.MapUI.caravan(u,"migrate_king",1-u.finale_left/u.WIN_SECONDS,
			"雾谷既平，孤城再迁","城门  %d / %d"%[u.prep.gate_hp,C.GATE_HP])
	else:
		var t: float = 1-u.finale_left/u.LOSS_SECONDS
		var fallen: bool = row.result=="DEFEAT" and u.prep.gate_hp<=0
		ArmyTheme.draw_scene(u,"battle_valley",screen)
		u.draw_rect(screen,Color("080e19a8"))
		if fallen:
			var gate := Rect2(x-226,93,452,406)
			ArmyTheme.draw_building_wc(u,"gate",gate)
			var flame := maxf(0,1-1.55*t)
			for sign in [-1,1]:
				u.glow(Vector2(x+sign*95,339),180,Color(1,.4,.12,.6*flame))
				for i in 20:
					var q := Vector2(x+sign*(94+19*sin(17*i)),350-fposmod(41*i+t*357,175))
					u.diamond(q,2+i%3,Color(u.GOLD,flame))
			var p := Vector2(x,132)
			for i in mini(15,ceili(24*t)):
				var next := Vector2(x+sin(i*4.3)*(12+i*1.6),154+21*i)
				u.draw_line(p,next,Color("0a0c15"),3+t*4,true)
				if i%3==1:
					u.draw_line(next,next+Vector2(54*sin(i),31),Color("0b0e16"),3,true)
				p = next
		elif row.result=="DEFEAT_TIMEOUT":
			ArmyTheme.draw_resource_wc(u,"hourglass",Rect2(x-122,189,244,244))
		u.draw_rect(screen,Color(.01,.02,.05,.6*t))
		u.shade_foot()
		u.label("城门失守" if fallen else RESULTS.get(row.result,"未能破垒"),x,562,37,u.CREAM,true)
		u.label("城门  %d / %d"%[u.prep.gate_hp,C.GATE_HP],x,627,22,u.RED if fallen else u.CREAM)
		u.label("跳过  →",u.width-78,666,18,u.MUTED)
	u.regions.skip_finale = screen
