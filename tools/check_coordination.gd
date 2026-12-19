extends "res://tools/check_search.gd"
## Staged village positions and light. The guards keep their real eyes,
## ears, countdowns, gesture controllers and patrol nodes.
const Pair := preload("res://src/ai/patrol_pair.gd")
const ROAD := Vector3(6.0, 0.015, -8.0)
const FULL := [Vector3(1.63, 1.07, -4.18), Vector3(0, 0.94, 0), 34.0]
const NEAR := [Vector3(0.44, 1.35, -3.1), Vector3(0, 1.30, 0), 33.0]
const LANE := [Vector3(1.1, 2.92, 3.9), Vector3(0, 0.46, -1.6), 43.0]
const HIGH := [Vector3(0.22, 6.62, 1.85), Vector3(0, 0, -1.38), 53.0]
const EYE := [Vector3(0.6, 1.50, -2.29), Vector3(0, 1.43, -0.02), 29.0]
const POST := Vector3(7.5, 0.014, -1)
var skins: Array[Node3D] = []
var road_dog: Dog
var light_start := Vector3.ZERO
var route: int


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = true
	_level_one = _level(0, ROAD + FULL[0], ROAD + FULL[1], FULL[2])
	_level_one.get_node("SignalFlare").autofire = false
	_level_one.get_node("BurnedHouse/Memory").set_physics_process(false)
	_level_one.player.global_position = AWAY
	_level_one.player.breath.set_physics_process(false)
	Perception.set_act(0, 0)
	Stealth.reset_cover()
	_lead = _level_one.get_node("SoldierRoad")
	_partner = _level_one.get_node("Feldgendarm")
	road_dog = _level_one.get_node("Shepherd")
	_key = OmniLight3D.new()
	_key.set_meta(&"visual_bounce", true)
	_key.omni_range = 7.4
	_key.light_size = 0.83
	_level_one.add_child(_key)
	for actor: Enemy in [_lead, _partner]:
		var form := actor.get_node("Chthonic")
		form.set_physics_process(false)
		skins.append(form)
	await _settle(13)
	_reset_pair()
	if not Engine.get_write_movie_path().is_empty():
		if OS.get_cmdline_user_args().has("--roll"):
			await _film()
		elif OS.get_cmdline_user_args().has("--stills"):
			await _views()
	await _checks()
	_reset_pair()
	await preload("res://tools/check_patrol.gd").check(_level_one, _check)
	await get_tree().create_timer(1.25, true, false, true).timeout
	_level_one.queue_free()
	await _settle(3)
	await get_tree().create_timer(0.72, true, false, true).timeout
	_check(not is_instance_valid(_partner) and not is_instance_valid(_lead), "partners leave with the level")
	print("PAIR failures ", failures)
	get_tree().quit(1 if failures else 0)


func _reset_pair(at := ROAD, spread := 1.06, turn := 0.0) -> void:
	Stealth.clear_scent()
	_level_one.player.global_position = AWAY
	Perception.set_act(0, 0)
	_place(_lead, at - Vector3.RIGHT * spread, -turn)
	_place(_partner, at + Vector3.RIGHT * spread, turn)
	for actor: Enemy in [_lead, _partner]:
		actor.gait._has_last = false
		actor.gait.swing = 0.0
		actor.gait.speed = 0.0
		actor.gait._phase = 0.0
		actor.gait._pose(Gait.HUMAN)
		actor.gait._turn_head(STEP, true)
		actor._speech_timer = 60.0
		actor._greet_left = 0.0
		actor._cause = "-"
		actor.torch.rotation_degrees.x = Enemy.TORCH_PITCH
		actor._update_visual_params()
	_lead.torch_on = true
	route = _partner._route_idx
	light_start = _partner.global_position


func _sound_start() -> void:
	_reset_pair(ROAD, 1.32)
	var point := ROAD + Vector3(-0.88, 0, -1.87)
	Sfx.play_at("door_creak", point + Vector3.UP * 0.7, 0.68, _level_one)
	Stealth.emit_action_noise(point, 0.54, _level_one.player)


func _pass_start() -> void:
	_reset_pair(POST - Vector3.RIGHT * 0.87, 0.87, 1.02)
	_lead.torch_on = false
	_partner._route_idx = 2
	_partner._wait = 0.0


func _sighting() -> void:
	_reset_pair(ROAD, 1.19)
	_level_one.player.global_position = _lead.global_position + Vector3.FORWARD * 1.87
	_lead.suspicion = 1.0
	_lead._set_state(Enemy.State.ALERT)
	_check(_lead.can_see(_level_one.player), "caller can see the boy at the start of the chase")
	_tick(_lead)
	_level_one.player.global_position = AWAY


