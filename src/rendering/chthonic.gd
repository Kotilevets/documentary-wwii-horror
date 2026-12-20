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
## arm bone runs along local +Y. Solve after the walking clip so each
## shoulder follows the moving chest, including the lean from PatrolNeck.
class PatrolHand extends SkeletonModifier3D:
	var gait: Gait
	var _arm := -1
	var _forearm := -1
	var _wrist := -1
	var _left_arm := -1
	var _left_forearm := -1
	var _left_wrist := -1
	var _head := -1
	var _chest := -1


	func _ready() -> void:
		var sk := get_skeleton()
		_arm = sk.find_bone("RightArm")
		_forearm = sk.find_bone("RightForeArm")
		_wrist = sk.find_bone("RightHand")
		_left_arm = sk.find_bone("LeftArm")
		_left_forearm = sk.find_bone("LeftForeArm")
		_left_wrist = sk.find_bone("LeftHand")
		_head = sk.find_bone("Head")
		_chest = sk.find_bone("Spine")


	func _process_modification_with_delta(_delta: float) -> void:
		if _arm < 0 or _forearm < 0 or not is_visible_in_tree() or not is_instance_valid(gait):
			return
		var sk := get_skeleton()
		var holding := is_instance_valid(gait.rifle) and _wrist >= 0
		var cue := gait.hand_pose
		if cue.w > 0.0:
			_signal(sk, cue, 1.0 if holding else cue.w)
		elif gait.brace.y > 0.0 and _wrist >= 0 and _head >= 0 and _chest >= 0:
			_shield(sk, 1.0 if holding else gait.brace.y)
		if not holding:
			return
		# Map both contacts from the single prop into the rig's own units.
		# The support hand stays put while the other one gives a signal.
		var prop := sk.global_transform.affine_inverse() * gait.rifle.global_transform
		if _left_arm >= 0 and _left_forearm >= 0 and _left_wrist >= 0:
			_grip(sk, prop, true, 1.0)
		var release := maxf(gait.brace.y, cue.w)
		if release < 1.0:
			_grip(sk, prop, false, 1.0 - release)


	func _signal(sk: Skeleton3D, cue: Vector4, weight: float) -> void:
		var outward := 0.72 * smoothstep(1.0, 1.43, cue.y)
		var frame := Basis(Vector3.UP, -outward) * Basis(Vector3.RIGHT, -cue.x) * Basis(Vector3.FORWARD, cue.z)
		_aim(sk, _arm, frame * Vector3.DOWN, weight)
		# The uniform sleeve already has a natural bend sewn into it.
		var lower := Basis(Vector3.RIGHT, -cue.y - 0.398)
		_aim(sk, _forearm, frame * lower * Vector3.DOWN, weight)


	## Each hand and its long curled fingers are one rigid bone. The inside
	## of the palm is offset from the wrist along +Y and the mirrored X.
	## Rotate the left palm under the wood and the right one over the stock.
	func _grip(sk: Skeleton3D, prop: Transform3D, left: bool, weight: float) -> void:
		var arm := _left_arm if left else _arm
		var forearm := _left_forearm if left else _forearm
		var wrist := _left_wrist if left else _wrist
		var shoulder := sk.get_bone_global_pose(arm).origin
		var elbow := sk.get_bone_global_pose(forearm).origin
		var upper := shoulder.distance_to(elbow)
		var lower := elbow.distance_to(sk.get_bone_global_pose(wrist).origin)
		if minf(upper, lower) < 0.0001:
			return
		var contact := Vector3(0, 0, -0.355) if left else Vector3.ZERO
		var palm := Vector3(-0.043, 0.104, 0) if left else Vector3(0.046, 0.100, 0)
		var hand := Basis(Vector3.UP, 0.18 if left else 0.65) * Basis(Vector3.FORWARD, 1.42)
		var target := prop * (contact - hand * palm)
		var pole := Vector3(0.78 if left else -0.78, -0.85, -0.35)
		var reach := _reach(target - shoulder, upper, lower)
		var bend := _bend(reach, upper, lower, pole)
		var direction := (reach - bend).normalized()
		var grip := prop.basis.orthonormalized() * hand
		_aim(sk, arm, bend.normalized(), weight)
		# Share the hand's roll with the forearm to avoid twisting the skin
		# when the source walk swings through the opposite direction.
		_orient(sk, forearm, Basis(Quaternion(grip.y, direction)) * grip, weight)
		_orient(sk, wrist, grip, weight)


	func _orient(sk: Skeleton3D, index: int, desired: Basis, weight: float) -> void:
		var bone := sk.get_bone_global_pose(index)
		var turn := desired * bone.basis.orthonormalized().transposed()
		bone.basis = Basis.IDENTITY.slerp(turn, weight) * bone.basis
		sk.set_bone_global_pose(index, bone)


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
		var pole := sk.get_bone_global_pose(_chest).basis * Vector3(-0.7, -0.85, 0.3)
		var reach := _reach(target - shoulder, upper, lower)
		var arm := _bend(reach, upper, lower, pole)
		_aim(sk, _arm, arm.normalized(), weight)
		_aim(sk, _forearm, (reach - arm).normalized(), weight)
		_aim(sk, _wrist, face * Vector3(0.88, 0.5, -0.05).normalized(), weight)


	static func _reach(offset: Vector3, upper: float, lower: float) -> Vector3:
		var span := upper + lower
		var length := clampf(offset.length(), absf(upper - lower) + span * 0.01, span * 0.995)
		return (Vector3.BACK if offset.is_zero_approx() else offset.normalized()) * length


	static func _bend(reach: Vector3, upper: float, lower: float, pole: Vector3) -> Vector3:
		var axis := reach.normalized()
		var along := (reach.length_squared() + upper * upper - lower * lower) / (2.0 * reach.length())
		var plane := pole.slide(axis)
		if plane.is_zero_approx():
			plane = Vector3.BACK.slide(axis)
		return axis * along + plane.normalized() * sqrt(maxf(0.0, upper * upper - along * along))


	func _aim(sk: Skeleton3D, index: int, target: Vector3, weight: float) -> void:
		var bone := sk.get_bone_global_pose(index)
		var swing := Quaternion(bone.basis.y.normalized(), target)
		bone.basis = Basis(Quaternion.IDENTITY.slerp(swing, weight)) * bone.basis
		sk.set_bone_global_pose(index, bone)

