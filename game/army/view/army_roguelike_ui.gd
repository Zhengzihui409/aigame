extends RefCounted
## Only display state lives here. Campaign owns locked offers, prices and usage.
const Actors = preload("res://army/view/army_actors.gd")
const Relics = preload("res://army/data/relics.gd")
const Lords = preload("res://army/data/lords.gd")
const Organs = preload("res://army/data/organs.gd")
const Buildings = preload("res://army/data/buildings.gd")
const City = preload("res://army/sim/army_city.gd")
const Forge = preload("res://army/sim/army_forge.gd")
const C = preload("res://army/data/config.gd")
const CATEGORIES := {"fusion":"缝合","tactics":"调度","economy":"经营"}
const COLORS := {"fusion":Color("90ddbf"),"tactics":Color("90daf5"),"economy":Color("efbe77")}
const QUOTES := {
	"fog_lantern":"「灯油只够照一条路。另一边的人，得摸黑走。」",
	"blind_bonesmith":"「隔着布袋，你摸得出哪一枚还在跳吗？」",
	"gatekeeper_bet":"「城门上这层新漆，天亮还能一笔不少吗？」",
	"mine_iou":"「矿工愿意先垫钱，代价是下一趟多拉走两车矿。」",
}
const DECLINE := {"fog_lantern":"离开","blind_bonesmith":"留下原件","gatekeeper_bet":"不下注","mine_iou":"拒签"}
const PAGE := 5
var expanded := false
var target := ""
var offset := 0
var detail := ""


static func lord(record: Dictionary) -> String:
	var id: String = record.get("lord_id",Lords.DEFAULT)
	return id if Lords.DEFS.has(id) else Lords.DEFAULT


static func price(p: Dictionary, currency: String) -> String:
	return "%d%s"%[p.cost,currency] + (" (-%d)"%p.discount if p.get("discount",0) else "")


static func discounts(u) -> Array:
	var result := []
	var s: Dictionary = u.prep
	if Relics.has_relic(s,"blank_deed"):
		for id in s.plots:
			var p := City.preview_upgrade(s,id)
			if p.get("discount",0):
				result.append("升级 -%d金"%p.discount)
				break
	if Relics.has_relic(s,"stitch_needle"):
		for id in s.cards:
			if s.cards[id].grafts:
				var p := Forge.preview_detach(s,id,s.cards[id].grafts.keys()[0])
				if p.get("discount",0):
					result.append("拆件 -%d灵"%p.discount)
				break
	if Relics.has_relic(s,"vigil_candle"):
		for item in s.morgue:
			var p: Dictionary = u.run.preview_remains(item.id,"revive")
			if p.get("discount",0):
				result.append("复活 -%d灵"%p.discount)
				break
	return result


func pending(u) -> bool:
	var offer: Dictionary = u.run.extra_choice()
	return offer.kind != "" and not offer.resolved


func back() -> bool:
	if detail:
		detail = ""
	elif expanded:
		expanded = false
	else:
		return false
	return true


func act(u, action: String) -> bool:
	var key := action.get_slice("/",1)
	var id := action.get_slice("/",2)
	if key == "info":
		if u.phase == u.BATTLE:
			# Reuse the transient order hint. Never pause or change the active command.
			var def: Dictionary = Relics.DEFS[id]
			u.tell(def.name+" · "+short_rule(id))
		else:
			detail = id
		return false
	if u.phase != u.PREP:
		return false
	var p := {}
	match key:
		"close": back()
		"show": expanded = pending(u)
		"page":
			offset = int(id)
			target = ""
		"part": target = id
		"pick": p = u.run.choose_relic(id)
		"event": p = u.run.resolve_event(id,target if id == "trade" else "")
	if not p:
		return false
	if not p.ok:
		u.tell(p.reason)
		return false
	if p.has("organ"):
		# The exchanged stock item may still be in a preview slot.
		if u.workshop.mat == target:
			u.workshop.mat = ""
		u.tell("换得 "+Organs.DEFS[p.organ].name)
	if id and id != "skip":
		u.sound.play("relic")
	expanded = false
	target = ""
	return true


static func short_rule(id: String) -> String:
	match id:
		"blank_deed": return "上波留地，整备首升普通建筑 -2金"
		"vigil_candle": return "整备首次复活旧寄存遗骸 -3灵"
		"empty_coffin_drum": return "单营有移植，第二批提前至多2秒"
	return Relics.DEFS[id].effect


