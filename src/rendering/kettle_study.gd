extends RefCounted
## Editor-only study. Never preload a local reference into an export.
## Convert once per batch. Only vertices, normals and greys reach the level.

const Props := preload("res://src/rendering/study_props.gd")
const PATH := "res://assets/refs/dust/kettle.glb"
const LIMIT := 2577  # The rest of Hearths needs 1519 of 4096 triangles.


static func wanted() -> bool:
	return Props.enabled() and not OS.get_cmdline_user_args().has("--stock-kettle") and ResourceLoader.exists(PATH, "PackedScene")


static func append(surface: SurfaceTool, at: Vector3) -> bool:
	if not wanted():
		return false
	var parts := Props.read_parts(PATH, Vector3(0.372, 0.399, 0.553), LIMIT)
	if parts.is_empty():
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
