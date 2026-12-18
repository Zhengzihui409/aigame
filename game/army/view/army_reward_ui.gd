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
var active_remain := ""
var wave_from_ledger := false
var modal := ""
var target := ""
var choice := ""
var rank_by := "organ_triggers"
var discovery_page := 0


func back() -> bool:
	if not modal:
		return false
	modal = "waves_ledger" if modal=="wave" and wave_from_ledger else ""
	return true


func act(u,key: String) -> bool:
	var id := key.get_slice("/",1)
	var p := {}
	match key.get_slice("/",0):
		"menu","ledger","waves_ledger": modal = key
		"focus_remain": active_remain = id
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
			wave_from_ledger = modal=="waves_ledger"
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
	u.label(Units.DEFS[p.revive_kind].name+"的遗骸",x,246,26,u.GOLD,true)
	var text := ""
	match action:
		"extract":
			var names := PackedStringArray()
			for part in p.pool:
				names.append(Organs.DEFS[part].name)
			text = "随机获得  "+" / ".join(names)
		"revive": text = "获得 "+Units.DEFS[p.revive_kind].name
		"store": text = "寄存后 %d / %d"%[u.prep.morgue.size()+1,u.prep.morgue_capacity]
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


static func gate_loss(r: Dictionary,field: bool) -> int:
	if not field:
		return r.gate_damage_by_lane[0]+r.gate_damage_by_lane[1]
	var sum := 0
	for value in r.gate_damage_by_kind.values():
		sum += value
	return sum


func _first(r: Dictionary) -> String:
	return "无" if r.first_gate_hit_tick < 0 else "%.1f秒"%(r.first_gate_hit_tick*C.STEP)


func draw(u) -> void:
	var x: float = u.width/2
	var d: Dictionary = u.run.d
	if d.phase == Campaign.REWARD:
		if not u.bound_battle:
			ArmyTheme.draw_scene(u,"battle_valley",Rect2(0,0,u.width,720))
		u.draw_rect(Rect2(0,0,u.width,720),Color("030c18a0"))
		_reward(u,x,d.reward,d.history.back())
	else:
		if d.phase==Campaign.CAMPAIGN_WIN:
			u.MapUI.draw_caravan(u,u.MapUI.departure_scene(u.width>1440),1.0,true)
		else:
			_loss_scene(u,d.history.back(),1.0)
		u.draw_rect(Rect2(0,0,u.width,720),Color("020c19c4"))
		_recap(u,x,d.report)
	match modal:
		"findings": _findings(u,x)
		"confirm": confirm(u,target,choice)
		"menu": ArmyTheme.expedition_menu(u)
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
		"waves_ledger":
			u.dialog(750,538)
			u.label("逐波门伤明细",x,134,26,u.GOLD,true)
			_wave_table(u,x,165,d.report)
			u.button("close",Rect2(x-110,550,220,54),"返回")
		"wave":
			var r: Dictionary = d.history[int(target)]
			u.dialog(650,532)
			u.label(r.name+"   "+_outcome(r),x,156,27,u.GOLD,true)
			var damage := "城门损失 %d"%gate_loss(r,true) if d.rules_version>=14 else "上路 %d    下路 %d"%r.gate_damage_by_lane
			u.label(damage+"     首次受击 "+_first(r),x,218,21)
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
		"mine_iou": return "借据 +%d金    偿还 %d金    本波收入 %d金"%[e.advance,-r.mine_iou,h.gold_income]
		"gatekeeper_bet": return "押 %d金    返 %d金    本波收入 %d金"%[e.stake,r.gatekeeper_bet,h.gold_income]
	return ""


