extends RefCounted
const C = preload("res://army/data/config.gd")
const Tactics = preload("res://army/sim/army_tactics.gd")
const ThemeArt = preload("res://army/view/army_theme.gd")
const Actors = preload("res://army/view/army_actors.gd")
const Ink = preload("res://army/view/army_ink.gd")
const HELP := {"warden":"己控区 · 4秒减伤40% · 城门除外",
	"stitcher":"选旗 · 回复20% · 延寿5秒 · 衍生除外",
	"harbinger":"选旗 · 5秒移速+35% 攻频+20%"}
var active := false
var aiming := false
var draft := {}


func cancel() -> void:
	active = false
	aiming = false
	draft = {}


func act(u,key: String) -> void:
	if key=="skill/open" and not active:
		u.teams.clear()
		u.hud.cancel()
		u.hud.lane = -1
		active = true
	elif key=="skill/cast" and active:
		if u.battle.issue_skill(draft):
			u.save_run()
		else:
			u.tell("目标失效 · 次数保留")
		cancel()
	else:
		cancel()


func _point(u) -> Dictionary:
	var hit: String = u.hit(u.pointer)
	if hit.begins_with("banner/") and u.view.city.lord_id!="warden":
		return {"flag":int(hit.get_slice("/",1))}
	if hit!="ground" or u.pointer.y>=610:
		return {}
	if u.view.city.lord_id=="warden":
		return {"lane":u.stage.pick_lane(u._local(u.pointer)),"x":u.world_x(u.pointer)}
	return {"flag":u.unit_at(u.pointer).get("flag",0)}


func release(u, canceled: bool) -> void:
	u.end_precision()
	aiming = false
	if canceled:
		cancel()
	else:
		draft = _point(u)
	u.queue_redraw()


func scout(u,w: Dictionary) -> void:
	if u.prep.has("field"):
		if not u.scout_marks or not u.scout_marks.visible:
			draw_field_scout(u,w,u)
		return
	var weights := [0,0]
	for row in w.plan:
		weights[row.lane] += row.count*u.Campaign.Waves.THREAT[row.kind]
	var lane := 0 if weights[0]>=weights[1] else 1
	var next := Tactics.forecast(w,0)
	var text: String = "主攻"+u.LANES[lane]+"  ·  "+w.template_name
	if next:
		text += "   %s%s %ds"%[u.LANES[next.row.lane],next.name,roundi(next.row.plan_tick*C.STEP)]
	u.panel(Rect2(u.width-392,87,372,51))
	u.label(text,u.width-206,112,18,u.GOLD,true)


func _telegraph(u,v: Dictionary) -> void:
	var raid := Tactics.flank(v.wave)
	var next := Tactics.forecast(v.wave,v.tick)
	var text := ""
	var wolf := false
	var lane := -1
	if next and next.row.due_tick-v.tick<=C.SCOUT_LEAD:
		lane = next.row.lane
		wolf = next.row.kind=="wolf"
		var left: int = next.row.due_tick-v.tick
		text = next.name+("  %ds"%ceili(left*C.STEP) if left>0 else "  集结")
	elif raid and raid.actual_tick<0:
		lane = 1-raid.lane
		text = "牵制"
	for unit in v.units:
		if unit.get("windup",0)>v.tick:
			var pos: Vector2 = u.stage.unit_center(unit.uid)
			if not pos.is_finite():
				continue
			var tip := pos-Vector2(80,0)
			Ink.line(u,pos-Vector2(22,0),tip,u.RED,3)
			for sign_y in [-1,1]:
				Ink.line(u,tip,tip+Vector2(14,9*sign_y),u.RED,3)
		if unit.has("cover"):
			var guard: Vector2 = u.stage.unit_center(unit.cover)
			if guard.is_finite():
				u.draw_arc(guard,37,PI*.68,PI*1.32,20,Color("e8ba7fa6"),3,true)
				if not text:
					text = "掩护"
					lane = unit.lane
		if unit.kind in C.SLAM_BOSSES and unit.slam_tick-v.tick>C.COLOSSUS_WARNING and u.hud.enrage_left<=0:
			var center := Vector2(u.width*.48,178 if active else 88)
			if not u.teams.flag and not u.teams.ids and not u.teams.gesture:
				u.panel(Rect2(center-Vector2(100,20),Vector2(200,40)))
				u.label("%s重击  %ds"%[u.LANES[unit.lane],ceili((unit.slam_tick-v.tick)*C.STEP)],center.x,center.y,18,u.RED)
	if not text:
		return
	var center := Vector2(u.width-241,199+lane*222)
	u.panel(Rect2(center-Vector2(101,23),Vector2(202,46)),Color("211520df"),Color("986454"))
	var mark := center-Vector2(76,0)
	if wolf:
		Actors.draw_portrait(u,"wolf",[],Rect2(mark-Vector2(22,21),Vector2(44,42)),true)
	else:
		u.hud._mark(u,mark,"HOLD" if text.begins_with("盾阵") or text=="掩护" else "flag",u.RED,.76)
	u.label(u.LANES[lane]+" "+text,center.x+15,center.y,18,u.GOLD,true)


