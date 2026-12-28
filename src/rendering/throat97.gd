extends RefCounted
## One collar coordinate frame per material. The X/Z vectors carry the
## radii of the opening. The Y vector spans the first 75 mm up the neck.
## Use explicit poses, independent of global transforms and frame timing.


static func opening(centre: Vector3, width: float, depth: float, rise: float, facing := true) -> Transform3D:
	var front := -1. if facing else 1.
	return Transform3D(Basis.from_scale(Vector3(front*width,rise,front*depth)),centre)


# The fitted coat ends at local Y=.525. Bury the lowest ring 19 mm
# inside that opening. Fetch the current material on each pose because a
# relief guard can inherit the same visual with a different identity.
static func uniform103(head: Node3D, coat: Node3D) -> void:
	var face := head as MeshInstance3D
	if not face or not coat: return
	var skin := face.material_override as ShaderMaterial
	if skin:
		bind_pose(skin,face,coat,Vector3(.0,.506,.006),.061,.064,.066,false)


static func street(material: ShaderMaterial, chest: Transform3D, width: float) -> void:
	var ring := opening(Vector3(.0,.492,-.006),.063*width,.062*(.27+.73*width),.087,false)
	material.set_shader_parameter(&"collar_frame97",chest*ring)


static func bind_pose(material: ShaderMaterial, head: Node3D, chest: Node3D,
		centre: Vector3, width: float, depth: float, rise: float, facing := true) -> void:
	var ring := opening(centre,width,depth,rise,facing)
	var frame := head.transform.affine_inverse()
	if chest!=null:
		frame = frame*chest.transform
		preload("res://src/rendering/contacts103.gd").collar(chest,centre,width,depth)
	material.set_shader_parameter(&"collar_frame97",frame*ring)
