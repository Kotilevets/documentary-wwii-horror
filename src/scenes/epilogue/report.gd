extends Control
## A short, repeatable scene. The caller owns the account and its save.
signal closed

const Table := preload("res://src/scenes/epilogue/report_table.gd")
const Map := preload("res://src/scenes/epilogue/report_route.gd")
const Slip := preload("res://src/scenes/epilogue/report_intercept.gd")
const Dugout := preload("res://src/scenes/epilogue/dugout_scene.gd")
const FRAME := Vector2(1920, 1080)
const INK := Color(0.13, 0.11, 0.09)
const PAPER := Color(0.99, 0.94, 0.82)
const SOFT := Color(0.77, 0.73, 0.65)
const HIT := 112.0
var observations: Array = []
var copy: Dictionary = {}
var remaining: Array[String] = []
var placed: Array[String] = []
var drinking := false
var dream_ready := false
var cup_finished := false
var dream_label := ""
var _dream_button: Button
var _stage := Control.new()
var _table := Table.new()
var _piece: Node3D
var _marks := Control.new()
var _lead: Label
var _subject: Label
var _voice: Label
var _help: Label
var _cup: Button
var _skip: Button
var _fade := ColorRect.new()
var _selected := ""
var _dragging := false
var _still := false
var _done := false
var _seconds := 0.0
var _route: Map
var route_solved := false
var _slip: Slip
var intercept_step := 0
var intercept_solved := false
var dialogue: Dugout
var _overhead: SubViewportContainer
var _room_sound: Dugout.Sound


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for id in observations:
		if id is String and Table.SITES.has(id) and not remaining.has(id):
			remaining.append(id)
	_still = GameState.flag("reduce_motion")
	_build()
	_next()
	set_process(false)


func _build() -> void:
	_fade.color = Color.BLACK
	var matte := ColorRect.new()
	matte.color = Color.BLACK
	matte.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(matte)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	_stage.size = FRAME
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_fit)
	_fit()
	var screen := SubViewportContainer.new()
	_overhead = screen
	screen.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.add_child(screen)
	var view := SubViewport.new()
	view.size = Vector2i(FRAME)
	view.gui_disable_input = true
	view.own_world_3d = true
	if GameState.graphics_quality() > 0:
		view.msaa_3d = Viewport.MSAA_2X
	screen.add_child(view)
	view.add_child(_table)
	_table.build(screen)
	if observations.has("Intercept"):
		_table.prepare_grip()
	_stage.add_child(_marks)
	_marks.size = FRAME
	_marks.mouse_filter = MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_sites)
	_label(copy.context, 22, 87, SOFT)
	_label(copy.heading, 55, 121)
	_lead = _label(copy.lead, 29, 258)
	_subject = _label("", 37, 430)
	_voice = _label("", 30, 509)
	_help = _label("", 25, 767, SOFT)
	_cup = _button(copy.cup, 34, 716, take_cup)
	_skip = _button(copy.skip, 25, 961, finish)
	_cup.add_theme_color_override("font_color", PAPER)
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0


func _fit() -> void:
	_stage.scale = Vector2.ONE * minf(size.x / FRAME.x, size.y / FRAME.y)
	_stage.position = (size - FRAME * _stage.scale) * 0.5


func _label(words: String, points: int, y: int, tone := PAPER) -> Label:
	var label := MenuStyle.label(words, points, tone)
	label.position = Vector2(72, y)
	label.size.x = 410
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.add_child(label)
	return label


func _button(words: String, points: int, y: int, action: Callable) -> Button:
	var button := MenuStyle.button(words, points)
	button.position = Vector2(65, y)
	button.custom_minimum_size = Vector2(385, 60)
	button.add_theme_color_override("font_color", SOFT)
	button.pressed.connect(action)
	_stage.add_child(button)
	return button


func current() -> String:
	return remaining[0] if not remaining.is_empty() else ""


static func extra_line(words: Dictionary, seen: Array) -> String:
	var account := PackedStringArray()
	if seen.has("Seven"):
		account.append(str(words.get("radio_seven" if seen.has("Radio") else "seven", "")))
	elif seen.has("Radio"):
		account.append(str(words.get("radio", "")))
	if seen.has("Dispatch"):
		account.append(str(words.get("dispatch", "")))
	if seen.has("Route"):
		account.append(str(words.get("mill" if seen.has("MillRadio") else "route", "")))
	elif seen.has("Waybill"):
		account.append(str(words.get("waybill", "")))
	return "\n".join(account).strip_edges()


