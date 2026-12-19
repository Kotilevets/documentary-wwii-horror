extends Node3D
## East face of the commandant's office. One loose skin, one permanent
## break per visit. The parent supplies the shock, clock and comfort resets.
const G := 9.81
const HALF_DEPTH := 0.004
const FLOOR_Y := 0.0015
# Local u runs north along the wall, v is height. Curl around the projecting
# end of the upper sill (u = 0, v = 2.94), above the belt course at 2.57.
const RIM := [
	Vector2(-0.33, 3.03), Vector2(-0.237, 2.991), Vector2(-0.262, 2.923),
	Vector2(-0.166, 2.903), Vector2(-0.128, 2.841), Vector2(-0.037, 2.817),
	Vector2(-0.05, 2.791), Vector2(0.048, 2.776), Vector2(0.119, 2.693),
	Vector2(0.165, 2.717), Vector2(0.232, 2.683), Vector2(0.224, 2.741),
	Vector2(0.352, 2.762), Vector2(0.296, 2.811), Vector2(0.327, 2.862),
	Vector2(0.215, 2.884), Vector2(0.114, 2.855), Vector2(0.071, 2.908),
	Vector2(-0.065, 2.914), Vector2(-0.031, 3.003), Vector2(-0.094, 3.128),
	Vector2(-0.063, 3.228), Vector2(-0.186, 3.147), Vector2(-0.273, 3.162),
	Vector2(-0.227, 3.089), Vector2(-0.317, 3.077)
]

var active := false
var fallen := 0
var _rng := RandomNumberGenerator.new()
var _patch: MeshInstance3D
var _cracks: MeshInstance3D
var _flakes: MultiMesh
var _powder: MultiMesh
var _pieces: Array[Piece] = []
var _age := 0.0
var _force := 0.0


class Piece:
	var at: Vector3
	var shape: Basis
	var velocity: Vector3
	var release: float
	var axis: Vector3
	var spin: float
	var rest: Basis
	var restitution: float


func _ready() -> void:
	position = Vector3(-6, 0, -91.87)
	_rng.seed = 609751
	_patch = _panel("Masonry", _split())
	_cracks = _panel("Fissures", _hairlines())
	var chip := _chip()
	_flakes = _batch("Flakes", chip, _pieces.size())
	_powder = _batch("Powder", chip, _pieces.size() * 2)
	reset()


func reset() -> void:
	active = false
	fallen = 0
	_patch.hide()
	_cracks.hide()
	_flakes.visible_instance_count = 0
	_powder.visible_instance_count = 0


func strike(strength: float) -> void:
	if active or strength <= 0.0:
		return
	_age = 0.0
	_force = clampf(strength, 0.0, 1.0)
	active = true
	_cracks.show()
	advance(0.0)


func advance(dt: float) -> void:
	if not active:
		return
	_age += dt
	# Later shocks loosen only the powder, never reassemble the wall.
	if fallen < _pieces.size():
		_patch.show()
		_flakes.visible_instance_count = _pieces.size()
		fallen = 0
		for i in _pieces.size():
			if _pose(i, _pieces[i]):
				fallen += 1
	_drift()
	active = fallen < _pieces.size() or _powder.visible_instance_count > 0 or _age < 0.6


func _pose(index: int, piece: Piece) -> bool:
	var t := maxf(0.0, _age - piece.release)
	var v := piece.velocity * lerpf(0.68, 1.0, _force)
	var floor_y := FLOOR_Y + HALF_DEPTH
	var speed := sqrt(v.y * v.y + 2.0 * G * (piece.at.y - floor_y))
	var hit := (speed + v.y) / G
	var hop := 2.0 * speed * piece.restitution / G
	var after := clampf(t - hit, 0.0, hop)
	var at := piece.at + v * (minf(t, hit) + 0.36 * after)
	if t <= hit:
		at.y -= G * 0.5 * t * t
	else:
		at.y = floor_y + G * 0.5 * (hop - after) * after
	# Tumble only once clear of the wall. Arrest the rotation as the
	# second contact lays a flake flat. Its actual corners bound the pose.
	var turn := Basis(piece.axis, piece.spin * maxf(0.0, t - 0.062))
	turn = turn.slerp(piece.rest, smoothstep(hit - 0.03, hit + hop, t))
	var shape := turn * piece.shape
	var middle := (shape.x.y + shape.y.y) / 3.0
	var low := minf(0.0, minf(shape.x.y, shape.y.y)) - middle - absf(shape.z.y)
	at.y = maxf(at.y, FLOOR_Y - low)
	_flakes.set_instance_transform(index, Transform3D(shape, at))
	return t >= hit + hop


func _drift() -> void:
	var count := 0
	for i in _pieces.size() * 2:
		var source := _pieces[i >> 1]
		var t := _age - source.release - (0.12 if i % 2 else 0.0)
		var life := 1.34 + 0.62 * cos(i * 5.61)
		if t < 0.0 or t >= life:
			continue
		var carry := (1.0 - exp(-t * 2.7)) * (0.21 + 0.25 * _force)
		var at := source.at + source.velocity * carry
		at += Vector3(0.047 * sin(i + t * 3.0), -0.42, 0.094 * cos(i + t * 3.7)) * t
		var width := (0.008 + 0.004 * sin(i * 5.4)) * (1.0 - smoothstep(0.4 * life, life, t))
		var scale := Vector3(width, width, width * 0.21)
		var pose := Basis.from_euler(Vector3(t * 3.1, i, 1.8 * t)) * Basis.from_scale(scale)
		_powder.set_instance_transform(count, Transform3D(pose, at))
		count += 1
	_powder.visible_instance_count = count