func _reward(u,x: float,r: Dictionary,h: Dictionary) -> void:
	u.panel(Rect2(x-609,19,1218,81))
	u.label("第 %d 波   "%u.run.d.wave_index+_outcome(h),x-472,58,22,u.CREAM,true)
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
		u.label("城门损失 %d    击杀 %d"%[gate_loss(h,u.run.d.rules_version>=14),h.kills],x+255,57,20)
	ArmyTheme.action(u,"menu",Rect2(x+534,33,58,52),"menu")
	u.label("任选一支援军",x-488,145,24,u.CREAM,true)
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
		ArmyTheme.action_icon(u,"hp",Rect2(cx-88,y+286,28,28),Color("325664"))
		ArmyTheme.action_icon(u,"attack",Rect2(cx+6,y+286,28,28),Color("873627"))
		u.label(str(card.hp),cx-35,y+300,19,ink)
		u.label(str(card.damage),cx+60,y+300,19,ink)
		u.label("每批%d人    %s%d灵"%[card.batch,"生产" if u.prep.has("mana_floor") else "召援",card.cost],cx,y+333,18,ink)
		if not r.picked:
			u.regions["pick/"+k] = rect
		elif not active:
			u.draw_rect(rect.grow(-5),Color("060918ae"))
	_remain_list(u,x+106,r)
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


func _remain_list(u,x: float,r: Dictionary) -> void:
	var index: int = r.remains.find_custom(func(item): return item.id==active_remain)
	var y := 189
	if r.remains:
		var current: Dictionary = r.remains[maxi(0,index)]
		active_remain = current.id
		remains(u,current,Rect2(x,y,504,172))
		y += 184
		for item in r.remains:
			if item.id==active_remain:
				continue
			var strip := Rect2(x,y,504,74)
			ArmyTheme.thin_plate(u,strip,ArmyTheme.SLATE_GLASS,u.EDGE)
			ArmyTheme.draw_unit_wc(u,item.kind,Rect2(x+12,y+4,74,66),true)
			u.label(Units.DEFS[item.kind].name,x+156,y+37,19,u.CREAM,true)
			for i in item.pool.size():
				u._draw_organ_badge(u,item.pool[i],Rect2(x+242+i*45,y+16,42,42))
			u.label("查看 →",x+442,y+37,19,u.ICE)
			u.regions["focus_remain/"+item.id] = strip
			y += 86
	else:
		active_remain = ""
	for p in r.receipts:
		ArmyTheme.thin_plate(u,Rect2(x,y,504,74),ArmyTheme.SLATE_GLASS,u.EDGE)
		u.label(receipt(p),x+252,y+37,22,u.ICE,true)
		y += 86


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
	var total_gate_damage := 0
	for wave in d.waves:
		total_gate_damage += gate_loss(wave,u.run.d.rules_version>=14)
	var lossless := won and total_gate_damage==0
	if lossless:
		_heroes(u,x-256,d)
	else:
		_wave_table(u,x-256,132,d)
		_lineup(u,x,d)
	u.panel(Rect2(x+113,132,494,365),u.PANEL,u.EDGE,true)
	u.label("器官排行",x+183,168,21,u.GOLD,true)
	for i in 2:
		var key: String = ["organ_triggers","organ_amounts"][i]
		u.button("rank/"+key,Rect2(x+250+i*171,146,163,44),["触发次数","收益点数"][i],"ice" if rank_by==key else "")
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
	_discoveries(u,x,lossless)
	var lord_id: String = u.RogueUI.lord(u.run.d)
	ArmyTheme.draw_lord_art(u,lord_id,Rect2(x-596,649,54,54))
	u.label(Lords.DEFS[lord_id].name,x-443,662,19,u.GOLD,true)
	u.label("种子 %d"%u.run.d.run_seed,x-443,689,18,u.MUTED)
	u.button("home",Rect2(x-325,648,310,56),"返回主城","gold",24)
	u.button("retry",Rect2(x+8,648,256,56),"同种子重试","",21)
	u.button("again",Rect2(x+288,648,283,56),"再来一局","",21)


