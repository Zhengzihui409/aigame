extends RefCounted
const Ink = preload("res://army/view/army_ink.gd")
## Foot-relative silhouettes shared between battle and cards. All art faces right
## in local space. Only the presentation transform mirrors enemies.
const WEB := preload("res://art/web.svg")
const HALO := preload("res://art/halo.svg")
const SHADOW := preload("res://art/shadow.svg")
const ICE := Color("a7ecff")
const INK := Color("080c18")
const BONE := Color("f0efda")
const SOUL := Color("39ffae")
const RED := Color("ff3d35")
const Units = preload("res://army/data/units.gd")
const ROWS := ["skeleton","bone_thrall","spider","wolf","bat","iron_guard","archer","brute",
	"bone_guard","enemy_archer","armored","enemy_wolf","enemy_spider","enemy_brute","boss_monarch",
	"necromancer","wraith","enemy_mage","enemy_wraith"]
const CELL := Vector2(192,144)
const PIVOT := Vector2(90,128)
const RES := 1.5
const POSES = preload("res://army/art/poses.png")
const ORGANS = preload("res://army/art/organs.png")
const INSIGNIA = preload("res://army/art/relics.png")
const TILE := 192
const PARTS := ["bat_wing","thorn_shell","bone_marrow","iron_plate","web_silk",
	"venom_sac","giant_heart","wolf_fang","leech_fang","keen_eye","soul_siphon","frost_touch","volatile_core"]
const RELICS := ["empty_coffin_drum","stitch_needle","soul_bell","lantern_path","blank_deed","vigil_candle"]
const LORDS := ["warden","stitcher","harbinger"]
const ALIAS := {"enemy_bone":"bone_guard","enemy_armor":"armored"}
const HEIGHT := {"skeleton":66,"bone_thrall":42,"bone_guard":61,"wolf":44,"enemy_wolf":44,
	"archer":68,"enemy_archer":68,"armored":84,"iron_guard":81,"spider":46,"enemy_spider":53,
	"bat":62,"brute":90,"enemy_brute":93,"boss_monarch":113,
	"necromancer":83,"wraith":70,"enemy_mage":86,"enemy_wraith":71}
const BOUNDS := {
	"skeleton":Rect2(-40,-103,91,108), "bone_thrall":Rect2(-30,-103,69,108),
	"bone_guard":Rect2(-30,-103,89,108), "archer":Rect2(-42,-110,108,116),
	"armored":Rect2(-49,-119,109,125), "wolf":Rect2(-73,-65,146,72),
	"spider":Rect2(-69,-66,138,71), "enemy_spider":Rect2(-70,-79,140,84),
	"bat":Rect2(-86,-101,172,87),"brute":Rect2(-67,-106,143,112),
	"enemy_brute":Rect2(-67,-113,155,119),"boss_monarch":Rect2(-79,-126,173,132),
	"necromancer":Rect2(-40,-121,124,125),"enemy_mage":Rect2(-55,-124,122,128),
	"wraith":Rect2(-66,-105,139,106),"enemy_wraith":Rect2(-74,-111,148,112)}
# Brow, jaw, sternum and upper back in the same coordinates as the bake.
const SOCKETS := {
	"skeleton":[Vector2(7,-90),Vector2(13,-61),Vector2(2,-44),Vector2(-20,-53)],
	"wolf":[Vector2(37,-46),Vector2(54,-21),Vector2(15,-28),Vector2(-14,-42)],
	"bat":[Vector2(12,-65),Vector2(22,-43),Vector2(1,-40),Vector2(-17,-55)],
	"spider":[Vector2(22,-41),Vector2(33,-18),Vector2(-4,-29),Vector2(-25,-44)],
	"armored":[Vector2(6,-98),Vector2(17,-70),Vector2(2,-49),Vector2(-30,-64)],
	"brute":[Vector2(22,-90),Vector2(33,-63),Vector2(0,-49),Vector2(-36,-69)],
	"necromancer":[Vector2(9,-98),Vector2(14,-71),Vector2(1,-51),Vector2(-22,-64)],
	"enemy_mage":[Vector2(9,-98),Vector2(14,-71),Vector2(1,-51),Vector2(-28,-64)],
	"wraith":[Vector2(16,-88),Vector2(24,-63),Vector2(1,-49),Vector2(-24,-62)],
	"enemy_wraith":[Vector2(16,-88),Vector2(24,-63),Vector2(1,-49),Vector2(-30,-62)]}
# Forward hand, foreleg or leading talon. Jaw grafts stay at the mouth.
const CLAWS := {"skeleton":Vector2(27,-34),"archer":Vector2(42,-38),"wolf":Vector2(34,-14),
	"bat":Vector2(17,-27),"spider":Vector2(44,-18),"armored":Vector2(39,-30),
	"brute":Vector2(47,-22),"necromancer":Vector2(37,-48),"enemy_mage":Vector2(37,-48),
	"wraith":Vector2(41,-43),"enemy_wraith":Vector2(41,-43)}
var c: CanvasItem


static func _row(kind: String, enemy: bool) -> String:
	kind = ALIAS.get(kind,kind)
	if enemy and kind in ["wolf","archer"]:
		return "enemy_"+kind
	if kind.begins_with("enemy_") and kind not in ROWS:
		return kind.trim_prefix("enemy_")
	return kind


static func _base(key: String) -> String:
	return "armored" if key == "iron_guard" else key.trim_prefix("enemy_")


static func _bounds(key: String) -> Rect2:
	return BOUNDS.get(key,BOUNDS.get(_base(key),Rect2()))


static func _mounts(key: String, organs: Array) -> Array:
	var result := []
	if organs.is_empty():
		return result
	var base := _base(key)
	var species: Dictionary = Units.DEFS.get(key,{})
	var native: String = species.get("native","")
	var sockets: Array = SOCKETS.get(key,SOCKETS.get(base,SOCKETS.skeleton))
	var back: Vector2 = sockets[3]
	var chest: Vector2 = sockets[2]
	var jaw: Vector2 = sockets[1]
	var claw: Vector2 = CLAWS.get(key,CLAWS.get(base,jaw))
	var crowded := organs.size()-int(native in organs) > 5
	for id in PARTS:
		if id not in organs or id == native or id in species.get("abilities",[]):
			continue
		var center := back
		var size := 36.0
		match id:
			"bat_wing":
				center += Vector2(-30,-24)
				size = 84
			"thorn_shell":
				center += Vector2(-16,-10) if "bone_marrow" in organs and native != "bone_marrow" else Vector2(-10,-12)
				size = 50
			"bone_marrow":
				center += Vector2(3,-19) if "thorn_shell" not in organs else Vector2(4,-27)
				size = 46
			"web_silk":
				center += Vector2(-8,9)
				size = 45
			"iron_plate":
				center = chest+Vector2(-11,-6) if base == "brute" else chest+Vector2(-6,-3)
				size = 50
			"venom_sac":
				center = back+Vector2(-10,18) if "web_silk" not in organs or native == "web_silk" else back+Vector2(-20,25)
				size = 36
			"giant_heart":
				center = chest+Vector2(4,3)
				size = 34
			"keen_eye":
				center = sockets[0]
				size = 30
			"wolf_fang":
				center = jaw+Vector2(7,3)
			"leech_fang":
				center = jaw+Vector2(21 if "wolf_fang" in organs and native != "wolf_fang" else 8,11)
				size = 40
			"soul_siphon":
				var occupied := ("web_silk" in organs and native != "web_silk") or "venom_sac" in organs
				center = back+Vector2(-38 if occupied else -14,14)
				size = 43
			"frost_touch":
				center = claw+Vector2(6,-2)
				if "leech_fang" in organs or ("wolf_fang" in organs and native != "wolf_fang"):
					center += Vector2(10,5)
				size = 43
			"volatile_core":
				center = chest+Vector2(-16,5) if "giant_heart" in organs else chest
				if "iron_plate" in organs and "giant_heart" not in organs:
					center += Vector2(8,5)
				size = 34
		# At extreme overload, fan the shoulder and chest clusters into two
		# tiers. Keep each graft's centre exposed even with all 12 transplants.
		if crowded:
			size *= 0.76
			match id:
				"bat_wing": center = back+Vector2(-33,-30)
				"thorn_shell": center = back+Vector2(-17,-12)
				"bone_marrow": center = back+Vector2(2,-32)
				"web_silk": center = back+Vector2(-10,10)
				"venom_sac": center = back+Vector2(-19,29)
				"soul_siphon": center = back+Vector2(-36,8)
				"iron_plate": center = chest+Vector2(-15,-11)
				"giant_heart": center = chest+Vector2(9,6)
				"volatile_core": center = chest+Vector2(-13,13)
				"wolf_fang": center = jaw+Vector2(6,2)
				"leech_fang": center = jaw+Vector2(27,6)
				"frost_touch":
					center = claw+Vector2(5,8)
					if base in ["spider","wolf"]:
						center = claw+Vector2(-8 if base == "spider" else 3,12)
		result.append([PARTS.find(id),Rect2(center-Vector2.ONE*size*0.5,Vector2.ONE*size)])
	return result