static func used(r: Dictionary, id: String, combat: bool) -> bool:
	# battle_used still describes the previous wave until the next deployment.
	return id in r.prep_used or (combat and id in r.battle_used)


func strip(u, r: Dictionary, start: Vector2, combat := false) -> void:
	for i in r.relics.size():
		var id: String = r.relics[i]
		var size := 44.0 if combat else 51.0
		var rect := Rect2(start+Vector2(i*(size+7),0),Vector2.ONE*size)
		var dim := used(r,id,combat)
		var tint: Color = COLORS[Relics.DEFS[id].category]
		u.regions["rogue/info/"+id] = rect
		u.hud._plate(u,rect,u.INK,u.EDGE if dim else (u.CREAM if rect.has_point(u.pointer) else tint))
		emblem(u,id,rect.grow(-3))
		if dim:
			u.hud._plate(u,rect.grow(-1),Color("050b17b8"),u.EDGE)


func header(u,x: float) -> void:
	var r: Dictionary = u.run.d.roguelike
	strip(u,r,Vector2(x-608,79))
	if pending(u):
		var offer: Dictionary = u.run.extra_choice()
		var text: String = "选择遗物" if offer.kind == "relic" else Relics.EVENTS[offer.event_id].name
		var rect := Rect2(x+345,79,263,51)
		u.regions["rogue/show"] = rect
		u.glow(rect.get_center(),326,Color("ffa73155"))
		u.hud._plate(u,rect,Color("58371f") if rect.has_point(u.pointer) else Color("352316"),u.GOLD,15)
		for side in [-1,1]:
			u.hud._gem(u,rect.get_center()+Vector2(side*101,0),8,u.GOLD)
		u.label(text,rect.get_center().x,104,22,u.GOLD,true)
	elif r.pending:
		var e: Dictionary = r.pending
		match e.event_id:
			"gatekeeper_bet": u.label("零门损获胜返 %d金"%e.return_gold,x+477,104,19,u.GOLD)
			"mine_iou": u.label("下波大厅收入 -%d金"%e.debt,x+477,104,19,u.GOLD)
			"fog_lantern": u.label("提灯 · "+u.LANES[e.lane]+"先行",x+477,104,19,u.GOLD)


func draw(u,x: float) -> void:
	if detail:
		var def: Dictionary = Relics.DEFS[detail]
		u.dialog(674,346)
		emblem(u,detail,Rect2(x-48,205,96,96))
		u.label(def.name,x,330,27,u.GOLD,true)
		u.label(def.effect,x,383,21,u.CREAM)
		var spent := used(u.run.d.roguelike,detail,false)
		u.button("rogue/close",Rect2(x-125,438,250,56),"已用 · 返回" if spent else "返回","ice",21)
		return
	if not expanded or not pending(u):
		return
	var offer: Dictionary = u.run.extra_choice()
	u.dialog(1176,610)
	var relic: bool = offer.kind == "relic"
	var title: String = "选择遗物" if relic else Relics.EVENTS[offer.event_id].name
	u.hub._rule(u,x-194,110,69,u.hub.BRASS)
	u.hub._rule(u,x+194,110,69,u.hub.BRASS)
	u.label(title,x,108,31,u.GOLD,true)
	u.button("rogue/close",Rect2(x+355,83,200,52),"先看城建 / 侦察","",20)
	if relic:
		_cards(u,x,offer.options)
		return
	var id: String = offer.event_id
	u.label(QUOTES[id],x,172,22,u.CREAM,true)
	match id:
		"blind_bonesmith": _trade(u,x,offer)
		"mine_iou": _loan(u,x,offer)
		"fog_lantern": _lantern(u,x)
		"gatekeeper_bet":
			var p: Dictionary = u.run.preview_event("bet")
			u.sigil(Vector2(x,306),77,u.GOLD)
			u.icon("tower",Vector2(x,305),110)
			u.label("修门不抵损伤" if p.ok else p.reason,x,427,20,u.MUTED if p.ok else u.RED)
			u.button("rogue/event/bet",Rect2(x-295,479,590,62),
				"押 %d金  ·  下波零门损获胜返 %d金"%[offer.stake,offer.return_gold],"gold" if p.ok else "off",22)
	u.button("rogue/event/skip",Rect2(x-133,577,266,54),DECLINE[id],"",20)


