extends RefCounted
## Local convex envelope of the bread. Store unit outward normals and
## supports in model units. Reuse a single shape for the loaf and bite.
## Mesh coordinates are gathered once, before the held node changes scale.

const PLANES := 82


static func bread(holder: Node3D, parts: Array[Node]) -> PackedVector4Array:
	var unique := {}
	for part in parts:
		if not (part is MeshInstance3D): continue
		var m := part as MeshInstance3D
		if not m.mesh: continue
		var xform := holder.global_transform.affine_inverse()*m.global_transform
		for surface in m.mesh.get_surface_count():
			var points: PackedVector3Array = m.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for p in points: unique[xform*p] = true
	var hull := PackedVector4Array()
	if unique.is_empty(): return hull
	var vertices := PackedVector3Array(unique.keys())
	var box := AABB(vertices[0],Vector3.ZERO)
	for p in vertices: box = box.expand(p)
	if box.size[box.size.min_axis_index()]<.00001: return hull
	# Two end caps and seven bands, denser where the fingers wrap over
	# the crust. Scale the normal by the inverse of the three extents.
	for band in range(-4,5):
		var around: int = [16,12,12,8,1][absi(band)]
		var x := sin(PI*band/8.)
		var r := cos(PI*band/8.)
		for j in around:
			var u := TAU*j/around
			var axis := (Vector3(x,r*cos(u),r*sin(u))/box.size).normalized()
			var support := -INF
			for p in vertices:
				support = maxf(support,axis.dot(p))
			hull.append(Vector4(axis.x,axis.y,axis.z,support))
	return hull
