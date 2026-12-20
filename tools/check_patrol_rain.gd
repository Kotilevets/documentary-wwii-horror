extends "res://tools/check_steps.gd"
## First village. Ordinary level meshes, contact signals and weather clocks.
## The two actors are staged for the movie. Tests also move the real gait.
const TRACKS := [
	["patrol", Vector3(7.81, 0.87, -2.57), Vector3(6.39, 0.93, 1.22), 43.0],
	["dog", Vector3(8.27, 0.65, -0.61), Vector3(7.00, 0.51, 0.78), 42.0],
	["coat", Vector3(6.90, 1.52, -0.12), Vector3(6.0, 1.42, 0.99), 40.0],
	["boots", Vector3(6.29, 0.4, 1.18), Vector3(6.08, 0.023, 0.96), 43.0],
	["paws", Vector3(6.17, 0.26, 1.15), Vector3(6.08, 0.023, 0.96), 34.0],
	["kick", Vector3(7.13, 0.25, -0.84), Vector3(6.73, 0.09, -0.20), 40.0],
	["trot", Vector3(7.21, 0.24, -0.72), Vector3(6.73, 0.16, -0.14), 39.0],
	["look", Vector3(7.67, 1.01, 0.31), Vector3(6.04, 0.75, 2.12), 53.0],
	["lamp", Vector3(6.57, 0.49, 0.31), Vector3(6.06, 0.12, 1.14), 43.0],
]
var man: Enemy
var dog: Dog
var trail: Node
var patrol: Node3D
var cloak: Node3D
var fill := OmniLight3D.new()


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = true
	_scene = _level(0, TRACKS[0][1], TRACKS[0][2], TRACKS[0][3])
	_scene.get_node("SignalFlare").autofire = false
	_scene.get_node("BurnedHouse/Memory").set_physics_process(false)
	_field = _scene.get_node("FieldScenery")
	_weather = _field.get_node("Weather")
	_field.set_process(false)
	steps = _weather.steps
	patrol = steps.patrol
	boy = _scene.player
	trail = _scene.get_node("VillageTrail")
	trail.set_physics_process(false)
	man = _scene.get_node("SoldierRoad")
	dog = _scene.get_node("Shepherd")
	cloak = man.get_node_or_null("Chthonic")
	for actor: Enemy in [man, dog]:
		actor.process_mode = Node.PROCESS_MODE_INHERIT
		actor.set_physics_process(false)
		actor.gait.set_physics_process(false)
		actor.stand_down()
		actor.grotesque = 0.0
		actor._update_visual_params()
		actor.torch_on = false
		actor.global_rotation = Vector3.ZERO
		actor.show()
	Perception.set_act(0, 0)
	if cloak:
		cloak._sync_visibility()
	for i in 12:
		await get_tree().physics_frame
	fill.set_meta(&"visual_bounce", true)
	fill.omni_range = 5.2
	fill.light_size = 0.75
	fill.light_energy = 0.86
	fill.position = Vector3(8.52, 2.40, -0.74)
	_scene.add_child(fill)
	_field._process(9.0)
	trail._physics_process(9.0)
	if not Engine.get_write_movie_path().is_empty():
		if OS.get_cmdline_user_args().has("--roll"):
			await _film()
		elif OS.get_cmdline_user_args().has("--stills"):
			await _views()
	await _checks()
	_scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.82, true, false, true).timeout
	_check(not is_instance_valid(patrol) and not is_instance_valid(trail), "no trail survives a scene change")
	print("PATROL RAIN failures ", failures)
	get_tree().quit(1 if failures else 0)


func _pair() -> void:
	man.global_position = Vector3(6, 0.0, 1)
	dog.global_position = Vector3(7, 0.0, 0.91)
	man.show()
	dog.show()