func _cards(u,x: float,options: Array) -> void:
	for i in options.size():
		var id: String = options[i]
		var def: Dictionary = Relics.DEFS[id]
		var cx := x+(i-(options.size()-1)*0.5)*375
		var tint: Color = COLORS[def.category]
		var ok: bool = u.Campaign.Rogue.can_offer(u.run.d,id)
		u.hub._frame(u,Rect2(cx-180,163,360,386),tint,Color("0c1929"))
		u.hud._plate(u,Rect2(cx-62,150,124,41),u.INK,tint,13)
		u.label(CATEGORIES[def.category],cx,170,19,tint,true)
		u.sigil(Vector2(cx,282),76,tint)
		emblem(u,id,Rect2(cx-69,213,138,138))
		u.label(def.name,cx,390,28,u.GOLD,true)
		u.label(short_rule(id),cx,431,19,u.CREAM)
		u.button("rogue/pick/"+id,Rect2(cx-123,466,246,56),"领取" if ok else "条件已变化","gold" if ok else "off",22)
	u.button("rogue/pick/",Rect2(x-142,577,284,54),"跳过 · 无补偿","",20)


func _lantern(u,x: float) -> void:
	var fog: Dictionary = Relics.EVENTS.fog_lantern
	var lineup: Array = u.run.preview_opening().lineup
	for i in 2:
		var cx := x+(i-0.5)*469
		var key: String = ["upper","lower"][i]
		var p: Dictionary = u.run.preview_event(key)
		u.hub._frame(u,Rect2(cx-216,226,432,298),u.hub.BRASS)
		emblem(u,"lantern_path",Rect2(cx-43,243,86,86))
		for lane in 2:
			var n := lineup.filter(func(b): return b.lane == lane).size()
			var speed: float = fog.light if i == lane else fog.dark
			u.label("%s首批  ·  %d 营   %+d%%"%[u.LANES[lane],n,roundi((speed-1)*100)],cx,348+lane*37,
				21,u.ICE if i == lane else u.RED)
		u.button("rogue/event/"+key,Rect2(cx-154,438,308,60),"照"+u.LANES[i] if p.ok else p.reason,"gold" if p.ok else "off",23)
	u.label("最长 %ds  ·  接敌或调兵即止"%(fog.ticks*C.STEP),x,548,18,u.MUTED)


func _trade(u,x: float,offer: Dictionary) -> void:
	var keys: Array = offer.targets.keys()
	var count := mini(PAGE,keys.size()-offset)
	for i in count:
		var id: String = keys[i+offset]
		var part: Dictionary = offer.targets[id]
		var cx := x+(i-(count-1)*0.5)*172
		var box := Rect2(cx-79,216,158,118)
		var selected := id == target
		var valid: bool = u.run.preview_event("trade",id).ok
		u.hud._plate(u,box,Color("213852") if selected else u.INK,u.GOLD if selected else u.EDGE)
		u._draw_organ_badge(u,part.organ,Rect2(cx-34,222,68,68))
		u.label(Organs.DEFS[part.organ].name,cx,307,20,u.GOLD if selected else u.CREAM,true)
		if valid:
			u.regions["rogue/part/"+id] = box
		else:
			u.draw_rect(box.grow(-2),Color("060918ad"))
	if keys.size()>PAGE:
		for side in [-1,1]:
			var start: int = offset+PAGE*side
			u.button("rogue/page/%d"%start,Rect2(x+side*487-31,244,62,62),"<" if side<0 else ">",
				"" if start>=0 and start<keys.size() else "off",24)
	var chosen := target if target else str(keys[offset])
	var part: Dictionary = offer.targets[chosen]
	var p: Dictionary = u.run.preview_event("trade",chosen)
	var pool: Array = part.candidates
	u.label("等概率换取" if target else "选一枚散件 · 预览 "+Organs.DEFS[part.organ].name+" 可换器官",x,365,19,u.ICE)
	for i in pool.size():
		var cx := x+(i-(pool.size()-1)*0.5)*88
		u._draw_organ_badge(u,pool[i],Rect2(cx-24,383,48,48))
		u.label(Organs.DEFS[pool[i]].name,cx,451,18,u.MUTED)
	var text := "交出 %s + %d灵  ·  换取随机普通器官"%[Organs.DEFS[part.organ].name,offer.mana_cost]
	if not target:
		text = "选择散件  ·  另付 %d灵"%offer.mana_cost
	u.button("rogue/event/trade",Rect2(x-303,487,606,60),text if p.ok else p.reason,"gold" if target and p.ok else "off",22)


