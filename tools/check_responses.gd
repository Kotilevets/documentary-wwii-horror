extends "res://tools/check_patrol_rain.gd"
## Village fixtures, footprints and the same contact events as an ordinary
## round. The camera, route, gesture cue and slow motion are for the reel.
const FRAME := 1.0 / 30.0
const EDGE := Vector3(-8, 0, -23)
const ROAD_YAW := 0.50
const STILLS := {
	21:"edge", 47:"bend", 66:"spring", 105:"rest",
	149:"heel", 175:"splash", 189:"drops", 293:"trail", 369:"tread",
	424:"floor", 456:"weight", 492:"leave", 552:"glass",
	579:"profile", 623:"palm", 700:"clear",
}
var _brush: Node3D
var _boards: Node
var _window: Node3D
var _police: Enemy
var _creaks: Array[Vector3] = []
var _recording := false
var _index := 0
var _peak := 0.0
var _splash_seen := false
var _road_start: Vector3
var _tread: Vector3
var _shade_peak := 0.0


func _mount() -> void:
	if _brush:
		return
	_brush = _scene.get_node("PatrolBrush")
	_boards = _scene.get_node("PatrolBoards")
	_window = _scene.get_node("WindowShade")
	_police = _scene.get_node("Polizei")
	_brush.set_physics_process(false)
	_boards.set_physics_process(false)
	_window.set_process(false)
	boy.breath.set_physics_process(false)
	_police.process_mode = Node.PROCESS_MODE_INHERIT
	_police.set_physics_process(false)
	_police.gait.set_physics_process(false)
	_police.stand_down()
	for actor: Enemy in [man, _police]:
		actor.grotesque = 0.0
		actor._update_visual_params()
		actor.get_node("Chthonic").set_physics_process(false)
		actor.get_node("Chthonic")._sync_visibility()
	Sfx.played.connect(_heard)


func _heard(id: String, source: AudioStreamPlayer3D) -> void:
	if id == "floor_creak" and source.get_parent() == _boards:
		_creaks.append(source.global_position)
		if _recording:
			print("Board at ", _index, " ", source.global_position)


func _place(actor: Enemy, at: Vector3, yaw: float) -> void:
	dog.hide()
	man.visible = actor == man
	_police.visible = actor == _police
	actor.position = at
	actor.rotation.y = yaw
	actor.gait._phase = 0.0
	actor.gait._has_last = false
	actor.gait.speed = 0.0
	actor.gait.swing = 0.0
	actor.gait.signal_hand(&"", 0.0)
	actor.gait._pose(Gait.HUMAN)
	actor.gait._physics_process(FRAME)


func _light(at: Vector3, power: float) -> void:
	fill.visible = power > 0.0
	fill.position = at
	fill.light_energy = power


func _road() -> void:
	_place(man, Vector3.ZERO, ROAD_YAW)
	man.gait._phase = 1.0
	man.gait.speed = man.gait.walk_speed
	man.gait.swing = Gait.HUMAN.swing[0]
	var hit := Vector3(POOL.x, 0.0, POOL.y)
	var path := -man.global_basis.z
	var step: float = Gait.HUMAN.stride[0]
	_tread = hit + path * 2.0 * step
	_road_start = hit - man.gait.boot_contact(Vector3.ZERO) - path * (34 * FRAME * man.gait.walk_speed / 8.0)
	man.position = _road_start
	man.gait._last = _road_start
	man.gait._phase = 1.0001 - 34 * FRAME * man.gait.walk_speed / (8.0 * step)
	_light(hit + Vector3(1.54, 2.76, -1.42), 1.3)


