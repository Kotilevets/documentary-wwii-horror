extends RefCounted
## Low woodland detail. Match the same upright cylinders as ForestCrowns,
## but size the flare to the real trunk, independently of the upper canopy.
## The FieldScenery switch owns these opaque, static, collision-free batches.

const FINISH := preload("res://src/rendering/shaders/woodland.gdshader")
const BARK := preload("res://assets/textures/pbr/bark/albedo.png")
const SHAPES := 3
const RADIUS := 0.32
const REACH := 1.48
static var _forms: Array[ArrayMesh] = []


static func attach(parent: Node3D, layout: Node3D) -> void:
	if not layout or parent.has_node("Woodland"):
		return
	var reserved := _clearings(layout)
	var to_field := parent.global_transform.affine_inverse() * layout.global_transform
	var cells: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	for child in layout.get_children():
		var tree := child as CSGCylinder3D
		if tree == null or tree.height < 9.0 or tree.cone or not tree.use_collision:
			continue
		var foot := tree.position - Vector3.UP * tree.height * 0.5
		var point := Vector2(foot.x, foot.z)
		var room := REACH * tree.radius / RADIUS + 0.05
		for rect: Rect2 in reserved:
			room = minf(room, point.distance_to(point.clamp(rect.position, rect.end)))
		var space := clampf((room - tree.radius - 0.05) / (tree.radius * (REACH / RADIUS - 1.0)), 0.0, 1.0)
		rng.seed = hash(foot) ^ 20573
		var shape := rng.randi_range(0, SHAPES - 1)
		var key := Vector3i(floori(foot.x / 28.0), shape, floori((foot.z + 4.0) / 26.0))
		if not cells.has(key):
			cells[key] = []
		var span := tree.radius / RADIUS
		var size := Vector3(span, rng.randf_range(0.88, 1.13), span)
		var axes := Basis(Vector3.UP, rng.randf() * TAU).scaled(size)
		var pose := to_field * Transform3D(axes, foot)
		cells[key].append([pose, Color(space, tree.radius, 0, 1)])
	if cells.is_empty():
		return
	if _forms.is_empty():
		var finish := ShaderMaterial.new()
		finish.shader = FINISH
		finish.set_shader_parameter(&"bark", BARK)
		for shape in SHAPES:
			_forms.append(Underwood.new().make(shape, finish))
	var root := Node3D.new()
	root.name = "Woodland"
	for key: Vector3i in cells:
		var plants: Array = cells[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = _forms[key.y]
		batch.instance_count = plants.size()
		for i in plants.size():
			batch.set_instance_transform(i, plants[i][0])
			batch.set_instance_custom_data(i, plants[i][1])
		var stand := MultiMeshInstance3D.new()
		stand.name = "Roots%d" % root.get_child_count()
		stand.multimesh = batch
		stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stand.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		stand.visibility_range_end = 34.0
		stand.visibility_range_end_margin = 3.0
		root.add_child(stand)
	parent.add_child(root)


static func _clearings(layout: Node3D) -> Array[Rect2]:
	var bounds: Array[Rect2] = []
	var road := layout.get_parent().get_node_or_null("Road") as CSGBox3D
	if road != null:
		bounds.append(_footprint(road))
	for child in layout.get_children():
		if child is CSGBox3D and child.has_meta(&"lane"):
			bounds.append(_footprint(child))
	if layout.has_node("FieldWire"):
		# Field wire crosses both edges of the wood. Some of the original
		# trunks also touch the west barracks and checkpoint barrier.
		bounds.append(Rect2(-13.7, -84.17, 45.4, 0.34))
		bounds.append(Rect2(-13.1, -118.14, 8.3, 32.28))
		bounds.append(Rect2(-13.0, -62.33, 18.6, 0.66))
	if layout.has_node("Garrison"):
		bounds.append(Rect2(-5.53, -12.87, 4.06, 1.74))
		bounds.append(Rect2(2.6, -25.2, 2.4, 2.4))
		bounds.append(Rect2(-5.3, -34.04, 2.6, 2.08))
	return bounds


static func _footprint(box: CSGBox3D) -> Rect2:
	var span := Vector2(box.size.x, box.size.z)
	return Rect2(Vector2(box.position.x, box.position.z) - span * 0.5, span)


class Underwood:
	const UP := Vector3.UP
	var _st := SurfaceTool.new()
	var _rng := RandomNumberGenerator.new()
	var _litter := false


	func make(shape: int, mat: Material) -> ArrayMesh:
		_rng.seed = 60493 + shape * 71
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st.set_material(mat)
		_flare(5 + shape)
		# Broken limbs leave a collar and a splintered, paler cut.
		for i in 3:
			var d := _radial(2.4 * i + _rng.randf_range(-0.49, 0.49))
			var base := d * 0.255 + UP * _rng.randf_range(0.74, 1.16)
			base.y += i * 0.7
			var reach := _rng.randf_range(0.14, 0.37)
			var end := base + d * reach + UP * reach * _rng.randf_range(0.21, 1.1)
			var mid := base.lerp(end, 0.54)
			_stick(base, mid, 0.103, 0.056, 7, false)
			_stick(mid.lerp(base, 0.17), end, 0.059, 0.037, 7, true)
		_litter = true
		_fall()
		_st.index()
		return _st.commit()


	# A complete skirt grows from inside the stem, with unequal ribs and
	# recesses. All five rings share the same angle samples at the seam.
	func _flare(lobes: int) -> void:
		var rings: Array[PackedVector3Array] = []
		var tones: Array[PackedFloat32Array] = []
		for row in 5:
			rings.append(PackedVector3Array())
			tones.append(PackedFloat32Array())
		for i in lobes:
			var length := _rng.randf_range(0.78, 1.19)
			var skew := _rng.randf_range(-0.10, 0.10)
			var crest := _rng.randf_range(0.81, 1.21)
			for k in range(-3, 3):
				var angle := TAU * (i + k / 6.0) / lobes
				var peak := pow(0.5 + 0.5 * cos(k * TAU / 6.0), 1.65)
				var rise := peak * crest
				var run := peak * length
				var shade := _rng.randf_range(0.92, 1.08)
				var d := _radial(angle)
				rings[0].append(d * 0.272 + UP * (0.51 + 0.24 * rise))
				rings[1].append(d * (0.306 + 0.033 * rise) + UP * (0.24 + 0.17 * rise))
				rings[2].append(_radial(angle + skew * 0.4) * (0.33 + 0.092 * run)
						+ UP * (0.098 + 0.151 * rise))
				rings[3].append(_radial(angle + skew * 0.7) * (0.365 + 0.261 * run)
						+ UP * (0.018 + 0.127 * rise))
				rings[4].append(_radial(angle + skew) * (0.426 + 0.43 * run) - UP * 0.041)
				tones[0].append(0.094)
				tones[1].append(0.08 + 0.012 * peak)
				tones[2].append((0.058 + 0.056 * peak) * shade)
				tones[3].append((0.029 + 0.061 * peak) * shade)
				tones[4].append(0.025)
				if k == 0:
					_root(_radial(angle + 0.56 * skew), length, crest)
		for j in 4:
			for i in rings[j].size():
				var n := (i + 1) % rings[j].size()
				var a := rings[j][i]
				var b := rings[j + 1][i]
				var c := rings[j][n]
				var d := rings[j + 1][n]
				var u := tones[j][i]
				var v := tones[j + 1][i]
				var w := tones[j][n]
				var t := tones[j + 1][n]
				_face(a, b, c, Vector3(u, v, w), 0.89)
				_face(c, b, d, Vector3(w, v, t), 0.89)


	# A crooked continuation of the high ridge. Each arch disappears
	# below grade at its shoulders and outer tip.
	func _root(d: Vector3, length: float, crest: float) -> void:
		var side := d.cross(UP)
		var drift := _rng.randf_range(-0.15, 0.15)
		var a := d * 0.433 + UP * 0.137 * crest
		var b := d * (0.434 + 0.29 * length) + side * drift * 0.37 + UP * 0.117 * crest
		var c := d * (0.46 + 0.436 * length) + side * drift + UP * 0.036
		var end := d * (0.47 + 0.61 * length) + side * drift * 0.81 - UP * 0.024
		_arch(a, b, side, 0.151, 0.089)
		_arch(b, c, side, 0.089, 0.058)
		_arch(c, end, side, 0.058, 0.01)
		if _rng.randf() > 0.42:
			var start := a.lerp(b, 0.87) - UP * 0.034
			var offset := side * (-0.208 if drift > 0 else 0.208)
			var tip := b + d * 0.152 + offset
			tip.y = 0.047
			_arch(start, tip, side, 0.075, 0.038)
			_arch(tip, tip + d * 0.138 + offset * 0.59 - UP * 0.07, side, 0.038, 0.009)


	func _arch(a: Vector3, b: Vector3, side: Vector3, ra: float, rb: float) -> void:
		for s: float in [-1.0, 1.0]:
			var edge := side * s
			var left := a + edge * ra * 0.61 - UP * ra * 0.31
			var right := b + edge * rb * 0.61 - UP * rb * 0.31
			var low := a + edge * ra
			var base := b + edge * rb
			low.y = -0.024
			base.y = -0.024
			_face(a, left, b, Vector3(0.103, 0.051, 0.096), 0.78)
			_face(b, left, right, Vector3(0.096, 0.051, 0.052), 0.78)
			_face(left, low, right, Vector3(0.051, 0.018, 0.046), 0.67)
			_face(right, low, base, Vector3(0.046, 0.018, 0.016), 0.67)


	func _stick(a: Vector3, b: Vector3, ra: float, rb: float, sides: int, broken: bool) -> void:
		var axis := a.direction_to(b)
		var right := axis.cross(UP).normalized()
		var end := PackedVector3Array()
		var start := PackedVector3Array()
		for i in sides:
			var d := right.rotated(axis, TAU * i / sides)
			var split := _rng.randf_range(-0.56, 1.01) if broken else 0.0
			start.append(a + d * ra)
			end.append(b + d * rb + axis * (split * rb))
		for i in sides:
			var j := (i + 1) % sides
			var g := _rng.randf_range(0.042, 0.11)
			_face(start[i], end[i], start[j], Vector3(g * 0.67, g, g * 0.71), 0.74)
			_face(start[j], end[i], end[j], Vector3(g * 0.71, g, 1.09 * g), 0.74)
			if broken:
				var pith := _rng.randf_range(0.14, 0.225)
				_face(end[i], end[j], b - axis * rb * 0.41, Vector3(pith, pith, 0.095), 0.26)


	func _fall() -> void:
		# Group fallen sticks and folded leaves in uneven windrows, leaving
		# a few bare wedges. Every fork starts on the main twig.
		for i in 3:
			var d := _radial(i * 2.4 + _rng.randf_range(-0.42, 0.42))
			var side := d.cross(UP)
			var hinge := d * _rng.randf_range(0.81, 1.02) + UP * 0.032
			var a := hinge - side * _rng.randf_range(0.22, 0.41) - UP * 0.028
			var b := hinge + side * 0.26 + d * 0.078 - UP * 0.022
			var t := b + side * 0.164 - d * 0.068 - UP * 0.006
			_stick(a, hinge, 0.016, 0.011, 4, false)
			_stick(hinge.lerp(a, 0.025), b, 0.012, 0.008, 4, false)
			_stick(b.lerp(hinge, 0.023), t, 0.008, 0.005, 4, true)
			_stick(hinge, hinge + d * 0.168 + side * 0.18 - UP * 0.029, 0.009, 0.003, 4, true)
			for k in 16:
				var r := _rng.randf_range(0.54, 1.29)
				var p := d.rotated(UP, _rng.randf_range(-0.82, 0.78)) * r
				var along := _radial(_rng.randf() * TAU)
				var length := _rng.randf_range(0.042, 0.092)
				var width := length * _rng.randf_range(0.23, 0.57)
				var shade := _rng.randf_range(0.048, 0.246)
				var root := p - along * length * 0.78 + UP * 0.0015
				var mid := p + UP * _rng.randf_range(0.008, 0.02)
				var tip := p + along * length + UP * _rng.randf_range(0.002, 0.011)
				for s: float in [-1.0, 1.0]:
					var edge := p + along.cross(UP) * s * width + UP * _rng.randf_range(0.002, 0.007)
					var v := shade * (0.68 + s * 0.12)
					_face(root, mid, edge, Vector3(shade * 0.47, shade, v), 0.0)
					_face(mid, tip, edge, Vector3(shade, shade * 0.74, v), 0.0)


	func _radial(angle: float) -> Vector3:
		return Vector3(cos(angle), 0, sin(angle))


	func _face(a: Vector3, b: Vector3, c: Vector3, tone: Vector3, grain: float) -> void:
		var normal := (c - a).cross(b - a).normalized()
		_st.set_normal(normal)
		_st.set_uv2(Vector2(1.0 if _litter else 0.0, 0.0))
		_st.set_uv(Vector2(tone.x, grain))
		_st.add_vertex(a)
		_st.set_uv(Vector2(tone.y, grain))
		_st.add_vertex(b)
		_st.set_uv(Vector2(tone.z, grain))
		_st.add_vertex(c)
