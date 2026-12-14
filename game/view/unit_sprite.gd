extends Sprite2D
## Play packed poses from the original vector rig. Every unit shares the same atlas.
const ATLAS := preload("res://art/units/poses.png")
const OFFSET := {"guard":0, "bone":32, "spider":64}
const WALK_RATE := {"guard":10.5, "bone":12.0, "spider":13.0}
const Mark = preload("res://view/emblems.gd")
const Cards = preload("res://data/cards.gd")
var _extra: Sprite2D
var _web: Sprite2D
var _is_ally_spider := false
var _attached := ""
var _double_seam := false
static var _friendly: ShaderMaterial
const PAW := preload("res://art/units/paw.svg")
var _hound: Sprite2D
var _feet: Array[Sprite2D] = []
var _second: Sprite2D
var _wings: Array[Sprite2D] = []
var _raven: Sprite2D
var _king: Sprite2D
var _crown_glow: Sprite2D
var _hands: Array[Sprite2D] = []
var base_scale := Vector2.ONE
var _casting := false
var _rage := false
var _charm: Sprite2D
const GLOVE := preload("res://art/units/gauntlet.svg")

func _init() -> void:
	texture = ATLAS
	hframes = 8
	vframes = 12
	offset = Vector2(0,-51)

func _draw() -> void:
	if not _attached.is_empty():
		# Local coordinates follow the ground pivot, facing and impact scale.
		if _is_ally_spider:
			Mark.seam(self,Vector2(0,-6),42,_double_seam)
		else:
			Mark.seam(self,Vector2(0,-17),36,_double_seam)

func _part(tex: Texture2D, side: float, behind:=false) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = tex
	part.show_behind_parent = behind
	part.scale = Vector2.ONE * (side / maxf(tex.get_size().x,tex.get_size().y))
	add_child(part)
	return part

func decorate(role: String, friendly: bool, ability: String, slowed: bool, secondary: String="", code: String="", casting:=false, rage:=false) -> void:
	if code == "K":
		_casting = casting
		_rage = rage
		if not _king:
			texture = null
			_crown_glow = _part(Mark.HALO, 225)
			_crown_glow.position.y = -103
			_king = _part(Mark.KING,175)
			for i in 2:
				_hands.append(_part(GLOVE,50))
	if code == "r" and _wings.is_empty():
		texture = null
		# The source has a double-resolution canvas. Use the same world-space
		# dimensions as the other fighters, independently of the import size.
		_raven = _part(Mark.RAVEN,112)
		for i in 2:
			var wing := _part(Mark.WING,74,i==0)
			wing.offset = Vector2(-74,-68)
			_wings.append(wing)
		move_child(_wings[0],0)
	if code in ["m","h"] and not _charm:
		_charm = _part(Mark.HEALER if code=="m" else Mark.ARMOR,45)
		_charm.position = Vector2(14,-39)
	if not secondary.is_empty() and not _second:
		_second = _part(Mark.icon(secondary),32)
		_second.position = Vector2(16,-63)
	if role == "wolf" and not _hound:
		texture = null
		_hound = Sprite2D.new()
		_hound.texture = Mark.WOLF
		_hound.scale = Vector2.ONE * .5
		add_child(_hound)
		for i in 4:
			var paw := Sprite2D.new()
			paw.texture = PAW
			paw.scale = Vector2.ONE * .5
			paw.offset = Vector2(0,28)
			paw.show_behind_parent = true
			_feet.append(paw)
			add_child(paw)
	if role in ["spider","wolf"] and friendly and not material:
		_is_ally_spider = role == "spider"
		if _friendly == null:
			_friendly = ShaderMaterial.new()
			var shader := Shader.new()
			shader.code = """
shader_type canvas_item;
void fragment() {
	vec3 shell = COLOR.rgb;
	float mask = smoothstep(0.03, 0.26, shell.r - shell.g);
	vec3 teal = vec3(shell.g * 0.65, shell.r, shell.r * 0.91);
	COLOR.rgb = mix(shell, teal, mask);
}
"""
			_friendly.shader = shader
		material = _friendly
		if _hound:
			_hound.use_parent_material = true
			for paw in _feet:
				paw.use_parent_material = true
	if _double_seam != (not secondary.is_empty()) or ability != _attached:
		_double_seam = not secondary.is_empty()
		queue_redraw()
	if ability != _attached:
		_attached = ability
		if not _extra:
			_extra = Sprite2D.new()
			add_child(_extra)
		_extra.visible = not ability.is_empty()
		_extra.texture = Mark.WEB if ability == Cards.SPIDER else Mark.icon(ability)
		var dim := 71.0 if ability == Cards.TOWER else 39.0
		_extra.scale = Vector2.ONE * dim / _extra.texture.get_height()
	if slowed and not _web:
		_web = Sprite2D.new()
		_web.texture = Mark.WEB
		_web.position.y = -23
		_web.scale = Vector2.ONE * .27
		_web.modulate.a = .75
		add_child(_web)
	if _web:
		_web.visible = slowed

