extends RefCounted
## Human gait in the local forward (-Z) plane. Only visual joints move.
## The host, perception probes, sounds, step lengths and AI stay with Gait.
const ANKLE := 0.125
const SHIN := 0.375
const THIGH := 0.405
const HINGE := Vector3(0, -0.125, 0)
const Shoulders := preload("res://src/rendering/shoulders102.gd")
var _coat: MeshInstance3D
var _band: Node3D
var _breath := 0.0
var _phase103 := 0.0
var rise103 := 0.0
## Lean (degrees), shoulder swing, respiratory rate and idle eye movement.
var manner := Vector4(0, 1, 1, 1)
var _shoulders: Array[Node3D] = []
var _shoulder_y: Array[float] = []
var _arms: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
var _chest: Array[Node3D] = []
var _centres: Array[Transform3D] = []
var _head: Array[Node3D] = []
var _fittings: Array[Transform3D] = []
var _pivot := Vector3.ZERO
var _carry := Transform3D.IDENTITY
var _left_base: Transform3D
var _left_rest: Transform3D
var _signal_flex := 0.0
var _right_rest: Transform3D
var _right_base: Transform3D
var _right_elbow := 0.0
var _hand := Vector4.ZERO
var _shield := 0.0
var _free_lag109 := Vector2.ZERO
var equipped := false
# Local pivots of the fitted sleeve and its shader, in metres.
const SHOULDER := Vector3(-0.014, 0.259, 0.0)
const ELBOW := Vector3(0, 0.012, 0.023)
const PALM := Vector3(0, -0.294, -0.122)


func bind(visual: Node3D) -> void:
	_coat = visual.get_node("Coat")
	_band = visual.get_node_or_null("Armband")
	for side in ["L", "R"]:
		var leg := visual.get_node("Leg" + side) as MeshInstance3D
		_legs.append(leg)
		_rest.append(leg.transform)
		_arms.append(visual.get_node("Arm" + side))
		_shoulders.append(_arms.back())
	if _band:
		_shoulders.append(_band)
	for sleeve in _shoulders:
		_shoulder_y.append(sleeve.position.y)
	_left_base = _arms[0].transform
	_left_rest = _left_base
	_right_rest = _arms[1].transform
	_right_base = _right_rest
	for sleeve in _arms:
		sleeve.extra_cull_margin = maxf(sleeve.extra_cull_margin, 0.55)
	_breath = fposmod(visual.global_position.x * 2.3 + visual.global_position.z, TAU)
	_phase103 = _breath
	for key in ["Coat", "Gorget"]:
		var piece := visual.get_node_or_null(NodePath(key)) as Node3D
		if piece != null:
			_chest.append(piece)
			_centres.append(piece.transform)
	for key in ["Head", "Helmet", "Cap", "PlasterMask"]:
		var piece := visual.get_node_or_null(NodePath(key)) as Node3D
		if piece != null:
			_head.append(piece)
			_fittings.append(piece.transform)
			if key == "Head":
				_pivot = piece.position


## Rotate about the skull centre. All fittings, including the reversed
## police mask, retain their rest offset from the face. Always compose from
## the current stride or breathing pose so a held gaze cannot accumulate.
func face(angles: Vector2, tilt := 0.0) -> void:
	var turn := Basis(Vector3.UP, angles.x) * Basis(Vector3.RIGHT, angles.y)
	var frame := _carry * Transform3D(turn, _pivot - turn * _pivot)
	for i in _head.size():
		_head[i].transform = frame * _fittings[i]
		if tilt > 0.0 and _head[i].name == &"Helmet":
			_head[i].rotate_object_local(Vector3.RIGHT, 0.080 * tilt)
			_head[i].rotate_object_local(Vector3.BACK, 0.044 * tilt)
			_head[i].translate_object_local(Vector3(0, 0.004, 0.006) * tilt)
	if not _head.is_empty() and _head[0].name == &"Head":
		preload("res://src/rendering/throat97.gd").uniform103(_head[0],_coat,self)
	if _shield > 0.0 and _hand.w == 0.0:
		_cover(frame * (_pivot + Vector3(-0.006, 0.064, -0.212)))


