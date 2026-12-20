extends "res://tools/check_release.gd"
## With --walk, use the boy's real view, guided gaze and a timed admission.
## With --roll, stage close-ups of the alternative answer. Both play through
## the normal queue and typewriter. No options runs the checkpoint tests.
const VIEWS := {83:"intro",143:"slide",212:"valise",302:"wax",376:"receipt",456:"bill",
		539:"desk",632:"mask",706:"machine",791:"fault",841:"shed",901:"eyes",994:"exit"}
const OFFICE := Vector3(80,0,-60)
const FACE := Vector3(81.3,1.63,-60)
const CHOICES := {"q_from":0, "q_seal":0, "q_witness":0, "q_why":1, "q_pass":2, "q_name":0, "q_again":1}
var _offscreen := false
var _lens: Camera3D
var _stamp: Vector3
var _time := 0.0
var _save := ""


func _test_name() -> String:
	return "SEALED"


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_offscreen = args.has("--offscreen")
	process_priority = 200
	var walk := args.has("--walk")
	GameState.settings["graphics_quality"] = 1
	GameState.settings["act1_hints"] = walk
	GameState.settings["sound_captions"] = walk
	GameState.apply_settings()
	if walk or args.has("--roll") or args.has("--stills"):
		await _play(walk)
	else:
		await _routes()
	await get_tree().create_timer(3.2,true,false,true).timeout
	if DisplayServer.get_name() == "headless":
		# The dummy mixer uses wall time even during accelerated playback.
		var stop := Time.get_ticks_msec()+4500
		while Time.get_ticks_msec() < stop:
			OS.delay_msec(10)
			await get_tree().process_frame
	print(_test_name(), " WALK failures " if walk else " failures ", failures)
	get_tree().quit(1 if failures else 0)


func _process(delta: float) -> void:
	if _lens != null:
		_shot(_time)
	if _offscreen:
		RenderingServer.force_draw(false, delta)
	if _save != "":
		var movie := Engine.get_write_movie_path()
		var frame := get_viewport().get_texture().get_image()
		_check(frame.save_png(movie.get_base_dir().path_join(_save+".png")) == OK, "saved "+_save)
		_save = ""


func _frame(eye: Vector3, aim: Vector3, field: float) -> void:
	_lens.global_position = OFFICE + eye
	_lens.look_at(OFFICE + aim)
	_lens.fov = field
	_lens.reset_physics_interpolation()


func _shot(t: float) -> void:
	var face := FACE - OFFICE
	if t < 4:
		var s := smoothstep(0.5,4,t)
		_frame(Vector3(-1.35+0.12*s,1.23,0.07), Vector3(0.01,1.32-0.166*s,-0.05), 62-7*s)
	elif t < 6:
		_frame(Vector3(-1.17,1.41,0.216-0.048*(t-4)), Vector3(-0.251,0.881,-0.078),39)
	elif t < 8.7:
		_frame(Vector3(-0.81,1.16,-0.10+0.035*(t-6)),Vector3(-0.297,0.912,-0.182),43)
	elif t < 11.6:
		_frame(Vector3(-0.637,1.041,-0.21+0.017*(t-8.7)),_stamp,33)
	elif t < 13.9:
		_frame(Vector3(-0.81,1.35,-0.23+0.041*(t-11.6)),Vector3(-0.44,0.785,-0.186),32)
	elif t < 16.9:
		_frame(Vector3(-0.84,1.446,0.253-0.022*(t-13.9)),Vector3(-0.376,0.82,0.168),29)
	elif t < 19:
		_frame(Vector3(-0.52,2.1,0.14-0.066*(t-16.9)),Vector3(-0.178,0.79,0),47)
	elif t < 22:
		_frame(Vector3(0.11+0.05*(t-19),1.43,-0.35),face+Vector3.UP*0.172,42)
	elif t < 25:
		_frame(Vector3(-0.48,1.25,0.40-0.055*(t-22)),Vector3(0.28,0.865,0.45),34)
	elif t < 29:
		_frame(Vector3(-0.17+0.061*(t-25),1.24,0.13),Vector3(1.3,1.65,0),47)
	elif t < 32:
		_frame(Vector3(0.39,1.573,-0.205+0.046*(t-29)),face,32)
	else:
		var s := smoothstep(32,35.6,t)
		_frame(Vector3(-1.14-0.16*s,1.26,-0.13),Vector3(0.1,1.10-0.133*s,0),54+7*s)


