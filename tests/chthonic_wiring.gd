extends Node
## Run normally, or with -- --fallback in a copy without the model or motion library.
const ENEMY := preload("res://src/ai/enemy.tscn")
const DOG := preload("res://src/ai/dog.tscn")
const VILLAGE := preload("res://src/scenes/act1_village/act1_village.tscn")
const ROAD := preload("res://src/scenes/act2_road/act2_road.tscn")
const GARRISON := preload("res://src/scenes/act3_garrison/act3_garrison.tscn")
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)


func _ready() -> void:
	var fallback := "--fallback" in OS.get_cmdline_user_args()
	PanicSystem.reset()
	_set_look(VILLAGE)
	var host := ENEMY.instantiate() as Enemy
	host.has_armband = true
	host.has_torch = true
	host.torch_on = true
	var collision := host.get_node("Collision") as CollisionShape3D
	var nav := host.get_node("NavAgent") as NavigationAgent3D
	# Compare to a ready reference. Enemy._apply_kind selects the helmet,
	# cap and role-specific marks only after entering the tree.
	var reference := ENEMY.instantiate() as Enemy
	reference.has_armband = host.has_armband
	reference.chthonic_form = false
	add_child(reference)
	reference.set_physics_process(false)
	check(not reference.has_node("Chthonic"), "per-actor opt-out")
	var original := {}
	for part in host.get_node("Visual").get_children():
		if part is MeshInstance3D:
			var stock := reference.visual.get_node(NodePath(part.name)) as MeshInstance3D
			original[part] = [stock.layers, stock.visible]
	add_child(host)
	# Exercise the real child Gait but move the active actor deterministically.
	host.set_physics_process(false)
	var officer := ENEMY.instantiate() as Enemy
	officer.kind = Enemy.Kind.OFFICER
	officer.passive = true
	officer.has_armband = true
	add_child(officer)
	# These patrols do not have the original armband flag.
	var patrols: Array[Enemy] = []
	for role in [Enemy.Kind.FELDGENDARM, Enemy.Kind.POLIZEI]:
		var patrol := ENEMY.instantiate() as Enemy
		patrol.kind = role
		patrols.append(patrol)
		add_child(patrol)
		patrol.set_physics_process(false)
	var dog := DOG.instantiate() as Dog
	add_child(dog)
	dog.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for patrol in patrols:
		check(patrol.has_node("Chthonic") != fallback, "active patrol kind " + str(patrol.kind))
	check(not dog.has_node("Chthonic") and dog.gait.body == Gait.Body.DOG, "dog excluded")
	check(not officer.has_node("Chthonic") and officer.visual.get_node("Armband").layers != 0, "passive actor excluded")
	check(host.get_node("Collision") == collision and collision.shape != null and not collision.disabled, "original collision")
	check(host.collision_layer == 4 and host.get_node("NavAgent") == nav, "layer and original navigation")
	check(host.gait.body == Gait.Body.HUMAN and host.figure_top() > 1.7 and host.figure_top() < 1.9, "gait and ceiling proxy")
	check(host.torch.get_parent() == host.visual and host.torch.visible and host.torch.get_child(0).layers != 0, "torch with lens")
	var costume := host.get_node_or_null("Chthonic") as Node3D
	check((costume == null) == fallback, "expected visual mode")
	if costume != null:
		check(original.has(host.visual.get_node("Armband")), "stock armband remains addressable")
		for part in original:
			check(not part.visible and part.layers == original[part][0], "no double rendering of " + str(part.name))
		check(is_equal_approx(host.figure_top(), reference.figure_top()), "unchanged figure height")
		await _check_costume(costume, host)
		await _check_inspection(costume, host)
		await _check_progression(costume, host)
		host.grotesque = 0.0
		await get_tree().physics_frame
		check(not costume.visible and host.visual.get_node("Helmet").visible, "reveal restores uniform")
		Perception.push_suppression()
		Perception.pop_suppression()
		check(not costume.visible and host.visual.get_node("Helmet").visible, "closing an inspection respects a revealed character")
		host.grotesque = 1.0
		await get_tree().physics_frame
		check(costume.visible and not host.visual.get_node("Helmet").visible, "return to monster")
		costume.free()
	for part in original:
		check([part.layers, part.visible] == original[part], "stock state restored on " + str(part.name))
	# Event players without an explicit parent belong to this runner.
	for child in get_children():
		if child is AudioStreamPlayer3D:
			child.stop()
		child.queue_free()
	await get_tree().create_timer(0.35).timeout
	print(checks - failures, " passed, ", failures, " failed")
	get_tree().quit(1 if failures else 0)