func _loan(u,x: float,offer: Dictionary) -> void:
	var p: Dictionary = u.run.preview_event("borrow")
	if p.ok:
		u.label("现有 %d金   →   %d金      下波大厅实收 %d金"%[u.prep.gold,p.gold_after,p.fixed_after],x,231,22,u.ICE)
		# Identical build quotes share a line, retaining every eligible plot.
		var groups := {}
		for project in p.projects:
			var name: String = Buildings.NAMES[project.kind]
			if project.action == "build":
				var key := "建"+name+"  %d金"%project.cost
				groups.get_or_add(key,[]).append(str(project.plot+1))
			else:
				var b: Dictionary = u.prep.buildings[project.instance_id]
				if b.kind == "barrack":
					name = "%d号营"%(int(b.instance_id.get_slice("_",1))+1)
				elif b.plot_index>=0:
					name += " %d"%(b.plot_index+1)
				groups["升"+name+"  %d金"%project.cost] = []
		var columns := ceili(groups.size()/4.0)
		var stride := 1050.0/columns
		for i in groups.size():
			var key: String = groups.keys()[i]
			var slots: Array = groups[key]
			var cx := x+(i%columns-(columns-1)*0.5)*stride
			var y := 293+floori(float(i)/columns)*49
			u.hud._plate(u,Rect2(cx-minf(238,stride/2-6),y-21,minf(476,stride-12),42),u.INK,u.hub.BRASS)
			u.label(key+("   ·   地块 "+"/".join(slots) if slots else ""),cx,y,19,u.CREAM)
	else:
		u.label(p.reason,x,356,23,u.RED)
	u.button("rogue/event/borrow",Rect2(x-282,487,564,60),"预支 %d金  ·  下波获胜扣 %d金"%[offer.advance,offer.debt],
		"gold" if p.ok else "off",22)


# B1's static painters and extra rows are optional in an isolated UI checkout.
# Never rewrite a unit in Battle. Only the detached stage snapshot gets a stand-in.
const STAND_INS := {"necromancer":"archer","wraith":"bat","enemy_mage":"archer","enemy_wraith":"wolf"}


static func needs_portrait(kind: String) -> bool:
	return kind in STAND_INS and not Actors.BOUNDS.has(kind)


class StagePreview:
	var source
	var aliases := {}
	var events: Array:
		get: return source.events

	func ui_state() -> Dictionary:
		var snapshot: Dictionary = source.ui_state()
		for unit in snapshot.units:
			if unit.kind in aliases:
				unit.kind = aliases[unit.kind]
		return snapshot

	func preview_summon(card: String,lane: int,x: float) -> Dictionary:
		return source.preview_summon(card,lane,x)


static func stage_source(battle):
	var preview := StagePreview.new()
	for kind in STAND_INS:
		if needs_portrait(kind):
			preview.aliases[kind] = STAND_INS[kind]
	preview.source = battle
	return battle if preview.aliases.is_empty() else preview