func pose(kind: String, clock: float, moving: bool, swing: float, hurt: float) -> void:
	# Ground pivot keeps feet planted. A single damped overshoot, never cumulative.
	var squash := hurt*cos((1.0-hurt)*TAU)
	scale = base_scale*Vector2(1.0+.13*squash,1.0-.14*squash)
	modulate = Color(1.0+.7*hurt,1.0+.65*hurt,1.0+.55*hurt)
	if _king:
		var float_y := sin(clock*2.2)*3.8
		var reach := swing*16 - hurt*5
		_king.position = Vector2(reach,-93+float_y)
		_king.modulate = Color(1.0+hurt,.75 if _rage else 1.0,.7 if _rage else 1.0)
		_crown_glow.self_modulate = Color(1,.10 if _rage else .34,.14,.86 if _casting else .43)
		for i in 2:
			var sign_x := -1 if i==0 else 1
			var arm := _hands[i]
			arm.position = Vector2(sign_x*49+reach*1.2, -89+sin(clock*3.5+i*3.14)*7-(46 if _casting else 0))
			arm.rotation = .45*sign_x + (-1.7*sign_x if _casting else -.21)
			arm.flip_h = i==1
		return
	if kind == Cards.RAVEN:
		var rise := sin(clock*4.0)*5.0
		var perch := Vector2(10*swing,-87+rise)
		_raven.position = perch
		_raven.rotation = .12*swing
		for i in 2:
			var wing := _wings[i]
			wing.position = perch + Vector2(-3,-4)
			wing.rotation = sin(clock*9.0+i*.4)*.78 + (0.35 if i==0 else -.18)
		if _extra: _extra.position = perch + Vector2(0,-29)
		if _second: _second.position = perch + Vector2(16,-2)
		_raven.self_modulate = Color(1+hurt,1+hurt,1+hurt)
		return
	if kind == "wolf" and _hound:
		var phase := clock * 13
		var lean := swing * 13 - hurt * 8
		var bob := sin(phase*2)*3 if moving else sin(clock*3)*1.3
		_hound.position = Vector2(lean,-48+bob)
		_hound.rotation = -.10 + .18*swing
		_hound.self_modulate = Color(1+hurt,1+hurt*.6,1+hurt*.5)
		for i in 4:
			var swing_phase: float = phase + [0.0,PI,PI*.78,PI*1.78][i]
			var front := i > 1
			var foot := _feet[i]
			foot.position = Vector2((-25 if not front else 24)+(i%2)*9+lean*.65,-34+bob*.42)
			foot.rotation = (.61*sin(swing_phase) if moving else .11)*(-1 if front else 1)
			foot.scale.y = .5 + (.04*cos(swing_phase) if moving else 0.0)
		if _extra:
			_extra.position = Vector2(lean-7,-80+bob)
		return
	var cell := posmod(floori(clock*3.2*8.0/TAU), 8)
	if moving:
		cell = 8 + posmod(floori(clock*float(WALK_RATE[kind])*16.0/TAU), 16)
	if swing > 0:
		cell = 24 + roundi((1.0-swing)*7.0)
	frame = int(OFFSET[kind]) + cell
	if _extra and _extra.visible:
		var tower := _attached == Cards.TOWER
		var h := -74.0 if _is_ally_spider else -91.0
		_extra.position = Vector2(-15 if tower else -20, (h if tower else -55.0) + sin(clock*5)*1.8)
	offset.x = -8.0*hurt*hurt
	self_modulate = Color(1.0 + hurt*1.7,1.0 + hurt*1.2,1.0 + hurt*1.4)
