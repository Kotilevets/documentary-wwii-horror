extends "res://tools/check_weather.gd"
## Deterministic contacts at marked world coordinates. For the visual
## comparison keep the active game camera detached from the body.
const MUD := Vector2(6.08, 0.96)
const POOL := Vector2(6.73, -0.20)
const GUTTER := Vector2(3.54, 6.35)
const SHOTS := [
	["approach", Vector3(6.11, 1.38, -0.02), Vector3(1.58, 1.50, 5.70), 54.0],
	["path", Vector3(5.45, 1.08, 2.34), Vector3(6.01, 0.025, 0.77), 45.0],
	["tread", Vector3(6.25, 0.39, 1.23), Vector3(6.08, 0.023, 0.96), 43.0],
	["splash", Vector3(6.31, 0.31, -0.79), Vector3(6.73, 0.085, -0.20), 39.0],
	["wheel", Vector3(4.05, 0.32, 5.92), Vector3(3.54, 0.08, 6.35), 43.0],
	["cuff", Vector3(4.52, 1.53, 4.88), Vector3(3.35, 1.11, 6.36), 52.0],
	["wash", Vector3(6.08, 0.49, 1.21), Vector3(6.08, 0.024, 0.96), 39.0],
]
var steps: Node3D
var boy: Player
var arm: Node3D
var noises := 0


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = true
	_scene = _level(0, SHOTS[0][1], SHOTS[0][2], SHOTS[0][3])
	_scene.get_node("SignalFlare").autofire = false
	_scene.get_node("BurnedHouse/Memory").set_physics_process(false)
	_field = _scene.get_node("FieldScenery")
	_weather = _field.get_node("Weather")
	_field.set_process(false)
	steps = _weather.steps
	boy = _scene.player
	arm = boy.camera.get_node("ReachGesture")
	for i in 12:
		await get_tree().physics_frame
	_field._process(9.0)
	if not Engine.get_write_movie_path().is_empty():
		if OS.get_cmdline_user_args().has("--roll"):
			await _film()
		elif OS.get_cmdline_user_args().has("--stills"):
			await _views()
	await _checks()
	_scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.75, true, false, true).timeout
	_check(not is_instance_valid(steps), "all imprints and waves exit with the village")
	print("STEPS failures ", failures)
	get_tree().quit(1 if failures else 0)


func _touch(at: Vector2, volume := 0.5) -> void:
	boy.global_rotation = Vector3.ZERO
	boy.global_position = Vector3(at.x - steps._foot * 0.081, 0.02, at.y + 0.065)
	boy.last_step_loudness = volume
	boy.earth_step.emit()


func _trail(i: int) -> void:
	_touch(MUD + Vector2(0.0 if i % 2 == 0 else -0.162, (2 - i) * 0.53))


func _sleeve(t: float) -> void:
	if not arm.visible:
		arm._begin(1, 0.54)
		arm.set_process(false)
	arm._pose(t)


func _views() -> void:
	for i in SHOTS.size():
		_aim(SHOTS[i])
		if i == 1:
			for j in 6:
				_trail(j)
		elif i == 3 or i == 4:
			_touch(POOL if i == 3 else GUTTER, 1.0)
			_field._process(0.14)
		elif i == 5:
			boy.sleeve_wetness = 0.0
			_sleeve(0.47)
			await _frames(3)
			_still("dry")
			boy.sleeve_wetness = 1.0
			_sleeve(0.47)
		elif i == 6:
			arm._stop()
		await _frames(4)
		_still(SHOTS[i][0])
		_field._process(1.1)
	steps.advance(13.0, 1.0, 0.97, _weather.wind)
	await _frames(3)
	_still("worn")


## Isolate the water layer in both close-ups. The clock of the field
## runs at 1/4 speed in the rut. Only soaking and erosion are accelerated.
func _film() -> void:
	var slide := [Vector3(-0.49, 0.045, 0.24), Vector3(0.06, -0.07, -0.15),
			Vector3(-0.078, 0.04, 0.019), Vector3(-0.042, 0.014, 0.03),
			Vector3(0.058, -0.022, 0.022), Vector3(0.05, 0.035, -0.048), Vector3.ZERO]
	print("TAKE START ", Engine.get_frames_drawn())
	for i in 630:
		var j := floori(i / 90.0)
		var frame := i % 90
		var amount := sin(PI * (float(frame) / 89.0 - 0.5))
		_aim(SHOTS[j], slide[j] * amount)
		if j == 1 and frame % 17 == 2:
			_trail(floori(frame / 17.0))
			Sfx.play_at("step_player", boy.global_position, boy.last_step_loudness, steps)
		elif j == 3 and frame == 10:
			_touch(POOL, 1.0)
		elif j == 4 and frame == 14:
			_touch(GUTTER, 0.5)
		elif j == 5:
			if frame == 0:
				boy.sleeve_wetness = 0.0
			steps.advance(3.0 / 30.0, 1.0, _weather.wetness, _weather.wind)
			_sleeve(0.415 + 0.085 * amount)
		elif j == 6:
			if frame == 0:
				arm._stop()
				_touch(MUD)
			steps.advance(6.0 / 30.0, 1.0, _weather.wetness, _weather.wind)
		_field._process(1.0 / 120.0 if j == 3 else 1.0 / 30.0)
		await RenderingServer.frame_post_draw
	print("TAKE END ", Engine.get_frames_drawn())