static func draw_portrait(canvas: CanvasItem, kind: String, organs: Array, rect: Rect2,
		enemy := false, silhouette := false) -> void:
	var key := _row(kind,enemy)
	if key not in ROWS or not rect.has_area():
		return
	var bounds := _bounds(key)
	var mounts := _mounts(key,organs)
	for mount in mounts:
		bounds = bounds.merge(mount[1])
	var s := minf(rect.size.x/bounds.size.x,rect.size.y/bounds.size.y)*0.96
	var hostile := enemy or kind.begins_with("enemy_") or kind in ["bone_guard","armored","boss_monarch"]
	var scale := Vector2(-1 if hostile else 1,1)*s
	var xf := Transform2D(0,scale,0,rect.get_center()-bounds.get_center()*scale)
	if silhouette:
		var src := Rect2(CELL*RES*Vector2(4,ROWS.find(key)),CELL*RES)
		_quad(canvas,POSES,xf,Rect2(-pivot(key),CELL),src,Color("040814"))
		return
	_pose(canvas,key,xf,4,0)
	_grafts(canvas,mounts,xf,0)


static func draw_organ_icon(canvas: CanvasItem, organ_id: String, rect: Rect2, silhouette := false) -> void:
	var index := PARTS.find(organ_id)
	if index < 0 or not rect.has_area():
		return
	var size := Vector2.ONE*minf(rect.size.x,rect.size.y)
	canvas.draw_texture_rect_region(ORGANS,Rect2(rect.get_center()-size/2,size),Rect2(TILE*index,TILE,TILE,TILE),
		Color("040814") if silhouette else Color.WHITE)


static func draw_relic_icon(canvas: CanvasItem, relic_id: String, rect: Rect2) -> void:
	_insignia(canvas,RELICS.find(relic_id),rect)


static func draw_lord_crest(canvas: CanvasItem, lord_id: String, rect: Rect2) -> void:
	var index := LORDS.find("warden" if lord_id == "warden_classic" else lord_id)
	if index >= 0:
		_insignia(canvas,RELICS.size()+index,rect)


static func _insignia(canvas: CanvasItem, index: int, rect: Rect2) -> void:
	if index < 0 or not rect.has_area():
		return
	var size := Vector2.ONE*minf(rect.size.x,rect.size.y)
	canvas.draw_texture_rect_region(INSIGNIA,Rect2(rect.get_center()-size/2,size),Rect2(TILE*index,0,TILE,TILE))


# Transform the quad here, keeping the canvas transform identical across all actors.
static func _quad(canvas: CanvasItem, tex: Texture2D, xf: Transform2D, box: Rect2, src: Rect2, tint: Color) -> void:
	var a := box.position
	var b := box.end
	var uv := src.position/tex.get_size()
	var end := src.end/tex.get_size()
	canvas.draw_primitive([xf*a,xf*Vector2(b.x,a.y),xf*b,xf*Vector2(a.x,b.y)],[tint],
		[uv,Vector2(end.x,uv.y),end,Vector2(uv.x,end.y)],tex)


static func pivot(key: String) -> Vector2:
	# Reserve extra room above the broken crown and ahead of the sweeping sword.
	return Vector2(83,133) if key == "boss_monarch" else PIVOT


static func _pose(canvas: CanvasItem, key: String, xf: Transform2D, frame: int, hurt: float) -> void:
	var src := Rect2(CELL*RES*Vector2(frame,ROWS.find(key)),CELL*RES)
	_quad(canvas,POSES,xf,Rect2(-pivot(key),CELL),src,Color.WHITE+Color(1.25,0.85,0.6,0)*hurt*hurt)


static func _grafts(canvas: CanvasItem, mounts: Array, xf: Transform2D, phase: float) -> void:
	for mount in mounts:
		var box: Rect2 = mount[1]
		if PARTS[mount[0]] == "giant_heart":
			box = box.grow(1.4*sin(phase))
		_quad(canvas,ORGANS,xf,box,Rect2(TILE*mount[0],0,TILE,TILE),Color.WHITE)


func _shape(coords: Array, color: Color, border := 0.0, offset := Vector2.ZERO) -> void:
	var pts := PackedVector2Array()
	for i in range(0,coords.size(),2):
		pts.append(offset+Vector2(coords[i],coords[i+1]))
	c.draw_colored_polygon(pts,color)
	pts.append(pts[0])
	c.draw_polyline(pts,INK if border > 0 else color,maxf(border,0.8),true)


func _oval(p: Vector2, radius: Vector2, color: Color, border := 0.0) -> void:
	var points := PackedVector2Array()
	for i in 24:
		points.append(p+Vector2.from_angle(i*TAU/24)*radius)
	c.draw_colored_polygon(points,color)
	points.append(points[0])
	c.draw_polyline(points,INK if border > 0 else color,maxf(border,0.8),true)


func _stroke(points: PackedVector2Array, color: Color, width: float, border := 0.0) -> void:
	if border > 0:
		c.draw_polyline(points,INK,width+2*border,true)
	c.draw_polyline(points,color,width,true)


func _glow(p: Vector2, radius: float, tint: Color) -> void:
	c.draw_texture_rect(HALO,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false,tint)


