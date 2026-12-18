extends RefCounted
## Reversible surface treatment for the colliding trunks in the three act forests.
## All variation is evaluated from the trunk origin in one shared material.

const BarkShader := preload("res://src/rendering/shaders/bark.gdshader")
const Wood := preload("res://assets/materials/bark.tres")
const RoadWear := preload("res://src/rendering/road_wear.gd")
const PREVIOUS := &"_trunk_previous_override"
static var _surface: ShaderMaterial


static func apply(layout: Node3D, enabled: bool) -> void:
	if layout == null or layout.name not in [&"Forest", &"Layout"]:
		return
	if enabled and not layout.has_node("ForestCrowns"):
		return
	if not enabled and _surface == null:
		return
	var original := Surfaces.with_maps(Wood)
	for child in layout.get_children():
		var tree := child as CSGCylinder3D
		if tree == null:
			continue
		if not enabled:
			if tree.material_override == _surface:
				tree.material_override = tree.get_meta(PREVIOUS) as Material if tree.has_meta(PREVIOUS) else null
			if tree.has_meta(PREVIOUS):
				tree.remove_meta(PREVIOUS)
			continue
		if tree.height < 9.0 or tree.cone or not tree.use_collision or not tree.visible:
			continue
		if tree.transform.basis.y.normalized().dot(Vector3.UP) < 0.999:
			continue
		if tree.material != original and tree.material != Wood:
			continue
		if _surface == null:
			_surface = _material(original)
		if tree.material_override == _surface:
			continue
		if tree.material_override != null:
			tree.set_meta(PREVIOUS, tree.material_override)
		tree.material_override = _surface


static func _material(original: StandardMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BarkShader
	mat.set_shader_parameter(&"plates", original.albedo_texture)
	mat.set_shader_parameter(&"relief", original.normal_texture)
	if original.roughness_texture != null:
		mat.set_shader_parameter(&"orm", original.roughness_texture)
	mat.set_shader_parameter(&"field", RoadWear.noise_tile())
	return mat
