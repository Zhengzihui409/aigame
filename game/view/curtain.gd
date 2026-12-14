extends Node2D
## Presentation clock only. No simulation state, tweens or delayed callbacks.
signal hud_opacity(alpha: float)
const Mark = preload("res://view/emblems.gd")
const Chronicle = preload("res://view/chronicle.gd")
const FACE := preload("res://art/type/watch-serif.otf")
const EMBLEM := preload("res://art/beacon.svg")
const VERSE := ["火起孤城，群山无声","引线穿魂，长夜有灵","雾中开门，借敌为刃","紫雾深处，异骨重生","孤火将熄，无冕骨王亲临"]
const STARTUP := 0.7
const PAGE := 0.2
const NIGHT := 1.2
const INK := Color("#050b17")
const GOLD := Color("#ffdb96")
enum Mode { CLEAR, LOGO, FADE, TITLE }

var mode := Mode.CLEAR
var remaining := 0.0
var number := 1
var span := Vector2(1280,720)

func _show(next: Mode, duration: float) -> void:
	if mode == Mode.TITLE or next == Mode.TITLE:
		hud_opacity.emit(0.0 if next==Mode.TITLE else 1.0)
	mode = next
	remaining = duration
	visible = mode != Mode.CLEAR
	queue_redraw()

func startup() -> void:
	_show(Mode.LOGO,STARTUP)

func page() -> void:
	_show(Mode.FADE,PAGE)

func enter_night(index: int) -> void:
	number = index
	_show(Mode.TITLE,NIGHT)

func skip() -> void:
	_show(Mode.CLEAR,0.0)

func advance(delta: float) -> void:
	if mode == Mode.CLEAR:
		return
	remaining -= delta
	if remaining <= 0.000001:
		skip()
	else:
		if mode == Mode.TITLE and remaining < .23:
			hud_opacity.emit(1.0-smoothstep(0,.23,remaining))
		queue_redraw()

# Last child receives presses before HUD. Its release has no matching HUD
# owner. The next press, even in this same frame, goes straight through.
func _input(event: InputEvent) -> void:
	if mode not in [Mode.LOGO,Mode.TITLE] or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (event is InputEventScreenTouch and event.pressed and not event.canceled
			or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
			or event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_ESCAPE]):
		skip()
		get_viewport().set_input_as_handled()

func _text(value: String, y: float, size: int, color: Color) -> void:
	var baseline := y + (FACE.get_ascent(size)-FACE.get_descent(size))*.5
	draw_string(FACE,Vector2(-600,round(baseline)),value,HORIZONTAL_ALIGNMENT_CENTER,1200,size,color)

func _draw() -> void:
	var bounds := Rect2(Vector2(0,360)-span*.5,span)
	if mode == Mode.FADE:
		draw_rect(bounds,Color(INK,.94*smoothstep(0,PAGE,remaining)))
	elif mode == Mode.LOGO:
		var alpha := smoothstep(0,.30,remaining)
		draw_rect(bounds,Color(INK,alpha))
		Mark.image(self,EMBLEM,Vector2(0,360),150,Color(Color.WHITE,alpha*smoothstep(0,.24,STARTUP-remaining)))
	elif mode == Mode.TITLE:
		var fade := smoothstep(0,.23,remaining)
		var alpha := fade * smoothstep(0,.16,NIGHT-remaining)
		var accent := Color("#ff987b") if number==5 else GOLD
		draw_rect(bounds,Color(INK,.91*fade))
		var center := Vector2(0,215)
		Mark.image(self,Mark.HALO,center,390,Color(accent,.22*alpha))
		for side in [-1,1]:
			draw_arc(center,53,side*.17,side*2.97,48,Color(accent,.65*alpha),1.5,true)
			draw_line(center+Vector2(side*74,0),center+Vector2(side*260,0),Color(accent,.45*alpha),1.0,true)
		Mark.image(self,Mark.FIRE,center,82,Color(Color.WHITE,alpha))
		_text("第 %d 夜  ·  %s"%[number,Chronicle.NIGHTS[number-1]],347,68,Color("#ffefd2",alpha))
		_text(VERSE[number-1],438,28,Color(accent,alpha))
		for i in 5:
			var p := Vector2((i-2)*32,532)
			draw_circle(p,5 if i+1==number else 3,Color(accent,alpha if i<number else alpha*.28),true,-1,true)
