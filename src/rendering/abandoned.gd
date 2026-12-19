extends RefCounted
## The nearest western fireplace, between its two surviving beams.
## This is surface dressing only. The kitchens and memory at -26 stay clear.
const PLACE := Vector3(-6.22, 0.04, -18.24)
const Props := preload("res://src/rendering/study_props.gd")


static func attach(level: Node3D) -> Node3D:
	var field := level.get_node("FieldScenery")
	var corner := field.get_node_or_null("Abandoned") as Node3D
	if corner != null:
		return corner
	corner = Node3D.new()
	corner.name = "Abandoned"
	corner.position = PLACE
	field.add_child(corner)
	var work := Workshop.new()
	work.dress(corner)
	return corner


class Workshop:
	extends "res://src/rendering/hamlet.gd"

	const CUP := Vector3(-0.287, 0.0, 0.116)
	const DISH := Vector3(0.255, 0.0, -0.052)
	static var _boot: Array[Texture2D] = []
	static var _shade: Texture2D
	var _rng := RandomNumberGenerator.new()


	func dress(root: Node3D) -> void:
		_place(root, "FallenStool", Vector3.ZERO, 23.0, _stool)
		_place(root, "Crockery", Vector3.ZERO, 16.0, _crockery)
		_place(root, "EscapeTrail", Vector3.ZERO, 15.0, _trail)
		_marks(root.get_node("EscapeTrail") as Node3D)
		if Props.place(root, "mug", CUP, -0.67, 1.15) == null:
			_place(root, "Mug", CUP, 16.0, _enamel_cup.bind(Vector3.ZERO, Basis(Vector3.UP, -0.67), 0.78))


	# Local X points from the seat towards the feet. A tenon still sticks
	# out of the apron where the near leg split above the cross rail.
	func _stool() -> void:
		_rng.seed = 72654
		var seat := Vector3(-0.473, 0.179, -0.134)
		var rot := Basis(Vector3.UP, 0.135)
		for i in 3:
			var at := seat + rot.z * (i - 1) * 0.121
			_board(at, Vector3(0.034, 0.358, 0.119), 0.136 - i * 0.027, rot)
			_board(at + Vector3.UP * 0.18, Vector3(0.032, 0.004, 0.116), 0.24 - i * 0.025, rot)
			for j in 7:
				var p := at + rot * Vector3(0.0177, _rng.randf_range(-0.071, 0.071), j * 0.015 - 0.045)
				_triangle(p - Vector3.UP * 0.086, p + rot.z * 0.004,
						p + Vector3.UP * _rng.randf_range(0.04, 0.103), 0.045)
		for z: int in [-1, 1]:
			for y: int in [-1, 1]:
				var broken := y == 1 and z == 1
				var joint := seat + rot * Vector3(0.017, 0.136 * y, 0.135 * z)
				var axis := rot * Basis(Vector3.BACK, y * 0.051)
				var span := 0.135 if broken else 0.392
				_board(joint + axis.x * (span * 0.5), Vector3(span, 0.048, 0.045), 0.10, axis)
				_board(joint + axis.x * 0.054, Vector3(0.013, 0.05, 0.047), 0.046, axis)
				_board(joint - rot.x * 0.035, Vector3(0.005, 0.012, 0.012), IRON, axis)
				for k in 6:
					var d := axis * Vector3(0, k * 0.007 - 0.018, 0.0229)
					_triangle(joint + d, joint + d + axis.y * 0.004,
							joint + d + axis.x * (span * _rng.randf_range(0.3, 0.99)), 0.043)
				var tip := joint + axis.x * span
				if broken:
					_fray(tip, axis)
				else:
					_board(tip - axis.x * 0.017, Vector3(0.036, 0.049, 0.046), 0.049, axis)
			_board(seat + rot * Vector3(0.05, 0, z * 0.135), Vector3(0.065, 0.236, 0.019), TIMBER, rot)
			_board(seat + rot * Vector3(0.047, z * 0.136, 0), Vector3(0.058, 0.018, 0.24), TIMBER, rot)
		_board(seat + rot * Vector3(0.284, 0, -0.135), Vector3(0.024, 0.31, 0.024), EDGE, rot)
		_board(seat + rot * Vector3(0.279, -0.15, 0), Vector3(0.021, 0.02, 0.26), EDGE, rot)
		var loose := Basis(Vector3.UP, 1.07)
		var leg := Vector3(-0.005, 0.024, 0.057)
		_board(leg, Vector3(0.212, 0.048, 0.045), 0.12, loose)
		_board(leg - loose.x * 0.093, Vector3(0.028, 0.049, 0.046), 0.053, loose)
		_fray(leg + loose.x * 0.106, loose)
		for i in 21:
			var p := Vector3(_rng.randf_range(-0.22, 0.07), 0.003, _rng.randf_range(-0.11, 0.12))
			_board(p, Vector3(_rng.randf_range(0.015, 0.071), 0.006, 0.005),
					EDGE if i % 4 == 2 else CHAR, Basis(Vector3.UP, _rng.randf_range(-0.7, 0.7)))


	func _fray(at: Vector3, turn: Basis) -> void:
		for i in 7:
			var a := at + turn * Vector3(0, 0.024, i * 0.0063 - 0.022)
			var b := a + turn.z * 0.0063
			var c := a + turn * Vector3(_rng.randf_range(0.01, 0.058), -0.013, 0.002)
			var cut := turn.y * 0.047
			_triangle(a, b, c, _rng.randf_range(0.15, 0.29))
			_triangle(a, c, a - cut, EDGE)
			_triangle(b, b - cut, c, 0.086)
			_triangle(a - cut, c, b - cut, TIMBER)


	# Each piece retains the glaze, dark stripe and pale lip of the same
	# turned bowl. The missing side has fallen outwards onto the hearth.
	func _crockery() -> void:
		_rng.seed = 366
		_shard(DISH, 0.89, 5.19, 28, Basis.IDENTITY)
		_shard(DISH + Vector3(0.044, 0, -0.032), 5.22, 6.10, 7, Basis.IDENTITY)
		_shard(DISH + Vector3(0.083, 0, 0.039), -0.15, 0.66, 6, Basis.IDENTITY)
		for i in 17:
			var a := _rng.randf_range(-1.0, 1.34)
			var p := DISH + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.163, 0.271)
			var s := _rng.randf_range(0.006, 0.022)
			var tip := p + Vector3.UP * s * 0.48
			_triangle(p - Vector3.RIGHT * s, tip, p + Vector3.BACK * s, 0.34)
			_triangle(p + Vector3.RIGHT * s, tip, p - Vector3.BACK * s, 0.52)
		# A bent spoon between the broken foot and the cup.
		var stem := Basis(Vector3.UP, -0.21)
		var end := Vector3(-0.139, 0.0, 0.19)
		_board(end - stem.x * 0.089 + Vector3.UP * 0.006, Vector3(0.112, 0.006, 0.012), 0.22, stem)
		_turn_profile(end, PackedVector2Array([Vector2(0.016, 0), Vector2(0.032, 0.012),
				Vector2(0.03, 0.013), Vector2(0.011, 0.003), Vector2(0.0, 0.003)]),
				PackedFloat32Array([0.72, 1.5, 0.8, 0.66]), 1.0, 0.23, Basis(stem.x * 1.38, stem.y, stem.z * 0.74))


	func _shard(at: Vector3, start: float, stop: float, count: int, turn: Basis) -> void:
		var profile := PackedVector2Array([Vector2(0.002, 0), Vector2(0.066, 0),
				Vector2(0.071, 0.011), Vector2(0.113, 0.048), Vector2(0.12, 0.064),
				Vector2(0.123, 0.073), Vector2(0.116, 0.075), Vector2(0.111, 0.061),
				Vector2(0.107, 0.055), Vector2(0.064, 0.017), Vector2(0.002, 0.012)])
		var tones := PackedFloat32Array([0.14, 0.16, 0.30, 0.26, 0.082, 0.65, 0.52, 0.067, 0.46, 0.39])
		for i in count:
			var a := turn * Vector3.RIGHT.rotated(Vector3.DOWN, lerpf(start, stop, float(i) / count))
			var b := turn * Vector3.RIGHT.rotated(Vector3.DOWN, lerpf(start, stop, float(i + 1) / count))
			for j in profile.size() - 1:
				var lo := profile[j]
				var hi := profile[j + 1]
				var p := at + turn.y * lo.y
				var q := at + turn.y * hi.y
				_quad(p + a * lo.x, p + b * lo.x, q + b * hi.x, q + a * hi.x,
						tones[j] * _rng.randf_range(0.94, 1.04))
		for angle: float in [start, stop]:
			var v := turn * Vector3.RIGHT.rotated(Vector3.DOWN, angle)
			var edge := PackedVector3Array()
			for pt in profile:
				edge.append(at + v * pt.x + turn.y * pt.y)
			for j in 4:
				_quad(edge[j], edge[j + 1], edge[9 - j], edge[10 - j], 0.17)
			_triangle(edge[4], edge[5], edge[6], 0.17)


	func _trail() -> void:
		_rng.seed = 2286
		# Two ruts fade where the seat caught the edge of a hot coal.
		for side: int in [-1, 1]:
			for i in 8:
				var p := Vector3(-0.956 + i * 0.062, 0.0015, -0.122 + side * 0.134 + 0.0024 * i)
				var width := _rng.randf_range(0.007, 0.024)
				_face(p, Vector3.BACK * width, Vector3.RIGHT * 0.032, 0.009)
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			# Thin, broken tread bars on renderers without projected decals.
			for i in 5:
				var post := _track(i)
				for j in 17:
					if j == 5:
						continue
					var half := _width((j - 8) * 0.016)
					var across := post.basis.z * half
					var along := post.basis.x * _rng.randf_range(0.004, 0.008)
					var at := post.origin + post.basis.x * ((j - 8) * 0.016)
					_face(at + Vector3.UP * 0.001, across, along, 0.009)


	func _track(i: int) -> Transform3D:
		var side := 1.0 if i % 2 == 0 else -1.0
		var point := Vector3(-1.177 + 0.558 * i, 0.0, 0.361 + 0.102 * side - 0.044 * maxf(0, i - 2))
		return Transform3D(Basis(Vector3.UP, -side * 0.105 + 0.027 * i), point)


	func _marks(trail: Node3D) -> void:
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			return
		if _boot.is_empty():
			_boot = [_stamp(1.0), _stamp(-1.0)]
			var shade := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			for y in 64:
				for x in 64:
					var v := (Vector2(x, y) - Vector2(31.5, 31.5)) / 31.5
					var edge := pow(absf(v.x), 3.0) + pow(absf(v.y), 3.0)
					shade.set_pixel(x, y, Color(0, 0, 0, 0.87 * (1.0 - smoothstep(0.01, 1.0, edge))))
			shade.generate_mipmaps()
			_shade = ImageTexture.create_from_image(shade)
		for i in 5:
			var post := _track(i)
			_mark(trail, _boot[i % 2], post.origin, Vector2(0.315, 0.159), post.basis.get_euler().y, 1.0 - 0.044 * i)
		_mark(trail, _shade, CUP, Vector2(0.18, 0.159), 0.0)
		_mark(trail, _shade, DISH, Vector2(0.31, 0.27), 0.0)
		_mark(trail, _shade, Vector3(-0.473, 0, -0.134), Vector2(0.16, 0.54), 0.135)
		_mark(trail, _shade, Vector3(-0.255, 0, -0.163), Vector2(0.57, 0.45), 0.135, 0.46)
		for side in [-1, 1]:
			var foot := Vector3(-0.473, 0, -0.134) + Basis(Vector3.UP, 0.135) * Vector3(0.21, 0, side * 0.135)
			_mark(trail, _shade, foot, Vector2(0.55, 0.136), 0.135)
		_mark(trail, _shade, Vector3(-0.005, 0, 0.057), Vector2(0.31, 0.127), 1.07)


	func _mark(root: Node3D, stamp: Texture2D, at: Vector3, size: Vector2, yaw: float, opacity := 1.0) -> void:
		var mark := Decal.new()
		mark.position = at
		mark.rotation.y = yaw
		mark.size = Vector3(size.x, 0.012, size.y)
		mark.texture_albedo = stamp
		mark.modulate = Color(1, 1, 1, opacity)
		mark.normal_fade = 0.84
		mark.distance_fade_enabled = true
		mark.distance_fade_begin = 9.0
		mark.distance_fade_length = 4.0
		root.add_child(mark)


	# Straight front of the heel, narrow waist and a rounded toe.
	func _width(x: float) -> float:
		if x < -0.052:
			return 0.04 * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, -x - 0.104) / 0.032, 2)))
		var ball := 0.031 + 0.023 * smoothstep(-0.04, 0.051, x)
		return ball * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, x - 0.067) / 0.071, 2)))


	# Preserve the actual ash and light underneath. Break up both the sole
	# and its rim with two scales of grit rather than a uniform dark overlay.
	func _stamp(side: float) -> Texture2D:
		var tile := Image.create(160, 80, false, Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.seed = 3611 if side > 0 else 214
		noise.frequency = 0.093
		var rng := RandomNumberGenerator.new()
		rng.seed = noise.seed
		for col in 160:
			var x := (col - 79.5) * 0.315 / 160.0
			var width := _width(x)
			for row in 80:
				var z := (row - 39.5) * 0.159 / 80.0 * side
				var heel := x < -0.052
				var wobble := noise.get_noise_2d(col, row)
				var grit := rng.randf_range(-1, 1)
				var arch := 0.0 if heel else 0.039 * (1.0 - smoothstep(0, 0.075, absf(x + 0.028)))
				var edge := minf(width - z, width + z - arch)
				edge = minf(edge, 0.138 - absf(x))
				edge = minf(edge, absf(x + 0.052 + 0.05 * z) - 0.008)
				var flecks := 0.012 * wobble + 0.007 * grit
				var pressure := smoothstep(-0.008, 0.005, edge + flecks)
				var ridge := absf(fposmod(x + 0.36 * absf(z) + 0.003 * wobble, 0.021) - 0.0105)
				var tread := 0.66 + 0.34 * smoothstep(0.001, 0.004, ridge)
				var tint := clampf(0.81 + 0.36 * wobble + 0.20 * grit, 0.0, 1.0)
				tile.set_pixel(col, row, Color(0, 0, 0, pressure * tread * tint))
		tile.generate_mipmaps()
		return ImageTexture.create_from_image(tile)
