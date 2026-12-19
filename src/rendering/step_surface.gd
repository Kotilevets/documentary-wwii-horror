extends RefCounted
## Foot contact in the first village. Sample the same level-zero texels and
## wheel hollows as road_wear.gdshader, without a GPU readback or a second
## noise generator. Only sampled on a real footfall.
const Wear := preload("res://src/rendering/road_wear.gd")
var _seed: Vector2
var _centre: Vector2
var _extent: Vector2
var _top: float
var _lines: Array[Vector2] = []
var _lengths: Array[float] = []


func bind(road: CSGBox3D, material: ShaderMaterial, eaves: Node3D) -> void:
	_seed = material.get_shader_parameter("seed_uv") * Wear.SIDE
	_centre = Vector2(road.global_position.x, road.global_position.z)
	_extent = Vector2(road.size.x, road.size.z) * 0.5
	_top = road.global_position.y + 0.5 * road.size.y
	for roof in eaves.get_children():
		for channel: MeshInstance3D in roof.get_children():
			var at := channel.global_position
			_lines.append(Vector2(at.x, at.z))
			_lengths.append((channel.mesh as PlaneMesh).size.y)


## x is the rendered surface height, y the amount of open water underfoot.
func sample(p: Vector2, wet: float) -> Vector2:
	var border := _extent.x - absf(p.x - _centre.x)
	if border > 0.0 and absf(p.y - _centre.y) < _extent.y:
		return _road(p, wet, border)
	for i in _lines.size():
		var offset := p - _lines[i]
		if absf(offset.x) > 0.48 or absf(offset.y) > _lengths[i] * 0.5:
			continue
		var clay := Wear.sample_cell(p * Vector2(0.083, 0.024) * Wear.SIDE)
		var fleck := Wear.sample_cell(p * Vector2(0.41, 0.25) * Wear.SIDE)
		var tint := Wear.sample_cell(p * 0.016 * Wear.SIDE)
		var cap := 1.0 - smoothstep(0.38, 0.492, absf(offset.y / _lengths[i]))
		var lip := absf(offset.x + 0.12 * (clay.r - 0.5))
		var spread := 0.19 + 0.09 * wet + 0.18 * (clay.b - 0.5) + 0.17 * (fleck.g - 0.5)
		var depth := cap * spread - lip + 0.057 * (tint.g - 0.5)
		if depth > 0.008 and cap > 0.01:
			return Vector2(0.002, smoothstep(0.03, 0.15, depth + 0.087 * (clay.g - 0.5) + 0.23 * (tint.b - 0.5)))
	return Vector2.ZERO


func _road(p: Vector2, wet: float, border: float) -> Vector2:
	var pools := Wear.sample_cell(_seed + p * Vector2(0.76, 0.36))
	var clods := Wear.sample_cell(_seed + Vector2(3.2*p.x - 0.65*p.y, 0.8*p.x + 1.52*p.y))
	var grit := Wear.sample_cell(_seed + p * 14.7)
	var bank := maxf(0.024, 0.04 + 0.21*clods.b + 0.139*(grit.b-0.5) + 0.172*(pools.g-0.5))
	if border < bank:
		return Vector2.ZERO
	var wash_uv := Vector2(1.69*p.x + 0.7*p.y, 1.41*p.y - 0.52*p.x)
	var wash := Wear.sample_cell(_seed + wash_uv + 0.73 * Vector2(clods.g, clods.b) + Vector2(7.5, 28.0))
	var bend := Wear.sample_cell(_seed + p.y * Vector2(0.159, 0.083) + Vector2(35, 9))
	var side := p.x - _centre.x - (bend.r - 0.5) * 0.43 - (clods.b - 0.5) * 0.14
	var gauge := minf(0.735, _extent.x * 0.435) + (bend.g - 0.5) * 0.11
	var width := 0.063 + 0.122 * clods.r
	var d := absf(absf(side) - gauge) + 0.112 * (clods.g - 0.5) + 0.054 * (grit.r - 0.5)
	var compact := (0.46 + 0.54 * smoothstep(0.23, 0.72, wash.b)) * (0.26 + 0.74 * smoothstep(0.19, 0.76, clods.b + bend.b * 0.26))
	var rut := (1.0 - smoothstep(width * 0.36 - 0.002, width + 0.002, d)) * compact
	var ridge := (1.0 - smoothstep(0.008, 0.080, absf(d - width - 0.028))) * compact
	var basin := 1.0 - smoothstep(0.054, 0.29 + clods.b * 0.34, d)
	var verge := 1.0 - smoothstep(0.0, 0.48, border - bank + 0.16 * (wash.b - 0.5))
	var level := 0.44*wash.r + 0.28*clods.r + 0.16*pools.r + 0.12*grit.b \
			+ 0.21*basin + 0.018*rut - 0.024*ridge - 0.14*verge
	level += wet * (0.034 + 0.083 * basin + 0.018 * rut) * (1.0 - verge)
	return Vector2(_top, smoothstep(0.757, 0.795, level))
