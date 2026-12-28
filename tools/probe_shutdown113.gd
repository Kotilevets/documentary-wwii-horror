extends SceneTree
## Exercise normal in-menu exit, not the engine's forced --quit-after path.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game := root.get_node("GameState")
	game.settings["brightness_checked"] = true
	var err := change_scene_to_file("res://src/ui/main_menu.tscn")
	if err != OK:
		quit(1)
		return
	await scene_changed
	for i in 30:
		await process_frame
	var drain := OS.get_cmdline_user_args().has("--drain-probe")
	for name in ["Undertone","Tension"]:
		var player := current_scene.get_node_or_null(name) as AudioStreamPlayer
		if player != null and player.stream != null and player.has_stream_playback():
			print("SHUTDOWN113 PLAYER ",name," stream=",player.stream.get_instance_id()," playback=",player.get_stream_playback().get_instance_id())
			if drain:
				player.stop()
				player.stream = null
	if drain:
		await create_timer(0.15,true).timeout
	if OS.get_cmdline_user_args().has("--window-close-probe"):
		print("SHUTDOWN113 window-close notification")
		game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	else:
		print("SHUTDOWN113 normal menu quit")
		game.quit_game()
