extends "res://src/scenes/epilogue/road_mail.gd"
## One sheet moves from the desk to Kolya's hands and then to the courier.
const Sketch := preload("res://src/rendering/reply_sketch.gd")
const Desk := preload("res://src/rendering/reply_desk.gd")
const Grip := preload("res://src/rendering/reply_pencil.gd")
const Sound := preload("res://src/rendering/reply_sound.gd")
const SCRIPT := "res://assets/data/reply.json"
enum Part { WAIT, READY, PLANT, TIE, SKY, MARGIN, FIRST, LAST, SIGN, READ, FOLD, GIVE }
const DRAW := {
	Part.PLANT:[Sketch.Line.PLANT,8.7],Part.TIE:[Sketch.Line.KNOT,5.72],
	Part.SKY:[Sketch.Line.SKY,3.65],Part.FIRST:[Sketch.Line.FIRST,5.23],
	Part.LAST:[Sketch.Line.LAST,11.85],Part.SIGN:[Sketch.Line.SIGN,3.21]
}
const NOISE := {
	Part.READY:[[.24,"paper"]],Part.READ:[[.53,"paper"]],
	Part.FOLD:[[.83,"fold"],[3.52,"fold"]],Part.GIVE:[[1.73,"paper"],[7.78,"song"]]
}
const REST := Vector3(.129,-.087,.023)
var desk := Desk.new()
var pen := Grip.new()
var sketch := Sketch.new()
var sound := Sound.new()
var part := Part.WAIT
var sky := -1
var writing := false
var _delta := Vector2.ZERO
var _rest := REST
var _last_tip := REST
var _trace := .0
var _table: Transform3D


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SCRIPT))


func begin_reply(camp: Camp, patch: Node3D) -> void:
	info = story()
	_day(camp,patch)
	f.world.add_child(desk)
	desk.position = Vector3(.0,.831,2.31)
	desk.build(GameState.graphics_quality())
	_table = desk.transform*Transform3D(Basis(Vector3.UP,-.048)*Basis(Vector3.RIGHT,-PI*.5),Vector3.UP*.00081)
	f.world.add_child(pen)
	pen.transform = _table
	sound.mount(f)
	var back := Image.create(4,4,false,Image.FORMAT_RGBA8)
	page.setup(sketch.texture,ImageTexture.create_from_image(back),_outside())
	f._cast = info.lines
	f._line_base = 500
	_enter(Part.WAIT)
	advance(.0,Vector2.ZERO)


# A tiny fish instead of a name. It stays on the outside when folded.
func _outside() -> Texture2D:
	var imprint := Image.create(640,448,false,Image.FORMAT_R8)
	Sheet._stroke(imprint,[[231,217],[264,193],[294,186],[338,195],[373,219],[413,190],[407,225],[414,256],[373,226],[331,251],[282,250],[247,235],[231,217]],2.35)
	Sheet._stroke(imprint,[[277,194],[291,222],[279,249]],1.9)
	Sheet._stroke(imprint,[[263,211],[258,216],[261,221],[267,219],[265,213],[263,211]],2.44)
	Sheet._stroke(imprint,[[307,187],[326,167],[344,195]])
	Sheet._stroke(imprint,[[282,270],[353,266],[386,270]],1.26)
	Sheet._stroke(imprint,[[215,281],[273,277],[315,283]],1.12)
	imprint.generate_mipmaps()
	return ImageTexture.create_from_image(imprint)


func _enter(to: Part) -> void:
	f._reset_beat()
	part = to
	_delta = Vector2.ZERO
	writing = false
	_trace = 0.
	f._cue.hide()
	if DRAW.has(to):
		sketch.start(DRAW[to][0],sky==1)
		_trace = DRAW[to][1]
		_rest = _last_tip
	match to:
		Part.WAIT:
			f._say(1,.67)
			f._say(2,.54)
			f.ready_at += .71
		Part.READY: f.ready_at = 2.81
		Part.PLANT: f._say(3,6.73)
		Part.TIE: f._say(4,2.37)
		Part.MARGIN:
			_rest = _last_tip
			sketch.draw(Vector2.ZERO,false)
			f.ready_at = .83
		Part.FIRST: f._say(5,3.21)
		Part.LAST: f._say(6,7.52)
		Part.READ: f.ready_at = 3.74
		Part.FOLD: f.ready_at = 6.02
		Part.GIVE:
			f._say(7,.42)
			f._say(8,.81)
			f.ready_at = 10.15
	if _trace>0.:
		f.ready_at = maxf(f.ready_at+.75,_trace+1.07)


