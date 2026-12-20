extends "res://tools/check_kettle_view.gd"
## Follow one uniform from its walk to a halt and the alert pose.
## Staging supplies only his route, state, gesture, fear and the camera.
const DT := 1.0 / 30.0
const Stride := preload("res://src/ai/patrol_stride.gd")
const Carry := preload("res://src/ai/patrol_carry.gd")
const Prints := {
	2:"march", 26:"pace", 78:"step", 101:"stock", 126:"hand", 158:"support",
	185:"sling", 204:"leather", 222:"swing", 253:"brake", 272:"rest",
	281:"ready", 304:"signal", 328:"halt", 352:"down", 374:"again",
	390:"watch", 419:"lift", 442:"alert", 471:"alarm", 496:"raised",
	512:"fear", 552:"claws", 584:"skin", 609:"turn",
	631:"lower", 652:"carry", 685:"guard", 716:"post",
}
var scene: LevelBase
var boy: Player
var man: Enemy
var rig: Carry
var _key := OmniLight3D.new()
var _edge := OmniLight3D.new()
var _slack := 0.0
var _settled := 0.0
var _high := 0.0
var _low := 0.0
var _gap := Vector2.ZERO
var _cuff := Vector2.ZERO
var _noise := 0
var _was_held := false
var _held := false
var _signed := false


func _prepare() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	scene = _level(2, Vector3(0, 1.4, -86.6), Vector3(-4.5, 1.2, -88), 41)
	boy = scene.player
	boy.breath.set_physics_process(false)
	man = scene.get_node("StreetPatrol")
	rig = man.gait.rifle
	for lamp in [_key, _edge]:
		lamp.set_meta(&"visual_bounce", true)
		lamp.omni_range = 5.2
		lamp.light_size = 0.6
		scene.add_child(lamp)
	_key.shadow_enabled = true
	man.process_mode = Node.PROCESS_MODE_INHERIT
	man.set_physics_process(false)
	man.gait.set_physics_process(false)
	man.get_node("Chthonic").set_physics_process(false)
	man.show()
	man.stand_down()
	man.position = Vector3(1.48, 0, -80.25)
	man.rotation.y = 0.0
	man._speech_timer = 60.0
	_fear(false)
	man.gait._physics_process(DT)
	for i in 12:
		await get_tree().physics_frame


