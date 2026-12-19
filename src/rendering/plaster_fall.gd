extends Node3D
## Lime thrown off the northwest arris of the stove. A supplied age drives
## every pose, including the settled debris on a checkpoint reload.
const G := 9.81
const FLOOR_Y := 0.008
const PIECES := 59
const GRAINS := 164

var age := -1.0
var airborne := 0
var _scar: ShaderMaterial
var _chips: MultiMesh
var _dust: MultiMesh
var _specks: MultiMeshInstance3D
var _pieces: Array[Chip] = []
var _grains: Array[Grain] = []


class Chip:
	var at: Vector3
	var velocity: Vector3
	var delay: float
	var radius: Vector3
	var tumble: float
	var yaw: float
	var bounce: float
	var side: bool


class Grain:
	var at: Vector3
	var velocity: Vector3
	var delay: float
	var radius: float
	var lifetime: float


static func attach(level: Node3D) -> Node3D:
	var fall = new()
	fall.name = "StovePlaster"
	level.add_child(fall)
	var hearth := level.get_parent().get_node("IzbaA/Stove") as CSGBox3D
	fall.global_position = hearth.global_position - hearth.size * 0.5
	fall._build()
	return fall


func _build() -> void:
	_scar = ShaderMaterial.new()
	_scar.shader = preload("res://src/rendering/shaders/plaster_break.gdshader")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [false, true]:
		var left := -0.245 if side else 0.0
		var right := 0.0 if side else 0.68
		for point: Vector2 in [Vector2(left, 0.40), Vector2(right, 0.40), Vector2(right, 1.72),
				Vector2(left, 0.40), Vector2(right, 1.72), Vector2(left, 1.72)]:
			tool.set_uv(point)
			tool.set_normal(Vector3.LEFT if side else Vector3.FORWARD)
			tool.add_vertex(_position(point) + Vector3(-0.002, 0.0, -0.002))
	var mark := MeshInstance3D.new()
	mark.mesh = tool.commit()
	mark.material_override = _scar
	_place(mark, "ExposedBrick")
	var flakes := MultiMeshInstance3D.new()
	_chips = _batch(flakes, "Flakes", PIECES)
	_specks = MultiMeshInstance3D.new()
	_dust = _batch(_specks, "Powder", GRAINS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 122951
	for i in PIECES:
		var chip := Chip.new()
		var zone := Vector2(0.13, 1.19)
		var spread := Vector2(0.145, 0.115)
		chip.delay = rng.randf_range(0.09, 0.31)
		if i % 4 == 1:
			zone = Vector2(0.035, 1.30)
			spread = Vector2(0.094, 0.077)
			chip.delay += 0.14
		elif i % 4 == 2:
			zone = Vector2(0.196, 1.052)
			spread = Vector2(0.064, 0.095)
			chip.delay += 0.17
		elif i % 9 == 0:
			zone = Vector2(0.298, 0.855)
			spread = Vector2(0.021, 0.021)
			chip.delay += rng.randf_range(0.47, 0.76)
		var point := zone + Vector2.from_angle(i * 2.4) * spread * sqrt(rng.randf())
		chip.side = point.x < 0
		chip.at = _position(point) + (Vector3.LEFT if chip.side else Vector3.FORWARD) * 0.009
		var r := rng.randf_range(0.008, 0.026) if i % 6 else rng.randf_range(0.029, 0.051)
		chip.radius = Vector3(r, r * rng.randf_range(0.48, 0.88), minf(0.005, r * 0.20))
		chip.yaw = rng.randf_range(-PI, PI)
		chip.tumble = rng.randf_range(-15.0, 15.0)
		chip.bounce = rng.randf_range(0.08, 0.23)
		chip.velocity = Vector3(rng.randf_range(-0.42, 0.48), rng.randf_range(-0.26, 0.32),
				-rng.randf_range(0.22, 0.96))
		if chip.side:
			chip.velocity = Vector3(chip.velocity.z, chip.velocity.y, rng.randf_range(-0.27, 0.12))
		_pieces.append(chip)
	for i in GRAINS:
		var grain := Grain.new()
		var source := _pieces[i % PIECES]
		grain.delay = source.delay + rng.randf_range(-0.03, 0.08)
		grain.at = source.at
		grain.velocity = source.velocity * 0.48 + Vector3(rng.randf_range(-0.21, 0.23),
				rng.randf_range(-0.18, 0.14), -0.04)
		grain.radius = rng.randf_range(0.0015, 0.0048)
		grain.lifetime = rng.randf_range(0.92, 2.94)
		_grains.append(grain)
	hide()


func _position(point: Vector2) -> Vector3:
	return Vector3(maxf(0, point.x), point.y, maxf(0, -point.x))


func _place(piece: GeometryInstance3D, label: String) -> void:
	piece.name = label
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	piece.visibility_range_end = 12.0
	add_child(piece)


func _batch(node: MultiMeshInstance3D, label: String, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _lime_chip()
	batch.instance_count = count
	batch.custom_aabb = AABB(Vector3(-0.95, 0, -0.95), Vector3(2, 1.68, 1.24))
	node.multimesh = batch
	_place(node, label)
	return batch


func _lime_chip() -> ArrayMesh:
	# Two different faces: the chalky outer wash and the darker sandy bed.
	var tool := SurfaceTool.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(mat)
	var rim := PackedVector2Array([Vector2(-0.93, -0.52), Vector2(-0.27, -0.86),
			Vector2(0.52, -0.67), Vector2(0.94, 0.08), Vector2(0.42, 0.31),
			Vector2(0.15, 0.83), Vector2(-0.80, 0.49)])
	for i in rim.size():
		var a := Vector3(rim[i].x, rim[i].y, -1.0)
		var next := rim[(i + 1) % rim.size()]
		var b := Vector3(next.x, next.y, -1.0)
		var c := Vector3(a.x * 0.84, a.y * 0.84, 1.0)
		var d := Vector3(b.x * 0.84, b.y * 0.84, 1.0)
		_tri(tool, a, b, Vector3.FORWARD, 0.61 - 0.024 * (i % 3))
		_tri(tool, d, c, Vector3.BACK, 0.24)
		_tri(tool, b, a, c, 0.32)
		_tri(tool, b, c, d, 0.37)
	return tool.commit()


func _tri(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, light: float) -> void:
	t.set_normal((c - a).cross(b - a).normalized())
	t.set_color(Color(light, light, light))
	t.add_vertex(a)
	t.add_vertex(b)
	t.add_vertex(c)


func set_age(seconds: float) -> void:
	var stamp := clampf(seconds, -1.0, 5.0)
	if stamp == age:
		return
	age = stamp
	airborne = 0
	visible = age >= 0.0
	if not visible:
		return
	_scar.set_shader_parameter(&"age", age)
	var count := 0
	for p in _pieces:
		var t := age - p.delay
		if t < 0.0:
			continue
		var floor_y := FLOOR_Y + p.radius.z
		var drop := sqrt(p.velocity.y * p.velocity.y + 2.0 * G * (p.at.y - floor_y))
		var hit := (p.velocity.y + drop) / G
		var after := maxf(0, t - hit)
		var hop := 2.0 * drop * p.bounce / G
		var skip := minf(hop, after)
		var at := p.at + p.velocity * (minf(hit, t) + 0.42 * skip)
		if t < hit:
			at.y -= G * t * t * 0.5
		else:
			at.y = floor_y + (drop * p.bounce - G * skip * 0.5) * skip
		if after < hop:
			airborne += 1
		var spin := Basis.from_euler(Vector3(p.tumble * t, PI * 0.5 if p.side else 0.0, p.yaw + t * 5.4))
		# Settle the flake flat after the first short bounce.
		var rest := Basis(Vector3.UP, p.yaw) * Basis(Vector3.RIGHT, PI * 0.5)
		var orientation := rest if after >= hop else spin.slerp(rest, smoothstep(hit - 0.03, hit + hop, t))
		at.y = maxf(at.y, FLOOR_Y + (orientation.inverse() * Vector3.UP).abs().dot(p.radius))
		_chips.set_instance_transform(count, Transform3D(orientation * Basis.from_scale(p.radius), at))
		count += 1
	_chips.visible_instance_count = count
	_specks.visible = age < 4.0
	if _specks.visible:
		_powder()


func _powder() -> void:
	var count := 0
	for i in _grains.size():
		var g := _grains[i]
		var t := age - g.delay
		if t < 0.0 or t > g.lifetime:
			continue
		var at := g.at + g.velocity * (1.0 - exp(-t * 1.65))
		at.y -= 0.36 * (t - 0.34 * (1.0 - exp(-t * 2.94)))
		at.x += 0.036 * sin(1.7 * t + i) * t
		var r := g.radius * (1.0 - smoothstep(g.lifetime * 0.55, g.lifetime, t))
		var basis := Basis.from_euler(Vector3(t * 3.2, i, 0.0)) * Basis.from_scale(Vector3(r, r, r * 0.67))
		_dust.set_instance_transform(count, Transform3D(basis, at))
		count += 1
	_dust.visible_instance_count = count
