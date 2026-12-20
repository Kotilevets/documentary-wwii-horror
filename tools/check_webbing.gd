extends "res://tools/check_field_gear.gd"
## Follow the standard field actor through a walk, turn, run and stop.
## The two audio cues come from the normal step signal, never the camera.
const Samples := {
	2:"start", 16:"rear", 48:"road", 80:"side",
	91:"snap", 113:"cap", 141:"loop", 169:"felt",
	182:"bags", 207:"flap", 239:"leather", 256:"buckle",
	273:"harness", 309:"pull", 331:"shoulder",
	350:"turn", 374:"corner", 407:"hem", 431:"pleats",
	451:"push", 472:"run", 493:"lift", 516:"stride",
	531:"other", 554:"bone", 581:"shadow", 606:"back",
	623:"slow", 652:"stop", 676:"settle", 712:"rest"
}
var kit: Gait.PatrolKit
var _frame := 0
var _floor := 0
var _rustles := 0
var _clinks := 0
var _dry := 0
var _delay := Vector2i(99, 0)
var _heel := -100
var _audio_ok := true
var _crest := Vector4.ZERO
var _settle := 0.0
var _mount := 0.0
var _different := 0.0
var _other := false
var _quiet_check := false


func _run() -> void:
	await _prepare()
	kit = man.gait.kit
	var peer: Gait.PatrolKit = scene.get_node("YardGuard").gait.kit
	_check(kit.bags.size() == 2 and not kit.belt.visible, "two pouches and one ordinary belt")
	_check(kit.bottle.mesh == peer.bottle.mesh and kit.bags[0].mesh == peer.bags[1].mesh,
			"shared meshes, with independent transforms")
	_check(kit.bottle.mesh.get_surface_count() == 1 and kit.bags[0].mesh.get_surface_count() == 1,
			"single-surface gear")
	_check(kit.bottle.mesh.get_aabb().size.y > 0.22 and kit.bottle.mesh.get_aabb().size.y < 0.26,
			"the canteen fits the belt")
	_check(scene.get_node("GunCrew").gait.kit == null and scene.get_node("OfficeScene/Investigator").gait.kit == null,
			"no gear at the machine gun or interview")
	_check(kit.find_children("*", "CollisionObject3D", true, false).is_empty() and not man._visuals.has(kit.bottle),
			"the bottle stays out of the visibility probe and physics")
	for id in ["kit_rustle", "kit_clasp"]:
		var clips: Array = Sfx._bank[id].files
		_check(clips.size() == 2 and Sfx.bus_of(id) == Sfx.WORLD_BUS and not Sfx.is_loop(id),
				id + " has two world takes")
		for path: String in clips:
			var take := load(path) as AudioStreamOggVorbis
			_check(take and not take.loop and take.get_length() > 0.27 and take.get_length() < 0.46, path)
	Stealth.noise_emitted.connect(_heard)
	Sfx.played.connect(_listen)
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	var before: Image
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		_frame = i
		_track(i)
		_observe(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif record and Samples.has(i):
			await _frames(3)
			_still(Samples[i])
			if i in [91, 182, 273, 407, 531]:
				before = get_viewport().get_texture().get_image()
			if i in [141, 239, 331, 431, 581]:
				_compare(before, Samples[i])
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	_check_motion()
	Sfx.played.disconnect(_listen)
	Stealth.noise_emitted.disconnect(_heard)
	await get_tree().create_timer(2.85, true, false, true).timeout
	scene.queue_free()
	await get_tree().create_timer(0.52, true, false, true).timeout
	_check(not is_instance_valid(kit), "suspension leaves with the actor")
	print("WEBBING failures ", failures)
	get_tree().quit(1 if failures else 0)


func _listen(id: String, player: AudioStreamPlayer3D) -> void:
	if id in ["step_boot", "step_boot_board"]:
		_floor += 1
		_heel = _frame
		return
	if id not in ["kit_rustle", "kit_clasp"]:
		return
	var delay := _frame - _heel
	_audio_ok = _audio_ok and player.bus in [Sfx.WORLD_BUS, Sfx.OCCLUDED_BUS] and player.get_parent() == man
	if _quiet_check:
		_dry += 1
	if id == "kit_rustle":
		_rustles += 1
		_audio_ok = _audio_ok and delay == 0
	else:
		_clinks += 1
		_delay.x = mini(_delay.x, delay)
		_delay.y = maxi(_delay.y, delay)
	if get_tree().current_scene == self and not Engine.get_write_movie_path().is_empty():
		print("FOLEY ", id, " ", _frame, " boot ", _floor, " level ", player.volume_db)


func _track(i: int) -> void:
	var turn := smoothstep(328, 390, i)
	man.rotation.y = PI * turn
	var dash := smoothstep(426, 466, i) * (1.0 - smoothstep(495, 540, i))
	var speed := lerpf(man.walk_speed, man.chase_speed * 0.89, dash)
	speed *= 1.0 - smoothstep(616, 645, i)
	man.position -= man.basis.z * speed * DT
	boy.position.z = man.position.z - 1.3
	if i == 426:
		man.state = Enemy.State.SEARCH
	if i == 529:
		_fear(true)
	if i == 618:
		_fear(false)
		man.stand_down()
	man.gait._physics_process(DT)
	man.get_node("Chthonic")._physics_process(DT)
	if i < 88:
		_back(Vector3(1.89 + i * 0.008, 1.23, 2.18 - i * 0.006), Vector3(0, 0.919, 0), 43)
	elif i < 179:
		var pan := smoothstep(88, 179, i)
		_back(Vector3(0.76 - 0.28 * pan, 1.01, 0.55 + 0.29 * pan), Vector3(0.201, 0.943, 0.145), 32)
	elif i < 264:
		var pan := smoothstep(179, 264, i)
		_camera(Vector3(0.29 - 0.63 * pan, 0.78, -0.85),
				Vector3(0.064 - 0.113 * pan, 1.003, -0.14), 30, 1.30)
		_key.global_position = man.global_transform * Vector3(-1.06, 1.46, -1.73)
		_edge.global_position = man.global_transform * Vector3(1.40, 0.91, -0.88)
		_edge.light_energy = 0.54
	elif i < 342:
		_back(Vector3(-0.26 + 0.006 * (i - 264), 1.407, 1.04), Vector3(0, 1.25, 0.055), 37)
	elif i < 447:
		var eye := Vector3(1.95, 0.59, 0.49)
		_camera(man.basis.inverse() * eye, Vector3(0, 0.63, 0), 41)
	elif i < 529:
		_back(Vector3(2.36, 0.86, 1.02 - 0.012*(i-447)), Vector3(0, 0.94, 0), 48)
	elif i < 618:
		_camera(Vector3(2.16 - 0.014*(i-529), 1.56, -3.51), Vector3(0, 1.39, 0), 47, 1.12)
	else:
		_back(Vector3(1.21 - 0.004*(i-618), 1.05, 0.73), Vector3(0.115, 0.914, 0.073), 40)


func _back(eye: Vector3, at: Vector3, degrees: float) -> void:
	_camera(eye, at, degrees)
	_key.global_position = man.global_transform * Vector3(1.48, 1.95, 1.13)
	_key.light_energy = 0.88 if _frame >= 88 and _frame < 179 else 1.12
	_edge.global_position = man.global_transform * Vector3(-1.16, 1.4, 0.41)
	_edge.light_energy = 1.0


func _observe(i: int) -> void:
	for k in 4:
		_crest[k] = maxf(_crest[k], absf(kit._motion[k]))
	_mount = maxf(_mount, kit.bottle.position.distance_to(kit.HIP))
	_mount = maxf(_mount, kit.bags[0].position.distance_to(kit.LEFT))
	_mount = maxf(_mount, kit.bags[1].position.distance_to(kit.RIGHT))
	_different = maxf(_different, absf(kit._motion.y - kit._motion.z))
	if i == 554:
		_other = man.get_node("Chthonic").visible and kit.belt.visible and kit.bottle.is_visible_in_tree()
	if i == 719:
		_settle = kit._motion.length()


func _check_motion() -> void:
	print("MOVEMENT ", _crest, " settled ", _settle, " mounts ", _mount, " opposite ", _different)
	print("TAKES ", _floor, " boots ", _rustles, " rustles ", _clinks, " clinks delay ", _delay)
	_check(_mount < 0.0001 and _different > 0.12, "fixed attachments and independent pouches")
	_check(_crest.x > 0.16 and _crest.w > 0.42 and _settle < 0.008, "heavy bottle and loose hem settle")
	_check(_other and not kit.belt.visible, "alternate waist appears only with the second form")
	_check(_floor == man.gait.steps and _floor > 25 and _rustles == ceili(_floor * 0.5)
			and _clinks == floori((_floor + 2.0) / 4.0), "heel contacts alone drive the layers")
	_check(_audio_ok and _delay.x == 2 and _delay.y == 2, "clasp follows the boot by two frames, on the world bus")
	_check(_noise == 0 and man.suspicion == 0.0, "no player noise or alarm")
	var home := man.global_transform
	GameState.settings["reduce_motion"] = true
	_quiet_check = true
	for i in 45:
		man.position -= man.basis.z * man.walk_speed * DT
		man.gait._physics_process(DT)
	_check(_dry > 0 and kit._motion == Vector4.ZERO and kit._rate == Vector4.ZERO,
			"reduced motion keeps the equipment sounds without the secondary swing")
	_quiet_check = false
	GameState.settings["reduce_motion"] = false
	kit.contact(2, 0.62, false)
	man.position.z += 14.0
	man.gait._physics_process(DT)
	_check(kit._wait < 0 and kit._motion == Vector4.ZERO, "teleport cancels the delayed clink")
	var count := _rustles + _clinks
	for i in 54:
		man.position.z += man.walk_speed * DT
		man.gait._physics_process(DT)
	_check(_rustles + _clinks == count, "no distant gear voices")
	man.global_transform = home
	man.gait._physics_process(DT)
	man.gait.brace = Vector4(0.82, 1, 0.12, 0)
	man.gait._physics_process(DT)
	_check(kit.transform.is_equal_approx(man.visual.transform * man.visual.get_node("Coat").transform),
			"the belt follows the actual coat under fire")
	man.gait.relax()
	_check(_noise == 0, "test ends without stealth events")
