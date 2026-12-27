extends RefCounted
## Dynamics in the local millimetre frame shared by portrait.gd and oral89.
const STATE := &"_oral_contact90"
const ZERO := [Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO]
static var _idle := PackedVector4Array(ZERO)


static func _clear(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(&"labial90",_idle)
	mat.set_shader_parameter(&"lingual90",_idle)
	mat.set_shader_parameter(&"pressure90",Vector4.ZERO)
	mat.set_shader_parameter(&"jaw90",.0)
	mat.set_shader_parameter(&"cheek98",Vector4.ZERO)


static func reset(mat: ShaderMaterial) -> void:
	if mat.has_meta(STATE):
		mat.remove_meta(STATE)
		_clear(mat)


# Current jaw travel, corner rounding, lip compression and lower-lip bite.
# Keep this kinematic drive independent of integration history. Soft tissue
# follows the delayed speech track in the shader, even on an absolute seek.
static func cheek_drive98(cue: Vector4, voice: float, excursion: float) -> Vector4:
	var seal := clampf(cue.x,.0,1.)
	var free := 1.-seal
	var travel := clampf(voice,.0,1.)*free*clampf(excursion/8.35,.67,1.22)
	return Vector4(travel,clampf(cue.y,-1.,1.)*free,seal,clampf(cue.z,.0,1.)*free)


static func drive(mat: ShaderMaterial, clock: float, cue: Vector4, voice: float,
		excursion: float = 8.35, clip: String = "") -> void:
	var solver: Solver = mat.get_meta(STATE) if mat.has_meta(STATE) else null
	if clock < .0 or (solver and solver.idle_clock != -INF and solver.idle_clock != clock and
			solver.idle_frame != Engine.get_process_frames()):
		reset(mat)
		solver = null
	if clock < .0:
		return
	if voice <= .0001 and cue == Vector4.ZERO:
		if solver and solver.idle_clock != clock:
			if solver.owner_id == mat.get_instance_id():
				solver.idle_clock = clock
				solver.idle_frame = Engine.get_process_frames()
				_clear(mat)
			else:
				reset(mat)
		return
	if not solver or solver.owner_id != mat.get_instance_id():
		solver = Solver.new()
		solver.owner_id = mat.get_instance_id()
		mat.set_meta(STATE,solver)
	var restore := solver.idle_clock != -INF
	solver.idle_clock = -INF
	if not solver.sample(clock,cue,voice,excursion,clip) and not restore:
		return
	mat.set_shader_parameter(&"labial90",solver.labial)
	mat.set_shader_parameter(&"lingual90",solver.lingual)
	mat.set_shader_parameter(&"pressure90",solver.pressure)
	mat.set_shader_parameter(&"jaw90",solver.jaw)
	mat.set_shader_parameter(&"cheek98",cheek_drive98(cue,voice,excursion))


class Solver:
	var owner_id: int
	var idle_clock := -INF
	var idle_frame := -1
	var labial := PackedVector4Array(ZERO)
	var lingual := PackedVector4Array(ZERO)
	var pressure := Vector4.ZERO
	var jaw := .0

	# Five sagittal sections. D denotes the local depth measured into the
	# mouth from the facial surface, with the bend of the dental arch removed.
	# The first and last sections continue the tongue grid beyond its tip.
	const U := 0
	const L := 5
	const T := 10
	const B := 15
	const H := 1./120.
	const LIMIT := .125
	const LIP := .98
	const MAXILLA := 4.32
	const MANDIBLE := 6.64
	const TOP := -2.47
	const BOTTOM := -3.09
	const MASS := [.83,1.04,.68,1.54]
	const STIFFNESS := [14800.,13300.,10100.,11300.]
	const DAMPING := [173.,189.,128.,221.]

	var position := PackedVector2Array()
	var velocity := PackedVector2Array()
	var target := PackedVector2Array()
	var _free := PackedVector2Array()
	var _origin := PackedVector2Array()
	var _drive := PackedVector2Array()
	var _stiff := PackedFloat32Array()
	var _inverse := PackedFloat32Array()
	var _mass := PackedFloat32Array()
	var _clock := -INF
	var _cue := Vector4.ZERO
	var _voice := .0
	var _stroke := .0
	var _clip := ""
	var _saved: Array = []
	var _load := Vector4.ZERO
	var _reaction := .0
	var _rate := .0
	var _drop := .0
	var _old_drop := .0
	var _swing := Vector2.ZERO
	var _previous_swing := Vector2.ZERO


	func _init() -> void:
		for a in [position,velocity,target,_free,_origin,_drive]:
			a.resize(20)
		for row in 4:
			var m: float = MASS[row]
			var k: float = STIFFNESS[row]
			var b: float = DAMPING[row]
			_stiff.append(k*H*H/m)
			_inverse.append(1./(1.+(k*H*H+b*H)/m))
			_mass.append(1./m)


	# Kinematic reference for the lip rolls and the two rows of tongue tissue.
	# All outputs are relative to the original animation, which retains the
	# actor-specific smile, proportions, breathing and performance timing.
	func _targets(cue: Vector4, aperture: float, stroke: float) -> void:
		var open := aperture*(1.-cue.x)
		var travel := open*stroke
		var angle := (travel+jaw)/104.
		var s := sin(angle)
		var c := cos(angle)-1.
		_swing = Vector2(-39.09*c-104.*s,-104.*c+39.09*s)
		var lip_travel := travel*1.28
		var pucker := maxf(cue.y,.0)
		var spread := maxf(-cue.y,.0)
		var roll := open*(1.-open)*4.3
		for j in 5:
			var x := 10.*(j-2)
			var edge := 1.-.00108*x*x
			var width := 1.-.00084*x*x
			var arch_y := -.034*x-.0049*x*x
			var fold := (.72-3.68*cue.y-.93*cue.x-roll)*width
			var y := arch_y+.98+.63*open+.32*cue.z
			var low := arch_y-.98+(.35*spread+2.35*cue.z-lip_travel)*edge
			target[U+j] = Vector2(y,fold-1.95*pucker*edge)
			target[L+j] = Vector2(low,fold+(2.47*cue.z+.22*travel-1.1*pucker)*edge)
			# The maxilla is fixed. Only the lower tooth row and tongue root
			# rotate with the mandible. Use the nominal incisor lever arm.
			var ty := -1.44-.00716*x*x
			var lift := cue.w*(1.-cue.x)*(1.-smoothstep(6.,16.,absf(x)))
			var sulcus := .54*exp(-x*x/2.43)
			var high := Vector2(ty-.0023*x*x,11.01+.0118*x*x+sulcus)
			var back := Vector2(-6.3-.00946*x*x,9.84-.00345*minf(x*x,100.)+sulcus)
			target[T+j] = high+Vector2(4.35,-1.97)*lift+.58*_swing
			target[B+j] = back+Vector2(4.35,-1.97)*lift*.49+.58*_swing
			# Muscle activation adds strain. Keep it out of the reference
			# so the corrected mesh has visible pressure and release.
			var seal := .61*cue.x*edge
			_free[U+j] = target[U+j]+Vector2(-seal,.21*cue.x)
			_free[L+j] = target[L+j]+Vector2(seal-jaw*edge,.38*jaw+.44*cue.z*edge)
			_free[T+j] = target[T+j]+Vector2(.68*lift,-1.08*lift)
			_free[B+j] = target[B+j]+Vector2(.39*lift,-.32*lift)


	# Backward Euler on the mass/spring/damper at each attachment, carrying
	# most of the imposed displacement with the muscle to keep fast releases.
	func _predict(initial: bool) -> void:
		for row in 4:
			var coeff := _stiff[row]
			var inverse := _inverse[row]
			for j in 5:
				var k := 5*row+j
				if initial:
					_origin[k] = _free[k]
					position[k] = _free[k]
					_drive[k] = Vector2.ZERO
					continue
				var offset := .83*(target[k]-_drive[k])
				var start := position[k]+offset
				_origin[k] = position[k]
				_drive[k] = offset
				var next := start+(velocity[k]*H+(_free[k]-start)*coeff)*inverse
				position[k] = _free[k]+(next-_free[k]).limit_length(1.1)


	# Compliant shear links along both lips and the tongue. The reference
	# length and shear follow the actor's articulation, not the neutral face.
	func _links() -> void:
		for row in 4:
			for j in 4:
				var a := 5*row+j
				var b := a+1
				var error := (position[b]-target[b])-(position[a]-target[a])
				position[a] += error*.107
				position[b] -= error*.107
		for j in 5:
			var error := (position[T+j]-target[T+j])-(position[B+j]-target[B+j])
			var move := error*.32/(_mass[2]+_mass[3])
			position[T+j] -= move*_mass[2]
			position[B+j] += move*_mass[3]

	# Project a finite-thickness sample against one side of a tooth row.
	# The rounded cap at the cutting edge leaves a passage between rows.
	# A moving boundary drags the tissue along its tangent up to mu*lambda.
	func _crown(k: int, lower: bool, inside: bool, slide := true) -> void:
		var point := position[k]
		var edge_y := BOTTOM+_swing.x if lower else TOP
		var gap := point.x-edge_y if lower else edge_y-point.x
		var r := .87 if inside else 1.58
		if gap>=r:
			return
		var wall := MANDIBLE+_swing.y if lower else MAXILLA
		if inside:
			wall += 1.12 if lower else 4.05
		var radius := sqrt(maxf(.0,r*r-maxf(.0,gap)*maxf(.0,gap)))
		var sign_d := 1. if inside else -1.
		var distance := (point.y-wall)*sign_d
		var depth := radius-distance
		if depth<=.0:
			return
		var shift := _swing-_previous_swing if lower else Vector2.ZERO
		var tangent := point.x-_origin[k].x-shift.x
		var friction := clampf(tangent,-.21*depth,.21*depth) if slide else .0
		# Reproject on the rounded tip after tangential sliding.
		gap += -friction if lower else friction
		if gap>0.:
			depth = maxf(.0,sqrt(maxf(.0,r*r-gap*gap))-distance)
		else:
			depth = r-distance
		position[k] = Vector2(point.x-friction,point.y+sign_d*depth)
		if inside:
			_load.z = maxf(_load.z,depth)
		else:
			_load.y = maxf(_load.y,depth)
		if lower:
			# Generalized force on the mobile jaw along its hinge tangent.
			_reaction += friction-sign_d*depth*.38


	# Hard non-penetration for both opposing lip rolls, with friction in
	# depth. Their masses differ, so the two lips do not separate equally.
	func _seal(j: int) -> void:
		var a := U+j
		var b := L+j
		var delta := position[a]-position[b]
		var dist := 2.*LIP-delta.x
		if dist<=.0:
			return
		var slip := delta.y-(_origin[a].y-_origin[b].y)
		var correction := Vector2(dist,-clampf(slip,-.28*dist,.28*dist))/(_mass[0]+_mass[1])
		position[a] += correction*_mass[0]
		position[b] -= correction*_mass[1]
		_load.x = maxf(_load.x,dist)
		_reaction += .36*dist


	# The inner faces of the lips can meet the tongue through the opening.
	# Use the shorter axis of the wet labial pad when the tip passes its rim.
	func _soft(lip: int, tip: int, row: int) -> void:
		var delta := position[tip]-position[lip]
		if delta.y>=4.72 or absf(delta.x)>=1.67:
			return
		var depth := 4.72*sqrt(maxf(.0,1.-delta.x*delta.x/2.7889))-delta.y
		if depth<=.0:
			return
		var slip := delta.x-(_origin[tip].x-_origin[lip].x)
		var correction := Vector2(-clampf(slip,-.14*depth,.14*depth),depth)/(_mass[row]+_mass[2])
		position[tip] += correction*_mass[2]
		position[lip] -= correction*_mass[row]
		_load.w = maxf(_load.w,depth)


	func _contacts() -> void:
		for j in 5:
			_seal(j)
			_soft(U+j,T+j,0)
			_soft(L+j,T+j,1)
			_crown(U+j,false,false)
			_crown(L+j,false,false)
			_crown(L+j,true,false)
			_crown(T+j,false,true)
			_crown(T+j,true,true)
			_crown(B+j,false,true)
			_crown(B+j,true,true)
			# Sliding along an incisor must not reopen the lip constraint.
			if position[U+j].x-position[L+j].x<2.*LIP-.00001:
				_seal(j)
				_crown(U+j,false,false,false)
				_crown(L+j,false,false,false)
				_crown(L+j,true,false,false)
			var roof := 1.41-.4*(j-2)*(j-2)
			var lift := position[T+j].x-roof
			if lift>.0:
				var slip := position[T+j].y-_origin[T+j].y
				position[T+j] -= Vector2(lift,clampf(slip,-.16*lift,.16*lift))
				_load.z = maxf(_load.z,lift)


	func _step(cue: Vector4, voice: float, stroke: float, initial: bool) -> void:
		# The actuator rotates a single rigid lower arch. Jaw inertia and
		# contact forces feed back as a small extra excursion at the incisors.
		_old_drop = _drop
		_drop = voice*(1.-cue.x)*stroke
		if initial:
			jaw = .0
			_rate = .0
			pressure = Vector4.ZERO
		else:
			_rate = (_rate+H*(1260.*_reaction-7290.*jaw)-.081*(_drop-_old_drop)/H)/(1.+H*144.+H*H*7290.)
			var proposed := jaw+_rate*H
			jaw = clampf(proposed,maxf(-_drop,-.45),.51)
			if jaw!=proposed:
				_rate = .0
		_previous_swing = _swing
		_drive = target.duplicate()
		_targets(cue,voice,stroke)
		if initial:
			_previous_swing = _swing
		_predict(initial)
		_reaction = .0
		_load = Vector4.ZERO
		for iteration in 2:
			_links()
			_contacts()
		for i in 20:
			var movement := position[i]-_origin[i]-_drive[i]
			velocity[i] = Vector2.ZERO if initial else (movement/H).limit_length(98.)
		var signal90 := (_load*Vector4(1.16,1.25,1.2,1.7)).clamp(Vector4.ZERO,Vector4.ONE)
		pressure = signal90 if initial else pressure.lerp(signal90,.61)


	func _output() -> void:
		for j in 5:
			var u := position[U+j]-target[U+j]
			var l := position[L+j]-target[L+j]
			var tip := position[T+j]-target[T+j]
			var body := position[B+j]-target[B+j]
			labial[j] = Vector4(u.x,u.y,l.x,l.y)
			lingual[j] = Vector4(tip.x,tip.y,body.x,body.y)


	# Multiple directors may set the same actor on one frame. Keep just the
	# start of that frame, never a cache indexed by the length of a clip.
	func _save() -> void:
		_saved = [_clock,_cue,_voice,_stroke,_clip,position.duplicate(),velocity.duplicate(),
				target.duplicate(),pressure,jaw,_rate,_reaction,_drop,_swing]


	func _restore() -> void:
		_clock = _saved[0]
		_cue = _saved[1]
		_voice = _saved[2]
		_stroke = _saved[3]
		_clip = _saved[4]
		position = _saved[5].duplicate()
		velocity = _saved[6].duplicate()
		target = _saved[7].duplicate()
		pressure = _saved[8]
		jaw = _saved[9]
		_rate = _saved[10]
		_reaction = _saved[11]
		_drop = _saved[12]
		_swing = _saved[13]


	func sample(clock: float, cue: Vector4, voice: float, stroke := 8.35, clip := "") -> bool:
		voice = clampf(voice,.0,1.)
		if clock==_clock and clip==_clip and _cue==cue and _voice==voice and _stroke==stroke:
			return false
		if clock==_clock and not _saved.is_empty():
			_restore()
		else:
			_save()
		var elapsed := clock-_clock
		if elapsed<=.0 or elapsed>LIMIT or clip!=_clip or _stroke!=stroke:
			_step(cue,voice,stroke,true)
		else:
			# Advance on an absolute 120 Hz grid. A rendered frame between
			# ticks never adds a second integration step.
			var start := floori(_clock/H+.0000001)
			var stop := floori(clock/H+.0000001)
			for n in range(start+1,stop+1):
				var t := clampf((n*H-_clock)/elapsed,.0,1.)
				_step(_cue.lerp(cue,t),lerpf(_voice,voice,t),stroke,false)
		_clock = clock
		_cue = cue
		_voice = voice
		_stroke = stroke
		_clip = clip
		_output()
		return true
