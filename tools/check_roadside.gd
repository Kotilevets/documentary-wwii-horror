extends "res://tools/check_kettle_view.gd"
## Fixed paths and camera on the actual road. Use -- --stills for contact
## frames or -- --roll for a 720-frame take recorded at 30 fps.
const DT := 1.0 / 30.0
const Prints := {
	8:"before", 45:"stride", 84:"pressed", 110:"recover",
	136:"grit", 165:"kick", 209:"chips", 236:"settled",
	253:"fence", 280:"flex", 315:"rebound",
	356:"gap", 390:"lift", 409:"fork", 453:"trail",
	473:"incoming", 510:"pass", 552:"long", 590:"shadow", 644:"cone", 694:"after"
}
var scene: LevelBase
var boy: Player
var man: Enemy
var gap: WireGap
var tower: SearchlightTower
var grass: MultiMeshInstance3D
var wire: Node3D
var gravel: Node3D
var mist: MeshInstance3D
var _field: Node3D
var _fill := OmniLight3D.new()
var _index := 0
var _movie := false
var _crests := Vector4.ZERO
var _sounds: Array[Vector3] = []
var _noises := 0
var _under := false
var _locked := false


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = true
	scene = _level(1, Vector3(-2, 1, -92), Vector3(-3.2, 0.3, -90), 46)
	boy = scene.player
	boy.breath.set_physics_process(false)
	man = scene.get_node("CampGuard")
	tower = scene.get_node("Layout/Camp/Tower")
	gap = scene.get_node("Layout/FieldWire/WireGap")
	grass = scene.get_node("PressedGrass")
	wire = scene.get_node("FenceMotion")
	gravel = scene.get_node("LooseStones")
	mist = tower.lamp.get_parent().get_node("BeamMist")
	_field = scene.get_node("FieldScenery")
	_field.set_process(false)
	mist.set_process(false)
	for node: Node in [grass, wire, gravel, tower]:
		node.set_physics_process(false)
	man.process_mode = Node.PROCESS_MODE_INHERIT
	man.set_physics_process(false)
	man.gait.set_physics_process(false)
	man.stand_down()
	man.torch_on = false
	man.grotesque = 0.0
	man._update_visual_params()
	var form := man.get_node("Chthonic")
	form.set_physics_process(false)
	form._sync_visibility()
	_fill.set_meta(&"visual_bounce", true)
	_fill.omni_range = 5.3
	_fill.light_size = 0.30
	_fill.shadow_enabled = true
	scene.add_child(_fill)
	Perception.set_act(0, 0)
	Sfx.played.connect(_hear)
	Stealth.noise_emitted.connect(_noise)
	for i in 12:
		await get_tree().physics_frame
	_movie = not Engine.get_write_movie_path().is_empty()
	var roll := _movie and OS.get_cmdline_user_args().has("--roll")
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		_shot(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif _movie and Prints.has(i):
			await _frames(3)
			_still(Prints[i])
			if i == 590:
				await _beam_check()
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	await _checks()
	Sfx.played.disconnect(_hear)
	Stealth.noise_emitted.disconnect(_noise)
	scene.queue_free()
	for i in 3:
		await get_tree().physics_frame
	# In headless mode the entire take fires in a single frame. Give the
	# last footsteps time to drain from the mixer before closing the tree.
	await get_tree().create_timer(1.15, true, false, true).timeout
	_check(not is_instance_valid(grass) and not is_instance_valid(wire) and not is_instance_valid(gravel)
			and not is_instance_valid(mist), "no roadside props survive the act")
	print("ROADSIDE failures ", failures)
	get_tree().quit(1 if failures else 0)


func _noise(_at: Vector3, _loudness: float, _who: Node) -> void:
	_noises += 1


func _hear(id: String, p: AudioStreamPlayer3D) -> void:
	if id == "step_gravel":
		_sounds.append(p.global_position)
	if id in ["step_gravel", "wire_scrape", "cloth_tear"]:
		print("Cue ", _index, " ", id, " ", p.global_position)


func _camera(eye: Vector3, aim: Vector3, angle: float, bounce := Vector3.ZERO, energy := 0.0) -> void:
	boy.camera.global_position = eye
	boy.camera.look_at(aim)
	boy.camera.fov = angle
	_fill.visible = energy > 0.0
	_fill.position = bounce
	_fill.light_energy = energy


func _start(at: Vector3, yaw := 0.0) -> void:
	man.position = at
	man.rotation.y = yaw
	man.show()
	man.gait._phase = 0.0
	man.gait._has_last = false
	man.gait.swing = 0.0
	man.gait.speed = man.gait.walk_speed
	man.gait._pose(Gait.HUMAN)
	man.gait._physics_process(DT)


func _move(dt: float, speed: float) -> void:
	man.position -= man.global_basis.z * (dt * speed)
	man.gait._physics_process(dt)


func _advance(dt: float) -> void:
	grass.advance(dt)
	wire.advance(dt)
	gravel.advance(dt)
	if mist.visible:
		mist._process(dt)
	_field._process(dt)


func _shot(i: int) -> void:
	_index = i
	var dt := DT
	if i < 120:
		var centre := Vector3(-3.2, 0, -90)
		if i == 0:
			_start(centre + Vector3.BACK * 1.93)
			boy.position = centre + Vector3(1.7, 0, -1.5)
		_move(dt, 1.25)
		var eye := centre + Vector3(1.24, 0.38, -1.68 + i * 0.007)
		_camera(eye, centre + Vector3.UP * 0.24, 44, centre + Vector3(-0.88, 2.2, -0.5), 1.26)
	elif i < 240:
		var centre := Vector3(-3.1, 0, -95.63)
		if i == 120:
			_start(Vector3(-3.2, 0, -94.5))
			boy.position = centre + Vector3(1.45, 0, -0.49)
			man.gait._phase = 0.725
			man.position.z -= 0.5075
			man.gait._last = man.position
		dt *= 0.2
		_move(dt, 1.3)
		var eye := centre + Vector3(0.61 - (i - 120) * 0.0007, 0.15, -0.28)
		_camera(eye, centre + Vector3.UP * 0.071, 33, centre + Vector3(0.12, 1.61, -1.21), 0.83)
	elif i < 330:
		var centre := Vector3(-5, 0.9, -94.94)
		if i == 240:
			_start(Vector3(-4.62, 0, -93.14))
			boy.position = Vector3(-3.5, 0, -92)
		_move(dt, 1.52)
		_camera(centre + Vector3(-0.48, 0.20, -1.18), centre + Vector3(0, 0.18, 0.0), 35,
				centre + Vector3(-0.65, 1.4, -0.58), 1.19)
	elif i < 465:
		if i == 330:
			man.hide()
			boy.global_position = gap.side_point(1.0) + Vector3.BACK * 0.12
			gap.interact(boy)
			gap._tween.pause()
		if gap.busy:
			gap._tween.custom_step(DT * 0.7)
		var centre := gap.global_position
		if i < 370:
			var eye := boy.head.global_position
			_camera(eye, centre + Vector3(0, 0.10, -0.27), 73,
					centre + Vector3(-1.24, 1.6, 0.51), 1.15)
		elif i < 422:
			# The sleeves are built for the first-person view only.
			boy.camera.get_node("ReachGesture").hide()
			_camera(centre + Vector3(-0.28, 0.38, 0.52), centre + Vector3(0.055, 0.30, 0), 30,
					centre + Vector3(0.96, 1.3, 0.66), 0.94)
		else:
			if not gap.busy:
				boy.position.z -= 0.033
			_camera(centre + Vector3(0.92, 0.32, -1.98), centre + Vector3(0.03, 0.18, -0.83), 41,
					centre + Vector3(-0.23, 1.59, -1.34), 0.89)
	else:
		_beam(i)
	_advance(dt)
	_crests.x = maxf(_crests.x, grass.pressure_at(Vector3(-3.2, 0, -90)))
	_crests.y = maxf(_crests.y, gravel.flying)
	if i >= 240 and i < 330:
		_crests.z = maxf(_crests.z, wire.peak)
	_crests.w = maxf(_crests.w, wire.gap_lift)


func _beam(i: int) -> void:
	if i == 465:
		_start(Vector3(12.1, 0.0, -98.2))
		boy.position = Vector3(20, 0, -104.05)
		tower._t = -0.65
	_move(DT, 1.11)
	# Run the real sweep and lock. Only the starting phase is set.
	tower._physics_process(DT)
	_locked = _locked or tower._lock > 0.0
	_under = _under or tower.covers(man.position + Vector3.UP)
	if i < 540:
		_camera(Vector3(17.23, 1.38, -106.74), Vector3(11.9, 0.84, -100.0), 37)
	elif i < 633:
		_camera(Vector3(15.34, 5.94, man.position.z + 2.3), Vector3(15.24, 0.2, man.position.z - 0.44), 47)
	else:
		_camera(Vector3(16.55, 1.55, -109.2), Vector3(13.78, 0.6, -104.6), 48)


func _beam_check() -> void:
	# Same exposure, same patch of ground, outside the body on screen.
	var shaded := get_viewport().get_texture().get_image()
	man.hide()
	await _frames(3)
	var clear := get_viewport().get_texture().get_image()
	man.show()
	var exposed := 0
	var darkened := 0
	var samples := 0
	var w := clear.get_width()
	var h := clear.get_height()
	for y in range(int(h * 0.26), int(h * 0.68), 4):
		for x in range(int(w * 0.33), int(w * 0.78), 4):
			samples += 1
			var brightness := clear.get_pixel(x, y).r
			if brightness > 0.41:
				exposed += 1
			if brightness > shaded.get_pixel(x, y).r + 0.15:
				darkened += 1
	print("Field samples ", samples, " illuminated ", exposed, " shadow ", darkened)
	_check(exposed > samples * 0.76, "the lamp actually clears the rail and illuminates the field")
	_check(darkened > samples * 0.042, "the passing man shadows the ground several metres beyond his boots")


func _checks() -> void:
	await get_tree().physics_frame
	print("PEAKS ", _crests, " sounds ", _sounds.size(), " noises ", _noises, " gap ", gap.busy)
	_check(_crests.x > 0.6, "grass under the camp patrol")
	_check(_crests.y > 0 and not _sounds.is_empty(), "ballast kick accompanies a boot")
	_check(_crests.z > 0.012, "one camp fence span yields under pressure")
	_check(_crests.w > 0.031 and not gap.busy and gap._cut_done, "wire lifts and releases during the real crawl")
	_check(_under, "guard enters the cone")
	_check(_locked, "the existing exposure timer locks the lamp on the boy")
	_check(_noises == 1, "only the original crawl makes a noise the patrol can hear")
	_check(gravel.flying == 0 and not boy.crawling and not boy.collision.disabled,
			"chips come to rest and the crawl restores collisions")
	_check(_sounds.size() >= 2 and _sounds[0].distance_to(Vector3(-3.1, 0, -95.59)) < 0.06,
			"the first crunch comes from the right boot")
	_check(tower.lamp.shadow_enabled and tower.lamp.spot_range == tower.beam_range
			and is_equal_approx(tower.lamp.spot_angle, tower.beam_angle), "the original lamp still drives the sweep")
	_check(mist.get_parent() == tower.lamp.get_parent() and mist.visible,
			"haze follows the pivot on the middle graphics setting")
	_check(grass.find_children("*", "CollisionObject3D", true, false).is_empty()
			and wire.find_children("*", "CollisionObject3D", true, false).is_empty()
			and gravel.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"the scenery adds no navigation barriers")
	man.hide()
	boy.position = Vector3(13, 0, -83.12)
	grass.advance(0.2)
	var mark := boy.position
	var fresh: float = grass.pressure_at(mark)
	boy.position = Vector3(0, 0, -75)
	grass.advance(1.0)
	var dent: float = grass.pressure_at(mark)
	_check(fresh > 0.6 and dent > 0.17 and dent < fresh, "grass under the boy remains laid for a while")
	grass.advance(10.0)
	_check(grass.pressure_at(mark) < 0.02, "no permanent trail through the gap")
	_check(wire.peak < 0.001 and absf(wire.gap_lift) < 0.001, "released wire settles on the fork")
	_start(Vector3(-4.62, 0.0, -95.0))
	wire.advance(0.086)
	_check(wire.peak > 0.01 and wire.gap_lift == 0.0, "camp contact cannot move the field gap")
	var centre := Vector3(-3.2, 0, -97.03)
	_start(centre)
	man.gait._phase = 1.0
	boy.position = centre + Vector3.RIGHT
	var count: int = gravel.kick_count
	man.gait.stepped.emit(centre, true)
	_check(gravel.kick_count == count, "a board step cannot move gravel")
	man.gait.stepped.emit(centre, false)
	man.gait.stepped.emit(centre, false)
	_check(gravel.kick_count == count + 1 and gravel.flying in range(1, 5), "two signals do not double a single impact")
	var skip: RefCounted = gravel._skips[0] if gravel.flying else null
	var initial := Vector3.ZERO
	if skip:
		initial = skip.bed.poses[skip.id].origin
	gravel.advance(0.56)
	_check(gravel.flying == 0 and skip != null and initial.distance_to(skip.bed.poses[skip.id].origin) > 0.05,
			"the pebble comes to rest in a new place")
	GameState.settings["reduce_motion"] = true
	_refresh()
	man.gait.stepped.emit(centre, false)
	_check(gravel.flying == 0 and _sounds.size() > 2 and wire.peak == 0.0 and not mist.is_processing(),
			"reduced motion stops the particles without muting sound")
	GameState.settings["reduce_motion"] = false
	_refresh()
	Perception.push_suppression()
	_check(not mist.visible and wire.peak == 0.0, "no residual motion under a document")
	Perception.pop_suppression()
	# A shadow on the soil isn't physical cover. In particular disabling the
	# visuals must not change either the exposure test or the AI light meter.
	tower._pivot.rotation.y = 0.145
	boy.position = Vector3(12.3, 0, -102.9)
	var lit := tower.in_beam(boy)
	var brightness := Stealth.light_at(boy.position + Vector3.UP)
	_check(lit and tower.covers(boy.position + Vector3.UP), "the open lane is actually in the beam")
	GameState.settings["scenery"] = false
	_refresh()
	_check(not grass.visible and not wire.visible and not gravel.visible and not mist.visible
			and wire._original.size() > 0 and wire._original.all(func(w): return w.visible),
			"scenery off restores the original wire")
	_check(tower.in_beam(boy) == lit and is_equal_approx(brightness, Stealth.light_at(boy.position + Vector3.UP)),
			"no change to detection or computed light across display settings")
	GameState.settings["scenery"] = true
	_refresh()
	var n: int = gravel.kick_count
	man.gait.stepped.emit(centre, false)
	_check(gravel.kick_count == n + 1 and _noises == 1, "scenery returns without duplicate callbacks or hearing events")


func _refresh() -> void:
	for node: Node in [grass, wire, gravel, mist]:
		node._refresh()
		node.set_physics_process(false)
