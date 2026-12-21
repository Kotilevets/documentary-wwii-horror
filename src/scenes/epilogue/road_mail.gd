extends RefCounted
## One sheet from the runner's fingers to the reader's hands. This visit
## has its own daylight and never opens the persistent campaign inventory.
const Camp := preload("res://src/scenes/epilogue/porridge.gd")
const Messenger := preload("res://src/rendering/letter_messenger.gd")
const Sheet := preload("res://src/rendering/road_letter.gd")
const Sprout := preload("res://src/rendering/apple_sprout.gd")
const Room := preload("res://src/rendering/dugout_audio.gd")
const Summer := preload("res://src/rendering/fishing_audio.gd")
const STORY := "res://assets/data/road_mail.json"
const DRAWING := preload("res://assets/textures/ui/letter_drawing.png")
const NOTES := [preload("res://assets/textures/ui/letter_note.png"),
		preload("res://assets/textures/ui/letter_float.png"),preload("res://assets/textures/ui/letter_whistle.png")]
const DAY := """
shader_type canvas_item;
uniform float ticks;
void fragment(){
	vec3 src=texture(TEXTURE,UV).rgb;
	vec2 d=(UV-vec2(.5,.47))*vec2(1.17,1.);
	float noise=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+ticks,vec2(.06711056,.00583715))))-.5;
	float v=dot(src,vec3(.26,.62,.12));
	vec3 warm=mix(vec3(.027,.022,.021),vec3(.985,.952,.868),v);
	warm+=sin(v*3.14159)*vec3(.046,.009,-.025);
	float leaf=smoothstep(.035,.14,src.g-max(src.r,src.b));
	float colour=smoothstep(.065,.31,max(src.r,max(src.g,src.b))-min(src.r,min(src.g,src.b)));
	vec3 c=mix(warm,src,.39+.47*max(colour,leaf));
	c=(c-.41)*1.08+.39;
	COLOR=vec4(c*(1.-.38*dot(d,d))+.016*noise,1.);
}"""
enum Beat { CALL, TAKE, FIRST, OPEN, STUDY, NOTE, AGAIN, FOLD, PATH, BUD }
const CUES := {
	Beat.CALL:[[7.71,"paper"]],Beat.TAKE:[[.74,"paper"]],
	Beat.FIRST:[[.42,"fold"],[2.16,"paper"]],Beat.OPEN:[[.74,"fold"],[2.39,"paper"]],
	Beat.NOTE:[[.87,"paper"]],Beat.AGAIN:[[.7,"paper"]],
	Beat.FOLD:[[.45,"paper"],[3.33,"fold"],[5.74,"fold"]],
	Beat.PATH:[[1.11,"song"]],Beat.BUD:[[6.76,"song"]]
}
const PLACE := Transform3D(Basis(Vector3.RIGHT,-.61),Vector3(.081,1.043,1.11))
const CENTRE := Vector2(0,-.018)
var f: Camp
var bed: Node3D
var plant := Sprout.new()
var runner := Messenger.new()
var page := Sheet.new()
var info := copy()
var beat := Beat.CALL
var postscript := -1
var read := false
var inspect := Vector2.ZERO
var manual := false
var _goal := Vector2.ZERO
var _grade := ShaderMaterial.new()
var _focus := CameraAttributesPractical.new()
var _birds: AudioStreamWAV
var _step := 0
var _fill := OmniLight3D.new()


static func copy() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(STORY))


func begin(camp: Camp, patch: Node3D, choice: int) -> void:
	postscript = choice if choice in [0,1] else -1
	_day(camp,patch)
	page.setup(DRAWING,NOTES[postscript+1])
	page.hands.hide()
	f._cast = info.lines
	f._line_base = 400
	_next(Beat.CALL)
	advance(0.,Vector2.ZERO)


func _day(camp: Camp, patch: Node3D) -> void:
	f = camp
	bed = patch
	f.bowl.hide()
	f.world.family.boy.hide()
	f.world.family.mother.farewell(0.,"",0.,true,0.,true)
	bed._soil.set_shader_parameter("repair",Vector3(1.,.82,1.))
	# The bucket was put against the wall on the first rainy night.
	for key in ["Can","CanContact"]:
		if f.world.has_node(key):
			f.world.get_node(key).position += Vector3(1.94,0,.54)
	bed.add_child(plant)
	f.world.add_child(runner)
	f.world.add_child(page)
	_grade.shader = Shader.new()
	_grade.shader.code = DAY
	f._stage.get_child(0).material = _grade
	_fill.light_color = Color("fff3dd")
	_fill.omni_range = 1.12
	_fill.omni_attenuation = 1.
	_fill.light_energy = .17
	_fill.position = PLACE*Vector3(-.31,.19,.42)
	f.world.add_child(_fill)
	f.world.camera.near = .012
	if GameState.graphics_quality()>0 and RenderingServer.get_current_rendering_method()=="forward_plus":
		f.world.camera.attributes = _focus
		_focus.dof_blur_far_enabled = true
		_focus.dof_blur_far_transition = .49
	_birds = Summer._song()


