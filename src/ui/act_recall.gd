extends Control
## A pause screen, not an item. Every opening takes a snapshot from this
## level. No reference to a player, enemy or captured scene is kept here.

signal closed

const PAPER := Color("eeede6")
const MUTED := Color("b6b6af")
const QUIET := Color("989a96")
const INK := Color("151616")
const RULE := Color("484b49")
const TARGETS := ["Trucks", "Drums", "GunNest"]
var _back: Button
var _content: Control
var _known: Array[String] = []
var _in_office := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -768.0
	offset_top = -438.0
	offset_right = 768.0
	offset_bottom = 438.0
	_content = Control.new()
	add_child(_content)
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = MOUSE_FILTER_IGNORE
	_back = MenuStyle.button("Назад к паузе", 30)
	_back.position = Vector2(70, 782)
	add_child(_back)
	_back.pressed.connect(closed.emit)
	hide()


static func entry(level: LevelBase) -> String:
	if level == null or level._ending or GameState.act_index(level.scene_file_path) != 2:
		return ""
	var it := level.get_node_or_null("Interrogation") as Interrogation
	if it == null:
		return ""
	if it.running:
		return "Вспомнить разговор"
	match level.call("guide_stage"):
		"INTERROGATION":
			return ""  # the boy is being led away
		"RELEASED":
			return "Что я запомнил"
		_:
			return "Вспомнить задание"


func begin(level: LevelBase) -> void:
	clear()
	var it := level.get_node("Interrogation") as Interrogation
	_in_office = it.running
	if _in_office:
		_conversation(it.recall())
		if not it.order_note.is_empty():
			var note := "Приказ № 27    /    Семёрка идёт на лесопилку" if it.order_note == "Route" else "Приказ № 27"
			_text(note, 422, 69, 641, 23, MUTED)
	else:
		_known.assign(level.get("scouted"))
		_briefing(level.get("briefing"), level.call("guide_stage") == "RELEASED")
	show()
	_back.grab_focus()
	queue_redraw()


func clear() -> void:
	hide()
	_known.clear()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()


func _text(words: String, x: float, y: float, width: float, px: int, color: Color = PAPER) -> Label:
	var line := MenuStyle.label(words, px, color)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.position = Vector2(x, y)
	line.size = Vector2(width, 0)
	line.add_theme_constant_override("line_spacing", 3)
	_content.add_child(line)
	return line


func _heading(title: String, context: String) -> void:
	_text(title, 72, 43, 990, 49)
	var tag := _text(context, 1084, 70, 380, 22, MUTED)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _remembered_rows() -> Array:
	var rows := TARGETS.duplicate()
	for id in ["Radio", "Seven", "Dispatch", "Waybill", "Route"]:
		if _known.has(id):
			if id == "Route" and _known.has("Intercept"):
				rows.append("Intercept")
			else:
				rows.append("MillRadio" if id == "Route" and _known.has("MillRadio") else id)
	return rows


func _row_step(count: int) -> int:
	match count:
		3: return 164
		4: return 129
		5: return 100
		6: return 84
		_: return 74


func _briefing(data: Dictionary, released: bool) -> void:
	_heading("Слова командира", "АКТ III    /    ЗА ВОРОТАМИ" if released else "АКТ III    /    ЗАДАНИЕ")
	_text("В ЗЕМЛЯНКЕ", 72, 167, 750, 22, MUTED)
	var lines: Array = data.get("briefing", [])
	for i in lines.size():
		_text(str(lines[i]), 72, 218 + 128 * i, 766, 29)
	_text("ЧТО Я ЗАПОМНИЛ", 980, 167, 476, 22, MUTED)
	var names: Dictionary = data.get("scout_names", {})
	var observations: Dictionary = data.get("observations", {})
	var rows := _remembered_rows()
	var step := _row_step(rows.size())
	var compact := rows.size() >= 6
	for i in rows.size():
		var seen := _known.has(rows[i])
		var label := str(names.get(rows[i], ""))
		var top := (217 if rows.size() == 7 else (238 if compact else 248)) + step * i
		_text(label.left(1).to_upper() + label.substr(1), 1110, top, 362, 26 if compact else 27,
				PAPER if seen else MUTED)
		var status := "Не разглядел" if released else "Пока не разглядел"
		if seen:
			status = str(observations.get(rows[i], "Запомнил"))
		_text(status, 1110, top + (39 if compact else 46), 360, 23 if compact else 24,
				MUTED if seen else QUIET)


