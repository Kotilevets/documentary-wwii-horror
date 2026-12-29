extends CanvasLayer
## Survives the menu's removal; rendered before resource/scene work begins.
## Resource loading is threaded, but scene construction may still block the
## main thread. A true phase label remains on screen during construction.
var phase: Label
var previous_scene: Node

func _ready() -> void:
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	var background := ColorRect.new()
	background.color = Color("100e0b")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title := MenuStyle.label("Переход к игре", 42, Color("fbf6e8"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	phase = MenuStyle.label("", 28, Color("e8d9bc"))
	phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(phase)

func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

func _present() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	else:
		await get_tree().process_frame

func open(path: String, enter: Callable, failed: Callable) -> void:
	previous_scene = get_tree().current_scene
	phase.text = "Загружаем ресурсы…"
	await _present()
	GameState.log_line("way loading overlay shown")
	var err := ResourceLoader.load_threaded_request(path, "PackedScene")
	if err != OK:
		_fail(failed)
		return
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
		_fail(failed)
		return
	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	if packed == null:
		_fail(failed)
		return
	phase.text = "Подготавливаем сцену…"
	await _present()
	GameState.log_line("way loading preparing scene")
	if not enter.is_valid() or not enter.call(packed):
		_fail(failed)
		return
	await get_tree().scene_changed
	await _present()
	GameState.log_line("way loading scene ready")
	queue_free()

func _fail(callback: Callable) -> void:
	if callback.is_valid():
		callback.call()
	queue_free()
