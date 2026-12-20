extends "res://src/rendering/field_flask.gd".Cover
## Rounded corners, tucked gussets and a scalloped flap. Reuse the
## canteen's millimetre pattern and its continuous leather keeper.
static var _bag: ArrayMesh
static var _belt: ArrayMesh


func pouch() -> ArrayMesh:
	if _bag == null:
		_strap([[65, 2, 15], [2, 2, 15], [-3, -1, 15], [-3, -10, 15],
				[3, -14, 15], [65, -15, 15]], 0.34)
		# The gusset draws in beneath the lid and flares at the seam.
		_case([[8, 41, 20, 0.18], [13, 49, 25, 0.20], [28, 50, 26, 0.24],
				[51, 49, 25, 0.21], [65, 48, 26, 0.34], [91, 48, 26, 0.28],
				[113, 50, 27, 0.39], [116, 50, 27, 0.31], [119, 46, 24, 0.20],
				[120, 23, 12, 0.19], [120, 1, 1, 0.16]], false)
		_case([[2, 1, 1, 0.36], [3, 32, 19, 0.33], [5, 46, 26, 0.43],
				[10, 51, 29, 0.39], [19, 53, 30, 0.35], [35, 53, 31, 0.31],
				[39, 54, 31, 0.46], [42, 54, 31, 0.34], [43, 52, 29, 0.19],
				[41, 50, 26, 0.16]], true)
		_strap([[24, -64, 9.5], [34, -66, 10.5], [51, -66, 10.5],
				[63, -61, 10], [72, -61, 9.5], [83, -61, 9.5],
				[93, -60, 8.5], [100, -61, 5], [103, -61, 1]], 0.32)
		_snap(Vector3(0, -34, -67), Vector3.FORWARD, 4.1)
		_snap(Vector3(0, -80, -63), Vector3.FORWARD, 6.4)
		# Stitches follow the curve around the flap rather than a decal.
		for i in range(-9, 10):
			var x := 5.0 * i
			var y := 34.0 + 13.0 * (1.0 - pow(absf(x) / 54.0, 2.3))
			var z := 32.0 + 31.7 * pow(1.0 - pow(absf(x) / 53.0, 5.0), 0.2)
			_loft([[0, 0.68, 0.68, 0.53], [3.1, 0.68, 0.68, 0.51]], 5, HIDE,
					Transform3D(Basis(Vector3.BACK, PI * 0.5 + x * 0.008), Vector3(x, -y, -z)))
		_bag = _finish()
	return _bag


func _case(rows: Array, flap: bool) -> void:
	var start := _v.size()
	for row: Array in rows:
		for i in 28:
			var a := TAU * i / 28.0
			var x := signf(sin(a)) * pow(absf(sin(a)), 0.4)
			var z := -signf(cos(a)) * pow(absf(cos(a)), 0.4)
			var y := float(row[0])
			var fold := smoothstep(0.73, 1.0, absf(x)) * (1.0 - absf(z))
			var tone := float(row[3])
			if flap:
				y += 15.0 * smoothstep(9.0, 42.0, y) * maxf(-z, 0.0) * (1.0 - pow(absf(x), 2.3))
			else:
				x *= 1.0 - 0.075 * fold * (1.0 + sin(y * 0.047 - 2.1))
				tone -= 0.075 * fold
			_point(Vector3(x * float(row[1]), -y, -32.0 + z * float(row[2])), tone, HIDE)
	_join(start, 28, rows.size())


## When the coat is hidden the same gear still needs a visible waist belt.
func waist() -> ArrayMesh:
	if _belt == null:
		_loft([[-92, 178, 144, 0.25], [-87, 181, 148, 0.52],
				[-83, 181, 148, 0.32], [-49, 181, 148, 0.30],
				[-46, 181, 148, 0.47], [-42, 176, 142, 0.23]], 36,
				HIDE, Transform3D.IDENTITY, false)
		for s: float in [-1, 1]:
			_wire(Vector3(-33, 67 + 21*s, -148), Vector3(33, 67 + 21*s, -148), 3.3, 0.64)
			_wire(Vector3(32*s, 46, -148), Vector3(32*s, 88, -148), 3.3, 0.55)
		_belt = _finish()
	return _belt
