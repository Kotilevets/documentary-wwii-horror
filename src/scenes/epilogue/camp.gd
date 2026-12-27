extends "res://src/scenes/epilogue/dugout_view.gd"
## Listen in any order. Approaches are optional, and use the exact same
## traversable ground as a manual walk. No camp state enters the archive.
const Clearing := preload("res://src/rendering/camp_clearing.gd")
const Sounds := preload("res://src/rendering/camp_audio.gd")
enum Place { FAMILY, KITCHEN, TENT, SIGNALS, DOOR }
const STOPS := [Vector2(-.08,-2.91),Vector2(-2.87,-.68),Vector2(3.43,-1.76),
		Vector2(3.05,2.1),Vector2(0,4.93)]
const FACES := [Vector3(-.12,1.04,-4.91),Vector3(-5.69,1.26,-.66),Vector3(4.74,1.24,-4.21),
		Vector3(6.05,1.27,2.06),Vector3(0,1.14,6.18)]
const ROUTES := [[1,2,3,4,5,6,7,17],[8,9,10],[11,12,13],[14,15,16]]
const ENTRY := Vector2(0.,3.92)
const EYE := 1.405
var observations: Array = []
var world: Clearing
var sound: Sounds
var walking := Vector2(0,5.61)
var yaw := 0.
var pitch := -.07
var heard: Array[int] = []
var guided := -1
var talking := -1
var line := 0
var ended := false
var speech := 0.
var _report: Array[int] = []
var _face := 0.
var _girl := 0.
var _end_mix := 0.
var _length := 0.
var _quiet := 0.
var _skip := -1
var _via_entry := false
var _ease := 0.
var _last_place := -1
var _stride := 0.
var _steps := 0.
var _sway := 0.
var _previous_mouse := -1


func _ready() -> void:
	if not world:
		world = Clearing.new()
	var screen := _screen(world)
	world.assemble(screen,still,GameState.graphics_quality())
	if not sound:
		sound = Sounds.new()
	add_child(sound)
	_titles()
	if not Player.is_scripted_run():
		_previous_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_present()


func _restore_pointer() -> void:
	if _previous_mouse>=0:
		Input.mouse_mode = _previous_mouse
		_previous_mouse = -1


func _exit_tree() -> void:
	_restore_pointer()


