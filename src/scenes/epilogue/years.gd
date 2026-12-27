extends "res://src/scenes/epilogue/camp_choices.gd"
## An optional return to the clearing. Neither the archive nor the current
## campaign owns this walk. Only the location of the apple pip is passed in.
const Former := preload("res://src/rendering/old_camp.gd")
const Orchard := preload("res://src/rendering/orchard_tree.gd")
const Bed := preload("res://src/rendering/seed_bed.gd")
const Paper := preload("res://src/rendering/kept_drawing.gd")
const Summer := preload("res://src/rendering/orchard_light.gd")
const Field := preload("res://src/rendering/orchard_audio.gd")
const TEXT := "res://assets/data/years.json"
enum Part { RETURN, PATH, RUIN, STEPS, TREE, FRUIT, POCKET, OPEN, DRAWING, BOTH, END }
const WAIT := [5.77,0.,5.88,4.82,7.46,6.45,4.03,3.41,6.17,6.96,12.74]
const WORDS := {Part.RETURN:[1,1.82],Part.RUIN:[2,1.67],Part.DRAWING:[3,3.02],
	Part.BOTH:[5,3.82],Part.END:[4,3.43]}
const CUES := {
	Part.RETURN:[[.06,"song"]],Part.PATH:[[4.34,"song"]],Part.STEPS:[[.59,"song"]],
	Part.TREE:[[3.16,"song"]],Part.POCKET:[[.29,"paper"],[1.84,"paper"]],
	Part.OPEN:[[.53,"fold"],[2.63,"paper"]],Part.DRAWING:[[.48,"fold"],[2.47,"paper"]],
	Part.BOTH:[[.33,"paper"]],Part.END:[[.77,"paper"],[7.41,"song"]]
}
const LENGTH := 10.5
const OFFSET := Vector3(.0,-.004,-.485)
var next_apples := false
var part := Part.RETURN
var plot := 0
var postscript := -1
var ready_at := .0
var tree := Orchard.new()
var page := Paper.new()
var light := Summer.new()
var field := Field.new()
var progress := .0
var automatic := false
var manual := false
var move_sheet := Vector2.ZERO
var _angle := Vector2.ZERO
var _target := Vector2.ZERO
var _shift := Vector2.ZERO
var _departure := Transform3D.IDENTITY
var _width := 0.
var _distance := 0.
var _blur := .0


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(TEXT))


func _ready() -> void:
	words = story()
	world = Former.new()
	super()
	var quality := GameState.graphics_quality()
	light.setup(world,_stage.get_child(0),quality)
	world.add_child(tree)
	# The old seed bed was facing the door (rotated by PI). Accurately
	# recover the middle pip in world space, including the small offset.
	plot = clampi(plot,0,1)
	var pip: Vector2 = Bed.LAND[1]
	tree.position = Clearing.BEDS[plot]-Vector3(pip.x,0.,pip.y)
	tree.build(quality)
	world.camera.add_child(page)
	page.prepare(postscript)
	field.begin(sound)
	_offer_pair(words.prompts[Part.END],words.later)
	_next_part(Part.RETURN)
	advance(.0,Vector2.ZERO)


func _next_part(to: Part) -> void:
	_departure = world.camera.transform
	_width = world.camera.fov
	part = to
	elapsed = .0
	line = 0
	_caption.text = ""
	_role.text = ""
	_cue.hide()
	ready_at = WAIT[to]
	manual = false
	if part!=Part.PATH:
		_angle = Vector2.ZERO
	_target = Vector2.ZERO
	if part==Part.PATH:
		automatic = true
		_steps = 0
		_stride = .0


func answer(index: int) -> void:
	if not ended and _actions.visible:
		next_apples = index==1
		finish()


func interact() -> void:
	if ended:
		return
	if part==Part.PATH:
		automatic = not automatic
		if automatic:
			_target = Vector2.ZERO
		return
	if elapsed<ready_at:
		return
	if part==Part.END:
		finish()
	else:
		_next_part((part+1) as Part)


