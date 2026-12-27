extends RefCounted
## Per-performer critically damped response in scene seconds. A second
## direction (for example accepting the bowl after a general idle pose)
## replaces the first target on that frame, starting at the same state.
## The articulation and full blink never pass through these filters.

const MAIN := &"_expression89"
const CHEEK := &"_cheek89"
const ACCENT := &"_accent89"
const SURPRISE := &"_surprise89"
const ALERT := &"_alert89"
const MAX_STEP := .46


class Motion:
	var owner_id: int
	var time := -INF
	var previous_time := -INF
	var start := Vector4.ZERO
	var speed := Vector4.ZERO
	var value := Vector4.ZERO
	var velocity := Vector4.ZERO

	func reset() -> void:
		time = -INF
		previous_time = -INF

	func sample(t: float, goal: Vector4, rise: Vector4, fall: Vector4, still := false) -> Vector4:
		if still or t<time or t-time>MAX_STEP:
			# Restore a posed shot directly. No velocity crosses cuts.
			time = t
			previous_time = t
			value = goal
			velocity = Vector4.ZERO
			return goal
		if t>time:
			start = value
			speed = velocity
			previous_time = time
			time = t
		var dt := time-previous_time
		if dt<=0.:
			value = goal
			return goal
		for i in 4:
			# Exact critically damped solution for a held target. Relaxation
			# is slower. Preserve velocity if the actor changes their mind.
			var rate := rise[i] if absf(goal[i])>absf(start[i]) else fall[i]
			var offset := start[i]-goal[i]
			var impulse := (speed[i]+rate*offset)*dt
			var decay := exp(-rate*dt)
			value[i] = goal[i]+(offset+impulse)*decay
			velocity[i] = (speed[i]-rate*impulse)*decay
		return value


static func _motion(mat: ShaderMaterial, channel: StringName) -> Motion:
	# A duplicated ShaderMaterial may initially share RefCounted metadata.
	var id := mat.get_instance_id()
	if mat.has_meta(channel):
		var current: Motion = mat.get_meta(channel)
		if current.owner_id==id:
			return current
	var track := Motion.new()
	track.owner_id = id
	mat.set_meta(channel,track)
	return track


static func reset(mat: ShaderMaterial) -> void:
	for key: StringName in [MAIN,CHEEK,ACCENT,SURPRISE,ALERT]:
		if mat.has_meta(key):
			mat.remove_meta(key)


static func direct(mat: ShaderMaterial, clock: float, target: Vector4, still: bool) -> void:
	if still:
		# Suppress incidental brow beats and side-to-side accents, retaining
		# the authored expression and the normal speech track.
		target.z = 0.
		target.w = 0.
	_motion(mat,MAIN).sample(clock,target,
			Vector4(16.,28.,31.,16.),Vector4(10.,12.,16.,10.),still)
	# Lower lid engages before the corners on a startle. On a smile it
	# follows the cheek. Eyelid closure still has priority in the shader.
	var cheek := target.x*(1.-.26*target.y)
	var lid := .52*maxf(0.,cheek)+.51*target.y-.16*maxf(0.,target.z)
	_motion(mat,CHEEK).sample(clock,Vector4(cheek,lid,target.y,target.x),
			Vector4(11.8,25.,8.1,7.3),Vector4(8.7,12.,6.4,6.1),still)
	_apply(mat,clock)


static func _current(mat: ShaderMaterial, channel: StringName, clock: float) -> Motion:
	if mat.has_meta(channel):
		var curve: Motion = mat.get_meta(channel)
		if curve.owner_id==mat.get_instance_id() and curve.time==clock:
			return curve
	return null


static func _apply(mat: ShaderMaterial, clock: float) -> void:
	# Two directions can arrive in either order. Always read the original
	# filtered samples. Never feed an already mixed value back into a track.
	var body := _current(mat,MAIN,clock)
	var detail := _current(mat,ACCENT,clock)
	var main := body.value if body else Vector4.ZERO
	var soft := _current(mat,CHEEK,clock).value if body else Vector4.ZERO
	main.y = clampf(main.y,.0,1.)
	# Compare the fast expression with its slower settling pose, not with
	# the previous frame. Each difference decays to zero on a held cue.
	if detail:
		soft.w = .48*soft.w+.82*detail.value.z
		# Older close-ups pair a weak global smile with a full local one.
		# Make them one expression, including the follow-through at the lid.
		var eye := .52*maxf(0.,soft.x)
		main.x = .48*main.x+.82*detail.value.x
		soft.x = .48*soft.x+.82*detail.value.y*(1.-.26*main.y)
		soft.y += .52*maxf(0.,soft.x)-eye
	main.x = clampf(main.x,-1.,1.)
	soft.x = clampf(soft.x,-1.,1.)
	var reaction := Vector2(main.y-soft.z,main.x-clampf(soft.w,-1.,1.))
	mat.set_shader_parameter(&"transition100",reaction.clamp(Vector2(-.6,-.6),Vector2(.6,.6)))
	mat.set_shader_parameter(&"action84",main)
	mat.set_shader_parameter(&"response89",Vector2(soft.x-main.x,soft.y))


static func accent(mat: ShaderMaterial, clock: float, target: float, key := &"smile") -> void:
	var still := GameState.flag("reduce_motion")
	if key==&"smile":
		var state := _motion(mat,ACCENT).sample(clock,Vector4(target,target,target,0.),
				Vector4(15.,10.4,7.3,1.),Vector4(11.,8.,6.1,1.),still)
		mat.set_shader_parameter(key,state.x)
		_apply(mat,clock)
	else:
		var state := _motion(mat,SURPRISE).sample(clock,Vector4(target,0.,0.,0.),
				Vector4(25.,1.,1.,1.),Vector4(11.,1.,1.,1.),still)
		mat.set_shader_parameter(key,state.x)


static func alarm(mat: ShaderMaterial, clock: float, target: float) -> float:
	var state := _motion(mat,ALERT).sample(clock,Vector4(target,0.,0.,0.),
			Vector4(27.,1.,1.,1.),Vector4(13.,1.,1.,1.),GameState.flag("reduce_motion"))
	return clampf(state.x,.0,1.)
