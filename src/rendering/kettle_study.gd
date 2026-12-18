extends RefCounted
## Editor-only study. Never preload a local reference into an export.
## Convert once per batch. Only vertices, normals and greys reach the level.

const PATH := "res://assets/refs/dust/kettle.glb"
const LIMIT := 2577  # The rest of Hearths needs 1519 of 4096 triangles.


static func wanted() -> bool:
	return OS.has_feature("editor") and not OS.get_cmdline_user_args().has("--stock-kettle") and ResourceLoader.exists(PATH, "PackedScene")


static func append(surface: SurfaceTool, at: Vector3) -> bool:
	if not wanted():
		return false
	var scene := ResourceLoader.load(PATH, "PackedScene") as PackedScene
	if scene == null:
		return false
	var root := scene.instantiate()
	if root == null:
		return false
	var parts: Array = []
	if PropVisual.prepare(root, 1):
		_collect(root, Transform3D.IDENTITY, parts)
	root.free()
	var count := 0
	var bounds := AABB()
	var first := true
	for part: Dictionary in parts:
		var positions: PackedVector3Array = part.raw[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = part.raw[Mesh.ARRAY_NORMAL]
		if normals.size() != positions.size():
			return false
		count += part.ids.size()
		for p in positions:
			var point: Vector3 = part.pose * p
			if first:
				bounds = AABB(point, Vector3.ZERO)
				first = false
			else:
				bounds = bounds.expand(point)
	if count < 3 or count > LIMIT * 3 or count % 3 != 0:
		return false
	if absf(bounds.position.y) > 0.005 or bounds.size.distance_to(Vector3(0.372, 0.399, 0.553)) > 0.028:
		push_warning("Unexpected kettle dimensions, restoring the original: " + str(bounds))
		return false
	for part: Dictionary in parts:
		var pose: Transform3D = part.pose
		var normal_basis := pose.basis.inverse().transposed()
		var positions: PackedVector3Array = part.raw[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = part.raw[Mesh.ARRAY_NORMAL]
		for index: int in part.ids:
			var p := pose * positions[index]
			var n := (normal_basis * normals[index]).normalized()
			var grey := _tone(part.label, p, n)
			surface.set_normal(n)
			surface.set_color(Color(grey, grey, grey))
			surface.add_vertex(at + p)
	return true


static func _collect(node: Node3D, parent: Transform3D, parts: Array) -> void:
	var pose := parent * node.transform
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var raw := mesh.surface_get_arrays(i)
			if not raw[Mesh.ARRAY_NORMAL] is PackedVector3Array:
				continue
			var ids = raw[Mesh.ARRAY_INDEX]
			if ids == null or ids.size() == 0:
				ids = range(raw[Mesh.ARRAY_VERTEX].size())
			parts.append({"pose": pose, "raw": raw, "ids": ids, "label": str(node.name).to_lower()})
	for child in node.get_children():
		if child is Node3D:
			_collect(child, pose, parts)


static func _tone(label: String, p: Vector3, n: Vector3) -> float:
	var variation := sin(131.0 * p.z + 53.0 * p.x) * cos(82.0 * p.y - 96.0 * p.x)
	match label:
		"body":
			# Soot climbs irregularly from the foot onto the enamel.
			var clean := smoothstep(0.016, 0.131, p.y + variation * 0.011)
			return lerpf(0.038, 0.36 + variation * 0.024, clean)
		"spout":
			var axis := Vector3(0, 0.6333, -0.7739)
			var radial := (p - Vector3(0, 0.274, -0.340)).slide(axis)
			if p.z < -0.266 and radial.dot(n) < 0:
				return 0.026
			return lerpf(0.17, 0.41, smoothstep(0.073, 0.21, p.y))
		"lid":
			return 0.068 if p.y < 0.233 else 0.35
		"pin", "pin_001", "pin.001":
			return 0.32
		"grip", "knob":
			return 0.074 + 0.022 * variation
	return 0.048
