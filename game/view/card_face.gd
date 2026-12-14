extends RefCounted
## Presentation only. Frame, illustration, grafts and costs share one texture.
## Slots are authored in design/s1/bake.py. No recipes or card IDs in the atlas.
const Cards = preload("res://data/cards.gd")
const Mark = preload("res://view/emblems.gd")
const SHEET := preload("res://art/cards/soul_cards.png")
const KINDS := [Cards.TOWER,Cards.GUARD,Cards.PULSE,Cards.SPIDER,Cards.ARMOR,Cards.WOLF,
	Cards.FROST,Cards.BELL,Cards.MINT,Cards.FURNACE,Cards.HEALER,Cards.RAVEN,Cards.BIND,Cards.HEAL,Cards.CHAIN]
const SIZE := Vector2(132,172)
const CELL := Vector2(210,270)
const COLUMNS := 8
const SCALE := 1.5
const SOUL := Color("#a7ecff")
const IVORY := Color("#fff1d2")
const SEALED := 15
const BADGE := 30
const WEB := 45
const BACK_TOWER := 46
const THREAD := 47
const DEPLOY := 48
const TACTIC := 49
const BLOCKED := 2
const DAMAGE := 52
const SELECT := 53
const ITEM := 54
const MATERIAL := 55

static func cost_cells(body: String, mana: int) -> Vector2i:
	var tower := -1 if Cards.is_spell(body) else DEPLOY
	if mana >= 0 and mana < Cards.cost(true) and tower >= 0:
		tower += BLOCKED
	var tactic := TACTIC + (BLOCKED if mana >= 0 and mana < Cards.cost(false) else 0)
	return Vector2i(tower,tactic)

static func title(body: String, ability: String, secondary: String) -> String:
	return str(Cards.PREFIX.get(secondary,"")) + Cards.title(body,ability)

static func origin(index: int) -> Vector2:
	return Vector2(index % COLUMNS,index / COLUMNS)*CELL + Vector2(6,6)

func _sprite(ui: Node2D, index: int, rect: Rect2, tint := Color.WHITE) -> void:
	ui.draw_texture_rect_region(SHEET,rect,Rect2(origin(index),SIZE*SCALE),tint)

func _token(ui: Node2D, index: int, center: Vector2, span: float) -> void:
	var area := Vector2.ONE * span
	# A centred square in each cell. The original artwork fits inside 132px.
	ui.draw_texture_rect_region(SHEET,Rect2(center-area*.5,area),
		Rect2(origin(index)+Vector2(0,30),Vector2.ONE*198.0))

func price_key(ui: Node2D, center: Vector2, deploy: bool) -> void:
	_token(ui,DEPLOY if deploy else TACTIC,center,40)

func _costs(ui: Node2D, rect: Rect2, body: String, mana: int) -> void:
	var cells := cost_cells(body,mana)
	var span := maxf(38,rect.size.x*40.0/132.0)
	var start := rect.position + Vector2(.49,.58)*span
	if cells.x>=0:
		_token(ui,cells.x,start,span)
		start.y+=span*.935
	_token(ui,cells.y,start,span)

static func title_rows(body: String, ability: String, secondary: String, width: float) -> PackedStringArray:
	var name := title(body,ability,secondary)
	if name.length()*18 <= width:
		return PackedStringArray([name])
	# Preserve whole words: 连弩蛛网 / 箭塔 or 连弩 / 移动蜘蛛.
	var base_name: String = Cards.NAMES[body]
	if body==Cards.SPIDER and ability==Cards.TOWER:
		base_name=Cards.title(body,ability)
	return PackedStringArray([name.trim_suffix(base_name),base_name])

func _label(ui, rect: Rect2, body: String, ability: String, secondary: String, color: Color) -> void:
	var center := rect.get_center()
	var width := rect.size.x-23.0
	var rows := title_rows(body,ability,secondary,width)
	if rows.size()>1:
		# Keep both grafts legible, even for long names on the summary page.
		ui.draw_rect(Rect2(rect.position.x+6,rect.end.y-48,rect.size.x-12,41),Color("#0c1426f9"))
		ui._words(rows[0],center.x,rect.end.y-38,18,color,ui.FACE)
		ui._words(rows[1],center.x,rect.end.y-18,18,color,ui.FACE)
	else:
		ui._fit(rows[0],center.x,rect.position.y+rect.size.y*.834,clampi(roundi(rect.size.x*.16),18,25),
			width,color,ui.FACE)

func draw_card(ui, rect: Rect2, body: String, ability := "", secondary := "", mana := -1,
		selected := false, damaged := false, material := false, show_title := true, show_cost := true) -> void:
	var slot := KINDS.find(body)
	if slot<0:
		return
	var full := rect.size.x>=100
	var fused := not ability.is_empty()
	var blocked := mana>=0 and mana<Cards.cost(false)
	var glow := SOUL if fused or material else IVORY
	var scale := rect.size.x/SIZE.x
	if selected or fused:
		Mark.image(ui,Mark.HALO,rect.get_center(),rect.size.y*1.53,Color(glow,.78 if selected else .32))
	if material:
		_sprite(ui,MATERIAL,rect)
		_token(ui,BADGE+slot,rect.get_center(),rect.size.x*.78)
		_sprite(ui,THREAD,rect)
	else:
		var tint := Color("#8e92a5") if blocked or damaged else Color.WHITE
		_sprite(ui,slot+(SEALED if fused else 0),rect,tint)
		if fused:
			if ability==Cards.SPIDER or secondary==Cards.SPIDER:
				_sprite(ui,WEB,rect,tint)
			if Cards.is_fighter(body) and (ability==Cards.TOWER or secondary==Cards.TOWER):
				_sprite(ui,BACK_TOWER,rect,tint)
			_sprite(ui,THREAD,rect,tint)
			var grafts := [body,ability,secondary]
			for i in (2 if secondary.is_empty() else 3):
				var token := KINDS.find(grafts[i])
				if token>=0:
					_token(ui,BADGE+token,rect.position+Vector2(111,24+i*32)*scale,34*scale)
		if full and show_cost:
			_costs(ui,rect,body,mana)
		if full and show_title:
			_label(ui,rect,body,ability,secondary,glow)
		else:
			# Thumbnails use external labels instead of unreadably tiny text.
			_token(ui,BADGE+slot,rect.position+Vector2(66,144)*scale,30*scale)
	if damaged:
		_sprite(ui,DAMAGE,rect)
	if selected:
		_sprite(ui,SELECT,rect.grow(2.5))

func draw_item(ui, rect: Rect2, texture: Texture2D, selected := false) -> void:
	_sprite(ui,ITEM,rect)
	Mark.image(ui,texture,rect.get_center(),rect.size.x*.8)
	if selected:
		_sprite(ui,SELECT,rect.grow(2))
