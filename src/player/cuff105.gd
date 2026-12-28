extends RefCounted
## Local +Z points from the wrist to the elbow. Morph the common mesh,
## including its lining and button, without replacing instance materials.
enum Mode { LOAD, RADIAL, DORSAL, GATHER }

static func offset(p: Vector3, mode: int) -> Vector3:
	var z := p.z
	var rim := 1.-smoothstep(.043,.106,z)
	if mode==Mode.LOAD:
		var belly := smoothstep(.058,.148,z)*(1.-smoothstep(.175,.318,z))
		var wrist := smoothstep(.025,.056,z)*(1.-smoothstep(.06,.129,z))
		var radial := Vector3(p.x,p.y,.0).normalized()
		var fold := (.188-z)*.072*belly
		var muscle := .0026+.0021*radial.x-.0013*radial.y
		var tendon := .0008*cos(5.*atan2(p.y,p.x))
		return radial*(belly*muscle+wrist*tendon)+Vector3.BACK*fold
	if mode==Mode.GATHER:
		return Vector3.BACK*.014*(1.-smoothstep(.034,.12,z))
	var axis := Vector3.RIGHT if mode==Mode.RADIAL else Vector3.UP
	# Linearised rotation about the wrist. The bend decays before the
	# first large fold. Keep the inside lining outside the wrist volume.
	return rim*(axis*(z*.29)-Vector3.BACK*(axis.dot(p)*.49))


static func build(surface: SurfaceTool) -> ArrayMesh:
	# Normals are regenerated on each target, once for all instances.
	var wool := surface.commit()
	var arrays := wool.surface_get_arrays(0)
	var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	# Octahedral packing stores unit normals. A delta normal would lose
	# its length in that encoding, producing spikes in the highlights.
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var targets: Array[Array] = []
	for mode in Mode.size():
		mesh.add_blend_shape(Mode.keys()[mode])
		var target := SurfaceTool.new()
		target.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in base:
			target.add_vertex(p+offset(p,mode))
		for id in indices:
			target.add_index(id)
		target.generate_normals()
		var morph := target.commit_to_arrays()
		morph[Mesh.ARRAY_INDEX]=null
		targets.append(morph)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,targets)
	mesh.surface_set_material(0,wool.surface_get_material(0))
	return mesh


static func fit(sleeve: MeshInstance3D, wrist: Skeleton3D, amount: float, shape: Vector4, contact: Transform3D,
		pads := PackedVector4Array()) -> void:
	var hand := sleeve.transform.affine_inverse()*wrist.transform
	var axis := hand.basis.z.normalized()
	var gather := .25*(1.-axis.z)
	# Contract the cuff before displacing skin. The hem is at 10 mm,
	# slides by at most 14 mm and tilts on the loaded side.
	for finger in pads:
		var centre := hand*Vector3(finger.x,finger.y,finger.z)*.001
		var reach := finger.w*.001
		if centre.z+reach<.003 or centre.z-reach>.08: continue
		var side := Vector2(centre.x,centre.y)
		var near := 1.-smoothstep(.030,.038,side.length()-reach)
		var hem := .009-.49*side.dot(Vector2(axis.x,axis.y))
		gather=maxf(gather,near*smoothstep(-.003,.014,centre.z+reach-hem))
	if shape.w>.0:
		# Object-space distances are in mm. The three support functions
		# cover the ground, the side of a rod and an ellipsoid.
		var prop := contact.inverse()
		var center := hand*(prop.origin*.001)
		var axes := hand.basis*prop.basis
		var push := .0
		if shape.y<=.0:
			var normal := axes.y
			if shape.y<.0 and center.dot(normal)>.0: normal=-normal
			if normal.z>.08:
				push=(center.dot(normal)+.032*Vector2(normal.x,normal.y).length())/normal.z
		elif shape.x<=.0:
			var normal := Vector3.BACK.slide(axes.x).normalized()
			if normal.z>.08:
				push=(normal.dot(center)+shape.y*.001+.032*Vector2(normal.x,normal.y).length())/normal.z
		else:
			var support := Vector3(axes.x.z*shape.x,axes.y.z*shape.y,axes.z.z*shape.z)
			push=center.z+support.length()*.001
		gather=maxf(gather,shape.w*clampf((push-.006)/.014,.0,1.))
	sleeve.set_blend_shape_value(Mode.LOAD,clampf(amount,.0,1.))
	sleeve.set_blend_shape_value(Mode.RADIAL,axis.x)
	sleeve.set_blend_shape_value(Mode.DORSAL,axis.y)
	sleeve.set_blend_shape_value(Mode.GATHER,gather)