func _play(walk: bool) -> void:
	GameState.start_fresh(2)
	var scene := _enter()
	var boy := scene.get_node("Player") as Player
	var it := scene.get_node("Interrogation") as Interrogation
	for i in 12:
		await get_tree().physics_frame
	scene._apply_options(PackedStringArray(["--garrison"]))
	scene.scouted.append("Dispatch")
	scene.dispatch.done = true
	scene.dispatch_delivered = true
	scene._begin_interrogation(0.15,true)
	var desk := scene.get_node("Layout/Office/OpenedDispatch")
	_check(it.packet.active and it.details().size()==3 and scene.scout_targets().size()==3, "separate focus")
	_check(desk.find_children("*","CollisionObject3D",true,false).is_empty(), "visual props")
	if not walk:
		it._ui.hide()
		_stamp = desk.wax() - OFFICE
		_lens = Camera3D.new()
		scene.add_child(_lens)
		_lens.make_current()
		_lens.near = 0.018
	var marks := {"q_from":6.25,"q_seal":11.2,"q_witness":16.05,"q_why":20.33,
			"q_pass":24.73,"q_name":28.92,"q_again":33.21} if walk else {
			"q_from":8.44,"q_seal":14.52,"q_why":19.97,"q_pass":23.03,"q_name":27.0,"q_again":32.25}
	var hz := Engine.physics_ticks_per_second
	var views := OS.get_cmdline_user_args().has("--stills")
	var machine := it.typewriter.global_position
	var ids: Array[String] = []
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	for tick in (37 if walk else 36)*hz:
		await get_tree().physics_frame
		_time = float(tick)/hz
		var t := _time
		if it.running:
			var aim := FACE.lerp(it.packet.global_position, smoothstep(2.40,3.98,t)*(1.0-smoothstep(5.85,7.52,t)))
			if walk:
				aim = aim.lerp(it.packet.global_position,0.68*smoothstep(8.13,9.33,t)*(1.0-smoothstep(10.29,11.86,t)))
				aim = aim.lerp(machine,smoothstep(16.65,17.92,t)*(1.0-smoothstep(20.24,21.82,t)))
			boy.look_towards(aim)
		if tick == 2*hz:
			_check(not it.recognized and is_zero_approx(it.packet.held),"looking at the officer is not enough")
		if tick == 5*hz:
			_check(it.recognized and it.packet.done and not it.packet.active and it._first_detail=="",
					"the gaze recognises the seal, no automatic comfort")
		if it.accepting_answers():
			var id: String = it.questions()[it.q_index].id
			var pick: int = 1 if walk and id=="q_seal" else CHOICES.get(id,0)
			var remaining: float = marks.get(id,0.0)-t
			if walk and it.selected < pick and remaining < 1.12 - 0.35*it.selected:
				var press := InputEventAction.new()
				press.action = "ui_down"
				press.pressed = true
				it._unhandled_input(press)
			if remaining <= 0.0:
				ids.append(id)
				print("ANSWER ",id," ",t," ",it.suspicion," ",it.illusion)
				if walk:
					_check(it.selected==pick,"visible selection "+id)
				it.answer(it.selected if walk else pick)
		if views and tick%2 == 0 and VIEWS.has(tick/2):
			_save = VIEWS[tick/2]
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(ids.size()==(7 if walk else 6) and ids.count("q_seal")==1 and ids.has("q_witness")==walk, "follow-up "+str(ids))
	_check(scene.interview_note==("seal_admitted" if walk else "seal_kept") and it.is_revealed
			and not it.running and not it.packet.active, "released and remembered")
	_lens = null
	scene.queue_free()


func _fixture(seen: bool, delivered := true, pass_id := "pass_c") -> Node3D:
	GameState.start_fresh(2)
	var scene := _enter()
	scene._on_pass_chosen(pass_id)
	scene.dispatch_delivered = delivered
	if seen:
		scene.scouted.append("Dispatch")
	scene._begin_interrogation(0.15,true)
	return scene


func _fix(it: Interrogation) -> void:
	var boy := Stealth.player as Player
	boy.look_towards(it.packet.global_position)
	it.packet._physics_process(it.packet.dwell + 0.02)


