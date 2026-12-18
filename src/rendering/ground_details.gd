extends "res://src/rendering/hamlet.gd"
## Short-range geometry, independent of collision, stealth and navigation.
## Separate, reproducible batches keep fallen boards and masonry in place.

const Wear := preload("res://src/rendering/road_wear.gd")
const ASH := preload("res://src/rendering/shaders/ash.gdshader")
static var _stains: Dictionary = {}
var _random := RandomNumberGenerator.new()


static func ash_material(half_size: Vector2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ASH
	var ground := Surfaces.material("ground")
	mat.set_shader_parameter(&"earth", ground.albedo_texture)
	mat.set_shader_parameter(&"earth_uv", Vector2(ground.uv1_scale.x, ground.uv1_scale.z))
	mat.set_shader_parameter(&"field", Wear.noise_tile())
	mat.set_shader_parameter(&"extent", half_size)
	return mat


func attach(root: Node3D, act: int) -> void:
	if act == 0:
		var yard := root.get_parent().get_node_or_null("Yard")
		if yard == null:
			return
		var cart := yard.get_node_or_null("Cart") as Node3D
		if cart != null:
			for side in [-1, 1]:
				var hub := Vector3(0.62, 0, side * 0.734)
				var mark := cart.transform * (hub + Vector3(0.96, 0, 0.07))
				_stain(root, "Wheel", mark, cart.rotation.y - 0.097, Vector2(2.94, 0.47))
		var well := yard.get_node_or_null("Well") as Node3D
		if well != null:
			_stain(root, "Seep", well.position, well.rotation.y, Vector2(3.43, 3.12))
			_place(root, "WellStones", well.position, 16, _stones)
	elif act == 1:
		# The two remembered kitchens at -26 stay free for the stove,
		# the luggage and the flashback. Vary what fell from each roof.
		for side in [-1, 1]:
			for i in [0, 2, 3]:
				var at := Vector3(6.09 * side, 0.04, -18.0 - 8.0 * i)
				var id := 4 + int(i) if side > 0 else int(i)
				_place(root, "Debris%d" % id, at, 25, _pile.bind(id))
				_stain(root, "Soot", at + Vector3(0, 0, 1.04), id * 0.13, Vector2(2.6, 2.4))


## Project only into the first centimetre. Black, feathered masks pick up
## the ground texture and shadow underneath. No new transparent floor mesh.
func _stain(root: Node3D, kind: String, at: Vector3, yaw: float, size: Vector2) -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	if not _stains.has(kind):
		var tile := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		var pattern := FastNoiseLite.new()
		pattern.seed = 31854
		pattern.frequency = 0.068
		for row in 128:
			for col in 128:
				var p := Vector2(col - 63.5, row - 63.5) / 63.5
				var n := pattern.get_noise_2d(col, row)
				var edge := p.length() + 0.32 * n
				var alpha := 0.61 * (1.0 - smoothstep(0.34, 0.84, edge))
				if kind == "Wheel":
					var v := absf(p.y - 0.19 * p.x * p.x + 0.13 * n)
					alpha = 0.59 * (1.0 - smoothstep(0.07, 0.46, v))
					alpha *= 1.0 - smoothstep(0.38, 0.98, absf(p.x))
				elif kind == "Seep":
					alpha = 0.75 * (1.0 - smoothstep(0.47, 0.79, edge))
				tile.set_pixel(col, row, Color(0, 0, 0, alpha * (0.88 - n * 0.23)))
		tile.generate_mipmaps()
		_stains[kind] = ImageTexture.create_from_image(tile)
	var mark := Decal.new()
	mark.size = Vector3(size.x, 0.014, size.y)
	mark.position = at
	mark.rotation.y = yaw
	mark.texture_albedo = _stains[kind]
	mark.normal_fade = 0.86
	mark.distance_fade_enabled = true
	mark.distance_fade_begin = 16.0
	mark.distance_fade_length = 5.0
	root.add_child(mark)


func _stones() -> void:
	_random.seed = 13557
	for i in 52:
		var turn := Basis(Vector3.UP, _random.randf() * TAU)
		var point := turn.x * _random.randf_range(0.93, 1.31)
		var s := _random.randf_range(0.016, 0.068)
		_chip(point, Vector3(s, s * 0.49, s * 0.78), _random.randf_range(0.056, 0.24), turn)


func _pile(id: int) -> void:
	_random.seed = 7581 + id * 101
	for i in 85:
		var x := _random.randf_range(-1.04, 1.06)
		var z := _random.randf_range(0.08, 1.88)
		var at := Vector3(x, 0, z)
		var turn := Basis(Vector3.UP, _random.randf() * TAU)
		var s := _random.randf_range(0.018, 0.086)
		var tone := _random.randf_range(0.044, 0.21) if i % 3 == 0 else 0.019
		_chip(at, Vector3(s, s * 0.68, s * 0.53), tone, turn)
	for i in 9:
		var turn := Basis(Vector3.UP, _random.randf() * TAU)
		var at := Vector3(_random.randf_range(-0.49, 0.56), 0.022, _random.randf_range(0.81, 1.78))
		var block := Vector3(_random.randf_range(0.108, 0.235), 0.069, 0.112)
		var tilt := turn * Basis(Vector3.RIGHT, _random.randf_range(-0.4, 0.4))
		_board(at, block, _random.randf_range(0.094, 0.163), tilt)
		_board(at + tilt.y * 0.036, block * Vector3(0.91, 0.1, 0.81), 0.234, tilt)
	for i in 6:
		var at := Vector3(_random.randf_range(-0.44, 0.31), 0.013 + 0.013 * i, _random.randf_range(0.72, 1.44))
		var tilt := Basis(Vector3.UP, _random.randf_range(-1.08, 1.08))
		tilt *= Basis(Vector3.BACK, -0.024 * i)
		_splinter(at, tilt, _random.randf_range(0.49, 1.14), _random.randf_range(0.07, 0.18))


func _chip(p: Vector3, s: Vector3, tone: float, turn: Basis) -> void:
	# A blunt fractured crown above a wider, buried skirt.
	var shift := turn.x * s.x * 0.14 - turn.z * s.z * 0.19
	var base: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i in 5:
		var angle := TAU * float(i) / 5.0 + _random.randf_range(-0.15, 0.15)
		var radius := turn.x * (cos(angle) * s.x) + turn.z * (sin(angle) * s.z)
		base.append(p + radius * _random.randf_range(0.8, 1.18) - Vector3.UP * 0.004)
		top.append(p + shift + radius * _random.randf_range(0.41, 0.76)
				+ Vector3.UP * s.y * _random.randf_range(0.48, 0.89))
	for i in 5:
		var j := (i + 1) % 5
		_quad(base[i], base[j], top[j], top[i], tone * _random.randf_range(0.49, 0.83))
		_triangle(top[i], top[j], p + shift + Vector3.UP * s.y, tone)


## Split the upper face into strips ending in uneven teeth. End grain is
## lighter where the unburnt heart of a broken shingle is exposed.
func _splinter(at: Vector3, turn: Basis, length: float, width: float) -> void:
	var depth := turn.y * 0.038
	var base := at + depth * 0.5
	var tone := _random.randf_range(0.023, 0.096)
	var a := base - turn.x * length * 0.5 - turn.z * width * 0.5
	var b := a + turn.x * length
	_quad(a, b, b - depth, a - depth, tone * 0.65)
	for i in 7:
		var c := a + turn.z * (width / 7.0)
		var d := c + turn.x * (length - _random.randf_range(0.0, 0.18))
		_quad(a, b, d, c, tone * _random.randf_range(0.79, 1.28))
		_quad(b, b - depth, d - depth, d, 0.15 if i % 2 else 0.094)
		_quad(a, c, c - depth, a - depth, tone * 0.69)
		a = c
		b = d
	_quad(a, a - depth, b - depth, b, tone * 0.72)