func route_pending() -> bool:
	return not _done and not route_solved and remaining.is_empty() and observations.has("Route")


func intercept_pending() -> bool:
	return not _done and route_solved and observations.has("Intercept") and not intercept_solved


func intercept_point(id: String) -> Vector2:
	if not intercept_pending() or not _sites().has(id):
		return Vector2.INF
	return _slip.get_transform() * Slip.option_box(_sites().find(id)).get_center()


func choose_intercept(id: String) -> bool:
	if not intercept_pending() or not _sites().has(id):
		return false
	_slip.settle()
	_route.sound(&"tap")
	if id != Slip.ANSWERS[intercept_step]:
		_selected = id
		_slip.crossed = id
		_slip.select(id)
		_voice.text = Slip.HINTS[intercept_step]
		return false
	intercept_step += 1
	intercept_solved = intercept_step == Slip.ANSWERS.size()
	_slip.enter(intercept_step)
	if intercept_solved:
		_lead.text = "— Дрозд, D-41. Записал."
		MenuStyle.set_text(_cup,copy.dugout.open)
	_next()
	return true


func choose_route(id: String) -> bool:
	if not route_pending() or not Map.SITES.has(id):
		return false
	_selected = id
	_marks.queue_redraw()
	if id != "Sawmill":
		_route.sound(&"tap")
		_voice.text = copy.order.hint
		return false
	route_solved = true
	_route.depart(_still)
	_lead.text = copy.order.confirm
	_next()
	return true


func _next() -> void:
	_dragging = false
	_selected = ""
	_marks.queue_redraw()
	_cup.visible = remaining.is_empty() and not route_pending() and not intercept_pending()
	_help.visible = GameState.flag("act1_hints")
	var key := Controls.key_name(Controls.key_of("interact"))
	var pad := not Input.get_connected_joypads().is_empty()
	if route_pending():
		_route = Map.new()
		_table.add_child(_route)
		_route.build(_table)
		_lead.text = copy.order.ask
		_subject.text = copy.order.heading
		_voice.text = copy.order.memory
		_help.text = copy.order.pick + "\n\n" + (copy.pad if pad else copy.keys % key)
		return
	if intercept_pending():
		if not _slip:
			_slip = Slip.new()
			_stage.add_child(_slip)
			_slip.lay_down(_still)
		_lead.text = Slip.QUESTIONS[intercept_step]
		_subject.text = Slip.FIELDS[intercept_step]
		_voice.text = Slip.RECALL[intercept_step]
		_help.text = "Выберите ответ на бланке.\n\n" + (copy.pad if pad else copy.keys % key)
		return
	if remaining.is_empty():
		_voice.text = copy.empty if placed.is_empty() else copy.done
		var extra := extra_line(copy, observations)
		if not extra.is_empty():
			_voice.text = extra
			# The second memory can use the space vacated by the piece name.
			if extra.count("\n") >= 2:
				_voice.position.y = 352
				_voice.add_theme_font_size_override("font_size", 25)
			elif extra.contains("\n"):
				_voice.position.y = _subject.position.y - 44.0
		_subject.hide()
		_help.hide()
		_cup.grab_focus()
		return
	_piece = _table.piece(current())
	_piece.position = Table.START
	var subject: Dictionary = copy.pieces[current()]
	_subject.text = subject.name
	_voice.text = subject.voice
	_help.text = copy.mouse + "\n\n" + (copy.pad if pad else copy.keys % key)
	if not _still:
		_piece.position.y += 0.035
		create_tween().tween_property(_piece, "position:y", Table.START.y, 0.16).set_trans(Tween.TRANS_SINE)


func _sites() -> Array:
	if route_pending():
		return Map.SITES.keys()
	if intercept_pending():
		return Slip.OPTIONS[intercept_step]
	return Table.SITES.keys().filter(func(id: String) -> bool: return not placed.has(id))


func _project(p: Vector3) -> Vector2:
	return _table.camera.unproject_position(p)


func _route_box(p: Vector2) -> Rect2:
	return Rect2(p + Vector2(-97, -157), Vector2(194, 44))


