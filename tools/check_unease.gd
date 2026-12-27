extends "res://tools/check_kettle_view.gd"
## Four shots in the first village, followed by checks outside the film.
## --roll --stills at 30 Hz writes a continuous 510-frame sequence.
const DT := 1.0 / 30.0
const GLASS := Vector3(-2.15, 1.37, 8.246)
var _roll := false
var _n := 0
var _home: LevelBase
var _p: Player
var _glass
var _clock: WallClock
var _coat: PhantomFigure
var _lamp: OmniLight3D


func _run() -> void:
	_roll = OS.get_cmdline_user_args().has("--roll") and not Engine.get_write_movie_path().is_empty()
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	_home = _level(0, Vector3(-0.55, 1.48, -2.05), Vector3(5, 1.40, -2), 36)
	_p = _home.player
	_glass = _home.get_node("LookingGlass")
	_clock = _home.get_node("IzbaClock")
	_coat = _home.get_node("Phantoms/CoatOnPost")
	for f in get_tree().get_nodes_in_group(PhantomFigure.GROUP):
		f.set_process(false)
	_p.unease.set_process(false)
	_glass.set_process(false)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color.WHITE
	_lamp.omni_range = 5.2
	_lamp.set_meta(&"visual_bounce", true)
	_lamp.position = Vector3(-5.13, 3.1, 0.39)
	_lamp.light_energy = 2.4
	_home.add_child(_lamp)
	Perception.set_act(0.55, 1.0)
	for i in 16:
		await get_tree().physics_frame
	await _post()
	await _room()
	await _hands()
	await _silver()
	_check(_n == 510, "four uninterrupted takes")
	_controls()
	if not _roll and DisplayServer.get_name()!="headless" and Engine.get_write_movie_path().is_empty():
		await _frames(3)
		_check(_glass._face.get_shader_parameter("world_gain90")==.0,
				"sleeping mirror releases the view of the room")
	PanicSystem.reset()
	_home.queue_free()
	for i in 4:
		await get_tree().physics_frame
	await _dream()
	# One-shot sounds in the memory belong to this runner, not to the house.
	for source in find_children("*", "AudioStreamPlayer3D", true, false):
		source.stop()
		source.queue_free()
	await get_tree().create_timer(0.9, true, false, true).timeout
	print("UNEASE failures ", failures)
	get_tree().quit(1 if failures else 0)


func _film(mark := "") -> void:
	if _roll:
		await RenderingServer.frame_post_draw
		_still("look%03d" % _n)
	elif not mark.is_empty() and not Engine.get_write_movie_path().is_empty():
		await _frames(4)
		_still(mark)
	_n += 1


func _aim(eye: Vector3, target: Vector3, fov: float) -> void:
	_p.camera.global_position = eye
	_p.camera.look_at(target)
	_p.camera.fov = fov
	_p.camera.make_current()


func _tick(panic: float) -> void:
	PanicSystem.floor_level = panic
	PanicSystem.level = panic
	Perception._process(DT)
	_p.unease._process(DT)
	_glass._process(DT)


func _post() -> void:
	var eye := Vector3(-0.55, 1.48, -2.05)
	for i in 40:
		_tick(0.79)
	_coat.chance = 1.0
	_check(_coat.try_show(_p) and _coat.shown, "the coat becomes a figure outside the view")
	var turn := 0.0
	for i in 120:
		var t := smoothstep(56.0, 100.0, i)
		_aim(eye, Vector3(-7, 1.48 - t * 0.39, lerpf(-2.78, -1.0, t)), 36)
		_tick(0.79)
		_coat._process(DT)
		turn = maxf(turn, _coat.turn_progress)
		await _film({0:"stoop", 18:"lifting", 54:"turned", 79:"seen", 115:"coat"}.get(i, ""))
	print("Turn ", turn)
	_check(turn > 0.99, "the shape straightens once in peripheral vision")
	_check(not _coat.shown and _coat.turn_progress == 0.0, "looking directly restores the coat")
	_check(is_equal_approx(PanicSystem.level, 0.79), "seeing a figure cannot feed fear")
	_lamp.hide()


func _room() -> void:
	_p.unease.clear()
	_aim(Vector3(-0.81, 1.46, 5.65), Vector3(-0.77, 1.49, 8.20), 46)
	for i in 105:
		_tick(0.08 if i < 13 else 0.88)
		if i == 9:
			_check(_p.unease.strength == 0.0, "the act floor alone leaves home intact")
		if i == 43:
			_check(_p.unease.strength > 0.35 and _p.unease.strength < 0.65, "a shock builds gradually")
		await _film({8:"home", 46:"closing", 98:"soot"}.get(i, ""))
	_check(_clock.unease >= 0.99 and is_equal_approx(_clock.rate, 1.0), "the dial bends, real seconds do not")