func interact() -> void:
	if f.ended or f.elapsed<f.ready_at or f._actions.visible:
		return
	match part:
		Part.WAIT: _enter(Part.READY)
		Part.READY: _enter(Part.PLANT)
		Part.PLANT: _enter(Part.TIE)
		Part.SKY: _enter(Part.MARGIN)
		Part.MARGIN: _enter(Part.FIRST)
		Part.FIRST: _enter(Part.LAST)
		Part.LAST: _enter(Part.SIGN)
		Part.SIGN: _enter(Part.READ)
		Part.READ: _enter(Part.FOLD)
		Part.FOLD: _enter(Part.GIVE)
		Part.GIVE: f.finish()


func choose(i: int) -> void:
	if f.ended or part!=Part.TIE or not f._actions.visible or i not in [0,1]:
		return
	f._actions.hide()
	if f._previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sky = i
	_enter(Part.SKY)


func look(turn: Vector2) -> void:
	if part==Part.MARGIN and f.elapsed>=f.ready_at:
		_delta += turn*112.


func draw_event(event: InputEvent) -> bool:
	if part!=Part.MARGIN or f.ended:
		return false
	var press := false
	var erase := false
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_MIDDLE and event.pressed:
			interact()
			return true
		press = event.button_index==MOUSE_BUTTON_LEFT
		erase = event.button_index==MOUSE_BUTTON_RIGHT
	elif event is InputEventKey:
		press = event.keycode==KEY_SPACE or event.physical_keycode==KEY_SPACE
		erase = event.keycode==KEY_BACKSPACE or event.physical_keycode==KEY_BACKSPACE
	elif event is InputEventJoypadButton:
		press = event.button_index==JOY_BUTTON_X
		erase = event.button_index==JOY_BUTTON_Y
	if press or erase:
		if erase and event.is_pressed():
			writing = false
			_delta = Vector2.ZERO
			sketch.erase()
		if press:
			var down := event.is_pressed()
			if f.elapsed>=f.ready_at:
				sketch.draw(_delta,writing)
				if down!=writing:
					sketch.draw(Vector2.ZERO,down)
				_delta = Vector2.ZERO
			writing = down
		return true
	return false


func advance(delta: float, movement: Vector2) -> void:
	var dt := clampf(delta,0.,.1)
	var prev := f.elapsed
	f.clock += dt
	f.elapsed += dt
	var t := f.elapsed
	f.sound.sample(dt,6.72,smoothstep(0.,.64,f.clock))
	for pair: Array in NOISE.get(part,[]):
		if prev<pair[0] and t>=pair[0]:
			_rustle(pair[1])
	var contact := .0
	if _trace>0.:
		sketch.trace((t-.34)/_trace)
		contact = sketch.pressure
	elif part==Part.MARGIN and t>=f.ready_at:
		if movement.length_squared()>.015:
			_delta += movement.limit_length()*dt*43.
		sketch.draw(_delta,writing)
		_delta = Vector2.ZERO
		contact = sketch.pressure
	sound.rub(contact,f.clock)
	if contact>.1:
		f.sound.caption = "scratch"
		f.sound.left = .27
	f._dialogue()
	if part==Part.TIE and t>=f.ready_at and not f._actions.visible:
		_menu()
	_stage_reply(t)