## Solve the elbow on the outside of the ribcage and aim the palm at a
## point beyond the visor. The glove is part of the continuous sleeve.
func _cover(target: Vector3) -> void:
	var shoulder := _right_base * SHOULDER
	var weight := 1.0 if equipped else _shield
	shoulder += weight * (_carry.basis * Shoulders.reach(1.,_carry.basis.transposed()*(target-shoulder)))
	var above := ELBOW - SHOULDER
	var below := PALM - ELBOW
	var pole := _carry.basis * Vector3(0.66, -0.52, -1.0)
	var solution := _solve(above, below, shoulder, target, pole)
	# With equipment, grasp() interpolates from the held pose exactly once.
	var basis := _right_base.basis.slerp(solution[0], weight)
	_arms[1].transform = Transform3D(basis, shoulder - basis * SHOULDER)
	var hinge := lerpf(_right_elbow, solution[1], weight)
	_signal_flex = hinge
	_arms[1].set_instance_shader_parameter(&"joint", Vector4(hinge, 0, 0, 0))


const WRIST := Vector3(0, -0.246, -0.097)


## Both arms follow one rigid object. Solve to the wrist first. A short
## cuff blend then seats each glove around the wood in the sleeve shader.
func grasp(frame: Transform3D, free: float, idle: Gait.PatrolIdle = null) -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var sleeve := _arms[i]
		var weight := 1.0 if i == 0 else 1.0 - free
		if weight <= 0.0:
			sleeve.set_instance_shader_parameter(&"grasp", Vector4(side, 0, 0, 0))
			continue
		var hand := frame.translated_local(Vector3(0, 0, -0.355) if i == 0 else Vector3.ZERO)
		hand.basis *= Basis(Vector3.BACK, 1.13 if i == 0 else 0.065) * Basis(Vector3.RIGHT, 0.50 if i == 0 else 0.72)
		var spread := 0.0
		if idle and idle.reach > 0.0 and (i == 1 or not equipped):
			if not equipped:
				hand = sleeve.transform.translated_local(Vector3(0, -0.300, -0.120))
			hand = idle.palm(side, hand, _head[0].transform)
			spread = idle.reach if equipped else 1.0
			# pose() resets the three channels before each new solve.
			# Drape.z remains dedicated to free-swing lag, which is zero
			# on a fully solved open hand. Keep the existing instance count.
			var stop := idle.support109(side,hand,_head[0].transform)
			if not stop.is_zero_approx():
				sleeve.set_instance_shader_parameter(&"drape",Vector4(stop.x,stop.y,_free_lag109[i],stop.z))
		var offset := Vector3(0.037 * side, 0.054, 0.030).lerp(Vector3(0, 0.054, 0.023), spread)
		var wrist := hand * offset
		var joint := SHOULDER * Vector3(side, 1.0, 1.0)
		var source := _right_base if i == 1 else _left_base
		var shoulder := source * joint
		var lifted := _carry.basis * Shoulders.reach(side,_carry.basis.transposed()*(wrist-shoulder))
		# Blend socket translations alongside the arm orientations.
		shoulder = (sleeve.transform * joint).lerp(shoulder + lifted, weight)
		var above := ELBOW - joint
		var below := WRIST - ELBOW
		var pole := _carry.basis * Vector3(0.64 * side, -1.0, 0.44)
		var solution := _solve(above, below, shoulder, wrist, pole)
		var basis: Basis = solution[0]
		var flex: float = solution[1]
		if weight < 1.0:
			basis = sleeve.basis.slerp(basis, weight)
			flex = lerpf(_signal_flex, flex, weight)
		sleeve.transform = Transform3D(basis, shoulder - basis * joint)
		if i == 0 and _band:
			_band.transform = sleeve.transform.translated_local(Vector3.UP * 0.16)
		var local := sleeve.transform.affine_inverse() * hand
		var rot := local.basis.get_rotation_quaternion()
		sleeve.set_instance_shader_parameter(&"joint", Vector4(flex, local.origin.x, local.origin.y, local.origin.z))
		sleeve.set_instance_shader_parameter(&"glove_basis", Vector4(rot.x, rot.y, rot.z, rot.w))
		# Positive pressure is reserved for the long wooden stock.
		# Other prop handlers use negative pressure for a different grip.
		var pressure := weight*(1.-spread) if equipped else .0
		sleeve.set_instance_shader_parameter(&"grasp", Vector4(side, smoothstep(0.72, 1.0, weight), spread,pressure))


