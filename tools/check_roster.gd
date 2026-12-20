extends "res://tools/check_field_gear.gd"
## Compare the authored casts on the same patch of ground. Act III provides
## the working camera, environment, mixer, and one living patrol for reference.
const Roster := preload("res://src/rendering/patrol_roster.gd")
const Soldier := preload("res://src/ai/enemy.tscn")
const MARK := Vector3(1.48, 0, -80.25)
var company: Dictionary[StringName, Enemy] = {}
var companion: Enemy


func _run() -> void:
	await _prepare()
	var original := man
	original.hide()
	for act in 3:
		_collect(act)
	_check(company.size() == Roster.CAST.size() and company.size() == 13,
			"13 permanent assignments across all three acts")
	if not failures:
		_verify_cast(original)
		_key.light_size = 0.16
		_edge.light_size = 0.22
		var record := not Engine.get_write_movie_path().is_empty()
		if record and OS.get_cmdline_user_args().has("--stills"):
			await _album()
		if record and OS.get_cmdline_user_args().has("--roll"):
			print("TAKE START ", Engine.get_frames_drawn())
			for i in 720:
				_direct(i)
				await RenderingServer.frame_post_draw
			print("TAKE END ", Engine.get_frames_drawn())
		_compare_walks()
	await get_tree().create_timer(2.85, true, false, true).timeout
	scene.queue_free()
	await get_tree().create_timer(0.66 if not Engine.get_write_movie_path().is_empty() else 3.2, true, false, true).timeout
	_check(not is_instance_valid(original), "cast leaves with the level")
	print("ROSTER failures ", failures)
	get_tree().quit(1 if failures else 0)


func _collect(act: int) -> void:
	var root := (load(str(GameState.ACTS[act].scene)) as PackedScene).instantiate()
	var found := 0
	for node in root.find_children("*", "CharacterBody3D", true, false):
		var source := node as Enemy
		if not source or source.passive or source._gait_body() != Gait.Body.HUMAN:
			continue
		var id := source.portrait_id
		var valid := Roster.CAST.has(id) and not company.has(id)
		_check(valid, "unique actor in act %d, %s" % [act+1, source.name])
		if not valid:
			continue
		# Copy the wardrobe only. Keep the original route, AI and light
		# out of the studio. The production Enemy still constructs the rig.
		var guard := Soldier.instantiate() as Enemy
		guard.name = "Portrait_" + String(id)
		guard.kind = source.kind
		guard.portrait_id = id
		guard.carries_rifle = source.carries_rifle
		guard.has_armband = source.has_armband
		guard.position = MARK
		guard.grotesque = 0.0
		scene.add_child(guard)
		guard.set_physics_process(false)
		guard.gait.set_physics_process(false)
		guard.get_node("Chthonic").set_physics_process(false)
		guard.hide()
		guard.gait._physics_process(DT)
		company[id] = guard
		found += 1
	_check(found == [3,4,6][act], "act %d roster complete" % (act+1))
	root.free()


func _verify_cast(original: Enemy) -> void:
	var materials := {}
	var controls := {}
	var shapes := {}
	var role_meshes := {}
	for id in company:
		var actor := company[id]
		var profile: Array = Roster.CAST[id]
		var head := actor.visual.get_node("Head") as MeshInstance3D
		var skin := head.material_override as ShaderMaterial
		var mark: Vector4 = profile[Roster.SCAR] if profile.size() > Roster.SCAR else Vector4.ZERO
		var good: bool = skin.get_shader_parameter(&"physique") == profile[Roster.PHYSIQUE] \
				and skin.get_shader_parameter(&"features") == profile[Roster.FEATURES] \
				and skin.get_shader_parameter(&"grooming") == profile[Roster.GROOMING] \
				and skin.get_shader_parameter(&"scar") == mark
		var manner := actor.gait._patrol.manner
		_check(good and manner == profile[Roster.MANNER] and head.mesh.get_surface_count() == 1
				and head.mesh == role_meshes.get(actor.kind, head.mesh), "portrait, motion and shared mesh " + String(id))
		materials[skin] = true
		shapes[profile[Roster.PHYSIQUE]] = true
		controls[manner] = true
		role_meshes[actor.kind] = head.mesh
	_check(materials.size() == 13 and controls.size() == 13 and shapes.size() == 13 and role_meshes.size() == 3,
			"independent appearances on the three original head meshes")
	var a: ShaderMaterial = original.visual.get_node("Head").material_override
	var b: ShaderMaterial = company[&"street_patrol"].visual.get_node("Head").material_override
	_check(a != b and a.get_shader_parameter(&"physique") == b.get_shader_parameter(&"physique")
			and original.gait._patrol.manner == company[&"street_patrol"].gait._patrol.manner,
			"restaging a soldier keeps the original character")
	var office: ShaderMaterial = scene.get_node("OfficeScene/Investigator/Visual/Head").material_override
	_check(not materials.has(office) and not scene.get_node("OfficeScene/Investigator").portrait_id,
			"the interview stays outside the roster")


