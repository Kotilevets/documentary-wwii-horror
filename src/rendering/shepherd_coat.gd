extends RefCounted
## Sectioned shepherd fitted to the ten original dog pivots. Dimensions in
## millimetres. Gait keeps its shoulder and hip anchors, and still swings
## diagonal pairs. The centred pad lies 18 mm forward of each leg origin.
static var _shared := {}


static func fit(part: StringName) -> ArrayMesh:
	if not _shared.has(part):
		var cut := Cutter.new()
		_shared[part] = cut.make(part)
	return _shared[part]


class Cutter:
	var _v := PackedVector3Array()
	var _n := PackedVector3Array()
	var _c := PackedColorArray()
	var _idx := PackedInt32Array()
	# All parts share a shader. Vertex alpha selects the local hinge.
	var _link := 1.0

	func make(part: StringName) -> ArrayMesh:
		match part:
			&"Torso":
				_trunk()
			&"LegFL", &"LegFR":
				_leg(true)
			&"LegBL", &"LegBR":
				_leg(false)
			&"Head":
				_head()
			&"Snout":
				_muzzle()
			&"EarL", &"EarR":
				_ear(-1.0 if part == &"EarL" else 1.0)
			&"Tail":
				_link = 0.75
				_loft([[-232, -17, 18, 19, 0.79], [-194, -12, 45, 54, 0.72],
						[-136, -44, 49, 60, 0.86], [-82, -96, 46, 74, 0.90],
						[-33, -162, 46, 82, 0.76], [13, -227, 41, 79, 0.69],
						[50, -274, 34, 65, 0.76], [94, -292, 27, 45, 0.68],
						[134, -288, 18, 28, 0.56], [173, -272, 2, 3, 0.42]])
			_:
				return null
		for i in _n.size():
			_n[i] = _n[i].normalized()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _v
		arrays[Mesh.ARRAY_NORMAL] = _n
		arrays[Mesh.ARRAY_COLOR] = _c
		arrays[Mesh.ARRAY_INDEX] = _idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


	func _trunk() -> void:
		# Sternum to rump. The dark saddle narrows at the withers.
		_link = 0.0
		_loft([[-452, 8, 24, 45, 1.45], [-419, 0, 81, 103, 1.61],
				[-371, -2, 122, 150, 1.69], [-307, -2, 142, 175, 1.52],
				[-225, -6, 148, 181, 1.64], [-119, -9, 139, 162, 1.72],
				[10, -5, 116, 135, 1.66], [125, -1, 106, 115, 1.63],
				[181, -2, 118, 122, 1.39], [246, -17, 139, 135, 1.33],
				[309, -39, 144, 145, 1.38], [372, -47, 105, 121, 1.29],
				[421, -43, 46, 64, 0.92], [429, -31, 12, 25, 0.81]],
				false, Vector3.ZERO, 0.0, 22, true)
		# Ruff and leaning neck in the same draw surface as the trunk.
		_link = 0.25
		_loft([[-84, -312, 93, 93, 1.22], [-19, -334, 139, 124, 1.60],
				[46, -341, 144, 140, 1.81], [91, -347, 131, 147, 1.67],
				[155, -379, 114, 125, 1.48], [206, -424, 92, 96, 1.22],
				[257, -452, 76, 80, 1.08], [281, -471, 37, 46, 1.12]], true)
		_link = 0.0
		for side in [-1, 1]:
			_loft([[-148, -290, 25, 44, 1.08], [-102, -304, 52, 74, 1.22],
					[-26, -305, 58, 95, 1.38], [53, -292, 47, 86, 1.42],
					[119, -248, 20, 42, 0.86]], true, Vector3(side * 89, 0, 0))


	func _leg(front: bool) -> void:
		# Stitch pad and hock into one profile to avoid a lit seam
		# where the moving paw flexes against the lower leg.
		var pad := [[-210, -15, 29, 34, 0.82], [-202, -18, 38, 48, 1.16],
				[-185, -13, 37, 44, 1.54], [-165, -1, 29, 30, 1.66]]
		if front:
			_loft(pad + [[-155, 9, 24, 27, 1.75],
					[-122, 8, 27, 27, 1.84], [-83, 4, 22, 24, 1.88],
					[-26, 6, 23, 24, 1.77], [28, 13, 27, 30, 1.70],
					[91, 24, 32, 43, 1.40], [139, 33, 38, 51, 1.27],
					[202, 7, 45, 64, 1.39], [259, -2, 47, 69, 1.42],
					[301, -5, 28, 33, 1.24]], true)
		else:
			_loft(pad + [[-131, 14, 21, 22, 1.68],
					[-59, 49, 23, 26, 1.76], [-32, 54, 26, 29, 1.67],
					[-8, 44, 26, 34, 1.55], [25, 26, 30, 43, 1.42],
					[91, -26, 37, 54, 1.31], [128, -48, 40, 62, 1.38],
					[185, -46, 53, 89, 1.20], [237, -22, 59, 90, 1.07],
					[271, -2, 51, 75, 0.92], [316, -3, 27, 42, 0.76]], true)
		for i in 4:
			var x := (i - 1.5) * 16.0
			_blob(Vector3(x, -195, -56 + 0.53 * absf(x)),
					Vector3(11, 14, 18), 1.42, 0.0)


	func _head() -> void:
		_loft([[-121, -17, 39, 36, 0.71], [-95, -9, 65, 64, 0.76],
				[-71, -2, 78, 81, 0.80], [-48, 0, 89, 92, 0.91],
				[-10, 4, 96, 96, 1.22], [28, 6, 96, 93, 1.31],
				[74, 6, 87, 87, 1.22], [101, 2, 61, 58, 1.14],
				[110, 0, 23, 24, 0.82]])
		for side in [-1, 1]:
			# Pale eyebrow, recessed lid and small, non-emissive glint.
			_blob(Vector3(side * 56, 35, -72), Vector3(22, 11, 18), 1.82, 0.0)
			_blob(Vector3(side * 53, 17, -83), Vector3(16, 11, 13), 0.44, 0.62)
			_blob(Vector3(side * 53, 17, -89), Vector3(11, 9, 10), 0.22, 0.82)
			_blob(Vector3(side * 57, 20, -97), Vector3(2, 2, 2), 1.98, 1.0)
			_blob(Vector3(side * 68, -25, -36), Vector3(22, 36, 43), 1.62, 0.0)


	func _muzzle() -> void:
		_loft([[-90, -2, 21, 15, 0.43], [-66, -4, 32, 24, 0.66],
				[-35, -3, 40, 31, 0.69], [5, -1, 47, 36, 0.65],
				[41, 5, 51, 43, 0.76], [94, 9, 63, 49, 0.77],
				[132, 10, 49, 39, 0.94]])
		_blob(Vector3(0, 6, -85), Vector3(30, 21, 19), 0.26, 0.61)
		for side in [-1, 1]:
			_blob(Vector3(side * 14, 7, -100), Vector3(7, 4, 3), 0.045, 0.0)
		# Two small canines sit behind the overlapping lips when closed.
		for side in [-1, 1]:
			_loft([[-43, -30, 0.7, 1.0, 1.82], [-33, -32, 2.4, 3.8, 2.0],
					[-22, -35, 3.2, 4.9, 1.61]], true, Vector3(side * 20, 0, 0), 0.61, 8)
		_link = 0.5
		_loft([[-62, -30, 16, 8, 0.49], [-39, -35, 29, 11, 0.85],
				[-4, -41, 39, 14, 1.07], [53, -42, 50, 20, 1.29],
				[111, -31, 52, 24, 1.27]])
		_blob(Vector3(0, -26, 4), Vector3(21, 8, 53), 1.53, 0.61)


	func _ear(side: float) -> void:
		_loft([[-105, 3, 26, 31, 0.72], [-69, 0, 39, 29, 0.79],
				[-39, 0, 36, 23, 0.90], [-9, 3, 28, 17, 1.06],
				[26, 9, 17, 11, 1.12], [54, 15, 6, 5, 1.17],
				[60, 16, 1, 1, 0.86]], true, Vector3.ZERO, 0.0, 16, false, side)
		_loft([[-63, -24, 14, 6, 0.40], [-43, -21, 23, 7, 0.39],
				[-13, -15, 17, 5, 0.46], [22, -1, 7, 3, 0.51],
				[40, 5, 2, 2, 0.52]], true, Vector3.ZERO, 0.0, 12, false, side)


	func _blob(centre: Vector3, radius: Vector3, tone: float, tag: float) -> void:
		var rows := []
		for i in 7:
			var angle := lerpf(-1.52, 1.52, i / 6.0)
			rows.append([radius.z * sin(angle), 0.0, radius.x * cos(angle),
					radius.y * cos(angle), tone])
		_loft(rows, false, centre, tag, 10)


	## Each row specifies its station, offset, two radii and tonal value.
	## Godot expects clockwise winding. Sum face normals for rounded edges.
	func _loft(rows: Array, upright := false, centre := Vector3.ZERO, tag := 0.0,
			sides := 14, saddle := false, ear := 0.0) -> void:
		var first := _v.size()
		for row: Array in rows:
			var station := float(row[0])
			for i in sides:
				var phase := i * TAU / sides
				var x := cos(phase) * float(row[2])
				var a := sin(phase) * float(row[3])
				var offset := float(row[1])
				var point := Vector3(x, offset + a, station)
				if upright:
					point = Vector3(x + ear * (station + 70.0) * 0.16, station, offset - a)
				var tone := float(row[4])
				if saddle:
					var edge := 0.39 * smoothstep(25.0, 240.0, absf(station + 15.0))
					tone *= 1.0 - 0.66 * smoothstep(edge - 0.51, edge + 0.03, sin(phase))
				_v.append((point + centre) * 0.001)
				_n.append(Vector3.ZERO)
				_c.append(Color(maxf(0.0, tone - 1.0), maxf(0.0, 1.0 - tone), tag, _link))
		var last := first + sides * (rows.size() - 1)
		for j in rows.size() - 1:
			var start := first + j * sides
			for i in sides:
				var a := start + i
				var b := start + (i + 1) % sides
				_triangle(a, a + sides, b)
				_triangle(b, a + sides, b + sides)
		for i in range(1, sides - 1):
			_triangle(first, first + i, first + i + 1)
			_triangle(last, last + i + 1, last + i)


	func _triangle(a: int, b: int, c: int) -> void:
		_idx.append(a)
		_idx.append(b)
		_idx.append(c)
		var normal := (_v[c] - _v[a]).cross(_v[b] - _v[a])
		_n[a] += normal
		_n[b] += normal
		_n[c] += normal
