extends Node
## First evening at the village, in the player's own camera. Run with
## --fixed-fps 30 res://tools/check_village69.tscn
## For a film add --write-movie <dir>/frame.avi --disable-render-loop
## before the scene path, then -- --offscreen --stills --historical after it.
const Village := preload("res://src/scenes/act1_village/act1_village.tscn")
const Hider := preload("res://tests/act1_hider.gd")
const B := InvasionSequence.Beat
const WEST := Vector3(-38.6,3.54,-5.45)
const SECOND := Vector3(-33.9,3.34,1.3)
const DOOR := Vector3(1.48,1.21,3.55)
const AT_WINDOW := Vector3(-2.07,0.,6.19)
const THRESHOLD := Vector3(1.49,0.,3.84)
@onready var guard = $RunGuard
var passes := 0
var failures := 0
var boy := Hider.new()
var _offscreen := false
var _historical := false
var _dir := ""
var _shot := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	if guard.first_start():
		_run.call_deferred()


func _process(delta: float) -> void:
	if _offscreen:
		RenderingServer.force_draw(false,delta)


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ",label)


func _mark(tag: String) -> void:
	if boy.failed != "":
		return
	print("MARK ",tag," ",Engine.get_process_frames())
	if _dir != "":
		_shot = tag


func _capture() -> void:
	if _shot != "":
		var image := get_viewport().get_texture().get_image()
		check(image.save_png(_dir.path_join(_shot+".png"))==OK,"saved "+_shot)
		_shot = ""


func _run() -> void:
	guard.begin("Act I / village")
	var saved := GameState.save_path
	var profile := "user://village69_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	GameState.save_path = profile
	GameState.load_progress()
	GameState.settings["graphics_quality"] = 1
	GameState.settings["act1_hints"] = false
	GameState.settings["sound_captions"] = true
	var args := OS.get_cmdline_user_args()
	_historical = args.has("--historical")
	if not Engine.get_write_movie_path().is_empty() and DisplayServer.get_name()!="headless":
		_offscreen = args.has("--offscreen")
		if args.has("--stills"):
			_dir = Engine.get_write_movie_path().get_base_dir()
			RenderingServer.frame_post_draw.connect(_capture)
	LevelBase._checkpoint = {}
	LevelBase._resume_after_intro = false
	LevelBase._retry_opening = false
	seed(6903)
	var lv := Village.instantiate()
	lv.next_level = ""
	lv.process_mode = Node.PROCESS_MODE_PAUSABLE
	print("TAKE START ",Engine.get_process_frames())
	add_child(lv)
	boy.setup(lv,Hider.Breath.CAREFUL)
	boy.seq.beat_changed.connect(_beat)
	await _evening()
	if boy.failed=="" and not failures:
		await _warning()
	if boy.failed=="" and not failures:
		await _search()
	if boy.failed=="" and not failures:
		await _outside()
	check(boy.failed=="" and not lv._ending,"survived the opening "+boy.failed)
	print("TAKE END ",Engine.get_process_frames()-1)
	boy.teardown()
	Input.action_release("lean")
	if boy.player.archive_ui.is_open:
		boy.player.archive_ui.close()
	get_tree().paused = false
	lv.queue_free()
	for i in 6:
		await get_tree().process_frame
	# Sfx may parent one-shot players to the current scene, i.e. the
	# runner. Let the mixer release those before the tree disappears.
	for source in find_children("*","AudioStreamPlayer3D",true,false):
		source.stop()
		source.queue_free()
	var drain_until := Time.get_ticks_msec()+500
	while Time.get_ticks_msec()<drain_until:
		await get_tree().process_frame
		OS.delay_msec(8)
	GameState.save_path = saved
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(profile+suffix):
			DirAccess.remove_absolute(profile+suffix)
	guard.end("Act I / village")
	print("VILLAGE failures ",failures+guard.errors())
	guard.finish(passes,failures)


func _beat(beat: InvasionSequence.Beat) -> void:
	print("PART ",B.keys()[beat]," ",Engine.get_process_frames())


