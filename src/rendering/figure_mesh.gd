extends RefCounted
## Sectioned silhouettes for the undistorted figure under the patrol skin,
## the investigator and peripheral figures. Each profile is shared across
## instances. Existing limb names, shoulder/hip pivots and materials stay put.
## A section is height, half-width, depth radius and forward/back offset.
const SECTIONS := {
	"Coat": [
		[-0.525, 0.263, 0.178, 0.025], [-0.503, 0.266, 0.182, 0.024],
		[-0.460, 0.260, 0.176, 0.018], [-0.26, 0.234, 0.154, 0.005],
		[-0.06, 0.202, 0.139, 0.0], [0.02, 0.189, 0.138, -0.003],
		[0.043, 0.197, 0.145, -0.003], [0.091, 0.196, 0.144, -0.003],
		[0.103, 0.192, 0.136, -0.003], [0.27, 0.231, 0.162, -0.01],
		[0.38, 0.255, 0.152, -0.006], [0.445, 0.267, 0.135, 0.001],
		[0.48, 0.211, 0.116, 0.008], [0.513, 0.125, 0.105, 0.004],
		[0.525, 0.097, 0.083, 0.005]],
	"Leg": [
		[-0.25, 0.078, 0.146, -0.055], [-0.225, 0.079, 0.147, -0.055],
		[-0.188, 0.076, 0.135, -0.051], [-0.146, 0.065, 0.085, -0.01],
		[-0.119, 0.061, 0.074, 0.003], [0.022, 0.077, 0.09, 0.014],
		[0.097, 0.081, 0.092, 0.008], [0.11, 0.075, 0.087, 0.01],
		[0.138, 0.086, 0.096, -0.001], [0.25, 0.082, 0.103, -0.007]],
	"Arm": [
		[-0.33, 0.026, 0.035, -0.051], [-0.304, 0.042, 0.056, -0.05],
		[-0.26, 0.046, 0.058, -0.041], [-0.231, 0.043, 0.05, -0.03],
		[-0.224, 0.065, 0.067, -0.025], [-0.161, 0.063, 0.065, -0.016],
		[-0.15, 0.055, 0.061, -0.012], [-0.045, 0.064, 0.071, 0.013],
		[0.012, 0.069, 0.078, 0.017], [0.092, 0.064, 0.071, 0.006],
		[0.198, 0.07, 0.072, 0.0], [0.268, 0.083, 0.09, 0.003],
		[0.306, 0.071, 0.072, 0.0], [0.33, 0.035, 0.047, 0.0]],
	"Head": [
		[-0.126, 0.036, 0.049, -0.033], [-0.104, 0.063, 0.082, -0.02],
		[-0.074, 0.084, 0.095, -0.01], [-0.046, 0.091, 0.107, -0.002],
		[-0.018, 0.098, 0.11, 0.003], [0.009, 0.105, 0.115, 0.004],
		[0.028, 0.103, 0.112, 0.007], [0.05, 0.105, 0.119, 0.005],
		[0.089, 0.1, 0.109, 0.008], [0.116, 0.072, 0.086, 0.009],
		[0.125, 0.03, 0.035, 0.012]],
	"Cap": [
		[-0.045, 0.114, 0.122, 0.0], [-0.032, 0.119, 0.143, -0.018],
		[-0.023, 0.115, 0.126, 0.0], [0.009, 0.122, 0.134, 0.0],
		[0.028, 0.141, 0.148, -0.004], [0.044, 0.127, 0.134, 0.0],
		[0.045, 0.025, 0.032, 0.0]],
}

static var _shared := {}


static func fit(visual: Node3D) -> void:
	for part in ["Coat", "LegL", "LegR", "ArmL", "ArmR", "Head", "Cap"]:
		var mi := visual.get_node_or_null(NodePath(part)) as MeshInstance3D
		if mi == null or not mi.mesh is PrimitiveMesh:
			continue
		var key := str(part) if SECTIONS.has(part) else str(part).left(3)
		if not _shared.has(key):
			_shared[key] = _surface(key, SECTIONS[key], 36 if key == "Head" else 20)
		mi.mesh = _shared[key]


static func _surface(key: String, sections: Array, steps: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	for row in sections:
		var y := float(row[0])
		for i in steps:
			var a := TAU * i / steps
			var x := sin(a) * float(row[1])
			var z := float(row[3]) - cos(a) * float(row[2])
			if key == "Head" and cos(a) > 0.0:
				# Cheekbones, recesses for the glasses and a narrow nose bridge.
				var cheek := exp(-pow((absf(x) - 0.045) / 0.028, 2.0))
				var nose := exp(-pow(x / 0.016, 2.0))
				z -= cheek * 0.012 * exp(-pow((y - 0.005) / 0.022, 2.0))
				z -= nose * 0.027 * exp(-pow((y + 0.006) / 0.035, 2.0))
			elif key == "Coat" and y < -0.04:
				z += 0.007 * cos(8.0 * a) * cos(a) * -y / 0.525
			vertices.append(Vector3(x, y, z))
	for j in sections.size():
		for i in steps:
			var n := j * steps + i
			var right := j * steps + (i + 1) % steps
			var left := j * steps + posmod(i - 1, steps)
			var up := vertices[mini(j + 1, sections.size() - 1) * steps + i] - vertices[maxi(j - 1, 0) * steps + i]
			normals.append(up.cross(vertices[right] - vertices[left]).normalized())
			if j < sections.size() - 1:
				index.append_array(PackedInt32Array([n, right, n + steps, right, right + steps, n + steps]))
	# Separate flat ends so the edge of the cap and the soles stay crisp.
	for end in [0, sections.size() - 1]:
		var origin := vertices.size()
		for i in steps:
			vertices.append(vertices[int(end) * steps + i])
			normals.append(Vector3.DOWN if end == 0 else Vector3.UP)
		for i in range(1, steps - 1):
			if end == 0:
				index.append_array(PackedInt32Array([origin, origin + i + 1, origin + i]))
			else:
				index.append_array(PackedInt32Array([origin, origin + i, origin + i + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