func _draw_route() -> void:
	for id in Map.SITES:
		var p := _project(Map.SITES[id])
		var chosen: bool = id == ("Sawmill" if route_solved else _selected)
		if chosen:
			_marks.draw_arc(p, 85, 0, TAU, 80, INK, 4, true)
			_marks.draw_arc(p, 79, 0, TAU, 80, PAPER, 3, true)
		var box := _route_box(p)
		_marks.draw_rect(box, PAPER if chosen else INK)
		_marks.draw_string(ThemeDB.fallback_font, box.position + Vector2(0, 31),
				copy.order[id], HORIZONTAL_ALIGNMENT_CENTER, 194, 25, INK if chosen else PAPER)
	var gate := _project(Map.GATE)
	_marks.draw_rect(Rect2(gate + Vector2(-139, 38), Vector2(278, 45)), INK)
	_marks.draw_string(ThemeDB.fallback_font, gate + Vector2(-139, 69),
			copy.order.from, HORIZONTAL_ALIGNMENT_CENTER, 278, 25, PAPER)


func _draw_sites() -> void:
	if _slip != null:
		_slip.select(_selected)
		return
	if _route != null and not drinking:
		_draw_route()
		return
	if remaining.is_empty() or drinking:
		return
	for id in _sites():
		var p := _project(Table.SITES[id])
		var selected: bool = _selected == id
		_marks.draw_circle(p, 55, Color(0.1, 0.08, 0.06, 0.21 if selected else 0.08))
		_marks.draw_arc(p, 55, 0, TAU, 64, INK, 4 if selected else 2, true)
		if selected:
			_marks.draw_arc(p, 49, 0, TAU, 64, PAPER, 4, true)
		_marks.draw_circle(p, 6 if selected else 3, INK, true, -1.0, true)
		var box := Rect2(p + Vector2(-93, 65), Vector2(186, 44))
		_marks.draw_rect(box, PAPER if selected else Color(0.12, 0.10, 0.07, 0.88))
		_marks.draw_string(ThemeDB.fallback_font, box.position + Vector2(0, 31),
				copy.pieces[id].site, HORIZONTAL_ALIGNMENT_CENTER, 186, 25, INK if selected else PAPER)
	if not _dragging:
		var rest := _project(Table.START)
		_marks.draw_arc(rest, 108, 0, TAU, 80, Color(0.17, 0.13, 0.09, 0.6), 2, true)


func place(site: String) -> bool:
	if _done or remaining.is_empty() or placed.has(site):
		return false
	_dragging = false
	if site != current():
		_piece.position = Table.START
		_voice.text = copy.pieces[current()].recall
		_marks.queue_redraw()
		return false
	var part := _piece
	var start := part.position
	var dest: Vector3 = Table.SITES[site]
	if _still:
		part.position = dest
	else:
		var fly := func(t: float) -> void:
			part.position = start.lerp(dest, t) + Vector3.UP * sin(t * PI) * 0.042
		create_tween().tween_method(fly, 0.0, 1.0, 0.32).set_trans(Tween.TRANS_SINE)
	placed.append(remaining.pop_front())
	_piece = null
	_next()
	return true


func _hit(at: Vector2) -> String:
	if intercept_pending():
		var local := _slip.get_transform().affine_inverse() * at
		for i in _sites().size():
			if Slip.option_box(i).has_point(local):
				return _sites()[i]
		return ""
	if route_pending():
		for id in Map.SITES:
			var p := _project(Map.SITES[id])
			if at.distance_to(p) <= HIT or _route_box(p).has_point(at):
				return id
		return ""
	for id in _sites():
		if at.distance_to(_project(Table.SITES[id])) <= HIT:
			return id
	return ""


func _gui_input(event: InputEvent) -> void:
	if _done or drinking or dialogue != null or not event is InputEventMouse:
		return
	var point := ((event as InputEventMouse).position - _stage.position) / _stage.scale
	var down: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	if route_pending() or intercept_pending():
		if event is InputEventMouseMotion:
			_selected = _hit(point)
			_marks.queue_redraw()
		elif down:
			if intercept_pending():
				choose_intercept(_hit(point))
			else:
				choose_route(_hit(point))
		return
	if remaining.is_empty():
		if down and point.distance_to(_project(Table.CUP)) < HIT:
			take_cup()
		return
	var hit := _hit(point)
	if event is InputEventMouseMotion:
		if _selected != hit:
			_selected = hit
			_marks.queue_redraw()
		if _dragging:
			var cam := _table.camera
			var p = Plane(Vector3.UP, 0.04).intersects_ray(cam.project_ray_origin(point), cam.project_ray_normal(point))
			if p is Vector3:
				_piece.position = p
	elif down:
		if point.distance_to(_project(Table.START)) < HIT:
			_dragging = true
			_marks.queue_redraw()
		elif hit != "":
			place(hit)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _dragging:
		if hit != "":
			place(hit)
		else:
			_dragging = false
			_piece.position = Table.START
			_marks.queue_redraw()


