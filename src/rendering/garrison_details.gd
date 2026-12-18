extends "res://src/rendering/hamlet.gd"
## Street-facing silhouettes around the existing vehicles, drums and
## sandbag wall. The layout retains all cover, gaze blockers and shadows.


func dress(field: Node3D) -> void:
	var props := Node3D.new()
	props.name = "ScoutProps"
	field.add_child(props)
	_place(props, "Truck", Vector3(15.5, 0, -67), 40.0, _truck)
	var second := props.get_node("Truck").duplicate() as MeshInstance3D
	second.name = "FarTruck"
	second.position.x += 4.0
	props.add_child(second)
	_place(props, "Drums", Vector3(20.5, 0, -77.5), 35.0, _drums)
	_place(props, "GunNest", Vector3(-4.5, 0, -88), 34.0, _nest)


func _bar(a: Vector3, b: Vector3, width: float, tone: float) -> void:
	var turn := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	_board((a + b) * 0.5, Vector3(width, a.distance_to(b) + 0.008, width), tone, turn)


func _truck() -> void:
	# Raised cab behind a short square bonnet. Split windscreen, door
	# windows, projecting eaves and two hooded, unlit headlamps.
	_board(Vector3(0, 2.05, -1.54), Vector3(1.95, 0.57, 1.03), 0.137)
	_board(Vector3(0, 2.36, -1.58), Vector3(2.07, 0.082, 1.24), 0.24)
	_board(Vector3(0, 1.812, -2.51), Vector3(1.53, 0.056, 0.989), 0.135)
	_board(Vector3(0, 1.298, -3.015), Vector3(0.997, 0.89, 0.061), CHAR)
	for i in 9:
		_board(Vector3((i - 4) * 0.105, 1.298, -3.055), Vector3(0.037, 0.815, 0.028), 0.294)
	_board(Vector3(0, 0.71, -3.083), Vector3(2.21, 0.151, 0.158), 0.188)
	for side in [-1, 1]:
		var s := float(side)
		_board(Vector3(s * 0.46, 2.079, -2.062), Vector3(0.825, 0.397, 0.036), CHAR)
		_board(Vector3(s * 0.987, 2.079, -1.558), Vector3(0.036, 0.394, 0.797), CHAR)
		_board(Vector3(s * 1.012, 1.335, -1.54), Vector3(0.035, 0.906, 0.9), 0.104)
		_board(Vector3(s * 1.047, 1.651, -1.29), Vector3(0.066, 0.046, 0.18), 0.34)
		_board(Vector3(s * 1.024, 0.64, -1.076), Vector3(0.371, 0.081, 0.948), 0.153)
		_board(Vector3(s * 1.038, 0.909, -2.0), Vector3(0.321, 0.084, 1.017), 0.144)
		_turn_profile(Vector3(s * 0.762, 1.345, -2.99),
				PackedVector2Array([Vector2(0.11, 0), Vector2(0.144, 0.096), Vector2(0.129, 0.125),
				Vector2(0.001, 0.133)]), PackedFloat32Array([0.24, 0.68, 1.0]), 1.0, 0.44,
				Basis(Vector3.RIGHT, -PI * 0.5))
		_board(Vector3(s * 0.762, 1.421, -3.121), Vector3(0.25, 0.135, 0.063), IRON)
		for z in [-2.0, 0.0, 1.8]:
			_turn_profile(Vector3(s * 1.143, 0.42, z), PackedVector2Array([Vector2(0.294, 0),
					Vector2(0.27, 0.026), Vector2(0.184, 0.015), Vector2(0.113, 0.045),
					Vector2(0.106, 0.095), Vector2(0.001, 0.095)]),
					PackedFloat32Array([0.92, 0.26, 0.57, 0.24, 0.68]), 1.0, 0.31,
					Basis(Vector3.BACK, -s * PI * 0.5))
		# Bed slats and webbing crossing the existing canvas side.
		for i in 3:
			_board(Vector3(s * 1.059, 0.816 + 0.166 * i, 0.8), Vector3(0.038, 0.146, 3.587),
					0.093 + 0.024 * i)
		for i in 5:
			_board(Vector3(s * 1.081, 1.699, -0.934 + 0.867 * i), Vector3(0.046, 1.603, 0.079), 0.057)
	# The canopy rises gently over the flat collision-free canvas.
	for i in 10:
		var a := Vector3((i - 5) * 0.212, 2.501 + sin(PI * i / 10.0) * 0.305, 0.8)
		var b := Vector3((i - 4) * 0.212, 2.501 + sin(PI * (i + 1) / 10.0) * 0.305, 0.8)
		var depth := Vector3.BACK * 1.813
		_quad(a - depth, b - depth, b + depth, a + depth, 0.186)
		var centre := Vector3(0, 2.49, 0.8)
		_triangle(a + depth, b + depth, centre + depth, 0.124)
		_triangle(b - depth, a - depth, centre - depth, 0.124)


