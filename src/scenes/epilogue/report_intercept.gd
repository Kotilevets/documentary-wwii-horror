extends Control
## A ruled sheet laid over the route sketch. Selection and replay remain
## local to the report, so the boy can try a different answer on each visit.
const OPTIONS := [["Орёл", "Дрозд", "Сокол"], ["B", "F", "D"], ["41", "14", "27"]]
const ANSWERS := ["Дрозд", "D", "41"]
const FIELDS := ["Позывной", "Буква квадрата", "Номер квадрата"]
const QUESTIONS := [
	"— Как он себя назвал у лесопилки?",
	"— Потом он назвал квадрат. Какая там буква?",
	"— А цифры? Скажи по порядку."
]
const RECALL := [
	"— Сначала сказал «Hier». А потом имя птицы…",
	"— Он произнёс женское имя. Одно слово.",
	"— Две цифры. Между ними он ещё сделал паузу."
]
const HINTS := [
	"— «Амзель»… Чёрная птица. Поёт у нас в саду. Дрозд!",
	"— «Дора». Мне нужна первая буква, как на их карте.",
	"— «Фир»… «Айнс». Четыре, потом один."
]
const INK := Color("3d3226")
const PEN := Color("273943")
const FAINT := Color("806649")
const RED := Color("8a3527")
const SHEET := Color("dfcba6")
const SPAN := Vector2(900, 634)
const FONT := 26
var _step := 0
var _focus := ""
var crossed := ""
var _arrival: Tween


func lay_down(still: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SPAN
	position = Vector2(616, 238)
	rotation = -0.038
	if not still:
		# Let the wooden truck reach the saw before placing the slip.
		modulate.a = 0.0
		_arrival = create_tween()
		_arrival.tween_interval(1.24)
		_arrival.tween_property(self, "modulate:a", 1.0, 0.36).set_trans(Tween.TRANS_SINE)


func settle() -> void:
	if _arrival and _arrival.is_valid():
		_arrival.kill()
	modulate.a = 1.0


func select(id: String) -> void:
	_focus = id
	queue_redraw()


func enter(step: int) -> void:
	_step = step
	_focus = ""
	crossed = ""
	queue_redraw()


static func option_box(index: int) -> Rect2:
	return Rect2(80 + 254*index, 434, 234, 108)


func _text(s: String, x: float, baseline: float, width: float, points: int,
		tint := INK, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x,baseline), s, align, width, points, tint)


func _paper() -> void:
	# Contact shadow, darker offcut, fold and the perforations of a field pad.
	for i in 7:
		var drop := Vector2(1.8*i,2.5*i)
		draw_rect(Rect2(drop, SPAN+drop), Color(0.08,0.05,0.02,0.12))
	draw_rect(Rect2(Vector2(5,5),SPAN), Color("998262"))
	draw_rect(Rect2(Vector2.ZERO,SPAN), SHEET)
	var random := RandomNumberGenerator.new()
	random.seed = 1941
	for i in 720:
		var p := Vector2(random.randf_range(2,892),random.randf_range(2,630))
		draw_line(p, p+Vector2(random.randf_range(0.5,5),0.3), Color(INK,0.1),1.0)
	for i in 3:
		var hole := Vector2(24, 115+200*i)
		draw_circle(hole+Vector2(1,2), 10, Color("fbebc8"), true, -1.0, true)
		draw_circle(hole, 9.5, Color("4f4031"), true, -1.0, true)
		draw_circle(hole+Vector2(1,2), 7, Color("76624b"), true, -1.0, true)
	draw_line(Vector2(547,0), Vector2(562,634), Color(INK,0.046), 12, true)
	draw_line(Vector2(545,0), Vector2(560,634), Color(INK,0.09), 1, true)
	draw_line(Vector2(543,0), Vector2(558,634), Color(1,1,1,0.25), 3, true)
	draw_rect(Rect2(50,29,816,572), INK, false, 2, true)
	draw_rect(Rect2(56,35,804,560), FAINT, false, 1.3, true)
	draw_line(Vector2(57,121), Vector2(860,121), INK, 2, true)
	draw_line(Vector2(57,178), Vector2(860,178), FAINT, 1.3, true)