func _stage_reply(t: float) -> void:
	var u := .0 if f.still else f.clock
	f.world.sample(u)
	f.world._cloth.set_shader_parameter("wind_time",u)
	f.world.stations.sample(f.clock,0,0.,f.still)
	_grade.set_shader_parameter("ticks",floorf(u*24.))
	f._chapter.modulate.a = 1.-smoothstep(2.97,3.75,f.clock)
	f._black.modulate.a = 1.-smoothstep(0.,.67,f.clock)
	f._cue.visible = t>=f.ready_at and part!=Part.TIE
	if f._cue.visible:
		f._cue.text = info.prompts[part]
	if part==Part.MARGIN:
		f._role.text = info.guide if f._cue.visible else ""
	if f._noise.visible:
		f._noise.text = info.get(f.sound.caption,f.words.get(f.sound.caption,"")) if f.sound.left>0. else f.words.breeze
	plant.sample(u,f.still)
	runner.visible = part==Part.WAIT or part==Part.GIVE
	desk.visible = part>=Part.READY and part<=Part.SIGN
	page.visible = not runner.visible or (part==Part.GIVE and t<7.53)
	pen.visible = desk.visible
	page.hands.visible = part==Part.READ or part==Part.FOLD
	var hover := part==Part.MARGIN and not writing and t>=f.ready_at
	page._paper.set_shader_parameter("margin",Vector3(sketch.cursor.x,sketch.cursor.y,float(hover)))
	page._paper.set_shader_parameter("flatness",1. if desk.visible else 0.)
	_fill.visible = page.hands.visible
	_focus.dof_blur_amount = .0
	if desk.visible:
		_write(t)
	elif runner.visible:
		_handover(t)
	else:
		var across := clampf((t-.21)/2.55,.0,1.) if part==Part.FOLD else .0
		var upper := clampf((t-2.91)/2.55,.0,1.) if part==Part.FOLD else .0
		page.sample(1.-upper,1.-across,.0,f.clock,f.still)
		var raise := 0. if f.still or part==Part.FOLD else .114*(1.-smoothstep(0.,1.26,t))
		page.transform = PLACE.translated(Vector3.DOWN*raise)
		var distance := lerpf(.48,.323,smoothstep(.0,1.,upper))
		var aim := Vector3(0.,-.014,.0)
		f._lens(PLACE*(aim+Vector3.BACK*distance),PLACE*aim,37.)
		_focus_at(.7,.105)


func _write(t: float) -> void:
	page.transform = _table
	page.sample(1.,1.,.0,0.,true)
	var at := REST
	var aim := Vector3.ZERO
	var h := .462
	var entry := 1. if f.still else smoothstep(.0,.92,t)
	if part==Part.READY:
		at += Vector3(.14,-.18,.035)*(1.-smoothstep(.33,2.11,t))
		pen.left.position = Vector3(-.13,-.086,.03)*(1.-smoothstep(.0,1.42,t))
		h = lerpf(.677,.462,smoothstep(.16,2.45,t)) if not f.still else .462
	else:
		pen.left.position = Vector3.ZERO
		at = _rest.lerp(sketch.tip,smoothstep(.0,.34,t))
		if part<=Part.SKY:
			var amount := entry if part==Part.PLANT else 1.
			h = lerpf(.462,.286,amount)
			aim.z = -.048*amount
		elif part==Part.MARGIN:
			at = _rest.lerp(sketch.tip,entry)
			h = lerpf(.286,.211,entry)
			aim = Vector3(.065*entry,.0,-.048)
		elif part==Part.FIRST:
			h = lerpf(.211,.348,entry)
			aim = Vector3(.065,0.,-.048).lerp(Vector3(.0,.0,.026),entry)
		else:
			h = .348
			aim.z = lerpf(.026,.061,entry) if part==Part.LAST else .061
		if _trace>0.:
			var done := smoothstep(_trace+.35,_trace+.95,t)
			at += Vector3(.014,-.014,.021)*done
			at.z += .024*sin(PI*clampf(t/.34,0.,1.))
			if part==Part.SIGN:
				at += Vector3(.162,-.112,.061)*done
	_last_tip = at
	pen.sample(at,f.clock,f.still)
	page._paper.set_shader_parameter("pencil",Vector3(at.x+.15,.105-at.y,at.z)*1000.)
	f._lens(desk.transform*(aim+Vector3(0.,h,h*.293)),desk.transform*aim,38.)
	_focus_at(h+.132,.041)


func _handover(t: float) -> void:
	var wait := part==Part.WAIT
	var give := 1. if wait else .712-.211*smoothstep(.38,2.54,t)-.501*smoothstep(3.88,6.48,t)
	runner.sample(f.clock,1.,give,f._voice() if f.line in [502,508] else .0,f.still,true)
	if wait:
		runner.receiving.hide()
	if (wait and t<2.88) or (not wait and t>=7.53):
		f._lens(bed.to_global(Vector3(-.216,.191,.447)),bed.to_global(Vector3(.056,.157,-.041)),36.)
		_focus_at(.69,.061)
	elif wait or t>=3.12:
		f._lens(Vector3(.121,1.403,1.931),runner.face()-Vector3.UP*.134,34.)
		_focus_at(1.78,.054)
	else:
		var target := Vector3(.025,1.19,1.23) if f.still else runner.paper().origin
		f._lens(Vector3(.098,1.358,1.73),target,33.)
		_focus_at(.78,.064)
	if not wait:
		page.sample(.0,.0,.0,f.clock,f.still)
		page.transform = runner.paper()