func _wave_table(u,x: float,top_y: float,d: Dictionary) -> void:
	u.label("战线",x-247,top_y+27,21,u.GOLD,true)
	u.label("首次受击",x-75,top_y+27,19,u.MUTED)
	u.label("城门损失" if u.run.d.rules_version>=14 else "门伤   上 / 下",x+63,top_y+27,19,u.MUTED)
	u.label("首要威胁",x+237,top_y+27,19,u.MUTED)
	var stride := minf(39.0,307.0/d.waves.size())
	for i in d.waves.size():
		var r: Dictionary = d.waves[i]
		var y: float = top_y+46+(i+.5)*stride
		var a: Dictionary = r.gate_damage_by_kind
		var top := ""
		for k in a:
			if a[k]>a.get(top,0):
				top = k
		u.regions["wave/%d"%i] = Rect2(x-333,y-stride/2,666,stride)
		var number: String = "%d-%d"%[r.stage_index,r.stage_wave] if d.mode==Campaign.CHAPTER else str(i+1)
		u.label("%s   %s"%[number,r.name.trim_prefix("血月 · ")],x-247,y,19,u.CREAM,true)
		u.label(_first(r),x-75,y,18,u.MUTED)
		u.label(str(gate_loss(r,true)) if u.run.d.rules_version>=14 else "%d / %d"%r.gate_damage_by_lane,x+63,y,19,u.RED if top else u.MUTED)
		u.label("%s %d"%[Units.DEFS[top].name,a[top]] if top else "无",x+237,y,18,u.RED if top else u.MUTED)


func _badges(u,ids: Array,x: float,y: float,width: float,max_size: float) -> void:
	var columns := mini(ids.size(),7)
	var size := minf(max_size,width/columns)
	for i in ids.size():
		var row := floori(float(i)/columns)
		var count := mini(columns,ids.size()-row*columns)
		var cx := x+((i%columns)-count*.5)*size
		u._draw_organ_badge(u,ids[i],Rect2(cx,y+row*size,size,size))


func _heroes(u,x: float,d: Dictionary) -> void:
	u.label("主力造物军团",x-240,168,24,u.GOLD,true)
	u.button("waves_ledger",Rect2(x+139,145,193,46),"逐波门伤明细","ice",19)
	var active: Array = d.lineup.filter(func(b): return not b.card.is_empty())
	if not active:
		u.label("空营",x,325,23,u.MUTED,true)
		return
	var step := minf(310,678.0/active.size())
	for i in active.size():
		var b: Dictionary = active[i]
		# The report card is unscaled. Resolve the final barrack's actual batch interval.
		var city: Dictionary = d.city
		var c := City.resolve_card(city,city.cards[b.card.id],city.buildings[b.instance_id].interval_pct)
		var cx := x+step*(i-(active.size()-1)*.5)
		var r := Rect2(cx-step*.5+4,201,step-8,282)
		ArmyTheme.thin_plate(u,r,Color("122735cf"),u.EDGE)
		u.portrait(c,Rect2(r.position+Vector2(5,5),Vector2(r.size.x-10,124)))
		var name_size := 21 if step>=200 else 18
		var title: String = c.name
		if u.SERIF.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size).x>r.size.x-4:
			title = title.get_slice("+",0)
			u.label("+%s"%c.name.get_slice("+",1),r.end.x-20,219,18,u.ICE)
		u.label(title,cx,346,name_size,u.CREAM,true)
		u.label("每批%d人    %s秒"%[c.batch,str(c.interval_sec).trim_suffix(".0")],cx,374,18,u.MUTED)
		u.label(("生产 %d灵" if city.has("mana_floor") else "召援 %d灵")%c.cost,cx,400,18,u.ICE)
		_badges(u,c.organs,cx,416,step-14,30 if c.organs.size()>7 else 50)


func _lineup(u,x: float,d: Dictionary) -> void:
	var step := minf(324,1220.0/d.lineup.size())
	for i in d.lineup.size():
		var c: Dictionary = d.lineup[i].card
		var cx: float = x+step*(i-(d.lineup.size()-1)*.5)
		if c:
			u.face(c,cx-77,546,73)
			u.label(c.name,cx+40,519,19,u.CREAM,true)
			_badges(u,c.organs,cx+40,532,step-86,28)
		else:
			u.label("空营",cx,542,21,u.MUTED,true)