func _panel(label: String, mesh: ArrayMesh) -> MeshInstance3D:
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	_place(panel, label)
	return panel


func _batch(label: String, chip: ArrayMesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = chip
	batch.instance_count = count
	batch.custom_aabb = AABB(Vector3(-0.05, 0, -0.85), Vector3(1.86, 3.6, 1.7))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	_place(node, label)
	return batch


func _place(node: GeometryInstance3D, label: String) -> void:
	node.name = label
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 22.0
	add_child(node)


func _wall(p: Vector2, x := 0.0) -> Vector3:
	return Vector3(x, p.y, -p.x)


## Break the actual outline into triangles. Two edge vectors map the shared
## flake mesh to its own triangle, so the departing pieces fit the scar.
func _split() -> ArrayMesh:
	var rim := PackedVector2Array(RIM)
	var points := rim.duplicate()
	for i in 156:
		var candidate := Vector2(_rng.randf_range(-0.33, 0.35), _rng.randf_range(2.68, 3.23))
		if Geometry2D.is_point_in_polygon(candidate, rim):
			points.append(candidate)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brick := Surfaces.material("brick").duplicate() as StandardMaterial3D
	brick.albedo_color = Color(0.73, 0.73, 0.73)
	mesh.set_material(brick)
	mesh.set_normal(Vector3.RIGHT)
	var ids := Geometry2D.triangulate_delaunay(points)
	for i in range(0, ids.size(), 3):
		var a := points[ids[i]]
		var b := points[ids[i + 1]]
		var c := points[ids[i + 2]]
		var centre := (a + b + c) / 3.0
		if not Geometry2D.is_point_in_polygon(centre, rim):
			continue
		var area := (b - a).cross(c - a)
		if absf(area) < 0.00006:
			continue
		if area < 0.0:
			var temp := b
			b = c
			c = temp
		mesh.add_vertex(_wall(a, 0.002))
		mesh.add_vertex(_wall(c, 0.002))
		mesh.add_vertex(_wall(b, 0.002))
		var piece := Piece.new()
		piece.at = _wall(centre, 0.009)
		piece.shape = Basis(_wall(b - a), _wall(c - a), Vector3.RIGHT * HALF_DEPTH)
		piece.release = 0.037 + centre.distance_to(Vector2(-0.075, 2.92)) * 0.74 + _rng.randf_range(0, 0.085)
		piece.velocity = Vector3(_rng.randf_range(0.86, 1.53), _rng.randf_range(-0.13, 0.43),
				_rng.randf_range(-0.32, 0.34))
		piece.axis = Vector3(_rng.randf_range(-0.72, 0.72), _rng.randf_range(-0.9, 0.9), 1.0).normalized()
		piece.spin = _rng.randf_range(6.6, 18.4) * (-1.0 if i % 2 else 1.0)
		piece.rest = Basis(Vector3.UP, _rng.randf_range(-PI, PI)) * Basis(Vector3.BACK, PI * 0.5)
		piece.restitution = _rng.randf_range(0.07, 0.19)
		_pieces.append(piece)
	return mesh.commit()


func _hairlines() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.185, 0.185, 0.185)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(mat)
	_crack(tool, Vector2(-0.15, 3.08), Vector2(-0.44, 3.29))
	_crack(tool, Vector2(-0.22, 3.04), Vector2(-0.48, 2.97))
	_crack(tool, Vector2(-0.19, 2.95), Vector2(-0.33, 2.63))
	_crack(tool, Vector2(0.137, 2.79), Vector2(0.581, 2.631))
	_crack(tool, Vector2(0.215, 2.824), Vector2(0.597, 2.912))
	return tool.commit()


func _crack(tool: SurfaceTool, start: Vector2, end: Vector2) -> void:
	var axis := start.direction_to(end).orthogonal()
	var a := start
	var w := 0.0038
	for i in 23:
		var k := (i + 1) / 23.0
		var b := start.lerp(end, k) + axis * (_rng.randf_range(-0.009, 0.009) + 0.019 * sin(k * 8.0))
		var next := lerpf(0.0038, 0.00033, k)
		tool.set_normal(Vector3.RIGHT)
		for p: Vector2 in [a - w * axis, b - next * axis, a + w * axis,
				a + w * axis, b - next * axis, b + next * axis]:
			tool.add_vertex(_wall(p, 0.003))
		a = b
		w = next


func _chip() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.97
	mat.vertex_color_use_as_albedo = true
	tool.set_material(mat)
	# Clip the sharp corners, taper the back. The local origin stays at
	# the centroid of the parent triangle during flight and on the ground.
	var rim := [Vector2(0.054, 0.006), Vector2(0.874, 0.006), Vector2(0.898, 0.096),
			Vector2(0.085, 0.909), Vector2(0.006, 0.943), Vector2(0.006, 0.087)]
	for i in rim.size():
		var a: Vector2 = rim[i] - Vector2.ONE / 3.0
		var b: Vector2 = rim[(i + 1) % rim.size()] - Vector2.ONE / 3.0
		var u := Vector3(a.x, a.y, 1)
		var v := Vector3(b.x, b.y, 1)
		var s := Vector3(a.x * 0.91, a.y * 0.91, -1)
		var t := Vector3(b.x * 0.91, b.y * 0.91, -1)
		_tri(tool, v, u, Vector3.BACK, 0.42)
		_tri(tool, s, t, Vector3.FORWARD, 0.115)
		_tri(tool, u, v, s, 0.25)
		_tri(tool, v, t, s, 0.27)
	return tool.commit()


func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tone: float) -> void:
	tool.set_normal((c - a).cross(b - a).normalized())
	tool.set_color(Color(tone, tone, tone))
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)