func _mast() -> void:
	var top := Vector2(120,64)
	for side: float in [-1,1]:
		draw_line(top, top+Vector2(13*side,40), INK,3,true)
		var arc := 0.0 if side==1 else PI
		for r: float in [12,22,32]:
			draw_arc(top, r, arc-0.74, arc+0.74, 20, INK,2,true)
	draw_circle(top, 4, INK,true,-1,true)
	draw_line(Vector2(112,89),Vector2(128,89),INK,3)
	draw_line(Vector2(101,104),Vector2(139,104),INK,3)


func _heading() -> void:
	_mast()
	_text("Р А Д И О Г Р А М М А", 183, 91, 461, 35, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_text("ПОЛЕВОЙ ПОСТ", 632, 86, 203, 22, FAINT)
	_text("ЛЕСОПИЛКА", 85, 158, 290, 23, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_text("ПЕРЕД РАССВЕТОМ", 455, 158, 372, 23, INK, HORIZONTAL_ALIGNMENT_RIGHT)


func _entries() -> void:
	var edges := [85,416,646,834]
	for i in 3:
		var x: int = edges[i]
		var width: float = edges[i+1] - x - 7
		var active := i==_step
		_text(["Позывной", "Буква", "Число"][i],x,227,width,FONT, RED if active else INK)
		if i<_step:
			_text(ANSWERS[i],x,308,width,54,PEN)
		draw_line(Vector2(x+9,326),Vector2(x+width-9,326),RED if active else FAINT,4 if active else 1.5,true)
		if active:
			var mid := Vector2(x + width/2,320)
			draw_colored_polygon(PackedVector2Array([mid,mid+Vector2(10,-11),mid+Vector2(-10,-11)]),RED)
	draw_dashed_line(Vector2(62,361),Vector2(855,361),FAINT,1.5,8,true,true)


func _choices() -> void:
	_text("ВЫБЕРИТЕ ОТВЕТ", 80, 408, 455, 22, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_text("%d  ИЗ  3" % (_step+1), 620, 408, 201, 22, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3:
		var box := option_box(i)
		var id: String = OPTIONS[_step][i]
		var chosen := _focus==id
		var tint := SHEET if chosen else INK
		draw_rect(box,INK,chosen,2 if not chosen else -1,true)
		var label: String = ["B · Берта","F · Фриц","D · Дора"][i] if _step==1 else id
		_text(label,box.position.x,501,box.size.x,33 if _step==1 else 38,tint)
		if id==crossed:
			draw_line(box.position+Vector2(25,78),box.end-Vector2(21,67),Color("d7916c") if chosen else RED,4,true)
		elif chosen:
			draw_line(box.position+Vector2(48,85),box.end-Vector2(48,26),tint,2,true)


func _record() -> void:
	# The completed form locates the square on the commander's grid.
	var origin := Vector2(600,420)
	var cell := Vector2(53,49)
	for i in 4:
		var col := origin + Vector2(i*cell.x,0)
		var row := origin + Vector2(0,i*cell.y)
		draw_line(col,col+Vector2(0,cell.y*3),FAINT,1.5,true)
		draw_line(row,row+Vector2(cell.x*3,0),FAINT,1.5,true)
		if i<3:
			_text(["C","D","E"][i],col.x,408,cell.x,22,INK)
			_text(str(i+40),547,row.y+32,44,21,INK)
	var centre := origin + 1.5*cell
	draw_circle(centre,5,RED,true,-1,true)
	draw_arc(centre,21,0,TAU,48,RED,4,true)
	draw_arc(centre+Vector2(2,-2),21,-2.1,1.6,36,RED,1,true)
	_text("СЛОВА СВЯЗИСТА",92,420,418,22,FAINT,HORIZONTAL_ALIGNMENT_LEFT)
	_text("Дрозд  ·  D-41",92,487,425,48,PEN,HORIZONTAL_ALIGNMENT_LEFT)
	draw_line(Vector2(92,504),Vector2(411,498),PEN,2,true)
	_text("Дора. Четыре. Один.",92,553,414,26,PEN,HORIZONTAL_ALIGNMENT_LEFT)


func _draw() -> void:
	_paper()
	_heading()
	_entries()
	if _step < ANSWERS.size():
		_choices()
	else:
		_record()