func look(turn: Vector2) -> void:
	if turn.is_zero_approx() or ended or _actions.visible:
		return
	if part==Part.BOTH:
		_shift = (_shift+turn*Vector2(.22,-.18)).clamp(Vector2(-.041,-.089),Vector2(.29,.041))
		manual = true
	elif part in [Part.RETURN,Part.PATH,Part.RUIN,Part.STEPS,Part.TREE,Part.FRUIT,Part.END]:
		if GameState.flag("invert_y"):
			turn.y *= -1.
		var limit := Vector2(.95,.56) if part!=Part.FRUIT else Vector2(.15,.12)
		_target = (_target-turn).clamp(-limit,limit)


func _trail(dt: float, movement: Vector2) -> void:
	var speed := 1.14 if automatic else .0
	if absf(movement.y)>.09:
		automatic = false
		speed = -movement.y*1.56
	if absf(movement.x)>.09:
		look(Vector2(movement.x*dt,0.))
	var old := progress
	progress = clampf(old+speed*dt,.0,LENGTH)
	_stride += absf(progress-old)
	_sway = lerpf(_sway,float(not is_equal_approx(progress,old)),minf(1.,dt*9.))
	if _stride>.69*_steps+.37:
		field.step(_steps)
		_steps += 1
	var z := progress-6.5
	walking = Vector2(-.19*sin(z*1.25),z)
	if progress>=LENGTH:
		_next_part(Part.RUIN)


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	var dt := clampf(delta,.0,.1)
	var prev := elapsed
	elapsed += dt
	clock += dt
	field.advance(dt,clock)
	if part==Part.PATH:
		_trail(dt,movement)
	elif movement.length_squared()>.016:
		look(movement.limit_length()*dt*1.12)
	_angle = _angle.lerp(_target,1.-exp(-dt*9.))
	move_sheet = move_sheet.lerp(_shift,1.-exp(-dt*9.))
	for pair: Array in CUES.get(part,[]):
		if prev<pair[0] and elapsed>=pair[0]:
			field.cue(pair[1])
	_speak()
	_present()


func _speak() -> void:
	if not WORDS.has(part):
		return
	var cue: Array = WORDS[part]
	var id: int = cue[0]
	var row: Dictionary = words.lines[id-1]
	speech = elapsed-float(cue[1])
	if speech<.0:
		return
	if speech>=row.seconds:
		if line:
			line = 0
			_caption.text = ""
			_role.text = ""
	elif line==0:
		line = 600+id
		_role.text = (str(words.memory) if id==5 else str(row.speaker)).to_upper()
		_caption.text = row.text
		sound.say(line,row.clip)


func _present() -> void:
	preload("res://src/rendering/performance84.gd").mark(self,"years_%02d"%(line-600) if line>600 and not still else "",speech,sound.voice)
	# The common camp setup calls this once before the new landscape is ready.
	if not tree.is_inside_tree():
		return
	var u := .0 if still else clock
	world.sample(u)
	tree.sample(u,still)
	_chapter.modulate.a = 1.-smoothstep(3.,4.42,clock)
	_black.modulate.a = 1.-smoothstep(.0,1.31,clock)
	_cue.visible = elapsed>=ready_at
	if _cue.visible:
		_cue.text = words.resume if part==Part.PATH and not automatic else words.prompts[part]
		if part==Part.PATH:
			_role.text = words.guide
		elif part in [Part.STEPS,Part.FRUIT]:
			_role.text = words.look
		elif part==Part.BOTH:
			_role.text = words.compare
	if part==Part.END and _cue.visible:
		_cue.hide()
		if not _actions.visible:
			_actions.show()
			if _previous_mouse>=0:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			buttons[0].grab_focus()
	if _noise.visible:
		_noise.text = words.get(sound.caption,words.breeze) if sound.left>0. else words.breeze
	page.visible = part>=Part.POCKET and (part!=Part.END or elapsed<2.62)
	_distance = 8.
	_blur = .0
	_shot(elapsed)
	if page.visible:
		_sheet(elapsed)
	light.sample(u,page.visible,_distance,_blur)