func _take(id: StringName, bare := false) -> void:
	for actor in company.values():
		actor.hide()
	man = company[id]
	man.position = MARK
	man.rotation.y = 0.0
	man._apply_kind()
	man.stand_down()
	man.show()
	man.gait._physics_process(DT)
	man.gait.expression._next = 1.33
	if bare:
		for piece in ["Helmet", "Cap", "PlasterMask"]:
			man.visual.get_node(piece).hide()


func _light(energy := 1.12) -> void:
	_key.global_position = man.global_transform * Vector3(1.46, 2.08, -1.41)
	_key.light_energy = energy
	_edge.global_position = man.global_transform * Vector3(-1.16, 1.97, 0.22)
	_edge.light_energy = 0.92


func _album() -> void:
	var first: Image
	for id in company:
		for angle in ["duty", "turn", "bare"]:
			_take(id, angle == "bare")
			var side := 0.0
			if angle == "turn":
				var scar: Vector4 = man.visual.get_node("Head").material_override.get_shader_parameter(&"scar")
				side = -0.75 if scar.x < 0 else 0.75
			var focus := Vector3(0, 1.646, -0.044)
			_camera(focus + Vector3(sin(side)*0.72, 0.014, -cos(side)*0.72), focus, 31)
			_light()
			await _frames(3)
			_still(String(id) + "_" + angle)
			if angle == "bare":
				if not first:
					first = get_viewport().get_texture().get_image()
				else:
					_compare(first, String(id))
		man._apply_kind()
	man.hide()


func _compare_walks() -> void:
	var a := company[&"sentry_left"]
	var b := company[&"yard_guard"]
	var start_a := a.gait.steps
	var start_b := b.gait.steps
	for guard in [a,b]:
		guard.stand_down()
		guard.position = MARK + Vector3.RIGHT * 4.0
		guard.gait._physics_process(DT)
		guard.gait._phase = 0.0
		guard.gait._patrol._breath = 0.0
		guard.gait.look_towards(0,0)
		guard.gait.speed = 0.0
		guard.gait.swing = 0.0
	var shoulder := 0.0
	var gap := 0.0
	var synced := true
	for i in 120:
		for guard in [a,b]:
			guard.position.z -= DT * 1.3
			guard.gait._physics_process(DT)
		var gait_a := a.gait
		var gait_b := b.gait
		var coat_a := a.visual.get_node("Coat") as Node3D
		var coat_b := b.visual.get_node("Coat") as Node3D
		shoulder = maxf(shoulder, coat_a.rotation.distance_to(coat_b.rotation))
		synced = synced and gait_a.steps-start_a == gait_b.steps-start_b
		for tag in ["LegL", "LegR"]:
			var la := a.visual.get_node(tag) as MeshInstance3D
			var lb := b.visual.get_node(tag) as MeshInstance3D
			synced = synced and la.transform.is_equal_approx(lb.transform)
			synced = synced and la.get_instance_shader_parameter(&"joint") == lb.get_instance_shader_parameter(&"joint")
		for actor in [a,b]:
			for k in 2:
				var sleeve := actor.visual.get_node("ArmL" if k == 0 else "ArmR") as MeshInstance3D
				var joint: Vector4 = sleeve.get_instance_shader_parameter(&"joint")
				var palm := sleeve.global_transform * Vector3(joint.y, joint.z, joint.w)
				var prop: Carry = actor.gait.rifle
				var goal := prop.global_transform * (prop.FORE if k == 0 else Vector3.ZERO)
				gap = maxf(gap, palm.distance_to(goal))
	print("WALK shoulder radians ", shoulder, " palm error mm ", gap*1000.0, " steps ", a.gait.steps-start_a)
	_check(shoulder > 0.06 and synced and a.gait.steps-start_a == 7, "different postures on identical footsteps")
	_check(gap < 0.001, "both grips follow both postures")
	_check(absf(a.gait._patrol._breath - b.gait._patrol._breath) > 0.5, "distinct breathing rates")
	GameState.settings["reduce_motion"] = true
	for guard in [a,b]:
		guard.position.z -= DT * 1.3
		guard.gait._physics_process(DT)
	_check(a.visual.get_node("Coat").transform.is_equal_approx(b.visual.get_node("Coat").transform)
			and a.gait.expression.effort == Vector4.ZERO and b.gait.expression.effort == Vector4.ZERO,
			"reduced motion drops the secondary movements")
	GameState.settings["reduce_motion"] = false