# Turn towards a point by the shorter arc.
func _face(target: Vector3, seconds: float) -> void:
	var p := boy.player
	var initial := Vector2(p.rotation.y,p.head.rotation.x)
	var d := target-p.head.global_position
	var yaw := atan2(-d.x,-d.z)
	var pitch := atan2(d.y,Vector2(d.x,d.z).length())
	var n := maxi(1,roundi(seconds/Hider.frame_time()))
	for i in n:
		if boy.failed!="":
			return
		var u := smoothstep(.0,1.,float(i+1)/n)
		var rot := Vector3(lerpf(initial.y,pitch,u),lerp_angle(initial.x,yaw,u),.0)
		p.look_towards(p.head.global_position-Basis.from_euler(rot).z)
		await boy._frame()


func _step(target: Vector3, low: bool) -> void:
	if boy.failed!="":
		return
	if low:
		Input.action_press("crouch")
	else:
		Input.action_release("crouch")
	var d := target-boy.player.global_position
	await _face(boy.player.head.global_position+Vector3(d.x,-.045,d.z),.74)
	await boy.walk(target,low)
	await boy.seconds(.23)


func _evening() -> void:
	var lv := boy.level
	await boy.seconds(2.4)
	_mark("title")
	await _face(Vector3(-1.39,1.18,7.23),2.3)
	_mark("lamp")
	await _face(lv.get_node("IzbaClock").global_position,1.8)
	_mark("clock")
	await boy.seconds(.8)
	await _step(Vector3(-1.35,0.,6.3),false)
	var note := lv.get_node("IzbaA/RegistrationNotice") as Pickup
	var id := note.item.document_id
	await _face(note.global_position,1.34)
	_mark("paper")
	await boy.seconds(.67)
	await boy._press_event("interact")
	var reader := boy.player.archive_ui
	check(reader.is_open and reader.current_document==id and get_tree().paused,"take the notice from the table")
	if not reader.is_open:
		return
	var before := boy.seq._timer
	for i in 126:
		if i==46:
			_mark("notice")
		await get_tree().process_frame
	await boy._press_event("ui_right")
	check(reader._tabs.current_tab==1,"read the archival context")
	if _historical:
		check(reader._note_text.get_parsed_text().contains("Глинн"),"Glinnoe appears in the archival context")
	for i in 225:
		if i==64:
			_mark("archive")
		await get_tree().process_frame
	check(before==boy.seq._timer,"the evening waits for the reader")
	await boy._press_event("interact")
	check(not reader.is_open and not get_tree().paused,"put away the notice")
	if reader.is_open:
		return
	# Hider respects Flicker's wall-clock interval, even in a fast fixed-fps
	# simulation. Don't consume thousands of idle headless frames waiting.
	if DisplayServer.get_name()=="headless" and not Flicker.swap_ready():
		OS.delay_msec(ceili(Flicker.SWAP_GAP*1000.))
	var bread := lv.get_node("IzbaA/Bread") as Pickup
	await _face(bread.global_position,.72)
	_mark("bread")
	if not await boy.take(bread):
		return
	await _face(WEST,1.48)
	_mark("room")
	await _step(AT_WINDOW,false)
	await _face(WEST,1.05)
	await boy.seconds(maxf(.0,boy.seq._timer-5.0))
	_mark("west")
	await _face(SECOND,2.58)
	_mark("distant")
	check(boy.seq.beat==B.PROLOGUE,"reach the western window before the flare")
	if _historical:
		check(boy.level.get("saw_fire")==true,"see the fire in the west")


