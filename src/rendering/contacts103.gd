extends RefCounted
## Pass posed landmarks to the two receiving surfaces. Origins are in
## jacket and upper-arm space respectively, not in camera space.


static func _shirt(body: Node3D) -> MeshInstance3D:
	if not body or not body.has_meta(&"_stage_jacket102") or body.has_meta(&"_canvas103"):
		return null
	return body.get_meta(&"_stage_jacket102") as MeshInstance3D


static func collar(body: Node3D, centre: Vector3, width: float, depth: float) -> void:
	var shirt := _shirt(body)
	if shirt:
		shirt.set_instance_shader_parameter(&"neck_ring103",Vector4(centre.x,centre.y,centre.z,.5*(width+depth)))


static func sleeve(body: Node3D, arm: Node3D, fore: Node3D, width: float,
		panel: MeshInstance3D) -> void:
	var shirt := _shirt(body)
	if not shirt or not panel:
		return
	var root := Transform3D.IDENTITY if body==arm.get_parent() else body.transform
	var local := root.affine_inverse()
	var a := local*arm.position
	var b := local*fore.position
	var centre := -.061 if a.y>.8 else .0
	var left := a.x<centre
	var cap := Vector4(a.x,a.y,a.z,width*1.17)
	shirt.set_instance_shader_parameter(&"sleeve_l103" if left else &"sleeve_r103",cap)
	shirt.set_instance_shader_parameter(&"elbow_l103" if left else &"elbow_r103",b)
	# The inner seam sees the rounded side of the chest. Keep this
	# approximation inside the trunk, below the top of the deltoid.
	var inward := absf(a.x-centre)
	# Flexure85 transports both segments in elbow space. Use the actual
	# draw transform, including the hinge, after its bones have been posed.
	var draw := arm.transform*panel.get_parent_node_3d().transform*panel.transform
	var axes := draw.affine_inverse()*root
	var high := axes*Vector3(centre+(a.x-centre)*.34,a.y-.31*inward,.0)
	var low := axes*Vector3(centre+(a.x-centre)*.29,a.y-1.42*inward,.0)
	panel.set_instance_shader_parameter(&"rib_side103",Vector4(high.x,high.y,high.z,.61*inward))
	panel.set_instance_shader_parameter(&"rib_bottom103",low)