func _direct(i: int) -> void:
	if i == 0 or i == 594:
		_take(&"sentry_left")
		companion = company[&"yard_guard"]
		companion.show()
		companion.position = MARK + Vector3.RIGHT * 0.82
		companion.gait._physics_process(DT)
	elif i == 99:
		_take(&"sentry_left")
	elif i == 192:
		_take(&"sentry_right")
	elif i == 288:
		_take(&"street_patrol")
	elif i == 396:
		_take(&"yard_guard")
	elif i == 495:
		_take(&"sentry_soldier", true)
	if i < 99 or i >= 594:
		var t := smoothstep(0,99,i) if i < 99 else smoothstep(594,719,i)
		for guard in [man,companion]:
			guard.position.z -= DT*1.3
			guard.gait._physics_process(DT)
		boy.position.z = man.position.z - 1.2
		if i < 99:
			_camera(Vector3(0.94-0.43*t,1.41,-2.32+0.93*t), Vector3(0.41,1.22+t*0.19,-0.05), 38)
		else:
			_camera(Vector3(-0.15-1.42*t,1.54-0.28*t,-1.47-1.83*t), Vector3(0.41,1.42-0.54*t,0), 41)
		_light(1.47)
		return
	boy.position.z = man.position.z - 1.2
	var focus := Vector3(0, 1.62, -0.07)
	var eye := Vector3(0.04,1.62,-0.65)
	var lens := 29.0
	if i < 192:
		var t := smoothstep(99,192,i)
		eye += Vector3(0.26-0.32*t,-0.043, -0.27+0.29*t)
		man.gait.look_towards(-0.14*smoothstep(121,139,i),-0.04)
	elif i < 288:
		var t := smoothstep(192,288,i)
		eye += Vector3(-0.32+0.25*t,-0.025,0.07)
		man.gait.look_towards(0.21*(1.0-smoothstep(245,268,i)),0.0)
		lens = 27.0
	elif i < 396:
		var t := smoothstep(288,396,i)
		eye = Vector3(0.45-0.33*t,1.63,-0.38-0.19*t)
		focus += Vector3(0.027,0.003,-0.016)
		lens = 22.0
	elif i < 495:
		var t := smoothstep(396,495,i)
		eye = Vector3(-0.20+0.21*t,1.65,-0.55-0.11*t)
		focus.y += 0.026
		lens = 22.0+4.0*t
		if i >= 433:
			man._attention.sight(man.global_transform * Vector3(0,man.eye_height,-3.0))
			man._attention.pose(man)
			man.suspicion = smoothstep(433,470,i)
	else:
		var t := smoothstep(495,594,i)
		eye = Vector3(-0.32+0.56*t,1.68,-0.68)
		focus.y += 0.024
		man.gait.look_towards(-0.17*t,-0.035*t)
	man.gait._physics_process(DT)
	_camera(eye, focus, lens)
	_light(1.23)
