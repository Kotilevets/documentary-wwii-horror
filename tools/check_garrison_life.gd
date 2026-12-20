extends "res://tools/check_kettle_view.gd"
## Real meshes, clocks and mixer. Only cameras, light and the onset of
## the visit and truck are staged. Also exercise the live trigger below.
const Life := preload("res://src/rendering/garrison_life.gd")
const DT := 1.0 / 30.0
const Prints := {
	2:"roofs", 47:"smoke", 83:"eaves", 98:"empty", 118:"entry", 134:"cap", 163:"mug", 196:"gone",
	213:"closed", 239:"swing", 252:"open", 264:"pass", 280:"light", 302:"latch", 319:"shut",
	331:"yard", 366:"kitchen", 409:"pot", 424:"boil", 450:"steam", 486:"ladle",
	505:"lane", 529:"bonnet", 550:"canvas", 568:"axle", 590:"haul", 610:"roll",
	635:"gap", 652:"cross", 671:"wake", 696:"back", 718:"behind",
}
var scene: LevelBase
var boy: Player
var life: Life
var fill: OmniLight3D
var cues: Array[String] = []
var noise := 0
var max_angle := 0.0
var max_lid := 0.0
var low_lid := 0.0
var far_side := true
var error := 0.0


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	if OS.get_cmdline_user_args().has("--walk"):
		await _walk()
		return
	scene = _level(2, Vector3(0, 1.42, -50), Vector3(-6, 1.4, -52), 49.0)
	boy = scene.player
	boy.breath.set_physics_process(false)
	life = scene.get_node("GarrisonLife")
	life.set_process(false)
	Perception.set_act(0, 0)
	fill = OmniLight3D.new()
	fill.set_meta(&"visual_bounce", true)
	fill.omni_range = 6.8
	fill.light_size = 0.59
	fill.shadow_enabled = true
	scene.add_child(fill)
	for i in 12:
		await get_tree().physics_frame
	_check(life.rooms.size() == 2 and life.plumes.size() == 5, "two occupied houses, five outlets")
	_check(life.find_children("*", "CollisionObject3D", true, false).is_empty()
			and life.find_children("*", "Light3D", true, false).is_empty(), "no cover, sight blockers or light probes")
	_check(not life.lorry.visible and not life.passing and not life.bubbling, "no engine or kitchen in dugout")
	_check(life.lorry.wheels.size() == 4 and life.lorry.wheels[0].mesh == life.lorry.wheels[3].mesh,
			"wheels share one mesh")
	_check(life.kitchen.has_node("Table") or life.kitchen.has_node("Trestle"), "serving table in both prop modes")
	_check(not life.lorry.is_in_group(&"scout_trucks") and get_tree().get_nodes_in_group(&"scout_trucks").size()==4,
			"only the original parked pairs are targets")
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	Stealth.noise_emitted.connect(_noise)
	Sfx.played.connect(_heard)
	var before: Image
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		_shot(i)
		_observe(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif record and Prints.has(i):
			await _frames(3)
			_still(Prints[i])
			if i in [98, 213, 409, 635]:
				before = get_viewport().get_texture().get_image()
			if i in [163, 264, 450, 652]:
				_region(before, Prints[i])
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	_check(max_angle > 0.94 and is_zero_approx(life.rooms[0].aperture), "a complete hinge cycle")
	_check(max_lid - low_lid > 0.032, "lid breathes on its hinge")
	_check(error < 0.0001 and far_side, "correct rolling distance, always outside the playable area")
	_check(cues.has("quarters_latch") and cues.has("door_creak"), "wood and latch at the house")
	_check(cues.count("stew_pot") == 1 and cues.count("lorry_roll") == 1, "one loop each, attached to its source")
	_modes()
	_check(noise == 0, "events do not alert enemies")
	Sfx.played.disconnect(_heard)
	Stealth.noise_emitted.disconnect(_noise)
	life.silence()
	await get_tree().create_timer(1.0, true, false, true).timeout
	scene.queue_free()
	await get_tree().create_timer(0.72 if record else 3.2, true, false, true).timeout
	_check(not is_instance_valid(life), "the exterior leaves with its scene")
	print("LIFE failures ", failures)
	get_tree().quit(1 if failures else 0)


func _noise(_point: Vector3, _level: float, _actor: Node) -> void:
	noise += 1


func _heard(id: String, audio: AudioStreamPlayer3D) -> void:
	if not life.is_ancestor_of(audio):
		return
	cues.append(id)
	print("HEARD ", id, " ", audio.global_position)
	_check(Sfx.is_world_bus(audio.bus), "world bus " + id)


func _observe(i: int) -> void:
	max_angle = maxf(max_angle, life.rooms[0].hinge.rotation.y)
	if i >= 324 and i < 500:
		var angle := life.kitchen._cap.rotation.x
		low_lid = minf(low_lid, angle)
		max_lid = maxf(max_lid, angle)
	if life.lorry.visible:
		far_side = far_side and life.lorry.position.x + 1.15 < -16.5
		error = maxf(error, absf(life.lorry.spin * life.lorry.RADIUS + life.travel))
	if i == 575:
		_check(life.motor and life.motor.get_parent() == life.lorry
				and life.motor.global_position.distance_to(life.lorry.global_position) < 2.4,
				"motor follows the bonnet")


func _shot(i: int) -> void:
	var ear := Vector3(-3.85, 0, -50.24)
	if i < 58:
		ear = Vector3(0, 0, -28)
	if i >= 336:
		ear = Vector3(9.51, 0, -79.12)
	if i >= 500:
		ear = Vector3(-12.72, 0, -76.15)
	if i == 354:
		life.passing = true
	if i >= 610:
		ear.z = -57.52
	boy.global_position = ear
	life.advance(DT, ear)
	fill.light_energy = 0.0
	if i < 93:
		var pan := smoothstep(0, 115, i)
		_camera(Vector3(-0.94-3.05*pan, 5.44+1.12*pan, -44.67-1.6*pan),
				Vector3(-10.14, 5.37+0.36*pan, -51.78+0.96*pan), 39-8*pan)
	elif i < 207:
		_camera(Vector3(-4.77,1.58,-50.12), Vector3(-6.48,1.51,-50.54), 31.5)
		_bounce(Vector3(-4.51, 2.14, -51.55), 0.55)
	elif i < 336:
		_camera(Vector3(-3.72,1.36,-50.89), Vector3(-6.14,1.12,-51.87), 49.0)
		_bounce(Vector3(-4.93,2.1,-53.09), 0.81)
	elif i < 400:
		var pan := smoothstep(336,412,i)
		_camera(Vector3(8.09+0.48*pan, 2.97, -76.92-0.24*pan), Vector3(12.05,1.39,-78.82), 47.0)
		_bounce(Vector3(10.3,2.65,-78.11), 0.69)
	elif i < 500:
		_camera(life.kitchen.to_global(Vector3(-1.11,1.888,0.916)),
				life.kitchen.to_global(Vector3(-0.14,1.304,0.07)), 40.0)
		_bounce(Vector3(10.38,2.35,-80.27), 0.48)
	else:
		var z := life.lorry.global_position.z
		if i < 560:
			_camera(Vector3(-16.64,1.17,-72.46), Vector3(-18.85,1.34,z+0.94), 21+18*smoothstep(500,560,i))
		elif i < 620:
			_camera(Vector3(-16.09,1.15,z+4.16-0.018*(i-560)), Vector3(-18.85,1.27,z+0.49), 48.0)
		elif i < 678:
			_camera(Vector3(-4.96,1.54,-57.48), Vector3(-18.85,1.34,-56.99), 24.0)
		else:
			_camera(Vector3(-16.47,1.53,-57.84), Vector3(-18.85,1.2,z-1.7), 36-16*smoothstep(678,720,i))
		_bounce(Vector3(-16.76,3.8,z+2.89), 1.88)


func _camera(eye: Vector3, target: Vector3, lens: float) -> void:
	boy.camera.global_position = eye
	boy.camera.look_at(target)
	boy.camera.fov = lens


func _bounce(at: Vector3, power: float) -> void:
	fill.global_position = at
	fill.light_energy = power


func _modes() -> void:
	var at := Vector3(9.5, 0, -79.1)
	life.advance(3.0, at)
	_check(life.passed and not life.passing and not life.lorry.visible and life.motor == null,
			"leaves at the southern end")
	var children := life.get_child_count()
	GameState.settings["scenery"] = false
	life.refresh()
	_check(not life.visible and not life.bubbling and not life.motor, "scenery off releases loops")
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = true
	life.refresh()
	life.set_process(false)
	var now := life.seconds
	life.advance(1.0, at)
	_check(life.seconds == now and not life.plumes[4].visible and life.bubbling != null
			and life.rooms[0].aperture == 0.0, "reduced motion keeps simmer and still objects")
	Perception.push_suppression()
	life.advance(1.0, at)
	_check(life.bubbling == null, "document mutes loops")
	Perception.pop_suppression()
	GameState.settings["reduce_motion"] = false
	life.refresh()
	life.set_process(false)
	_check(life.get_child_count() == children and life.passed and life.moving, "no repeat or duplicates")


func _region(before: Image, label: String) -> void:
	var after := get_viewport().get_texture().get_image()
	var count := 0
	var total := 0
	for y in range(int(after.get_height()*0.22), int(after.get_height()*0.8), 3):
		for x in range(int(after.get_width()*0.24), int(after.get_width()*0.76), 3):
			if absf(before.get_pixel(x,y).get_luminance() - after.get_pixel(x,y).get_luminance()) > 0.055:
				count += 1
			total += 1
	print("REGION ", label, " ", float(count)/total)
	_check(count > 0.006 * total, "visible movement " + label)


# Unlike the recording this drives the normal level, physics and cameras.
# Stop in a gap between the houses until the truck actually crosses it.
func _walk() -> void:
	var act = load(str(GameState.ACTS[2].scene)).instantiate()
	act.play_intro = false
	add_child(act)
	boy = act.player
	life = act.get_node("GarrisonLife")
	var hz := Engine.physics_ticks_per_second
	for tick in 12:
		await get_tree().physics_frame
	act._apply_options(PackedStringArray(["--spawn=Garrison", "--garrison", "--look=0,1.5,-63"]))
	for tick in hz:
		await get_tree().physics_frame
	_check(not life.passing and not life.passed and life.rooms[1].elapsed == 0.0, "quiet by the barrier")
	Input.action_press("move_forward")
	for tick in 5 * hz:
		await get_tree().physics_frame
		if boy.global_position.z < -56.93:
			break
	Input.action_release("move_forward")
	boy.look_towards(Vector3(-18.85, 1.4, -57))
	_check(absf(boy.global_position.z + 57.0) < 0.2 and life.passing, "drive starts on the walk")
	var seen := false
	var engine := false
	var arrested := OS.get_cmdline_user_args().has("--detain")
	for tick in 14 * hz:
		await get_tree().physics_frame
		max_angle = maxf(max_angle, life.rooms[0].aperture)
		if is_instance_valid(life.motor):
			engine = true
		if life.lorry.visible and absf(life.lorry.global_position.z + 57) < 0.5:
			var ray := PhysicsRayQueryParameters3D.create(boy.camera.global_position,
					life.lorry.global_position + Vector3.UP*1.57, 1, [boy.get_rid()])
			seen = seen or boy.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		if engine and arrested:
			act._detain(0.25)
			for i in 8:
				await get_tree().physics_frame
			break
		if life.passed:
			break
	_check(engine and life.passed and not life.passing and not life.lorry.visible and life.motor == null,
			"drive ends and releases its audio")
	if arrested:
		_check(act.guide_stage() == "INTERROGATION", "detention cancels the drive")
	else:
		_check(seen, "clear sight of the moving vehicle from the street")
		_check(max_angle > 0.94 and is_zero_approx(life.rooms[1].elapsed), "only the nearby door opens")
		act._apply_options(PackedStringArray(["--pos=8.5,0.04,-79.2", "--look=12,1.3,-79.48"]))
		for tick in hz:
			await get_tree().physics_frame
		_check(is_instance_valid(life.bubbling) and not life.passing, "kitchen audible from outside the wire")
		_check(act.guide_stage() == "GARRISON" and act.scouted.is_empty() and not Stealth.staring,
				"no scouting from looking at the exterior")
	act.queue_free()
	await get_tree().create_timer(3.2, true, false, true).timeout
	print("WALK failures ", failures)
	get_tree().quit(1 if failures else 0)
