extends RefCounted
## Optional layout pieces. A physical object and its visible mesh are
## installed together, before RuntimeNavRegion collects static geometry.
## They outlive the optional grass and small props, as do the original walls.

const Studies := preload("res://src/rendering/study_props.gd")
const SIZES := {
	"cart": Vector3(3.181, 1.293, 1.762),
	"well": Vector3(2.194, 2.641, 1.809),
	"fence": Vector3(2.760, 1.397, 0.311),
	"ruin": Vector3(3.240, 2.709, 1.072),
	"table": Vector3(1.4, 0.78, 0.8),
	"bench": Vector3(1.3, 0.42, 0.3),
}
const WOOD := """
shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mottling : repeat_enable, filter_linear_mipmap;
uniform float worn;
uniform float fill;
varying float returned;
varying vec3 local;
void vertex() {
	local = VERTEX;
	returned = 0.35 + 0.65 * max(0.0, dot(NORMAL, normalize(vec3(-0.49, 0.84, 0.63))));
}
void fragment() {
	// Board-local grain goes along the timber, never across metal bands.
	// Each plank already has its own joints and nails. Mirror one clean
	// strip of vertical grain, clear of the seams in the full board atlas.
	vec2 fold = abs(fract(UV.yx * 0.5) * 2.0 - 1.0);
	float fibre = texture(grain, vec2(0.017, 0.048) + vec2(0.093, 0.77) * fold).r;
	float wood = clamp(1.0 - 2.0 * UV2.x, 0.0, 1.0);
	float detail = mix(1.0, clamp(0.17 + 2.16 * fibre, 0.47, 1.49), wood);
	vec2 surface = vec2(local.x + local.z*0.83, local.y + local.z*0.27);
	vec3 drip = texture(mottling, surface*vec2(0.195, 0.029)).rgb;
	vec3 speck = texture(mottling, surface*0.47).rgb;
	float base = local.y - 0.22 * (drip.g - 0.4) - 0.11 * (speck.r - 0.5);
	float age = mix(0.94 - worn, 1.0, smoothstep(0.0, 0.43, base));
	float scuff = smoothstep(0.48, 0.83, 0.67*drip.r + 0.33*speck.g);
	age *= 1.0 - worn * wood * scuff * 0.96;
	ALBEDO = COLOR.rgb * detail * age;
	ROUGHNESS = clamp(UV2.y - 0.17 * (1.0 - age) + (speck.b-0.5) * 0.09, 0.38, 0.96);
	METALLIC = UV2.x * 0.48;
	SPECULAR = 0.24;
	EMISSION = ALBEDO * fill * returned * smoothstep(0.0, 0.052, local.y);
}
"""
static var _sets: Dictionary = {}
static var _shader: Shader


static func village(parent: Node3D) -> void:
	if not Studies.enabled():
		return
	var yard := Node3D.new()
	yard.name = "Yard"
	place(yard, "cart", Vector3(11.45, 0, 0.52), -0.18)
	place(yard, "well", Vector3(-4.81, 0, 4.12), -2.72)
	place(yard, "fence", Vector3(-8.74, 0, 3.92), PI - 0.09)
	_attach(parent, yard)


static func burned(parent: Node3D) -> void:
	if not Studies.enabled():
		return
	var yard := Node3D.new()
	yard.name = "AshYard"
	# The first shell faces the road. No extra wall belongs to the memory
	# house at z=-26 or to the kitchen opposite it.
	place(yard, "ruin", Vector3(5.33, 0.04, -18.0), -PI * 0.5)
	place(yard, "fence", Vector3(5.013, 0.04, -34.04), -1.61)
	_attach(parent, yard)


static func _attach(parent: Node3D, group: Node3D) -> void:
	if group.get_child_count():
		parent.add_child(group)
	else:
		group.free()


static func place(parent: Node3D, key: String, origin: Vector3, yaw := 0.0, solid_prop := true) -> bool:
	if not Studies.enabled() or not SIZES.has(key):
		return false
	if not _sets.has(key):
		_sets[key] = _prepare(key)
	var data: Dictionary = _sets[key]
	if data.is_empty():
		return false
	var item := MeshInstance3D.new()
	item.name = key.capitalize()
	item.mesh = data.mesh
	item.position = origin
	item.rotation.y = yaw
	if not solid_prop:
		item.visibility_range_end = 31.0
		parent.add_child(item)
		return true
	var solid := StaticBody3D.new()
	solid.name = "Solid"
	solid.collision_layer = 1
	solid.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = data.shape
	solid.add_child(collider)
	item.add_child(solid)
	parent.add_child(item)
	return true


static func _prepare(key: String) -> Dictionary:
	var furniture := key == "table" or key == "bench"
	var parts := Studies.read_parts(Studies.DIR + key + ".glb", SIZES[key], 8000, 0.003 if furniture else 0.025)
	if parts.is_empty():
		return {}
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Dictionary in parts:
		var pose: Transform3D = part.pose
		var normal_matrix := pose.basis.inverse().transposed()
		var points: PackedVector3Array = part.raw[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = part.raw[Mesh.ARRAY_NORMAL]
		var mat := part.material as BaseMaterial3D
		var tone := 0.15 if mat == null else mat.albedo_color.srgb_to_linear().get_luminance()
		var value := clampf(0.025 + tone * 0.88, 0.028, 0.64)
		var pbr := Vector2(0, 0.85) if mat == null else Vector2(mat.metallic, mat.roughness)
		var bounds := AABB(pose * points[0], Vector3.ZERO)
		for p in points:
			bounds = bounds.expand(pose * p)
		var vertical := bounds.size.y > bounds.size.x * 1.08 or key == "fence"
		var seed_value := float(absi(hash(part.label)) % 109) * 0.017
		for i: int in part.ids:
			var p := pose * points[i]
			var n := (normal_matrix * normals[i]).normalized()
			var uv := Vector2(p.x, p.y + p.z) if not vertical else Vector2(p.y, p.x + p.z)
			if absf(n.x) > 0.72 and not vertical:
				uv = Vector2(p.z, p.y)
			var grey := value * (0.9 + 0.1 * n.y)
			builder.set_normal(n)
			builder.set_uv(uv * Vector2(0.98, 7.72) + Vector2(seed_value, seed_value * 1.9))
			builder.set_uv2(pbr)
			builder.set_color(Color(grey, grey, grey))
			builder.add_vertex(p)
	builder.index()
	if _shader == null:
		_shader = Shader.new()
		_shader.code = WOOD
	var finish := ShaderMaterial.new()
	finish.shader = _shader
	finish.set_shader_parameter("mottling", preload("res://src/rendering/road_wear.gd").noise_tile())
	finish.set_shader_parameter("grain", load("res://assets/textures/procedural/planks_albedo.png"))
	finish.set_shader_parameter("worn", 0.56 if key == "ruin" else 0.29)
	finish.set_shader_parameter("fill", 0.27 if key in ["well", "ruin"] else 0.19)
	builder.set_material(finish)
	var mesh := builder.commit()
	var shape := mesh.create_trimesh_shape()
	if shape == null:
		return {}
	# Use the actual slits, window and wheel spokes for sight rays. The
	# same static shape also supplies the navigation bake and footsteps.
	shape.backface_collision = true
	return {"mesh": mesh, "shape": shape}
