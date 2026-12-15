extends RefCounted
const C = preload("res://army/data/config.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")
const Campaign = preload("res://army/sim/army_campaign.gd")
const RESULTS := {"VICTORY_BREACH":"提前破营","VICTORY_DEFEND":"守城功成","VICTORY_SIEGE":"攻破要塞",
	"VICTORY_BOSS":"骨王伏诛","DEFEAT":"城门失守","DEFEAT_TIMEOUT":"破垒超时"}
const FEES := {"revive":"复活 %d灵"%C.REVIVE,"extract":"提取 %d灵"%C.EXTRACT,
	"abandon":"放弃 +%d金"%C.ABANDON,"store":"寄存"}
var selected := ""
var modal := ""
var target := ""
var choice := ""
var rank_by := "organ_triggers"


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


static func remains(u,item: Dictionary,r: Rect2,stored := false) -> void:
	var x := r.position.x
	var y: float = r.position.y
	u.hud._plate(u,r,u.INK,u.hud.BRONZE)
	u._draw_portrait(u,item.kind,[],Rect2(x+14,y+9,86,79),true)
	u.label(Units.DEFS[item.kind].name,x+164,y+48,19,u.CREAM,true)
	for i in item.pool.size():
		u._draw_organ_badge(u,item.pool[i],Rect2(x+(223 if stored else 333)+i*57,y+24,48,48))
	var actions := ["revive","extract","abandon"] if stored else ["revive","extract","store","abandon"]
	for i in actions.size():
		var key: String = actions[i]
		var p: Dictionary = u.run.preview_remains(item.id,key)
		var rect := Rect2(x+339+128*i,y+22,121,55) if stored else Rect2(x+13+121*i,y+102,114,51)
		u.button("remain/"+item.id+"/"+key,rect,FEES[key],("ice" if i<2 else "") if p.ok else "off")


static func confirm(u,id: String,action: String) -> void:
	var p: Dictionary = u.run.preview_remains(id,action)
	var x: float = u.width/2
	u.dialog(648,340)
	u.label(Units.DEFS[p.revive_kind].name+" · 遗骸",x,246,26,u.GOLD,true)
	var text := ""
	match action:
		"extract":
			text = "随机获得  "+Organs.DEFS[p.pool[0]].name+"  或  "+Organs.DEFS[p.pool[1]].name
		"revive": text = "获得 "+Units.DEFS[p.revive_kind].name
		"store": text = "停尸 %d / %d"%[u.prep.morgue.size()+1,u.prep.morgue_capacity]
		"abandon": text = "放弃遗骸"
	u.label(text,x,333,22,u.CREAM)
	if p.cost:
		u.label("余 %d 灵"%(u.prep.mana-p.cost),x,382,19,u.ICE)
	u.button("close",Rect2(x-268,431,240,60),"取消")
	u.button("accept",Rect2(x+28,431,240,60),FEES[action],"gold" if p.ok else "off",22)


func _first(r: Dictionary) -> String:
	return "无" if r.first_gate_hit_tick < 0 else "%.1fs"%(r.first_gate_hit_tick*C.STEP)


func draw(u) -> void:
	var x: float = u.width/2
	var d: Dictionary = u.run.d
	if d.phase == Campaign.REWARD:
		_reward(u,x,d.reward,d.history.back())
	else:
		_recap(u,x,d.report)
	match modal:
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
			u.label(r.name+" · "+RESULTS[r.result],x,156,27,u.GOLD,true)
			u.label("上路 %d    下路 %d    首损 %s"%[r.gate_damage_by_lane[0],r.gate_damage_by_lane[1],_first(r)],x,218,21)
			var y: float = 266
			for kind in r.gate_damage_by_kind:
				u.label(Units.DEFS[kind].name+"    门伤 %d"%r.gate_damage_by_kind[kind],x,y,20,u.RED)
				y += 38
			u.button("close",Rect2(x-110,542,220,54),"返回")


