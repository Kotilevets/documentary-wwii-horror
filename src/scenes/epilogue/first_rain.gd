extends RefCounted
## Waiting at a prompt never advances the work. On the path the player can
## turn aside, walk back, or pick up the route to the same marker again.
const Camp := preload("res://src/scenes/epilogue/porridge.gd")
const Farewell := preload("res://src/scenes/epilogue/farewell.gd")
const Night := preload("res://src/rendering/rain_night.gd")
const Repair := preload("res://src/rendering/rain_bed.gd")
const Audio := preload("res://src/rendering/rain_audio.gd")
const STORY := "res://assets/data/first_rain.json"
enum Beat { WAKE, LIFT, PORCH, PATH, LOWER, DRAIN, BANK, RIBBON, ECHO }
const DURATIONS := [8.54,3.09,9.54,0.,5.84,4.6,4.6,4.77,12.74]
const SFX := {
	Beat.WAKE:[[2.39,"thunder"],[4.27,"drop"],[5.68,"drop"]],
	Beat.LIFT:[[1.03,"lamp"]],
	Beat.PORCH:[[.18,"latch"],[3.84,"thunder"]],
	Beat.LOWER:[[2.32,"lamp"]],
	Beat.DRAIN:[[.83,"soil"],[2.11,"soil"],[2.83,"drain"]],
	Beat.BANK:[[.98,"soil"],[2.49,"soil"]],
	Beat.RIBBON:[[.91,"soil"],[2.34,"ribbon"]]
}
const SILL := Vector2(0.,5.34)
const STEP := Vector2(.0,3.19)
const LAMP := Vector3(-.411,.015,-.054)
var f: Camp
var bed: Node3D
var repair := Repair.new()
var audio := Audio.new()
var night := Night.new()
var text := copy()
var beat := Beat.WAKE
var goal: Vector2
var directed := false
var waypoint := false
var intensity := .0
var plot := 0
var _last_pose := Transform3D()


static func copy() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(STORY))


func begin(camp: Camp, patch: Node3D) -> void:
	f = camp
	bed = patch
	plot = int(bed.position.x<0.)
	goal = Vector2(bed.position.x,bed.position.z-.89)
	f.bowl.hide()
	f.sound.foley.stop()
	f.sound.foot.stop()
	f.sound.left = 0.
	f.sound.add_child(audio)
	f.clock = 0.
	f._chapter.get_child(0).text = text.where
	f._chapter.get_child(1).text = text.entry
	f._cast = Farewell.copy().lines
	f._line_base = 300
	f.walking = SILL
	f._steps = 0.
	f._stride = 0.
	f.yaw = 0.
	f.pitch = -.23
	bed.add_child(repair)
	night.build(f)
	_next(Beat.WAKE)
	advance(0.,Vector2.ZERO)


func _next(to: Beat) -> void:
	f._reset_beat()
	f._cue.hide()
	beat = to
	if to==Beat.ECHO:
		f._say(20,2.21)
		f._say(21,1.32)
	if to==Beat.PORCH:
		night.exit_room()
	if to==Beat.LOWER:
		_last_pose = night.lamp.transform
	f.ready_at = DURATIONS[beat]


func _guide() -> void:
	directed = true
	waypoint = f.walking.y>3.24 and absf(f.walking.x)<.84


func nearby() -> bool:
	return f.walking.distance_to(goal)<.63


func interact() -> void:
	if f.ended or f.elapsed<f.ready_at:
		return
	match beat:
		Beat.WAKE: _next(Beat.LIFT)
		Beat.LIFT: _next(Beat.PORCH)
		Beat.PORCH:
			_next(Beat.PATH)
			_guide()
		Beat.PATH:
			if directed:
				directed = false
			elif nearby():
				_next(Beat.LOWER)
			else:
				_guide()
		Beat.LOWER: _next(Beat.DRAIN)
		Beat.DRAIN: _next(Beat.BANK)
		Beat.BANK: _next(Beat.RIBBON)
		Beat.RIBBON: _next(Beat.ECHO)
		Beat.ECHO: f.finish()