func _shot(i: int) -> void:
	_index = i
	var dt := FRAME
	if i < 120:
		if i == 0:
			_place(_police, EDGE + Vector3.LEFT * 1.83, -PI * 0.5)
			_light(EDGE + Vector3(-1.6, 2.86, 0.52), 2.9)
		var eye := EDGE + Vector3(-1.36 + i * 0.004, 1.17, -2.29)
		_aim(["", eye, EDGE + Vector3(0, 0.94, -0.37), 41.0])
		_police.position.x += 1.2 * dt
		_police.gait._physics_process(dt)
	elif i < 405:
		if i == 120:
			_road()
		var hit := Vector3(POOL.x, 0.0, POOL.y)
		if i < 240:
			dt /= 8.0
			var turn := float(i - 120) / 119.0
			_aim(["", hit + Vector3(0.45 - 0.15 * turn, 0.23, -0.68), hit + Vector3.UP * 0.11, 37.0])
		elif i < 330:
			dt /= 2.0
			var centre := hit.lerp(_tread, float(i - 240) / 90.0)
			_aim(["", centre + Vector3(1.16, 0.89, -0.36), centre + Vector3.UP * 0.13, 46.0])
		else:
			var pan := float(i - 330) / 75.0
			_aim(["", _tread + Vector3(0.35 - pan * 0.14, 0.41, 0.18), _tread, 41.0])
		if i != 120:
			man.position -= man.global_basis.z * (man.gait.walk_speed * dt)
			man.gait._physics_process(dt)
		_splash_seen = _splash_seen or steps._hits[3].w > 0.5
	elif i < 525:
		if i == 405:
			_place(man, Vector3(0.55, 0.0, 7.45), 0.0)
			_light(Vector3(-0.49, 1.58, 5.63), 0.52)
		_aim(["", Vector3(-0.48, 0.24, 5.36), Vector3(0.53, 0.23, maxf(4.37, man.position.z - 0.12)), 47.0])
		man.position.z = maxf(4.32, man.position.z - 1.30 * dt)
		man.gait._physics_process(dt)
	else:
		if i == 525:
			_place(man, Vector3(-0.49, 0.01, 1.5), PI / 2.0)
			fill.hide()
		_aim(["", Vector3(0.25, 1.49, 5.25), Vector3(-0.28, 1.35, 8.26), 36.0])
		man.position.x = -1.98 + maxf(0, 574 - i) * 0.0304 - maxf(0, i - 657) * 0.033
		var face := smoothstep(573, 601, i) * (1.0 - smoothstep(637, 660, i))
		man.rotation.y = lerpf(PI / 2.0, 2.16, face)
		var signal_up := smoothstep(596, 614, i) * (1.0 - smoothstep(632, 650, i))
		man.gait.signal_hand(&"halt", signal_up)
		man.gait._physics_process(dt)
	_field._process(dt)
	_boards._physics_process(dt)
	_brush.advance(dt)
	_window._process(dt)
	_peak = maxf(_peak, _brush.offsets[0].length())
	_shade_peak = maxf(_shade_peak, _window._strength.x)


func _views() -> void:
	await _record(true)


func _film() -> void:
	await _record(false)


func _record(stills: bool) -> void:
	_mount()
	_reset()
	_recording = true
	print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		_shot(i)
		if not stills:
			await RenderingServer.frame_post_draw
		elif STILLS.has(i):
			await _frames(3)
			_still(STILLS[i])
	print("TAKE END ", Engine.get_frames_drawn())
	_recording = false
	print("REEL bend ", _peak, " shade ", _shade_peak, " creaks ", _creaks.size())
	_check(_peak > 0.10 and _shade_peak > 0.68, "contact with the brush and passage outside the window")
	_check(_splash_seen and _creaks.size() == 2, "one road splash and two distinct creaking boards")


func _checks() -> void:
	_mount()
	_reset()
	_creaks.clear()
	_boards._physics_process(3.0)
	var total := [0]
	var heard := func(_at: Vector3, _power: float, _from: Node) -> void: total[0] += 1
	Stealth.noise_emitted.connect(heard)
	var before: int = trail._seq
	var scent := Stealth.scent_trail.size()
	_peak = 0.0
	for i in 120:
		_shot(i)
	_check(_peak > 0.1 and _peak < 0.45, "a passing coat bends the tip beside the forest patrol")
	for i in 60:
		_brush.advance(FRAME)
	_check(_brush.offsets[0].length() < 0.002, "the shoot settles when the guard leaves")
	_place(man, EDGE + Vector3.BACK, 0)
	dog.position = EDGE
	dog.show()
	for i in 15:
		_brush.advance(FRAME)
	_check(_brush.offsets[0] == Vector2.ZERO, "a distant coat and a low dog leave the branch still")
	man.position = EDGE
	_brush.advance(0.13)
	_check(_brush.offsets[0].length() > 0.08, "a second human on the same path also moves it")
	GameState.settings["reduce_motion"] = true
	_brush._refresh()
	_brush.advance(0.12)
	_check(_brush.visible and _brush.offsets[0] == Vector2.ZERO, "reduced motion keeps a static sapling")
	GameState.settings["reduce_motion"] = false
	_brush._refresh()
	_brush.set_physics_process(false)
	_check(_brush.find_children("*", "CollisionObject3D", true, false).is_empty(), "foliage cannot block a patrol")
	_check_water()
	_check_boards()
	_check_window()
	_check(before == trail._seq and scent == Stealth.scent_trail.size() and total[0] == 0,
			"environment effects supply no player clue, hearing event or scent")
	Stealth.noise_emitted.disconnect(heard)
	Sfx.played.disconnect(_heard)
	GameState.settings["scenery"] = false
	_brush._refresh()
	_window._refresh()
	_check(not _brush.visible and not _window.visible, "scenery off removes leaves and projection")
	GameState.settings["scenery"] = true
	await get_tree().physics_frame


