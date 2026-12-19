extends "res://tools/check_kettle_view.gd"
## First village. --stills gives a selection of weather angles.
## --roll at 30 Hz records the real field and its two continuous sound beds.
const Weather := preload("res://src/rendering/village_weather.gd")
const VIEWS := [
	["house", Vector3(-1.22, 1.386, 6.17), Vector3(-2.71, 1.47, 6.01), 41.0],
	["front", Vector3(-1.50, 1.41, 5.17), Vector3(-1.54, 1.45, 3.65), 36.0],
	["yard", Vector3(6.11, 1.38, -0.02), Vector3(1.58, 1.50, 5.70), 54.0],
	["sill", Vector3(4.52, 1.61, 4.88), Vector3(3.41, 1.16, 6.36), 58.0],
	["lip", Vector3(4.11, 2.19, 5.82), Vector3(3.44, 2.52, 6.33), 46.0],
	["wheel", Vector3(4.28, 0.50, 5.81), Vector3(3.60, 0.13, 6.46), 44.0],
	["pool", Vector3(6.23, 0.53, 3.35), Vector3(6.73, 0.02, 4.12), 40.0],
	["ring", Vector3(6.23, 0.53, -0.97), Vector3(6.73, 0.02, -0.20), 40.0],
	["mirror", Vector3(6.02, 0.44, 5.12), Vector3(4.88, 0.04, 5.83), 47.0],
	["rut", Vector3(5.87, 0.55, -2.0), Vector3(7.10, 0.07, -3.32), 43.0],
	["road", Vector3(5.33, 1.13, 3.0), Vector3(6, 0.24, -1.7), 52.0],
	["silhouette", Vector3(5.80, 0.58, -22.4), Vector3(6.63, 0.14, -25.28), 45.0],
	["mist", Vector3(3.79, 1.16, -12.64), Vector3(-5.60, 1.68, -26.69), 38.0],
	["forest", Vector3(5.43, 0.95, -14.65), Vector3(2.84, 1.75, -28.15), 43.0],
	["ashes", Vector3(-4.82, 1.45, -1.9), Vector3(-9.43, 1.45, -6.73), 54.0],
	["well", Vector3(-5.96, 1.515, -0.544), Vector3(-4.81, 1.16, 4.12), 41.0],
]
var _field: Node3D
var _weather: Weather
var _scene: LevelBase


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = true
	_scene = _level(0, VIEWS[0][1], VIEWS[0][2], VIEWS[0][3])
	_scene.get_node("SignalFlare").autofire = false
	_scene.get_node("BurnedHouse/Memory").set_physics_process(false)
	_field = _scene.get_node("FieldScenery")
	_weather = _field.get_node("Weather")
	_field.set_process(false)
	for i in 12:
		await get_tree().physics_frame
	if OS.get_cmdline_user_args().has("--roll") and not Engine.get_write_movie_path().is_empty():
		await _film()
	elif OS.get_cmdline_user_args().has("--stills") and not Engine.get_write_movie_path().is_empty():
		await _views()
	await _checks()
	_scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.75, true, false, true).timeout
	_check(not is_instance_valid(_weather), "weather exits with this village")
	print("WEATHER failures ", failures)
	get_tree().quit(1 if failures else 0)


func _aim(view: Array, offset := Vector3.ZERO) -> void:
	var p := _scene.player
	var eye: Vector3 = view[1] + offset
	p.global_position = Vector3(eye.x, 0.03, eye.z)
	p.camera.global_position = eye
	p.camera.look_at(view[2])
	p.camera.fov = view[3]


func _views() -> void:
	_field._process(7.0)
	for view: Array in VIEWS:
		_aim(view)
		_field._process(0.09)
		await _frames(4)
		_still(view[0])


func _film() -> void:
	print("TAKE START ", Engine.get_frames_drawn())
	var shots := [1, 2, 5, 6, 8, 11, 12]
	var slide := [Vector3(-0.066, -0.02, -0.086), Vector3(-0.51, 0.045, 0.24),
			Vector3(0.01, -0.025, 0.096), Vector3(-0.053, 0.018, 0.059),
			Vector3(-0.16, 0.031, 0.11), Vector3(-0.105, 0.096, -0.53), Vector3(0.72, 0.11, -0.14)]
	for i in 630:
		var j := floori(i / 90.0)
		var offset := sin(PI * (float(i % 90) / 89.0 - 0.5))
		_aim(VIEWS[shots[j]], slide[j] * offset)
		_field._process(1.0 / 30.0)
		await RenderingServer.frame_post_draw
	print("TAKE END ", Engine.get_frames_drawn())


