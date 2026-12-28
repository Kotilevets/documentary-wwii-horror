extends RefCounted
## SupplyRunner's unarmed sleeves share the patrol's elbow hinge, cuff and
## five-digit glove shader. All inputs are in the runner's frame, not the
## bobbing Visual or the world. Call after gait and before drawing the props.
const Runner := preload("res://src/rendering/supply_runner.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")


## along points through the handle from the little finger towards the thumb.
## Roll about it until the heel of the palm faces the elbow. This keeps the
## wrist attached both with an upright handle and a horizontal spoon.
static func _hand(side: float, along: Vector3, to_elbow: Vector3) -> Basis:
	var z := -along.normalized() if not along.is_zero_approx() else Vector3.DOWN
	var x := to_elbow.cross(z)
	if x.length_squared() < 0.00001:
		x = Vector3.RIGHT.slide(z) if absf(z.x) < 0.9 else Vector3.UP.slide(z)
	x = x.normalized()
	return Basis(x, z.cross(x), z) * Basis(Vector3.BACK, side * 0.575)


static func reach(man: Runner, right: bool, grip: Vector3, along: Vector3, weight: float,
		pressure := 1., load_share := 1., radius107 := .0,
		normal107 := Vector3.ZERO, edge107 := Vector2.ZERO) -> void:
	var gait := man.gait
	var stride := gait._patrol
	var arm := stride._arms[1 if right else 0]
	weight = clampf(weight, 0.0, 1.0)
	if weight <= 0.0:
		arm.set_instance_shader_parameter(&"grasp", Vector4.ZERO)
		arm.set_instance_shader_parameter(&"drape", Vector4.ZERO)
		return
	# Request a fresh neutral pose even on stationary ticks. Gait clears
	# the previous glove bindings before the next pair of reach calls.
	gait._rubbing = true
	var side := 1.0 if right else -1.0
	var joint := Stride.SHOULDER * Vector3(side, 1, 1)
	var source := stride._right_base if right else stride._left_base
	if right and gait.brace.y > 0.0:
		source = arm.transform
	var shoulder := source * joint
	var pole := stride._carry.basis * Vector3(side * 0.66, -1.0, 0.38)
	var local := gait._visual.transform.affine_inverse()
	var centre := local * grip
	var hand := _hand(side, local.basis * along, shoulder + 0.19 * pole - centre)
	var offset := hand * Vector3(side * 0.037, 0.057, 0.037)
	# Hold the grip frame fixed while the sleeve follows the shoulder.
	var chest := stride._carry.basis
	shoulder += weight * (chest * Stride.Shoulders.reach(side,chest.transposed()*(centre+offset-shoulder)))
	var delta := centre + offset - shoulder
	var above := Stride.ELBOW - joint
	var below := Stride.WRIST - Stride.ELBOW
	# Stop at full extension instead of stretching the glove away from
	# its cuff. Avoid an undefined elbow plane on a degenerate target.
	var axis := delta.normalized() if not delta.is_zero_approx() else Vector3.FORWARD
	var wrist := shoulder + axis * clampf(delta.length(), 0.096, above.length() + below.length() - 0.002)
	if pole.cross(axis).length_squared() < 0.00001:
		pole = Vector3.FORWARD
	var solution := Stride._solve(above, below, shoulder, wrist, pole)
	var aim: Basis = solution[0]
	var flex: float = solution[1]
	var basis := aim
	if weight < 1.0:
		basis = source.basis.slerp(aim, weight)
		var bent: Vector4 = arm.get_instance_shader_parameter(&"joint")
		flex = lerpf(bent.x, flex, weight)
	arm.transform = Transform3D(basis, shoulder - basis * joint)
	stride.sync_yoke104()
	# Express the grip relative to the *solved* sleeve. During release
	# the fingers then follow the moving forearm instead of staying put.
	var back := aim.transposed()
	var at := joint + back * (wrist - offset - shoulder)
	# Only the coat uses the drape slot for cloth. On the arm, it holds the obstacle.
	# Glove Z is minus the handle axis or minus the wallet's long edge.
	var stop107 := Vector4(.0,.0,.0,radius107)
	if not normal107.is_zero_approx():
		var flat := hand.transposed() * (local.basis * normal107).normalized()
		stop107 = Vector4(flat.x,flat.y,edge107.x,edge107.y)
	arm.set_instance_shader_parameter(&"drape",stop107)
	var q := (back * hand).get_rotation_quaternion()
	arm.set_instance_shader_parameter(&"joint", Vector4(flex, at.x, at.y, at.z))
	arm.set_instance_shader_parameter(&"glove_basis", Vector4(q.x, q.y, q.z, q.w))
	# Binding, finger closure and muscle tension are independent. The
	# palm can stay on the handle while the fingers release the weight.
	var open := 1.-clampf(pressure,.0,1.)
	var effort := weight*(.16+.21*(1.-open)+.63*clampf(load_share,.0,1.))
	arm.set_instance_shader_parameter(&"grasp",Vector4(side,smoothstep(.18,1.,weight),open,-effort))


## Call after gait.rest() when resetting the scene between ticks.
static func clear(man: Runner) -> void:
	for arm in man.gait._patrol._arms:
		arm.set_instance_shader_parameter(&"grasp", Vector4.ZERO)
		arm.set_instance_shader_parameter(&"drape", Vector4.ZERO)
	man.gait._rubbing = false