static func emblem(u,id: String,rect: Rect2,silhouette := false) -> void:
	var art: Script = Actors
	if id in Relics.DEFS and art.has_method("draw_relic_icon"):
		art.call("draw_relic_icon",u,id,rect)
		return
	if id in Lords.DEFS and art.has_method("draw_lord_crest"):
		art.call("draw_lord_crest",u,id,rect)
		return
	var span := minf(rect.size.x,rect.size.y)
	var gold: Color = Color("040814") if silhouette else u.GOLD
	var light: Color = gold if silhouette else (u.RED if id.begins_with("enemy") else u.ICE)
	var dark := Color("07111f")
	u.draw_set_transform(rect.get_center(),0,Vector2.ONE*span/100)
	if not silhouette:
		u.glow(Vector2.ZERO,125,Color(light,0.32))
	if id in Lords.DEFS:
		var crest := PackedVector2Array([Vector2(-33,-32),Vector2(0,-42),Vector2(33,-32),
			Vector2(28,14),Vector2(0,43),Vector2(-28,14),Vector2(-33,-32)])
		u.draw_colored_polygon(crest,Color("142437"))
		u.draw_polyline(crest,gold,3,true)
		for side in [-1,1]:
			for j in 3:
				u.draw_line(Vector2(side*30,j*8-21),Vector2(side*(47-j*3),j*11-36),gold,3,true)
	var p := Vector2.ZERO
	match id:
		"warden":
			for i in 3:
				var h := 22 if i==1 else 12
				u.draw_rect(Rect2((i-1)*12-4,-h,8,36),gold)
				u.diamond(Vector2((i-1)*12,-h-3),4,light)
			u.draw_arc(Vector2(0,14),6,PI,TAU,16,dark,5,true)
		"harbinger","necromancer","enemy_mage","wraith","enemy_wraith":
			var hood := PackedVector2Array([Vector2(-23,6),Vector2(-14,-21),Vector2(0,-28),Vector2(14,-21),
				Vector2(23,6),Vector2(12,19),Vector2(0,27),Vector2(-12,19),Vector2(-23,6)])
			u.draw_colored_polygon(hood,dark)
			u.draw_polyline(hood,light,3,true)
			for side in [-1,1]:
				u.draw_line(Vector2(4*side,0),Vector2(14*side,-6),light,4,true)
				if id != "harbinger":
					u.draw_line(Vector2(side*15,17),Vector2(side*32,39),light,3,true)
			u.diamond(Vector2(0,-15),5,gold)
			if id in ["necromancer","enemy_mage"]:
				u.draw_line(Vector2(-34,39),Vector2(-34,-27),gold,4,true)
				u.diamond(Vector2(-34,-30),9,light)
		"stitcher","stitch_needle":
			for side in [-1,1] if id=="stitcher" else [1]:
				var tip := Vector2(-22*side,25)
				var eye := Vector2(19*side,-23)
				u.draw_line(tip,eye,gold,4,true)
				u.draw_arc(eye,5,0,TAU,24,gold,3,true)
			u.draw_arc(Vector2(-3,-4),20,-2.8,1.6,36,light,3,true)
			u.diamond(p,6,light)
		"soul_bell":
			u.draw_arc(Vector2(0,-8),22,PI,TAU,40,gold,5,true)
			for side in [-1,1]:
				u.draw_line(Vector2(22*side,-9),Vector2(30*side,21),gold,5,true)
				u.draw_arc(p,39,-0.5 if side>0 else PI-0.5,0.5 if side>0 else PI+0.5,19,light,3,true)
			u.draw_line(Vector2(-35,22),Vector2(35,22),gold,6,true)
			u.diamond(Vector2(0,30),9,light)
			u.diamond(Vector2(0,-34),6,gold)
			u.diamond(p,12,light)
		"empty_coffin_drum":
			u.draw_rect(Rect2(-31,-20,62,46),Color("41212b"))
			for i in 5:
				u.draw_line(Vector2(-30+i*12,-23 if i%2 else 24),Vector2(-18+i*12,24 if i%2 else -23),gold,3,true)
			for y in [-25,26]:
				u.draw_line(Vector2(-36,y),Vector2(36,y),gold,6,true)
			u.draw_line(Vector2(-29,-41),Vector2(13,-28),light,4,true)
			u.diamond(Vector2(13,-28),8,light)
		"blank_deed":
			u.draw_rect(Rect2(-26,-35,52,69),Color("69462a"))
			u.draw_rect(Rect2(-26,-35,52,69),gold,false,3)
			for y in [-34,34]:
				u.draw_line(Vector2(-32,y),Vector2(32,y),gold,6,true)
			for y in [-20,-11,-2]:
				u.draw_line(Vector2(-17,y),Vector2(12,y),gold,2,true)
			u.diamond(Vector2(12,17),13,light)
		"vigil_candle":
			u.draw_rect(Rect2(-10,-5,20,36),gold)
			u.draw_line(Vector2(-27,31),Vector2(27,31),gold,6,true)
			u.diamond(Vector2(0,-21),12,light)
			u.diamond(Vector2(0,-31),7,light)
		"lantern_path","soul_siphon":
			u.draw_arc(Vector2(0,-30),11,PI,TAU,24,gold,3,true)
			for side in [-1,1]:
				u.draw_line(Vector2(side*25,-20),Vector2(side*17,25),gold,4,true)
				u.draw_line(Vector2(side*26,-20),Vector2(0,-33),gold,4,true)
			u.draw_line(Vector2(-25,25),Vector2(25,25),gold,5,true)
			u.diamond(p,15,light)
			u.diamond(Vector2(0,34),7,gold)
		_:
			var tint: Color = u.RED if id=="volatile_core" and not silhouette else light
			for i in 8:
				var dir := Vector2.from_angle(i*PI/4)
				u.draw_line(dir*10,dir*(41 if not i%2 else 30),tint,4,true)
				u.diamond(dir*26,5,gold)
			u.diamond(p,18,tint)
	u.draw_set_transform(Vector2.ZERO)
