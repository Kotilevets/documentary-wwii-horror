extends RefCounted
## Continuation of the forest beyond the invisible level limits. Each strip
## has real parallax. The colliding trees inside the limits remain the only
## cover. Keep the two sides separate for frustum culling on the long road.

const FORMS := 5
static var _forms: Array[ArrayMesh] = []
var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _root: Node3D


func _ensure_forms() -> void:
	if _forms.is_empty():
		for i in FORMS:
			_forms.append(_tree(i))


func attach_dawn(field: Node3D) -> void:
	# The boy lies under the same trees he will see along the road.
	_ensure_forms()
	_root = field
	_rng.seed = 41
	var groups := [[], [], [], [], []]
	for layer in 3:
		var count := 10 + layer * 7
		for i in count:
			var angle := TAU * (i + _rng.randf_range(-.32, .32)) / count
			if layer == 0 and i == 0:
				continue
			var distance := 5.1 + layer * 6.1 + _rng.randf_range(-.88, 1.65)
			var origin := Vector3(sin(angle), 0., -cos(angle)) * distance
			var width := _rng.randf_range(.64, 1.04)
			var height := _rng.randf_range(.95, 1.4)
			var turn := Basis(Vector3.UP, _rng.randf() * TAU)
			var variant := _rng.randi_range(0, FORMS-1)
			groups[variant].append(Transform3D(turn.scaled(Vector3(width,height,width)), origin))
	_plant(groups)


func attach(field: Node3D, act: int) -> void:
	_ensure_forms()
	_root = Node3D.new()
	_root.name = "Treeline"
	field.add_child(_root)
	_rng.seed = 20901 + act * 167
	match act:
		0:
			_strip(Vector2(-36, -48), Vector2(36, -48), Vector2.UP)
			_strip(Vector2(-33, 25), Vector2(33, 25), Vector2.DOWN, true)
			for side in [-1, 1]:
				_strip(Vector2(side * 32, -50), Vector2(side * 32, 27), Vector2(side, 0), true)
		1:
			_strip(Vector2(-14, -165), Vector2(32, -165), Vector2.UP)
			_strip(Vector2(-14, 14), Vector2(32, 14), Vector2.DOWN)
			for x in [-14, 32]:
				_strip(Vector2(x, -166), Vector2(x, 14), Vector2(signi(x), 0))
		2:
			_strip(Vector2(-17, -135), Vector2(29, -135), Vector2.UP)
			_strip(Vector2(-11, 14), Vector2(11, 14), Vector2.DOWN)
			for side in [-1, 1]:
				_strip(Vector2(7 * side, 14), Vector2(7 * side, -41), Vector2(side, 0))
				# Keep the service road behind the western fence free of trunks.
				var x := 28 if side > 0 else -21
				_strip(Vector2(x, -137), Vector2(x, -43), Vector2(side, 0))


func _strip(start: Vector2, end: Vector2, outward: Vector2, village := false) -> void:
	var groups := [[], [], [], [], []]
	var distance := start.distance_to(end)
	var tangent := start.direction_to(end)
	for layer in 4:
		var step: float = [3.65, 2.85, 2.67, 2.31][layer]
		var amount := ceili(distance / step)
		for i in amount:
			var u := (float(i) + _rng.randf()) * step
			var offset := 1.65 + float(layer) * 5.2 + _rng.randf_range(0.0, 3.8)
			var point := start + tangent * u + outward * offset
			# Plant behind the farmyards rather than through windows or lanes.
			if village:
				if outward == Vector2.DOWN:
					point.y += 15.0 * (1.0 - smoothstep(22.0, 30.0, absf(point.x)))
				else:
					point.x += outward.x * 17.0 * (1.0 - smoothstep(21.0, 29.0, absf(point.y + 7.0)))
			var origin := Vector3(point.x, -0.23, point.y)
			var turn := Basis(Vector3.UP, _rng.randf() * TAU)
			var w := _rng.randf_range(0.68, 1.35)
			var height := _rng.randf_range(0.64, 1.26) + float(layer) * 0.075
			var variant := _rng.randi_range(0, FORMS - 1)
			if layer > 1 and variant == 4:
				variant = i % 3
			groups[variant].append(Transform3D(turn.scaled(Vector3(w, height, w)), origin))
			if layer <= 1 and _rng.randf() < 0.84:
				# Small firs along the fringe break up the view between trunks.
				var scale := _rng.randf_range(0.11, 0.46)
				var delta := tangent * _rng.randf_range(0.82, 2.48) + outward * 0.65
				groups[i % 3].append(Transform3D(turn.scaled(Vector3(0.68, scale, 0.68)),
						origin + Vector3(delta.x, 0, delta.y)))
	_plant(groups)