func _joint(at := ROAD) -> void:
	_reset_pair(at)
	for actor: Enemy in [_lead, _partner]:
		actor.alert_to(actor.global_position, 0.54, null, "heard")


func _both(dt := STEP) -> void:
	for actor: Enemy in [_lead, _partner]:
		actor._physics_process(dt)
		actor.gait._physics_process(dt)
	# Exercise the real handler binding even while the dog stays off camera.
	road_dog.team.advance(road_dog, dt)
	for form in skins:
		form._physics_process(dt)


func _view(spec: Array, slide := Vector3.ZERO, focus := 0.5, power := 2.33) -> void:
	var mid := _lead.global_position.lerp(_partner.global_position, focus)
	_camera(mid + spec[0] + slide, mid + spec[1], spec[2], mid + Vector3(1.65, 2.81, -2.18), power)


func _save(label: String, spec: Array, focus := 0.5) -> void:
	_view(spec, Vector3.ZERO, focus)
	await _frames(3)
	_still(label)


func _views() -> void:
	_pass_start()
	for i in 16:
		_both()
	await _save("passing", NEAR)
	_sighting()
	for i in 55:
		_both()
		if _lead.pair and _lead.pair.age() >= 0.52:
			break
	await _save("halt", FULL)
	await _save("palm", EYE, 0.0)
	for i in 15:
		_both()
	await _save("cover", FULL)
	await _save("reply", EYE, 1.0)
	await _save("pools", LANE)
	_joint()
	for i in 49:
		_both()
	await _save("exchange", FULL)
	for i in 39:
		_both()
	await _save("split", FULL)
	await _save("sectors", HIGH)
	await _save("watch", LANE)
	for man: Enemy in [_lead, _partner]:
		man.grotesque = 1.0
	Perception.set_act(0.51, 1.0)
	_both()
	await _save("shapes", [Vector3(1.1, 1.36, -5.42), Vector3(0, 1.49, 0), 38.0])
	_sound_start()
	for i in 168:
		_both()
	await _save("distance", HIGH)


func _film() -> void:
	_pass_start()
	_partner.global_position.x += 1.53
	_partner.rotation.y = PI / 2.0
	var change := -1
	var calls := 0
	var watches := 0
	var passes := 0
	print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		if i == 90:
			_sighting()
		if i == 194:
			_sound_start()
		if i == 450:
			_joint(ROAD + Vector3.BACK * 1.05)
			for actor: Enemy in [_lead, _partner]:
				actor.grotesque = 1.0
				actor._wait = 0.0
				actor._route_idx = 1
			Perception.set_act(0.52, 1.0)
		if i == 545:
			Perception.set_act(0, 0)
			_lead.grotesque = 0.0
			_partner.grotesque = 0.0
		_both()
		var task := int(_lead.pair.mode) if _lead.pair else -1
		if change != task:
			print("SHIFT ", i, " mode ", task, " left ", _lead.global_position, " right ", _partner.global_position)
			change = task
			match task:
				Pair.Task.PASS: passes += 1
				Pair.Task.COVER: calls += 1
				Pair.Task.SPLIT: watches += 1
		if i < 31:
			_view(FULL, Vector3(0.14 - i * 0.018, 0.22, -0.5))
		elif i < 90:
			_view(NEAR, Vector3(0.15 - (i - 31) * 0.014, 0.011, -0.18))
		elif i < 110:
			_view([Vector3(3.83, 1.26, 0.98), Vector3(0, 0.96, -0.16), 39.0])
		elif i < 129:
			_view(EYE, Vector3(-0.49, -0.08, -0.44), 0.0, 1.95)
		elif i < 154:
			_view([Vector3(-0.26, 1.21, -2.44), Vector3(-0.08, 1.14, 0.0), 39.0],
					Vector3(0.11, 0.04, -0.014 * (i - 129)), 1.0, 1.61)
		elif i < 194:
			_view(LANE, Vector3(0.02 * (i - 154), -0.47, 0.0), 0.5, 0.66)
		elif i < 257:
			_view(FULL, Vector3(-2.87 + (i - 194) * 0.022, -0.24, -0.36))
		elif i < 316:
			_view([Vector3(3.76, 1.12, -2.68), Vector3(0, 0.94, 0), 34.0],
					Vector3(0, 0.017 * (i - 257), 0.0), 0.5, 1.75)
		elif i < 387:
			_view(HIGH, Vector3(0.46 - 0.013 * (i - 316), 0.4, 0.0), 0.5, 0.23)
		elif i < 450:
			_view(LANE, Vector3(0.0, -0.018 * (i - 387), 0.41), 0.5, 0.35)
		elif i < 545:
			_view([Vector3(1.05, 1.22, -5.57), Vector3(0, 1.52, 0), 37.5],
					Vector3(-0.018 * (i - 450), 0, 0.0), 0.5, 1.28)
		elif i < 606:
			_view(LANE, Vector3(-1.32, 0.4, 0.006 * (i - 545)), 0.5, 0.43)
		else:
			_view([Vector3(0.88, 1.22, -4.46), Vector3(0, 0.93, 0), 35.0],
					Vector3(0.014 * (i - 606), 0.003 * (i - 606), -0.009 * (i - 606)))
		await RenderingServer.frame_post_draw
	print("TAKE END ", Engine.get_frames_drawn())
	_check(passes == 1 and calls == 1 and watches == 2, "recorded the crossing, a real call and two searches")
	_check(not _lead.pair and not _partner.torch_on and _lead.torch_on, "reserve lamp out on return")