func _reset() -> void:
	_weather.configure(false, false, 1)
	_weather.configure(true, true, 1)
	_pair()
	man.torch_on = false
	man.global_rotation = Vector3.ZERO
	man.gait.swing = 0.0
	man.gait._pose(Gait.HUMAN)
	dog.gait.swing = 0.0
	dog.gait._pose(Gait.DOG)
	steps.advance(16.0, 1.0, 0.96, _weather.wind)


func _land(actor: Enemy, centre: Vector2, run := 0.0) -> void:
	var gait := actor.gait
	var spec := Gait.DOG if actor == dog else Gait.HUMAN
	gait.speed = lerpf(gait.walk_speed, gait.run_speed, run)
	gait.swing = lerpf(spec.swing[0], spec.swing[1], run)
	gait._phase = 1.0
	var lead := 0.42 * sin(gait.swing) + 0.018 * cos(gait.swing) + 0.32 if actor == dog else \
			0.055 - preload("res://src/ai/patrol_stride.gd").foot(0, lerpf(0.7, 1.15, run), run).y
	actor.global_position = Vector3(centre.x - 0.1, 0, centre.y + lead)
	gait._footfall(actor.global_position, run)
	gait._pose(spec, run)


func _observe() -> void:
	man.global_position = Vector3(5.77, 0, 2.85)
	man.torch.light_energy = 0.75
	man.torch_on = true
	dog.hide()
	_touch(MUD)
	boy.global_position = Vector3(7.1, 0.0, 7.4)
	for k in 28:
		trail._physics_process(1.0 / 60.0)
		man._update_state(null, false, 1.0 / 60.0)
		man._attention.pose(man)
		man.gait._turn_head(1.0 / 60.0)
	print("LOOK ", man.studying, " light ", Stealth.light_at(Vector3(6.08, 0.06, 0.96)))


func _views() -> void:
	for i in TRACKS.size():
		if i != 8:
			_reset()
		_aim(TRACKS[i])
		fill.visible = i not in [3, 4, 8]
		if i == 1:
			man.hide()
		if i == 2:
			dog.hide()
		if i == 1 or i == 2:
			patrol.advance(54.0, 0.0, steps.elapsed)
			await _frames(3)
			_still(TRACKS[i][0] + "_dry")
			patrol.advance(16.0, 1.0, steps.elapsed)
		if i == 3 or i == 4:
			_land(man if i == 3 else dog, MUD)
			man.hide()
			dog.hide()
		elif i == 5 or i == 6:
			man.visible = i == 5
			dog.visible = i == 6
			_land(man if i == 5 else dog, POOL, 0.8)
			_field._process(0.115)
		elif i == 7:
			_observe()
		await _frames(4)
		_still(TRACKS[i][0])


