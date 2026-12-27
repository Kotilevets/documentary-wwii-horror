extends Node
## Exercise the same entry points as a live ending, a replay and the album.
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


func _finish_step(h: Home, bird := false) -> void:
	for i in 55:
		if h._forward.visible:
			break
		h.advance(.3)
	check(h._forward.visible,"can advance "+str(h.part))
	if bird:
		h._other.grab_focus()
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	h._input(press)


func _read(h: Home, bird: bool) -> void:
	h.set_process(false)
	h.choose()
	check(h.part==S.DATE and h.words.city.contains("17 сентября") and h.words.village.contains("20 сентября"),"two places and dates, cannot double press")
	h.advance(1.5)
	check(h._short.visible,"compact reading available")
	h._short.pressed.emit()
	h.advance(3.4)
	check(h.part==S.FLIGHT and h.world.flight.craft.size()==5 and not h.world.yard.visible,"separate illustration of Sanniki")
	var fifth: Node3D = h.world.flight.craft[4]
	var first := fifth.position
	h.advance(4.)
	check(fifth.position.z>first.z and h._brief.text==h.words.wings,"fifth aircraft turns back")
	_finish_step(h)
	h.advance(.95)
	check(h.spoken==("fire" if bird else "here") and h.world.yard.visible and not h.world.school.visible,"fire from the sealed run")
	_finish_step(h)
	h.advance(2.4)
	check(h.spoken==("forest" if bird else "mother"),"the girl in the forest only if heard")
	_finish_step(h)
	h.advance(3.)
	check(h._other.visible and h._forward.visible and not h._forward.get_rect().intersects(h._other.get_rect()),"two distinct marks")
	_finish_step(h,bird)
	h.advance(1.33)
	var mark := h.world.board
	check(mark._grip.visible and mark._strokes.front().visible and not mark._strokes.back().visible,"the mark is written in order")
	h.advance(2.)
	check(h.spoken==("nest" if bird else "name") and mark._strokes.back().visible and not mark._grip.visible,"name or crooked birdhouse")
	_finish_step(h)
	_finish_step(h)
	check(h.part==S.BOARDS,"start the roof")
	var old := h.world.shelter._loose[2].transform
	h.advance(1.4)
	check(h.world.shelter._loose[2].transform==old and h.world.shelter._loose[0].transform!=old,"the last plank is still at the entrance")
	h.advance(1.77)
	check(h.part==S.NIGHT and h.world.shelter._loose[2].transform!=old,"the roof is complete before night")
	h.advance(2.45)
	check(h.spoken==("salt" if bird else "warm"),"cloth only if taken")
	_finish_step(h)
	h.advance(1.27)
	check(h.world.school.visible and not h.world.yard.visible and h.spoken=="school","autumn classroom")
	_finish_step(h)
	h.advance(.7)
	check(h.spoken==("told" if bird else "bench"),"answer about the boys in the last successful interview")
	h.advance(5.62)
	check(h.spoken=="call" and not h._forward.visible,"roll call waits")
	_finish_step(h)
	h.advance(.76)
	check(h.spoken=="answer","Kolya answers for himself")
	_finish_step(h)
	_finish_step(h)
	h.advance(3.62)
	check(h.spoken==("bird" if bird else "end") and h.world.notebook._strokes.back().visible,"the mark returns on the desk")
	_finish_step(h)
	check(h.words.cards.size()==6,"six witness pages")
	for i in h.words.cards.size():
		await get_tree().process_frame
		check(h.part==S.LIVES+i and h._name.text==h.words.cards[i][0] and h._body.get_rect().end.y<=h._card.size.y and not h._voice.playing,"documentary page fits "+str(i))
		if i==0:
			h._open.pressed.emit()
			var arc := h._journal
			check(arc._epilogue_notes and arc._road_ids.size()==9 and get_tree().paused,"sources without collectibles")
			var at := h.age
			for id in arc._road_ids:
				await get_tree().process_frame
				await get_tree().process_frame
				var doc := ArchiveDB.get_document(id)
				check(arc._road_copy.get_parsed_text().contains(doc.title.ru)
						and arc._road_copy.get_content_height()<=arc._road_copy.size.y+2.
						and doc.sources[0].url.begins_with("https://"),"source fits "+id)
				arc._road_step(1)
			arc._road_button.pressed.emit()
			check(arc._road_ids.size()==4 and not arc._epilogue_notes,"return to road")
			arc._epilogue_button.pressed.emit()
			check(arc._road_ids.size()==9 and arc._epilogue_notes,"reopen epilogue sources")
			arc.close()
			check(not get_tree().paused and h.age==at,"resume the same page")
		_finish_step(h)
	check(h.ended,"closes after last page")


func _run() -> void:
	guard.begin("Homecoming")
	var original := GameState.save_path
	var profile := "user://home_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	GameState.save_path = profile
	GameState.load_progress()
	GameState.memories.assign([GameState.FIRE_SEEN, GameState.FOREST_VOICES, "salt_cloth","leaf_told"])
	GameState.last_scouted.assign(["Trucks"])
	var ep := Ending.instantiate()
	add_child(ep)
	await get_tree().process_frame
	var saved := FileAccess.get_file_as_string(profile)
	ep._table.finish()
	check(ep._story.is_running() and GameState.finished and saved.length()>0,"report and original account")
	ep._story.custom_step(200.)
	await get_tree().process_frame
	check(ep._home!=null and not ep._ended and not ep._summary.visible,"timed account leads to September")
	if ep._home:
		await _read(ep._home,true)
	check(ep._ended and ep._summary.visible and ep._again.visible and ep._to_archive.visible,"summary can replay with empty satchel")
	ep._again.pressed.emit()
	if ep._home:
		ep._home.finish()
	check(ep._summary.visible and ep._again.has_focus(),"skip returns to summary")
	ep.queue_free()
	await get_tree().process_frame
	GameState.load_progress()
	var sealed := GameState.last_epilogue.duplicate(true)
	check(sealed.memories.has("leaf_told"),"sealed facts reloaded")
	var reader := Ending.instantiate()
	reader.replay_facts = {"memories":[],"scouted":[],"album":[]}
	add_child(reader)
	reader._home_button.pressed.emit()
	check(reader._home.memories.is_empty() and not reader._advance.visible,"legacy reader ignores later choices")
	await _read(reader._home,false)
	check(reader._home_button.has_focus() and reader._page==0,"replay returns to same page")
	reader._home_button.pressed.emit()
	var h: Home = reader._home
	for key in ["leaf_kept","leaf_quiet"]:
		h.memories.assign([key])
		h._begin(S.ROLL)
		h.advance(.75)
		check(h.spoken==("boys" if key=="leaf_kept" else "quiet"),"other answers "+key)
	h.memories.assign([GameState.RETURN_SEEN])
	h._begin(S.GATE)
	h.advance(1.)
	check(h.spoken=="hide","cellar without fire")
	var sounds := true
	for key in h.words.speech.keys()+["air","scratch","boards","rain","nib"]:
		var clip := load(Home.AUDIO+"home_"+key+".ogg") as AudioStream
		sounds = sounds and clip!=null and clip.get_length()>.3
	check(sounds,"all lines and effects exist")
	h.finish()
	reader.queue_free()
	for i in 12:
		await get_tree().process_frame
		OS.delay_msec(12)
	check(GameState.last_epilogue==sealed and FileAccess.get_file_as_string(profile)==saved,"reading never writes the campaign")
	GameState.save_path = original
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(profile+suffix):
			DirAccess.remove_absolute(profile+suffix)
	guard.end("Homecoming")
	guard.finish(passes,failures)
