extends Node3D
## Skin for active humanoid patrols only. Mount after Gait has bound the
## original limbs. Restore the uniform on removal.
const MODEL := "res://assets/models/chthonic.glb"
const CLIPS := "res://assets/animations/dream_motion.res"
const MOTION := preload("res://src/rendering/dream_motion.gd")
const ASH := preload("res://src/rendering/shaders/chthonic.gdshader")
const LINEN := preload("res://src/rendering/shaders/chthonic_wrap.gdshader")

# The village and road floors exceed even the higher threshold. In the
# garrison the boy sees a man until panic reaches 60%, then a monster until
# it falls back to 30%. Small fluctuations cannot flicker between the two.
const MONSTER_ON := 0.30
const MONSTER_OFF := 0.15

# Shared materials outlive each MeshInstance, including in the dummy renderer.
static var _surfaces: Array[ShaderMaterial] = []

var host: Enemy
var body: MeshInstance3D
var player: AnimationPlayer
var _phase := 0.0
var _shown := false
var _feared := false


func _ready() -> void:
	host = get_parent() as Enemy
	if host == null or host.gait == null or not _mount():
		set_physics_process(false)
		queue_free()
		return
	visible = false
	Perception.suppression_changed.connect(_sync_visibility)
	Perception.act_changed.connect(_on_act_changed)
	# All patrols switch together, even when their movement is frozen.
	PanicSystem.panic_changed.connect(_sync_visibility.unbind(1))
	_phase = host.gait.cycle_fraction()
	_physics_process(0.0)


func _mount() -> bool:
	if not ResourceLoader.exists(MODEL, "PackedScene") or not ResourceLoader.exists(CLIPS, "AnimationLibrary"):
		return false
	var scene := load(MODEL) as PackedScene
	var motions := load(CLIPS) as AnimationLibrary
	if scene == null or not scene.can_instantiate() or motions == null:
		return false
	var model := scene.instantiate()
	if not model is Node3D or not _prepare(model, motions):
		if model != null:
			model.free()
		return false
	rotation.y = PI
	add_child(model)
	return true


func _prepare(model: Node3D, motions: AnimationLibrary) -> bool:
	for n in [model] + model.find_children("*", "", true, false):
		if n.get_script() != null or n.get_class() not in ["Node3D", "Skeleton3D", "MeshInstance3D"]:
			return false
	var sk := model.get_node_or_null(MOTION.BONES) as Skeleton3D
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if sk == null or sk.find_bone("LeftArm") < 0 or meshes.size() != 1 or not MOTION.valid_clips(motions, sk):
		return false
	body = meshes[0] as MeshInstance3D
	if body.mesh == null or body.skin == null or body.mesh.get_surface_count() != 2 or body.layers == 0:
		return false
	if body.get_node_or_null(body.skeleton) != sk or not body.visible:
		return false
	if _surfaces.is_empty():
		for shader in [ASH, LINEN]:
			var mat := ShaderMaterial.new()
			mat.shader = shader
			_surfaces.append(mat)
	for i in 2:
		body.set_surface_override_material(i, _surfaces[i])
	body.extra_cull_margin = 1.8
	body.set_instance_shader_parameter("role", float(host.kind))
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(player)
	return player.add_animation_library("motion", motions) == OK


func _show_form(on: bool) -> void:
	if _shown == on:
		return
	_shown = on
	visible = on
	host.cover_uniform(on)


func _exit_tree() -> void:
	_show_form(false)


func _on_act_changed() -> void:
	_feared = false
	_sync_visibility()


func _sync_visibility() -> void:
	if not is_inside_tree():
		return
	# Inspection temporarily hides the creature, even on pause. Keep the
	# hysteresis state while the shader fades to zero under the document.
	if Perception.is_suppressed():
		_show_form(false)
		return
	var strength := Perception.target_distortion() * host.grotesque
	if strength >= MONSTER_ON:
		_feared = true
	elif strength <= MONSTER_OFF:
		_feared = false
	_show_form(_feared)


func _physics_process(delta: float) -> void:
	_sync_visibility()
	var gait := host.gait
	var phase := gait.cycle_fraction()
	MOTION.drive(player, phase, _phase, gait.speed, (gait.walk_speed + gait.run_speed) * 0.5, delta)
	_phase = phase
	body.set_instance_shader_parameter("feet_origin", host.global_position)
	body.set_instance_shader_parameter("grotesque", host.grotesque)
	body.set_instance_shader_parameter("stretch_cap", host.stretch_cap)

