extends "res://tools/presentation_check.gd"
## A short, separate visual/input test. No campaign or profile is needed.

const Report := preload("res://src/scenes/epilogue/report.gd")
const Table := preload("res://src/scenes/epilogue/report_table.gd")
var report: Report


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json"))
	report = Report.new()
	report.observations = ["Trucks", "Drums", "GunNest"]
	report.copy = data.table
	add_child(report)
	await _frames(8)
	var point := report._project(Table.START)
	_check(point.x > 700 and point.x < 850 and point.y > 690, "the table is framed")
	_still("Table")
	_press(point, true)
	var movement := InputEventMouseMotion.new()
	movement.position = _at(report._project(Table.SITES.Trucks))
	movement.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(movement, true)
	_check(report._dragging and report._piece.position.x > 0.2, "the miniature follows the pointer")
	_press(report._project(Table.SITES.Trucks), false)
	_check(report.current() == "Drums", "drag and drop places the trucks")
	await _frames(12)
	_press(report._project(Table.SITES.GunNest), true)
	_press(report._project(Table.SITES.GunNest), false)
	_check(report._voice.text == data.table.pieces.Drums.recall, "a wrong click recalls a landmark")
	await _frames(2)
	_still("Barrels")
	_press(report._project(Table.SITES.Drums), true)
	_press(report._project(Table.SITES.Drums), false)
	_check(report.current() == "GunNest", "a click places the barrels")
	await _frames(12)
	_tap_key(KEY_RIGHT)
	_tap_key(Controls.key_of("interact"))
	_check(report.remaining.is_empty() and report._cup.visible, "the last piece accepts keyboard controls")
	await _frames(11)
	_still("Report")
	_tap_key(KEY_ENTER)
	await _frames(71)
	_check(report.drinking and report._table.hand.is_visible_in_tree() and report._voice.modulate.a > 0.99,
			"the hand takes the cup")
	_check(report._voice.get_line_count() <= 4, "the last line fits beside the cup")
	_still("Cup")
	report.queue_free()
	await _frames(2)
	GameState.settings["reduce_motion"] = true
	GameState.settings["act1_hints"] = false
	report = Report.new()
	report.copy = data.table
	add_child(report)
	await _frames(5)
	_still("NoReport")
	_press(report._project(Table.CUP), true)
	_press(report._project(Table.CUP), false)
	await _frames(4)
	_check(report.drinking and report._table.hand.visible and not report._help.visible, "the still shot has no hints")
	_still("Quiet")
	report.queue_free()
	await _frames(2)
	report = Report.new()
	report.copy = data.table
	report.observations = ["GunNest", "Trucks"]
	add_child(report)
	await _frames(2)
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_pad(JOY_BUTTON_A)
	_check(report.current() == "Trucks", "D-pad and A place one observed piece")
	_pad(JOY_BUTTON_DPAD_LEFT)
	_pad(JOY_BUTTON_A)
	_check(report.remaining.is_empty(), "D-pad skips used sites in reverse order")
	_pad(JOY_BUTTON_A)
	_check(report.drinking, "A takes the cup")
	_pad(JOY_BUTTON_B)
	_check(report._done, "B closes the scene")
	report.queue_free()
	await _frames(2)
	report = Report.new()
	report.copy = data.table
	report.observations = ["Drums"]
	add_child(report)
	await _frames(2)
	_tap_key(KEY_ESCAPE)
	_check(report._done and not report.drinking and report.placed.is_empty(), "Esc skips the scene at the first piece")
	report.queue_free()
	await _frames(2)
	await get_tree().create_timer(0.2).timeout
	print("REPORT VIEW failures ", failures)
	get_tree().quit(1 if failures else 0)


func _at(point: Vector2) -> Vector2:
	return report._stage.get_global_transform() * point


func _press(point: Vector2, pressed: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = _at(point)
	mouse.pressed = pressed
	mouse.button_index = MOUSE_BUTTON_LEFT
	get_viewport().push_input(mouse, true)


func _tap_key(code: int) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		get_viewport().push_input(key, true)


func _pad(code: JoyButton) -> void:
	for down in [true, false]:
		var button := InputEventJoypadButton.new()
		button.button_index = code
		button.pressed = down
		get_viewport().push_input(button, true)