func _discoveries(u,x: float,lossless: bool) -> void:
	var receipt: Dictionary = u.run.d.meta_log.profile_receipt
	var keys: Array = receipt.get("new_creations",[])
	var medals: Array = receipt.get("new_medals",[])
	var starters: Array = receipt.get("new_unlocks",[])
	var lords: Array = receipt.get("new_lords",[])
	var blood: bool = "blood_moon" in receipt.get("new_difficulties",[])
	if not (keys or medals or starters or lords or blood):
		if lossless:
			u.label("本局新发现",x-518,557,23,u.GOLD,true)
			u.label("暂无记录",x,557,20,u.MUTED)
		return
	var r := Rect2(x-604,508,1208,133) if lossless else Rect2(x-604,595,1208,46)
	u.hud._plate(u,r,Color("112236"),u.GOLD)
	u.regions.findings = r
	var y: float = 536 if lossless and medals else r.get_center().y
	if lossless:
		u.label("本局新发现",x-520,y,22,u.GOLD,true)
	var left := x-532+(160 if lossless else 0)
	if keys:
		u.label("新造物  %d"%keys.size(),left,y,19,u.ICE,true)
		for i in mini(3,keys.size()):
			u.face(u.profile.d.creations[keys[i]],left+85+i*46,y,37)
	if lords:
		u.label("新领主",left+247,y,18,u.ICE)
		for i in lords.size():
			ArmyTheme.draw_lord_art(u,lords[i],Rect2(left+286+i*43,y-20,40,40))
	if blood:
		u.blood_tag(Vector2(left+462,y))
		u.label("新解锁：血月试炼",left+596,y,20,u.GOLD,true)
	elif starters:
		var names := []
		for id in starters:
			names.append(Starters.DEF[id].name)
		u.label("解锁  "+" / ".join(names),left+542,y,20,u.GOLD,true)
	if medals and lossless:
		u.label("勋章解锁",x-520,598,20,u.ICE)
		for i in medals.size():
			var cx := x-372+i*123
			Hub.badge(u,Vector2(cx,583),medals[i],true,.52)
			u.label(Starters.medals()[medals[i]].name,cx,620,18,u.CREAM,true)
	elif medals:
		u.label("勋章  %d"%medals.size(),x+230,y,19,u.ICE)
		var step := minf(44,244.0/maxi(1,medals.size()-1))
		for i in medals.size():
			Hub.badge(u,Vector2(x+287+i*step,y),medals[i],true,minf(0.43,step/98))
	u.label("查看 →" if lossless else "?",x+(535 if lossless else 572),y,19,u.GOLD,true)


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


static func _gate_fallen(row: Dictionary,hp: int) -> bool:
	return row.result=="DEFEAT" and hp<=0


static func _collapse(u,t: float) -> void:
	# The two atlas cuts have different heights but share one road threshold.
	var foot := Vector2(u.width*.235,570)
	var k := minf(u.width/1280.0,1.12)
	var width := 472*k
	var split := smoothstep(.2,.64,t)
	var flame := maxf(0,1-1.6*t)
	u.draw_set_transform(foot-Vector2(0,41),0,Vector2(1,.23))
	u.glow(Vector2.ZERO,width*1.5,Color("0a101be0"))
	u.draw_set_transform(Vector2.ZERO)
	for id in ["gatehouse_intact","gatehouse_breached"]:
		var src: Rect2 = ArmyTheme.CELLS.structures_wc[id][0]
		var size := Vector2(width,width/src.size.aspect())
		var rect := Rect2(foot-size*Vector2(.5,1),size)
		var alpha := split if id=="gatehouse_breached" else 1-split
		ArmyTheme.draw_structure_wc(u,id,rect,Color("d5d8e4",alpha))
	var lamp := foot+Vector2(53,-180)*k
	u.glow(lamp,158*k,Color(1,.46,.11,flame*(.85+.15*sin(t*69))))
	u.glow(lamp,48*k,Color(1,.9,.62,flame))
	for i in 18:
		var f := fposmod(i/18.0+t*.9,1)
		var p := lamp+Vector2(88*f+16*sin(f*12+t*8),-289*f)*k
		u.glow(p,(78+142*f)*k,Color(.07,.1,.15,split*.57*(1-f)))
	# A torn standard pivots over the broken tower. Debris accelerates to the road.
	var pole := foot+Vector2(113,-329+259*split)*k
	u.draw_set_transform(pole,split*1.84,Vector2.ONE*k)
	u.draw_line(Vector2.ZERO,Vector2(0,-100),Color("161e28"),6,true)
	u.draw_colored_polygon(PackedVector2Array([Vector2(0,-98),Vector2(71,-82),Vector2(34,-69),
		Vector2(55,-50),Vector2(19,-57),Vector2(0,-44)]),Color("3c5972"))
	u.draw_set_transform(Vector2.ZERO)
	for i in 22:
		var fall := clampf((t-.1-fposmod(i*.17,.36))*2.3,0,1)
		if fall<=0:
			continue
		var p := foot+Vector2(57+83*sin(i*9.0)+fall*(65+152*cos(i*4.1)),
			-350+34*cos(i*7.0)+fall*fall*303)*k
		var size := (8+i%6)*k
		u.draw_set_transform(p,fall*(i+2)*.66,Vector2.ONE)
		u.draw_rect(Rect2(-size,-size*.62,2*size,1.24*size),Color("30313c"))
		u.draw_line(Vector2(-size,-size*.62),Vector2(size,-size*.62),Color("82818a"),3,true)
		u.draw_set_transform(Vector2.ZERO)
		if fall>.75:
			u.glow(p,(106+5*i)*k,Color(.56,.54,.54,(1-t)*.59))


