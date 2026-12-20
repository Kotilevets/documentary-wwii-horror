extends SkeletonModifier3D
## The imported patrol faces +Z, with its parent rotated by PI. Layer a
## fraction of the look on the neck and the rest on the skull, after the
## authored clip. Skeleton3D restores the unmodified pose after skinning.
var gait: Gait
var _waist := -1
var _neck := -1
var _head := -1


func _ready() -> void:
	var sk := get_skeleton()
	_waist = sk.find_bone("Spine02")
	_neck = sk.find_bone("neck")
	_head = sk.find_bone("Head")


func _process_modification_with_delta(_delta: float) -> void:
	if _neck < 0 or _head < 0 or not is_visible_in_tree() or not is_instance_valid(gait):
		return
	var sk := get_skeleton()
	var brace := gait.brace
	var torso := Quaternion.IDENTITY
	if _waist >= 0 and (brace.x > 0.0 or brace.z != 0.0):
		# Spine02 is the first joint above the pelvis. Let the stride
		# keep both feet, and carry the shoulders and neck together.
		torso = Quaternion(Vector3.UP, brace.z) * Quaternion(Vector3.RIGHT, 0.32 * brace.x)
		var waist := sk.get_bone_global_pose(_waist)
		waist.basis = Basis(torso) * waist.basis
		sk.set_bone_global_pose(_waist, waist)
	var angle := gait.look_angles()
	if angle == Vector2.ZERO:
		return
	var turn := Quaternion(Vector3.UP, angle.x) * Quaternion(Vector3.RIGHT, -angle.y)
	# The look is relative to the leaning torso.
	turn = torso * turn * torso.inverse()
	var share := Quaternion.IDENTITY.slerp(turn, 0.34)
	var neck := sk.get_bone_global_pose(_neck)
	neck.basis = Basis(share) * neck.basis
	sk.set_bone_global_pose(_neck, neck)
	var head := sk.get_bone_global_pose(_head)
	head.basis = Basis(turn * share.inverse()) * head.basis
	sk.set_bone_global_pose(_head, head)