func _drums() -> void:
	# Eight old drums, each with a rolled lip and two raised hoops.
	var rim := PackedVector2Array([Vector2(0.304, 0.014), Vector2(0.309, 0.226),
			Vector2(0.324, 0.249), Vector2(0.324, 0.287), Vector2(0.309, 0.301),
			Vector2(0.309, 0.597), Vector2(0.324, 0.61), Vector2(0.324, 0.648),
			Vector2(0.309, 0.668), Vector2(0.309, 0.864), Vector2(0.323, 0.872),
			Vector2(0.323, 0.919), Vector2(0.299, 0.919), Vector2(0.001, 0.905)])
	var shades := PackedFloat32Array([0.34, 0.17, 0.83, 1, 0.43, 0.17, 0.83, 1, 0.36, 0.21, 0.7, 1, 0.4])
	for i in 8:
		var at := Vector3((i % 4) * 0.65, 0, -floorf(i / 4.0) * 0.65)
		_turn_profile(at, rim, shades, 1.0, 0.36 + 0.063 * (i % 3))
		_board(at + Vector3(0.15, 0.924, 0.09), Vector3(0.073, 0.047, 0.074), IRON)
	# A hand pump and the loop of its hose break the low skyline.
	_board(Vector3(-0.109, 1.173, 0), Vector3(0.107, 0.528, 0.112), 0.269)
	_bar(Vector3(-0.109, 1.443, -0.111), Vector3(-0.109, 1.303, 0.451), 0.052, EDGE)
	var hose := PackedVector3Array([Vector3(-0.1, 1.246, 0), Vector3(0.21, 1.23, -0.108),
			Vector3(0.34, 1.054, -0.093), Vector3(0.4, 0.959, 0.235), Vector3(0.48, 0.866, 0.398),
			Vector3(0.58, 0.481, 0.443), Vector3(0.729, 0.371, 0.444), Vector3(0.92, 0.462, 0.418),
			Vector3(1.12, 0.94, 0.356), Vector3(1.32, 0.96, 0.064)])
	for i in hose.size() - 1:
		_bar(hose[i], hose[i + 1], 0.055, CHAR)


func _nest() -> void:
	# Three courses of compressed sacks over the original nine blockers.
	# Keep the rear opening clear and the top below the old barrel.
	for i in 9:
		var turn := Basis(Vector3.UP, lerpf(PI * 0.8, -PI * 0.8, i / 8.0))
		for j in 3:
			var at := turn * Vector3(0, 0.136 + j * 0.263, -1.3)
			var tone := 0.226 + 0.047 * ((3 * i + 2 * j) % 5)
			_board(at, Vector3(0.79, 0.248, 0.483), tone * 0.64, turn)
			for k in 5:
				var a := (k - 2.5) * 0.15
				var b := a + 0.15
				var rise := 0.031 + 0.015 * sin(i + j * 2.1)
				var p := at + turn * Vector3(a, 0, -0.246 - rise * sin(PI * k / 5.0))
				var q := at + turn * Vector3(b, 0, -0.246 - rise * sin(PI * (k + 1) / 5.0))
				var up := Vector3.UP * 0.092
				_quad(q - up, q + up, p + up, p - up, tone)
				var lip := turn * Vector3(0, 0.039, 0.091)
				_quad(q + up, q + up + lip, p + up + lip, p + up, tone * 1.08)
	# Fixed prop, with a splayed rest and a projecting muzzle visible
	# from the street. The gunner keeps the existing pose.
	for side in [-1, 1]:
		_bar(Vector3(0, 0.872, -0.618), Vector3(side * 0.4, 0.018, -0.886), 0.066, IRON)
	_board(Vector3(0, 0.959, -0.446), Vector3(0.226, 0.161, 0.487), 0.087)
	_board(Vector3(0, 1.06, -0.426), Vector3(0.171, 0.055, 0.349), 0.144)
	_board(Vector3(0, 1.02, -1.449), Vector3(0.035, 0.13, 0.041), IRON)
	_turn_profile(Vector3(0, 0.95, -0.605), PackedVector2Array([Vector2(0.065, 0),
			Vector2(0.061, 0.859), Vector2(0.069, 0.901), Vector2(0.053, 0.968),
			Vector2(0.048, 1.195), Vector2(0.076, 1.279), Vector2(0.05, 1.279),
			Vector2(0.001, 1.183)]), PackedFloat32Array([0.59, 0.93, 0.42, 0.27, 0.64, 1.0, 0.04]),
			1.0, 0.198, Basis(Vector3.RIGHT, -PI * 0.5))
