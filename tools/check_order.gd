extends "res://tools/check_sealed.gd"
## Radio, order, table. The film cuts past the initial unloading, the road
## and the return to camp. Only delivery is staged, never hearing or reading.
const Post := preload("res://src/rendering/depot_signal.gd")
const Report := preload("res://src/scenes/epilogue/report.gd")
const SHOTS := {39:"radio",153:"signal",232:"gate",356:"desk",406:"bill",481:"pair",
		568:"number",667:"saw",745:"whole",795:"mask",923:"eyes",994:"away",1086:"table",
		1164:"bridge",1224:"hint",1272:"mill",1325:"drive",1450:"route",1521:"cup"}
var _post: Post


func _test_name() -> String:
	return "ORDER"


func _shot(t: float) -> void:
	var face := FACE-OFFICE
	if t<9.0:
		_lens.global_position = Vector3(8.95,1.58,-70.42)
		_lens.look_at(Post.Cases.dial(_post.crate)+Vector3.UP*0.15)
		_lens.fov = 34.0-10.0*smoothstep(0,7,t)
		_lens.reset_physics_interpolation()
	elif t<12.5:
		var s := smoothstep(9.8,12.5,t)
		_frame(Vector3(-1.26+0.12*s,1.31,0.12),Vector3(-0.2,1.14-0.253*s,-0.05),59-15*s)
	elif t<15.5:
		_frame(Vector3(-0.84,1.446,0.217-0.027*(t-12.5)),Vector3(-0.430,0.820,0.133),29)
	elif t<18:
		_frame(Vector3(-0.79,1.32,-0.21+0.078*(t-15.5)),Vector3(-0.44,0.81,-0.038),46)
	elif t<20.8:
		_frame(Vector3(-0.58,1.268,0.154-0.017*(t-18)),Vector3(-0.379,0.853,0.133),27)
	elif t<23.9:
		_frame(Vector3(-0.603,1.081,0.162-0.014*(t-20.8)),Vector3(-0.475,0.794,0.133),29)
	elif t<26:
		_frame(Vector3(-0.64,1.75,0.11-0.062*(t-23.9)),Vector3(-0.333,0.79,0),42)
	elif t<29.4:
		_frame(Vector3(-0.49,1.25,0.42-0.048*(t-26)),Vector3(0.28,0.865,0.45),34)
	elif t<33.7:
		_frame(Vector3(-0.18+0.052*(t-29.4),1.24,0.13),Vector3(1.3,1.65,0),47)
	else:
		_frame(Vector3(0.32,1.551,-0.129+0.06*(t-33.7)),face,36)


