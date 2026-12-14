extends RefCounted
## Shared silhouettes for the workshop, the card atlas and combat attachments.
const Cards = preload("res://data/cards.gd")
const TOWER := preload("res://art/units/watchtower.svg")
const SILK := preload("res://art/units/silk.svg")
const WEB := preload("res://art/web.svg")
const SHIELD := preload("res://art/units/aegis.svg")
const FIRE := preload("res://art/ember.svg")
const HALO := preload("res://art/halo.svg")
const WOLF := preload("res://art/units/hound.svg")
const ARMOR := preload("res://art/units/iron.svg")
const INK := Color("#081729")

static func color(kind: String) -> Color:
	match kind:
		Cards.TOWER: return Color("#ffda89")
		Cards.GUARD: return Color("#8cdfcd")
		Cards.SPIDER: return Color("#9ee8fa")
		Cards.PULSE: return Color("#ffa071")
		"wolf": return Color("#ffa9af")
		"armor": return Color("#d1c9ff")
		_: return Color("#d7c4ff")

static func icon(kind: String) -> Texture2D:
	match kind:
		Cards.TOWER: return TOWER
		Cards.GUARD: return SHIELD
		Cards.SPIDER: return SILK
		"wolf": return WOLF
		"armor": return ARMOR
		_: return FIRE

static func image(canvas: Node2D, tex: Texture2D, center: Vector2, side: float, tint := Color.WHITE) -> void:
	var dims := tex.get_size() * (side / maxf(tex.get_width(), tex.get_height()))
	canvas.draw_texture_rect(tex, Rect2(center - dims * .5,dims), false,tint)

static func portrait(canvas: Node2D, kind: String, ability: String, p: Vector2, size: float) -> void:
	if kind.is_empty():
		return
	var mobile := kind == Cards.SPIDER and ability == Cards.TOWER
	var pos := p + Vector2.DOWN * size * .20 if mobile else p
	if kind == Cards.WOLF:
		for i in 4:
			var foot := pos+Vector2(-.21+.36*(i/2)+.055*(i%2),.23+.045*(i%2))*size
			image(canvas,preload("res://art/units/paw.svg"),foot,size*.31)
	image(canvas,icon(kind),pos,size * (.80 if mobile else 1.0))
	if ability.is_empty():
		return
	if mobile:
		image(canvas,TOWER,p + Vector2.UP * size * .19,size * .61)
	elif ability == Cards.SPIDER:
		image(canvas,WEB,p + Vector2(0,.12) * size,size * .78)
	else:
		var badge := p + Vector2(.20,.18)*size
		image(canvas,HALO,badge,size*.69,INK)
		image(canvas,icon(ability),badge,size*.48)
