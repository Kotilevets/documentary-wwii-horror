extends "res://src/rendering/step_surface.gd"
## Act III uses the same wheel hollows as the first village, but the
## shoulder and the path above the wheel track have their own surfaces.
var _weather: Node
var _yard: Rect2
var _yard_top: float
var _trail: Rect2
var _trail_top: float


func bind(level: LevelBase) -> void:
	_weather = level.get_node("FieldScenery/GarrisonWeather")
	var layout := level.get_node("Layout")
	var yard := layout.get_node("YardSoil") as CSGBox3D
	_yard = _bounds(yard)
	_yard_top = yard.global_position.y + 0.5 * yard.size.y
	Wear.noise_tile()
	_seed = Wear.seed_uv(Wear.VILLAGE_SEED + 14.0) * Wear.SIDE
	for child in layout.get_children():
		var box := child as CSGBox3D
		if box == null:
			continue
		if box.has_meta(&"lane"):
			_centre = Vector2(box.global_position.x, box.global_position.z)
			_extent = Vector2(box.size.x, box.size.z) * 0.5
			_top = box.global_position.y + 0.5 * box.size.y
		elif box.has_meta(&"trail"):
			_trail = _bounds(box)
			_trail_top = box.global_position.y + 0.5 * box.size.y


static func _bounds(box: CSGBox3D) -> Rect2:
	var size := Vector2(box.size.x, box.size.z)
	return Rect2(Vector2(box.global_position.x, box.global_position.z) - size * 0.5, size)


## Pass the current wetness from WetSteps, or sample the weather directly.
## Its wetness and gap already use the paused clock, including on resume.
func sample(p: Vector2, wet: float = -1.0) -> Vector2:
	if not _yard.has_point(p) or p.x > 45.0:
		return Vector2.ZERO
	if wet < 0.0:
		wet = _weather.wetness
	var border := _extent.x - absf(p.x - _centre.x)
	if border > 0.0 and absf(p.y - _centre.y) < _extent.y:
		var hit := _road(p, wet, border)
		# The road shader discards the ragged edge, exposing the soil.
		if hit.x > _yard_top:
			if _trail.has_point(p):
				hit.x = _trail_top
			var path := smoothstep(0.0, 3.2, _trail.size.y * 0.5 - absf(p.y - _trail.get_center().y))
			hit.y *= 1.0 - 0.81 * path
			if absf(p.x) < 3.0 and p.y > 3.6 and p.y < 12.4:
				hit.y = 0.0
			return hit
	return Vector2(_yard_top, _puddle(p, wet))


## Mirror yard_depth in garrison_pools.gdshaderinc. The waterline uses
## the centre of the shader's antialiased edge, independent of the camera.
func _puddle(p: Vector2, wet: float) -> float:
	if absf(p.x-15.0) < 2.12 and absf(p.y+75.82) < 1.18:
		return 0.0
	var street := smoothstep(38.0, 48.0, -p.y) * (1.0 - smoothstep(107.0, 115.0, -p.y))
	if street <= 0.0:
		return 0.0
	var pools := Wear.sample_cell(_seed + p * Vector2(0.76, 0.36))
	var clods := Wear.sample_cell(_seed + Vector2(3.2*p.x - 0.65*p.y, 0.8*p.x + 1.52*p.y))
	var grit := Wear.sample_cell(_seed + p * 14.7)
	var wash_uv := Vector2(1.69*p.x + 0.7*p.y, 1.41*p.y - 0.52*p.x)
	var wash := Wear.sample_cell(_seed + wash_uv + 0.73 * Vector2(clods.g, clods.b) + Vector2(7.5, 28.0))
	var hollow := (p - Vector2(-3.02, -95.51)) * Vector2(0.68, 0.41)
	var drain := (p - Vector2(-5.32, -97.62)) * Vector2(1.97, 1.14)
	var lip := 0.31*(pools.g-0.5) + 0.21*(clods.b-0.5) + 0.14*(grit.g-0.5)
	var basin := 1.0 - smoothstep(0.32, 1.13, hollow.length() + lip)
	var approach := (p - Vector2(16.70, -73.70)) * Vector2(0.98, 1.25)
	basin = maxf(basin, 1.0 - smoothstep(0.35, 1.08, approach.length() + lip))
	var runoff := 1.0 - smoothstep(0.26, 1.18, drain.length() + lip)
	var dips := 0.45*wash.g + 0.32*pools.b + 0.16*clods.b + 0.07*grit.b
	var low := 0.68 + 0.16*wet + 0.21*(dips-0.5) + 0.07*(grit.r-0.5)
	var breach := smoothstep(0.71, 1.0, float(_weather.gap))
	var depth := maxf(dips * 0.81 + 0.105 * wet, maxf(low * basin, (low + 0.135 * breach) * runoff))
	return smoothstep(0.757, 0.795, depth * street)