## A travelling view, wet cloth, moving paw and boot contacts, then a
## guard notice and release. No fake prints or pre-rendered effects.
func _film() -> void:
	var shots := [0, 2, 1, 5, 3, 6, 4, 7, 8]
	var dt := 1.0 / 30.0
	var saw := false
	var resumed := false
	print("TAKE START ", Engine.get_frames_drawn())
	var start := 630 if OS.get_cmdline_user_args().has("--watch") else 0
	for i in range(start, 810):
		var j := floori(i / 90.0)
		var frame := i % 90
		var amount := sin(PI * (float(frame) / 89.0 - 0.5))
		var aim: Array = TRACKS[shots[j]]
		var speed := dt
		if frame == 0 and j != 8:
			_reset()
			for actor: Enemy in [man, dog]:
				actor.gait._phase = 0.0
				actor.gait._has_last = false
				actor.gait.speed = actor.walk_speed
			fill.visible = j not in [4, 6]
			fill.light_energy = 0.21 if j in [3, 5] else 0.79
			fill.position = Vector3(8.52, 2.40, -0.74)
		if j == 0 or j == 2:
			var shift := Vector3.BACK * (1.43 - frame * 1.25 * dt)
			if j == 2:
				man.hide()
				speed = dt * 0.58
				shift.z = 0.95 - frame * dog.walk_speed * speed
			else:
				man.global_position = Vector3(6, 0, 1) + shift
				man.gait._physics_process(dt)
			dog.global_position = Vector3(6.96, 0, 0.98 if j == 2 else 1.38) + shift
			dog.gait._physics_process(speed)
			fill.position = Vector3(8.52, 2.4, -0.74) + shift
			_aim([aim[0], aim[1] + shift, aim[2] + shift, aim[3]], Vector3(-0.2 * amount, 0, 0))
		elif j == 1:
			dog.hide()
			_aim(aim, Vector3(-0.15, 0.04, -0.048) * amount)
			if frame == 0:
				patrol.advance(54.0, 0.0, steps.elapsed)
			patrol.advance(4.0 * dt, 1.0, steps.elapsed)
			man.gait.look_towards(-0.16 * amount, -0.04)
			man.gait._physics_process(dt)
		elif j == 3 or j == 5:
			var paw := j == 5
			man.visible = not paw
			dog.visible = paw
			var actor: Enemy = dog if paw else man
			speed = dt / 6.0
			var stride := 0.45 if paw else 0.7
			var lead := 0.42 * sin(0.4) + 0.018 * cos(0.4) + 0.32 if paw else \
					0.055 - preload("res://src/ai/patrol_stride.gd").foot(0, 0.7, 0.0).y
			if frame == 0:
				actor.gait._phase = 1.0001 - 27.0 * speed * actor.walk_speed / stride
				actor.gait.swing = 0.4 if paw else 0.32
			var z := POOL.y + lead - (frame - 27) * speed * actor.walk_speed
			actor.global_position = Vector3(POOL.x - 0.1, 0.0, z)
			actor.gait._physics_process(speed)
			_aim(aim, Vector3(0.053, 0.012, 0.024) * amount)
		elif j == 4 or j == 6:
			_aim(aim, Vector3(-0.043, 0.024, -0.018) * amount)
			if frame == 0:
				_land(man if j == 4 else dog, MUD)
				man.hide()
				dog.hide()
		else:
			if j == 7 and frame == 0:
				man.global_position = Vector3(5.77, 0, 4.12)
				man._route_idx = 1
				man._wait = 0.0
				man.torch.light_energy = 0.75
				man.torch_on = true
				dog.hide()
				_touch(MUD)
			if i >= 684:
				aim = TRACKS[8]
				fill.hide()
			else:
				fill.position = Vector3(7.5, 2.45, 1.05)
			_aim(aim, Vector3(0.06, 0.03, -0.054) * amount)
			trail._physics_process(dt)
			if OS.get_cmdline_user_args().has("--watch") and i % 15 == 0:
				print("ROUND ", i, " at ", man.global_position, " yaw ", man.rotation.y, " suspicion ", man.suspicion,
						" idle ", man._on_round(), " light ", Stealth.light_at(Vector3(6.08, 0.058, 0.96)),
						" marks ", trail._seq, " saw ", man.studying)
			if not man.studying.is_finite():
				man._relax_torch(dt)
			man._update_state(null, false, dt)
			man._attention.pose(man)
			man.gait._physics_process(dt)
			if man.studying.is_finite() and not saw:
				print("MARK SEEN ", i, " at ", man.studying)
				saw = true
			elif saw and not resumed and not man.studying.is_finite():
				print("MARK LEFT ", i)
				resumed = true
		_field._process(speed)
		await RenderingServer.frame_post_draw
	print("TAKE END ", Engine.get_frames_drawn())
	_check(saw and resumed and man.state == Enemy.State.PATROL, "guard paused to inspect, then resumed his round")