func _press(target: Node, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	if target is Interrogation:
		target._unhandled_input(event)
	else:
		target._input(event)


func _play(walk: bool) -> void:
	GameState.start_fresh(2)
	var scene := _enter()
	var boy := scene.get_node("Player") as Player
	var it := scene.get_node("Interrogation") as Interrogation
	var weather := scene.get_node("FieldScenery/GarrisonWeather")
	var bay: Node = weather.detail.delivery
	for i in 12:
		await get_tree().physics_frame
	scene._apply_options(PackedStringArray(["--garrison","--pos=8.95,0.04,-70.42","--look=12.8,2.25,-73.72"]))
	scene.remember_place("Garrison")
	weather.sample(52.2)
	if not walk:
		_post = weather.detail.post
		_lens = Camera3D.new()
		scene.add_child(_lens)
		_lens.near = 0.018
		_lens.make_current()
	bay.started = true
	bay.clock = Post.START+23.5
	weather.detail.receipt.clock = weather.detail.receipt.FINISH
	var marks := {"q_from":15.5,"q_why":19.75,"q_pass":24.2,"q_name":28.37,"q_again":32.35}
	var hz := Engine.physics_ticks_per_second
	var views := OS.get_cmdline_user_args().has("--stills")
	var table: Report
	print("WALK START " if walk else "TAKE START ",Engine.get_process_frames())
	for tick in 52*hz:
		await get_tree().physics_frame
		_time = float(tick)/hz
		var t := _time
		if tick == 4*hz:
			_check(not scene.heard_seven, "a number is not a full message")
		if tick == 9*hz:
			_check(scene.heard_seven and not scene.scouted.has("Seven"), "heard both fragments without reading the plate")
			scene.dispatch_delivered = true
			scene._begin_interrogation(0.15,true)
			_check(it.waybill.active and not it.packet.active, "the waybill is independent of the courier")
			if not walk:
				it._ui.hide()
				_lens.make_current()
		if t < 35 and it.running:
			var gaze := smoothstep(11.13,12.46,t)*(1.0-smoothstep(16.2,17.92,t))
			gaze += smoothstep(19.25,20.67,t)*(1.0-smoothstep(22.62,24.07,t))
			boy.look_towards(FACE.lerp(it.waybill.global_position,gaze))
			if it.accepting_answers():
				var id: String = it.questions()[it.q_index].id
				var left: float = marks.get(id,0.0)-t
				if it.selected < CHOICES[id] and left < 1.1 - it.selected*0.35:
					_press(it, &"ui_down")
				if left <= 0.0:
					_press(it, &"interact")
		if tick == 14*hz:
			_check(it.order_note=="Route" and it._memory.visible and not it.recognized,"read the order from the stool")
		if tick == 35*hz:
			_check(not it.running and it.is_revealed and it.outcomes.size()==5 and
					scene.scouted.has("Route") and not scene.scouted.has("Waybill"),"successful release")
			table = Report.new()
			table.copy = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/epilogue.json")).table
			table.observations = scene.scouted.duplicate()
			_lens = null
			scene.queue_free()
			var layer := CanvasLayer.new()
			layer.layer = 30
			add_child(layer)
			layer.add_child(table)
			_check(table.route_pending() and not table._cup.visible,"commander asks for the route")
		if tick == 37*hz:
			_press(table, &"ui_right")
		if tick == 39*hz:
			_press(table, &"interact")
			_check(table.route_pending() and not table.route_solved, "the bridge is not enough")
		if tick == 42*hz:
			_press(table, &"ui_right")
		if tick == 44*hz:
			_press(table, &"interact")
			_check(table.route_solved and table._cup.visible,"sent to the sawmill")
		if tick == 49*hz:
			table.take_cup()
		if views and tick%2 == 0 and SHOTS.has(tick/2):
			_save = SHOTS[tick/2]
	print("WALK END " if walk else "TAKE END ",Engine.get_process_frames()-1)
	_check(table.drinking and table.route_solved, "finished report")
	table.queue_free()


func _read(it: Interrogation) -> void:
	var boy := Stealth.player as Player
	boy.look_towards(it.waybill.global_position)
	it.waybill._physics_process(it.waybill.dwell+0.001)


func _finish_interview(it: Interrogation) -> void:
	for i in 8:
		it._next_question()
		if not it.accepting_answers():
			return
		it.answer(CHOICES[it.questions()[it.q_index].id])


func _legible(count: int) -> bool:
	var edge := 200.0
	var lines := 0
	for label: Label in PauseMenu._recall._content.get_children():
		if label.position.x<1100 or label.position.y<=200:
			continue
		if label.position.y<edge:
			return false
		edge = label.position.y + label.get_minimum_size().y + 2.0
		lines += 1
	return lines == 2*count and edge < 756.0


func _routes() -> void:
	var level := _fixture(false,false)
	var it := level.get_node("Interrogation") as Interrogation
	_check(not it.waybill.active and level.opened_dispatch==null,"no desk before delivery")
	level.free()
	level = _fixture(true,true,"pass_b")
	_check(not level.interrogation.waybill.active, "rejected pass")
	level.free()
	for heard in [false,true]:
		level = _fixture(false)
		level.heard_seven = heard
		level.remember_place("Checkpoint")
		level.free()
		level = _resume_disk()
		it = level.interrogation
		var desk := level.get_node("Layout/Office/OpenedDispatch")
		var boy := level.get_node("Player") as Player
		var expected := "Route" if heard else "Waybill"
		_check(it.waybill.active and not it.packet.active and it.order_note.is_empty(),"unread, no courier")
		_check(it.details().size()==3 and level.scout_targets().size()==3,"separate from orders and comfort")
		for part in [FACE,desk.focus(),it.typewriter.global_position,it.details()[0].global_position]:
			boy.look_towards(part)
			it.waybill._physics_process(2.0)
			_check(it.waybill.held==0 and it.order_note.is_empty(), "other detail "+str(part))
		it._next_question()
		boy.look_towards(it.waybill.global_position)
		it.waybill._physics_process(0.7)
		_check(it.waybill.looking and it.order_note.is_empty(),"a glance is too short")
		_read(it)
		_check(it.order_note==expected and it._memory.visible and it.waybill.done and not it.waybill.active,expected+" only")
		_check(it._breath==2.0 and it.illusion==1.0 and it._first_detail.is_empty()
				and it.recall().size()==1 and level.scouted.is_empty(),"only in this attempt")
		_check(not level._story_state().scouted.has(expected) and not GameState.run.story.scouted.has(expected),
				"no early checkpoint")
		it._process(0.8)
		var rest := it._breath
		it._on_waybill(it.waybill)
		_check(rest==it._breath and it.order_note==expected, "no repeat")
		it.answer(0)
		_finish_interview(it)
		_check(level.scouted==[expected] and level.interview_note=="" and level._end_card_text().contains("0 из 3"),
				"no invented orders or testimony")
		level.free()
		level = _resume_disk()
		_check(level.scouted==[expected] and not level.interrogation.waybill.active, "released on disk "+expected)
		level.free()

	level = _fixture(true)
	level.heard_seven = true
	level.scouted.assign(["Trucks","Drums","GunNest","Radio","Seven","Dispatch"])
	level.remember_place("Checkpoint")
	level.free()
	level = _resume_disk()
	it = level.interrogation
	_read(it)
	_check(it.order_note=="Route" and it.packet.active and not it.recognized,"paper does not activate the seal")
	_fix(it)
	_check(it.recognized and it.order_note=="Route", "recognise either first")
	it._next_question()
	it.suspicion = 0.9
	it.answer(-1)
	_check(it.suspicion==1.0 and not level.scouted.has("Route"),"no route on failure")
	level.free()
	level = _resume_disk()
	it = level.interrogation
	_check(it.order_note=="" and not it._memory.visible and it.waybill.active and it.packet.active,
			"retry must read again")
	_fix(it)
	_read(it)
	_finish_interview(it)
	_check(level.interview_note=="seal_kept" and level.scouted.size()==7 and level.scouted.has("Route"),
			"receipt, route and all the earlier observations coexist")
	level.free()
	level = _resume_disk()
	PauseMenu.open()
	PauseMenu._recall_button.pressed.emit()
	await get_tree().process_frame
	_check(_legible(7) and level._end_card_text().contains("3 из 3"), "seven rows, three tasks")
	PauseMenu.close()
	level.free()
