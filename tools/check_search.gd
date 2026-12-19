extends "res://tools/check_kettle_view.gd"
## Deterministic field exercises on the village set. The normal AI receives
## real noise events and one real sighting. Only starts, cues, light and the
## spectator camera are staged. --stills writes 510 frames at 30 Hz.
const Scan := preload("res://src/ai/room_scan.gd")
const STEP := 1.0 / 30.0
const AWAY := Vector3(40, 0, 40)
var _movie := false
var _number := 0
var _level_one: LevelBase
var _key: OmniLight3D
var _lead: Enemy
var _partner: Enemy


func _run() -> void:
	_movie = OS.get_cmdline_user_args().has("--stills") and not Engine.get_write_movie_path().is_empty()
	GameState.settings["graphics_quality"] = 1
	GameState.settings["reduce_motion"] = false
	_level_one = _level(0, Vector3(5, 1.5, 1), Vector3(6, 1.4, -1), 35)
	_level_one.player.global_position = AWAY
	Perception.set_act(0, 0)
	Stealth.reset_cover()
	_lead = _level_one.get_node("SoldierRoad")
	_partner = _level_one.get_node("Feldgendarm")
	_key = OmniLight3D.new()
	_key.omni_range = 6.5
	_key.shadow_enabled = true
	_level_one.add_child(_key)
	await _settle(16)
	Sfx.played.connect(_cue)
	await _glance()
	await _room()
	await _pair()
	await _echo()
	Sfx.played.disconnect(_cue)
	_limits()
	_check(_number == 510, "complete patrol sequence")
	_level_one.queue_free()
	await _settle(4)
	await get_tree().create_timer(1.75, true, false, true).timeout
	print("PATROL failures ", failures)
	get_tree().quit(1 if failures else 0)


func _cue(id: String, _player: AudioStreamPlayer3D) -> void:
	if id in ["step_boot", "enemy_pivot", "enemy_settle"]:
		print("Cue ", _number, " ", id)


