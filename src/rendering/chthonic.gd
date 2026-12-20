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
	var hand := PatrolHand.new()
	hand.name = "PatrolHand"
	hand.gait = host.gait
	sk.add_child(hand)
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


## The imported figure faces +Z. Its anatomical right is -X, and each
## arm bone runs along local +Y. Turn the bones after the walking clip,
## retaining its shoulder translation, wrist roll and finger positions.
class PatrolHand extends SkeletonModifier3D:
	var gait: Gait
	var _arm := -1
	var _forearm := -1
	var _wrist := -1
	var _head := -1
	var _chest := -1


	func _ready() -> void:
		var sk := get_skeleton()
		_arm = sk.find_bone("RightArm")
		_forearm = sk.find_bone("RightForeArm")
		_wrist = sk.find_bone("RightHand")
		_head = sk.find_bone("Head")
		_chest = sk.find_bone("Spine")


	func _process_modification_with_delta(_delta: float) -> void:
		if _arm < 0 or _forearm < 0 or not is_visible_in_tree() or not is_instance_valid(gait):
			return
		var cue := gait.hand_pose
		if cue.w <= 0.0:
			if gait.brace.y > 0.0 and _wrist >= 0 and _head >= 0 and _chest >= 0:
				_shield(get_skeleton(), gait.brace.y)
			return
		var sk := get_skeleton()
		var outward := 0.72 * smoothstep(1.0, 1.43, cue.y)
		var frame := Basis(Vector3.UP, -outward) * Basis(Vector3.RIGHT, -cue.x) * Basis(Vector3.FORWARD, cue.z)
		_aim(sk, _arm, frame * Vector3.DOWN, cue.w)
		# The uniform sleeve already has a natural bend sewn into it.
		var lower := Basis(Vector3.RIGHT, -cue.y - 0.398)
		_aim(sk, _forearm, frame * lower * Vector3.DOWN, cue.w)


	## PatrolNeck has already turned the head. Aim just clear of the long
	## muzzle and fold the forearm inward, keeping the elbow outside the ribs.
	## Solve in skeleton space, using the clip's actual upper and lower lengths.
	func _shield(sk: Skeleton3D, weight: float) -> void:
		var shoulder := sk.get_bone_global_pose(_arm).origin
		var elbow := sk.get_bone_global_pose(_forearm).origin
		var upper := shoulder.distance_to(elbow)
		var lower := elbow.distance_to(sk.get_bone_global_pose(_wrist).origin)
		if minf(upper, lower) < 0.0001:
			return
		var head := sk.get_bone_global_pose(_head)
		var face := head.basis.orthonormalized()
		var span := upper + lower
		var target := head.origin + face * Vector3(-0.23, 0.25, 0.44) * span
		var axis := shoulder.direction_to(target)
		var reach := clampf(shoulder.distance_to(target), absf(upper - lower) + span * 0.01, span * 0.995)
		var along := (reach * reach + upper * upper - lower * lower) / (2.0 * reach)
		var pole := sk.get_bone_global_pose(_chest).basis * Vector3(-0.7, -0.85, 0.3)
		var bend := pole.slide(axis).normalized() * sqrt(maxf(0.0, upper * upper - along * along))
		var arm := axis * along + bend
		_aim(sk, _arm, arm.normalized(), weight)
		_aim(sk, _forearm, (axis * reach - arm).normalized(), weight)
		_aim(sk, _wrist, face * Vector3(0.88, 0.5, -0.05).normalized(), weight)


	func _aim(sk: Skeleton3D, index: int, target: Vector3, weight: float) -> void:
		var bone := sk.get_bone_global_pose(index)
		var swing := Quaternion(bone.basis.y.normalized(), target)
		bone.basis = Basis(Quaternion.IDENTITY.slerp(swing, weight)) * bone.basis
		sk.set_bone_global_pose(index, bone)