# The sleeves are independent draw calls. Pass the solved upper-arm axes
# back to the coat, in its own frame, after the last hand constraint.
static func pull104(chest: Basis, sleeve: Basis, side: float) -> Vector2:
	var pivot := SHOULDER * Vector3(side,1.,1.)
	var arm := chest.transposed() * (sleeve * (ELBOW-pivot).normalized())
	return Vector2(clampf(-arm.z*1.12,0.,1.),clampf(1.+arm.y,0.,1.))


func sync_yoke104() -> void:
	var chest := _coat.basis.orthonormalized()
	var left := pull104(chest,_arms[0].basis,-1.)
	var right := pull104(chest,_arms[1].basis,1.)
	# On the coat this otherwise unused slot defaults to (0,0,0,1).
	_coat.set_instance_shader_parameter(&"glove_basis",Vector4(left.x,left.y,right.x,1.+right.y))


static func _solve(above: Vector3, below: Vector3, shoulder: Vector3, target: Vector3, pole: Vector3) -> Array:
	var a := above.length()
	var b := below.length()
	var axis := shoulder.direction_to(target)
	var d := clampf(shoulder.distance_to(target), absf(a - b) + 0.01, a + b - 0.002)
	var along := (d * d + a * a - b * b) / (2.0 * d)
	var upper := axis * along + pole.slide(axis).normalized() * sqrt(maxf(0.0, a * a - along * along))
	var lower := axis * d - upper
	# The sleeve bends around local X. Its shoulder sits 14 mm to the
	# side of the elbow, so only the YZ projections rotate in the hinge.
	var top := Vector2(above.y,above.z)
	var bottom := Vector2(below.y,below.z)
	var cosine := (upper.dot(lower)-above.x*below.x)/maxf(.000001,top.length()*bottom.length())
	var angle := acos(clampf(cosine,-1.,1.))-top.angle_to(bottom)
	var bent := below.rotated(Vector3.RIGHT, angle)
	var aim := _frame(upper, lower) * _frame(above, bent).transposed()
	return [aim, angle]


static func _frame(upper: Vector3, lower: Vector3) -> Basis:
	var x := upper.cross(lower).normalized()
	var y := -upper.normalized()
	return Basis(x, y, x.cross(y))


## Quiet sentries breathe independently. Use rest positions to avoid drift.
func breathe(delta: float, standing: bool, run: float, talking := .0) -> void:
	# Integrate the change of pace, never multiply elapsed time by the
	# current speed. Keep phase continuous across the ends of strides.
	_breath += delta * lerpf(1.54 * manner.z, 3.42, run)
	var quiet := GameState.flag("reduce_motion")
	var air := preload("res://src/rendering/respiration103.gd").solve(self,
			(_breath-_phase103)/1.57,_phase103,run,talking,false,quiet)
	_coat.set_instance_shader_parameter(&"grasp",Vector4(air.x,air.y,0.,0.))
	rise103 = .0 if quiet else clampf(2.98*air.x-1.,-1.,1.)
	if not standing:
		return
	var rise := .0 if quiet else clampf(.0068*air.x-.0024,-.003,.003)
	for i in _chest.size():
		_chest[i].position.y = _centres[i].origin.y + rise
	_carry = Transform3D(Basis.IDENTITY, Vector3.UP * (0.6 * rise))
	for i in _shoulders.size():
		_shoulders[i].position.y = _shoulder_y[i] + rise
	_left_base = _left_rest
	_left_base.origin.y += rise
	_right_base = _right_rest
	_right_base.origin.y += rise
	if _hand.w > 0.0:
		signal_hand(_hand)


## Keep the shoulder seated in the jacket. Use the unmodified stride
## every time, including if a command arrives after this frame's gait.
func signal_hand(pose_data: Vector4) -> void:
	_hand = pose_data
	var arm := _right_base
	var weight := 1.0 if equipped and pose_data.w > 0.0 else pose_data.w
	var elbow := lerpf(_right_elbow, pose_data.y, weight)
	if weight > 0.0:
		var pivot := SHOULDER
		var anchor := arm * pivot
		# The raised stop signal opens away from the face.
		var outward := 0.72 * smoothstep(1.0, 1.43, pose_data.y)
		var aim := Basis(Vector3.UP, -outward) * Basis(Vector3.RIGHT, pose_data.x) * Basis(Vector3.BACK, pose_data.z)
		arm.basis = arm.basis.slerp(aim, weight)
		# Use the authored palm path as the target and the original
		# elbow as the pole, keeping the hand signal readable.
		var upper := arm.basis * (ELBOW - pivot)
		var palm := upper + arm.basis * (PALM - ELBOW).rotated(Vector3.RIGHT, elbow)
		var shift := weight * (_carry.basis * Shoulders.reach(1.,_carry.basis.transposed()*palm))
		if not shift.is_zero_approx() and upper.cross(palm-shift).length_squared()>.000001:
			var solve := _solve(ELBOW-pivot,PALM-ELBOW,shift,palm,upper)
			arm.basis = solve[0]
			elbow = solve[1]
			anchor += shift
		arm.origin = anchor - arm.basis * pivot
	_arms[1].transform = arm
	_signal_flex = elbow
	_arms[1].set_instance_shader_parameter(&"joint", Vector4(elbow, 0, 0, 0))