func _checks() -> void:
	await get_tree().physics_frame
	var dt := 1.0 / Engine.physics_ticks_per_second
	_pass_start()
	var before := _partner.global_position
	for i in 34:
		_both(dt)
	_check(_lead.pair != null and _lead.pair == _partner.pair and _lead.pair.mode == Pair.Task.PASS,
			"patrolmen acknowledge one another on reaching an ordinary waypoint")
	_check(_lead.gait.look_angles().x < -0.28 and _partner.gait.look_angles().x > 0.28,
			"opposing glances turn the heads, not the patrol")
	_check(_lead.gait.hand_pose.w == 0.0 and _partner.gait.hand_pose.w == 0.0
			and not _lead.torch_on and not _partner.torch_on, "no alarm signal or light on a quiet crossing")
	for i in 44:
		_both(dt)
	_check(not _lead.pair and not _partner.pair and _partner._route_idx == 3
			and _partner.global_position.distance_to(before) < 0.04 and _partner._wait < 1.0,
			"exchange ends within the usual waypoint wait")
	Pair.meet(_partner, false)
	_check(not _partner.pair, "the same crossing cannot immediately repeat")
	_sighting()
	var saved := _partner.last_known
	var halt := false
	var flank := false
	var beams := false
	var eye_contact := false
	var joint := false
	var maximum := 0.0
	for i in 212:
		_both(dt)
		if _lead.pair == null:
			continue
		var t := _lead.pair.age()
		halt = halt or (_lead.gait.hand_pose.y > 1.2 and _lead.gait.hand_pose.w > 0.95
				and _partner.gait.hand_pose.w < 0.01)
		flank = flank or (halt and _partner.gait.hand_pose.z > 0.78 and _partner.gait.hand_pose.w > 0.91)
		maximum = maxf(maximum, absf(_lead.gait.look_angles().x))
		eye_contact = eye_contact or (t > 0.3 and _lead.gait.look_angles().x < -0.4
				and _partner.gait.look_angles().x > 0.05)
		beams = beams or (_lead.torch_on and _partner.torch_on and _partner.torch.is_visible_in_tree()
				and _partner.torch.rotation.x - _lead.torch.rotation.x > 0.36)
		joint = joint or (_lead.pair.mode == Pair.Task.COVER and _partner._watch_left > 0.0)
	_check(joint and halt and flank, "one raised stop, followed by the other man's low sweep")
	_check(eye_contact and maximum > 0.65, "visual reply survives the handler's own dog controller")
	_check(beams, "two active lamps separate near and distant ground")
	_check(_partner._route_idx == route and _partner.global_position.distance_to(light_start) < 0.02
			and _partner.last_known == saved and _partner.suspicion == 0.0 and not _partner.is_searching(),
			"cover holds position without a copied target, suspicion or a new search")
	_check(not _lead.pair and not _partner.pair and not _partner.torch_on and _lead.torch_on
			and _lead.gait.hand_pose == Vector4.ZERO and _partner.gait.hand_pose == Vector4.ZERO,
			"hands lower and only the reserve lamp goes dark")
	_joint()
	for i in 201:
		_both(dt)
	_check(_lead.pair and _lead.pair.mode == Pair.Task.SPLIT and _partner.pair == _lead.pair,
			"two independent nearby searches share a perimeter")
	_check(_lead.rotation.y > 0.32 and _partner.rotation.y < -0.32,
			"each man checks his outside sector")
	_check(_lead._checked.is_empty() and _partner._checked.is_empty(),
			"no invented inspection at an empty roadside")
	for i in 245:
		_both(dt)
	_check(_lead.state == Enemy.State.PATROL and _partner.state == Enemy.State.PATROL
			and not _partner.torch_on and not _lead.pair and not _partner.pair,
			"both searches finish without an extension")
	_sound_start()
	var split := false
	var gap := 0.0
	var target := _lead.last_known
	for i in 264:
		_both(dt)
		if _lead.pair and _lead.pair.mode == Pair.Task.SPLIT:
			split = true
			gap = _lead.global_position.distance_to(_partner.global_position)
	print("Common sound spacing ", gap)
	_check(split and gap > 0.86 and _lead.last_known == target and _partner.last_known == target,
			"two men hearing the same action stop apart without moving the clue")
	Stealth.emit_action_noise(ROAD + Vector3.RIGHT * 0.55, 0.44, _level_one.player)
	_check(not _lead.pair and not _partner.pair and not _partner.torch_on,
			"new evidence interrupts the signals and releases the temporary lamp")
	_joint()
	for i in 103:
		_both(dt)
	_partner.stand_down()
	_check(not _lead.pair and not _partner.pair and not _partner.torch_on
			and _lead.gait.hand_pose.w == 0.0, "standing down releases both partners immediately")
	_reset_pair()
	_lead._begin_search(6.0)
	_partner._begin_search(6.0)
	_partner.hide()
	_tick(_lead)
	_check(not _partner.pair and not _lead.pair and not _partner.torch_on,
			"hiding one guard releases both and restores the reserve light")
	_partner.show()
	_reset_pair()
	_lead._begin_search(6.0)
	_partner._begin_search(6.0)
	var sample := _partner.torch.global_position - _partner.torch.global_basis.z * 1.65
	var saved_sight := Stealth.night_sight
	Stealth.night_sight = 0.18
	Stealth._scan_lights()
	var lit := Stealth.light_at(sample)
	_check(_partner.pair != null and _partner.torch_light_at(sample) > 0.5,
			"reserve beam actually reaches a point in the lane")
	_lead.stand_down()
	_check(Stealth.light_at(sample) < lit and _partner.torch_light_at(sample) == 0.0,
			"the reserve beam affects night visibility only during the exchange")
	Stealth.night_sight = saved_sight
	_reset_pair()
	_lead.torch_on = false
	_lead._begin_search(6.0)
	_partner._begin_search(6.0)
	_check(_lead.pair != null and not _lead.torch_on and not _partner.torch_on,
			"without a lit lamp neither man switches on a new light")
	_reset_pair()
	_partner.posted = true
	_lead._begin_search(6.0)
	_partner._begin_search(6.0)
	_check(not _lead.pair and not _partner.pair, "a posted guard keeps his own post")
	_partner.posted = false
	_reset_pair()
	_partner.script_goto([POST])
	_lead._begin_search(6.0)
	_partner._begin_search(6.0)
	_check(not _lead.pair, "scripted searches keep their own directions")
	_reset_pair()
	_partner.last_known += Vector3.RIGHT * 5.0
	_lead._begin_search(6.0)
	_partner._begin_search(6.0)
	_check(not _lead.pair, "unrelated search points do not share a perimeter")
	_reset_pair()
	var a := _nook(ROAD + Vector3.FORWARD * 0.67)
	var b := _nook(ROAD + Vector3(0.0, 0.0, -1.29))
	_lead._begin_search(6.0)
	_partner._begin_search(6.0)
	_lead._inspect(false, dt)
	_check(_lead._inspecting == a and _partner._spot_in_reach() == b and _partner._checked.is_empty(),
			"the other man chooses the next nook without borrowing the inspection")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.14, 2.8, 0.38)
	shape.shape = box
	wall.add_child(shape)
	_level_one.add_child(wall)
	wall.global_position = ROAD + Vector3.UP * 1.25
	await _settle(2)
	_check(not Pair.taken(_partner, a), "no knowledge of another inspection through a partition")
	_lead._end_inspection()
	a.queue_free()
	b.queue_free()
	_reset_pair()
	_lead._begin_search(6.0)
	_partner._begin_search(6.0)
	_check(not _lead.pair and not _partner.torch_on, "wall between partners blocks a new exchange")
	wall.queue_free()
	await _settle(2)
	GameState.settings["reduce_motion"] = true
	_joint()
	var peak := 0.0
	for i in 138:
		_both(dt)
		peak = maxf(peak, maxf(_lead.gait.hand_pose.w, _partner.gait.hand_pose.w))
	_check(peak > 0.48 and peak < 0.56 and _partner.gait.look_angles() == Vector2.ZERO
			and _lead.pair != null, "reduced motion preserves timing with smaller signals")
	GameState.settings["reduce_motion"] = false


func _nook(at: Vector3) -> HideSpot:
	var spot := HideSpot.new()
	spot.search_check = HideSpot.SearchCheck.LOOK
	spot.check_radius = 2.8
	spot.stand_offset = Vector3.ZERO
	spot.check_offset = Vector3.UP * 0.72
	_level_one.add_child(spot)
	spot.global_position = at
	return spot