func _plant(groups: Array) -> void:
	for variant in FORMS:
		var poses: Array = groups[variant]
		if poses.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _forms[variant]
		mm.instance_count = poses.size()
		for i in poses.size():
			mm.set_instance_transform(i, poses[i])
		var stand := MultiMeshInstance3D.new()
		stand.multimesh = mm
		stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stand.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		stand.visibility_range_end = 122.0
		stand.visibility_range_end_margin = 7.0
		_root.add_child(stand)


func _tree(variant: int) -> ArrayMesh:
	_rng.seed = 50603 + 189 * variant
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	_st.set_material(mat)
	var height := _rng.randf_range(11.0, 14.6)
	var tip := Vector3(_rng.randf_range(-0.74, 0.74), height, _rng.randf_range(-0.4, 0.4))
	var radius := _rng.randf_range(0.145, 0.25)
	for k in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0) * radius
		var b := a.rotated(Vector3.UP, TAU / 6.0)
		_tri(a, b, tip + b * 0.09, 0.032)
		_tri(a, tip + b * 0.09, tip + a * 0.09, 0.028)
	var fir := variant < 3
	var first := _rng.randf_range(0.064, 0.264) if fir else 0.32
	# The outer foot of each tree blends into a low crown of brush.
	for j in 10:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * j)
		var shoulder := ray.cross(Vector3.UP) * _rng.randf_range(0.17, 0.47)
		var outer := ray * _rng.randf_range(0.39, 1.21)
		var peak := outer * 0.82 + Vector3.UP * _rng.randf_range(0.48, 1.08)
		_tri(outer - shoulder, outer + shoulder, peak, 0.025)
		_tri(outer - shoulder, peak + shoulder * 0.76, Vector3.ZERO, 0.014)
	var count := 48 if fir else 19
	for i in count:
		var t := float(i) / count
		var angle := 2.4 * i + _rng.randf_range(-0.46, 0.46)
		var d := Vector3(cos(angle), 0.0, sin(angle))
		var p := tip * lerpf(first, 0.986, t)
		var length := _rng.randf_range(1.59, 3.05) * (1.0 - 0.9 * t)
		if fir:
			_frond(p, d, length)
		else:
			_twigs(p, d, length)
	return _st.commit()


func _frond(p: Vector3, d: Vector3, length: float) -> void:
	var up := Vector3.UP
	var end := p + d * length - up * length * _rng.randf_range(0.09, 0.43)
	var across := d.cross(up)
	_tri(p + up * 0.06, p - up * 0.13, end, 0.021)
	for i in 4:
		var at := p.lerp(end, i * 0.22)
		var reach := length * (1.0 - 0.17 * i)
		var shoulder := across * reach * 0.22
		var fall := reach * _rng.randf_range(0.19, 0.49)
		var tuft := at + d * reach * 0.41 - up * fall
		var shade := _rng.randf_range(0.009, 0.03)
		_tri(at, tuft - shoulder, tuft + up * (fall * 0.36), shade, true)
		_tri(at, tuft + up * (fall * 0.36), tuft + shoulder, shade * 0.91, true)
		_tri(at - shoulder * 0.48, at + shoulder * 0.4, tuft, shade * 0.72, true)


func _twigs(p: Vector3, d: Vector3, length: float) -> void:
	var up := Vector3.UP
	var across := d.cross(up)
	var hinge := p + (d + up * 0.61) * length * 0.6
	var reach := (d + up * _rng.randf_range(1.02, 2.51)) * length * 0.62
	for axis in [up, across]:
		var delta: Vector3 = axis * 0.058
		_tri(p + delta, p - delta, hinge - delta * 0.52, 0.023)
		_tri(p + delta, hinge - delta * 0.52, hinge + delta * 0.52, 0.023)
		_tri(hinge + delta * 0.52, hinge - delta * 0.52, hinge + reach, 0.018)
	for j in 4:
		var at := hinge + reach * (j * 0.23)
		var drift := across * length * _rng.randf_range(-0.6, 0.6)
		_tri(at + d * 0.017, at - d * 0.017, at + reach * 0.49 + drift, 0.018)


func _tri(a: Vector3, b: Vector3, c: Vector3, shade: float, spray := false) -> void:
	_st.set_normal((c - a).cross(b - a).normalized())
	_st.set_color(Color(shade, shade, shade))
	_st.set_uv(Vector2(1.5,.99) if spray else Vector2.ZERO)
	_st.add_vertex(a)
	_st.set_uv(Vector2(1.01,.01) if spray else Vector2.ZERO)
	_st.add_vertex(b)
	_st.set_uv(Vector2(1.99,.01) if spray else Vector2.ZERO)
	_st.add_vertex(c)
