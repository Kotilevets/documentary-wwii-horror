extends RefCounted


static func _press(ui: PassCheckUI, action: StringName) -> void:
	var key := InputEventAction.new()
	key.action = action
	key.pressed = true
	ui._unhandled_input(key)


static func check(ui: PassCheckUI, verify: Callable) -> void:
	var original := ui.index
	var sample := ui._sample.pass_data.duplicate(true)
	var candidate := ui._candidate.pass_data.duplicate(true)
	var tree := ui.get_tree()
	for i in ui._tabs.size():
		var tab := ui._tabs[i]
		verify.call(ui._root.get_global_rect().encloses(tab.get_global_rect())
				and not tab.get_global_rect().intersects(ui._sample.get_global_rect())
				and not tab.get_global_rect().intersects(ui._candidate.get_global_rect()),
				"comparison control clear of papers: " + tab.text)
		tab.pressed.emit()
		await tree.process_frame
		verify.call(tab.button_pressed and ui._sample.detail == i and ui._candidate.detail == i
				and ui.index == original and ui._candidate.pass_data == candidate and ui._sample.pass_data == sample,
				"same field on both papers: " + tab.text)
	_press(ui, &"move_back")
	verify.call(ui._sample.detail == PassView.Detail.WHOLE, "next field wraps to the whole pass")
	_press(ui, &"ui_down")
	for i in ui.candidates().size():
		_press(ui, &"move_right")
		await tree.process_frame
		verify.call(ui._sample.detail == PassView.Detail.STAMP_MARK and ui._candidate.detail == ui._sample.detail
				and ui._candidate.pass_data == ui.candidates()[ui.index] and ui.index == (original + i + 1) % ui.candidates().size(),
				"leafing preserves stamp side and shape for candidate " + str(ui.index))
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = 0.9
	ui._unhandled_input(stick)
	ui._unhandled_input(stick)
	verify.call(ui._sample.detail == PassView.Detail.DATE, "holding the stick moves only one field")
	stick.axis_value = 0.0
	ui._unhandled_input(stick)
	_press(ui, &"move_forward")
	_press(ui, &"ui_up")
	verify.call(ui.is_open and tree.paused and Perception.is_suppressed() and ui.index == original
			and ui._sample.detail == PassView.Detail.WHOLE and ui._candidate.detail == PassView.Detail.WHOLE,
			"comparison returns to the intact spread without picking a pass")
