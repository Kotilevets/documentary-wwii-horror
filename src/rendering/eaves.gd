extends Node3D
## Runoff on the six long edges of the village roofs. One instanced draw per
## building. Each instance holds its bead, three fragments and a water ring.
const DROP := preload("res://src/rendering/shaders/eaves.gdshader")
const SAMPLE_PERIOD := 0.45
const LIP := 0.056
const RUNOFF := 0.083
const APRON := 0.64
var _material := ShaderMaterial.new()
var _channel := ShaderMaterial.new()
var _sample_time := -1.0
var _older := Vector2.ZERO
var _past := Vector2.ZERO
var _last := Vector2.ZERO


func build(level: LevelBase) -> void:
	_material.shader = DROP
	_channel.shader = preload("res://src/rendering/shaders/drip_line.gdshader")
	_channel.set_shader_parameter(&"wash", preload("res://src/rendering/road_wear.gd").noise_tile())
	var mesh := _make_drop()
	var rng := RandomNumberGenerator.new()
	rng.seed = 72613
	each_roof(level, _row.bind(mesh, rng))


## One set of endpoints for both the painted channels and physical footfalls.
static func each_roof(level: LevelBase, visit: Callable) -> void:
	# Hamlet._gable fits a 13 × 17 cm fascia to either side of the roof.
	for path in ["IzbaA/Roof", "IzbaB/IzbaBRoof"]:
		var roof := level.get_node(path) as CSGPolygon3D
		var centre := roof.to_global(Vector3.FORWARD * (0.5 * roof.depth))
		visit.call(roof.get_parent().name, centre, absf(roof.polygon[0].x), roof.depth)
	# The barn's entire roof is timber trim, built in Hamlet._barn.
	var barn := level.get_node("Barn") as Node3D
	visit.call(barn.name, barn.to_global(Vector3.UP * 3.49), 3.31, 5.62)


func _row(label: StringName, centre: Vector3, reach: float, length: float,
		mesh: ArrayMesh, rng: RandomNumberGenerator) -> void:
	var count := roundi(length / 0.21)
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_custom_data = true
	drops.mesh = mesh
	drops.instance_count = 2 * count
	var edge := reach + LIP
	for i in drops.instance_count:
		var side := -1.0 if i < count else 1.0
		var along := (float(i % count) + rng.randf_range(0.12, 0.88)) / count
		var foot := Vector3(side * edge, -0.084, (along - 0.5) * (length - 0.12))
		drops.set_instance_transform(i, Transform3D(Basis.IDENTITY, foot))
		drops.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), (side + 1.0) * 0.5))
	# Cover the full motion down to ground, including the lateral spray.
	var radius := Vector3(edge + 0.50, centre.y + 0.02, length * 0.5 + 0.50)
	drops.custom_aabb = AABB(-radius, Vector3(radius.x * 2.0, radius.y, radius.z * 2.0))
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = drops
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.visibility_range_end = 17.0
	add_child(node)
	node.global_position = centre
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, length + APRON)
	plane.material = _channel
	for side: float in [-1.0, 1.0]:
		var bed := MeshInstance3D.new()
		bed.name = "East" if side > 0 else "West"
		bed.mesh = plane
		bed.position = Vector3(side * (edge + RUNOFF), 0.002 - centre.y, 0)
		bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bed.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		bed.visibility_range_end = 17.0
		node.add_child(bed)


func set_weather(seconds: float, intensity: float, wind: Vector2, water: float) -> void:
	_channel.set_shader_parameter(&"water", water)
	# Interpolate past gusts to fix a ripple at the landing point.
	if _sample_time < 0.0 or seconds < _sample_time or seconds - _sample_time > SAMPLE_PERIOD * 2.0:
		_older = wind
		_past = wind
		_last = wind
		_sample_time = seconds
	elif seconds - _sample_time >= SAMPLE_PERIOD:
		_older = _past
		_past = _last
		_last = wind
		_sample_time += SAMPLE_PERIOD
	var fraction := (seconds - _sample_time) / SAMPLE_PERIOD
	_material.set_shader_parameter(&"older", _older)
	_material.set_shader_parameter(&"gusts", Vector4(_past.x, _past.y, _last.x, _last.y))
	_material.set_shader_parameter(&"rain", Vector4(seconds, clampf(intensity, 0, 1), fraction, SAMPLE_PERIOD))


static func _make_drop() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in 5:
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
				Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			st.set_uv(corner)
			st.set_uv2(Vector2(part, 0.0))
			st.add_vertex(Vector3(corner.x, corner.y, 0.0))
	return st.commit()
