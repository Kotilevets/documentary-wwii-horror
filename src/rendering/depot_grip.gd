extends RefCounted
## Both gloves follow the same rigid handle. Leave the feet on their
## ordinary stride and the jacket, webbing and head on the braced torso.
const Runner := preload("res://src/rendering/supply_runner.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
var error := 0.0
var _man: Runner


func _init(man: Runner) -> void:
	_man = man


## Combine with the weather or impact brace before advancing the gait.
## The knees bend as the crate is lowered, while the boots stay planted.
func bend(a: Vector3, b: Vector3, amount: float) -> float:
	var centre := _man.to_local((a + b) * 0.5)
	var low := 1.0 - smoothstep(0.82, 1.22, centre.y)
	var far := smoothstep(0.38, 0.66, -centre.z)
	var lean := 0.12 + 0.88 * low + 0.35 * far
	return minf(1.0, lean) * clampf(amount, 0.0, 1.0)


## Called after gait and webbing. The latch supplies only one contact,
## so the inside hand steadies the top board near it. The two men face
## the tailboard from its left and right ends respectively.
func reach(a: Vector3, b: Vector3, amount: float, effort_share := 1.) -> void:
	error = 0.0
	if amount <= 0.0:
		Arms.clear(_man)
		return
	var left := _man.to_local(a)
	var right := _man.to_local(b)
	if left.is_equal_approx(right):
		right.x += 0.26 if _man._index == 0 else -0.26
	if left.x > right.x:
		var swap := left
		left = right
		right = swap
	var axis := left.direction_to(right)
	for i in 2:
		var target := left if i == 0 else right
		Arms.reach(_man, i == 1, target, axis if i == 0 else -axis, amount, 1., effort_share, .023)
		if amount >= 1.0:
			# Measure the point actually bound by the sleeve shader. A
			# straight elbow at the reach limit can fall short of the target.
			var arm := _man.gait._patrol._arms[i]
			var joint: Vector4 = arm.get_instance_shader_parameter(&"joint")
			var actual := arm.to_global(Vector3(joint.y, joint.z, joint.w))
			error = maxf(error, actual.distance_to(_man.to_global(target)))
