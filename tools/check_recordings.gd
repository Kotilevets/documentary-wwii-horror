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
		if loaded:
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