static func _timeout(u,t: float) -> void:
	var ridge := Rect2(u.width*.76-185,85,370,365)
	var theme: Script = ArmyTheme
	if theme.has_method("draw_landmark_wc") and ArmyTheme.CELLS.get("landmarks_wc",{}).has("iron"):
		theme.call("draw_landmark_wc",u,"iron",ridge,Color("b1c3db"))
	else:
		ArmyTheme.draw_camp_wc(u,"bastion",ridge)
	for i in 6:
		u.draw_set_transform(Vector2(ridge.position.x-90+i*118-t*95,426+30*sin(i*13+t)),0,Vector2(1,.22))
		u.glow(Vector2.ZERO,540,Color("aec6df62"))
	u.draw_set_transform(Vector2.ZERO)
	var center := Vector2(u.width*.42,320)
	u.glow(center,376,Color("050d19dc"))
	ArmyTheme.draw_resource_wc(u,"hourglass",Rect2(center-Vector2(116,116),Vector2(232,232)))
	for i in 8:
		var f := fposmod(i*.125+t*4,1)
		u.diamond(center+Vector2(sin(i*3.5)*2,60*f),1.6,Color(u.GOLD,1-t))


static func _loss_scene(u,row: Dictionary,t: float) -> void:
	var screen := Rect2(0,0,u.width,720)
	ArmyTheme.draw_scene(u,"battle_valley",screen)
	u.draw_rect(screen,Color("080e195d"))
	if _gate_fallen(row,u.prep.gate_hp):
		_collapse(u,t)
	elif row.result=="DEFEAT_TIMEOUT":
		_timeout(u,t)
	u.draw_rect(screen,Color(.01,.02,.05,.35*t))


func finale(u) -> void:
	var screen := Rect2(0,0,u.width,720)
	var x: float = u.width/2
	var row: Dictionary = u.run.d.history.back()
	var status := "城门  %d / %d"%[u.prep.gate_hp,C.GATE_HP]
	if u.phase==Campaign.CAMPAIGN_WIN:
		var caption := "雾谷既平，孤城再迁"
		if u.first_boss=="boss_monarch":
			caption = "无冕骨王伏诛，"+caption
		u.MapUI.caravan(u,u.MapUI.departure_scene(u.width>1440),1-u.finale_left/u.WIN_SECONDS,caption,status,true)
	else:
		var t: float = 1-u.finale_left/u.LOSS_SECONDS
		var fallen := _gate_fallen(row,u.prep.gate_hp)
		_loss_scene(u,row,t)
		u.shade_foot()
		u.label("城门失守" if fallen else RESULTS.get(row.result,"未能破垒"),x,562,37,u.CREAM,true)
		u.label(status,x,627,22,u.RED if fallen else u.CREAM)
		u.label("跳过  →",u.width-78,666,18,u.MUTED)
	# Fade into the same dim backdrop the recap uses.
	u.draw_rect(screen,Color("020c19",.77*(1-smoothstep(0,.28,u.finale_left))))
	u.regions.skip_finale = screen