func _checks() -> void:
	fill.hide()
	_reset()
	man.stand_down()
	trail._physics_process(30.0)
	boy.global_position = Vector3(6, 0, 7)
	Stealth.noise_emitted.connect(_noise)
	var trail_size: int = trail._seq
	var scent := Stealth.scent_trail.size()
	_check(patrol._actors.size() == 4, "three village patrolmen and one dog")
	_check(not dog.read_ground.is_valid(), "the shepherd uses scent only")
	var coat := man.get_node("Visual/Coat") as MeshInstance3D
	var fur := dog.get_node("Visual/Torso") as MeshInstance3D
	_check(fur.mesh is ArrayMesh, "fitted shepherd on the same gait")
	_check(coat.get_instance_shader_parameter("patrol_wetness") == 1.0 and
			fur.get_instance_shader_parameter("patrol_wetness") == 1.0, "wet wool and wet fur")
	var kit := man.gait.kit
	_check(kit and kit.bottle.get_instance_shader_parameter("patrol_wetness") == 1.0
			and kit.bags[0].get_instance_shader_parameter("patrol_wetness") == 1.0,
			"rain reaches the felt cover and the leather flap")
	if cloak:
		_check(cloak.body.get_instance_shader_parameter("patrol_wetness") == 1.0, "alternate silhouette wetted")
	man.global_position = Vector3(0, 0, 6)
	patrol.advance(8.0, 1.0, steps.elapsed)
	_check(coat.get_instance_shader_parameter("patrol_wetness") < 0.9 and
			fur.get_instance_shader_parameter("patrol_wetness") == 1.0, "only the sheltered coat dries")
	_check(kit.bottle.get_instance_shader_parameter("patrol_wetness") == coat.get_instance_shader_parameter("patrol_wetness"),
			"the canteen dries with the coat")
	man.gait.stepped.emit(man.global_position, false)
	man.gait.stepped.emit(Vector3(6.02, 0.0, 0.89), true)
	man.hide()
	man.gait.stepped.emit(Vector3(6.02, 0.0, 0.89), false)
	_check(patrol.batch.visible_instance_count == 0, "no tracks under roofs, on boards or from hidden actors")
	_pair()
	_land(man, MUD)
	_check(patrol.batch.visible_instance_count == 1 and steps.batch.visible_instance_count == 0,
			"a boot lands in its own pool of marks")
	_land(dog, MUD)
	_check(patrol.batch.visible_instance_count == 3, "a diagonal pair leaves two prints")
	if DisplayServer.get_name() != "headless":
		var a: Color = patrol.batch.get_instance_custom_data(1)
		var b: Color = patrol.batch.get_instance_custom_data(2)
		_check(is_equal_approx(a.a, 2.0) and is_equal_approx(b.a, -3.0), "opposite fore and hind paws")
		var pos: Vector3 = patrol.batch.get_instance_transform(1).origin
		_check(Vector2(pos.x, pos.z).distance_to(MUD) < 0.002, "forepaw centre matches the stamp")
	_land(man, POOL, 1.0)
	_land(dog, POOL, 0.4)
	_check(steps._hits[3].w == 1.0 and steps._hits[4].w > 0.0 and steps._hits[4].w < 0.5,
			"boot and paw displace different amounts of water")
	_check(steps._hits[0] == Vector4.ZERO, "patrol spray reserves the player's slots")
	_check(trail._seq == trail_size and noises == 0 and Stealth.scent_trail.size() == scent,
			"no human evidence, hearing event or dog scent from the squad")
	var n: int = patrol.batch.visible_instance_count
	man.global_position = Vector3(6.0, 0, 2.68)
	man.gait._phase = 0.0
	man.gait._has_last = false
	man.gait._physics_process(1.0 / 60.0)
	for i in 72:
		man.global_position.z -= 1.3 / 60.0
		man.gait._physics_process(1.0 / 60.0)
	_check(patrol.batch.visible_instance_count == n + 2, "two boot prints from actual distance-driven steps")
	var marks: int = patrol.batch.visible_instance_count
	man.global_position = Vector3(6, 0, 8)
	man.gait._physics_process(1.0 / 60.0)
	_check(patrol.batch.visible_instance_count == marks, "a teleport has no footprint")
	_weather.configure(true, false, 1)
	_land(man, POOL, 1.0)
	_check(not steps._sprays.any(func(s): return s.visible), "reduced motion suppresses all splashes")
	_weather.configure(false, false, 1)
	_check(patrol.batch.visible_instance_count == 0 and fur.mesh is BoxMesh and
			coat.get_instance_shader_parameter("patrol_wetness") == 0.0, "switching off scenery restores the originals")
	_touch(POOL)
	_check(trail._seq == trail_size, "no readable print underwater")
	var beat: int = _scene.invasion.beat
	_scene.invasion.beat = InvasionSequence.Beat.RETURN
	_touch(MUD)
	_check(trail._seq == trail_size, "no clue from the scripted opening")
	_scene.invasion.beat = beat
	await _attention_checks()
	_weather.configure(true, true, 1)
	_check(patrol._actors.size() == 4 and fur.mesh is ArrayMesh, "restored patrol without duplicate emitters")
	_land(man, MUD)
	_check(patrol.batch.visible_instance_count == 1, "one mark per step after a settings change")


