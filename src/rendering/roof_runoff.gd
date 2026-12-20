extends Node3D
## The exposed channels feed a faster stream over the bare deck. Each
## instance carries its own flight, impact spray and short-lived ripple.
const Roof := preload("res://src/rendering/roof_tiles.gd")
const WATER := preload("res://src/rendering/shaders/roof_runoff.gdshader")
const MOUTH := Vector3(0.004, 0.003, 0.0)
var _flow := ShaderMaterial.new()
var _line := MultiMeshInstance3D.new()


func _ready() -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _droplet()
	var rng := RandomNumberGenerator.new()
	rng.seed = 75161
	# Derive both the nose of a fixed tile and the depth of each gap
	# from the courses. A loose upper tile lengthens the exposed run.
	var deck := Basis(Vector3.BACK, -atan2(Roof.RISE, Roof.RUN))
	var pitch := deck * Basis(Vector3.BACK, 0.068)
	var nose := -deck.x*0.126 + deck.y*0.028 + pitch.x*0.198
	var slots := {}
	for key: Vector4 in Roof.LOOSE:
		var col := int(key.y)
		slots[col] = maxf(slots.get(col, 0.0), 0.19 + key.x*Roof.EXPOSED)
	var drops: Array[Vector3] = []
	var seeds: Array[Color] = []
	for col in range(-15, 16):
		var origin := Roof.EAVE + Vector3.BACK * (col*Roof.SPACING)
		drops.append(origin + nose)
		seeds.append(Color(rng.randf(), rng.randf(), rng.randf(), 0.25 if slots.has(col) else 0.0))
		if not slots.has(col):
			continue
		var distance := absi(col + 10)
		var count: int = [38, 22, 10][distance]
		var strength: float = [1.0, 0.69, 0.44][distance]
		var phase := rng.randf()
		var start := origin + MOUTH
		drops.append(start)
		seeds.append(Color(phase, strength, slots[col], 0.5))
		for i in count:
			drops.append(start)
			seeds.append(Color((i + rng.randf_range(0.32, 0.68))/count, strength, rng.randf(), 1.0))
	batch.instance_count = drops.size()
	for i in drops.size():
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, drops[i]))
		batch.set_instance_custom_data(i, seeds[i])
	batch.custom_aabb = AABB(Roof.EAVE - Vector3(0.7, 5.1, 4.4), Vector3(1.7, 5.4, 8.8))
	_flow.shader = WATER
	_line.name = "EaveStreams"
	_line.multimesh = batch
	_line.material_override = _flow
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_line.visibility_range_end = 24.0
	add_child(_line)
	sample(0, 0, 0, 0)


func sample(rain: float, moisture: float, seconds: float, gap: float) -> void:
	_line.visible = rain > 0.001
	if _line.visible:
		_flow.set_shader_parameter(&"weather", Vector4(seconds, rain, moisture, gap))


static func _droplet() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in 4:
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
				Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			st.set_uv(corner)
			st.set_uv2(Vector2(part, 0.0))
			st.add_vertex(Vector3(corner.x, corner.y, 0.0))
	return st.commit()