func finish() -> void:
	if ended:
		return
	ended = true
	set_process(false)
	set_process_input(false)
	sound.stop()
	_restore_pointer()
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if ended or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		finish()
	elif event is InputEventMouseMotion:
		look(event.relative*.0024*GameState.mouse_factor())
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (
			event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		interact()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var movement := Input.get_vector("move_left","move_right","move_forward","move_back")
	if movement.is_zero_approx():
		movement = Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	look(Input.get_vector("look_left","look_right","look_up","look_down")*delta*2.1)
	advance(delta,movement)


func look(turn: Vector2) -> void:
	if talking>=0 or turn.is_zero_approx():
		return
	if GameState.flag("invert_y"):
		turn.y *= -1.
	yaw = wrapf(yaw-turn.x,-PI,PI)
	pitch = clampf(pitch-turn.y,-1.12,1.03)
	if turn.length()>.009:
		guided = -1
		_skip = -1


func _bearing(place: int) -> float:
	var p: Vector3 = FACES[place]
	return walking.angle_to_point(Vector2(p.x,p.z))


func target() -> int:
	# A glance chooses a destination. With only the action button, offer
	# the next unheard scene instead of sending the player back and forth.
	var choice := -1
	var best := .78
	for i in FACES.size():
		if _skip==i:
			continue
		var score := cos(_bearing(i)+yaw+PI*.5)
		if score>best:
			best = score
			choice = i
	if choice>=0:
		return choice
	for i in ROUTES.size():
		if not heard.has(i):
			return i
	return Place.DOOR


func near(place: int) -> bool:
	return walking.distance_to(STOPS[place])<1.38


func interact() -> void:
	if ended or talking>=0:
		return
	if guided>=0:
		guided = -1
		return
	var place := target()
	if not near(place):
		guide(place)
	elif place==Place.DOOR:
		finish()
	else:
		_talk(place)


func guide(place: int) -> void:
	guided = place
	_via_entry = (walking.y>4.17 or place==Place.DOOR) and absf(walking.x-STOPS[place].x)>.54


func _talk(place: int) -> void:
	talking = place
	elapsed = 0.
	_face = 0.
	_girl = 0.
	_quiet = .92
	_report.assign(ROUTES[place])
	if not (observations.has("Route") and observations.has("Intercept")):
		_report.erase(6)
	_skip = -1
	_role.text = ""
	if place==Place.KITCHEN:
		sound.cue("soup")
	if place==Place.SIGNALS:
		sound.cue("call")


func _leave() -> void:
	if not heard.has(talking):
		heard.append(talking)
	_last_place = talking
	_end_mix = _face
	_skip = talking
	talking = -1
	line = 0
	_report.clear()
	_caption.text = ""
	_role.text = ""
	_quiet = 0.
	_ease = .62


func _listen(dt: float) -> void:
	elapsed += dt
	var focus := line if line!=0 else (0 if _report.is_empty() else -1)
	if focus>=0:
		_girl = move_toward(_girl,1. if focus in [4,5,6,7] else 0.,dt*.98)
		_face = move_toward(_face,1. if focus in [2,17,10,13,16] else 0.,dt*1.52)
	if line!=0:
		var old := speech
		speech += dt
		if line==17 and old<.45 and speech>=.45:
			sound.cue("flute")
		if speech>=_length:
			line = 0
			_caption.text = ""
			_role.text = ""
			_quiet = .58 if _report.is_empty() else .4
		return
	_quiet -= dt
	if _quiet>0.:
		return
	if _report.is_empty():
		_leave()
		return
	line = _report.pop_front()
	speech = 0.
	if line==17:
		_length = 2.4
		return
	var row: Dictionary = words.lines[line-1]
	_caption.text = row.text
	_role.text = row.speaker.to_upper()
	_length = float(row.seconds)
	sound.say(line,row.clip)


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	var dt := clampf(delta,0.,.1)
	clock += dt
	_ease = maxf(0.,_ease-dt)
	if talking>=0:
		_listen(dt)
	else:
		_walk(dt,movement.limit_length())
	sound.sample(dt,walking.distance_to(Vector2(-6.,-.8)),smoothstep(0.,.62,clock))
	_present()


func _limit(p: Vector2) -> Vector2:
	# The front of the dressing tent is rotated 0.46 rad. The other
	# clearances include a shoulder width around each counter and bench.
	p.x = clampf(p.x,-3.79,4.24)
	p.y = clampf(p.y,maxf(-3.92,.496*p.x-5.22),5.68)
	if p.y>4.2 and absf(p.x)>.67:
		if walking.y>4.2:
			p.x = clampf(p.x,-.67,.67)
		else:
			p.y = 4.2
	return p


func _walk(dt: float, movement: Vector2) -> void:
	var prev := walking
	if movement.length_squared()>.025:
		guided = -1
		_skip = -1
	if guided<0:
		walking = _limit(walking+movement.rotated(-yaw)*dt*2.15)
	else:
		var goal: Vector2 = ENTRY if _via_entry else STOPS[guided]
		var distance := walking.distance_to(goal)
		var heading := -PI*.5-walking.angle_to_point(goal)
		var aim := -PI*.5-_bearing(guided)
		heading = lerp_angle(aim,heading,smoothstep(.15,1.82,distance)) if not _via_entry else heading
		yaw = rotate_toward(yaw,heading,dt*2.31)
		pitch = lerpf(pitch,-.102,minf(1.,dt*3.1))
		var pace := 1.98*(1.-smoothstep(.59,1.86,absf(angle_difference(yaw,heading))))
		walking = _limit(walking.move_toward(goal,dt*pace))
		if walking.distance_to(goal)<.009:
			if _via_entry:
				_via_entry = false
			elif absf(angle_difference(yaw,aim))<.035:
				guided = -1
				_skip = -1
	var moved := prev.distance_to(walking)
	_sway = move_toward(_sway,1. if moved>.0001 else 0.,dt*5.)
	_stride += moved
	_steps += moved
	if _steps>=.716:
		_steps -= .716
		sound.step(walking.y>3.78 and absf(walking.x)<.84)


func _present() -> void:
	if line<100:
		preload("res://src/rendering/performance84.gd").mark(self,"camp_%02d"%line if line>0 and line<17 and not still else "",speech,sound.voice)
	world.live(clock,line,speech)
	var early := 1.-smoothstep(2.42,3.8,clock)
	_chapter.modulate.a = early
	_black.modulate.a = 1.-smoothstep(0.,.67,clock)
	_cue.visible = talking<0 and _ease<=.03 and clock>2.42
	if _cue.visible:
		var place := target()
		_role.text = words.places[guided].to_upper() if guided>=0 else ""
		if guided>=0:
			_cue.text = words.cancel
		elif near(place):
			_cue.text = words.listen[place] if not heard.has(place) else words.again
		else:
			_cue.text = words.approach[place]
	if _noise.visible:
		_noise.text = words[sound.caption] if sound.left>0. else (
				words.fire if walking.distance_to(STOPS[Place.KITCHEN])<1.6 else words.breeze)
	_camera()


func _camera() -> void:
	var head := Vector3(walking.x,EYE,walking.y)
	if not still:
		head.y += .016*sin(_stride*TAU/.716)*_sway+.004*sin(clock*1.83)
	var view := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var lens := 62.
	var spot := talking if talking>=0 else _last_place
	if spot>=0 and (talking>=0 or _ease>0.):
		var weight := smoothstep(.0,.85,elapsed) if talking>=0 else smoothstep(0.,.62,_ease)
		var focus := smoothstep(0.,1.,_face if talking>=0 else _end_mix)
		if still:
			weight = 1. if talking>=0 else 0.
			focus = 0.
		var eye: Vector2 = STOPS[spot]
		var y := 1.17 if spot==Place.FAMILY else EYE
		var point := Vector3(eye.x,y,eye.y)
		var tight: Vector3 = [Vector3(-.44,1.026,-4.75),Vector3(-5.46,1.50,-.08),
				Vector3(4.66,1.398,-4.016),Vector3(5.96,1.41,2.06)][spot]
		var aim: Vector3 = FACES[spot].lerp(tight,focus)
		var angle := lerpf(30.,18.,focus) if spot==Place.FAMILY else lerpf(41.,24.,focus)
		if spot==Place.FAMILY and not still:
			var sister := smoothstep(0.,1.,_girl)
			aim = aim.lerp(Vector3(.083,1.085,-5.015),sister)
			angle = lerpf(angle,19.5,sister)
		head = head.lerp(point,weight)
		view = view.slerp(Basis.looking_at(aim-point,Vector3.UP),weight)
		lens = lerpf(lens,angle,weight)
	world.camera.transform = Transform3D(view,head)
	world.camera.fov = lens
	world.camera.reset_physics_interpolation()