func _ring(u,t: Dictionary,color: Color) -> void:
	if t.get("lane",-1) not in [0,1] or not is_finite(t.x):
		return
	var points := PackedVector2Array()
	for i in 48:
		var world := Vector2(t.x,C.LANE_Y[t.lane])+Vector2.RIGHT.rotated(TAU*i/48)*C.LORD_SKILLS.warden.radius
		points.append(u.stage.to_global(u.stage.world_to_screen(world)))
	u.draw_colored_polygon(points,Color(color,.10))
	points.append(points[0])
	u.draw_polyline(points,color,2.5,true)


func draw(u) -> void:
	var v: Dictionary = u.view
	if not v.has("skill") or u.hud.menu or u.hud.legend or u.confirm_reset or u.city.open() or u.hud.inspected:
		return
	if v.has("field"):
		_field_skill(u,v)
		return
	var s: Dictionary = v.skill
	var lord: String = v.city.lord_id
	var alive: bool = s.until>v.tick
	if not u.is_in_city() and not u.hud.mode and u.hud.supply.slot<0:
		_telegraph(u,v)
		if alive and lord=="warden":
			_ring(u,s.target,u.GOLD)
		if alive:
			for row in v.units:
				if Tactics.protected(v,row) or maxi(row.get("horn_until",0),row.get("stitch_until",0))>v.tick:
					_mark(u,row.uid,u.GOLD if lord!="stitcher" else u.ICE)
	if v.paused or u.is_in_city() or u.hud.mode or u.hud.lane>=0 or u.hud.supply.slot>=0 \
			or u.teams.gesture or u.teams.flag or u.teams.ids:
		return
	var rect := Rect2(22,83,195,74)
	var color: Color = u.ICE if active else (u.MUTED if s.used and not alive else u.GOLD)
	u.hud._plate(u,rect,Color("0d1826"),color)
	var portrait := ThemeArt._illustration("lord_"+lord)
	var frame := Rect2(26,87,64,66)
	var crop := ThemeArt.cover_region(portrait,frame)
	crop.position.x *= .35
	u.draw_texture_rect_region(portrait,frame,crop)
	u.label(C.LORD_SKILLS[lord].name,151,105,20,color,true)
	var count := "已用" if s.used else "免费 ×1"
	if alive:
		count = "%.1fs"%((s.until-v.tick)*C.STEP)
	u.label(count,151,135,18,color)
	if not s.used and not s.pending:
		u.regions["skill/open"] = rect
	if not active:
		return
	var t := _point(u) if aiming else draft
	var p := Tactics.preview(v,t)
	if lord=="warden" and t:
		_ring(u,t,u.ICE if p.ok else u.RED)
	for uid in p.ids:
		_mark(u,uid,u.ICE)
	var hint: String = HELP[lord]
	if t and not p.ok:
		hint = "请选择己控路面" if lord=="warden" else "请选择已归队的友军"
	elif p.ok:
		hint = "%d 人  ·  "%p.ids.size()+hint
	var x := 228.0
	u.panel(Rect2(x,82,686,75))
	u.label(hint,x+222,119,18,u.CREAM if p.ok or not t else u.RED)
	u.button("skill/cancel",Rect2(x+449,92,96,54),"取消")
	u.button("skill/cast",Rect2(x+554,92,120,54),"施放 ×1","gold" if p.ok else "off")


func _mark(u,id: int,color: Color) -> void:
	var pos: Vector2 = u.stage.unit_center(id)
	if pos.is_finite():
		u.draw_arc(pos,29,.14,TAU-.14,26,color,2,true)
		Ink.line(u,pos+Vector2(-6,-35),pos+Vector2(6,-35),color,3)