func _next(to: Beat) -> void:
	f._reset_beat()
	beat = to
	f._cue.hide()
	_step = 0
	match beat:
		Beat.CALL:
			f._say(1,.84)
			f._say(2,1.59)
			f._say(3,.72)
			f.ready_at += .62
		Beat.TAKE:
			f.ready_at = 3.53
		Beat.FIRST:
			f.ready_at = 3.24
		Beat.OPEN:
			f._say(4,3.68)
			f.ready_at += .87
		Beat.STUDY:
			f.ready_at = 1.68
			manual = false
			_goal = CENTRE
			inspect = CENTRE
		Beat.NOTE:
			f.ready_at = 3.44
			if not read:
				f._say(5,.29)
				f._say(6,.57)
				f._say(7,.68)
				f.ready_at += .84
		Beat.AGAIN:
			f.ready_at = 3.18
		Beat.FOLD:
			f.ready_at = 8.61
		Beat.PATH:
			f._say(8,4.53)
			f.ready_at = 7.13
		Beat.BUD:
			f._say(9,2.72)
			f.ready_at = 9.18


func interact() -> void:
	if f.ended or f.elapsed<f.ready_at:
		return
	match beat:
		Beat.CALL: _next(Beat.TAKE)
		Beat.TAKE: _next(Beat.FIRST)
		Beat.FIRST: _next(Beat.OPEN)
		Beat.OPEN: _next(Beat.STUDY)
		Beat.STUDY: _next(Beat.NOTE)
		Beat.FOLD: _next(Beat.PATH)
		Beat.PATH: _next(Beat.BUD)
		Beat.BUD: f.finish()


func choose(i: int) -> void:
	if not f._actions.visible or beat!=Beat.NOTE or f.ended or i not in [0,1]:
		return
	f._actions.hide()
	if f._previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_next(Beat.AGAIN if i==1 else Beat.FOLD)


func _menu() -> void:
	read = true
	f._question.text = ""
	for i in 2:
		MenuStyle.set_text(f.buttons[i],info.choices[i])
	f._actions.show()
	if f._previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	f.buttons[0].grab_focus()


func look(turn: Vector2) -> void:
	if beat!=Beat.STUDY or turn.is_zero_approx():
		return
	manual = true
	_goal = (_goal+turn*Vector2(.105,-.094)).clamp(Vector2(-.067,-.063),Vector2(.067,.058))


func _rustle(key: String) -> void:
	var p := f.sound.foley
	p.stream = _birds if key=="song" else Room._clip(&"sheet" if key=="fold" else &"settle")
	p.pitch_scale = .91 if key=="fold" else 1.06
	p.volume_db = -19. if key=="song" else -14.
	p.play()
	f.sound.caption = key
	f.sound.left = 2.2 if key=="song" else .94


func advance(delta: float, movement: Vector2) -> void:
	var dt := clampf(delta,.0,.1)
	var prev := f.elapsed
	f.clock += dt
	f.elapsed += dt
	var t := f.elapsed
	f.sound.sample(dt,6.72,smoothstep(0.,.64,f.clock))
	if beat==Beat.CALL and _step<Messenger.STEPS.size() and t>=Messenger.STEPS[_step]:
		f.sound.step(false)
		_step += 1
	elif beat==Beat.PATH and _step<6 and t>.61*_step+.35:
		f.sound.step(false)
		_step += 1
	for pair: Array in CUES.get(beat,[]):
		if prev<pair[0] and t>=pair[0]:
			_rustle(pair[1])
	if beat==Beat.STUDY:
		if movement.length_squared()>.015:
			look(movement.limit_length()*dt*.85)
		if not manual and not f.still:
			_goal = Vector2(-.053,.021).lerp(Vector2(.05,-.035),smoothstep(1.57,4.85,t))
		inspect = inspect.lerp(_goal,1.-exp(-dt*6.5))
	f._dialogue()
	if f.line==408:
		f._role.text = (str(info.lines[7].speaker)+info.memory).to_upper()
	if beat==Beat.AGAIN and t>=f.ready_at:
		_next(Beat.STUDY)
		t = 0.
	elif beat==Beat.NOTE and t>=f.ready_at and not f._actions.visible:
		_menu()
	_present(t)


