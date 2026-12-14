extends RefCounted
## Purely visual upper branches. Keep the original shadow and collision
## of every trunk. The four shapes are shared across levels and reloads.

const SHAPES := 4
static var _meshes: Dictionary = {}


## Only tall, upright timber directly under this layout. Wheels, posts,
## buildings and the independent forest in the dream are left alone.
static func placements(layout: Node3D) -> Array:
	var groups := []
	for i in SHAPES:
		groups.append([])
	var rng := RandomNumberGenerator.new()
	for child in layout.get_children():
		var tree := child as CSGCylinder3D
		if tree == null or tree.height < 9.0 or tree.cone or not tree.use_collision:
			continue
		var foot := tree.position - Vector3.UP * tree.height * 0.5
		rng.seed = hash(foot)
		var shape := rng.randi_range(0, SHAPES - 1)
		var width := rng.randf_range(0.82, 1.16)
		var size := Vector3(width, tree.height * 0.1, width)
		var turn := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		groups[shape].append(Transform3D(turn.scaled(size), foot))
	return groups


static func attach(layout: Node3D) -> void:
	if layout.has_node("ForestCrowns"):
		return
	var groups := placements(layout)
	var crowns := Node3D.new()
	crowns.name = "ForestCrowns"
	layout.add_child(crowns)
	for shape in SHAPES:
		if groups[shape].is_empty():
			continue
		if not _meshes.has(shape):
			_meshes[shape] = _make_shape(shape)
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _meshes[shape]
		batch.instance_count = groups[shape].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, groups[shape][i])
		var stand := MultiMeshInstance3D.new()
		stand.name = "Crown%d" % shape
		stand.multimesh = batch
		stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stand.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		crowns.add_child(stand)


static func _make_shape(shape: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 43871 + shape
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.165, 0.165, 0.165)
	bark.roughness = 1.0
	bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(bark)
	var fir := shape % 2 == 0
	var tip := Vector3(rng.randf_range(-0.49, 0.49), 11.6 + shape * 0.48, 0.0)
	_limb(st, Vector3.UP * 9.7, tip, 0.34, 0.013)
	var count := 25 if fir else 13
	for i in count:
		var t := float(i) / count
		var theta := 2.4 * i + rng.randf_range(-0.46, 0.46)
		var radial := Vector3(cos(theta), 0.0, sin(theta))
		var y := lerpf(3.9 + shape * 0.34, tip.y - 0.25, t)
		var fork := Vector3.UP * y
		fork.x = tip.x * maxf(0.0, y - 9.7) / (tip.y - 9.7)
		var reach := rng.randf_range(1.7, 3.25) * (1.0 - t * 0.64)
		if fir:
			_bough(st, rng, fork, radial, reach)
		else:
			_fork(st, rng, fork, radial, reach)
	return st.commit()


## Bent boughs, with short, staggered fans of hanging needles.
static func _bough(st: SurfaceTool, rng: RandomNumberGenerator, base: Vector3, d: Vector3, span: float) -> void:
	var across := d.cross(Vector3.UP)
	var end := base + d * span - Vector3.UP * rng.randf_range(0.05, 0.53)
	_limb(st, base, end, 0.10, 0.012)
	for i in 6:
		var t := 0.08 + i * 0.138
		var p := base.lerp(end, t)
		var length := span * (1.0 - t) * 0.43
		var mid := p + d * length - Vector3.UP * rng.randf_range(0.18, 0.45)
		for side in [-1.0, 1.0]:
			var edge := mid + across * (float(side) * length * rng.randf_range(0.46, 0.92))
			_face(st, p, edge, mid - Vector3.UP * 0.08)
			_face(st, p, base.lerp(end, t + 0.17), edge)


## A bare branch changes direction at its joints. Smaller forks point up.
static func _fork(st: SurfaceTool, rng: RandomNumberGenerator, base: Vector3, d: Vector3, span: float) -> void:
	var across := d.cross(Vector3.UP)
	var joint := base + (d * 0.56 + Vector3.UP * rng.randf_range(-0.15, 0.6)) * span
	_limb(st, base, joint, 0.14, 0.074)
	for side in [-1.0, 1.0]:
		var aim := across * float(side) * rng.randf_range(0.16, 0.56) + d * rng.randf_range(0.18, 0.53)
		var elbow := joint + (aim + Vector3.UP * rng.randf_range(0.13, 0.7)) * span
		_limb(st, joint, elbow, 0.08, 0.037)
		var twig := elbow + (aim * 0.63 + Vector3.UP * 0.25) * span
		_limb(st, elbow, twig, 0.04, 0.008)
		_limb(st, elbow, elbow + (d * 0.08 + Vector3.UP * 0.47) * span, 0.034, 0.005)


static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var axis := (b - a).normalized()
	var normal := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.UP).normalized()
	for i in 4:
		var u := normal.rotated(axis, i * PI * 0.5)
		var v := normal.rotated(axis, (i + 1) * PI * 0.5)
		_face(st, a + u * ra, b + u * rb, a + v * ra)
		_face(st, a + v * ra, b + u * rb, b + v * rb)


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
