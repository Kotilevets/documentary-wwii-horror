extends RefCounted
## One owner, one weather value across both patrol silhouettes. The ordinary
## uniform still receives rain while covered by the alternate skinned mesh.
const Shepherd := preload("res://src/rendering/shepherd_coat.gd")
const BODY := preload("res://src/rendering/shaders/enemy_body.gdshader")
const ASH := preload("res://src/rendering/shaders/chthonic.gdshader")

var _parts: Array[MeshInstance3D] = []
var _original: Array[Mesh] = []
var _fur: Array[ArrayMesh] = []
var _enabled := false
var _amount := -1.0


func bind(actor: Node3D) -> void:
	set_enabled(false)
	_parts.clear()
	_original.clear()
	_fur.clear()
	var visual := actor.get_node_or_null("Visual")
	if not visual:
		return
	var dog := visual.has_node("LegFL")
	for child in visual.get_children():
		var part := child as MeshInstance3D
		if not part or part.mesh == null:
			continue
		var material := part.material_override as ShaderMaterial
		if not material or material.shader != BODY or (not dog and part.name == &"Head"):
			continue
		if dog:
			var fitted := Shepherd.fit(part.name)
			if not fitted or not part.mesh is PrimitiveMesh:
				continue
			_original.append(part.mesh)
			_fur.append(fitted)
		_parts.append(part)
	var gear := actor.get_node_or_null("Webbing")
	if gear:
		for child in gear.get_children():
			if child is MeshInstance3D:
				_parts.append(child)
	var alternate := actor.get_node_or_null("Chthonic")
	if alternate and not dog:
		for part: MeshInstance3D in alternate.find_children("*", "MeshInstance3D", true, false):
			var material := part.get_surface_override_material(0) as ShaderMaterial
			if material and material.shader == ASH:
				_parts.append(part)
	_amount = -1.0
	set_enabled(true)
	set_wetness(0.0)


func set_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if not enabled:
		set_wetness(0.0)
	for i in _original.size():
		if is_instance_valid(_parts[i]):
			_parts[i].mesh = _fur[i] if enabled else _original[i]
			_parts[i].set_instance_shader_parameter(&"shepherd_hide", enabled)


func set_wetness(amount: float) -> void:
	var value := clampf(amount, 0.0, 1.0) if _enabled else 0.0
	if _amount == value:
		return
	_amount = value
	for part in _parts:
		if is_instance_valid(part):
			part.set_instance_shader_parameter(&"patrol_wetness", value)
