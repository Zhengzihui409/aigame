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
static var _friendly: ShaderMaterial

func _init() -> void:
	texture = ATLAS
	hframes = 8
	vframes = 12
	offset = Vector2(0,-51)

func decorate(role: String, friendly: bool, ability: String, slowed: bool) -> void:
	if role == "spider" and friendly and not _is_ally_spider:
		_is_ally_spider = true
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
		_web.position.y = -33
		_web.scale = Vector2.ONE * .37
		_web.modulate.a = .84
		add_child(_web)
	if _web:
		_web.visible = slowed

func pose(kind: String, clock: float, moving: bool, swing: float, hurt: float) -> void:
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