func _check_water() -> void:
	_reset()
	var k: int = patrol._actors.find(man)
	var other: int = patrol._actors.find(_police)
	_land(man, POOL)
	var carried: Vector2 = patrol._soles[k]
	_check(carried == Vector2(0, 1) and patrol._soles[other] == Vector2.ZERO,
			"only the right boot of the guard who stepped in water is loaded")
	_check(steps._hits[3].w > 0.5 and steps._sprays[3].visible and patrol.batch.visible_instance_count == 0,
			"open water throws spray without a print")
	_check(steps._sprays[3].mesh.get_faces().size() > steps._sprays[0].mesh.get_faces().size(),
			"only patrol slots carry the additional strips")
	man.gait._phase = 2.0
	man.position += Vector3(MUD.x - POOL.x + 0.2, 0.0, MUD.y - POOL.y)
	man.gait._footfall(man.position, 0.0)
	_check(patrol._soles[k] == carried and patrol.batch.visible_instance_count == 1,
			"the other boot leaves dry mud without using the water")
	_land(man, MUD)
	_check(is_equal_approx(patrol._soles[k].y, 0.32), "a wet imprint drains most of the retained water")
	if DisplayServer.get_name() != "headless":
		var dry: Color = patrol.batch.get_instance_color(0)
		var wet: Color = patrol.batch.get_instance_color(1)
		_check(dry.r == 0.0 and wet.r > 0.96, "separate water loads reach the instanced shader")
	steps.advance(3.0, 0.0, 0.95, Vector2.ZERO)
	_check(patrol._soles[k] == Vector2.ZERO and not steps._sprays[3].visible,
			"standing drains a sole and the falling sheet disappears")
	_land(man, POOL)
	_weather.configure(false, false, 1)
	_check(patrol._soles[k] == Vector2.ZERO and patrol.batch.visible_instance_count == 0,
			"disabling scenery clears residue on both boots")
	_weather.configure(true, true, 1)


func _check_boards() -> void:
	_place(man, Vector3(0.55, 0, 6.75), 0.0)
	boy.position = Vector3(0, 0.03, 5)
	_boards._physics_process(3.0)
	man.gait._footfall(man.position, 0.0)
	_check(_creaks.size() == 1 and absf(_creaks[0].z - 6.345) < 0.06,
			"a loaded board sounds at the boot, forward of the man's centre")
	_place(_police, man.position, 0.0)
	_police.gait._footfall(_police.position, 0.0)
	_boards._physics_process(1.2)
	_police.gait._footfall(_police.position, 0.0)
	_check(_creaks.size() == 1, "two men on the same board share its recovery time")
	_boards._physics_process(3.0)
	for pos: Vector3 in [Vector3(0.55, 0, 7.21), Vector3(-0.6, 0, 5.6), Vector3(-2.65, 0, 6.75)]:
		_police.position = pos
		_police.gait._footfall(pos, 0.0)
	_check(_creaks.size() == 1, "a sound row, the hatch cutout and the fixed end stay quiet")
	_police.position = man.position
	_police.gait._footfall(man.position, 0.0)
	_check(_creaks.size() == 2, "the loose plank gives again after release")
	_creaks.clear()
	_boards._physics_process(3.0)
	for i in range(405, 525):
		_shot(i)
	_check(_creaks.size() == 2 and _creaks[0].z - _creaks[1].z > 1.28,
			"two different loose planks sound along an actual walk")


func _check_window() -> void:
	_shade_peak = 0.0
	for i in range(525, 624):
		_shot(i)
	_check(_shade_peak > 0.77 and _window._strength.x > 0.7,
			"the guard crosses the opening in front of the north wall")
	if DisplayServer.get_name() != "headless":
		var raised: Vector4 = _window._base.get_instance_shader_parameter(&"sleeve_north")
		for i in range(624, 654):
			_shot(i)
		var lower: Vector4 = _window._base.get_instance_shader_parameter(&"sleeve_north")
		print("Projected sleeve ", raised, " lowered ", lower)
		_check(raised.w > 0.05 and raised.w - lower.w > 0.6, "the glove rises and falls in the projected silhouette")
	man.hide()
	_window._process(FRAME)
	_check(_window._strength == Vector2.ZERO, "no shadow is left behind a hidden patrol")
	man.show()
	Perception.push_suppression()
	_check(not _window.visible and _brush.offsets[0] == Vector2.ZERO, "suppression clears projected motion")
	Perception.pop_suppression()
	_window.set_process(false)
	for i in range(654, 720):
		_shot(i)
	_check(_window._strength.x == 0.0, "the final pane clears on departure")