func _warning() -> void:
	if not await boy.wait_until(func():return boy.seq.beat==B.INVASION,10.,"flare"):
		return
	await boy.seconds(.42)
	_mark("flare")
	await _face(Vector3(-1.5,1.48,3.5),1.3)
	await _step(Vector3(-1.52,0.,4.51),false)
	await _face(Vector3(-1.5,1.42,3.5),.72)
	_mark("north")
	await boy.seconds(1.02)
	await _face(DOOR,1.72)
	_mark("approach")
	if not await boy.wait_until(func():return boy.seq.beat==B.KNOCK,30.,"knock"):
		return
	await boy.seconds(.44)
	_mark("knock")
	await _step(Vector3(-.6,.0,6.42),true)
	await _face(DOOR,.77)
	_mark("door")
	var hatch := boy.level.get_node("IzbaA/CellarHatch") as HideSpot
	await _face(hatch.global_position+Vector3.UP*.1,.89)
	_mark("hatch")
	await boy.seconds(.44)
	if not await boy.hide_in(hatch):
		return
	check(boy.hid_at==B.KNOCK and boy.player.current_hide_spot==hatch,"hide before the door gives way")
	await boy.seconds(.7)
	_mark("cellar")


func _search() -> void:
	if not await boy.wait_until(func():return boy.seq.beat==B.SEARCH,16.,"search"):
		return
	await boy.seconds(.29)
	_mark("kick")
	Input.action_press("lean")
	await boy.seconds(2.68)
	_mark("boots")
	await boy.seconds(2.52)
	_mark("torch")
	await boy.seconds(2.43)
	_mark("floor")
	if not await boy.wait_until(func():return boy.seq.beat==B.LEAVE,45.,"departure"):
		return
	await boy.seconds(1.69)
	_mark("leave")
	Input.action_release("lean")
	if not await boy.wait_until(func():return boy.seq.beat==B.LINGER,25.,"false departure"):
		return
	await boy.seconds(3.21)
	_mark("linger")
	check(boy.player.is_hidden,"wait in the cellar when the steps stop")
	if not await boy.wait_until(func():return boy.seq.beat==B.RETURN,20.,"return"):
		return
	Input.action_press("lean")
	await boy.seconds(3.05)
	_mark("again")
	if not await boy.wait_until(func():return boy.seq._leg==InvasionSequence.Leg.LOOK,18.,"second search"):
		return
	await boy.seconds(.63)
	_mark("return")
	await boy.seconds(1.67)
	_mark("watch")
	await boy.seconds(1.53)
	_mark("guard")
	if not await boy.wait_until(func():return boy.seq.beat==B.ESCAPE,22.,"escape"):
		return
	Input.action_release("lean")
	check(boy.level.saw_return and boy.player.is_hidden,"see the soldier's return through the boards")
	var story: Dictionary = GameState.run.get("story",{})
	check(story.get("saw_return",false),"the first checkpoint records the second search")
	if _historical:
		check(story.get("saw_fire",false),"the first checkpoint records the fire")
	check(boy.held>0. and boy.sounds.has("sip") and boy.heard.is_empty(),"hold breath and breathe with the heart")
	check(boy.beats==[B.PROLOGUE,B.INVASION,B.KNOCK,B.SEARCH,B.LEAVE,B.LINGER,B.RETURN,B.ESCAPE],"all eight beats")
	print("Breath ",boy.held,"s, quiet breaths ",boy.sounds.count("sip"),", heard ",boy.heard)


func _outside() -> void:
	if not await boy.wait_until(func():return not Input.is_action_pressed("hold_breath"),14.,"let go"):
		return
	await boy.seconds(.6)
	await boy._press_event("interact")
	check(not boy.player.is_hidden,"lift the lid after the second departure")
	if boy.player.is_hidden:
		return
	await _face(WEST,.96)
	await _step(AT_WINDOW,false)
	await _face(WEST.lerp(SECOND,.5),.79)
	_mark("after")
	await boy.seconds(2.02)
	await _face(DOOR,1.87)
	_mark("empty")
	await _step(Vector3(1.47,0.,5.16),true)
	await _face(Vector3(1.48,1.11,1.34),.75)
	_mark("yard")
	await _step(THRESHOLD,true)
	_mark("threshold")
	await _step(Vector3(1.5,0.,2.83),true)
	await _face(Vector3(-3.1,1.06,-2.36),1.2)
	_mark("outside")
	await boy.seconds(1.37)
	check(boy.player.global_position.z<3.45 and not boy.player.is_hidden,"out through the doorway")