func _view(eye: Vector3, aim: Vector3, fov: float, blend := 1.) -> void:
	var weight := 1. if still else blend
	var view := Basis.looking_at(aim-eye,Vector3.UP)
	view = view*Basis(Vector3.UP,_angle.x)*Basis(Vector3.RIGHT,_angle.y)
	world.camera.transform = _departure.interpolate_with(Transform3D(view,eye),weight)
	world.camera.fov = lerpf(_width,fov,weight)
	world.camera.reset_physics_interpolation()


func _shot(t: float) -> void:
	var p := tree.position
	match part:
		Part.RETURN:
			var rise := 1. if still else smoothstep(.27,5.04,t)
			var eye := Vector3(-.19*sin(-6.5*1.25),1.62,-6.5)
			_view(eye,eye+Vector3(.02,lerpf(-.66,-.115,rise),1.),56.)
		Part.PATH:
			var sway := 0. if still else _sway
			var eye := Vector3(walking.x+.032*sin(_stride*PI/.69)*sway,1.62+.02*sin(_stride*TAU/.69)*sway,walking.y)
			var down := smoothstep(5.5,LENGTH,progress)
			_view(eye,eye+Vector3(-.19*walking.x,-.115-.392*down,1.),56.-7.*down)
		Part.RUIN:
			_view(Vector3(.0,1.43,4.),Vector3(.0,.26,6.1),45.,smoothstep(.0,1.31,t))
		Part.STEPS:
			_view(Vector3(-.4,.68,4.94),Vector3(.21,.09,6.),38.)
			_distance = 2.03
			_blur = .052
		Part.TREE:
			var up := 1. if still else smoothstep(.25,5.28,t)
			_view(p+Vector3(.82,1.59,-6.53),p+Vector3(.0,lerpf(.18,2.29,up),.0),46.)
		Part.FRUIT:
			var near := .68 if still else smoothstep(.14,4.63,t)
			var eye := p+Vector3(.4,1.53,-2.36).lerp(Vector3(.55,1.69,-1.68),near)
			var fruit := tree.fruit.global_position
			_view(eye,fruit,lerpf(27.,24.,near))
			_distance = eye.distance_to(fruit)+.08
			_blur = .155
		_:
			var pair := 1. if part>=Part.BOTH else .0
			if part==Part.BOTH and not still:
				pair = smoothstep(.0,2.47,t)
			var lift := 0.
			if part==Part.END:
				lift = 1. if still else smoothstep(1.37,6.29,t)
			var eye := p+Vector3(.92,1.62,-6.32)
			var aim := p+Vector3(1.96*pair*(1.-lift),lerpf(.21,2.33,pair)+.04*lift,.0)
			_view(eye,aim,lerpf(37.,48.,pair)-3.*lift)
			_distance = lerpf(.73,8.,pair)
			_blur = lerpf(.127,.0,pair)


func _sheet(t: float) -> void:
	var first := 1.
	var second := 1.
	var at := OFFSET
	var tilt := .0
	match part:
		Part.POCKET:
			first = .0
			second = .0
			var reach := smoothstep(.38,2.61,t)
			at = Vector3(.126,-.264,-.242).lerp(Vector3(.0,-.008,-.344),reach)
			tilt = -.3*(1.-reach)
		Part.OPEN:
			first = clampf(t/3.1,.0,1.)
			second = .0
			at = Vector3(.0,-.008,-.344).lerp(OFFSET,smoothstep(.0,1.29,t))
		Part.DRAWING:
			second = clampf(t/3.1,.0,1.)
		Part.BOTH,Part.END:
			var raised := 1. if part==Part.END or still else smoothstep(.0,2.47,t)
			var drop := smoothstep(.0,2.56,t) if part==Part.END else .0
			at = OFFSET.lerp(Vector3(-.163,-.012,-.47)+Vector3(move_sheet.x,move_sheet.y,.0),raised)
			at.y -= .43*drop
			tilt = .052*raised+.17*drop
	page.sample(first,second,.0,clock,still)
	page.transform = Transform3D(Basis(Vector3.BACK,tilt)*Basis(Vector3.RIGHT,-.076),at)
