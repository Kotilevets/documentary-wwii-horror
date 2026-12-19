extends RefCounted
## A shared overcoat on a weathered stake. Keep its old CSG for the exact
## collision shape that patrols, sight rays and the navigation bake expect.
static var _mesh: ArrayMesh
var _tool := SurfaceTool.new()
var _offset := 0


func make() -> MeshInstance3D:
	if _mesh == null:
		_weave()
	var piece := MeshInstance3D.new()
	piece.name = "HangingCoat"
	piece.mesh = _mesh
	return piece


func _weave() -> void:
	var cloth := Surfaces.material("canvas").duplicate() as StandardMaterial3D
	cloth.vertex_color_use_as_albedo = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.uv1_scale = Vector3.ONE * 3.4
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_material(cloth)
	# Height, half width, depth radius and lateral displacement.
	_panel([
		[0.245, 0.235, 0.137, 0.023], [0.26, 0.24, 0.14, 0.023],
		[0.53, 0.232, 0.138, 0.014], [0.79, 0.213, 0.14, 0.005],
		[0.99, 0.18, 0.123, 0.002], [1.1, 0.183, 0.135, 0.0],
		[1.28, 0.205, 0.14, 0.0], [1.405, 0.23, 0.128, 0.0],
		[1.45, 0.213, 0.117, 0.0], [1.486, 0.109, 0.09, 0.0],
		[1.487, 0.125, 0.101, 0.0], [1.547, 0.119, 0.105, 0.0],
		[1.549, 0.088, 0.08, 0.0]], 0.0)
	for side: float in [-1, 1]:
		_panel([
			[0.693, 0.049, 0.042, 0.259], [0.71, 0.053, 0.046, 0.26],
			[0.76, 0.054, 0.047, 0.264], [0.765, 0.049, 0.046, 0.264],
			[0.97, 0.056, 0.062, 0.273], [1.052, 0.062, 0.071, 0.27],
			[1.084, 0.053, 0.061, 0.27], [1.11, 0.061, 0.069, 0.269],
			[1.31, 0.068, 0.08, 0.242], [1.405, 0.079, 0.09, 0.227],
			[1.455, 0.065, 0.071, 0.224], [1.47, 0.012, 0.016, 0.206]], side)
		var tip := Vector3(0.005 * side, 1.115, 0.167)
		var notch := Vector3(0.133 * side, 1.36, 0.14)
		var collar := Vector3(0.079 * side, 1.475, 0.094)
		var fold := Vector3(0.057 * side, 1.352, 0.17)
		_quad(tip, notch, fold, Vector3(0, 1.28, 0.16), 0.82)
		_quad(fold, Vector3(0.165 * side, 1.391, 0.134), collar,
				Vector3(0.019 * side, 1.48, 0.118), 1.0)
	_tool.generate_normals()
	_mesh = _tool.commit()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_offset = 0
	var wood := Surfaces.material("wood").duplicate() as StandardMaterial3D
	wood.vertex_color_use_as_albedo = true
	_tool.set_material(wood)
	_beam(Vector3.ZERO, Vector3(0.097, 1.8, 0.09), Basis.IDENTITY)
	_beam(Vector3(0.327, 1.415, 0), Vector3(0.055, 0.644, 0.05), Basis(Vector3.BACK, PI * 0.495))
	_tool.generate_normals()
	_tool.commit(_mesh)


func _panel(rows: Array, side: float) -> void:
	var count := 48 if side == 0.0 else 20
	var start := _offset
	_offset += rows.size() * count
	for j in rows.size():
		var row: Array = rows[j]
		for i in count:
			var a := TAU * float(i) / count
			var y := float(row[0])
			var width := float(row[1])
			var depth := float(row[2])
			var x := float(row[3])
			var z := 0.0
			var shade := 0.7
			if side == 0.0:
				var fall := 1.0 - smoothstep(0.25, 1.49, y)
				var seam := i == 0 or 2 * i == count
				var pleat := sin(9.0 * a + y) + 0.62 * cos(13.0 * a - 0.7 * y)
				depth += (0.008 + 0.014 * fall) * pleat
				width += 0.012 * fall * pleat
				y += fall * fall * (0.04 * cos(3.0 * a) + 0.018 * sin(7.0 * a))
				shade += 0.19 * pleat
				if seam:
					depth -= 0.025
					shade = 0.16
				if j == 0 or j == 9:
					shade *= 0.43
			else:
				var drop := clampf((1.45 - y) / 0.75, 0.0, 1.0)
				x *= side
				z = 0.11 * drop * drop - 0.022 * side
				y += side * drop * 0.042 + 0.009 * sin(a * 2.0)
				depth += 0.005 * sin(5.0 * a + y)
				shade = 0.32 if j in [0, 3, 6] else 0.76
			_tool.set_color(Color(shade, shade, shade))
			_tool.add_vertex(Vector3(x + width * sin(a), y, z + depth * cos(a)))
			if j > 0:
				var l := start + j * count + i
				var r := start + j * count + (i + 1) % count
				for n in [l - count, l, r, r, r - count, l - count]:
					_tool.add_index(n)


func _beam(at: Vector3, size: Vector3, axis: Basis) -> void:
	var hi := at + axis.y * size.y
	var x := axis.x * size.x * 0.5
	var z := axis.z * size.z * 0.5
	var corners := PackedVector3Array([-x - z, -x + z, x + z, x - z])
	var top := corners.duplicate()
	if size.y > 1.0:
		# The stake was cut at a slant. Leave two splintered faces at its tip.
		top[0] += Vector3(0.012, -0.037, 0)
		top[1] += Vector3(0.011, -0.064, 0.004)
		top[2] += Vector3(0.006, -0.023, 0)
		top[3] += Vector3(0.003, 0, 0)
	for i in 4:
		var j := (i + 1) % 4
		_quad(at + corners[i], hi + top[i], hi + top[j], at + corners[j], 0.34)
	_quad(hi + top[0], hi + top[3], hi + top[2], hi + top[1], 0.59)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: float) -> void:
	_tool.set_color(Color(tone, tone, tone))
	for p: Vector3 in [a, b, c, a, c, d]:
		_tool.add_vertex(p)
		_tool.add_index(_offset)
		_offset += 1
