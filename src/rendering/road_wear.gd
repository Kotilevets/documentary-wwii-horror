extends RefCounted
## A material for the existing CSG road. Every box retains its own collision and
## blood decal layer. The surface only depends on world coordinates and the seed.

const ROAD := preload("res://src/rendering/shaders/road_wear.gdshader")
const SIDE := 128
const VILLAGE_SEED := 11.0
static var _noise: ImageTexture
static var _pixels: Image


static func seed_uv(value: float) -> Vector2:
	return Vector2(fposmod(value * 0.381966, 1.0), fposmod(value * 0.139621, 1.0))


static func make(original: StandardMaterial3D, centre_x: float, half_width: float,
		seed_value: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ROAD
	mat.set_shader_parameter(&"road_x", centre_x)
	mat.set_shader_parameter(&"half_width", maxf(half_width, 0.1))
	mat.set_shader_parameter(&"seed_uv", seed_uv(seed_value))
	mat.set_shader_parameter(&"field", noise_tile())
	var color := original.albedo_color.srgb_to_linear()
	mat.set_shader_parameter(&"brightness", color.get_luminance())
	mat.set_shader_parameter(&"road_uv", Vector2(original.uv1_scale.x, original.uv1_scale.z))
	mat.set_shader_parameter(&"dirt", original.albedo_texture)
	mat.set_shader_parameter(&"dry_roughness", original.roughness)
	if original.normal_enabled and original.normal_texture != null:
		mat.set_shader_parameter(&"relief", original.normal_texture)
		mat.set_shader_parameter(&"strength", original.normal_scale)
	# Surfaces.mapped assigns the same packed AO / roughness / metallic map
	# to all three slots. Procedural fallback materials have no such map.
	if original.roughness_texture != null and original.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN:
		mat.set_shader_parameter(&"orm", original.roughness_texture)
	return mat


## Act II's intersecting boxes must share this material. Both then evaluate the
## same ruts and standing water wherever the two top faces coincide.
static func crossing(mat: ShaderMaterial, cross_center_z: float, cross_half_width: float) -> void:
	mat.set_shader_parameter(&"cross_z", cross_center_z)
	mat.set_shader_parameter(&"cross_width", maxf(0.0, cross_half_width))


static func noise_tile() -> ImageTexture:
	if _noise == null:
		# Three independent channels, interpolated and mip-filtered on the GPU.
		# Generate once, using a private stream so replay RNG remains untouched.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7135683
		var samples := PackedInt32Array()
		samples.resize(SIDE * SIDE)
		for i in samples.size():
			samples[i] = rng.randi() & 0x7fffffff
		var tile := Image.create_from_data(SIDE, SIDE, false,
				Image.FORMAT_RGBA8, samples.to_byte_array())
		tile.generate_mipmaps()
		_pixels = tile
		_noise = ImageTexture.create_from_image(tile)
	return _noise


## Same repeat and linear filtering as the ground shaders. The CPU keeps
## the original 128-pixel field so a step never stalls the renderer.
static func sample_cell(q: Vector2) -> Color:
	var at := q - Vector2(0.5, 0.5)
	var ij := Vector2i(at.floor())
	var f := at - Vector2(ij)
	var x := posmod(ij.x, SIDE)
	var y := posmod(ij.y, SIDE)
	var xx := (x + 1) % SIDE
	var yy := (y + 1) % SIDE
	var a := _pixels.get_pixel(x, y).lerp(_pixels.get_pixel(xx, y), f.x)
	var b := _pixels.get_pixel(x, yy).lerp(_pixels.get_pixel(xx, yy), f.x)
	return a.lerp(b, f.y)
