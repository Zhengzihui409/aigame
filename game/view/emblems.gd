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
const FROST := preload("res://art/units/frost.svg")
const BELL := preload("res://art/units/bell.svg")
const MINT := preload("res://art/units/mint.svg")
const FURNACE := preload("res://art/units/furnace.svg")
const HEALER := preload("res://art/units/healer.svg")
const RAVEN := preload("res://art/units/raven.svg")
const WING := preload("res://art/units/wing.svg")
const BIND := preload("res://art/bind.svg")
const CHAIN := preload("res://art/chain.svg")
const HEAL := preload("res://art/heal.svg")
const KING := preload("res://art/units/monarch.svg")
const INK := Color("#081729")

static func color(kind: String) -> Color:
	match kind:
		Cards.TOWER: return Color("#ffda89")
		Cards.GUARD: return Color("#8cdfcd")
		Cards.SPIDER: return Color("#9ee8fa")
		Cards.PULSE: return Color("#ffa071")
		"wolf": return Color("#ffa9af")
		"armor": return Color("#d1c9ff")
		Cards.FROST: return Color("#97e8fe")
		Cards.MINT,Cards.CHAIN: return Color("#ffdf8f")
		Cards.BELL,Cards.BIND: return Color("#ddbaf9")
		Cards.HEALER,Cards.HEAL: return Color("#90f0bc")
		Cards.RAVEN: return Color("#c3cbff")
		Cards.FURNACE: return Color("#ff986b")
		_: return Color("#d7c4ff")

static func icon(kind: String) -> Texture2D:
	match kind:
		Cards.TOWER: return TOWER
		Cards.GUARD: return SHIELD
		Cards.SPIDER: return SILK
		"wolf": return WOLF
		"armor": return ARMOR
		Cards.FROST: return FROST
		Cards.BELL: return BELL
		Cards.MINT: return MINT
		Cards.FURNACE: return FURNACE
		Cards.HEALER: return HEALER
		Cards.RAVEN: return RAVEN
		Cards.BIND: return BIND
		Cards.HEAL: return HEAL
		Cards.CHAIN: return CHAIN
		_: return FIRE

static func image(canvas: Node2D, tex: Texture2D, center: Vector2, side: float, tint := Color.WHITE) -> void:
	var dims := tex.get_size() * (side / maxf(tex.get_width(), tex.get_height()))
	canvas.draw_texture_rect(tex, Rect2(center - dims * .5,dims), false,tint)

## Split thread, pale lacing and a diamond knot stay legible without hue.
static func seam(canvas: Node2D, center: Vector2, radius: float, mutated: bool) -> void:
	var ice := Color("#a7ecff")
	var size := Vector2(2.9,.86)*radius
	canvas.draw_texture_rect(HALO,Rect2(center-size*.5,size),false,Color("#47caff99"))
	for row in (2 if mutated else 1):
		var tint := ice if row==0 else Color("#cebaff")
		var origin := center+Vector2.UP*row*7
		var scale := Vector2(radius,radius*.21)
		for i in 16:
			var a := origin+Vector2.from_angle(i*TAU/16)*scale
			var b := origin+Vector2.from_angle((i+.74)*TAU/16)*scale
			canvas.draw_line(a,b,INK,4,true)
			canvas.draw_line(a,b,tint,2,true)
		var knot := origin+Vector2.DOWN*scale.y
		for x in [-12,0,12]:
			var p := knot+Vector2(x,-absf(x)*.06)
			canvas.draw_line(p-Vector2(2,3),p+Vector2(2,3),tint,2,true)
		canvas.draw_colored_polygon(PackedVector2Array([knot+Vector2.UP*5,knot+Vector2.RIGHT*4,
			knot+Vector2.DOWN*5,knot+Vector2.LEFT*4]),Color.WHITE)

static func portrait(canvas: Node2D, kind: String, ability: String, p: Vector2, size: float, second: String="") -> void:
	if kind.is_empty():
		return
	var mobile := kind == Cards.SPIDER and ability == Cards.TOWER
	var pos := p + Vector2.DOWN * size * .20 if mobile else p
	if kind == Cards.WOLF:
		for i in 4:
			var foot := pos+Vector2(-.21+.36*(i/2)+.055*(i%2),.23+.045*(i%2))*size
			image(canvas,preload("res://art/units/paw.svg"),foot,size*.31)
	elif kind == Cards.RAVEN:
		image(canvas,WING,pos+Vector2(-.09,-.19)*size,size*.55)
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
	if not second.is_empty():
		var mutation := p+Vector2(-.24,.20)*size
		image(canvas,HALO,mutation,size*.58,INK)
		image(canvas,icon(second),mutation,size*.46)
