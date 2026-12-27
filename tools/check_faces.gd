extends "res://tools/check_field_gear.gd"
## Rehearse camera angles and feed the same sound and sight samples used by
## PatrolAttention. The level, mesh, physics gait and materials are live.
const Frames := {
	2:"walk", 41:"slow", 74:"rest", 96:"close",
	110:"open", 141:"closing", 149:"shut", 155:"part", 171:"awake", 201:"gaze",
	217:"breath", 244:"nose", 272:"lip", 307:"chin",
	319:"still", 335:"lead", 341:"turn", 381:"listen", 410:"return",
	425:"watch", 448:"notice", 451:"lift", 471:"fixed", 496:"search", 524:"brow",
	536:"mouth", 559:"clench", 600:"held", 621:"jaw", 637:"alert", 672:"release", 711:"post"
}
var face: Gait.PatrolExpression
var head: MeshInstance3D
var _trend := Vector2.ZERO
var _lids := 0.0
var _twitch := 0.0
var _lock := 0.0
var _raised := 0.0
var _jaw := 0.0
var _brow := 0.0
var _ahead := 0.0


func _run() -> void:
	await _prepare()
	face = man.gait.expression
	head = man.visual.get_node("Head")
	_check(face and face._head == head, "only the head receives the expression")
	_check(scene.get_node("OfficeScene/Investigator").gait.expression == null, "interview shell stays separate")
	_check(head.mesh.get_surface_count() == 1, "one cached head surface")
	_check_seams()
	_check_clocks()
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	Stealth.noise_emitted.connect(_heard)
	var before: Image
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 720:
		_portrait(i)
		_observe_face(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif record and Frames.has(i):
			await _frames(3)
			_still(Frames[i])
			if i in [110, 425, 536]:
				before = get_viewport().get_texture().get_image()
			if i in [149, 524, 600]:
				_region(before, Frames[i])
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	Stealth.noise_emitted.disconnect(_heard)
	_check_recovery()
	await get_tree().create_timer(2.85, true, false, true).timeout
	scene.queue_free()
	# In a headless run the whole take lands on the same mixer tick.
	# Let the audio driver release its remaining references after exit.
	await get_tree().create_timer(0.52 if record else 3.2, true, false, true).timeout
	_check(not is_instance_valid(head), "the mesh instance leaves with the actor")
	print("FACES failures ", failures)
	get_tree().quit(1 if failures else 0)


func _portrait(i: int) -> void:
	var dt := DT
	if i < 51:
		man.position.z -= man.walk_speed * dt * (1.0 - smoothstep(25.0, 51.0, i))
	if i == 99:
		# Time only the onset for this close-up. The gait drives the whole blink.
		face._next = 0.20
		face._duration = 0.0
	if i >= 99 and i < 210:
		dt *= 1.0 / 6.0
	if i == 311:
		face._next = 3.2
		face._duration = 0.0
	if i >= 325 and i < 390:
		dt *= 0.25
	if i == 335:
		var step := man.global_transform * Vector3(-2.98, 0.0, -4.65)
		man._attention.hear(step, false, false)
		Sfx.play_at("floor_creak", step)
	if i >= 325 and i < 422:
		man._attention.tick(dt)
		man._attention.pose(man)
	if i == 422:
		man.stand_down()
	if i >= 438 and i < 497:
		dt *= 0.25
	if i >= 438 and i < 631:
		man._attention.sight(man.global_transform * Vector3(0, man.eye_height, -3.2))
		man._attention.pose(man)
		man.suspicion = smoothstep(469, 586, i)
		if man.suspicion >= Enemy.SUSPICIOUS_AT:
			man.state = Enemy.State.SUSPICIOUS
		if i >= 586:
			man.state = Enemy.State.ALERT
	if i == 631:
		man.stand_down()
		Sfx.play_at("enemy_settle", man.global_position + Vector3.UP)
	man.gait._physics_process(dt)
	man.get_node("Chthonic")._physics_process(dt)
	_framing(i)


func _framing(i: int) -> void:
	var pivot := man.to_local(head.global_position)
	var center := Vector3(0, pivot.y, pivot.z)
	var at := center + Vector3(0, 0.004, -0.07)
	var eye := center + Vector3(0.079, 0.008, -0.615)
	var lens := 29.0
	if i < 99:
		var pan := smoothstep(0, 104, i)
		eye = center + Vector3(-0.91 + 0.67*pan, -0.14 + 0.112*pan, -1.58 + 0.87*pan)
		at += Vector3(0, -0.26 + 0.26*pan, 0)
		lens = 36.0 - 8.0*pan
	elif i < 210:
		eye = center + Vector3(0.024, 0.014, -0.451)
		at = center + Vector3(0, 0.026, -0.099)
		lens = 17.8
	elif i < 311:
		var pan := smoothstep(210, 311, i)
		eye = center + Vector3(0.42 - 0.20*pan, -0.026, -0.346 - 0.184*pan)
		at = center + Vector3(0.014, -0.027, -0.096)
		lens = 18.5
	elif i < 422:
		eye = center + Vector3(-0.17, 0.018, -0.61)
		at.x -= 0.016
		lens = 26
	elif i < 532:
		eye = center + Vector3(-0.024, 0.017, -0.475)
		at = center + Vector3(0, 0.028, -0.098)
		lens = 20.0
	elif i < 625:
		eye = center + Vector3(-0.343, -0.029, -0.438)
		at = center + Vector3(-0.017, -0.032, -0.08)
		lens = 21
	else:
		var pan := smoothstep(625, 730, i)
		eye = center + Vector3(0.254 + pan * 0.49, -0.024 - 0.12*pan, -0.614 - 0.94*pan)
		at.y -= 0.23 * pan
		lens = 28.0 + 8.0 * pan
	_camera(eye, at, lens, 0.97)
	_key.light_size = 0.16
	_key.global_position = man.global_transform * Vector3(1.46, 2.08, -1.41)
	_edge.light_size = 0.22
	_edge.global_position = man.global_transform * Vector3(-1.16, 1.97, 0.22)
	_edge.light_energy = 0.76


func _check_seams() -> void:
	const Portrait := preload("res://src/rendering/portrait.gd")
	var columns := 2 * (Portrait.Carving.eye_steps96(man.kind, false) + 1)
	var arrays := head.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var travel: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var zones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var closed := {}
	var rows := {}
	var count := 0
	var gap := 0.0
	for i in vertices.size():
		if zones[i].b < 0.68:
			continue
		var point := vertices[i]
		var seam := Vector2(point.y, point.z) + travel[i]
		if closed.has(point.x):
			gap = maxf(gap, seam.distance_to(closed[point.x]))
		else:
			closed[point.x] = seam
			rows[point.x] = 0
		rows[point.x] += 1
		count += 1
	print("SEAM ", count, " vertices ", closed.size(), " columns gap ", gap)
	var complete := closed.size() == columns
	for n in rows.values():
		complete = complete and n == Portrait.Carving.WET_ROWS93
	_check(complete and gap < 0.00001, "both lid margins meet along the entire almond")


func _check_clocks() -> void:
	var peer: Enemy = scene.get_node("YardGuard")
	var other := peer.gait.expression
	_check(other and other != face and other._head != head and other._head.mesh == head.mesh,
			"independent clocks on the same cached mesh")
	var first := -1
	var second := -1
	var blinks := 0
	var frames := 0
	var shut := false
	for i in 840:
		face.advance(DT, man, Vector2.ZERO, Vector2.ZERO, 0.0, false)
		other.advance(DT, peer, Vector2.ZERO, Vector2.ZERO, 0.0, false)
		if other.eyes.z > 0.9 and second < 0:
			second = i
		if face.eyes.z > 0.9 and not shut:
			shut = true
			blinks += 1
			if first < 0:
				first = i
		if face.eyes.z > 0.05:
			frames += 1
		else:
			shut = false
	print("BLINK first ", first, " other ", second, " cycles ", blinks, " frames ", frames)
	_check(first >= 0 and second >= 0 and first != second, "asynchronous full blinks")
	_check(blinks >= 4 and blinks <= 13 and frames >= 4*blinks and frames <= 8*blinks,
			"brief closures with long open intervals")
	face.advance(DT, man, Vector2.ZERO, Vector2.ZERO, 0.0, true)
	other.advance(DT, peer, Vector2.ZERO, Vector2.ZERO, 0.0, true)


func _observe_face(i: int) -> void:
	if Frames.has(i):
		print("FACE ", i, " ", face.eyes, " ", face.effort, " turn ", man.gait.look_angles())
	if i < 311:
		_trend.x = minf(_trend.x, face.effort.z)
		_trend.y = maxf(_trend.y, face.effort.z)
		_lids = maxf(_lids, face.eyes.z)
		_twitch = maxf(_twitch, absf(face.eyes.x))
	if i == 341:
		_ahead = -face.eyes.x
		_check(man.gait.look_angles().x > 0 and man.gait.look_angles().x < 0.31 and _ahead > 3.8,
				"eyes lead a left turn before the neck finishes")
	if i == 381:
		_check(man.gait.look_angles().x > 0.51 and absf(face.eyes.x) < _ahead, "lead eases as the head catches up")
	if i == 421:
		_check(_raised == 0.0 and man.suspicion == 0.0, "a sound alone is not a sighting")
	if i >= 438 and i <= 481:
		_lock = maxf(_lock, face.eyes.z)
	_raised = maxf(_raised, face.eyes.w)
	_brow = maxf(_brow, face.effort.x)
	_jaw = maxf(_jaw, face.effort.y)


func _check_recovery() -> void:
	_check(_trend.x < -0.98 and _trend.y > 0.98 and _twitch > 0.45, "breathing and held glances on duty")
	_check(_lids > 0.999 and _raised > 0.99 and _lock == 0.0, "complete closure and clear first sight")
	_check(_brow > 0.99 and _jaw > 0.99 and face.effort.x < 0.002 and face.effort.y < 0.002,
			"brow and jaw engage and ease independently")
	_check(_noise == 0 and man.suspicion == 0.0, "no player noise or lingering suspicion")
	_check(head.get_instance_shader_parameter(&"eyes") == face.eyes and
			head.get_instance_shader_parameter(&"effort") == face.effort, "shader poses match this guard")
	GameState.settings["reduce_motion"] = true
	man.gait._physics_process(DT)
	_check(face.eyes == Vector4.ZERO and face.effort == Vector4.ZERO, "reduced motion resets immediately")
	GameState.settings["reduce_motion"] = false
	man.gait._physics_process(DT)
	_check(face.effort.w == 1.0, "resume from open eyes")
	man.position.z += 6.0
	man.gait._physics_process(DT)
	_check(face.eyes == Vector4.ZERO and face.effort == Vector4.ZERO, "no expression carried across a teleport")
	man.gait._physics_process(DT)
	man.passive = true
	man.gait._physics_process(DT)
	_check(face.effort == Vector4.ZERO, "passive actor hands back the face")


func _region(before: Image, label: String) -> void:
	var after := get_viewport().get_texture().get_image()
	var changed := 0
	var total := 0
	for y in range(int(after.get_height()*0.30), int(after.get_height()*0.72), 2):
		for x in range(int(after.get_width()*0.16), int(after.get_width()*0.84), 2):
			if absf(before.get_pixel(x,y).get_luminance() - after.get_pixel(x,y).get_luminance()) > 0.07:
				changed += 1
			total += 1
	print("REGION ", label, " ", float(changed)/total)
	_check(changed > 0.008 * total, "visible movement " + label)