func _limb(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	# Rounded bone ends avoid sharp miter spikes when a joint bends back.
	var finish := b-a
	var length := finish.length()
	if length < 0.1:
		return
	var normal := finish.orthogonal().normalized()*width*0.5
	c.draw_line(a,b,INK,width+4.6,true)
	for p in [a,b]:
		c.draw_circle(p,width*0.63+2.2,INK,true,-1,true)
	c.draw_line(a,b,color,width,true)
	for p in [a,b]:
		c.draw_circle(p,width*0.63,color,true,-1,true)
	c.draw_line(a+normal*0.56,b+normal*0.56,color.darkened(0.22),1.2,true)


func _body(kind: String, step: float, reach: float) -> void:
	match kind:
		"spider","enemy_spider":
			_spider(step,reach,kind == "enemy_spider")
		"wolf","enemy_wolf":
			_wolf(step,reach,kind == "enemy_wolf")
		"armored","iron_guard":
			_iron(step,reach,kind == "armored")
		"bat":
			_bat(step,reach)
		"brute","enemy_brute":
			_giant(step,reach,kind == "enemy_brute")
		"boss_monarch":
			_monarch(step,reach)
		"necromancer","enemy_mage":
			_mage(step,reach,kind == "enemy_mage")
		"wraith","enemy_wraith":
			_wraith(step,reach,kind == "enemy_wraith")
		_:
			_skeleton(kind,step,reach)


func render_army(canvas: Node2D, units: Array, tick: int, moving: Dictionary, fx) -> void:
	c = canvas
	var time: float = fx.clock
	for u in units:
		var feet: Vector2 = u.feet
		var r := Vector2(24,9) if u.is_summoned_minion else Vector2(44,14)
		if u.is_boss:
			r *= 1.6
		c.draw_texture_rect(SHADOW,Rect2(feet-r,r*2),false)
		c.draw_texture_rect(SHADOW,Rect2(feet-r*0.73,r*1.46),false)
	for u in units:
		var feet: Vector2 = u.feet
		var aura := RED if u.enemy else (ICE if u.mounts.size() else SOUL)
		c.draw_texture_rect(HALO,Rect2(feet-Vector2(45,22),Vector2(90,39)),false,Color(aura,0.54))
	for u in units:
		var feet: Vector2 = u.feet
		if u.enemy:
			for i in 2:
				var p := feet+Vector2(13*i-24,1)
				Ink.polyline(c,[p+Vector2(8,-5),p,p+Vector2(8,5)],Color("ff705e"),2,true)
		else:
			var fused: bool = not u.mounts.is_empty()
			var r := Vector2(29,9) if fused else Vector2(18,6)
			var prev := Vector2.RIGHT
			for j in range(1,25):
				var v := Vector2.from_angle(j*TAU/24)
				Ink.line(c,feet+prev*r,feet+v*r,ICE if fused else SOUL,1.65,true)
				if fused and j%3 == 0:
					Ink.line(c,feet+v*r*0.7,feet+v*r*1.32,Color.WHITE,1.7,true)
				prev = v
		var kind: String = u.row
		var facing := -1.0 if u.enemy else 1.0
		var phase: float = time*(16 if kind in ["wolf","enemy_wolf","bat"] else 11)+u.uid*1.7
		var floating := kind in ["wraith","enemy_wraith"]
		if floating:
			phase = time*4.6+u.uid*1.7
		var step := sin(phase)*float((moving.get(u.uid,false) or kind == "bat" or floating) and u.root_until <= tick)
		var bob := -absf(step)*3.2+sin(time*3.1+u.uid)*1.1
		if floating:
			bob = -3+cos(phase)*3.2
		var attack := clampf((fx.attack.get(u.uid,time)-time)/0.28,0,1)
		var hurt := clampf((fx.hurt.get(u.uid,time)-time)/0.2,0,1)
		var reach := attack*(1.0+0.55*sin(attack*PI))
		var recoil := hurt*sin((1-hurt)*TAU+0.7)
		var origin := feet+Vector2((reach*7-recoil*7)*facing,bob-absf(recoil)*2)
		var stretch := Vector2(1.0+reach*0.055-recoil*0.07,1.0-reach*0.045+recoil*0.045)
		var lean := reach*0.11-recoil*0.13
		var frame := roundi(4+step*4)
		if reach > 0.115:
			frame = 8+clampi(roundi(reach/0.23),1,5)
		if u.is_boss and fx.warnings.has(u.uid):
			lean = -0.04
			frame = 0
			origin = feet+Vector2(0,-3)
		u.xf = Transform2D(facing*lean,Vector2(facing,1)*u.art_scale*stretch,0,origin)
		u.frame = frame
		u.flash = hurt
	for u in units:
		_pose(c,u.row,u.xf,u.frame,u.flash)
	for u in units:
		_grafts(c,u.mounts,u.xf,time*10+u.uid)
	for u in units:
		var feet: Vector2 = u.feet
		if u.root_until > tick:
			c.draw_texture_rect(WEB,Rect2(feet-Vector2(38,62),Vector2(76,72)),false)
		elif u.slow_until > tick:
			c.draw_texture_rect(WEB,Rect2(feet-Vector2(26,13),Vector2(52,22)),false,Color(ICE,0.8))
	for u in units:
		_status(u,u.feet,time,tick)
	for u in units:
		_bar(u.bar,u)


static func prepare(u: Dictionary, bars: Array) -> void:
	u.row = _row(u.kind,u.enemy)
	u.art_scale = HEIGHT[u.row]/(-_bounds(u.row).position.y)
	u.mounts = _mounts(u.row,u.organs)
	var height: float = HEIGHT[u.row]
	for mount in u.mounts:
		height = maxf(height,-mount[1].position.y*u.art_scale)
	var width := _bar_width(u)+6
	var box := Rect2(u.feet-Vector2(width/2,height+12),Vector2(width,10))
	# Each retry moves above at least one occupied interval.
	for i in bars.size():
		var top := box.position.y
		for other: Rect2 in bars:
			if box.intersects(other):
				box.position.y = other.position.y-box.size.y
		if box.position.y == top:
			break
	u.bar = box.position+Vector2(width/2,2)
	bars.append(box)


func _status(u: Dictionary, feet: Vector2, time: float, tick: int) -> void:
	var height: float = HEIGHT[u.row]
	if u.poison_until > tick:
		for j in 3:
			var t := fposmod(time*0.9+j*0.34,1)
			var drop := feet+Vector2(16+3*sin(j*5+t*4),-height*(1-t)*0.78)
			Ink.line(c,drop,drop+Vector2.UP*5,Color("6cca38"),2,true)
			Ink.circle(c,drop,2.3,Color("c7ff74"))
	if not u.enemy and u.stable_ticks_left <= 0 and u.decay_rate_per_sec > 0:
		var p := feet - Vector2(7,height*0.72)
		var crack := PackedVector2Array([p,p+Vector2(7,7),p+Vector2(1,10),p+Vector2(9,21)])
		Ink.polyline(c, crack,Color("462e60"),3.5,true)
		Ink.polyline(c, crack,Color("eab9ff"),1.4,true)
		for i in 7:
			var t := fposmod(time*0.63+i/7.0,1)
			var a := feet+Vector2(-13+sin(i*7.0+t*4)*10,-t*height)
			Ink.line(c, a,a+Vector2(1,-5),Color(0.86,0.64,1,1-t),2,true)


func _skeleton(kind: String, step: float, reach: float) -> void:
	var thrall := kind == "bone_thrall"
	var archer := kind in ["archer","enemy_archer"]
	var enemy := kind in ["bone_guard","enemy_archer"]
	var bone := Color("958b8c") if enemy else (ICE if thrall else BONE)
	var shade := Color("595161") if enemy else Color("879eae")
	var eye := RED if enemy else (ICE if thrall else SOUL)
	var thickness := 4.0 if thrall else 6.0
	# Pivoting knees and alternating kicks keep the grounded toe on the baseline.
	for side in [-1,1]:
		var stride: float = side*step
		var toe := Vector2(side*11+stride*9,minf(stride,0)*8-3)
		var knee := toe*0.51+Vector2(5,-14)
		var color := bone if side == 1 else bone.darkened(0.18)
		_limb(Vector2(side*6,-30),knee,thickness,color)
		_limb(knee,toe,thickness-0.8,color)
		_oval(toe+Vector2(4,0),Vector2(8,3.6),color,2.6)
	# Spine, pelvis and open ribs.
	_stroke([Vector2(-1,-63),Vector2(-4,-42),Vector2(0,-29)],shade,7,3)
	_shape([-15,-34,-5,-32,0,-34,12,-35,8,-26,-1,-23,-11,-27],bone,3)
	for j in (2 if thrall else 3):
		var y := -55+j*7
		var r := 14-j*2
		_stroke([Vector2(-r,y+4),Vector2(-r+3,y),Vector2(2,y+3),
			Vector2(r,y),Vector2(r+1,y+4)],bone,3.6,1.65)
	_stroke([Vector2(2,-54),Vector2(2,-37)],bone,3.6)
	var wrist := Vector2(-21-step*6,-30+step*4)
	if archer:
		wrist = Vector2(8+reach*20,-43)
	if not thrall:
		var back_elbow := Vector2(-18,-40) if archer else Vector2(-25,-43)
		_limb(Vector2(-12,-52),back_elbow,5,bone)
		_limb(back_elbow,wrist,5,bone)
		_oval(wrist,Vector2(5,5),bone,2.4)
	if archer:
		_shape([-15,-52,-38,-57,-26,-67,-33,-84,-21,-99,0,-107,19,-98,27,-78,
			22,-56,9,-49],Color("471a2a" if enemy else "172c41"),4)
		_shape([-31,-85,-14,-100,1,-103,16,-97,-5,-96,-26,-78],Color("ad4243" if enemy else "699498"))
	_skull(bone,shade,eye,thrall)
	if archer:
		_shape([-27,-62,-23,-86,-12,-96,4,-101,21,-95,28,-85,12,-90,-7,-84,-12,-69],Color("742131" if enemy else "234e60"),3)
		_shape([-26,-58,-13,-63,10,-55,19,-59,14,-50,-2,-48],Color("9c3841" if enemy else "347179"),2)
	var grip := Vector2(42,-38) if archer else Vector2(26+reach*11,-37+reach*4)
	var elbow := Vector2(16+reach*3,-35)
	_limb(Vector2(12,-50),elbow,thickness,bone)
	_limb(elbow,grip,thickness,bone)
	if archer:
		_bow(wrist)
	elif not thrall:
		var end := grip+Vector2(8+reach*13,-32+reach*15)
		if enemy:
			_stroke([grip+Vector2(-3,10),end],Color("895943"),5,2.5)
			_shape([-6,2,-3,-7,11,-11,18,-4,16,11,5,6],Color("8c4a37"),3,end)
			_shape([11,-10,18,-4,16,10,12,4],Color("ccb5a0"),0,end)
		else:
			_stroke([grip+Vector2(-3,9),end],BONE,6,2.4)
			for side in [-1,1]:
				_oval(end+Vector2(side*4,side),Vector2(4.8,5),BONE,2)
	_oval(grip,Vector2(5,5),bone,2.4)


func _skull(bone: Color, shade: Color, eye: Color, broken: bool) -> void:
	# The cranium projects over a narrower jaw. The near socket is larger.
	_oval(Vector2(1,-80),Vector2(21.5,18.5),shade,4)
	_oval(Vector2(4,-82),Vector2(18,15),bone)
	_shape([-14,-76,21,-79,21,-68,16,-65,15,-56,-3,-56,-6,-64,-14,-67],bone)
	_stroke([Vector2(-14,-68),Vector2(-6,-64),Vector2(-3,-56),Vector2(15,-56),
		Vector2(16,-65),Vector2(21,-68),Vector2(21,-76)],INK,3)
	_shape([-14,-80,-8,-74,-8,-68,-2,-65,0,-59,-4,-59,-6,-64,-14,-67],shade)
	_oval(Vector2(-3,-75),Vector2(8.3,7.7),INK)
	_oval(Vector2(15,-76),Vector2(5.5,7),INK)
	_shape([-12,-86,4,-80,9,-81,20,-86,19,-82,10,-78,4,-78,-11,-82],bone)
	for x in [-1,16]:
		_glow(Vector2(x,-75),10,Color(eye,0.56))
		_shape([-2,1,0,-4,2,0,1,2,-1,2],eye,0,Vector2(x,-75))
		c.draw_circle(Vector2(x+0.5,-75),0.95,Color.WHITE,true,-1,true)
	_shape([7,-70,10,-65,5,-65],INK)
	for i in 3:
		c.draw_line(Vector2(1+i*5,-61),Vector2(1+i*5,-56),INK,1.9,true)
	if broken:
		_shape([-17,-93,-7,-99,-3,-89,-9,-90,-8,-83],INK)
	else:
		_stroke([Vector2(-9,-94),Vector2(-2,-91),Vector2(-6,-87)],shade,2)


func _bow(draw: Vector2) -> void:
	var curve := PackedVector2Array()
	for i in 16:
		var t := i/15.0
		curve.append(Vector2(24+19*sin(PI*t),-87+t*82))
	_stroke(curve,Color("d5c9aa"),4.3,2.8)
	_stroke([curve[0],draw,curve[-1]],Color("ece0c7"),1.8)
	_stroke([draw,Vector2(55,-43)],Color("d5c498"),2.2,1.2)
	_shape([49,-48,62,-43,49,-38],Color("d9d8c4"),1.5)


func _iron(step: float, reach: float, enemy: bool) -> void:
	var plate := Color("30384a")
	var steel := Color("737d8e")
	for side in [-1,1]:
		var toe := Vector2(side*(16+step*8),minf(side*step,0)*8-7)
		_stroke([Vector2(side*12,-45),toe,toe+Vector2(11,0)],plate,16,4)
		_stroke([toe-Vector2(5,8),toe+Vector2(9,-8)],steel,3)
	_shape([-35,-29,-29,-65,-18,-80,22,-77,28,-33,6,-21],plate,5)
	_shape([-32,-32,-6,-39,17,-33,9,-25],Color("101622"))
	_shape([-44,-54,-35,-75,-19,-80,0,-67,-10,-48,-34,-46],plate,5)
	_stroke([Vector2(-41,-55),Vector2(-32,-72),Vector2(-20,-76),Vector2(-5,-69)],steel,4)
	if not enemy:
		_skull(BONE,Color("738792"),SOUL,false)
		_shape([-29,-85,-24,-103,-6,-113,12,-109,27,-98,29,-88,7,-82],plate,4)
		_stroke([Vector2(-26,-87),Vector2(7,-83),Vector2(27,-89)],Color("81b0bd"),3)
		_shape([-40,-65,-34,-71,-25,-75,-11,-69,-21,-66],Color("8ca8bc"))
	else:
		# Closed iron visor behind a single heavy kite shield.
		_shape([-22,-77,-24,-96,-14,-109,4,-115,21,-107,27,-94,21,-70,5,-62],plate,5)
		_shape([-21,-97,-12,-107,4,-112,19,-106,3,-106,-12,-96],steel)
		_shape([-18,-91,7,-85,26,-92,24,-79,7,-71,-17,-79],INK)
		_shape([-13,-87,4,-82,2,-77,-10,-81],RED)
		_shape([12,-82,24,-88,20,-80,13,-77],RED)
		_shape([4,-103,11,-97,10,-73,5,-67,2,-92],steel)
		_glow(Vector2(4,-81),17,Color("ff333388"))
	var offset := Vector2(8*reach,0)
	_shape([-5,-64,24,-74,52,-64,49,-29,24,-6,-3,-28],steel,5,offset)
	_shape([1,-60,24,-68,46,-60,43,-32,24,-14,2,-31],Color("121928"),2,offset)
	_shape([2,-59,23,-67,23,-16,4,-32],Color("303a4c"),0,offset)
	_stroke([offset+Vector2(24,-67),offset+Vector2(24,-16)],steel,3)
	for p in [Vector2(7,-55),Vector2(40,-55),Vector2(24,-24)]:
		c.draw_circle(p+offset,2.7,Color("bbc3c9"),true,-1,true)


func _spider(step: float, reach: float, enemy: bool) -> void:
	# Alternating diagonal leg groups around a low abdomen.
	for side in [-1,1]:
		for i in 4:
			var sway: float = step*(1 if i%2 else -1)*side
			var knee := Vector2(side*(54-i*10)+4*sway,-42+i*6)
			var foot := Vector2(side*(63-14*i)+7*sway,-2+minf(sway,0)*10)
			var joint := knee.lerp(foot,0.5)+Vector2(side*3,0)
			_stroke([Vector2(side*7,-26),knee,joint],INK,7.3)
			_stroke([Vector2(side*7,-26),knee,joint],Color("712f50" if enemy else "246061"),3.7)
			c.draw_colored_polygon([joint+Vector2(-4,-2),joint+Vector2(4,-2),foot],INK)
			c.draw_line(knee,knee.lerp(joint,0.54),Color("bc5562" if enemy else "5a9d99"),1.5,true)
	_oval(Vector2(-12,-36),Vector2(28,25),Color("311629" if enemy else "0c3039"),4.5)
	_oval(Vector2(-16,-44),Vector2(20,13),Color("542039" if enemy else "184754"))
	_stroke([Vector2(-33,-46),Vector2(-27,-53),Vector2(-12,-58)],Color("a7485d" if enemy else "43817d"),2.7)
	if enemy:
		for i in 4:
			var p := Vector2(-36+i*12,-47-sin(i*0.9)*10)
			_shape([-5,8,-9,-14-i*2,6,1,7,8],Color("642c49"),3,p)
			_shape([-8,-12-i*2,5,1,1,4],Color("cb656e"),0,p)
	var face := Vector2(18+reach*4,-24)
	_oval(face,Vector2(20,16),Color("102835"),4)
	if enemy:
		for i in 4:
			_oval(face+Vector2(-10+7*i,-8),Vector2(2.4,2.6),RED,1)
	for side in [-1,1]:
		var eye := face+Vector2(side*8+3,-1)
		_glow(eye,11,Color("ff2222be" if enemy else "29ffb474"))
		_shape([-5,-5,4,-1,5,2,2,5,-3,3],RED if enemy else SOUL,0,eye)
		var fang := face+Vector2(side*7+3,10)
		_shape([-4,0,4,-1,1,11],BONE,1.8,fang)


func _wolf(step: float, reach: float, enemy: bool) -> void:
	var red := Color("6e3037" if enemy else "44586d")
	var dark := Color("341d2a" if enemy else "1a2539")
	for side in [-1,1]:
		for i in 2:
			var stride: float = step*(1 if i else -1)*side
			var hip := Vector2(side*20,-25)
			var paw := Vector2(side*28+stride*16+(i*2-1)*8,-4+minf(stride,0)*11)
			var knee := hip.lerp(paw,0.52)+Vector2(-10+side*3,0)
			_stroke([hip,knee,paw,paw+Vector2(9,0)],dark if i == 0 else red,6.0,2.8)
	var wag := step*6
	_shape([-28,-44,-47,-40,-68,-51+wag,-60,-33+wag,-41,-23,-18,-28],dark,4)
	_shape([-39,-28,-31,-43,-10,-46,13,-53,34,-49,42,-31,19,-16,-10,-22,-27,-15],dark,4)
	_shape([-33,-37,-17,-44,13,-50,24,-39,12,-27,-11,-32],red)
	_shape([-11,-55,13,-50,20,-61,35,-48,44,-57,47,-40,52,-34,
		67,-30,63,-20,45,-17,35,-21,16,-13,18,-25,1,-19,8,-34,-8,-31,3,-43],red,4)
	_shape([20,-54,33,-43,22,-45,12,-37,17,-47],Color("ba5548" if enemy else "879bb0"))
	_shape([18,-26,27,-36,47,-38,50,-31,63,-29,61,-23,42,-20,34,-27,24,-18],Color("251727"))
	_shape([30,-37,44,-35,40,-30],RED if enemy else SOUL)
	_glow(Vector2(39,-33),11,Color(RED if enemy else SOUL,0.78))
	c.draw_line(Vector2(36,-35),Vector2(41,-34),Color("ffcf91" if enemy else "bcfff1"),2,true)
	_shape([43,-25,63,-24,54,-17+reach*4,42,-21],INK)
	for i in 2:
		_shape([0,0,5,0,2,7],BONE,0,Vector2(46+i*9,-25))
	_shape([61,-31,68,-30,65,-25,61,-26],INK)


func _bat(step: float, reach: float) -> void:
	for side in [-1,1]:
		var tip := -79-19*step
		var elbow := -93-10*step
		var lift := step*24
		_shape([side*6,-52,side*29,elbow,side*35,elbow-6,side*36,elbow+2,
			side*58,elbow+4,side*83,tip,side*69,tip+6,side*64,-44-lift,
			side*57,-51-lift,side*45,-49-lift,side*39,-32-lift,
			side*30,-43-lift*0.6,side*21,-41-lift*0.5,side*8,-29],Color("302241"),3)
		var joint := Vector2(side*32,elbow+5)
		for i in 3:
			var end := Vector2(side*(12+i*26),-33-i*6-lift)
			_shape([joint.x,joint.y,end.x,end.y-6,end.x-side*6,end.y-12],Color("614275"))
			_stroke([joint,end],Color("1a152d"),2)
		_stroke([Vector2(6*side,-51),joint,Vector2(side*55,elbow+6),Vector2(side*79,tip)],
			Color("917694"),2.4,1.3)
		_stroke([Vector2(side*4,-37),Vector2(side*13,-23),Vector2(side*19,-26)],Color("85668c"),2,1)
	_shape([-15,-55,0,-66,11,-54,9,-35,-9,-18,-6,-31,-19,-28],Color("191528"),3)
	var head := Vector2(12+reach*6,-54)
	_shape([-14,4,-19,-24,-6,-15,6,-14,13,-26,14,-6,20,1,12,11,1,14],Color("291d39"),3,head)
	_shape([-16,-19,-8,-12,-10,-5],Color("986794"),0,head)
	_shape([-6,2,17,1,10,11,2,9],INK,0,head)
	for i in 2:
		var eye := head+Vector2(-3+13*i,-4)
		_glow(eye,9,Color(SOUL,0.5))
		_shape([-4,-2,3,0,0,3],SOUL,0,eye)
		_shape([-1,9,3,9,1,16],BONE,0,eye)


func _giant(step: float, reach: float, enemy: bool) -> void:
	var bone := Color("68606a" if enemy else "d5d4bf")
	var shade := Color("382e41" if enemy else "72798a")
	var rim := Color("afa09a" if enemy else "fff7d8")
	for side in [-1,1]:
		var foot := Vector2(side*(23+step*10),-8+minf(0,step*side*10))
		_limb(Vector2(side*14,-42),foot,17,shade)
		_limb(foot,foot+Vector2(12,1),12,bone)
		_oval(foot+Vector2(3,-13),Vector2(11,9),bone,3)
	_shape([-39,-63,-33,-90,-18,-99,14,-98,44,-80,36,-43,15,-23,-17,-28],shade,5)
	for i in 4:
		var y := -77+i*12
		var r := 35-i*4
		_shape([-r,y,-r+12,y-4,4,y+6,r,y-3,r-3,y+5,5,y+16,-r+4,y+8],bone,2.6)
		_stroke([Vector2(-r+4,y+1),Vector2(1,y+9)],rim,1.9)
	if not enemy:
		_shape([-2,-48,6,-54,15,-48,10,-32,3,-34,-3,-40],INK,2)
		_shape([0,-46,5,-45,9,-49,12,-46,7,-35,1,-40],Color("6efbff"))
		_glow(Vector2(6,-42),13,Color("29defabb"))
	for side in [1,-1]:
		var shoulder := Vector2(side*36,-73+side*5)
		var elbow := shoulder+Vector2(side*14,27)
		var fist := Vector2(side*43+reach*(15 if side == 1 else 9),-19-reach*13)
		if enemy and side == 1:
			fist = Vector2(47+reach*12,-44+reach*10)
			_stroke([fist+Vector2(-9,22),fist+Vector2(12,-39)],Color("968174"),7,3)
			var hammer := fist+Vector2(12,-42+reach*6)
			_shape([-22,-18,16,-12,23,-19,24,14,12,10,-23,16,-18,6],shade,4,hammer)
			_shape([-17,-13,15,-8,19,-11,18,-3,-15,-6],bone,0,hammer)
			for j in [-1,1]:
				_stroke([hammer+Vector2(11*j,-14),hammer+Vector2(8*j,11)],rim,3)
		_limb(shoulder,elbow,18,shade)
		_limb(elbow,fist,20,bone)
		_shape([-20,1,-14,-17,3,-22,17,-13,21,6,10,16,-10,14],bone,4,shoulder)
		_shape([-17,-1,-11,-14,2,-19,14,-11,-5,-10],rim,0,shoulder)
		_shape([-14,4,4,11,15,1,11,12,2,15],shade,0,shoulder)
		_oval(fist,Vector2(16,12),shade,3)
		for j in 4:
			var knuckle := fist+Vector2(j*7-10,-3+absf(j-1.5)*2)
			_limb(knuckle,knuckle+Vector2(2,10),6,bone)
	if enemy:
		for i in 9:
			var link := Vector2(-41+i*9,-78+i*4+sin(i*0.35)*15)
			_oval(link,Vector2(7,5 if i%2 else 3),INK,2)
			_stroke([link+Vector2(-4,-2),link+Vector2(4,0)],Color("a89487"),2.5)
	var head := Vector2(20,-81)
	_shape([-21,-1,-19,-14,-8,-21,10,-19,21,-9,20,8,14,12,11,22,-6,18,-8,10,-18,6],bone,4,head)
	_shape([-16,-10,-5,-19,10,-17,-6,-13],rim,0,head)
	_shape([-14,-5,5,-1,19,-6,16,5,7,8,3,4,-6,8,-13,3],INK,0,head)
	for i in 2:
		var p := head+Vector2(-4+i*16,2)
		_glow(p,14,RED if enemy else SOUL)
		_shape([-4,-2,2,0,0,3],Color.WHITE,0,p)
	for i in 4:
		_limb(head+Vector2(i*5-4,13),head+Vector2(i*5-4,19),3,rim)


# Both casters expose a narrow rib cage and bony feet. Their hoods and
# implements have different negative spaces, even with the eye light removed.
func _mage(step: float, reach: float, enemy: bool) -> void:
	var cloth := Color("26182f" if enemy else "112e35")
	var fold := Color("54304d" if enemy else "215762")
	var rim := Color("af5870" if enemy else "70ac9f")
	var bone := Color("b4989a" if enemy else "efe6c7")
	var light := RED if enemy else SOUL
	for side in [-1,1]:
		var toe := Vector2(side*(10+step*9),minf(step*side,0)*8-4)
		_limb(Vector2(side*7,-31),toe,5,bone)
		_oval(toe+Vector2(4,0),Vector2(8,3),bone,2)
	var tail := -35-step*5
	_shape([-17,-69,-26,-52,tail,-13,tail+14,-21,-22,-6,-9,-16,-2,-8,6,-18,
		20,-9,14,-36,15,-62],cloth,3.7)
	_shape([-9,-48,tail+6,-19,-16,-26,-16,-16,-2,-33,2,-25,9,-17,8,-39],fold)
	_stroke([Vector2(-17,-42),Vector2(-7,-33),Vector2(8,-34)],INK,4)
	if enemy:
		_shape([-16,-75,-49,-81,-36,-65,-49,-48,-34,-52,-41,-30,-19,-43,2,-68],fold,3)
		_shape([-45,-78,-25,-67,-36,-59,-31,-67],rim)
	_stroke([Vector2(0,-69),Vector2(1,-41)],bone,5,2)
	for j in 3:
		var y := j*7-62
		_stroke([Vector2(-14+j,y),Vector2(3,y+5),Vector2(15-j,y+1)],bone,3.6,1.7)
	var palm := Vector2(-15+4*step,-34-5*reach)
	_limb(Vector2(-16,-61),Vector2(-24,-46),5,bone.darkened(0.2))
	_limb(Vector2(-24,-46),palm,4,bone)
	for i in 3:
		_stroke([palm+Vector2(i*3-3,0),palm+Vector2(i*3,5),palm+Vector2(i*3+4,6)],bone,2,1)
	# The necromancer wears a rounded cowl, the hostile mage a swept peak.
	if enemy:
		_shape([-31,-58,-26,-88,-43,-114,-19,-108,-4,-120,18,-109,31,-84,23,-62,3,-55],cloth,4)
		_shape([-36,-109,-13,-102,0,-116,16,-106,26,-90,9,-101,-12,-86,-25,-71,-18,-93],fold)
		_stroke([Vector2(-20,-104),Vector2(-5,-117),Vector2(16,-105)],rim,2)
	else:
		_shape([-32,-58,-25,-76,-25,-95,-16,-108,0,-116,17,-111,28,-96,
			28,-81,20,-63,6,-58],cloth,4)
		_shape([-28,-65,-21,-92,-14,-105,1,-112,15,-107,23,-99,3,-101,-13,-85],fold)
		_stroke([Vector2(-22,-95),Vector2(-14,-106),Vector2(1,-113),Vector2(14,-109)],rim,2.5)
	_shape([-16,-73,-11,-92,9,-104,23,-97,28,-82,19,-66,3,-59],INK,2)
	_shape([-8,-86,7,-98,20,-94,23,-80,18,-77,17,-69,4,-69,1,-75,-7,-78],bone,1.7)
	_shape([-9,-89,8,-85,24,-91,22,-81,15,-79,11,-82,5,-78,-5,-80],INK)
	_shape([9,-79,12,-75,7,-75],INK)
	for x in [6,11,15]:
		_stroke([Vector2(x,-73),Vector2(x,-68)],INK,1.5)
	for x in [1,18]:
		var eye := Vector2(x,-84)
		_glow(eye,12,Color(light,0.67))
		_shape([-4,-3,3,-1,2,2,-2,2],light,0,eye)
		c.draw_circle(eye,1.2,Color.WHITE)
	_stroke([Vector2(-19,-73),Vector2(-12,-92),Vector2(9,-104),Vector2(23,-97)],rim,2.4)
	_shape([-27,-70,-10,-69,4,-62,23,-66,14,-58,0,-55,-18,-60],fold,2.5)
	_stroke([Vector2(-22,-68),Vector2(2,-60),Vector2(19,-64)],rim,1.8)
	var hand := Vector2(37+10*reach,-47-4*step-8*reach)
	_limb(Vector2(14,-56),Vector2(21,-40),5,bone)
	_limb(Vector2(21,-40),hand,5,bone)
	var head := Vector2(hand.x+7+9*reach,-95+step*3+reach*5)
	var shaft := Color("916562") if enemy else bone
	_stroke([Vector2(31+reach*4,-4-absf(step)*4),hand,head+Vector2(-4,13),head],shaft,5,2.2)
	if enemy:
		_shape([0,16,-15,3,-19,-17,-8,-3,0,3,9,-4,18,-19,16,3],fold,3,head)
		_shape([-17,-13,-7,2,0,7,13,-5,9,4,0,11,-11,3],rim,0,head)
		_glow(head+Vector2(0,-8),20,Color("ff102bc0"))
		_shape([-9,-6,-8,-15,-4,-11,2,-26,4,-15,9,-18,8,-7,0,1],RED,0,head)
		_shape([-4,-6,1,-16,4,-7,0,-2],Color("fff3af"),0,head)
	else:
		_stroke([head+Vector2(-1,4),head+Vector2(-3,-14),head+Vector2(5,-20),head+Vector2(21,-17),
			head+Vector2(23,-11)],bone,4,2.1)
		var lamp := head+Vector2(21-step*4-reach*6,4)
		_stroke([head+Vector2(23,-12),lamp],Color("ebba71"),2,1)
		_shape([-10,-4,0,-11,10,-4,7,10,0,15,-7,10],Color("685538"),2.3,lamp)
		_shape([-7,-3,7,-3,5,9,-5,9],Color("19856d"),0,lamp)
		_glow(lamp,18,Color("42ffa8c0"))
		_shape([-4,3,1,-5,4,5,0,9,-3,7],Color("e4ff9b"),0,lamp)
		for y in [-5,10]:
			_stroke([lamp+Vector2(-9,y),lamp+Vector2(9,y)],Color("ffd482"),2.5,0.8)
	_oval(hand,Vector2(5,6),bone,2.3)
	for i in [-2,2]:
		_stroke([hand+Vector2(-1,i),hand+Vector2(5,i+1)],INK,1.3)


# Taper and fade each strip independently so the spirit trails part in motion.
func _veil(start: Vector2, bend: Vector2, tip: Vector2, width: float, tint: Color) -> void:
	var prev := start
	var across := (bend-start).orthogonal().normalized()*width
	for i in range(1,15):
		var t := i/14.0
		var a := start.lerp(bend,t)
		var b := bend.lerp(tip,t)
		var p := a.lerp(b,t)
		var edge := (b-a).orthogonal().normalized()*width*(1.0-0.97*t)
		var top := Color(tint,1.0-pow((i-1)/14.0,2.3))
		var bottom := Color(tint,1.0-pow(t,2.3))
		c.draw_primitive([prev-across,prev+across,p+edge,p-edge],[top,top,bottom,bottom],[])
		prev = p
		across = edge


func _wraith(step: float, reach: float, enemy: bool) -> void:
	var dark := Color("231323" if enemy else "113442")
	var fold := Color("621f37" if enemy else "176174")
	var rim := Color("c23a48" if enemy else "68d7d8")
	var light := Color("ff3935" if enemy else "77fff5")
	var bone := Color("b89699" if enemy else "b6e5e1")
	var drift := step*7
	_glow(Vector2(-14,-41),39,Color(rim,0.46))
	_veil(Vector2(-19,-57),Vector2(-27,-22+drift),Vector2(-58,-23-drift),12,fold)
	_veil(Vector2(-1,-58),Vector2(7,-14),Vector2(-54+drift,-10),17,dark)
	_veil(Vector2(-5,-52),Vector2(-3+drift,-20),Vector2(-52,-16+drift),7,rim)
	_veil(Vector2(4,-47),Vector2(9+drift,-22),Vector2(-19,-4),6,fold)
	_veil(Vector2(-32,-42+drift),Vector2(-44,-20),Vector2(-64,-34+drift),3,rim)
	_shape([-49,-38+drift,-31,-64,-16,-78,14,-77,19,-56,0,-29,-3,-43,-18,-32,
		-24,-46,-40,-31+drift,-35,-46],dark,3.3)
	_shape([-45,-42+drift,-27,-63,3,-70,-18,-54,-24,-41,-24,-50],fold)
	_shape([-26,-54,-5,-65,19,-66,4,-46,-6,-40,-4,-51,-16,-42,-13,-53],fold)
	for j in 3:
		var x := -11+4*j
		var y := -63+6*j
		_stroke([Vector2(x,y),Vector2(3,y+5),Vector2(12-j*2,y+2)],bone,2.7,1.3)
	if enemy:
		# A jagged mantle, split spines and a long, open screaming jaw.
		_shape([-28,-57,-64,-58+drift,-48,-69,-66,-86+drift,-24,-80,-41,-102,
			-9,-90,12,-107,33,-93,29,-73,12,-61],dark,4)
		_shape([-58,-82+drift,-20,-74,-32,-94,-4,-87,-19,-65,-43,-64,-33,-70],fold)
		_shape([-51,-80,-29,-76,-18,-68],rim)
	else:
		_shape([-54,-76+drift,-30,-79,-12,-95,12,-101,29,-91,34,-76,18,-60,
			-7,-60,-29,-66,-46,-54,-38,-68],dark,3.4)
		_shape([-47,-74+drift,-23,-77,-11,-92,11,-97,23,-90,4,-88,-15,-74,-33,-65],fold)
		_stroke([Vector2(-27,-77),Vector2(-11,-93),Vector2(11,-98),Vector2(22,-92)],rim,2.3)
	_shape([-6,-78,4,-90,19,-94,30,-86,32,-72,26,-70,24,-59,18,-64,13,-61,6,-70],bone,2.7)
	_shape([-3,-85,16,-80,31,-87,32,-76,24,-74,19,-77,12,-73,3,-75],INK)
	_shape([10,-71,24,-72,22,-57,17,-54,13,-62] if enemy else [11,-71,24,-71,19,-64],INK)
	for x in [9,26]:
		var eye := Vector2(x,-79)
		_glow(eye,14,Color(light,0.62))
		_shape([-5,-3,4,-2,2,2,-2,2],light,0,eye)
		c.draw_circle(eye,1,Color.WHITE)
	for side in [-1,1]:
		var wrist := Vector2(35-side*2+reach*16,-48+side*14+step*4-reach*6)
		var elbow := Vector2(16+reach*8-side*6,-39+side*10+step*3)
		_limb(Vector2(-2,-57),elbow,4.5,bone.darkened(0.27))
		_limb(elbow,wrist,4,bone.darkened(0.16))
		_shape([-9,-5,4,-9,9,0,1,6,-8,4],dark,2,wrist)
		_glow(wrist,16,Color(light,0.45))
		for j in 3:
			var p := wrist+Vector2(3+j*2,-6+j*6)
			var length: int = 22-j*3+side*3
			var bend: float = -6+j*2+side*2
			_shape([-4,-1,7,bend,length,bend+1,length+4,10-j*2,length-3,bend+5,
				9,bend+4,0,4],light,1.7,p)
			_shape([0,-1,8,bend+1,length-1,bend+2,8,bend+3],Color("ffb78c") if enemy else Color.WHITE,0,p)



func _monarch(step: float, reach: float) -> void:
	var blood := Color("7f122d")
	var brass := Color("bc8b6c")
	var steel := Color("342739")
	var drift := step*5
	# Ragged train, fur mantle and ribs of a long reliquary.
	_shape([-21,-84,-44,-74,-55,-58,-72,-56+drift,-61,-48,-74,-32,-56,-38,
		-70,-13+drift,-47,-20,-59,1,-31,-9,-23,-2,4,-19,32,-8,21,-63],Color("230e21"),4)
	_shape([-20,-82,-48,-68,-65,-55,-48,-59,-71,-19,-44,-42,-50,-23,-26,-47],blood)
	_shape([-18,-66,-32,-30,-46,-5,-31,-14,-15,-4,0,-10,18,-2,26,-10,42,-5,26,-44,21,-68],steel,4)
	_shape([-19,-60,-24,-30,-36,-12,-21,-19,-18,-10,-6,-41,-4,-56],blood)
	_shape([9,-41,23,-13,31,-11,23,-41],Color("591529"))
	for i in 4:
		var y := -65+i*8
		_shape([-19,y,-4,y+6,19,y,15,y+6,-3,y+12,-15,y+7],brass,2)
	_shape([-10,-43,0,-47,13,-44,8,-28,2,-9,-5,-26],blood,2)
	_shape([-5,-42,1,-46,7,-40,2,-29],RED)
	for side in [-1,1]:
		var p := Vector2(side*23,-67)
		_shape([-19,5,-18,-16,-8,-9,1,-19,9,-11,15,-17,20,8,6,3,1,10,-10,6,-16,12],steel,3,p)
		_stroke([p+Vector2(-16,5),p+Vector2(-8,1),p+Vector2(3,6),p+Vector2(15,0)],brass,2)
	_limb(Vector2(-27,-60),Vector2(-32,-37),8,steel)
	for i in 4:
		_stroke([Vector2(-33+i*3,-38),Vector2(-39+i*4,-30),Vector2(-39+i*3,-24)],BONE,2.3,1)
	# Blade sweeps from upright through a diagonal arc on impact.
	var grip := Vector2(39-reach*4,-44+reach*10-step*5)
	_limb(Vector2(25,-55),grip,10,steel)
	var axis := Vector2.UP.rotated(0.34+reach*1.57+step*0.31)
	var cross := axis.orthogonal()
	_stroke([grip-axis*17,grip+axis*13],brass,5,2)
	var guard := grip+axis*11
	var tip := guard+axis*(63-16*reach)
	_stroke([guard+cross*17+axis*6,guard,guard-cross*17+axis*6],brass,4,2)
	var blade := PackedVector2Array([guard,guard+cross*11+axis*7,guard+cross*7+axis*19,
		tip,guard-cross*7+axis*19,guard-cross*11+axis*7])
	c.draw_colored_polygon(blade,BONE)
	blade.append(guard)
	c.draw_polyline(blade,INK,2.8,true)
	c.draw_colored_polygon([guard,guard+cross*8+axis*7,guard+cross*6+axis*19,tip],Color("99817c"))
	_stroke([guard,tip-axis*14],blood,3)
	for i in 3:
		var tooth := guard+axis*(11+i*8)
		c.draw_colored_polygon([tooth-cross*5,tooth-cross*(14-i*2)+axis*6,tooth-cross*5+axis*10],BONE)
	_oval(guard,Vector2(4,4),RED,1.6)
	for i in 3:
		_stroke([grip+axis*(i*4-4)-cross*4,grip+axis*(i*4-4)+cross*4],BONE,2.6,1)
	_shape([-18,-85,-13,-94,0,-99,16,-95,23,-85,21,-74,16,-71,13,-57,-3,-59,-6,-70,-15,-73],Color("dbcaaf"),3)
	_shape([-15,-83,-6,-91,8,-94,19,-87,-3,-88,-9,-76],Color("fff2cf"))
	_shape([-13,-85,6,-80,22,-86,18,-74,10,-72,6,-76,-2,-72,-11,-75],INK)
	_shape([5,-71,9,-66,2,-66],INK)
	for i in 5:
		_stroke([Vector2(-3+i*4,-65),Vector2(-3+i*4,-58)],INK,1.7)
	for x in [-3,15]:
		_glow(Vector2(x,-78),17,Color("ff0307e0"))
		_shape([-6,-1,-11,-8,-1,-4,3,-7,3,0,0,3],RED,0,Vector2(x,-78))
		_stroke([Vector2(x-3,-79),Vector2(x+1,-77)],Color("fff5ab"),2)
	# Broken crown floats clear of the skull.
	for i in range(-2,3):
		var p := Vector2(3+i*10,-108-absf(i)*1.7+drift*0.25)
		var h := 14 if i == 0 else (8 if absi(i) == 1 else 11)
		_shape([-4,-3,i*3,-h,4,-3,3,4,-3,3],brass,1.7,p)
		_shape([-3,-3,i*3,-h+2,0,1],BONE,0,p)
		_oval(p,Vector2(1.8,2.6),RED)


static func _bar_width(u: Dictionary) -> float:
	return 82.0 if u.is_boss else (24.0 if u.is_summoned_minion else 36.0)


func _bar(p: Vector2, u: Dictionary) -> void:
	var width := _bar_width(u)
	var x := roundf(p.x-width/2)
	var y := roundf(p.y)
	var cap: float = width*u.current_max_hp/u.initial_max_hp
	var hp: float = width*u.hp/u.initial_max_hp
	var start := Vector2(x,y+2.5)
	var tint := Color("ff705c") if u.enemy else Color("49f2be")
	capsule(c,start,width,8,Color("091525"))
	capsule(c,start,width,5,Color("552739") if u.enemy else Color("12504e"))
	capsule(c,start,hp,5,tint)
	Ink.line(c, start+Vector2(0,-1),start+Vector2(hp,-1),tint.lightened(0.43),1,true)
	if cap < width:
		capsule(c,start+Vector2(cap,0),width-cap,5,Color("59376e"))
		var edge := cap
		while edge < width:
			Ink.line(c, Vector2(x+edge,y+5),Vector2(x+minf(edge+3,width),y),Color("b088cc"),1.2,true)
			edge += 5


static func capsule(cvs: Node2D, p: Vector2, width: float, h: float, color: Color) -> void:
	Ink.line(cvs, p,p+Vector2(width,0),color,h,true)
	Ink.circle(cvs, p,h/2,color,true,-1,true)
	Ink.circle(cvs, p+Vector2(width,0),h/2,color,true,-1,true)
