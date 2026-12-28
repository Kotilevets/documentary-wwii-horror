extends RefCounted
## Resolve the forearm in skeleton coordinates after both hand targets
## have been solved. Only the garment receives a twist or cuff correction.

# The investigator's short sleeves share a static portrait surface.
# Bake the same axial shortening and reciprocal area into their rings.
static func contract(t: float, drive: float, lower: bool) -> Vector2:
	var radius := .33 if lower else .387
	var u := (t-(.382 if lower else .526))/radius
	var bell := maxf(.0,1.-u*u)
	var shorten := (.115 if lower else .171)*clampf(drive,.0,1.)
	var along := t-shorten*radius*u*bell*bell*bell
	var stretch := 1.-shorten*bell*bell*(1.-7.*u*u)
	return Vector2(along,1./sqrt(stretch))

static func grip(forearm: Basis, palm: Basis, side: float, pressure: float) -> Vector4:
	var axis := -forearm.y.normalized()
	var out := side*forearm.x.normalized()
	var hand := axis
	var angle := .0
	if palm.y.length_squared()>.5:
		hand = palm.y.normalized()
		# A projection through zero would flip atan2 by half a turn.
		# Limit the axial roll smoothly as the wrist bends across its axis.
		var sine := axis.dot(out.cross(palm.z.normalized()))
		angle = asin(clampf(sine,-.97,.97))*(.47+.27*pressure)
	return Vector4(hand.x,hand.y,hand.z,angle)


static func dress(rig: Skeleton3D, mat: ShaderMaterial) -> void:
	var captive := rig.get_bone_count()>=15
	var pressure: Vector2 = rig.get("load105") if "load105" in rig else Vector2.ZERO
	var palms: Array = rig.get("palm105") if "palm105" in rig else []
	for j in 2:
		var forearm := rig.get_bone_pose(4+2*j).basis
		var arm := -forearm.y*(.327 if captive else .31)
		var palm := Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
		if captive:
			palm = rig.get_bone_pose(13+j).basis
		elif palms.size()>j:
			palm = palms[j]
		var load105 := clampf(pressure[j],.0,1.)
		mat.set_shader_parameter(&"lower_l105" if j==0 else &"lower_r105",Vector4(arm.x,arm.y,arm.z,load105))
		mat.set_shader_parameter(&"palm_l105" if j==0 else &"palm_r105",grip(forearm,palm,2.*j-1.,load105))