func _reward(u,x: float,r: Dictionary,h: Dictionary) -> void:
	u.draw_rect(Rect2(0,0,u.width,100),Color("080f1bf2"))
	u.label("第%d波 · "%h.wave_index+RESULTS[h.result],x-462,50,29,u.GOLD,true)
	u.label("+%d金"%h.gold_income,x-237,50,25,u.GOLD)
	u.button("ledger",Rect2(x-157,23,157,54),"回灵 +%d  ?"%h.recycle.received,"ice",20)
	u.label("门伤 %d    首损 %s    击杀 %d"%[h.gate_damage_by_lane[0]+h.gate_damage_by_lane[1],_first(h),h.kills],x+243,49,20)
	u.button("menu",Rect2(x+538,23,74,53),"菜单")
	u.label("援军 · 三选一",x-261,149,25,u.GOLD,true)
	u.label("遗骸  %d"%r.remains.size(),x+220,149,25,u.GOLD,true)
	u.label("%d 金"%u.prep.gold,x+414,149,19,u.GOLD)
	u.label("%d / %d 灵"%[u.prep.mana,u.prep.mana_cap],x+546,149,19,u.ICE)
	for i in r.choices.size():
		var k: String = r.choices[i]
		var cx: float = x-496+229*i
		var card := Units.resolve_card(Units.card("",k))
		var active: bool = k == (r.picked if r.picked else selected)
		var rect := Rect2(cx-109,189,218,360)
		u.hud._plate(u,rect,Color("132d41") if active else Color("0f1729"),u.GOLD if active else u.hud.BRONZE,23)
		u.sigil(Vector2(cx,309),85,u.GOLD if active else u.ICE)
		u.face(card,cx,304,146)
		u._draw_organ_badge(u,card.native,Rect2(cx-25,375,50,50))
		u.label(card.name,cx,446,24,u.GOLD,true)
		u.hud._mark(u,Vector2(cx-72,487),"HOLD",u.ICE,0.55)
		u.hud._mark(u,Vector2(cx+22,487),"ATTACK",u.RED,0.55)
		u.label(str(card.hp),cx-33,487)
		u.label(str(card.damage),cx+58,487)
		u.label("速 %s    距 %s"%[card.speed,card.reach],cx,521,18,u.MUTED)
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
	u.button("next",Rect2(x+106,598,504,65),"下一波整备","green" if r.picked and not r.remains else "",23)


func _recap(u,x: float,d: Dictionary) -> void:
	var won: bool = d.phase == Campaign.CAMPAIGN_WIN
	var tint: Color = u.GOLD if won else u.RED
	u.sigil(Vector2(x-129,66),44,tint)
	u.hud._mark(u,Vector2(x-129,66),"HOLD" if won else "skull",tint,1.48)
	u.label("雾谷通关" if won else RESULTS[d.waves.back().result],x+32,62,42,tint,true)
	u.label("通关 %d / 5      耗时 %.1fs      击杀 %d      城门 %d / %d"%[d.waves.size()-int(not won),d.total_ticks*C.STEP,d.kills,d.city.gate_hp,C.GATE_HP],x,139,22)
	u.panel(Rect2(x-607,177,702,289),u.PANEL,u.EDGE,true)
	u.label("战线",x-526,214,21,u.GOLD,true)
	u.label("首损",x-348,214,19,u.MUTED)
	u.label("门伤   上 / 下",x-192,214,19,u.MUTED)
	u.label("首要威胁",x-23,214,19,u.MUTED)
	for i in d.waves.size():
		var r: Dictionary = d.waves[i]
		var y: float = 254+i*44
		var a: Dictionary = r.gate_damage_by_kind
		var top := ""
		for k in a:
			if a[k]>a.get(top,0):
				top = k
		u.regions["wave/%d"%i] = Rect2(x-589,y-20,661,41)
		u.label("%d   %s"%[i+1,r.name],x-514,y,19,u.CREAM,true)
		u.label(_first(r),x-348,y,18,u.MUTED)
		u.label("%d / %d"%r.gate_damage_by_lane,x-192,y,19,u.RED if top else u.MUTED)
		u.label("%s %d"%[Units.DEFS[top].name,a[top]] if top else "无",x-23,y,18,u.RED if top else u.MUTED)
	u.panel(Rect2(x+113,177,494,289),u.PANEL,u.EDGE,true)
	for i in 2:
		var key: String = ["organ_triggers","organ_amounts"][i]
		u.button("rank/"+key,Rect2(x+139+i*226,195,216,43),["触发次数","收益点数"][i],"ice" if rank_by==key else "")
	var stats: Dictionary = d[rank_by]
	var ids := stats.keys()
	ids.sort_custom(func(a,b): return stats[a]>stats[b])
	if not ids:
		u.label("暂无记录",x+360,339,20,u.MUTED)
	for i in ids.size():
		var id: String = ids[i]
		var cx: float = x+145+floori(i/5.0)*226
		var y: float = 268+(i%5)*40
		u._draw_organ_badge(u,id,Rect2(cx,y-17,34,34))
		u.label(Organs.DEFS[id].name,cx+88,y)
		u.label(str(stats[id]),cx+173,y,19,u.ICE)
	var step := minf(324,1220.0/d.lineup.size())
	for i in d.lineup.size():
		var c: Dictionary = d.lineup[i].card
		var cx: float = x+step*(i-(d.lineup.size()-1)*0.5)
		if c:
			u.face(c,cx-77,542,90)
			u.label(c.name,cx+44,511,19,u.CREAM,true)
			for j in c.organs.size():
				u._draw_organ_badge(u,c.organs[j],Rect2(cx-23+(j%5)*29,536+floori(j/5.0)*32,29,29))
		else:
			u.label("空营",cx,542,21,u.MUTED,true)
	u.label("种子 %d"%u.run.d.run_seed,x-377,657,20,u.MUTED)
	u.button("retry",Rect2(x-198,625,244,65),"同种子重试","",21)
	u.button("again",Rect2(x+67,625,330,65),"再来一局","gold",25)
