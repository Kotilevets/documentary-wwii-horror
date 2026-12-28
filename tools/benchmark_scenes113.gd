extends SceneTree
## Fixed, noncombat childhood scenes; measure completed render-loop frame intervals.
const WALK := "res://src/scenes/long_way/chapter.tscn"
const HOME := "res://src/scenes/epilogue/homecoming.tscn"
const MENU := "res://src/ui/main_menu.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _measure(path: String, label: String, leg: int = -1) -> Dictionary:
	var game := root.get_node("GameState")
	if leg >= 0:
		game.way = {"leg":leg,"step":0,"seed":93,"choices":"0".repeat(leg).rpad(10,"-"),"scraps":"----------"}
	var start := Time.get_ticks_usec()
	var err := change_scene_to_file(path)
	if err != OK:
		return {"error": err}
	await scene_changed
	var ready := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var first := Time.get_ticks_usec()
	if leg >= 0:
		current_scene._activate(0) # enter the peaceful childhood scene, no movement/input
	for i in 35:
		await RenderingServer.frame_post_draw
	var samples: Array[float] = []
	var draws: Array[float] = []
	var stamp := Time.get_ticks_usec()
	for i in 90:
		await RenderingServer.frame_post_draw
		var end := Time.get_ticks_usec()
		samples.append((end-stamp)/1000.0)
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		stamp = end
	var sum := 0.0
	for ms in samples:
		sum += ms
	samples.sort(); draws.sort()
	return {"scene":label,"ready_ms":(ready-start)/1000.0,"first_render_ms":(first-start)/1000.0,
		"median_frame_ms":samples[45],"p95_frame_ms":samples[85],"p99_frame_ms":samples[88],"average_fps":90000.0/sum,
		"draw_calls_median":draws[45],"engine_static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"window_size":str(root.size),"quality":game.graphics_quality()}

func _run() -> void:
	var game := root.get_node("GameState")
	game.save_path = "user://audit113_scene_benchmark.json"
	game.settings["brightness_checked"] = true
	game.settings["graphics_quality"] = 1
	game.settings["fullscreen"] = false
	var rows: Array = []
	rows.append(await _measure(MENU,"menu"))
	rows.append(await _measure(WALK,"childhood_village",0))
	rows.append(await _measure(WALK,"childhood_river",2))
	rows.append(await _measure(HOME,"homecoming"))
	print("BENCH113 ",JSON.stringify({"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"scenes":rows}))
	quit()
