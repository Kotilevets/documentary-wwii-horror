extends Node3D
## Footfalls are driven by distance travelled in Gait. This second buffer
## never displaces a player's stamp, even if the whole squad passes over it.
const Cloth := preload("res://src/rendering/patrol_cloth.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const CAPACITY := 256
var batch := MultiMesh.new()
var _ink := ShaderMaterial.new()
var _actors: Array[Enemy] = []
var _coats: Array[Cloth] = []
var _damp: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _cursor := 0
var _steps: Node3D
var _enabled := false


func setup(level: LevelBase) -> void:
	name = "Patrol"
	_steps = get_parent()
	_rng.seed = 583759
	_ink.shader = preload("res://src/rendering/shaders/patrol_tracks.gdshader")
	_ink.set_shader_parameter(&"wash", preload("res://src/rendering/road_wear.gd").noise_tile())
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _steps.batch.mesh
	batch.instance_count = CAPACITY
	batch.visible_instance_count = 0
	var marks := MultiMeshInstance3D.new()
	marks.name = "BootsAndPaws"
	marks.multimesh = batch
	marks.material_override = _ink
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marks.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(marks)
	for child in level.get_children():
		var actor := child as Enemy
		if actor == null or actor.gait == null:
			continue
		var cloth := Cloth.new()
		cloth.bind(actor)
		_actors.append(actor)
		_coats.append(cloth)
		_damp.append(0.0)
		actor.gait.stepped.connect(_step.bind(actor))


func configure(enabled: bool) -> void:
	_enabled = enabled
	for i in _coats.size():
		_coats[i].set_enabled(enabled)
	if not enabled:
		_cursor = 0
		batch.visible_instance_count = 0
		_damp.fill(0.0)


func advance(dt: float, intensity: float, elapsed: Vector2) -> void:
	_ink.set_shader_parameter(&"elapsed", elapsed)
	for i in _actors.size():
		var actor := _actors[i]
		if not is_instance_valid(actor) or not actor.is_visible_in_tree():
			continue
		var rain := 0.0 if _steps._cover.call(actor.global_position) else intensity
		var fur := actor.gait.body == Gait.Body.DOG
		var rate := rain / (8.0 if fur else 15.0) - (1.0 - rain) / (33.0 if fur else 52.0)
		_damp[i] = clampf(_damp[i] + rate * dt, 0.0, 1.0)
		_coats[i].set_wetness(_damp[i])


func _step(at: Vector3, boards: bool, actor: Enemy) -> void:
	if not _enabled or boards or absf(at.y) > 0.16 or not actor.is_visible_in_tree() or _steps._cover.call(at):
		return
	var gait := actor.gait
	var phase := gait.cycle_fraction()
	var side := 1.0 if phase >= 0.5 else -1.0
	var run := clampf(inverse_lerp(gait.walk_speed, gait.run_speed, gait.speed), 0.0, 1.0)
	var dog := gait.body == Gait.Body.DOG
	var loud := lerpf(0.60, 1.0, run)
	var splash := false
	var foot: Vector3
	if dog:
		# A diagonal pair lands together. Swing about the shoulder, not
		# the middle of the torso. One sound covers both contacts.
		var angle := gait.swing * absf(cos(phase * TAU))
		var z := -0.42 * sin(angle) - 0.018 * cos(angle)
		foot = at + actor.global_basis * Vector3(0.10 * side, 0.0, z - 0.32)
		splash = _plant(foot, actor.global_basis, 2.0 * side, 0.43 * loud)
		var rear := at + actor.global_basis * Vector3(-0.10 * side, 0.0, z + 0.32)
		if _plant(rear, actor.global_basis, -3.0 * side, 0.37 * loud) and not splash:
			splash = true
			foot = rear
		loud *= 0.43
	else:
		var stride := lerpf(Gait.HUMAN.stride[0], Gait.HUMAN.stride[1], run)
		var ankle := Stride.foot(fposmod(phase, 0.5), stride, run)
		foot = at + actor.global_basis * Vector3(0.10 * side, 0.0, ankle.y - 0.055)
		splash = _plant(foot, actor.global_basis, side, loud)
	if _steps._player.global_position.distance_squared_to(foot) <= 64.0:
		Sfx.play_at("step_puddle" if splash else "step_mud", foot,
				loud * (0.82 if splash else 0.57 * _steps._wet), self, true)


func _plant(at: Vector3, facing: Basis, leg: float, strength: float) -> bool:
	var ground: Vector2 = _steps.soil.sample(Vector2(at.x, at.z), _steps._wet)
	at.y = ground.x + 0.0035
	var yaw := -0.055 * signf(leg) + _rng.randf_range(-0.032, 0.032)
	var pose := Transform3D(global_basis.inverse() * facing.rotated(Vector3.UP, yaw), to_local(at))
	if ground.y >= 0.5:
		_steps.kick(pose, at, strength, true)
		return true
	var time: Vector2 = _steps.elapsed
	batch.set_instance_transform(_cursor, pose)
	batch.set_instance_custom_data(_cursor, Color(time.x, time.y, _rng.randf(), leg))
	batch.visible_instance_count = mini(batch.visible_instance_count + 1, CAPACITY)
	_cursor = (_cursor + 1) % CAPACITY
	return false