func _run() -> void:
	await _prepare()
	_check(rig != null and rig.is_visible_in_tree(), "the patrol carries a single visible prop")
	_check(scene.get_node("GunCrew").gait.rifle == null, "the gun post keeps both hands free")
	_check(scene.get_node("OfficeScene/Investigator").gait.rifle == null, "no field kit in the office")
	for tag in ["YardGuard", "ExitGuard", "SentryLeft", "SentryRight"]:
		var other: Carry = scene.get_node(tag).gait.rifle
		_check(other != null and other.wood.mesh == rig.wood.mesh and other.belt.mesh == rig.belt.mesh,
				tag + " shares the carving and sling mesh")
	_check(rig.wood.mesh.get_surface_count() == 1 and rig.belt.mesh.get_surface_count() == 1,
			"one surface apiece")
	_check(rig.find_children("*", "CollisionObject3D", true, false).is_empty()
			and not man._visuals.has(rig.wood), "no blockers or sight probes")
	Stealth.noise_emitted.connect(_heard)
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	var before: Image
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		_shot(i)
		_measure(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif record and Prints.has(i):
			await _frames(3)
			_still(Prints[i])
			if i in [281, 390, 512]:
				before = get_viewport().get_texture().get_image()
			if i in [328, 442, 584]:
				_compare(before, Prints[i])
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	Stealth.noise_emitted.disconnect(_heard)
	_checks()
	await get_tree().create_timer(2.85, true, false, true).timeout
	scene.queue_free()
	for i in 5:
		await get_tree().physics_frame
	await get_tree().create_timer(0.52, true, false, true).timeout
	_check(not is_instance_valid(man) and not is_instance_valid(rig), "both meshes leave with the guard")
	print("FIELD GEAR failures ", failures)
	get_tree().quit(1 if failures else 0)


func _heard(_at: Vector3, _loudness: float, _who: Node) -> void:
	_noise += 1


func _fear(on: bool) -> void:
	man.grotesque = 1.0 if on else 0.0
	man._update_visual_params()
	Perception.set_act(0.38, 1.0 if on else 0.0)
	man.get_node("Chthonic")._sync_visibility()


func _camera(eye: Vector3, at: Vector3, degrees: float, energy := 1.44) -> void:
	var turn := man.global_transform
	boy.camera.global_position = turn * eye
	boy.camera.look_at(turn * at)
	boy.camera.fov = degrees
	_key.global_position = turn * Vector3(0.9, 2.45, -1.78)
	_key.light_energy = energy
	_edge.global_position = turn * Vector3(-1.36, 1.96, 0.82)
	_edge.light_energy = 1.65


func _shot(i: int) -> void:
	if i < 95 or (i >= 179 and i < 243) or (i >= 514 and i < 602):
		man.position.z -= man.walk_speed * DT
	if i == 403:
		man.state = Enemy.State.SUSPICIOUS
	if i == 419:
		man.state = Enemy.State.ALERT
	if i == 505:
		_fear(true)
	if i == 605:
		man.state = Enemy.State.SEARCH
	if i == 621:
		_fear(false)
	if i == 635:
		man.stand_down()
	if i >= 288 and i <= 376:
		var strength := smoothstep(288, 312, i) * (1.0 - smoothstep(340, 367, i))
		man.gait.signal_hand(&"halt", strength)
	var look := smoothstep(279, 313, i) * (1.0 - smoothstep(338, 375, i))
	man.gait.look_towards(0.48 * look, -0.07 * look)
	man.gait._physics_process(DT)
	man.get_node("Chthonic")._physics_process(DT)
	if i < 95:
		_camera(Vector3(-1.66 + 0.014 * i, 1.27, -2.52), Vector3(0.0, 0.96, 0), 43)
	elif i < 179:
		var pan := smoothstep(95, 179, i)
		_camera(Vector3(0.38 - 0.53 * pan, 1.31, -1.02),
				Vector3(0.153 - 0.337 * pan, 1.12 + 0.115 * pan, -0.29), 32, 1.12)
	elif i < 279:
		_camera(Vector3(0.87 - 0.004 * (i - 179), 0.78, -1.21),
				Vector3(0.03, 1.045, -0.27), 32, 1.32)
	elif i < 379:
		_camera(Vector3(0.496, 1.47, -1.96), Vector3(0.081, 1.29, -0.08), 39)
	elif i < 505:
		_camera(Vector3(0.10 + 0.008 * (i - 379), 1.49, -1.84),
				Vector3(-0.02, 1.32, -0.157), 37)
	elif i < 621:
		_camera(Vector3(0.97 - 0.012 * (i - 505), 1.39, -3.48), Vector3(0.02, 1.39, -0.12), 47, 1.08)
	else:
		_camera(Vector3(0.53 + 0.004 * (i - 621), 1.48, -1.78),
				Vector3(0.0, 1.26, -0.115), 41)


func _measure(i: int) -> void:
	var visible_skin := man.get_node("Chthonic").visible as bool
	_held = _held or visible_skin and rig.visible and rig.belt.get_instance_shader_parameter(&"feared")
	if i >= 190 and i <= 248:
		_slack = maxf(_slack, absf(rig.sway))
	if i == 278:
		_settled = absf(rig.sway)
	if i == 281:
		_low = rig.position.y
	if i == 442:
		_high = rig.position.y
	if i == 328:
		_signed = man.gait.hand_pose.w == 1.0 and rig.position.y < _low - 0.04
	if visible_skin:
		return
	for k in 2:
		if k == 1 and man.gait.hand_pose.w != 0.0:
			continue
		var sleeve := man.visual.get_node("ArmL" if k == 0 else "ArmR") as MeshInstance3D
		var joint: Variant = sleeve.get_instance_shader_parameter(&"joint")
		var grasp: Variant = sleeve.get_instance_shader_parameter(&"grasp")
		if not joint is Vector4 or not grasp is Vector4:
			continue
		var hand := sleeve.transform * Vector3(joint.y, joint.z, joint.w)
		var desired := rig.transform * (Carry.FORE if k == 0 else Vector3.ZERO)
		_gap[k] = maxf(_gap[k], (man.visual.transform * hand).distance_to(desired))
		var wrist := sleeve.transform * (Stride.ELBOW + (Stride.WRIST - Stride.ELBOW).rotated(Vector3.RIGHT, joint.x))
		var cuff := (man.visual.transform * wrist).distance_to(desired)
		_cuff[k] = maxf(_cuff[k], cuff)
		if i == 374 and k == 1:
			_was_held = grasp.y == 1.0


func _checks() -> void:
	print("CONTACT ", _gap, " wrist ", _cuff, " sway ", _slack, " to ", _settled, " rise ", _high - _low)
	_check(_high > _low + 0.16 and rig.readiness == 0.0, "raise for alert, lower on stand down")
	_check(_slack > 0.065 and _settled < _slack * 0.14, "sling lags the walk and settles")
	_check(_signed and _was_held, "the right hand signals then returns to the grip")
	_check(_held and not rig.belt.get_instance_shader_parameter(&"feared"), "one prop switches back with both forms")
	_check(_noise == 0 and man.suspicion == 0.0 and man.gait.steps > 6, "ordinary footfalls without player noise")
	_check(_gap.length() < 0.001 and _cuff.length() < 0.132, "both contacts follow the wood with wrists in reach")
	var origin := man.global_transform
	var footfalls := man.gait.steps
	var task := man.state
	var point := man._route_idx
	var arm := man.visual.get_node("ArmL") as Node3D
	var band := man.visual.get_node("Armband") as Node3D
	_check(arm.transform.translated_local(Vector3.UP * 0.16).is_equal_approx(band.transform),
			"armband stays on the supporting sleeve")
	GameState.settings["reduce_motion"] = true
	man.gait._physics_process(DT)
	var start := rig.transform
	for i in 60:
		man.gait._physics_process(DT)
	_check(rig.sway == 0.0 and rig.transform.is_equal_approx(start), "still grip in reduced motion")
	_check(man.global_transform == origin and man.gait.steps == footfalls and man.state == task
			and man._route_idx == point, "no travel, no turn, no changes to the task")
	GameState.settings["reduce_motion"] = false
	man.gait.signal_hand(&"seek", 1.0)
	man.gait.signal_hand(&"", 0.0)
	_check(rig.transform.is_equal_approx(start) or absf(rig.position.y - start.origin.y) < 0.01,
			"the handler can cancel a gesture without waiting for a step")
	man.position.z += 9.0
	man.gait._physics_process(DT)
	_check(rig.sway == 0.0 and man.gait.steps == footfalls, "teleport resets inertia")


func _compare(before: Image, label: String) -> void:
	var after := get_viewport().get_texture().get_image()
	var changed := 0
	var samples := 0
	for y in range(int(after.get_height() * 0.21), int(after.get_height() * 0.84), 4):
		for x in range(int(after.get_width() * 0.24), int(after.get_width() * 0.76), 4):
			if absf(after.get_pixel(x, y).r - before.get_pixel(x, y).r) > 0.12:
				changed += 1
			samples += 1
	_check(changed > samples * 0.024, "visible movement " + label)