func _attention_checks() -> void:
	man.global_position = Vector3(6, 0, 2.6)
	man.global_rotation = Vector3.ZERO
	man.torch_on = false
	man._attention.clear()
	var known := man.last_known
	var saved := Stealth.night_sight
	Stealth.night_sight = 1.0
	_touch(MUD)
	boy.global_position = Vector3(-8.0, 0.0, -6.0)
	man.rotation.y = PI
	_check(not man.read_ground.call().is_finite(), "no eyes in the back of his head")
	man.rotation.y = 0
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 2.3, 0.14)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(6, 1, 1.9)
	_scene.add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	trail._physics_process(0.21)
	_check(not man.read_ground.call().is_finite(), "a wall hides a fresh track")
	wall.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	trail._physics_process(0.21)
	man.hold_position = true
	_check(not man.read_ground.call().is_finite(), "no distraction on a post")
	man.hold_position = false
	var distance := man.view_distance
	man.view_distance = 0.0
	_check(not man.read_ground.call().is_finite(), "a blind patrol cannot read a mark")
	man.view_distance = distance
	man._attention.sight(Vector3(8, 1, 1))
	_check(not man.read_ground.call().is_finite(), "a sighting has priority")
	man._attention.clear()
	Stealth.night_sight = 0.01
	_check(not man.read_ground.call().is_finite(), "dark ground does not reveal the mark")
	Stealth.night_sight = 1.0
	trail._physics_process(0.22)
	var at := man.global_position
	for i in 12:
		man._update_state(null, false, 1.0 / 60.0)
		man._attention.pose(man)
		man.gait._turn_head(1.0 / 60.0)
	_check(man.studying.distance_to(Vector3(MUD.x, 0.058, MUD.y)) < 0.005 and
			man.gait.look_angles().y < -0.15, "he studies the last mark even with scenery disabled")
	_check(man.state == Enemy.State.PATROL and man.suspicion == 0.0 and man.last_known == known and
			man.global_position.distance_to(at) < 0.1, "a short stop, no chase or knowledge of the boy")
	trail._physics_process(1.6)
	_check(not man.read_ground.call().is_finite(), "the glance ends")
	trail._physics_process(11.0)
	_check(not man.read_ground.call().is_finite(), "no repeat on the same old trail")
	_touch(MUD)
	trail.clock += Vector2(6.0, 6.0)
	_check(not man.read_ground.call().is_finite(), "a downpour erases the clue within six seconds")
	_touch(MUD)
	trail._physics_process(0.22)
	_check(man.read_ground.call().is_finite(), "a later fresh print catches his eye again")
	man._attention.hear(at, false, false)
	_check(not man.read_ground.call().is_finite(), "a noise breaks the glance")
	Stealth.night_sight = saved
