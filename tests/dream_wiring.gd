extends Node
## Run this scene normally, or -- --fallback in a copy without the optional rig or library.
const NIGHT := preload("res://src/scenes/interlude_night/night_dream.tscn")
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)


func _ready() -> void:
	var dream := NIGHT.instantiate()
	dream.play_intro = false
	add_child(dream)
	dream.next_level = ""
	await get_tree().physics_frame
	dream.apply_stage(3)
	var host: Enemy = dream.figure
	await get_tree().physics_frame
	await get_tree().physics_frame
	var skin = host.get_node_or_null("DreamFigure")
	var fallback := "--fallback" in OS.get_cmdline_user_args()
	check(host.passive and host.torch.visible and host.torch.get_parent() == host.visual, "torch and passive host")
	check(host.get_node("Collision").shape != null and not host.get_node("Collision").disabled, "collision")
	check(host.collision_layer == 4 and host.get_node("NavAgent") is NavigationAgent3D, "layer and navigation")
	check(host.figure_top() > 1.7 and host.figure_top() < 1.9, "ceiling proxy")
	check((skin == null) == fallback, "expected visual mode")
	if skin != null:
		check(host.visual.get_node("Coat").layers == 0, "no double rendering")
		check(skin.body.material_override is ShaderMaterial and skin.body.skin != null, "skinned surface")
		for param in ["base_color", "normals", "metal_rough"]:
			check(skin.body.material_override.get_shader_parameter(param) is Texture2D, param)
		check(skin.helmet.get_parent().bone_name == "Head", "helmet socket")
		check(skin.player.current_animation == "motion/idle", "idle at doorway")
		var at := host.position
		var sk: Skeleton3D = skin.body.get_parent()
		var leg := sk.find_bone("LeftUpLeg")
		var rest := sk.get_bone_pose_rotation(leg)
		var contacts := [0]
		host.gait.stepped.connect(func(_at: Vector3, _wood: bool) -> void: contacts[0] += 1)
		for mode in ["walk", "run"]:
			var distance := 0.0038 if mode == "walk" else 0.055
			for i in 30:
				host.position.x += distance
				at.x += distance
				await get_tree().physics_frame
			check(skin.player.current_animation == "motion/" + mode, mode)
			check(rest.angle_to(sk.get_bone_pose_rotation(leg)) > 0.01, mode + " animated bone")
			check(is_equal_approx(host.position.x, at.x), mode + " no root motion")
			var height: float = skin.helmet.global_position.y - host.global_position.y
			check(height > 1.3 and height < 1.9, mode + " helmet placement %.3f m" % height)
		check(contacts[0] > 0 and host.gait.steps == contacts[0], "single Gait signal source")
		await get_tree().physics_frame
		check(skin.player.current_animation == "motion/idle", "idle again")
		skin.free()
	check(host.visual.get_node("Coat").layers != 0 and host.visual.get_node("Helmet").layers != 0, "stock body and helmet")
	# Sfx attaches unparented one-shots to the current scene, i.e. this runner.
	for child in get_children():
		if child is AudioStreamPlayer3D:
			child.stop()
			child.queue_free()
	dream.queue_free()
	await get_tree().create_timer(0.25).timeout
	print(checks - failures, " passed, ", failures, " failed")
	get_tree().quit(1 if failures else 0)