## Return ankle height, forward/back position, pitch and load (1 on ground).
## During support, local z grows by precisely the distance advanced. Over the
## remaining cycle use Hermite tangents matching that speed at both contacts.
static func wrist108(phase: float, swing: float, run: float, weight: float, side: float) -> float:
	var omega := lerpf(5.4,8.7,run)
	var response := omega*.048
	# Sinusoidal steady state of a critically damped second-order joint.
	var lag := 2.*atan(response)
	var raw := TAU*phase
	var delayed := cos(raw-lag)/(1.+response*response)
	return side*weight*clampf(.42*swing*(delayed-cos(raw)),-.145,.145)


static func foot(phase: float, stride: float, run: float) -> Vector4:
	var t := fposmod(phase, 1.0)
	var planted := lerpf(0.5, 0.341, run)
	var angle := 0.0
	var z := 0.0
	var lift := 0.0
	var travel := stride * planted
	var heel := 0.122 + 0.022 * run
	var toe := 0.24 + 0.27 * run
	if t <= planted:
		var s := t / planted
		z = stride * (2.0 * t - planted)
		angle = heel * (1.0 - smoothstep(0.0, 0.18, s)) - toe * smoothstep(0.79, 1.0, s)
	else:
		var s := (t - planted) / (1.0 - planted)
		var arc := sin(s * PI)
		var tangent := 2.0 * stride * (1.0 - planted)
		z = lerpf(travel, -travel, smoothstep(0, 1, s)) + tangent * s * (1.0 - s) * (1.0 - 2.0 * s)
		angle = lerpf(-toe, heel, smoothstep(0.28, 0.89, s)) - (0.12 + 0.24 * run) * arc
		lift = arc * arc * (0.068 + 0.114 * run) * (1.21 - 0.73 * s)
	# Roll on the heel or toe, keeping the outer corner of the sole in contact.
	var end := 0.093 if angle > 0 else -0.203
	var height := ANKLE * cos(angle) + end * sin(angle) + lift
	z += end * (1.0 - cos(angle)) + ANKLE * sin(angle)
	return Vector4(height, z, angle, float(t <= planted))


