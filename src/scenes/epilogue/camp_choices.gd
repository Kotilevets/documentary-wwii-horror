extends "res://src/scenes/epilogue/camp.gd"
## Two alternatives in the camp and on the walk back, with shared focus
## and pointer handling. The caller chooses when to reveal the pair.
var buttons: Array[Button] = []


func _offer_pair(first: String, second: String) -> void:
	for i in 2:
		var b := MenuStyle.button(first if i==0 else second,34)
		b.size = Vector2(740,63)
		b.position = Vector2(590,854+i*71)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_color_override("font_color",Color("eee3cf"))
		b.add_theme_color_override("font_focus_color",Color("ffda9d"))
		b.add_theme_color_override("font_hover_color",Color("ffda9d"))
		b.add_theme_color_override("font_outline_color",Color("181410"))
		b.add_theme_constant_override("outline_size",6)
		b.pressed.connect(answer.bind(i))
		_actions.add_child(b)
		buttons.append(b)


func answer(_index: int) -> void:
	pass


func _input(event: InputEvent) -> void:
	if ended or not is_visible_in_tree():
		return
	if _actions.visible:
		if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right") or (
				event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left")):
			buttons[1 if buttons[0].has_focus() else 0].grab_focus()
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			answer(1 if buttons[1].has_focus() else 0)
		elif event is InputEventMouse:
			# Godot routes the pointer to the actual hovered answer.
			return
		else:
			super(event)
			return
		get_viewport().set_input_as_handled()
		return
	super(event)