func _check_inspection(costume: Node3D, host: Enemy) -> void:
	var helmet := host.visual.get_node("Helmet") as MeshInstance3D
	var anim := costume.get("player") as AnimationPlayer
	var journal := ArchiveUI.new()
	add_child(journal)
	journal.open_journal()
	var position_before := anim.current_animation_position
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(get_tree().paused and not costume.visible and helmet.visible, "journal shows uniform on pause")
	check(anim.current_animation_position == position_before, "journal keeps the animation paused")
	journal.open_document("act1_registration_notice")
	check(not costume.visible and helmet.visible, "reading a document from the journal keeps the uniform")
	Perception.push_suppression()
	Perception.pop_suppression()
	check(not costume.visible and helmet.visible, "nested inspection keeps uniform until last close")
	journal.close()
	check(costume.visible and not helmet.visible, "closing the journal restores the guard immediately")
	journal.queue_free()

	var passes := PassCheckUI.new()
	add_child(passes)
	passes.open()
	check(get_tree().paused and not costume.visible and helmet.visible, "pass inspection also shows uniform")
	passes.close()
	check(costume.visible and not helmet.visible, "closing the pass check restores the guard")
	passes.queue_free()

	Perception.push_suppression()
	Perception.push_suppression()
	check(not costume.visible and helmet.visible, "nested inspection starts before the next physics step")
	Perception.reset()
	check(not Perception.is_suppressed() and not costume.visible and helmet.visible, "reset clears nested inspection and old fear")


# Use the level's actual exported values without starting the story or AI.
func _set_look(scene: PackedScene) -> void:
	var level := scene.instantiate() as LevelBase
	Perception.set_act(level.distortion_floor, level.illusion_factor)
	level.free()


func _check_progression(costume: Node3D, host: Enemy) -> void:
	var helmet := host.visual.get_node("Helmet") as MeshInstance3D
	PanicSystem.set_process(false) # hold each value exactly at the boundary
	PanicSystem.reset()
	_set_look(VILLAGE)
	check(costume.visible and not helmet.visible, "village: the monster is present at rest")
	_set_look(ROAD)
	check(costume.visible and not helmet.visible, "road: the lower floor still sustains the monster")
	_set_look(GARRISON)
	check(not costume.visible and helmet.visible, "garrison: no frame of the previous act's monster")
	await get_tree().physics_frame
	check(not costume.visible and helmet.visible, "calm sentry remains human")
	PanicSystem.level = 0.45
	await get_tree().physics_frame
	check(not costume.visible and helmet.visible, "rising fear below the upper threshold")
	PanicSystem.level = 0.60
	await get_tree().physics_frame
	check(costume.visible and not helmet.visible, "garrison: high panic brings the creature back")
	PanicSystem.level = 0.45
	await get_tree().physics_frame
	check(costume.visible and not helmet.visible, "falling fear holds the silhouette")
	Perception.push_suppression()
	check(not costume.visible and helmet.visible, "inspection overrides the remembered form")
	await get_tree().physics_frame
	Perception.pop_suppression()
	check(costume.visible and not helmet.visible, "closing inspection in the middle band keeps the silhouette")
	PanicSystem.level = 0.30
	await get_tree().physics_frame
	check(not costume.visible and helmet.visible, "garrison: the sentry becomes human at the lower threshold")
	host.process_mode = Node.PROCESS_MODE_DISABLED
	PanicSystem.level = 1.0
	check(costume.visible and not helmet.visible, "frozen sentry still reflects the boy's panic")
	host.process_mode = Node.PROCESS_MODE_INHERIT
	Perception.push_suppression()
	Perception.set_illusion_factor(0.0)
	Perception.pop_suppression()
	check(not costume.visible and helmet.visible, "the story's reveal overrides even full panic")
	PanicSystem.reset()
	PanicSystem.set_process(true)
	_set_look(VILLAGE)


func _check_costume(costume: Node3D, host: Enemy) -> void:
	var body := costume.get("body") as MeshInstance3D
	var player := costume.get("player") as AnimationPlayer
	check(body != null and body.mesh != null and body.skin != null and body.layers != 0 and body.is_visible_in_tree(), "visible skinned body")
	check(player != null and player.current_animation == "motion/idle", "idle at rest")
	if body == null or body.mesh == null or player == null:
		return
	check(body.mesh.get_surface_count() == 2, "two surfaces on the same skin")
	if body.mesh.get_surface_count() == 2:
		var main := body.get_active_material(0) as ShaderMaterial
		var wrap := body.get_active_material(1) as ShaderMaterial
		check(main != null and main.shader != null, "body shader")
		check(wrap != null and wrap != main and wrap.shader != null and wrap.shader.code.contains("stencil_mode"), "separate red wrap stencil")
	var sk := body.get_node_or_null(body.skeleton) as Skeleton3D
	check(sk != null and sk.find_bone("LeftUpLeg") >= 0, "leg binding")
	if sk == null or sk.find_bone("LeftUpLeg") < 0:
		return
	var leg := sk.find_bone("LeftUpLeg")
	var contacts := [0]
	host.gait.stepped.connect(func(_at: Vector3, _wood: bool) -> void: contacts[0] += 1)
	var expected := host.position
	for mode in ["walk", "run"]:
		var distance := 0.022 if mode == "walk" else 0.055
		var start := sk.get_bone_pose_rotation(leg)
		var motion := 0.0
		for i in 30:
			expected.x += distance
			host.position.x += distance
			await get_tree().physics_frame
			motion = maxf(motion, start.angle_to(sk.get_bone_pose_rotation(leg)))
		check(player.current_animation == "motion/" + mode, mode)
		check(motion > 0.01, mode + " animated leg")
		check(host.position.is_equal_approx(expected), mode + " no root motion")
	check(contacts[0] > 0 and contacts[0] == host.gait.steps, "Gait owns footfalls")
	for i in 24:
		await get_tree().physics_frame
	check(player.current_animation == "motion/idle", "returns to idle")