func _hands() -> void:
	_p.unease.clear()
	for i in 90:
		var t := smoothstep(0.0, 90.0, i)
		_aim(Vector3(-1.28 - 0.09 * t, 1.64 + 0.06 * t, 7.42 + 0.12 * t), Vector3(-1.40, 1.755, 8.21), 31)
		_tick(0.08 if i < 10 else 0.90)
		await _film({5:"dial", 42:"running", 84:"drip"}.get(i, ""))
	_check(absf(_clock._hour.rotation.z - (PI - 0.48)) < 0.01, "both hands sink to the foot of the dial")


func _silver() -> void:
	_p.unease.clear()
	var lag := 0.0
	var peak := 0.0
	for i in 195:
		var slide := smoothstep(8.0, 40.0, i) - smoothstep(60.0, 82.0, i)
		var walk := smoothstep(2.0, 107.0, i) - smoothstep(130.0, 195.0, i)
		var offset := 0.073 * slide - 0.009
		_aim(GLASS + Vector3(offset, -0.02, -1.08 + 0.34 * walk), GLASS, 45)
		_tick(0.02 if i < 25 or i >= 106 else 0.90)
		if i==5 and not _roll and DisplayServer.get_name()!="headless" and Engine.get_write_movie_path().is_empty():
			await _frames(12)
			_check(_glass._face.get_shader_parameter("world_gain90")>.0,
					"mirror uses an eye capture from the player's room")
			_check(_glass._face.get_shader_parameter("world_film90")!=_glass._view.get_texture(),
					"mirror does not feed its own texture back to the eye")
		lag = maxf(lag, absf(_glass._behind.x + offset))
		peak = maxf(peak, _glass.imprint)
		await _film({5:"still", 38:"silver", 64:"glass", 100:"print", 132:"waning", 193:"quiet"}.get(i, ""))
	print("Lag ", lag, " imprint ", peak)
	_check(lag > 0.012, "the reflected face falls behind a moving observer")
	_check(peak > 0.99 and _glass.imprint == 0.0, "a palm appears and clears as the boy calms")
	_check(_clock.unease == 0.0 and _p.unease.strength == 0.0, "home recovers fully")
	_check(_glass._view.world_3d != _p.get_world_3d(), "the mirror cannot see enemies or trigger them")


func _controls() -> void:
	for i in 65:
		_tick(0.90)
	Perception.push_suppression()
	_check(_p.unease.strength == 0.0 and _clock.unease == 0.0 and _glass.imprint == 0.0,
			"reading clears all traces synchronously")
	Perception.pop_suppression()
	for i in 65:
		_tick(0.90)
	Perception.enter_safe_zone()
	_tick(0.90)
	_check(_clock.unease == 0.0 and _glass.imprint == 0.0, "safe zones override fear")
	Perception.exit_safe_zone()
	for i in 70:
		_tick(0.90)
	Perception.set_illusion_factor(0.0)
	_tick(0.90)
	_check(_p.unease.strength == 0.0 and _glass.imprint == 0.0, "the reveal restores reality")
	Perception.set_act(0.55, 1.0)
	GameState.settings["reduce_motion"] = true
	for i in 80:
		_tick(0.90)
	_check(_clock.unease == 0.0 and _glass.imprint == 0.0, "no additional motion in reduced mode")
	GameState.settings["reduce_motion"] = false
	_aim(Vector3(0, 1.4, 6), Vector3(0, 1.4, 3), 60)
	_tick(0.90)
	_check(_glass._view.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"no mirror rendering behind the camera")
	GameState.settings["scenery"] = false
	_glass._refresh()
	_check(not _glass.visible, "the scenery setting hides the frame and glass")


func _dream() -> void:
	GameState.settings["scenery"] = true
	var scene := preload("res://src/scenes/interlude_night/night_dream.tscn")
	var night = scene.instantiate()
	night.play_intro = false
	add_child(night)
	night.set_physics_process(false)
	var boy: Player = night.player
	boy.set_physics_process(false)
	var mirror = night.get_node("Layout/Room/LookingGlass")
	boy.camera.top_level = true
	boy.camera.global_position = Vector3(-2.16, 1.35, 1.32)
	boy.camera.look_at(mirror.global_position)
	boy.camera.make_current()
	for i in 5:
		await get_tree().physics_frame
	# The glass is mounted in _process. A shader warm-up can advance
	# several physics ticks before the next idle pass.
	await get_tree().process_frame
	await get_tree().process_frame
	_check(mirror._view != null and mirror.imprint == 0.0, "the first return home is calm")
	night.apply_stage(1)
	Perception.cut_sepia()
	PanicSystem.floor_level = 0.88
	PanicSystem.level = 0.88
	for i in 65:
		boy.unease._process(DT)
		mirror._process(DT)
	_check(mirror.imprint > 0.90 and night.layout.clock.unease > 0.90, "the familiar objects change in the dream")
	if not _roll and not Engine.get_write_movie_path().is_empty():
		await _frames(4)
		_still("night")
	var view = mirror._view
	night._wake()
	for i in 6:
		await get_tree().physics_frame
	_check(not is_instance_valid(view) and not is_instance_valid(mirror), "waking releases the separate room")
	night.queue_free()
	for i in 5:
		await get_tree().physics_frame
	PanicSystem.reset()