func _checks() -> void:
	_check(_weather.eaves.get_child_count() == 3, "three roof groups")
	var roof_count := 0
	for group: MultiMeshInstance3D in _weather.eaves.get_children():
		var batch := group.multimesh
		roof_count += batch.instance_count
		# The dummy rendering backend does not keep GPU transform buffers.
		# Test both landing lines here, plus the drops on real renderers.
		var east := group.get_node("East") as MeshInstance3D
		var west := group.get_node("West") as MeshInstance3D
		var edge := east.position.x - 0.083
		var good := edge > 2.92 and is_equal_approx(west.position.x, -east.position.x)
		if DisplayServer.get_name() != "headless":
			for i in batch.instance_count:
				var at := batch.get_instance_transform(i).origin
				var side := -1.0 if i < batch.instance_count / 2 else 1.0
				good = good and is_equal_approx(at.x, side * edge) and absf(at.y + 0.084) < 0.001
		_check(good and group.get_child_count() == 2, "runoff clears both walls of " + group.name)
	_check(roof_count == 152, "152 independent runoffs")
	_check(_weather.find_children("*", "Light3D", true, false).is_empty()
			and _weather.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"no change to collision or stealth lights")
	_check(Weather.sheltered(Vector3(0, 1.4, 6)) and Weather.sheltered(Vector3(0, -1.0, 6))
			and Weather.sheltered(Vector3(-9, 1.3, 8)) and Weather.sheltered(Vector3(12, 1.5, -4)),
			"the izbas, cellar and barn are sheltered")
	_check(not Weather.sheltered(Vector3(-10, 0.1, -5)) and not Weather.sheltered(Vector3(6, 0.3, 3))
			and not Weather.sheltered(Vector3(3.75, 1.4, 6)), "the ruin, wheel tracks and yard are open")
	var bed := _weather.bed
	for layer: AudioStreamPlayer in [bed.yard, bed.roof]:
		_check(layer.stream is AudioStreamOggVorbis and layer.stream.loop
				and layer.playing and layer.bus == Sfx.WORLD_BUS, "loop on World " + layer.name)
	_aim(VIEWS[1])
	_weather.advance(24.0)
	_check(bed.cover == 1.0 and bed.roof.volume_db > bed.yard.volume_db, "in the house the roof takes over")
	_aim(VIEWS[2])
	_weather.advance(24.3)
	_check(bed.cover > 0.25 and bed.cover < 0.75, "smooth threshold mix")
	_weather.advance(25.0)
	_check(bed.cover == 0.0 and bed.roof.volume_db < -70.0, "outside only the open layer remains")
	var wet_wind := _weather.wind
	_weather.advance(28.0)
	_check(wet_wind.distance_to(_weather.wind) > 0.1 and _weather.wind == _weather._rain.get_shader_parameter("wind"),
			"a changing gust reaches the rain")
	_weather.advance(57.0)
	_check(is_zero_approx(_weather.intensity) and _weather.wetness >= 0.53, "water remains after the shower")
	_check(bed.yard.volume_db < -70 and bed.roof.volume_db < -70, "the lull is quiet")
	var mist: Vector4 = _weather._film.get_instance_shader_parameter("hollow_air")
	_weather.advance(99.0)
	var storm: Vector4 = _weather._film.get_instance_shader_parameter("hollow_air")
	_check(storm.z > 0.0 and mist.z > storm.z and mist.x < storm.x, "mist drifts and gathers between showers")
	_check(_weather.intensity > 0.9 and _weather.wetness > 0.8, "shower returns")
	var nodes := _weather.get_child_count()
	for quality in 3:
		GameState.settings["graphics_quality"] = quality
		_field._apply_settings()
		_check(_weather._drops.multimesh.visible_instance_count == Weather.COUNTS[quality],
				"drop count for quality " + str(quality))
	GameState.settings["reduce_motion"] = true
	_field._apply_settings()
	var state: Vector3 = _weather._road.get_shader_parameter("shower")
	var runoff: Vector4 = _weather.eaves._material.get_shader_parameter("rain")
	_check(not _weather._drops.visible and is_zero_approx(state.y) and is_zero_approx(runoff.y)
			and state.z > 0.8 and not _field.is_processing(), "static wet ground without drops, rings or drift")
	_aim(VIEWS[1])
	_weather._process(0.9)
	_check(bed.cover == 1.0, "under reduced motion the listener can still come indoors")
	GameState.settings["scenery"] = false
	_field._apply_settings()
	var clear: Vector4 = _weather._film.get_instance_shader_parameter("hollow_air")
	_check(not _weather.is_visible_in_tree() and is_zero_approx(clear.z)
			and not bed.yard.playing and not bed.roof.playing, "scenery off removes both beds and the low mist")
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GameState.settings["graphics_quality"] = 1
	_field._apply_settings()
	_check(_weather.get_child_count() == nodes and _weather._drops.visible
			and bed.yard.playing and bed.roof.playing, "restore without duplicate emitters")
	var clock := _weather._time
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_weather._time == clock, "the weather clock stops on pause")
	get_tree().paused = false
