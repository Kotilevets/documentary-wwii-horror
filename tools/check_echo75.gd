extends Node
## First-run chronology, observer knowledge and the two versions of the night.
const Ending := preload("res://src/scenes/epilogue/epilogue.tscn")
const Home := preload("res://src/scenes/epilogue/homecoming.gd")
const S := Home.Part
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes+=1
	else:
		failures+=1
	print("PASS " if ok else "FAIL ",label)


func _listen(h: Home, heard: bool, captions: bool) -> void:
	GameState.settings["sound_captions"] = captions
	h.memories.clear()
	if heard:
		h.memories.append(GameState.RETURN_SEEN)
	h._begin(S.NIGHT)
	h.advance(2.4)
	check(h.spoken=="warm" and not h._forward.visible, "first line over the roof")
	h.advance(5.93)
	var first := "step_boot_board_01.ogg" if heard else "wall_clock_01.ogg"
	check(h._steps.stream.resource_path.ends_with(first) and h._effect.text.is_empty()!=captions, "steps or clock, with optional captions")
	h.advance(2.47)
	check(h._rain.volume_db < -22. and h._lens.get_shader_parameter("recollection")>.9, "rain subsides under the memory")
	if heard:
		check(h._steps.stream.resource_path.ends_with("enemy_pivot_01.ogg"),"the heel turns only for the cellar witness")
	h.advance(1.51)
	check(h._steps.stream.resource_path.ends_with("home_drop.ogg") and not h._forward.visible,"the footsteps resolve into drops")
	h.advance(1.44)
	check(h._rain.volume_db == -13. and h.spoken==("boots" if heard else "ticks"), "the voice follows the sound, rain returns")
	h.advance(5.2)
	h.choose()
	check(h.part==S.DESKS and not h._rain.playing and not h._steps.playing,"no rain or steps over the classroom")


func _run() -> void:
	guard.begin("Echo")
	var original := GameState.save_path
	var profile := "user://echo_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	GameState.save_path = profile
	GameState.load_progress()
	var captions := GameState.flag("sound_captions")
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/dawn.json"))
	for key in ["column","dawn"]:
		var clip := load(Home.AUDIO+"home_"+key+".ogg") as AudioStream
		check(lines.has(key) and clip.get_length()>1. and clip.get_length()<3.5,"voice at dawn "+key)
	for later in [true,false]:
		GameState.memories.assign([GameState.BREAD_SHARED,GameState.RETURN_SEEN,"leaf_quiet"])
		GameState.last_scouted.assign(["Trucks"])
		var ep := Ending.instantiate()
		add_child(ep)
		await get_tree().process_frame
		var saved := FileAccess.get_file_as_string(profile)
		ep._table.cup_finished = true
		ep._table.finish()
		check(ep._courier!=null and not ep._reported,"courier arrives before the account closes")
		ep._courier.completed = true
		ep._courier.finish()
		ep._camp.plot = 1
		ep._camp.planted = true
		ep._camp.next_letter = true
		ep._camp.finish()
		check(ep._camp==null and ep._then_letter and ep._story.is_running() and ep._line.visible,"finish October before opening the letter")
		check(ep._is_archive_help(ep.lines.back()) and not ep._is_archive_help(ep.lines[1]), "keep help in the reader, outside the narrative")
		var october: Tween = ep._story
		if later:
			var key := InputEventAction.new()
			key.action = &"interact"
			key.pressed = true
			ep._unhandled_input(key)
		else:
			october.custom_step(200.)
		await get_tree().process_frame
		check(ep._reported and not ep._then_letter and not october.is_running() and not ep._line.visible,"skip and normal finish both close the account")
		check(ep._camp.letter_plot==1 and ep._camp.words.where.contains("В Е С Н А"),"the October seeds sprout in spring in the selected plot")
		if later:
			ep._camp.next_reply = true
			ep._camp.finish()
			check(ep._camp.write_reply and ep._camp.words.where.contains("В Е С Н А"), "answer later the same spring day")
			ep._camp.next_years = true
		ep._camp.finish()
		check(ep._home!=null and ep._years==null and not ep._ended,"liberation before the reunion")
		var h: Home = ep._home
		h.set_process(false)
		# Jumping straight to the night requires the continuous reading.
		# The walking version starts with an earlier cart scene (check_return80).
		h.advance(1.5)
		h._short.pressed.emit()
		check(not h.extended,"short reading before the night")
		h._begin(S.PATHWAY)
		h.advance(2.4)
		check(h.spoken=="share","remembers what the woman did only if the gesture was seen")
		for heard in [false,true]:
			_listen(h,heard,later)
		h.finish()
		if later:
			check(ep._years!=null and ep._visited,"later life follows the return")
			ep._years.finish()
		check(ep._ended and ep._summary.visible and ep._story==october and not ep._line.visible,"no return to 1942 after either ending")
		ep._reread.pressed.emit()
		check(ep._line.visible and ep._page==0 and ep._advance.visible,"manual reader still opens")
		check(FileAccess.get_file_as_string(profile)==saved,"no progress writes after the report")
		ep.queue_free()
		await get_tree().process_frame
	GameState.settings["sound_captions"] = captions
	GameState.save_path = original
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(profile+suffix):
			DirAccess.remove_absolute(profile+suffix)
	guard.end("Echo")
	guard.finish(passes,failures)