func _fits() -> bool:
	var edge := {}
	var count := 0
	for label: Label in PauseMenu._recall._content.get_children():
		var x := label.position.x
		if x < 110 or label.position.y < 200:
			continue
		if label.position.y < edge.get(x,200):
			return false
		edge[x] = label.position.y + label.get_minimum_size().y + 2
		if edge[x] >= 756.0:
			return false
		count += 1
	return count == 16


func _routes() -> void:
	var level := _fixture(false,false)
	var it := level.get_node("Interrogation") as Interrogation
	_check(level.opened_dispatch == null and not it.packet.active,"nothing before the handover")
	level.free()
	level = _fixture(true,true,"pass_b")
	it = level.interrogation
	_check(level.opened_dispatch == null and not it.packet.active, "bad pass cannot confer knowledge")
	level.free()
	level = _fixture(false)
	level.free()
	level = _resume_disk()
	it = level.interrogation
	_check(level.dispatch_delivered and level.opened_dispatch != null and not it.packet.active, "unseen delivery survives a save")
	_fix(it)
	_check(not it.recognized and it.questions().size()==5, "no suggestion without a witness")
	level.free()
	for pick in [-1,0,1,2]:
		level = _fixture(true,false)
		it = level.interrogation
		it._next_question()
		it.answer(0)
		it._next_question()
		_fix(it)
		_check(it.recognized and it.questions().size()==5 and it.accepting_answers()
				and it._breath==2.0 and it._first_detail.is_empty(), "no interruption or free anchor")
		it.answer(0)
		it._next_question()
		_check(it.questions()[it.q_index].id=="q_work","keep the immediate clarification")
		it.answer(2)
		it._next_question()
		_check(it.questions()[it.q_index].id=="q_seal" and it.recall().back().reply=="","only the question appears")
		GameState.settings["untimed_interview"] = true
		it._process(99.0)
		it.answer(-1)
		GameState.settings["untimed_interview"] = false
		_check(it.accepting_answers() and it.time_left==10.0, "untimed mode")
		var before := it.suspicion
		if pick == -1:
			it._process(11.0)
		else:
			it.answer(pick)
		_check(is_equal_approx(it.suspicion,before+[-0.05,0.3,0.2,0.2][pick]), "suspicion on option "+str(pick))
		_check(it.questions().size()==(8 if pick==1 else 7) and it.testimony_id()=="","no early ending")
		if pick == 1:
			it._next_question()
			_check(it.questions()[it.q_index].id=="q_witness", "ask where he stood")
			it.answer(0)
		for index in [2,0,1]:
			it._next_question()
			it.answer(index)
		var expected := ["seal_kept","seal_admitted","quiet","quiet"][pick] as String
		_check(it.testimony_id()==expected and it.data==Interrogation.load_data(),"stable testimony "+expected)
		if pick == 1:
			PauseMenu.open()
			PauseMenu._recall_button.pressed.emit()
			await get_tree().process_frame
			_check(_fits(), "eight exchanges fit the pause screen")
			PauseMenu.close()
		it._release()
		level.free()
		level = _resume_disk()
		_check(level.interview_note==expected and not level.interrogation.packet.active
				and level.scouted==["Dispatch"], "saved answer without the radio or plate")
		level.free()
	level = _fixture(true)
	it = level.interrogation
	_fix(it)
	it._next_question()
	it.answer(0)
	it._next_question()
	it.suspicion = 0.8
	it.answer(1)
	_check(it.suspicion==1.0 and it.testimony_id()=="" and it.questions().size()==6, "no follow-up on arrest")
	level.free()
	level = _resume_disk()
	it = level.interrogation
	_check(it.running and it.packet.active and not it.recognized and it.recall().is_empty()
			and it.questions().size()==5, "retry keeps the street but forgets his words")
	for pick in [0,1,2,0,1]:
		it._next_question()
		it.answer(pick)
	_check(it.questions().size()==5 and it.testimony_id()=="", "unnoticed packet, ordinary interview")
	_fix(it)
	it._next_question()
	_check(it.accepting_answers() and it.questions()[it.q_index].id=="q_seal","late look at the seal")
	it.answer(0)
	it._next_question()
	_check(level.interview_note=="seal_kept" and not it.running, "last question resolved once")
	level.free()