func _conversation(rows: Array[Dictionary]) -> void:
	_heading("В кабинете", "АКТ III    /    РАЗГОВОР")
	_text("ПЕРЕВОДЧИК", 132, 162, 654, 22, MUTED)
	_text("МОЙ ОТВЕТ", 882, 162, 580, 22, MUTED)
	if rows.is_empty():
		_text("Он велел мне сесть.", 132, 244, 704, 30)
	var compact := rows.size() > 6
	for i in rows.size():
		var top := 212 + mini(66, 534 / rows.size()) * i if compact else 222 + 87 * i
		var words := str(rows[i].reply)
		_text("%02d" % (i + 1), 72, top + 3, 54, 22, QUIET)
		_text(str(rows[i].question), 132, top, 671, 23 if compact else 27, MUTED)
		_text("Ещё не ответил." if words.is_empty() else words,
				882, top, 582, 24 if compact else 28, QUIET if words.is_empty() else PAPER)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_line(Vector2(72, 139), Vector2(1464, 139), RULE, 2.0)
	draw_line(Vector2(72, 756), Vector2(1464, 756), RULE, 2.0)
	if _in_office:
		draw_line(Vector2(835, 167), Vector2(835, 716), RULE, 1.0)
		return
	var rows := _remembered_rows()
	draw_line(Vector2(910, 167), Vector2(910, 730 if rows.size() == 7 else 706), RULE, 1.0)
	var step := _row_step(rows.size())
	for i in rows.size():
		var y := 250 if rows.size() == 7 else (274 if rows.size() == 6 else 286)
		var pos := Vector2(980, y + step * i)
		draw_set_transform(pos)
		_silhouette(rows[i], PAPER if _known.has(rows[i]) else Color("737674"))
		draw_set_transform(Vector2.ZERO)


func _silhouette(id: String, paint: Color) -> void:
	match id:
		"Trucks":
			draw_rect(Rect2(3, -18, 58, 31), paint)
			draw_rect(Rect2(65, -12, 21, 25), paint)
			draw_rect(Rect2(69, -8, 13, 9), INK)
			draw_rect(Rect2(5, 6, 94, 10), paint)
			for x in [20, 42, 80]:
				draw_circle(Vector2(x, 16), 10, INK)
				draw_circle(Vector2(x, 16), 8, paint)
				draw_circle(Vector2(x, 16), 3, INK)
		"Drums":
			for x in [10, 52]:
				var y := -28 if x == 10 else -18
				draw_rect(Rect2(x, y, 35, 51), paint)
				for dy in [5, 18, 33, 45]:
					draw_line(Vector2(x, y + dy), Vector2(x + 35, y + dy), INK, 3.0)
		"GunNest":
			for i in 3:
				draw_rect(Rect2(7 + 31 * i, 12, 28, 12), paint)
			draw_rect(Rect2(13, -2, 34, 11), paint)
			draw_rect(Rect2(62, -2, 28, 11), paint)
			draw_rect(Rect2(30, -19, 39, 13), paint)
			draw_rect(Rect2(66, -17, 35, 5), paint)
			draw_line(Vector2(48, -11), Vector2(55, 10), paint, 5.0)
		"Radio":
			draw_rect(Rect2(7, -21, 86, 47), paint)
			draw_rect(Rect2(27, -32, 45, 11), paint, false, 5.0)
			draw_rect(Rect2(16, -12, 47, 13), INK)
			draw_line(Vector2(46, -11), Vector2(46, 0), paint, 3.0)
			draw_circle(Vector2(77, 3), 9, INK)
			for x in [20, 36, 52]:
				draw_circle(Vector2(x, 13), 4, INK)
		"Seven":
			draw_rect(Rect2(18, -30, 64, 40), paint)
			draw_rect(Rect2(9, -9, 82, 30), paint)
			for x in [22, 53]:
				draw_rect(Rect2(x, -25, 25, 13), INK)
			for x in [22, 78]:
				draw_circle(Vector2(x, 5), 6, INK)
				draw_rect(Rect2(x - 7, 21, 14, 9), paint)
			draw_rect(Rect2(34, -9, 32, 27), INK)
			draw_polyline(PackedVector2Array([Vector2(42, -4), Vector2(57, -4),
					Vector2(47, 13)]), paint, 4.0, true)
		"Intercept":
			draw_line(Vector2(46, 24), Vector2(46, -9), paint, 4)
			draw_line(Vector2(27, 24), Vector2(65, 24), paint, 4)
			draw_circle(Vector2(46, -9), 5, paint)
			for side: float in [0, PI]:
				for radius: float in [14, 24, 34]:
					draw_arc(Vector2(46,-9), radius, side-0.69, side+0.69, 20, paint, 3, true)
		"Waybill", "Route", "MillRadio":
			draw_rect(Rect2(24, -31, 51, 60), paint)
			draw_rect(Rect2(32, -23, 35, 3), INK)
			draw_rect(Rect2(32, -16, 23, 3), INK)
			draw_string(ThemeDB.fallback_font, Vector2(35, 11), "27", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
			if id in ["Route", "MillRadio"]:
				draw_polyline(PackedVector2Array([Vector2(12, 24), Vector2(43, 24),
						Vector2(58, 15), Vector2(89, 15)]), INK, 7.0)
				draw_polyline(PackedVector2Array([Vector2(12, 24), Vector2(43, 24),
						Vector2(58, 15), Vector2(89, 15)]), paint, 3.0)
				draw_circle(Vector2(90, 15), 6, paint)
		"Dispatch":
			draw_rect(Rect2(32, -31, 36, 16), paint, false, 5.0)
			draw_rect(Rect2(8, -20, 84, 49), paint)
			draw_polyline(PackedVector2Array([Vector2(7, -9), Vector2(50, 5),
					Vector2(93, -9)]), INK, 4.0, true)
			for x in [23, 77]:
				draw_line(Vector2(x, -20), Vector2(x, 29), INK, 4.0)
			draw_circle(Vector2(50, 6), 13, INK)
			draw_circle(Vector2(50, 6), 8, paint)
