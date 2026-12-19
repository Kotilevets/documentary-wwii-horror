extends Node3D
## Skin for active humanoid patrols only. Mount after Gait has bound the
## original limbs. Restore the uniform on removal.
const MODEL := "res://assets/models/chthonic.glb"
const CLIPS := "res://assets/animations/dream_motion.res"
const MOTION := preload("res://src/rendering/dream_motion.gd")
const ASH := preload("res://src/rendering/shaders/chthonic.gdshader")
const LINEN := preload("res://src/rendering/shaders/chthonic_wrap.gdshader")
const Wear := preload("res://src/rendering/road_wear.gd")
const BIND_WIDTH := 128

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
var _clock := 0.0
var _lag := Vector2.ZERO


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
			mat.set_shader_parameter(&"field", Wear.noise_tile())
			mat.set_shader_parameter(&"bind_map", _rest_map(body.mesh, _surfaces.size()))
			_surfaces.append(mat)
	for i in 2:
		body.set_surface_override_material(i, _surfaces[i])
	body.extra_cull_margin = 1.8
	body.set_instance_shader_parameter("role", float(host.kind))
	var neck := preload("res://src/ai/patrol_neck.gd").new()
	neck.name = "PatrolNeck"
	neck.gait = host.gait
	sk.add_child(neck)
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(player)
	return player.add_animation_library("motion", motions) == OK


## UV channels already carry material tags and strand position. Keep a small
## side table per shared surface so the shader can follow each skinned vertex
## in its bind pose without rebuilding the mesh or changing its skeleton.
static func _rest_map(mesh: Mesh, surface: int) -> ImageTexture:
	var points: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	# Both surfaces share a rig. Normalise possible centimetre-scale imports
	# using the height of the authored mesh, from sole to branch tip.
	var scale_to_metres := 2.12007 / maxf(mesh.get_aabb().size.y, 0.001)
	for i in points.size():
		points[i] *= scale_to_metres
	var rows := ceili(float(points.size()) / BIND_WIDTH)
	points.resize(BIND_WIDTH * rows)
	var map := Image.create_from_data(BIND_WIDTH, rows, false, Image.FORMAT_RGBF, points.to_byte_array())
	return ImageTexture.create_from_image(map)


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
	# Pause freezes both the old shiver and the new secondaries. Disabling
	# these movements does not interfere with the authored walk and footfalls.
	if not get_tree().paused and not GameState.flag("reduce_motion"):
		_clock = fposmod(_clock + delta, TAU / 0.3)
		var trail := Vector2.ZERO
		if not is_equal_approx(phase, _phase):
			var beat := phase * TAU
			trail = Vector2(0.005 * sin(beat - 0.7), 0.012 * cos(beat - 0.45))
		_lag = _lag.lerp(trail, 1.0 - exp(-12.0 * delta))
		var expansion := 0.021 * sin(1.8 * _clock)
		body.set_instance_shader_parameter(&"secondary", Vector4(_clock, expansion, _lag.x, _lag.y))
	_phase = phase
	body.set_instance_shader_parameter("feet_origin", host.global_position)
	body.set_instance_shader_parameter("grotesque", host.grotesque)
	body.set_instance_shader_parameter("stretch_cap", host.stretch_cap)

