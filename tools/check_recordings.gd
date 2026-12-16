extends Node
## Only CI installs sine tones under music/ in its disposable checkout.
## Open the real scenes with their own music hooks and a dummy audio device.
const CUES := {
	"menu": "res://src/ui/main_menu.tscn",
	"dream": "res://src/scenes/interlude_night/night_dream.tscn",
	"dugout": "res://src/scenes/act3_garrison/act3_garrison.tscn",
}
var failures := 0


func _ready() -> void:
	if OS.get_environment("WWII_AUDIO_FIXTURES") != "1":
		print("This test needs the disposable audio fixtures.")
		get_tree().quit(2)
		return
	GameState.save_path = "user://recording-check.json"
	GameState.reset()
	GameState.apply_settings()
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", message)


func _run() -> void:
	var index := 0
	for cue: String in CUES:
		_check_take_order(cue, index)
		var root := (load(CUES[cue]) as PackedScene).instantiate()
		if root is LevelBase:
			(root as LevelBase).play_intro = false
		add_child(root)
		var track := root.get_node_or_null("SceneMusic") as SceneMusic
		var loaded := track != null and track.stream is AudioStreamMP3 and track._cue == cue
		_check(loaded and absf(track.stream.get_length() - (5.0 + index)) < 0.2
				and track.playing and track.bus == Sfx.WORLD_BUS, cue + " starts its own MP3 on scene entry")
		_check(root.has_node("Undertone") and root.has_node("Tension"), cue + " keeps both fallback layers")
		if cue == "menu":
			# Listen before simulating a scene exit. Selecting and clearing
			# the private theme both replace the original audio node.
			await _private_mix(root)
			track = root.get_node_or_null("SceneMusic") as SceneMusic
		if loaded and track != null:
			var weak := weakref(track) as WeakRef
			SceneMusic.fade_out(root)
			track._process(2.0)
			await get_tree().process_frame
			await get_tree().process_frame
			_check(weak.get_ref() == null, cue + " frees its MP3 when leaving")
		root.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		index += 1
	var room := Node3D.new()
	add_child(room)
	for id: String in Sfx.VOICE_IDS:
		var takes: Array = Sfx._local_voices.get(id, [])
		_check(takes.size() == 2, id + " accepts two short tracks and skips an overlong one")
		var point := Vector3(1.0, 1.5, -2.0)
		var voice := Sfx.play_at(id, point, 1.0, room)
		_check(voice != null and voice.stream is AudioStreamMP3 and voice.stream in takes
				and voice.playing and Sfx.is_world_bus(voice.bus) and voice.global_position == point
				and is_equal_approx(voice.pitch_scale, 1.0), id + " is a spatial unpitched take")
	# Short sounds such as the dream ambience can belong to the current
	# scene (this runner), which outlives each of the scenes under test.
	for player in find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.queue_free()
	room.queue_free()
	await get_tree().process_frame
	await get_tree().create_timer(0.75, true, false, true).timeout
	_check(Sfx._world_players.is_empty(), "all positional sources returned to the mixer")
	print("RECORDING failures ", failures)
	get_tree().quit(1 if failures else 0)


func _check_take_order(cue: String, index: int) -> void:
	var folder := "user://numbered"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var base := str(SceneMusic.TAKES[cue])
	var alt := base.get_basename() + ("1.mp3" if cue == "dream" else " 1.mp3")
	# Each test has a disposable profile. Use the actual submitted spellings.
	var alt_path := folder.path_join(alt)
	var primary := "res://music".path_join(base)
	var result := DirAccess.copy_absolute(ProjectSettings.globalize_path(primary),
			ProjectSettings.globalize_path(alt_path))
	var other := SceneMusic.load_take(folder, cue)
	_check(result == OK and SceneMusic.resolve_take(folder, cue) == alt_path and other != null
			and absf(other.get_length() - (5.0 + index)) < 0.2, cue + " accepts its numbered alternate")
	var main_path := folder.path_join(base)
	result = DirAccess.copy_absolute(ProjectSettings.globalize_path(primary),
			ProjectSettings.globalize_path(main_path))
	_check(result == OK and SceneMusic.resolve_take(folder, cue) == main_path,
			cue + " prefers the original when both are available")
	var internal := SceneMusic.load_take("user://no-local-music", cue)
	_check(internal != null and not internal.loop and internal.get_length() > 0.0
			and internal.resource_path == SceneMusic.SCORE_DIR.path_join(base),
			cue + " loads the imported recording without a preview")
	_check(SceneMusic.load_take(folder, "../unknown") == null, cue + " ignores unknown slots")


