extends Control
## The crossing is a playable dream, local to the epilogue. The river has
## no authority over the evidence, archive, checkpoint, or player's answers.
signal closed
const Reach := preload("res://src/rendering/ferry_world.gd")
const Sounds := preload("res://src/rendering/ferry_audio.gd")
const FRAME := Vector2(1920,1080)
const LAUNCH := Vector2(6,1.05)
const DOCK := Vector2(12,-22.85)
const PATH := Vector2(12.18,-31.05)
const DEFAULT_YAW := .073
enum Stage { BANK, EMBARK, ROW, LAND, TRACK, BOX, END }
var stage := Stage.BANK
var elapsed := 0.0
var clock := 0.0
var walking := Vector2(-3.0,7.5)
var hull := Vector2(6,-2.25)
var course := 0.0
var velocity := Vector2.ZERO
var effort := 0.0
var phase := 0.0
var yaw := DEFAULT_YAW
var pitch := -0.098
var guided := false
var remember := false
var still := false
var world := Reach.new()
var sound := Sounds.new()
var words: Dictionary
var _stage := Control.new()
var _chapter := Control.new()
var _caption: Label
var _ambience: Label
var _cue: Label
var _black := ColorRect.new()
var _stride := 0.0
var _at_bridge := -20.0
var _step := -20.0
var _previous_mouse := -1
var _docking_from := Vector2.ZERO
var _slew := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	still = GameState.flag("reduce_motion")
	add_child(_stage)
	_stage.size = FRAME
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)
	_fit()
	var screen := SubViewportContainer.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(screen)
	var view := SubViewport.new()
	view.size = Vector2i(FRAME)
	view.gui_disable_input = true
	view.own_world_3d = true
	var quality := GameState.graphics_quality()
	if quality>0:
		view.msaa_3d = Viewport.MSAA_2X
	else:
		view.scaling_3d_scale = .72
	screen.add_child(view)
	view.add_child(world)
	world.build(screen,still,quality)
	add_child(sound)
	_titles()
	if not Player.is_scripted_run():
		_previous_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_present()


func _fit() -> void:
	var ratio := minf(size.x/FRAME.x,size.y/FRAME.y)
	_stage.scale = Vector2.ONE*ratio
	_stage.position = (size-FRAME*ratio)*.5


func _text(parent: Control, at: Vector2, size_px: int, shade: Color) -> Label:
	var label := MenuStyle.label("",size_px,shade)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = at
	label.add_theme_color_override("font_shadow_color",Color(0,0,0,.95))
	label.add_theme_constant_override("shadow_offset_y",2)
	label.add_theme_constant_override("shadow_outline_size",3)
	parent.add_child(label)
	return label


func _titles() -> void:
	var tint := Color("e9d1a8")
	var paper := Color("fff8e7")
	var shade := ColorRect.new()
	shade.size = FRAME
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.material = world._shader("""
shader_type canvas_item;
void fragment(){
	float band=.66*smoothstep(.745,1.02,UV.y);
	band+=.29*(1.-smoothstep(0.,.28,UV.y))*(1.-smoothstep(.18,.56,UV.x));
	COLOR=vec4(.017,.014,.01,band);
}""")
	_stage.add_child(shade)
	_chapter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_chapter)
	_text(_chapter,Vector2(92,76),21,tint).text = words.location
	_text(_chapter,Vector2(88,112),55,paper).text = words.title
	_caption = _text(_stage,Vector2(70,935),36,paper)
	_cue = _text(_stage,Vector2(70,989),27,tint)
	for l: Label in [_cue,_caption]:
		l.size.x = 1780
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ambience = _text(_stage,Vector2(1260,69),24,paper)
	_ambience.size.x = 567
	_ambience.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ambience.visible = GameState.flag("sound_captions")
	_black.size = FRAME
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_black)


func _restore_pointer() -> void:
	if _previous_mouse>=0:
		Input.mouse_mode = _previous_mouse
		_previous_mouse = -1


func _exit_tree() -> void:
	_restore_pointer()