func draw_field_scout(u,w: Dictionary,canvas: CanvasItem) -> void:
	u.field.points.clear()
	# Batches often share an entrance. Transform each distinct position once.
	var area := Rect2(0,69,u.width,545)
	var positions := {}
	var incoming := false
	for row in w.plan:
		if row.has("pos") and not positions.has(row.pos):
			var point: Vector2 = u.field.screen(u,row.pos)
			positions[row.pos] = point
			incoming = incoming or area.has_point(point)
	if w.plan and not incoming:
		u.hud.field_ui._alert(u,"field/locate/camp","attack",w.plan[0].pos,u.RED,canvas)
	# Second-wave detachments head for the altar. Show their locked approach
	# at the destination too, even when the spawn is outside this viewport.
	for threat in u.prep.field.threats:
		var at: Vector2 = u.field.screen(u,threat.pos)
		if Rect2(48,138,u.width-96,438).has_point(at):
			var dir := at.direction_to(u.field.screen(u,threat.from))
			for j in 3:
				var tip := at+dir*(74+j*32)
				canvas.draw_polyline([tip+dir*14-dir.orthogonal()*9,tip,tip+dir*14+dir.orthogonal()*9],u.RED,4,true)
			u.hud.field_ui.icon(canvas,"attack",at+Vector2.UP*84,u.RED)
		break
	var clusters := {}
	for row in w.plan:
		if not row.has("pos"):
			continue
		var pos: Vector2 = row.pos
		for anchor in clusters:
			if positions[anchor].distance_to(positions[pos])<130:
				pos = anchor
				break
		var counts: Dictionary = clusters.get_or_add(pos,{})
		counts[row.kind] = counts.get(row.kind,0)+row.count
	for anchor in clusters:
		var p: Vector2 = positions[anchor]
		if not area.has_point(p):
			continue
		var counts: Dictionary = clusters[anchor]
		var width := 78*counts.size()
		var x := clampf(p.x-width*.5,10,u.width-width-10)
		var y := clampf(p.y-126,90,516)
		canvas.draw_line(p,Vector2(x+width*.5,y+70),u.RED,2,true)
		u.diamond(p,6,u.RED,canvas)
		for kind in counts:
			ThemeArt.thin_plate(canvas,Rect2(x,y,74,82),u.PANEL,u.EDGE,7)
			Actors.draw_portrait(canvas,kind,[],Rect2(x+10,y+1,54,56),true)
			u.draw_label_on(canvas,str(counts[kind]),x+37,y+66,19,u.CREAM)
			x += 78


func field_radius() -> float:
	var script: Script = Tactics
	var map: Script = script.get_script_constant_map().get("M")
	return map.get_script_constant_map().SKILL_RADIUS if map else C.LORD_SKILLS.warden.radius


func _field_skill(u,v: Dictionary) -> void:
	if v.paused or not u.field.ground_allowed(u) or u.field.aim:
		return
	var s: Dictionary = v.skill
	var lord: String = v.city.lord_id
	var r := Rect2(15,82,74,90)
	var alive: bool = s.until>v.tick
	var color: Color = u.MUTED if s.used and not alive else u.GOLD
	u.hud._plate(u,r,u.INK,color)
	var image := ThemeArt._illustration("lord_"+lord)
	var frame := Rect2(20,86,64,61)
	var crop := ThemeArt.cover_region(image,frame)
	crop.position.x *= .35
	u.draw_texture_rect_region(image,frame,crop)
	u.label("%.1fs"%((s.until-v.tick)*C.STEP) if alive else ("×0" if s.used or s.pending else "×1"),52,158,18,color)
	u.regions["field/skill" if not s.used and not s.pending else "blocked"] = r
	if alive:
		if lord=="warden" and s.target.has("pos"):
			var radius := field_radius()
			var ring := PackedVector2Array()
			for i in 49:
				ring.append(u.field.screen(u,s.target.pos+Vector2.RIGHT.rotated(TAU*i/48)*radius))
			u.draw_polyline(ring,u.GOLD,2.0,true)
		for row in v.units:
			if maxi(row.get("horn_until",0),row.get("stitch_until",0))>v.tick:
				_mark(u,row.uid,u.ICE)
	for row in v.units:
		if row.get("windup",0)>v.tick:
			var pos: Vector2 = u.field.foot(u,row)
			var face: Vector2 = row.get("facing",Vector2.LEFT)
			var tip: Vector2 = u.field.screen(u,u.field.position(row)+face*row.reach)
			u.draw_line(pos,tip,u.RED,3,true)
			u.diamond(tip,6,u.RED)
