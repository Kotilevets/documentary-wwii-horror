extends SceneTree
## Run with an isolated profile via benchmark_ui112.py, against either checkout.
func _initialize() -> void:
	_run.call_deferred()

func _frame_sample(count: int) -> Dictionary:
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	for i in count:
		await process_frame
		var end := Time.get_ticks_usec()
		if i >= 4:
			samples.append((end-start)/1000.0)
		start = end
	samples.sort()
	return {"median_ms":samples[floori(samples.size()/2.0)],"p95_ms":samples[int((samples.size()-1)*0.95)]}

func _sample() -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var packed := load("res://src/ui/main_menu.tscn") as PackedScene
	var t1 := Time.get_ticks_usec()
	var menu := packed.instantiate()
	root.add_child(menu)
	var t2 := Time.get_ticks_usec()
	var menu_frames := await _frame_sample(25)
	var info := {"scene_load_ms":(t1-t0)/1000.0,"menu_ready_ms":(t2-t1)/1000.0,
		"menu_nodes":menu.find_children("*", "", true, false).size(),
		"menu_memory_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"menu_frames":menu_frames}
	t0 = Time.get_ticks_usec()
	menu._archive.open_document("act1_registration_notice")
	var t3 := Time.get_ticks_usec()
	info.archive_open_ms = (t3-t0)/1000.0
	await process_frame
	info.archive_nodes = menu._archive.find_children("*","",true,false).size()
	menu._archive.close()
	t0 = Time.get_ticks_usec()
	menu._music_button.pressed.emit()
	info.music_open_ms=(Time.get_ticks_usec()-t0)/1000.0
	await process_frame
	menu._music_panel._back()
	menu.free()
	await process_frame
	return info

func _run() -> void:
	var game := root.get_node("GameState")
	game.settings["brightness_checked"] = true
	game.archive.assign(["act1_registration_notice"])
	var data: Array = []
	for i in 4:
		data.append(await _sample())
	print("BENCH112 ",JSON.stringify({"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"samples":data}))
	await process_frame
	quit()
