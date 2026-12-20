extends Control
## A short visual recollection. It belongs to the boy's thoughts, not to
## his inventory. He was told never to carry notes out of the garrison.
const INK := Color("161c1bf2")
const PAPER := Color("eee3cb")
const MUTED := Color("b8c5bf")
const ACCENT := Color("e4b376")
const SECONDS := 6.4
var _linked := false
var _left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -522
	offset_right = -50
	offset_top = 54
	offset_bottom = 318
	reset()


func reset() -> void:
	hide()
	set_process(false)
	_left = 0.0


func remember(linked: bool) -> void:
	_linked = linked
	_left = SECONDS
	modulate.a = 1.0
	queue_redraw()
	show()
	set_process(true)


func _process(dt: float) -> void:
	_left -= dt
	if _left <= 0.0:
		reset()
	elif not GameState.flag("reduce_motion"):
		modulate.a = minf(1.0, _left / 0.5)


func _words(x: float, y: float, words: String, px: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x,y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _stroke(coords: Array, color: Color, width := 2.0) -> void:
	draw_polyline(PackedVector2Array(coords),color,width,true)


func _draw() -> void:
	var bottom := 260 if _linked else 164
	draw_rect(Rect2(0,0,472,bottom),INK)
	draw_rect(Rect2(0,0,4,bottom),ACCENT)
	_words(30,44,"Приказ № 27",31,PAPER)
	_words(316,42,"Я ЗАПОМНИЛ",18,MUTED)
	draw_line(Vector2(30,65),Vector2(443,65),Color("59625e"),1.5)
	if not _linked:
		_words(30,104,"На бланке и на квитанции",24,PAPER)
		_words(30,137,"один и тот же номер.",24,PAPER)
		return
	_words(30,102,"«Седьмая машина…»",24,MUTED)
	_words(30,133,"«…у северных ворот».",24,MUTED)
	# Slatted case, road and a toothed saw blade, as on the waybill.
	draw_rect(Rect2(34,158,56,39),ACCENT,false,2.5)
	for y in [165,190]:
		draw_line(Vector2(35,y),Vector2(89,y),ACCENT,2)
	_words(50,185,"27",18,PAPER)
	_stroke([Vector2(103,180),Vector2(218,180),Vector2(243,164),Vector2(383,164)],ACCENT,3.0)
	_stroke([Vector2(373,156),Vector2(384,164),Vector2(373,172)],ACCENT,3.0)
	var hub := Vector2(423,176)
	var teeth := PackedVector2Array()
	for i in 12:
		var angle := TAU*i/12.0
		teeth.append(hub+Vector2.from_angle(angle)*17)
		teeth.append(hub+Vector2.from_angle(angle+0.12)*23)
	teeth.append(teeth[0])
	draw_polyline(teeth,ACCENT,2.2,true)
	draw_circle(hub,4,ACCENT)
	_words(30,234,"Ящик № 27",24,PAPER)
	_words(307,234,"Лесопилка",24,PAPER)