func pose(phase: float, stride: float, run: float, swing: float, weight: float, bob: float,
		brace := Vector4.ZERO) -> void:
	# A damped offset from arm swing velocity. Closed hands stay fixed
	# to the prop. The arm and coat are separate draws.
	var reduced108 := GameState.flag("reduce_motion")
	for i in 2:
		var lag := wrist108(phase,swing,run,weight,1. if i==0 else -1.) if not reduced108 else .0
		_free_lag109[i]=lag
		_arms[i].set_instance_shader_parameter(&"drape",Vector4(.0,.0,lag,.0))
	_shield = brace.y
	if weight <= 0.0 and brace == Vector4.ZERO:
		_left_base = _left_rest
		_right_base = _right_rest
		_right_elbow = 0.0
		for i in 2:
			_legs[i].transform = _rest[i]
			_legs[i].set_instance_shader_parameter(&"joint", Vector4.ZERO)
			_arms[i].set_instance_shader_parameter(&"joint", Vector4.ZERO)
		_coat.set_instance_shader_parameter(&"joint", Vector4.ZERO)
		_coat.set_instance_shader_parameter(&"ankles", Vector2.ZERO)
		for i in _chest.size():
			_chest[i].transform = _centres[i]
		_carry = Transform3D.IDENTITY
		if _hand.w > 0.0:
			signal_hand(_hand)
		return
	var quiet := GameState.flag("reduce_motion")
	var wave := cos(TAU * phase)
	var hem := Vector4.ZERO
	var ankles := Vector2.ZERO
	var sink := Vector3(0, -0.11, 0.031) * brace.x
	for i in 2:
		var offset := phase + 0.5 * i
		var point := foot(offset, stride, run)
		var origin := Vector2(point.x - bob, point.y)
		# Two-link inverse kinematics. The knee takes the forward solution.
		var to_hip := Vector2(0.844 + sink.y, sink.z) - origin
		var reach := maxf(to_hip.length(), 0.01)
		var direction := to_hip / reach
		var along := clampf((reach * reach + SHIN * SHIN - THIGH * THIGH) / (2.0 * reach), 0.0, SHIN)
		var bend := sqrt(maxf(0.0, SHIN * SHIN - along * along))
		var knee := direction * along + Vector2(direction.y, -direction.x) * bend
		# Stationary boots keep their exact positions as the knees fold.
		var shin := lerpf(-0.493 * brace.x, knee.angle(), weight)
		var upper := lerpf(0.541 * brace.x, (to_hip - knee).angle(), weight)
		var reference := swing * wave * (1.0 if i == 0 else -1.0)
		var turn := Basis(Vector3.RIGHT, reference)
		var at := Vector3(_rest[i].origin.x, lerpf(ANKLE, origin.x, weight), point.y * weight)
		_legs[i].transform = Transform3D(turn, at - turn * HINGE)
		var solved := Vector4(shin - reference, point.z * weight - reference, upper - reference, 0)
		_legs[i].set_instance_shader_parameter(&"joint", solved)
		# Tailor the two sides of the skirt to the knees under the cloth.
		var centre := Vector2(at.y, at.z) + Vector2.from_angle(shin) * SHIN
		hem[i] = centre.y - 0.124 * brace.x
		hem[i + 2] = centre.x - sink.y
		ankles[i] = lerpf(centre.y, at.z, clampf((centre.x - 0.45) / maxf(0.04, centre.x - at.y), 0, 1))
		var elbow := (0.18 + 0.61 * run + 0.098 * sin(offset * TAU + 0.55)) * weight
		if i == 1:
			_right_elbow = elbow
		else:
			elbow += brace.x * 0.55
		_arms[i].set_instance_shader_parameter(&"joint", Vector4(elbow, 0, 0, 0))
	_coat.set_instance_shader_parameter(&"joint", hem)
	_coat.set_instance_shader_parameter(&"ankles", ankles)
	# Counter-turn the torso relative to the advancing leg. The cap, mask
	# and skull rotate together. The chest torch keeps its gameplay aim.
	var lean := (0.025 + 0.07 * run) * weight + 0.32 * brace.x
	var yaw := 0.0 if quiet else (0.055 + 0.038 * run) * wave * weight
	# Keep character in the shoulders, upstream of the sleeves and grip.
	# Let a sprint, a signal or a defensive pose take precedence.
	if not quiet:
		var style := (1.0 - run) * (1.0 - maxf(brace.x, maxf(brace.y, _hand.w)))
		lean += deg_to_rad(manner.x) * weight * style
		yaw *= lerpf(1.0, manner.y, style)
	var pivot := Vector3(0, 0.91, 0)
	var shoulders := Basis(Vector3.UP, yaw + brace.z) * Basis(Vector3.RIGHT, -lean)
	# Gait has already swung both sleeves around their rest pivots.
	for i in 2:
		var arm := Vector3(-0.245 if i == 0 else 0.245, 1.434, 0) - pivot
		var shift := shoulders * arm - arm + sink
		if i == 0 and brace.x > 0:
			# The free arm steadies the torso; its band is sewn to it.
			var anchor := _arms[i].transform * Vector3(0.014, 0.259, 0)
			var spread := Basis(Vector3.BACK, -0.31 * brace.x) * Basis(Vector3.RIGHT, 0.27 * brace.x)
			var steady := Transform3D(spread, anchor - spread * anchor)
			_arms[i].transform = steady * _arms[i].transform
			if _band:
				_band.transform = steady * _band.transform
		_arms[i].position += shift
		if i == 0 and _band:
			_band.position += shift
	_left_base = _arms[0].transform
	_right_base = _arms[1].transform
	var chest := Transform3D(shoulders, pivot - shoulders * pivot + sink)
	for i in _chest.size():
		_chest[i].transform = chest * _centres[i]
	var turn_head := Basis(Vector3.UP, yaw * 0.19 + brace.z) * Basis(Vector3.RIGHT, -lean)
	_carry = Transform3D(turn_head, pivot - turn_head * pivot + sink)
	if _hand.w > 0.0:
		signal_hand(_hand)
