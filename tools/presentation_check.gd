extends Node
## Exercise real draw calls in a disposable display. No screenshots are published.

var failures := 0


func _ready() -> void:
	GameState.save_path = "user://presentation-check.json"
	GameState.reset()
	GameState.apply_settings()
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", description)


func _frames(count: int) -> void:
	for i in count:
		await RenderingServer.frame_post_draw


func _run() -> void:
	for i in GameState.ACTS.size():
		var packed := load(str(GameState.ACTS[i].scene)) as PackedScene
		var level := packed.instantiate() as LevelBase
		level.play_intro = i == 0
		add_child(level)
		await _frames(4)
		var guide := level.get_node("ActGuide/Hints") as Control
		var scenery := level.get_node("FieldScenery") as Node3D
		var expected := ["подпол", "деревню", "пропуск"]
		_check(guide.is_visible_in_tree() and str(guide.get("_heading")).contains(expected[i]),
				"act %d opens with its own objective" % (i + 1))
		var image := get_viewport().get_texture().get_image()
		var lit := 0
		for y in range(int(image.get_height() * 0.06), int(image.get_height() * 0.12)):
			for x in range(int(image.get_width() * 0.03), int(image.get_width() * 0.36)):
				if image.get_pixel(x, y).get_luminance() > 0.60:
					lit += 1
		_check(lit > 30, "act %d has a visible line of text (%d bright pixels)" % [i + 1, lit])
		var sky := scenery.get_node("Drift") as MultiMeshInstance3D
		_check(sky.is_visible_in_tree() and sky.multimesh.instance_count > 0, "airborne detail")
		GameState.set_setting("reduce_motion", true)
		GameState.set_setting("act1_hints", false)
		await _frames(2)
		_check(not guide.visible and not sky.visible and not scenery.is_processing(), "quiet view")
		GameState.set_setting("reduce_motion", false)
		GameState.set_setting("act1_hints", true)
		GameState.set_setting("scenery", false)
		await _frames(2)
		_check(guide.visible and not scenery.visible, "guide and scenery are independent")
		GameState.set_setting("scenery", true)
		if i == 0:
			await _village(level)
		level.queue_free()
		await _frames(2)
	await _menu_archive()
	# Let the mixer finish releasing heartbeat playback from the last level.
	# Quit on the scene tree tick, outside frame_post_draw.
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("PRESENTATION failures ", failures)
	get_tree().quit(1 if failures else 0)


func _menu_archive() -> void:
	GameState.reset()
	GameState.last_act = 2
	GameState.reached = 3
	GameState.run = {"scene": GameState.ACTS[2].scene, "checkpoint": {"marker": "Checkpoint"}}
	GameState.archive.assign(["act1_registration_notice", "act1_kommandantur_order", "act2_arbeitsamt_summons"])
	var menu := preload("res://src/ui/main_menu.tscn").instantiate()
	add_child(menu)
	menu._show(menu._acts)
	await _frames(2)
	var act := menu.act_buttons[2] as Button
	var before := act.get_global_rect()
	act.pressed.emit()
	await _frames(3)
	var bounds: Rect2 = menu.get_global_rect()
	var accept := menu._accept as Button
	_check(menu._cancel.has_focus() and menu._confirm.visible and not before.intersects(accept.get_global_rect()),
			"restarting requires a separate deliberate action")
	_check(bounds.encloses(accept.get_global_rect()) and bounds.encloses(menu._saved_place.get_global_rect())
			and menu._saved_place.text.contains("допрос"), "the checkpoint and both choices fit the menu")
	menu._cancel.pressed.emit()
	_check(act.has_focus() and GameState.has_resumable_run(), "cancel preserves progress and focus")
	menu._show(menu._main)
	var reader := menu._archive as ArchiveUI
	reader.open_document(GameState.archive[0])
	for i in 3:
		await _frames(3)
		var page := reader._doc_text
		var title := "Фрагмент документа" if i < 2 else "Игровой реквизит"
		_check(page.is_visible_in_tree() and page.get_parsed_text().contains(title)
				and reader.current_document == GameState.archive[i], "archive leaf %d has its provenance" % (i + 1))
		_check(page.get_content_height() <= page.size.y and bounds.encloses(page.get_global_rect())
				and bounds.encloses(reader._index.get_global_rect()), "archive leaf %d fits on paper" % (i + 1))
		reader._tabs.current_tab = 1
		await _frames(2)
		_check(reader._note_text.is_visible_in_tree() and reader._note_text.get_parsed_text().contains("ЭБИД" if i == 2 else "архив Брянской области"),
				"source tab is readable on leaf %d" % (i + 1))
		if i < 2:
			reader._next.pressed.emit()
	reader.close()
	menu.queue_free()
	await _frames(2)


func _village(level: LevelBase) -> void:
	var boy := level.player
	var bread := level.get_node("IzbaA/Bread") as Pickup
	var arm := boy.camera.get_node("ReachGesture") as Node3D
	boy.global_position = Vector3(-1.7, 0, 6.25)
	await _frames(2)
	boy.look_towards(bread.global_position)
	_check(boy.try_interact(), "bread can be picked up from the table")
	await _frames(6)
	_check(arm.visible and arm.get_child_count() >= 2, "reach has both a hand and a sleeve")
	await _frames(18)
	_check(not arm.visible, "hand leaves the view")
	var hatch := level.get_node("IzbaA/CellarHatch") as HideSpot
	boy.global_position = hatch.stand_point()
	await _frames(2)
	boy.look_towards(hatch.global_position)
	_check(boy.try_interact() and boy.is_hidden, "enter the marked cellar")
	await _frames(2)
	var hints := level.get_node("ActGuide/Hints") as Control
	_check(hints.visible and str(hints.get("_pin")).is_empty(), "cellar no longer marked from inside")
