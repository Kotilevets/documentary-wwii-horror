extends Node3D
## Presentation only, installed after the passive figure has built its Gait,
## torch and ceiling probes. No dependency on an optional GLB at parse time.
const RIG := "res://assets/models/fal_review/human/rig.glb"
const CLIPS := "res://assets/animations/dream_motion.res"
const SHADER := preload("res://src/rendering/shaders/dream_figure.gdshader")
const BONES := ^"Armature/Skeleton3D"
const PARTS := ["Coat", "ArmL", "ArmR", "LegL", "LegR", "Head", "Helmet"]
const MOTION := preload("res://src/rendering/dream_motion.gd")

var host: Enemy
var player: AnimationPlayer
var body: MeshInstance3D
var helmet: MeshInstance3D
var _phase := 0.0
var _parts := {}


func _ready() -> void:
	host = get_parent() as Enemy
	if host == null or not host.passive or host.gait == null or not _mount():
		set_physics_process(false)
		queue_free()
		return
	# Keep the original bounds, hierarchy and visibility used by figure_top().
	for part in PARTS:
		var mesh := host.visual.get_node(part) as MeshInstance3D
		_parts[mesh] = [mesh.layers, mesh.cast_shadow]
		mesh.layers = 0
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_phase = host.gait.cycle_fraction()
	_physics_process(0.0)


func _exit_tree() -> void:
	for mesh in _parts:
		if is_instance_valid(mesh):
			mesh.layers = _parts[mesh][0]
			mesh.cast_shadow = _parts[mesh][1]
	_parts.clear()


func _mount() -> bool:
	for part in PARTS:
		if not host.visual.get_node_or_null(part) is MeshInstance3D:
			return false
	if not ResourceLoader.exists(RIG, "PackedScene") or not ResourceLoader.exists(CLIPS, "AnimationLibrary"):
		return false
	var scene := load(RIG) as PackedScene
	var motions := load(CLIPS) as AnimationLibrary
	if scene == null or not scene.can_instantiate() or motions == null:
		return false
	var model := scene.instantiate()
	if not model is Node3D or not _prepare(model, motions):
		if model != null:
			model.free()
		return false
	# Source faces +Z. This sibling of Visual has its own vertical motion.
	rotation.y = PI
	add_child(model)
	return true


func _prepare(model: Node3D, motions: AnimationLibrary) -> bool:
	for n in [model] + model.find_children("*", "", true, false):
		if n.get_script() != null or n.get_class() not in ["Node3D", "Skeleton3D", "AnimationPlayer", "MeshInstance3D"]:
			return false
	var sk := model.get_node_or_null(BONES) as Skeleton3D
	player = model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if sk == null or sk.find_bone("Head") < 0 or player == null or player.root_node != ^"..":
		return false
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1 or model.find_children("*", "AnimationPlayer", true, false).size() != 1:
		return false
	body = meshes[0] as MeshInstance3D
	if body.mesh == null or body.skin == null or body.mesh.get_surface_count() != 1 or body.layers == 0:
		return false
	var material := body.get_active_material(0) as StandardMaterial3D
	if material == null or not material.albedo_texture or not material.normal_texture or not material.roughness_texture:
		return false
	if not MOTION.valid_clips(motions, sk):
		return false
	player.autoplay = ""
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if player.add_animation_library("motion", motions) != OK:
		return false
	var fabric := ShaderMaterial.new()
	fabric.shader = SHADER
	fabric.set_shader_parameter("base_color", material.albedo_texture)
	fabric.set_shader_parameter("normals", material.normal_texture)
	fabric.set_shader_parameter("metal_rough", material.roughness_texture)
	body.material_override = fabric
	body.extra_cull_margin = 1.0
	var socket := BoneAttachment3D.new()
	socket.name = "HelmetSocket"
	sk.add_child(socket)
	socket.bone_name = "Head"
	var original := host.visual.get_node("Helmet") as MeshInstance3D
	helmet = MeshInstance3D.new()
	helmet.name = "Helmet"
	helmet.mesh = original.mesh
	helmet.material_override = original.material_override
	socket.add_child(helmet)
	# Invert the bind transform including the centimetre scale on Armature.
	var rest := (sk.get_parent() as Node3D).transform * sk.transform * sk.get_bone_global_rest(sk.find_bone("Head"))
	# Fit the stock hemisphere to the smaller head without changing its proxy.
	var fit := original.transform
	fit.origin += Vector3.UP * 0.035
	fit.basis = fit.basis.scaled(Vector3(0.79, 0.78, 0.92))
	helmet.transform = rest.affine_inverse() * fit
	return true


func _physics_process(delta: float) -> void:
	var gait := host.gait
	var phase := gait.cycle_fraction()
	MOTION.drive(player, phase, _phase, gait.speed, (gait.walk_speed + gait.run_speed) * 0.5, delta)
	_phase = phase
	for mesh in [body, helmet]:
		mesh.set_instance_shader_parameter("feet_origin", host.global_position)
		mesh.set_instance_shader_parameter("grotesque", host.grotesque)
		mesh.set_instance_shader_parameter("stretch_cap", host.stretch_cap)