func _settle(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _frame() -> void:
	if _movie:
		await RenderingServer.frame_post_draw
		_still("guard%03d" % _number)
	_number += 1


func _camera(eye: Vector3, target: Vector3, lens: float, light: Vector3, power: float) -> void:
	_key.position = light
	_key.light_energy = power
	var view := _level_one.player.camera
	view.global_position = eye
	view.look_at(target)
	view.fov = lens
	view.make_current()


func _place(man: Enemy, at: Vector3, yaw: float) -> void:
	man.process_mode = Node.PROCESS_MODE_INHERIT
	man.set_physics_process(false)
	man.gait.set_physics_process(false)
	man.show()
	man.script_goto([])
	man.stand_down()
	man.gravity = 0.0
	man.hold_position = false
	man.searches_hiding_spots = false
	man.nav_agent = null
	man.position = at
	man.rotation.y = yaw
	man.torch_on = false
	man.grotesque = 0.0
	man.last_known = at
	man._wait = 30.0
	man.gait._physics_process(STEP)


func _tick(man: Enemy) -> void:
	man._physics_process(STEP)
	man.gait._physics_process(STEP)


func _glance() -> void:
	var start := Vector3(6, 0.01, -1)
	_place(_lead, start, PI)
	_camera(Vector3(5.35, 1.54, 0.55), Vector3(6.0, 1.52, -1), 31,
			Vector3(4.36, 2.73, 0.22), 2.55)
	var peak := 0.0
	for i in 90:
		if i == 19:
			Stealth.emit_noise(start + Vector3(-3.1, 0, 1.5), 0.30, _level_one.player)
		_tick(_lead)
		peak = maxf(peak, absf(_lead.gait.look_angles().x))
		await _frame()
	print("Glance degrees ", rad_to_deg(peak))
	_check(peak > 0.55 and _lead.gait.look_angles().length() < 0.01, "quiet sound turns the head, then releases it")
	_check(_lead.state == Enemy.State.PATROL and _lead.position.distance_to(start) < 0.05,
			"a single distant footfall does not pull the patrol off its route")


func _room() -> void:
	_place(_lead, Vector3(0.5, 0.01, 5.3), 0.0)
	_camera(Vector3(0.17, 1.58, 7.61), Vector3(1.0, 1.24, 4.60), 42,
			Vector3(-1.3, 2.12, 5.84), 0.76)
	var door := _level_one.get_node("IzbaDoor") as IzbaDoor
	door.close(0)
	await _settle(64)
	var shut := Scan.bearings(_lead, 0.0)
	door.open(false, 0)
	await _settle(64)
	var open := Scan.bearings(_lead, 0.0)
	print("Room closed ", shut, " open ", open)
	_check(not open.is_empty() and open.size() <= 3 and absf(open[0] + 0.56) < 0.28,
			"the opening in the wall is the first visible landmark")
	_check(shut.is_empty() or absf(shut[0] + 0.56) > 0.28, "shut door excludes the threshold")
	_lead.stand_down()
	_lead.torch_on = true
	_lead.last_known = _lead.global_position
	_lead._begin_search(6.0)
	var aligned := 0
	for i in 180:
		_tick(_lead)
		if not open.is_empty() and absf(angle_difference(_lead.rotation.y, open[0])) < 0.08:
			aligned += 1
		await _frame()
	_check(aligned >= 8, "the chest torch holds on the doorway")
	_tick(_lead)
	_check(_lead.state == Enemy.State.PATROL, "the original six-second search ends on time")


func _pair() -> void:
	_place(_lead, Vector3(6, 0.01, -9.8), PI)
	_place(_partner, Vector3(4, 0.01, -10), -PI / 2)
	_camera(Vector3(4.4, 1.29, -4.98), Vector3(5.06, 0.98, -9.25), 34,
			Vector3(3.0, 3.31, -7.72), 4.27)
	_level_one.player.global_position = Vector3(6, 0.01, -8.1)
	await _settle(3)
	_lead.suspicion = 1.0
	_lead._set_state(Enemy.State.ALERT)
	_check(_lead.can_see(_level_one.player), "the lead guard has a clear line of sight")
	_tick(_lead)
	_level_one.player.global_position = AWAY
	var known := _partner.last_known
	var here := _partner.global_position
	var responded := false
	var deviation := 0.0
	for i in 120:
		_tick(_lead)
		_tick(_partner)
		if _partner._watch_left > 0.0:
			responded = true
			if _partner._watch_length - _partner._watch_left > 0.8:
				deviation = maxf(deviation, absf(angle_difference(_partner._watch_yaw, _partner.rotation.y)))
		await _frame()
	print("Flank degrees ", rad_to_deg(deviation))
	_check(responded and deviation > 0.36 and _partner._watch_left == 0.0, "partner covers an outside lane and releases it")
	_check(_partner.global_position.distance_to(here) < 0.05 and _partner.last_known == known
			and _partner.suspicion == 0.0, "no target data or pursuit passes between guards")
	_partner.hide()
	_partner.process_mode = Node.PROCESS_MODE_DISABLED


func _echo() -> void:
	var start := Vector3(6.0, 0.01, -5.7)
	_place(_lead, start, PI)
	_camera(Vector3(1.55, 1.28, -4.94), Vector3(4.93, 1.00, -4.61), 42,
			Vector3(2.66, 3.0, -2.83), 2.45)
	_lead.torch_on = true
	_lead.suspicion = 0.38
	_lead._begin_search(6.0)
	var where := start + Vector3(-2.35, 0, 1.8)
	for i in 120:
		if i == 17:
			for duplicate in 2:
				Stealth.emit_noise(where, 0.24, _level_one.player)
			_check(_lead.state == Enemy.State.SEARCH, "same-frame double sound is not a second step")
		if i == 39:
			Stealth.emit_noise(where + Vector3(0.31, 0, 0.28), 0.24, _level_one.player)
			_check(_lead.state == Enemy.State.SUSPICIOUS and not _lead.is_listening(),
					"two distinct nearby steps redirect the search without repeating the pivot")
		_tick(_lead)
		await _frame()
	_check(_lead.global_position.distance_to(start) > 1.7 and _lead.state != Enemy.State.ALERT,
			"guard approaches the source without a fabricated sighting")


func _limits() -> void:
	var a := _lead._attention
	var point := _lead.position
	a.clear()
	a.hear(point, false, true)
	a.tick(0.44)
	_check(not a.hear(point, true, true), "a muffled echo never confirms a direction")
	a.tick(1.7)
	_check(not a.hear(point, false, true), "isolated sounds expire")
	a.tick(0.38)
	_check(not a.hear(point + Vector3.RIGHT * 3, false, true), "distant sounds cannot corroborate each other")
	a.sight(point)
	var goal := _lead.last_known
	_lead._on_noise(point + Vector3.RIGHT, 0.2, _level_one.player)
	_check(_lead.last_known == goal and a.tracking(), "a faint sound cannot erase a fresh sighting")
	var latch := point + Vector3.RIGHT * 0.82
	Stealth.emit_action_noise(latch, 0.22, _level_one.player)
	_check(_lead.last_known.is_equal_approx(latch) and not a.tracking(),
			"an unmistakable interaction supplies the new goal, even after a sighting")
	_lead.stand_down()
	_check(not a.tracking() and not a.hear(point, false, true), "stand-down clears all short-term evidence")
	GameState.settings["reduce_motion"] = true
	_lead.gait.look_towards(0.75, -0.3)
	_lead.gait._physics_process(STEP)
	_check(_lead.gait.look_angles() == Vector2.ZERO, "reduced motion suppresses visual glances")
	GameState.settings["reduce_motion"] = false
