extends RefCounted
## One collar coordinate frame per material. The X/Z vectors carry the
## radii of the opening. The Y vector spans the first 75 mm up the neck.
## Fit in local space. Only inertial loads use the sampled world pose.


const Neck := preload("res://src/rendering/neck104.gd")


static func opening(centre: Vector3, width: float, depth: float, rise: float, facing := true) -> Transform3D:
	var front := -1. if facing else 1.
	return Transform3D(Basis.from_scale(Vector3(front*width,rise,front*depth)),centre)


# The fitted coat ends at local Y=.525. Bury the lowest ring 19 mm
# inside that opening. Fetch the current material on each pose because a
# relief guard can inherit the same visual with a different identity.
static func uniform103(head: Node3D, coat: Node3D, actor: Object = null) -> void:
	var face := head as MeshInstance3D
	if not face or not coat: return
	var skin := face.material_override as ShaderMaterial
	if skin:
		bind_pose(skin,face,coat,Vector3(.0,.506,.006),.061,.064,.066,false,&"_respiratory104",actor)


static func street(material: ShaderMaterial, chest: Transform3D, width: float) -> void:
	var ring := opening(Vector3(.0,.492,-.006),.063*width,.062*(.27+.73*width),.087,false)
	material.set_shader_parameter(&"collar_frame97",chest*ring)


static func walker104(material: ShaderMaterial, actor: Skeleton3D, pose: Transform3D, air: Vector2) -> void:
	var world := actor.global_transform if actor.is_inside_tree() else actor.transform
	var axes := world.basis*actor.get_bone_pose(0).basis
	Neck.bind(material,actor,axes,world*pose,&"_respiratory104",air)


static func bind_pose(material: ShaderMaterial, head: Node3D, chest: Node3D,
		centre: Vector3, width: float, depth: float, rise: float, facing := true,
		slot := &"_respiratory104", actor: Object = null) -> void:
	var ring := opening(centre,width,depth,rise,facing)
	var frame := head.transform.affine_inverse()
	if chest!=null:
		frame = frame*chest.transform
		preload("res://src/rendering/contacts103.gd").collar(chest,centre,width,depth)
	material.set_shader_parameter(&"collar_frame97",frame*ring)
	# Collar geometry stays in mesh space. Only the motion solver needs
	# the shared parent transform to see the acceleration of a whole actor.
	var parent := head.get_parent() as Node3D
	var world := Transform3D.IDENTITY
	if parent:
		world = parent.global_transform if parent.is_inside_tree() else parent.transform
	if not actor:
		actor = chest if chest else parent
	var axes := world.basis*(chest.basis if chest else Basis.IDENTITY)*ring.basis
	var actual := Vector2.INF
	if slot!=Neck.PARTNER and actor and actor.has_meta(&"_air103"):
		actual = actor.get_meta(&"_air103")
	Neck.bind(material,actor,axes,world*head.transform,slot,actual)