func _checks() -> void:
	arm._stop()
	_weather.configure(false, false, 1)
	_weather.configure(true, true, 1)
	_weather.advance(12.0)
	var soil = steps.soil
	for at: Vector2 in [MUD, POOL, GUTTER, Vector2(6.73, 4.12)]:
		print("CONTACT ", at, " ", soil.sample(at, 0.96))
	_check(soil.sample(MUD, 0.96).y < 0.5 and soil.sample(MUD, 0.96).x > 0.015, "mud on the crown")
	_check(soil.sample(POOL, 0.96).y > 0.5, "water in a rut")
	_check(soil.sample(GUTTER, 0.96).y > 0.5, "water under the eaves")
	_check(soil.sample(Vector2(-4, 1), 0.95) == Vector2.ZERO, "bare yard outside the road")
	Stealth.noise_emitted.connect(_noise)
	boy.global_rotation = Vector3.ZERO
	boy.global_position = Vector3(6, 0.034, 1.025)
	for i in 4:
		await get_tree().physics_frame
		boy.velocity = Vector3(0, -2, -0.5)
		boy.move_and_slide()
	boy._step_timer = 0.0
	boy._footsteps(0.01, false)
	_check(boy.is_on_floor() and steps.batch.visible_instance_count == 1, "one print on actual floor contact")
	_check(noises == 1 and boy.last_step_loudness == Player.STEP_WALK_NOISE, "one unchanged stealth event")
	boy._footsteps(0.01, false)
	_check(steps.batch.visible_instance_count == 1, "no contact before the next step")
	_touch(Vector2(5.92, 0.5))
	_check(steps.batch.visible_instance_count == 2, "two successive muddy prints")
	if DisplayServer.get_name() != "headless":
		var first: Color = steps.batch.get_instance_custom_data(0)
		var second: Color = steps.batch.get_instance_custom_data(1)
		_check(first.a > 0.99 and second.a < -0.99, "mirrored left and right soles")
	_touch(POOL, 1.0)
	_check(steps.batch.visible_instance_count == 2 and steps._sprays[0].visible, "splash replaces a submerged print")
	_check(steps._hits[0].w == 1.0 and noises == 1, "sprint strength without a second hearing signal")
	_touch(GUTTER, 0.15)
	_check(steps._hits[1].w > 0.0 and steps._hits[1].w < 0.4, "smaller kick while crouched")
	steps.advance(0.56, 1.0, 0.96, Vector2.ZERO)
	_check(not steps._sprays[0].visible and steps._hits[0].w > 0.0, "rings outlast the airborne water")
	steps.advance(0.41, 1.0, 0.96, Vector2.ZERO)
	_check(steps._hits[0] == Vector4.ZERO and steps._hits[1] == Vector4.ZERO, "both waves settle")
	_touch(Vector2(0, 6))
	_check(steps.batch.visible_instance_count == 2, "no trail in the house")
	_aim(SHOTS[0])
	steps.advance(12.1, 1.0, 0.96, Vector2.ONE)
	_check(boy.sleeve_wetness == 1.0 and steps._face == 1.0, "soaked cuffs and drops outdoors")
	_sleeve(0.47)
	var cloth: MeshInstance3D = arm._right.sleeve
	_check(cloth.material_override is ShaderMaterial and cloth.material_override.get_shader_parameter("wetness") == 1.0,
			"the active first-person sleeve follows the player")
	var stamp: Vector2 = steps.elapsed
	steps.advance(4.0, 0.0, 0.64, Vector2.ZERO)
	_check(steps.elapsed.y == stamp.y and steps.elapsed.x > stamp.x, "no rainfall erosion during a lull")
	_aim(VIEWS[0])
	steps.advance(2.0, 1.0, 0.96, Vector2.ONE)
	_check(boy.sleeve_wetness > 0.8 and steps._face == 0.0, "the eyes clear before the coat dries indoors")
	steps.advance(49.0, 1.0, 0.96, Vector2.ONE)
	_sleeve(0.47)
	_check(boy.sleeve_wetness == 0.0 and cloth.material_override == arm._right._dry, "original dry material restored")
	arm._stop()
	steps._cursor = steps.CAPACITY - 1
	steps.batch.visible_instance_count = steps.CAPACITY - 1
	_touch(MUD)
	_touch(MUD)
	_check(steps.batch.visible_instance_count == steps.CAPACITY and steps._cursor == 1, "bounded trail wraps")
	_weather.configure(true, false, 0)
	_touch(POOL)
	await get_tree().process_frame
	_check(not steps._sprays.any(func(s): return s.visible) and steps._face == 0.0,
			"no moving droplets in reduced motion")
	_check(steps.batch.visible_instance_count == steps.CAPACITY, "static marks remain")
	var before: Vector2 = steps.elapsed
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = false
	_check(before == steps.elapsed, "pause stops both wear clocks")
	_weather.configure(false, false, 1)
	_touch(MUD)
	_check(boy.sleeve_wetness == 0.0 and steps.batch.visible_instance_count == 0, "scenery off clears weather")
	_check(steps.find_children("*", "CollisionObject3D", true, false).is_empty(), "no new collisions")


func _noise(_point: Vector3, _loudness: float, source: Node) -> void:
	if source == boy:
		noises += 1
