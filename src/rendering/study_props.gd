extends RefCounted
## Local art studies only. Static batches contain no imported behaviour or
## collision. The game never needs these references in an export.

const SIZES := {
	"lantern": Vector3(0.202, 0.380, 0.150),
	"mug": Vector3(0.092, 0.084, 0.122),
	"bowl": Vector3(0.210, 0.065, 0.210),
	"bottle": Vector3(0.128, 0.265, 0.128),
	"can": Vector3(0.332, 0.425, 0.310),
	"messkit": Vector3(0.185, 0.150, 0.116),
	"phone": Vector3(0.310, 0.192, 0.138),
	"stove": Vector3(0.500, 0.730, 0.500),
}
const LANTERN_CENTRE := 0.171
const DIR := "res://assets/refs/dust/"
static var _cache: Dictionary = {}


static func enabled() -> bool:
	return OS.has_feature("editor") and not OS.get_cmdline_user_args().has("--stock-props")


static func place(parent: Node3D, key: String, base: Vector3, yaw := 0.0, size := 1.0) -> MeshInstance3D:
	var mesh := load_mesh(key)
	if mesh == null:
		return null
	var visual := MeshInstance3D.new()
	visual.name = key.capitalize()
	visual.mesh = mesh
	visual.position = base
	visual.rotation.y = yaw
	visual.scale = Vector3.ONE * size
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visual.visibility_range_end = 16.0
	visual.visibility_range_end_margin = 2.0
	parent.add_child(visual)
	return visual


static func load_mesh(key: String) -> ArrayMesh:
	if not enabled() or not SIZES.has(key):
		return null
	if _cache.has(key):
		return _cache[key]
	var parts := read_parts(DIR + key + ".glb", SIZES[key], 4096)
	if parts.is_empty():
		_cache[key] = null
		return null
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Dictionary in parts:
		var pose: Transform3D = part.pose
		var normal_basis := pose.basis.inverse().transposed()
		var positions: PackedVector3Array = part.raw[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = part.raw[Mesh.ARRAY_NORMAL]
		var mat := part.material as BaseMaterial3D
		var lit := key == "lantern" and mat != null and mat.resource_name.to_lower().begins_with("glow")
		var value := 0.18 if mat == null else mat.albedo_color.srgb_to_linear().get_luminance()
		var grey := clampf(value * 0.68 + 0.022, 0.028, 0.59)
		for index: int in part.ids:
			var p := pose * positions[index]
			var n := (normal_basis * normals[index]).normalized()
			var shade := grey * (0.90 + 0.1 * n.y)
			# Vertex alpha marks the lamp globe only. No transparent pass.
			if lit:
				shade = 0.23 + 0.62 * smoothstep(0.09, 0.01, absf(p.y - LANTERN_CENTRE))
			surface.set_normal(n)
			surface.set_color(Color(shade, shade, shade, 0.0 if lit else 1.0))
			surface.add_vertex(p)
	surface.index()
	var finish := ShaderMaterial.new()
	finish.shader = _finish()
	finish.set_shader_parameter("bounce", 0.22 if key == "stove" else 0.085)
	surface.set_material(finish)
	var mesh := surface.commit()
	_cache[key] = mesh
	return mesh


static var _shader: Shader


static func _finish() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
uniform float bounce;
varying float reflected;
void vertex() {
	// Diffuse return from the room and a little occlusion at the foot.
	float side = dot(NORMAL, normalize(vec3(0.7, 0.85, 0.6)));
	reflected = (0.25 + 0.75 * max(0.0, side)) * smoothstep(0.0, 0.025, VERTEX.y);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.82;
	SPECULAR = 0.23;
	EMISSION = COLOR.rgb * ((1.0 - COLOR.a) * 1.25 + bounce * reflected);
}
"""
	return _shader


## Reject the whole study before touching any existing batch on failure.
static func read_parts(path: String, expected: Vector3, limit: int, tolerance := 0.028) -> Array:
	if not enabled() or not ResourceLoader.exists(path, "PackedScene"):
		return []
	var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
	if scene == null or not scene.can_instantiate():
		return []
	var root := scene.instantiate()
	if root == null:
		return []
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
		if normals.size() != positions.size() or part.ids.size() % 3 != 0:
			return []
		count += part.ids.size()
		if count > limit * 3:
			return []
		for p in positions:
			var point: Vector3 = part.pose * p
			if not point.is_finite():
				return []
			if first:
				bounds = AABB(point, Vector3.ZERO)
				first = false
			else:
				bounds = bounds.expand(point)
	if count < 3 or absf(bounds.position.y) > 0.005 or bounds.size.distance_to(expected) > tolerance:
		push_warning("Ignoring unexpected prop dimensions for " + path + ": " + str(bounds))
		return []
	return parts


static func _collect(node: Node3D, parent: Transform3D, parts: Array) -> void:
	if not node.visible:
		return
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
			parts.append({"pose": pose, "raw": raw, "ids": ids, "label": str(node.name).to_lower(),
					"material": node.get_active_material(i)})
	for child in node.get_children():
		if child is Node3D:
			_collect(child, pose, parts)