func _present(t: float) -> void:
	var u := .0 if f.still else f.clock
	f.world.sample(u)
	f.world._cloth.set_shader_parameter("wind_time",u)
	f.world.stations.sample(f.clock,0,0.,f.still)
	_grade.set_shader_parameter("ticks",floorf(u*24.))
	f._chapter.modulate.a = 1.-smoothstep(2.96,3.92,f.clock)
	f._black.modulate.a = 1.-smoothstep(0.,.67,f.clock)
	f._cue.visible = t>=f.ready_at and beat!=Beat.NOTE
	if f._cue.visible:
		f._cue.text = info.prompts[beat]
	if f._noise.visible:
		f._noise.text = info.get(f.sound.caption,f.words.get(f.sound.caption,"")) if f.sound.left>0. else f.words.breeze
	if beat==Beat.STUDY:
		f._role.text = info.guide if t>=f.ready_at else ""
	plant.sample(u,f.still)
	runner.visible = beat==Beat.CALL or (beat==Beat.TAKE and t<1.1)
	page.visible = beat<=Beat.FOLD
	page.hands.visible = not runner.visible
	_fill.visible = page.visible and not runner.visible
	_focus.dof_blur_amount = .0
	if runner.visible:
		_delivery(t)
	elif page.visible:
		_reading(t)
	else:
		_garden(t)


func _focus_at(distance: float, amount: float) -> void:
	_focus.dof_blur_far_distance = distance
	_focus.dof_blur_amount = amount


func _delivery(t: float) -> void:
	var approach := clampf(t/4.4,.0,1.) if beat==Beat.CALL else 1.
	var give := .5*smoothstep(7.08,9.63,t) if beat==Beat.CALL else .5+.132*t/1.1
	runner.sample(f.clock,approach,give,f._voice() if f.line in [401,403] else .0,f.still)
	page.transform = runner.paper()
	if give>.337:
		var center := page.position
		f._lens(Vector3(.098,1.358,1.66),center+Vector3(.002,.001,.0),32.)
		_focus_at(.66,.064)
	elif t<3.27 and not f.still:
		f._lens(Vector3(.81,1.22,2.76),Vector3(-.15,.9,-1.75),38.)
	elif t<6.44:
		f._lens(Vector3(.135,1.39,1.86),Vector3(0,1.35,.59),39.)
	else:
		f._lens(Vector3(.077,1.383,1.633),runner.face(),27.)
		_focus_at(1.53,.058)


func _reading(t: float) -> void:
	var first := 1.
	var second := 1.
	var flip := .0
	var distance := .478
	var at := CENTRE
	var angle := 37.
	var down := .0
	match beat:
		Beat.TAKE:
			first = 0.
			second = 0.
			distance = .318
			at = Vector2(.0,-.006)
			down = .086*(1.-smoothstep(1.11,2.38,t))
		Beat.FIRST:
			first = minf(1.,t/3.1)
			second = .0
			var lift := smoothstep(.0,.87,t)
			distance = lerpf(.318,.478,lift)
			at.y = lerpf(-.006,CENTRE.y,lift)
		Beat.OPEN:
			second = minf(1.,t/3.1)
		Beat.STUDY:
			var zoom := 1. if f.still else smoothstep(.0,1.26,t)
			angle = lerpf(37.,19.4,zoom)
			at = CENTRE.lerp(inspect,zoom)
		Beat.NOTE:
			var pull := 1. if f.still else smoothstep(.0,.98,t)
			angle = lerpf(19.4,37.,pull)
			at = inspect.lerp(CENTRE,pull)
			flip = clampf((t-.48)/2.81,0.,1.)
		Beat.AGAIN:
			flip = 1.-clampf(t/3.01,.0,1.)
		Beat.FOLD:
			flip = 1.-clampf(t/2.36,.0,1.)
			second = 1.-clampf((t-2.42)/2.4,.0,1.)
			first = 1.-clampf((t-4.88)/2.4,.0,1.)
			down = .29*smoothstep(7.41,8.54,t)
	page.sample(first,second,flip,f.clock,f.still)
	page.transform = PLACE.translated(Vector3.DOWN*down)
	var aim := Vector3(at.x,at.y,0.)
	f._lens(PLACE*(aim+Vector3.BACK*distance),PLACE*aim,angle)
	_focus_at(.7,.105)


func _garden(t: float) -> void:
	var p := plant.position
	if beat==Beat.PATH:
		if t<3.11:
			var u := 0. if f.still else smoothstep(.0,3.23,t)
			var eye := Vector3(.0,1.364,1.32).lerp(bed.to_global(Vector3(.0,1.2,1.17)),u)
			f._lens(eye,bed.to_global(Vector3(.0,.34,-.22)),47.)
		else:
			f._lens(bed.to_global(Vector3(-.293,.42,.718)),bed.to_global(Vector3(.035,.163,.0)),32.)
	elif t<6.51:
		var closer := .0 if f.still else smoothstep(.0,2.67,t)
		var eye := p+Vector3(.057,.115,.23).lerp(Vector3(.021,.101,.188),closer)
		f._lens(bed.to_global(eye),bed.to_global(p+Vector3(.0,.052,.0)),33.)
		_focus_at(.044+eye.distance_to(p+Vector3.UP*.052),.093)
	else:
		f._lens(bed.to_global(Vector3(-.216,.191,.447)),bed.to_global(Vector3(.056,.157,-.041)),36.)
		_focus_at(.69,.062)