func look(turn: Vector2) -> void:
	if beat!=Beat.PATH or turn.is_zero_approx():
		return
	if turn.length()>.009:
		directed = false
	if directed:
		return
	f.yaw = wrapf(f.yaw-turn.x,-PI,PI)
	f.pitch = clampf(f.pitch+turn.y*(1. if GameState.flag("invert_y") else -1.),-1.14,.91)


func _walk(dt: float, movement: Vector2) -> void:
	if movement.length_squared()>.025:
		directed = false
	var start := f.walking
	if directed:
		var point := STEP if waypoint else goal
		var distance := start.distance_to(point)
		var angle := -PI*.5-start.angle_to_point(point)
		var aim := .0 if waypoint else smoothstep(.0,1.,1.-distance*.63)
		angle = lerp_angle(angle,-PI,aim)
		f.yaw = rotate_toward(f.yaw,angle,dt*1.77)
		f.pitch = move_toward(f.pitch,lerpf(-.29,-.78,aim),dt*.61)
		var speed := 1.34*(1.-smoothstep(.32,1.48,absf(angle_difference(f.yaw,angle))))
		if distance<.005:
			if waypoint:
				waypoint = false
			elif absf(angle_difference(f.yaw,-PI))<.03 and absf(f.pitch+.78)<.03:
				directed = false
		else:
			f.walking = f._limit(start.move_toward(point,dt*speed))
	else:
		f.walking = f._limit(start+movement.limit_length().rotated(-f.yaw)*dt*1.73)
	var moved := start.distance_to(f.walking)
	f._stride += moved
	f._steps += moved
	f._sway = move_toward(f._sway,1. if moved>.001 else 0.,dt*5.)
	if f._steps>=.59:
		f._steps -= .59
		f.sound.step(f.walking.y>3.78 and absf(f.walking.x)<.84)


func advance(delta: float, movement: Vector2) -> void:
	var dt := clampf(delta,0.,.1)
	var prev := f.elapsed
	f.clock += dt
	f.elapsed += dt
	var t := f.elapsed
	if beat==Beat.PORCH and t>=f.ready_at and movement.length_squared()>.025:
		_next(Beat.PATH)
		t = 0.
	if beat==Beat.PATH:
		_walk(dt,movement)
	f.sound.left = maxf(.0,f.sound.left-dt)
	for cue: Array in SFX.get(beat,[]):
		if prev<cue[0] and t>=cue[0]:
			audio.cue(cue[1])
	f._dialogue()
	if f.line>0:
		f._role.text = (str(f._cast[f.line-301].speaker)+text.memory).to_upper()
	var outdoors := float(beat>Beat.PORCH)
	intensity = .78
	if beat==Beat.PORCH:
		outdoors = smoothstep(.23,1.74,t)
	if beat>=Beat.PORCH:
		intensity = .94+.06*cos(f.clock*.71)
	if beat==Beat.RIBBON:
		intensity = .94-.26*smoothstep(.0,4.3,t)
	if beat==Beat.ECHO:
		intensity = .68-.39*smoothstep(.0,2.11,t)
	audio.sample(dt,outdoors,intensity,smoothstep(0.,.72,f.clock))
	var flash := .0
	if not f.still and (beat==Beat.PORCH or beat==Beat.WAKE):
		var when := 2.27 if beat==Beat.PORCH else .98
		flash = 1.-smoothstep(.0,.54,absf(t-when))
	f._black.modulate.a = 1.-smoothstep(.0,1.14,f.clock)
	f._chapter.modulate.a = 1.-smoothstep(2.32,3.28,f.clock)
	if beat<=Beat.LIFT:
		night.shelter(f.clock,t if beat==Beat.LIFT else 0.,flash)
	else:
		_view(t)
		night.weather(f.clock,intensity,flash)
	_prompt(outdoors)


func _prompt(outdoors: float) -> void:
	f._cue.visible = f.elapsed>=f.ready_at
	if f._cue.visible:
		f._cue.text = text.prompts[beat]
		if beat==Beat.PATH:
			if directed:
				f._cue.text = f.words.cancel
			elif not nearby():
				f._cue.text = text.seek[plot]
	if f._noise.visible:
		var background: String = text.roof if outdoors<.5 else (text.shower if intensity>.57 else text.ebb)
		f._noise.text = text.get(f.sound.caption,background) if f.sound.left>0. else background


