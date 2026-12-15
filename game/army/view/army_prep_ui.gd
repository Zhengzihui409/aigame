extends RefCounted
const Actors = preload("res://army/view/army_actors.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const Units = preload("res://army/data/units.gd")
const Organs = preload("res://army/data/organs.gd")
const CityUI = preload("res://army/view/army_city_ui.gd")
const City = preload("res://army/sim/army_city.gd")
const Lords = preload("res://army/data/lords.gd")
const Relics = preload("res://army/data/relics.gd")
const C = preload("res://army/data/config.gd")
const EFFECT := {
	"bone_marrow":"战死裂生 2 名短命骨卒", "web_silk":"首击定身 2秒，再半速 3秒",
	"wolf_fang":"目标余血不高于40%时伤害×1.5", "bat_wing":"移速 +25%",
	"venom_sac":"普攻施毒，每秒7伤，持续3秒", "iron_plate":"普攻与重击减伤25%",
	"soul_siphon":"每3击治疗同路伤兵18点", "frost_touch":"减速35%，攻间+20%，持续2.5秒",
	"volatile_core":"战死时对周围敌军造成42伤害",
}
var city := CityUI.new()
var page := "scout"
var base := ""
var mat := ""
var modal := ""
var detail := ""
var camp := 0
var offset := 0
var pool := 0
const PICKER_PAGE := 14
var picker_start := 0
var organ_page := 0


func back() -> bool:
	if modal != "":
		modal = ""
	elif city.back():
		pass
	elif page == "forge" and (base or mat):
		base = ""
		mat = ""
	else:
		return false
	return true


func act(u, key: String) -> bool:
	var s: Dictionary = u.prep
	var id := key.get_slice("/",1)
	match key.get_slice("/",0):
		"workshop","regroup":
			modal = ""
			page = "forge"
		"page":
			page = id
			city.back()
		"close": back()
		"menu","help": modal = key
		"pool":
			pool = int(id)
			offset = 0
		"more": offset = int(id)
		"lane": return Forge.set_main_lane(s,int(id),1-s.barracks[int(id)].lane)
		"picker": picker_start = int(id)
		"organs": organ_page = int(id)
		"camp","fill":
			picker_start = 0
			camp = int(id)
			modal = key.get_slice("/",0)
		"assign":
			modal = ""
			return Forge.assign(s,camp,id)
		"fill_card":
			if camp == 0:
				base = id
			else:
				mat = id
			modal = ""
		"select","unslot":
			if id == base:
				base = ""
			elif id == mat:
				mat = ""
			elif base == "" and id in s.cards:
				base = id
			else:
				mat = id
		"swap":
			var old := base
			base = mat
			mat = old
		"cancel":
			base = ""
			mat = ""
		"enemy","info","part","remove":
			organ_page = 0
			modal = key.get_slice("/",0)
			detail = id
		"detach":
			var result := Forge.detach(s,base,detail)
			if result.ok:
				modal = ""
				mat = ""
				pool = 1
				offset = 0
				u.sound.play("forge")
			else:
				u.tell(result.reason)
			return result.ok
		"fuse","discard":
			var p := Forge.preview_fusion(s,base,mat)
			if p.ok and p.conflicts and key == "fuse":
				modal = "conflict"
				return false
			var result: Dictionary = u.run.confirm_fusion(base,mat,key == "discard" and modal == "conflict")
			if not result.ok:
				u.tell(result.reason)
				return false
			modal = ""
			base = result.product.id
			mat = ""
			offset = 0
			pool = 0
			u.sound.play("forge")
			return true
		_: return city.act(u,key)
	return false


func draw(u) -> void:
	var x: float = u.width/2
	var s: Dictionary = u.prep
	u.draw_rect(Rect2(0,0,u.width,73),Color("080e19f9"))
	u.hud._bar(u,x-245,197,"城门",s.gate_hp,C.GATE_HP,u.hud.FLAME)
	var d: Dictionary = u.run.d
	if d.mode == u.Campaign.CHAPTER:
		u.label(u.wave_position(d.wave),x-438,20,21,u.CREAM,true)
		var blood: bool = d.get("difficulty","normal")=="blood_moon"
		u.label("总波 %d/%d"%[d.wave_index,d.chapter_map.total_waves],x-438-(46 if blood else 0),51,18,u.MUTED)
		if blood:
			u.blood_tag(Vector2(x-376,51))
	else:
		u.icon("tower",Vector2(x-587,34),53)
		u.label(u.wave_position(d.wave),x-412,35,21,u.CREAM,true)
	var coin := Vector2(x+10,36)
	u.draw_circle(coin,17,u.GOLD)
	u.draw_circle(coin,14,Color("8d5429"))
	u.diamond(coin,10,u.GOLD)
	u.diamond(coin,5,u.INK)
	u.label(str(s.gold),x+65,35,25,u.GOLD)
	if not u.Campaign._last_wave(u.run.d):
		u.label("+%d" % (s.income-u.run.d.roguelike.pending.get("debt",0)),x+127,36,18,u.GOLD)
	u.hud._gem(u,Vector2(x+218,36),15,u.ICE)
	u.label("%d / %d" % [s.mana,s.mana_cap],x+299,35,24,u.ICE)
	for i in 3:
		var r := Rect2(x+416+i*70,11,58,50)
		u.button(["help","mute","menu"][i],r,"?" if i == 0 else "","",24)
		if i:
			u.hud._mark(u,r.get_center(),("silent" if u.sound.muted else "mute") if i == 1 else "menu",u.GOLD,0.84)
	for i in 3:
		var id: String = ["city","forge","scout"][i]
		var cx: float = x+(i-1)*208
		var active := id == page
		var r := Rect2(cx-100,79,200,51)
		u.regions["page/"+id] = r
		u.hud._plate(u,r,Color("15344a") if active else u.INK,u.ICE if active else u.hud.BRONZE)
		if active:
			u.glow(r.get_center(),108,Color("84eaff31"))
			u.diamond(Vector2(cx,130),6,u.ICE)
		u.label(["城 建","工 坊","出 征"][i],cx,104,24,u.ICE if active else u.GOLD,true)
	u.rogue.header(u,x)
	match page:
		"city": city.draw(u)
		"forge":
			_forge(u,x)
			_lineup(u,x)
		"scout":
			_scout(u,x)
			_lineup(u,x)
	if modal:
		_dialog(u,x)
	u.rogue.draw(u,x)


func _resolved(s: Dictionary,id: String) -> Dictionary:
	var index := Forge.slot_of(s,id)
	var pct: int = s.buildings[s.barracks[index].instance_id].interval_pct if index >= 0 else 100
	return City.resolve_card(s,s.cards[id],pct)


func _lineup(u,x: float) -> void:
	var s: Dictionary = u.prep
	var count: int = s.barracks.size()
	var stride := minf(380,1230.0/count)
	var empty := false
	var opening: Dictionary = u.run.preview_opening()
	var speeds := {}
	for row in opening.lineup:
		if row.has("speed"):
			speeds[row.instance_id] = row.speed
	for i in count:
		var b: Dictionary = s.barracks[i]
		var left := x+(i-count*0.5)*stride+5
		var r := Rect2(left,603,stride-10,93)
		var lost: bool = page == "forge" and b.card_id == mat and Forge.preview_fusion(s,base,mat).ok
		u.hud._plate(u,r,u.INK,u.RED if lost else u.hud.BRONZE)
		u.regions["camp/%d"%i] = Rect2(left,603,stride-77,93)
		if b.card_id:
			var c := _resolved(s,b.card_id)
			u.face(c,left+41,639,52)
			u.label(("%.2f"%c.interval_sec).trim_suffix("0")+"s",left+41,680,18,u.ICE)
			if lost:
				u.draw_rect(Rect2(left+8,609,82,80),Color("260c1988"))
			u.label(c.name if count <= 4 else Units.DEFS[c.kind].name,left+76,667,18,u.RED if lost else u.CREAM,false,true)
		else:
			empty = true
			u.label("+",left+48,649,38,u.GOLD)
			u.label("空营",left+76,667,19,u.GOLD,false,true)
		var caption := "%d营   Lv%d"%[i+1,s.buildings[b.instance_id].level]
		var tint: Color = u.MUTED
		if b.instance_id in speeds:
			caption = "%d营  %+d%%"%[i+1,roundi((speeds[b.instance_id]-1)*100)]
			tint = u.ICE if speeds[b.instance_id]>1 else u.RED
		u.label(caption,left+76,631,18,tint,false,true)
		u.button("lane/%d"%i,Rect2(r.end.x-60,622,48,54),"上" if b.lane == 0 else "下","ice",21)
	if page == "scout":
		if Relics.has_relic(s,"empty_coffin_drum"):
			var effect: String = opening.reason if not opening.drum_id else "第2批提前 %ss"%str(opening.advance_ticks*C.STEP).trim_suffix(".0")
			u.label("空棺鼓 · "+effect,x-403,550,20,u.ICE,true)
		if speeds:
			u.label("提灯 · 首批行军速度",x+398,550,20,u.ICE,true)
		elif empty:
			u.label("有空营",x+398,550,21,u.GOLD,true)


func _scout(u,x: float) -> void:
	var wave: Dictionary = u.run.d.wave
	var target := "守城或破营"
	var tint: Color = u.GOLD
	match wave.wave_type:
		"timed_siege":
			target = "%d秒破黑铁要塞"%(wave.time_limit_ticks*C.STEP)
			tint = u.RED
		"timed_hold":
			target = "%d 秒坚守城门"%(wave.time_limit_ticks*C.STEP)
			tint = u.ICE
		"boss_hunt":
			target = "斩杀"+wave.get("boss_name","无冕骨王")
			tint = u.RED
	if wave.get("template_name",""):
		u.hud._plate(u,Rect2(x-563,158,183,52),Color("281d20"),u.hud.RIM,15)
		u.hud._gem(u,Vector2(x-536,184),6,u.GOLD)
		u.label(wave.template_name,x-460,184,22,u.GOLD,true)
	var savings: Array = u.RogueUI.discounts(u)
	if savings:
		u.label("   ".join(savings),x+440,184,18,u.ICE)
	u.glow(Vector2(x,192),420,Color(tint,0.12))
	u.label(wave.name,x-208,184,32,u.CREAM,true)
	if wave.wave_type=="timed_hold":
		u.hud._mark(u,Vector2(x-58,184),"HOLD",u.ICE,1.1)
	else:
		u.diamond(Vector2(x-53,185),7,tint)
	u.label(target,x+108,184,30,tint,true)
	for lane in 2:
		var counts := {}
		var total := 0
		var arrival := 0
		for row in wave.plan:
			if row.lane == lane:
				counts[row.kind] = counts.get(row.kind,0)+row.count
				total += row.count
				if lane==wave.boss_lane and row.kind in Units.BOSSES:
					arrival = ceili(row.plan_tick*C.STEP)
		var y: float = 294+lane*144
		u.panel(Rect2(x-590,y-66,1180,132),Color("0a1222ee"),u.EDGE,true)
		u.label(u.LANES[lane],x-502,y-17,25,u.GOLD,true)
		u.label("共 %d" % total,x-502,y+19,19,u.MUTED)
		var stride := 976.0/counts.size()
		for i in counts.size():
			var k: String = counts.keys()[i]
			var cx: float = x-412+stride*(i+0.5)
			var boss: bool = lane==wave.boss_lane and k in Units.BOSSES
			var r := Rect2(cx-stride/2+4,y-51,stride-8,102)
			u.regions["enemy/%s/%d"%[k,lane]] = r
			if boss or r.has_point(u.pointer):
				u.panel(r,Color("351522") if boss else u.PANEL,u.RED if boss else u.EDGE)
			var compact := stride < 214
			var center := Vector2(cx-39,y-14) if compact else Vector2(cx-54,y)
			var size := Vector2(72,70) if compact else Vector2(96,98)
			u.glow(center,135,Color("ff6f5333"))
			Actors.draw_portrait(u,k,[],Rect2(center-size/2,size),true)
			u.label(Units.DEFS[k].name,cx if compact else cx+47,y+35 if compact else y-16,18,u.RED if boss else u.CREAM,true)
			u.label("%ds 降临"%arrival if boss else "× %d"%counts[k],cx+40,y-14 if compact else y+18,20,u.RED)
	var start := "出   征"
	if u.rogue.pending(u):
		match u.run.extra_choice().kind:
			"enemy_choice": start = "跳过选敌 · 常规出征"
			"relic": start = "出征 · 跳过遗物"
			_: start = "出征 · 跳过事件"
	u.button("start",Rect2(x-207,513,414,70),start,"gold",28)


func _forge(u,x: float) -> void:
	var s: Dictionary = u.prep
	var p := Forge.preview_fusion(s,base,mat)
	var c := _resolved(s,base) if base else {}
	if p.ok:
		c = p.after
	_inventory(u,x-611)
	u.panel(Rect2(x+302,148,309,435),u.PANEL,u.EDGE,true)
	u.sigil(Vector2(x,309),135,u.ICE)
	if c:
		u.face(c,x,302,191)
		u.label(c.name,x,467,27,u.CREAM,true)
		u.button("info/product",Rect2(x+135,444,46,45),"?")
		u.regions["info/face"] = Rect2(x-110,185,220,244)
		for i in maxi(c.capacity,c.load):
			var at := Vector2(x+(i-(maxi(c.capacity,c.load)-1)*0.5)*19,501)
			u.draw_circle(at,6,u.RED if i>=c.capacity else (u.ICE if i<c.load else u.EDGE))
		for i in c.organs.size():
			var id: String = c.organs[i]
			var step := minf(54,560.0/c.organs.size())
			var r := Rect2(x+(i-(c.organs.size()-1)*0.5)*step-step/2,520,step,48)
			var can_remove: bool = id in s.cards[base].grafts
			u.regions[("remove/" if can_remove else "part/")+id] = r
			var new_part: bool = p.ok and id not in p.before.organs
			if new_part:
				u.glow(r.get_center(),110,u.ICE)
			u._draw_organ_badge(u,id,r.grow(-2))
			if can_remove:
				u.diamond(r.get_center()+Vector2(0,26),4,u.GOLD)
	else:
		u.icon("soul",Vector2(x,312),142)
	for i in 2:
		var id: String = [base,mat][i]
		var cx: float = x+(-219 if i == 0 else 219)
		var r := Rect2(cx-61,245,122,130)
		u.hud._plate(u,r,u.INK,u.ICE if i == 0 else u.hud.BRONZE,19)
		u.regions["unslot/"+id if id else "fill/%d"%i] = r
		if id:
			_item(u,id,cx,310,96)
			if i:
				u.label("消耗",cx,402,19,u.RED,true)
				u.label(_resolved(s,id).name if id in s.cards else Organs.DEFS[s.materials[id].organ].name,cx,429,18,u.MUTED)
		else:
			u.label("+",cx,309,37,u.MUTED)
	u.button("swap",Rect2(x-53,146,106,44),"⇄","ice" if base and mat in s.cards else "off",26)
	_changes(u,x+456,p,c)


func _item(u,id: String,x: float,y: float,size: float) -> void:
	if id in u.prep.cards:
		u.face(_resolved(u.prep,id),x,y,size)
	else:
		u._draw_organ_badge(u,u.prep.materials[id].organ,Rect2(x-size/2,y-size/2,size,size))


func _inventory(u,left: float) -> void:
	var s: Dictionary = u.prep
	u.panel(Rect2(left,148,309,435),u.PANEL,u.EDGE,true)
	for i in 2:
		u.button("pool/%d"%i,Rect2(left+16+i*142,164,135,43),["兵种 %d"%s.cards.size(),"器官 %d"%s.materials.size()][i],"ice" if pool == i else "")
	var ids: Array = s.cards.keys() if not pool else s.materials.keys()
	if not ids:
		u.label("暂无器官",left+154,373,21,u.MUTED,true)
	for index in range(offset,mini(offset+4,ids.size())):
		var i := index-offset
		var id: String = ids[index]
		var cx: float = left+84+(i%2)*141
		var y: float = 289+floori(i/2.0)*152
		var r := Rect2(cx-66,y-71,132,145)
		var tint: Color = u.ICE if id == base else (u.GOLD if id == mat else u.EDGE)
		u.hud._plate(u,r,u.INK,tint)
		_item(u,id,cx,y-10,76)
		var name: String = Units.DEFS[s.cards[id].kind].name if not pool else Organs.DEFS[s.materials[id].organ].name
		var slot := Forge.slot_of(s,id)
		if slot >= 0:
			u.label("%d营"%(slot+1),cx-41,y-50,18,u.GOLD)
		if not pool and s.cards[id].grafts:
			name += "+%d"%s.cards[id].grafts.size()
		u.label(name,cx,y+50,18,u.CREAM,true)
		u.button("info/"+id,Rect2(cx+25,y-69,39,40),"?")
		# The small info target is hit first.
		u.regions["select/"+id] = r
	if ids.size()>4:
		u.button("more/%d"%(offset-4),Rect2(left+20,526,80,43),"<","" if offset else "off")
		u.label("%d / %d"%[1+floori(offset/4.0),ceili(ids.size()/4.0)],left+154,548)
		u.button("more/%d"%(offset+4),Rect2(left+209,526,80,43),">","" if offset+4<ids.size() else "off")


func interval_text(p: Dictionary) -> String:
	return "%s → %ss"%[("%.2f"%p.before.interval_sec).trim_suffix("0"),("%.2f"%p.after.interval_sec).trim_suffix("0")]


func _changes(u,x: float,p: Dictionary,c: Dictionary) -> void:
	u.label("缝魂工坊",x,188,26,u.GOLD,true)
	if p.ok:
		var y: float = 228
		for key in ["interval_sec","cost","hp","damage","speed","cooldown","reach","stable_ticks"]:
			var a = p.before[key]
			var b = p.after[key]
			if a == b:
				continue
			var names := {"interval_sec":"间隔","cost":"增援","hp":"生命","damage":"攻击","speed":"移速","cooldown":"攻间","reach":"射程","stable_ticks":"稳定"}
			var unit := ""
			if key in ["cooldown","stable_ticks"]:
				a *= C.STEP
				b *= C.STEP
			if key in ["interval_sec","cooldown","stable_ticks"]:
				unit = "s"
			elif key == "cost":
				unit = "灵"
			u.label(names[key],x-92,y,18,u.MUTED)
			var text := "%s → %s%s"%[str(a).trim_suffix(".0"),str(b).trim_suffix(".0"),unit]
			u.label(interval_text(p) if key == "interval_sec" else text,x+31,y,19,u.ICE)
			y += 25
		if p.empty_slot >= 0:
			u.label("%d号营将空"%(p.empty_slot+1),x,437,21,u.RED,true)
		if p.conflicts:
			u.label("丢弃重复",x-95,475,18,u.RED)
			if p.conflicts.size() == 1:
				u.label(Organs.DEFS[p.conflicts[0]].name,x+48,475,19,u.RED,true)
			else:
				for i in p.conflicts.size():
					var size := minf(36,184.0/p.conflicts.size())
					u._draw_organ_badge(u,p.conflicts[i],Rect2(x-48+i*size,475-size/2,size,size))
	elif base and mat:
		u.label(p.reason,x,316,21,u.RED)
	else:
		u.icon("soul",Vector2(x,304),91)
	if c and c.overload:
		u.label("超载+%d"%c.overload+("   超灵上限" if c.over_mana_cap else ""),x,407,20,u.GOLD,true)
	u.button("cancel",Rect2(x-134,510,82,54),"取消","" if base or mat else "off")
	u.button("fuse",Rect2(x-42,510,176,54),"确认缝魂","gold" if p.ok else "off",21)


func _dialog(u,x: float) -> void:
	var s: Dictionary = u.prep
	if modal == "empty":
		u.dialog(600,250)
		u.label("所有兵营均为空",x,297,29,u.RED,true)
		u.label("无法出兵与召援",x,348,21,u.CREAM)
		u.button("regroup",Rect2(x-251,393,235,58),"去编组","gold",22)
		u.button("force_start",Rect2(x+16,393,235,58),"跳过选择并出征" if u.rogue.pending(u) else "仍要出征","",21)
		return
	if modal == "menu":
		u.menu()
		return
	if modal == "info":
		if detail in s.materials:
			_part(u,x,s.materials[detail].organ)
		else:
			var p := Forge.preview_fusion(s,base,mat)
			var c: Dictionary = _resolved(s,detail) if detail in s.cards else (p.after if p.ok else _resolved(s,base))
			_details(u,x,c)
		return
	if modal in ["part","remove"]:
		_part(u,x,detail)
		return
	if modal in ["camp","fill"]:
		var ids: Array = s.cards.keys()
		if modal == "fill":
			if camp:
				ids.append_array(s.materials.keys())
			ids.erase(base if camp else mat)
		u.dialog(1050,570)
		u.label("%d号营"%(camp+1) if modal == "camp" else "缝魂工坊",x,124,26,u.GOLD,true)
		if ids.size() > PICKER_PAGE:
			for side in [-1,1]:
				var start: int = picker_start+side*PICKER_PAGE
				u.button("picker/%d"%start,Rect2(x+side*352-50,553,100,54),"<" if side<0 else ">",
					"" if start>=0 and start<ids.size() else "off",22)
		for index in range(picker_start,mini(picker_start+PICKER_PAGE,ids.size())):
			var i := index-picker_start
			var id: String = ids[index]
			var cx: float = x-423+(i%7)*141
			var y: float = 232+floori(i/7.0)*189
			var r := Rect2(cx-66,y-73,132,162)
			u.hud._plate(u,r,u.INK,u.GOLD if modal=="camp" and id==s.barracks[camp].card_id else u.EDGE)
			u.regions[("assign/" if modal=="camp" else "fill_card/")+id] = r
			_item(u,id,cx,y-11,91)
			var slot := Forge.slot_of(s,id)
			if slot >= 0:
				u.label("%d营"%(slot+1),cx-39,y-53,18,u.GOLD)
			if id in s.cards:
				var card := _resolved(s,id)
				for j in card.organs.size():
					u._draw_organ_badge(u,card.organs[j],Rect2(cx-58+(j%5)*23,y+25-floori(j/5.0)*24,23,23))
			u.label(Units.DEFS[s.cards[id].kind].name if id in s.cards else Organs.DEFS[s.materials[id].organ].name,cx,y+66)
		if modal == "camp":
			u.button("assign/",Rect2(x+12,553,208,54),"卸下","" if s.barracks[camp].card_id else "off")
		u.button("close",Rect2(x-221,553,208,54),"返回")
		return
	u.dialog(768,388)
	if modal == "conflict":
		var p := Forge.preview_fusion(s,base,mat)
		u.label("丢弃重复器官",x,227,29,u.RED,true)
		for i in p.conflicts.size():
			u.label(Organs.DEFS[p.conflicts[i]].name,x+(i%4-1.5)*145,291+floori(i/4.0)*43,20,u.GOLD)
		u.label("消耗 "+p.lost.name+("   %d号营将空"%(p.empty_slot+1) if p.empty_slot>=0 else ""),x,404,21,u.RED)
		u.button("discard",Rect2(x+15,458,260,57),"丢弃并缝魂","gold",22)
	elif modal == "enemy":
		var c := Units.stats(detail)
		Actors.draw_portrait(u,detail,[],Rect2(x-320,241,188,192),true)
		u.label(c.name,x+88,224,28,u.GOLD,true)
		var hp: int = c.hp
		if c.is_boss:
			hp = ceili(hp*C.DIFFICULTIES[u.run.d.get("difficulty","normal")].boss_hp/100.0)
		u.label("生命 %s    攻击 %s    射程 %s"%[hp,c.damage,c.reach],x+88,284,21)
		u.label("攻间 %ss    移速 %s"%[c.cooldown*C.STEP,c.speed],x+88,326,20,u.ICE)
		if c.is_boss:
			u.label(boss_trait(detail,u.run.d.get("rules_version",8)),x+88,389,20,u.RED)
		else:
			for i in 2:
				var o: String = Units.REMAINS[detail][1][i]
				u._draw_organ_badge(u,o,Rect2(x-88+i*190,365,44,44))
				u.label(Organs.DEFS[o].name,x+13+i*190,387)
	else:
		u.label("雾谷速查",x,217,29,u.GOLD,true)
		for i in 4:
			u.label(["大厅与矿场每波产金，祭坛提高回灵和上限。","兵营按主路自动出兵，空营不出兵。","缝魂消耗右槽，移植件可花灵力拆回。","限时破垒、坚守城门或斩杀首领，依本波目标而定。"][i],x,278+i*43,20,u.CREAM)
	u.button("close",Rect2(x-275 if modal=="conflict" else x-130,458,260,57),"返回")


static func boss_trait(kind: String,rules := 10) -> String:
	match kind:
		"boss_alpha_wolf": return "追击残血 · 每10秒召唤疾狼"
		"boss_broodmother": return "定身施毒 · 每11秒孵蛛"
		"boss_iron_colossus": return "护甲反伤 · 每5秒重击"
		"boss_crypt_lich": return "噬魂寒霜 · 每10秒群疗召骨"
	if rules>=10:
		return "半血狂怒 · 双路禁卫 · 重击范围扩大"
	return "每%d秒重击   范围%d   伤害%d"%[C.SLAM_PERIOD*C.STEP,C.SLAM_RADIUS,C.SLAM_DAMAGE]


func _part(u,x: float,id: String) -> void:
	u.dialog(610,348)
	u.label(Organs.DEFS[id].name,x,241,28,u.GOLD,true)
	u._draw_organ_badge(u,id,Rect2(x-42,275,84,84))
	u.label(EFFECT.get(id,Organs.DEFS[id].effect),x,398,20,u.ICE)
	if modal == "remove":
		var p := Forge.preview_detach(u.prep,base,id)
		u.button("detach",Rect2(x+11,446,210,54),"拆 · "+u.RogueUI.price(p,"灵"),"gold" if p.ok else "off",22)
	u.button("close",Rect2(x-220 if modal=="remove" else x-105,446,210,54),"返回")


func _details(u,x: float,c: Dictionary) -> void:
	u.dialog(1040,634)
	u.face(c,x-363,197,157)
	u.label(c.name,x+55,98,31,u.GOLD,true)
	u.label("生命 %s     攻击 %s     攻间 %ss     射程 %s     移速 %s"%[c.hp,c.damage,c.cooldown*C.STEP,c.reach,c.speed],x+71,155,21)
	u.label("每批 %d     间隔 %ss     增援 %d灵     稳定 %ds     衰败 %d%%/s"%[c.batch,c.interval_sec,c.cost,c.stable_ticks*C.STEP,c.decay_rate_per_sec*100],x+71,201,19,u.ICE)
	u.label("负荷 %d / %d     超载 = 负荷超出容量的部分"%[c.load,c.capacity],x+71,252,19,u.GOLD)
	var lord_id: String = u.profile.d.selected_lord if u.in_hub else u.prep.lord_id
	var percent: int = Lords.traits(lord_id).get("load_cost",C.LOAD_COST)
	u.label("每超载1点，基础间隔 +%d%%，增援费 +%d%%，向上取整。"%[C.LOAD_TIME,percent],x+71,287,18,u.MUTED)
	if c.organs.size()>10:
		var next := 1-organ_page
		u.button("organs/%d"%next,Rect2(x+205,593,169,55),"更多器官   %d/2"%(organ_page+1))
	for index in range(organ_page*10,mini(c.organs.size(),(organ_page+1)*10)):
		var i := index%10
		var id: String = c.organs[index]
		var cx: float = x-466+(i%2)*491
		var y: float = 353+floori(i/2.0)*51
		u._draw_organ_badge(u,id,Rect2(cx,y-20,40,40))
		u.label(Organs.DEFS[id].name,cx+51,y,18,u.GOLD,false,true)
		u.label(EFFECT.get(id,Organs.DEFS[id].effect),cx+143,y,18,u.CREAM,false,true)
	u.button("close",Rect2(x-115,593,230,55),"返回","ice",21)