func _input(event: InputEvent) -> void:
	if _done or not is_visible_in_tree() or event is InputEventMouse:
		return
	var back := event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up")
	var forward := event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down")
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton
			and event.pressed and event.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		finish()
		return
	if dialogue != null:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_to_cup()
		return
	if back or forward:
		if remaining.is_empty() and not route_pending() and not intercept_pending():
			return
		if intercept_pending():
			_slip.settle()
		if _skip.has_focus():
			_skip.release_focus()
		var sites := _sites()
		var index := sites.find(_selected)
		if index < 0:
			index = -1 if forward else 0
		_selected = sites[posmod(index + (1 if forward else -1), sites.size())]
		_marks.queue_redraw()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if drinking and _dream_button != null and _dream_button.has_focus():
			_enter_dream()
		elif drinking or (_skip.has_focus() and event.is_action_pressed("ui_accept")):
			finish()
		elif route_pending() or intercept_pending():
			if _selected == "":
				if intercept_pending():
					_slip.settle()
				_selected = _sites()[0]
				_marks.queue_redraw()
			elif intercept_pending():
				choose_intercept(_selected)
			else:
				choose_route(_selected)
		elif remaining.is_empty():
			take_cup()
		elif _selected != "":
			place(_selected)
		else:
			_selected = _sites()[0]
			_voice.text = copy.prompt
			_marks.queue_redraw()
	else:
		return
	get_viewport().set_input_as_handled()


func take_cup() -> void:
	if drinking or _done or dialogue != null or not remaining.is_empty() or route_pending() or intercept_pending():
		return
	if intercept_solved:
		_slip.hide()
		_skip.hide()
		_cup.hide()
		_overhead.hide()
		dialogue = Dugout.new()
		_stage.add_child(dialogue)
		_room_sound = Dugout.Sound.new()
		add_child(_room_sound)
		dialogue.open(copy.dugout,_still,_room_sound,_to_cup)
		set_process(true)
	else:
		_to_cup()


func _stop_dialogue() -> void:
	if dialogue != null:
		_room_sound.stop_lines()
		dialogue.hide()
		dialogue.queue_free()
		dialogue = null


func _to_cup() -> void:
	if drinking or _done:
		return
	_stop_dialogue()
	if intercept_solved:
		# Cover the very first frame, before the next _process advances the fade.
		_fade.modulate.a = 1.0
	_overhead.show()
	_skip.show()
	drinking = true
	if _slip:
		_slip.hide()
	_marks.queue_redraw()
	_voice.add_theme_font_size_override("font_size", 30)
	_lead.hide()
	_cup.hide()
	_help.hide()
	_voice.position.y = 509
	_voice.text = copy.dugout.after if intercept_solved else copy.quiet
	_voice.modulate.a = 0.0
	MenuStyle.set_text(_skip, copy.next)
	if intercept_solved and not dream_label.is_empty():
		_dream_button = _button(dream_label,31,716,_enter_dream)
		_dream_button.grab_focus()
	else:
		_skip.grab_focus()
	_table.reach(0.0, _still)
	set_process(true)


func _enter_dream() -> void:
	dream_ready = intercept_solved
	finish()


func _process(delta: float) -> void:
	if dialogue != null:
		if dialogue.advance(delta):
			_to_cup()
		return
	if _room_sound:
		_room_sound.at_cup(_seconds,_seconds+delta,_still)
	_seconds += delta
	if intercept_solved:
		_fade.modulate.a = 1.0-smoothstep(0.0,0.53,_seconds)
	_table.reach(_seconds, _still)
	_voice.modulate.a = smoothstep(1.3, 2.0, _seconds)
	if _seconds >= 5.3:
		_fade.modulate.a = smoothstep(5.3, 6.4, _seconds)
	if _seconds >= 6.4:
		cup_finished = true
		_enter_dream()


func finish() -> void:
	if _done:
		return
	_done = true
	_stop_dialogue()
	if _room_sound:
		_room_sound.stop_lines()
		_room_sound.hearth.stop()
	set_process(false)
	closed.emit()