func _work(which: Beat) -> float:
	return clampf(f.elapsed/4.4,0.,1.) if beat==which else float(beat>which)


func _view(t: float) -> void:
	var u := 0. if f.still else f.clock
	repair.sample(_work(Beat.DRAIN),_work(Beat.BANK),_work(Beat.RIBBON),u,f.still)
	night.lamp.visible = true
	if beat==Beat.PORCH:
		f._black.modulate.a = 1.-smoothstep(.11,.91,t)
		if t<3.63:
			f._lens(Vector3(.012,1.29,5.47),Vector3(-.21,1.35,-4.9),62.)
		elif t<6.58:
			night.lamp.hide()
			f._lens(Vector3(-.60,.36,1.10),Vector3(.025,.080,2.52),32.)
		elif t<9.01:
			night.lamp.hide()
			f._lens(Vector3(.19,.66,-1.84),Vector3(.26,1.04,5.23),38.)
		else:
			_eyes()
	elif beat==Beat.PATH:
		_eyes()
	elif beat==Beat.LOWER:
		var crouch := smoothstep(.1,2.44,t)
		f._lens(bed.to_global(Vector3(-.372,.524,.559)),bed.to_global(Vector3(-.333,.22,-.047)),49.,crouch)
		if t>3.15:
			f._lens(bed.to_global(Vector3(-.22,.278,.571)),bed.to_global(Vector3(.025,.142,0)),32.)
	elif beat==Beat.DRAIN or beat==Beat.BANK:
		f._lens(bed.to_global(Vector3(0,.62,.59)),bed.to_global(Vector3(-.035,.113,.025)),42.)
	elif beat==Beat.RIBBON:
		f._lens(bed.to_global(Vector3(-.09,.4,.44)),bed.to_global(Vector3(.144,.224,-.08)),34.)
	elif beat==Beat.ECHO:
		if t<1.66:
			f._lens(bed.to_global(Vector3(-.139,.375,.443)),bed.to_global(Vector3(.09,.22,-.08)),35.)
		elif t<5.13:
			f._lens(Vector3(-.455,1.043,-2.41),Vector3(-.044,.556,-5.074),32.)
		elif t<9.18:
			var slide := 0. if f.still else .064*smoothstep(5.17,9.18,t)
			f._lens(bed.to_global(Vector3(-.31,.357,.622-slide)),bed.to_global(Vector3(.031,.19,0)),30.)
		else:
			f._lens(bed.to_global(Vector3(.267,.261,1.07)),bed.to_global(Vector3(-.12,.211,0)),33.)
	_lamp(t,u)


func _eyes() -> void:
	var head := Vector3(f.walking.x,Camp.EYE,f.walking.y)
	if not f.still:
		head.y += .012*sin(f._stride*TAU/.59)*f._sway
	var axis := Basis(Vector3.UP,f.yaw)*Basis(Vector3.RIGHT,f.pitch)
	f._lens(head,head-axis.z,62.)


func _lamp(t: float, u: float) -> void:
	var dest := bed.to_global(LAMP)
	if beat<=Beat.PATH:
		var camera := f.world.camera
		var sway := 0. if f.still else sin(f._stride*5.4)*f._sway
		# Keep the hand on the bail when he looks down at the path.
		var carried := Vector3(.347+.023*sway,-.064+.021*sway,-.584)
		var base := camera.transform*carried-Vector3.UP*Night.Lantern.TOP
		base.y = maxf(.11,base.y)
		night.lamp.set_at(base,f.yaw-.25,.043*sway+.014*sin(u*2.84),1.,.84,u)
	else:
		var lower := smoothstep(.15,2.31,t) if beat==Beat.LOWER else 1.
		var reach := 1.-smoothstep(2.36,3.08,t) if beat==Beat.LOWER else 0.
		var base := _last_pose.origin.lerp(dest,lower)+Vector3.UP*.113*sin(PI*lower)
		var turn := lerp_angle(_last_pose.basis.get_euler().y,PI+.27,lower)
		night.lamp.set_at(base,turn,0.,reach,lerpf(.84,.27,lower),u)