func _private_mix(menu: Node) -> void:
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(PrivateScore.ROOT)):
		_check(false, "refusing to alter an existing collection")
		return
	var button := menu.get("_music_button") as Button
	var panel := menu.get("_music_panel") as MusicPanel
	var originals := DirAccess.get_files_at("res://music")
	var folder := ProjectSettings.globalize_path("user://fixture-drops")
	DirAccess.make_dir_recursive_absolute(folder)
	var files := PackedStringArray()
	var before := {}
	var alternates := {}
	var keys := CUES.keys()
	for i in keys.size():
		var cue := str(keys[i])
		var base := str(SceneMusic.TAKES[cue])
		var alt := base.get_basename() + ("1.mp3" if cue == "dream" else " 1.mp3")
		var src := ProjectSettings.globalize_path("res://music/" + base)
		var other := ProjectSettings.globalize_path("res://music/" + str(SceneMusic.TAKES[keys[(i + 1) % keys.size()]]))
		before[src] = FileAccess.get_sha256(src)
		alternates[cue] = AudioStreamMP3.load_from_file(other).data
		_check(DirAccess.copy_absolute(other, folder.path_join(alt)) == OK
				and DirAccess.copy_absolute(src, folder.path_join(base)) == OK, cue + " fixtures copied")
		files.append(folder.path_join(alt))
		files.append(folder.path_join(base))
	panel._drop(files)
	_check(not PrivateScore.available("menu", "main"), "hidden panel ignores drops")
	button.pressed.emit()
	await get_tree().process_frame
	_check(panel.is_visible_in_tree(), "private music opens from the menu")
	panel._make_dialog()
	_check(panel._dialog.access == FileDialog.ACCESS_FILESYSTEM and not panel._dialog.visible,
			"file picker only opens on request")
	var bad := folder.path_join("unknown.mp3")
	var f := FileAccess.open(bad, FileAccess.WRITE)
	f.store_string("not music")
	f.close()
	panel.import_files(PackedStringArray([bad]))
	_check(PrivateScore.selected("menu") == "", "unknown file ignored")
	_check(PrivateScore.identify("1. Главная тема (Напев Колыбельная).MP3") == ["menu", "main"],
			"normalised spaces and upper case extension")
	panel._drop(files)
	for cue: String in CUES:
		_check(PrivateScore.available(cue, "main") and PrivateScore.available(cue, "alt")
				and PrivateScore.selected(cue) == "main", cue + " imports both takes, main preferred")
		panel._choose(cue, "alt")
		var clip := PrivateScore.load_track(cue)
		_check(PrivateScore.selected(cue) == "alt" and clip != null and clip.data == alternates[cue],
				cue + " selected alternate loads")
	_check(not PrivateScore.import_file(bad, "menu", "alt") and PrivateScore.load_track("menu").data == alternates.menu,
			"invalid replacement preserves the previous track")
	_check(not PrivateScore.import_file(files[0], "../other", "alt")
			and not PrivateScore.import_file(files[0], "menu", "../other"), "destination keys are fixed")
	panel._listen("dream")
	await get_tree().process_frame
	var bed := menu.get_node_or_null("Undertone") as AudioStreamPlayer
	_check(panel._player.playing and bed != null and bed.stream_paused and (panel._player.stream as AudioStreamMP3).data == alternates.dream,
			"preview plays only the selected take")
	panel._stop()
	_check(bed != null and not bed.stream_paused and not panel._player.playing, "stop resumes the menu bed")
	panel._back()
	await get_tree().process_frame
	var chosen := menu.get_node_or_null("SceneMusic") as SceneMusic
	_check(chosen != null and chosen.playing and (chosen.stream as AudioStreamMP3).data == alternates.menu,
			"the menu picks up the new theme immediately")
	_check(not panel.visible and button.has_focus(), "back restores menu focus")
	button.pressed.emit()
	panel._ask_clear()
	panel._back()
	_check(PrivateScore.available("menu", "alt") and panel.visible, "cancel preserves the selection")
	panel._ask_clear()
	panel._confirm_clear()
	for cue: String in CUES:
		_check(not PrivateScore.available(cue, "main") and not PrivateScore.available(cue, "alt")
				and PrivateScore.load_track(cue) == null, cue + " copies removed")
	var partial := PrivateScore.ROOT.path_join("menu-main.mp3.tmp")
	_check(DirAccess.copy_absolute(files[0], ProjectSettings.globalize_path(partial)) == OK, "simulate interrupted copy")
	panel._refresh()
	_check(not panel._clear.disabled and PrivateScore.selected("menu") == "", "unfinished import can be removed")
	panel._ask_clear()
	panel._confirm_clear()
	_check(not FileAccess.file_exists(partial) and panel._clear.disabled, "clear also removes interrupted copies")
	# Show the engine's picker only on the disposable CI display. No native OS dialog.
	panel._dialog.use_native_dialog = false
	panel._dialog.current_dir = folder
	panel._choose("dream", "alt")
	_check(panel._dialog.visible and panel._dialog.file_mode == FileDialog.FILE_MODE_OPEN_FILE,
			"empty slots offer single-file selection")
	panel._dialog.hide()
	panel._dialog.file_selected.emit(files[1])
	_check(PrivateScore.selected("dream") == "alt" and PrivateScore.load_track("dream").data == alternates.dugout,
			"individual file assignment works independently of its name")
	(panel._rows.dream.change as Button).pressed.emit()
	_check(panel._dialog.visible and panel._target == "dream" and panel._slot == "alt",
			"replace targets the selected slot")
	panel._dialog.hide()
	panel._dialog.file_selected.emit(files[3])
	_check(PrivateScore.load_track("dream").data == alternates.menu, "replace only the selected track")
	panel._ask_clear()
	panel._confirm_clear()
	panel._back()
	await get_tree().process_frame
	var restored := menu.get_node_or_null("SceneMusic") as SceneMusic
	_check(restored != null and restored.playing and (restored.stream as AudioStreamMP3).data == alternates.dugout,
			"clearing the private theme restores the adjacent file")
	_check(originals == DirAccess.get_files_at("res://music")
			and before.keys().all(func(path: String) -> bool: return FileAccess.get_sha256(path) == before[path])
			and Array(files).all(func(path: String) -> bool: return FileAccess.file_exists(path)),
			"all source files are intact")
