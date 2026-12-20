extends RefCounted
## A flattened felt-covered canteen. The origin is the upper fold of the
## belt loop. Local -Z faces away from the wearer. All patterns below are
## in millimetres. The field equipment shader reads tone, metal and fabric.
static var _mesh: ArrayMesh


static func build() -> MeshInstance3D:
	if _mesh == null:
		_mesh = Cover.new().make()
	var bottle := MeshInstance3D.new()
	bottle.name = "FieldFlask"
	bottle.mesh = _mesh
	return bottle


class Cover:
	const HIDE := 0.0
	const WOOL := 0.5
	const TIN := 1.0
	const BODY := Vector3(0, 0, -44)
	var _v := PackedVector3Array()
	var _n := PackedVector3Array()
	var _c := PackedColorArray()
	var _idx := PackedInt32Array()


	func make() -> ArrayMesh:
		_jacket()
		_closure()
		_harness()
		return _finish()


	func _finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _v
		arrays[Mesh.ARRAY_NORMAL] = _n
		arrays[Mesh.ARRAY_COLOR] = _c
		arrays[Mesh.ARRAY_INDEX] = _idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


	func _point(p: Vector3, value: float, fabric: float) -> void:
		_v.append(p * 0.001)
		_c.append(Color(value, 0.76 if fabric == TIN else 0.0, fabric))


	## Join successive closed contours. The normal follows the slope of
	## the adjacent rings, including the return on the strap under the base.
	func _join(start: int, count: int, rows: int) -> void:
		for j in rows:
			var first := start + j * count
			for i in count:
				var k := first + i
				var next := first + (i + 1) % count
				var across := _v[next] - _v[first + posmod(i - 1, count)]
				var down := _v[k if j == rows - 1 else k + count] - _v[k if j == 0 else k - count]
				_n.append(across.cross(down).normalized())
				if j < rows - 1:
					_idx.append_array([k, k + count, next, next, k + count, next + count])


	## Each row gives the drop, two radii and a surface tone. The felt
	## buckles slightly where it is pinched by the middle band.
	func _loft(rows: Array, steps: int, fabric: float, frame: Transform3D, caps := true) -> void:
		var start := _v.size()
		for row: Array in rows:
			for i in steps:
				var angle := TAU * i / steps
				var u := sin(angle)
				var v := -cos(angle)
				var p := Vector3(u * float(row[1]), -float(row[0]), v * float(row[2]))
				var tone := float(row[3])
				if fabric == WOOL:
					var tuck := sin(7.0 * angle + p.y * 0.016) + 0.44 * sin(11.0 * angle - p.y * 0.053)
					var pull := 1.0 - smoothstep(6.0, 40.0, absf(p.y + 135.0))
					p += Vector3(u, 0, v) * tuck * (0.25 + 0.62 * pull)
					tone += 0.018 * tuck - 0.042 * pull
				_point(frame * p, tone, fabric)
		_join(start, steps, rows.size())
		if not caps:
			return
		for end in 2:
			var base := start + end * steps * (rows.size() - 1)
			var cap := _v.size()
			for i in steps:
				var source := base + (i if end == 0 else posmod(-i, steps))
				_v.append(_v[source])
				_c.append(_c[source])
				_n.append(frame.basis.y if end == 0 else -frame.basis.y)
			for i in range(1, steps - 1):
				_idx.append_array([cap, cap + i, cap + i + 1])


	func _wire(a: Vector3, b: Vector3, r: float, value: float) -> void:
		var frame := Transform3D(Basis(Quaternion(Vector3.DOWN, a.direction_to(b))), a)
		_loft([[0, r, r, value], [a.distance_to(b), r, r, value]], 7, TIN, frame)


	func _snap(at: Vector3, out: Vector3, r: float) -> void:
		var frame := Transform3D(Basis(Quaternion(Vector3.DOWN, out.normalized())), at)
		_loft([[-1.2, r, r, 0.26], [0.6, r, r, 0.38], [1.1, r * 0.88, r * 0.88, 0.74],
				[1.9, r * 0.55, r * 0.55, 0.51]], 10, TIN, frame)


	func _jacket() -> void:
		var frame := Transform3D(Basis.IDENTITY, BODY)
		_loft([[50, 20, 19, 0.32], [52, 23, 21, 0.55], [55, 24, 21, 0.46],
				[61, 35, 25, 0.55], [69, 46, 30, 0.52], [78, 55, 34, 0.56],
				[91, 62, 38, 0.52], [109, 67, 41, 0.51], [121, 69, 42, 0.55],
				[126, 69, 41, 0.46], [134, 67, 39, 0.37], [143, 69, 41, 0.45],
				[149, 70, 42, 0.56], [166, 70, 42, 0.53], [184, 67, 40, 0.50],
				[200, 61, 37, 0.52], [215, 51, 32, 0.46], [226, 36, 24, 0.45],
				[232, 21, 15, 0.42], [234, 9, 6, 0.38]], 28, WOOL, frame)
		# Folded side seam. A pair of bright rims and a recessed channel
		# stay legible in profile. The press studs follow the curved cloth.
		for side: float in [-1, 1]:
			var seam := [[58, 30, 23], [69, 46, 30], [78, 55, 34], [91, 62, 38],
					[109, 67, 41], [121, 69, 42], [134, 66, 38], [149, 70, 42],
					[166, 70, 42], [184, 67, 40], [200, 61, 37], [215, 51, 32],
					[226, 36, 24], [232, 21, 15]]
			var first := _v.size()
			for j in seam.size():
				var cross_section: Array = seam[j]
				var width := float(cross_section[1])
				var depth := float(cross_section[2])
				var d := float(cross_section[0])
				var a := side * 0.98
				var normal := Vector3(sin(a) * depth, 0, -cos(a) * width).normalized()
				var centre := BODY + Vector3(width * sin(a), -d, -depth * cos(a))
				var tangent := Vector3(-normal.z, 0, normal.x)
				var taper := minf(1.0, width * 0.022)
				for edge: Vector3 in [Vector3(-6, 0, 0.33), Vector3(-5, 2.4, 0.54),
						Vector3(3.6, 2.0, 0.44), Vector3(5, 2.4, 0.56),
						Vector3(5.5, 0.4, 0.31), Vector3(0, -2.0, 0.38)]:
					_point(centre + tangent * edge.x * taper + normal * edge.y, edge.z, WOOL)
			_join(first, 6, seam.size())
			for j: int in [3, 5, 8, 10]:
				var p := _v[first + 6 * j + 1].lerp(_v[first + 6 * j + 2], 0.58)
				_snap(p * 1000.0, _n[first + 6 * j + 2], 4.2)


	func _closure() -> void:
		var frame := Transform3D(Basis.IDENTITY, BODY)
		_loft([[25, 15, 15, 0.46], [35, 15, 15, 0.66], [37, 13, 13, 0.42],
				[43, 13, 13, 0.53], [45, 16, 16, 0.65], [47, 17, 17, 0.51],
				[51, 19, 19, 0.61], [54, 20, 20, 0.44]], 18, TIN, frame)
		# Low screw cap, rolled lower rim, rubber seal and retaining tab.
		_loft([[16, 12, 12, 0.53], [17, 16, 16, 0.69], [19, 17, 17, 0.49],
				[32, 17, 17, 0.46], [33, 18, 18, 0.72], [35, 18, 18, 0.42],
				[36, 15, 15, 0.37]], 20, TIN, frame)
		_loft([[36, 15.5, 15.5, 0.21], [38, 15, 15, 0.18]], 16, HIDE, frame, false)
		_loft([[20, 17, 17, 0.33], [21, 18, 18, 0.39], [28, 18, 18, 0.29],
				[29, 17, 17, 0.35]], 20, HIDE, frame, false)


	## The same rolled leather edge follows the back loop, the cap and the
	## bowl. Rows are drop, signed depth and half width of the strap.
	func _strap(rows: Array, tone: float) -> void:
		var first := _v.size()
		for j in rows.size():
			var a: Array = rows[maxi(0, j - 1)]
			var b: Array = rows[mini(rows.size() - 1, j + 1)]
			var out := Vector3(0, float(a[1]) - float(b[1]), float(a[0]) - float(b[0])).normalized()
			var p := Vector3(0, -float(rows[j][0]), float(rows[j][1]))
			var half := float(rows[j][2])
			for edge: Vector3 in [Vector3(-1, 0.2, -0.07), Vector3(-0.88, 1.4, 0.09),
					Vector3(0, 1.5, 0), Vector3(0.88, 1.4, 0.09),
					Vector3(1, 0.2, -0.07), Vector3(0.94, -1.6, -0.12),
					Vector3(-0.94, -1.6, -0.12)]:
				_point(p + Vector3.RIGHT * edge.x * half + out * edge.y, tone + edge.z, HIDE)
		_join(first, 7, rows.size())


	func _harness() -> void:
		# A broad loop folds over the belt at the attachment point.
		_strap([[93, -6, 11], [58, -2, 11], [7, -2, 11], [3, -4, 11],
				[2, -10, 11], [6, -14, 11], [48, -14, 11], [91, -10, 11]], 0.32)
		_loft([[125, 68, 40, 0.21], [126, 70, 42, 0.40], [128, 71, 43, 0.28],
				[141, 71, 43, 0.29], [143, 70, 42, 0.41], [144, 68, 40, 0.23]],
				28, HIDE, Transform3D(Basis.IDENTITY, BODY), false)
		# Long keeper, under the flask and back up the inner side.
		_strap([[98, -86, 8], [112, -87.5, 9], [122, -88, 9], [128, -89, 9],
				[142, -89, 9], [149, -88, 9], [166, -88, 9], [184, -86, 9],
				[200, -83, 9], [215, -78, 9], [226, -70, 9], [234, -59, 9],
				[236, -50, 9], [236, -38, 9], [234, -29, 9], [226, -18, 9],
				[215, -10, 9], [200, -5, 9], [184, -2.3, 9], [149, -1.8, 9],
				[125, -2.2, 9], [106, -3.2, 9], [84, -8, 9]], 0.29)
		_strap([[59, -23, 6], [36, -25, 6], [19, -25, 6], [15, -29, 6],
				[14, -43, 6], [15, -59, 6], [20, -63, 6], [35, -63, 6],
				[52, -67, 7], [69, -76, 8], [78, -80, 8], [89, -84, 8],
				[98, -87, 8], [108, -90, 8], [115, -91, 7], [119, -91, 3]], 0.36)
		_snap(Vector3(0, -25, -64), Vector3.FORWARD, 4.1)
		_snap(Vector3(0, -135, -90), Vector3.FORWARD, 4.8)
		# Wire buckle over the sloped shoulder, with a pivot and tongue.
		for side: float in [-1, 1]:
			_wire(Vector3(side * 11, -81, -83), Vector3(side * 11, -101, -89), 1.9, 0.67)
		_wire(Vector3(-12, -82, -83), Vector3(12, -82, -83), 1.9, 0.71)
		_wire(Vector3(-12, -100, -89), Vector3(12, -100, -89), 2.2, 0.54)
		_wire(Vector3(0, -101, -91), Vector3(0, -85, -86), 1.35, 0.71)
		_wire(Vector3(0, -85, -86), Vector3(0, -82, -83), 1.35, 0.64)
		for p: Vector3 in [Vector3(0, -73, -79.5), Vector3(0, -108, -91.3)]:
			var frame := Transform3D(Basis(Quaternion(Vector3.DOWN, Vector3.FORWARD)), p)
			_loft([[-0.8, 1.65, 1.65, 0.35], [0.4, 1.5, 1.5, 0.09]], 8, HIDE, frame)
