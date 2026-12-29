extends SceneTree

var passed := 0
var failed := 0
var screenshots := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ", label)

func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or screenshots.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(screenshots.path_join(name+".png")) == OK,"capture "+name)

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screens="):
			screenshots = arg.trim_prefix("--screens=")
	var game := root.get_node("GameState")
	game.save_path = "user://qa114-ux.json"
	game.settings["brightness_checked"] = true
	game.settings["reduce_motion"] = false
	change_scene_to_file("res://src/ui/main_menu.tscn")
	await scene_changed
	var menu: Node = current_scene
	menu._show(menu._settings)
	menu._settings.show_controls()
	var panel: Node = menu._settings._controls
	await process_frame
	var readable := true
	for line in panel.get_children():
		if line is HBoxContainer:
			for cell in line.get_children():
				if cell is Label or cell is Button:
					readable = readable and cell.get_theme_color("font_color").r >= .7
	_check(readable,"all control row text high contrast")
	await _capture("controls")
	if OS.get_cmdline_user_args().has("--controls-only"):
		print("%d passed, %d failed" % [passed, failed])
		if failed > 0:
			quit(1)
		else:
			game.quit_game()
		return
	menu._settings.back()
	menu._show(menu._main)
	menu._begin(0,true)
	var prologue: Node = menu._prologue
	if DisplayServer.get_name() != "headless":
		await create_timer(1.3, true).timeout
	prologue._fade_controls(6.0)
	_check(prologue._controls.modulate.a < .01 and prologue._reveal_hint.modulate.a > .8,"hidden controls display hint")
	await _capture("hidden-controls")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	prologue._input(click)
	_check(prologue._controls.modulate.a == 1.0 and prologue._reveal_hint.modulate.a == 0.0 and not prologue._departing and not prologue.skip_stories,"first hidden click reveals without skip")
	prologue._enter()
	var overlay: Node
	var appearance_deadline := Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<appearance_deadline:
		await process_frame
		overlay = root.get_node_or_null("WayLoading")
		if overlay != null:
			break
	_check(overlay != null and overlay.phase.text.length() > 0,"transition overlay appears before chapter")
	if overlay != null:
		var starting_phase: String = overlay.phase.text
		await _capture("loading")
		if DisplayServer.get_name() != "headless":
			var phase_deadline := Time.get_ticks_msec()+30000
			while is_instance_valid(overlay) and overlay.phase.text == starting_phase and Time.get_ticks_msec()<phase_deadline:
				await process_frame
			if is_instance_valid(overlay):
				await _capture("preparing")
	var until := Time.get_ticks_msec()+60000
	while root.get_node_or_null("WayLoading") != null and Time.get_ticks_msec()<until:
		await process_frame
	_check(current_scene != null and current_scene.scene_file_path.ends_with("/long_way/chapter.tscn") and root.get_node_or_null("WayLoading") == null,"actual chapter replaces overlay")
	_check(game.way.get("leg",-1)==0 and game.way.get("step",-1)==0,"fresh start preserves first route checkpoint")
	await _capture("first-chapter")
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)