func finish() -> void:
	if stage==Stage.END:
		return
	stage = Stage.END
	set_process(false)
	set_process_input(false)
	sound.stop()
	_restore_pointer()
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if stage==Stage.END or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		finish()
		return
	if event is InputEventMouseMotion:
		look(event.relative*.0024*GameState.mouse_factor())
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (
			event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		interact()
	else:
		return
	get_viewport().set_input_as_handled()


func look(turn: Vector2) -> void:
	if stage not in [Stage.BANK,Stage.TRACK,Stage.ROW]:
		return
	if GameState.flag("invert_y"):
		turn.y *= -1
	yaw = wrapf(yaw-turn.x,-PI,PI)
	if stage==Stage.ROW:
		yaw = clampf(yaw,-1.85,1.85)
	pitch = clampf(pitch-turn.y,-1.19,1.0)


func interact() -> void:
	match stage:
		Stage.BANK:
			if near_boat():
				_change(Stage.EMBARK)
			else:
				guided = not guided
		Stage.ROW:
			guided = not guided
		Stage.TRACK:
			if near_box():
				_change(Stage.BOX)
			else:
				guided = not guided
		Stage.BOX:
			if elapsed>1.2:
				remember = true
				finish()


func near_boat() -> bool:
	return walking.distance_to(LAUNCH)<1.85


func near_box() -> bool:
	return walking.distance_to(Vector2(Reach.BOX.x,Reach.BOX.z))<2.1


func _change(next: Stage) -> void:
	stage = next
	elapsed = 0
	guided = false
	match next:
		Stage.EMBARK: sound.cue(&"board")
		Stage.ROW:
			yaw = 0.0
			pitch = -.235
		Stage.LAND:
			_docking_from = hull
			_slew = course
			sound.cue(&"land")
		Stage.TRACK:
			walking = Vector2(12,-25.85)
			yaw = -.026
			pitch = -.16
		Stage.BOX: sound.cue(&"box")


func _process(delta: float) -> void:
	var movement := Input.get_vector("move_left","move_right","move_forward","move_back")
	if movement.is_zero_approx():
		movement = Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	var stick := Input.get_vector("look_left","look_right","look_up","look_down")
	look(stick*delta*2.1)
	advance(delta,movement)


func advance(delta: float, movement: Vector2) -> void:
	if stage==Stage.END:
		return
	var dt := minf(delta,.12)
	if movement.length_squared()>.03:
		guided = false
	clock += dt
	elapsed += dt
	match stage:
		Stage.BANK,Stage.TRACK: _walk(dt,movement)
		Stage.EMBARK:
			if elapsed>=1.2:
				_change(Stage.ROW)
		Stage.ROW: _row(dt,movement)
		Stage.LAND:
			var s := smoothstep(0,1.46,elapsed)
			hull = _docking_from.lerp(DOCK,s)
			course = _slew*(1.-s)
			velocity *= exp(-dt*4.5)
			effort = move_toward(effort,0,dt*2.3)
			phase = fposmod(phase+effort*dt*.76,1.)
			if elapsed>=2.0:
				_change(Stage.TRACK)
		Stage.BOX:
			if elapsed>=6.9:
				remember = true
				finish()
				return
	_present()


func _walk(dt: float, movement: Vector2) -> void:
	var near := stage==Stage.BANK
	var goal := LAUNCH if near else PATH
	var before := walking
	var direction := movement.rotated(-yaw)
	if guided:
		direction = walking.direction_to(goal)
		var turn := smoothstep(.35,3.1,walking.distance_to(goal))
		yaw = lerp_angle(yaw,atan2(-direction.x,-direction.y)*turn,1.0-exp(-dt*5.6))
		pitch = lerpf(pitch,lerpf(-.31 if near else -.57,-.18,turn),1.0-exp(-dt*4.5))
		if walking.distance_to(goal)<.16:
			direction = Vector2.ZERO
			guided = false
	var speed := 3.55 if Input.is_action_pressed("sprint") else 2.34
	walking += direction*speed*dt
	if near:
		walking.x = clampf(walking.x,-7.45,7.14)
		walking.y = clampf(walking.y,2.86 if absf(walking.x+5.0)<2.05 else .81,8.55)
		if walking.x < -2.9 and walking.y<3.22:
			_at_bridge = clock
	else:
		var radius := 1.38 if walking.y> -28.9 else 2.14
		walking.x = clampf(walking.x,12-radius,12+radius)
		walking.y = clampf(walking.y,-31.55,-25.68)
	_stride += before.distance_to(walking)
	if _stride>=.76:
		_stride -= .76
		_step = clock
		sound.cue(&"plank" if not near and walking.y> -28.8 else &"step")


func _row(dt: float, movement: Vector2) -> void:
	# A stroke supplies thrust, the hull keeps sliding after release.
	# Current peaks halfway across and slackens at either landing.
	var meters := hull.y-DOCK.y
	var error := DOCK.x-hull.x
	var flow := .52*smoothstep(0.,4.,meters)*smoothstep(0.,4.,-hull.y-2.25)
	var thrust := clampf(-movement.y,0.,1.)
	var helm := -movement.x
	if guided:
		thrust = 1.
		helm = clampf(atan2(-error+flow*meters*.51,maxf(.32,meters))/1.13,-1.,1.)
		yaw = lerpf(yaw,0.,1.0-exp(-dt*3.))
		pitch = lerpf(pitch,-.228,1.0-exp(-dt*3.))
	course = move_toward(course,helm*1.13,dt*1.26)
	effort = move_toward(effort,thrust,dt*(2.55 if thrust>0. else 1.55))
	phase = fposmod(phase+dt*.78*effort,1.)
	var pull := smoothstep(.01,.17,phase)*(1.-smoothstep(.32,.52,phase))
	var ahead := Vector2(0,-1).rotated(-course)
	var target := ahead*effort*(1.45+1.55*pull)+Vector2(flow,0.)
	var brake := movement.y>.12
	velocity = velocity.lerp(Vector2.ZERO if brake else target,1.-exp(-dt*(4.4 if brake else 1.92)))
	hull += velocity*dt
	hull.x = clampf(hull.x,1.45,20.4)
	hull.y = maxf(hull.y,DOCK.y)
	if hull.y<=DOCK.y+.42 and absf(hull.x-DOCK.x)<1.37:
		_change(Stage.LAND)


func _present() -> void:
	var fade := 1.-smoothstep(0,.80,clock)
	if stage in [Stage.EMBARK,Stage.LAND]:
		var end := 1.2 if stage==Stage.EMBARK else 2.
		fade = maxf(fade,smoothstep(end-.50,end,elapsed))
	elif stage in [Stage.ROW,Stage.TRACK]:
		fade = 1.-smoothstep(0,.60,elapsed)
	elif stage==Stage.BOX:
		fade = smoothstep(5.24,6.65,elapsed)
	_black.modulate.a = fade
	world.sample(clock,Vector3(hull.x,0,hull.y),course,velocity.length(),phase,effort)
	_view()
	_labels()
	sound.sample(clock,phase,effort,velocity.length(),fade)


func _view() -> void:
	var eye: Vector3
	var angle := yaw
	var tilt := pitch
	var lens := clampf(GameState.fov()*.86,49.,76.)
	var lean := 0.
	if stage in [Stage.ROW,Stage.LAND]:
		eye = world.boat.transform*Vector3(0,1.22,.62)
		angle += course
		if not still:
			lean = world.boat.rotation.z*.55
			tilt += world.boat.rotation.x*.64
	elif stage==Stage.BOX:
		var r := 1.0 if still else smoothstep(0.,1.75,elapsed)
		eye = Vector3(walking.x,2.,walking.y).lerp(Reach.BOX+Vector3(-.09,.803,.474),r)
		var aim := Reach.BOX+Vector3(-.02,.37,.044)
		world.frame(eye,aim,lerpf(lens,38.,r))
		return
	else:
		var ground := Reach.Shore.height_at(walking.x,walking.y)
		if stage==Stage.TRACK:
			ground = lerpf(.48,ground,smoothstep(25.3,28.8,-walking.y))
		eye = Vector3(walking.x,ground+1.40,walking.y)
		if not still and clock-_step<.31:
			eye.y += .016*sin(PI*(clock-_step)/.31)
		if stage==Stage.EMBARK and not still:
			var bow := Vector3(6,.36,-1.48)
			world.frame(eye,eye.lerp(bow,.95),lens-7.*smoothstep(0.,1.2,elapsed))
			return
	var aim := Vector3.FORWARD.rotated(Vector3.RIGHT,tilt).rotated(Vector3.UP,angle)
	world.frame(eye,eye+aim,lens,lean)


func _labels() -> void:
	var line := ""
	var action := ""
	var noise: String = words.water
	_chapter.modulate.a = 1.-smoothstep(3.7,5.,clock)
	match stage:
		Stage.BANK:
			if near_boat():
				action = words.cast
				noise = words.bank
			elif clock-_at_bridge<2.45:
				line = words.bridge
			elif elapsed<4.64:
				line = words.dream
			elif GameState.flag("act1_hints") or elapsed<10.0:
				line = words.search
		Stage.ROW:
			if effort>.26:
				noise = words.stroke
			if elapsed<5.55:
				line = words.row
			elif hull.y< -18. and absf(hull.x-DOCK.x)>1.4:
				line = words.drift_left if hull.x>DOCK.x else words.drift_right
			if not guided and effort<.16 and elapsed>5.55:
				action = words.guide
		Stage.TRACK:
			noise = words.step if walking.y> -28.8 and clock-_step<.48 else words.water
			if elapsed<5.8:
				line = words.ashore
			if near_box():
				action = words.inspect
		Stage.BOX:
			line = words.keepsake if elapsed<3.75 else words.wake
	if _caption.text!=line:
		_caption.text = line
	if _cue.text!=action:
		_cue.text = action
	if _ambience.visible and _ambience.text!=noise:
		_ambience.text = noise
