extends Node3D
## First village only. A light shower builds and recedes. The road retains
## water longer than the air. All motion uses FieldScenery's paused clock.
const Eaves := preload("res://src/rendering/eaves.gd")
const Ground := preload("res://src/rendering/step_surface.gd")
const RainMix := preload("res://src/audio/rain_mix.gd")
const Wear := preload("res://src/rendering/road_wear.gd")
const RAIN := preload("res://src/rendering/shaders/rainfall.gdshader")
const WOOD := preload("res://src/rendering/shaders/wet_timber.gdshader")
const COUNTS := [5800, 14900, 22100]
const HOUSE := Vector4(0, 6, 3.46, 2.71)
const NEIGHBOUR := Vector4(-9, 8, 2.96, 2.46)
const BARN := Vector4(12, -4, 3.37, 2.82)

var intensity := 0.0
var wetness := 0.0
var wind := Vector2.ZERO
var eaves := Eaves.new()
var bed := RainMix.new()
var steps := preload("res://src/rendering/wet_steps.gd").new()
var _drops := MultiMeshInstance3D.new()
var _rain := ShaderMaterial.new()
var _timber := ShaderMaterial.new()
var _road: ShaderMaterial
var _film: MeshInstance3D
var _quality := 1
var _enabled := false
var _moving := false
var _time := 0.0
var _airstream := Vector2.ZERO


func build(field: Node3D, road: ShaderMaterial) -> void:
	name = "Weather"
	field.add_child(self)
	var level := field.get_parent() as LevelBase
	_film = level.player.camera.get_node("PostProcess/BasePass")
	_road = road
	_timber.shader = WOOD
	_timber.set_shader_parameter(&"wash", Wear.noise_tile())
	for label in ["IzbaWoodwork", "Neighbour", "BarnTimber"]:
		(field.get_node(label) as MeshInstance3D).material_override = _timber
	_seed_rain()
	eaves.name = "Eaves"
	add_child(eaves)
	eaves.build(level)
	bed.name = "RainMix"
	add_child(bed)
	add_child(steps)
	steps.setup(level, road, eaves, _film, sheltered)


static func rain_tile(count: int, bounds: AABB) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 190417
	for i in batch.instance_count:
		var p := Vector3(rng.randf_range(-14.5, 14.5), 0.0, rng.randf_range(-14.5, 14.5))
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	# The shader wraps the tile at its invisible edge around the active eye.
	batch.custom_aabb = bounds
	return batch


func _seed_rain() -> void:
	var batch := rain_tile(COUNTS.back(), AABB(Vector3(-60, -1, -70), Vector3(120, 12, 118)))
	_rain.shader = RAIN
	_rain.set_shader_parameter(&"house", HOUSE)
	_rain.set_shader_parameter(&"neighbour", NEIGHBOUR)
	_rain.set_shader_parameter(&"barn", BARN)
	_drops.name = "Rain"
	_drops.multimesh = batch
	_drops.material_override = _rain
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_drops)


func configure(enabled: bool, moving: bool, quality: int) -> void:
	_enabled = enabled
	_moving = enabled and moving
	_quality = quality
	_drops.multimesh.visible_instance_count = COUNTS[quality]
	_drops.visible = _moving
	eaves.visible = enabled
	steps.configure(enabled, _moving)
	set_process(enabled and not _moving)
	bed.set_active(enabled)
	advance(_time)


static func sheltered(point: Vector3) -> bool:
	for roof: Vector4 in [HOUSE, NEIGHBOUR, BARN]:
		var height := 3.49 if roof == BARN else 2.8
		if point.y < height and absf(point.x - roof.x) < roof.z and absf(point.z - roof.y) < roof.w:
			return true
	return false


func advance(seconds: float) -> void:
	var dt := maxf(0.0, seconds - _time)
	_time = seconds
	# Different periods keep gusts and rainfall from moving in lockstep.
	intensity = Ground.rain_at(seconds) if _enabled else 0.0
	wetness = Ground.water_at(seconds) if _enabled else 0.0
	var gust := 1.56 + 0.71 * sin(0.63 * seconds) + 0.28 * sin(1.65 * seconds)
	wind = Vector2(gust, -0.36 * gust + 0.37 * sin(0.47 * seconds))
	var fall := intensity if _moving else 0.0
	if _moving:
		_airstream += wind * dt * 0.115
		_rain.set_shader_parameter(&"seconds", seconds)
		_rain.set_shader_parameter(&"strength", fall)
		_rain.set_shader_parameter(&"wind", wind)
	eaves.set_weather(seconds, fall, wind, wetness)
	_road.set_shader_parameter(&"shower", Vector3(seconds, fall, wetness))
	_timber.set_shader_parameter(&"water", wetness)
	var mist := (0.075 + 0.072 * (1.0 - intensity)) if _enabled else 0.0
	_film.set_instance_shader_parameter(&"hollow_air", Vector4(_airstream.x, _airstream.y, mist, _quality))
	if _enabled:
		_mix(dt)


func _process(delta: float) -> void:
	# Reduced motion freezes the field clock, but the listener can still
	# step indoors. Keep the two sound beds tracking the moving camera.
	_mix(delta)


func _mix(dt: float) -> void:
	steps.advance(dt, intensity, wetness, wind)
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		bed.mix_at(dt, intensity, sheltered(eye.global_position), wind.x)


func _exit_tree() -> void:
	if is_instance_valid(_film):
		_film.set_instance_shader_parameter(&"hollow_air", Vector4.ZERO)
		_film.set_instance_shader_parameter(&"lashes", Vector4.ZERO)
