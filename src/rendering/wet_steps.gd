extends Node3D
## Cosmetic responses to the existing step cadence. No extra
## hearing events, scent, collisions or changes to the player's step RNG.
const Wear := preload("res://src/rendering/road_wear.gd")
const CAPACITY := 64
const PLAYER_WAVES := 3
const WAVES := [&"step_a", &"step_b", &"step_c", &"step_d", &"step_e", &"step_f", &"step_g", &"step_h"]
var patrol := preload("res://src/rendering/patrol_steps.gd").new()
var _others := PLAYER_WAVES
var _source: Node
var soil: RefCounted
var elapsed := Vector2.ZERO
var batch := MultiMesh.new()
var _ink := ShaderMaterial.new()
var _side := 1.0
var _foot: float:
	get:
		return _source.foot if _source else _side
var _cursor := 0
var _splash := 0
var _sprays: Array[MeshInstance3D] = []
var _water: Array[ShaderMaterial] = []
var _hits: Array[Vector4] = []
var _seeds: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _player: Player
var _cover: Callable
var _film: MeshInstance3D
var _face := 0.0
var _wet := 0.0
var _moving := false
var _enabled := false


func setup(level: LevelBase, road: ShaderMaterial, eaves: Node3D,
		film: MeshInstance3D, roof_test: Callable) -> void:
	_source = level.get_node("VillageTrail")
	soil = _source.soil
	_water.assign([road, eaves._channel])
	_film = film
	_build(level, roof_test)
	_source.contact.connect(_contact)


func setup_street(level: LevelBase, road: ShaderMaterial, ground: ShaderMaterial,
		terrain: RefCounted, roof_test: Callable) -> void:
	soil = terrain
	soil.bind(level)
	_water.assign([road, ground])
	_build(level, roof_test)
	_player.earth_step.connect(_street_step)


# No VillageTrail in the garrison. These stamps have no evidence reader.
func _street_step() -> void:
	var at := _player.global_position
	if not _enabled or _player.is_hidden or _player.seized or _player.is_seated \
			or absf(at.y) > 0.16 or _cover.call(at):
		return
	var side := _side
	_side *= -1.0
	at += _player.global_basis.x * side * 0.081 - _player.global_basis.z * 0.065
	var surface: Vector2 = soil.sample(Vector2(at.x, at.z), _wet)
	at.y = surface.x + 0.003
	_contact(at, side, surface)


func _build(level: LevelBase, roof_test: Callable) -> void:
	name = "WetSteps"
	_player = level.player
	_cover = roof_test
	_rng.seed = 50349
	_ink.shader = preload("res://src/rendering/shaders/muddy_sole.gdshader")
	_ink.set_shader_parameter(&"wash", Wear.noise_tile())
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.17, 0.325)
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = plane
	batch.instance_count = CAPACITY
	batch.visible_instance_count = 0
	var trail := MultiMeshInstance3D.new()
	trail.name = "Trail"
	trail.multimesh = batch
	_attach(trail, _ink)
	var spray := ShaderMaterial.new()
	spray.shader = preload("res://src/rendering/shaders/sole_spray.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 28:
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
				Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			st.set_uv(corner)
			st.set_uv2(Vector2(i, 0))
			st.add_vertex(Vector3.ZERO)
	var mesh := st.commit()
	# Two strips round the boot. The same draw also carries the airborne
	# drops, so the sheet and spray share a pose, seed and paused clock.
	const SEGMENTS := 56
	const ROWS := 5
	for side in [1, 2]:
		for j in ROWS:
			for i in SEGMENTS:
				for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
						Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
					st.set_uv((Vector2(i, j) + corner) / Vector2(SEGMENTS, ROWS))
					st.set_uv2(Vector2(0, side))
					st.add_vertex(Vector3.ZERO)
	var boot_mesh := st.commit()
	for i in WAVES.size():
		var jet := MeshInstance3D.new()
		jet.name = "Spray%d" % i
		jet.mesh = mesh if i < PLAYER_WAVES else boot_mesh
		jet.custom_aabb = AABB(Vector3(-1, -0.02, -1), Vector3(2, 0.6, 2))
		jet.hide()
		_attach(jet, spray)
		_sprays.append(jet)
		_hits.append(Vector4.ZERO)
		_seeds.append(0.0)
	add_child(patrol)
	patrol.setup(level)


func _attach(item: GeometryInstance3D, mat: ShaderMaterial) -> void:
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(item)


func configure(enabled: bool, moving: bool) -> void:
	_enabled = enabled
	patrol.configure(enabled)
	_moving = enabled and moving
	if not enabled:
		_player.sleeve_wetness = 0.0
		batch.visible_instance_count = 0
		_cursor = 0
		_splash = 0
		_others = PLAYER_WAVES
	if not _moving:
		_face = 0.0
		if _film:
			_film.set_instance_shader_parameter(&"lashes", Vector4.ZERO)
		for i in WAVES.size():
			_update_wave(i, Vector4.ZERO)


func advance(dt: float, intensity: float, wet: float, wind: Vector2) -> void:
	_wet = wet
	elapsed += Vector2(dt, dt * intensity)
	_ink.set_shader_parameter(&"elapsed", elapsed)
	patrol.advance(dt, intensity, elapsed)
	var sheltered := _player.is_hidden or bool(_cover.call(_player.global_position))
	var rain := 0.0 if sheltered else intensity
	var load_rate := rain / 12.0 - (1.0 - rain) / 48.0
	_player.sleeve_wetness = clampf(_player.sleeve_wetness + dt * load_rate, 0.0, 1.0)
	if not _moving:
		return
	if _film:
		_face = move_toward(_face, rain, dt * 0.76)
		var eye := _player.camera
		var right := eye.global_basis.x
		var blocked := _player.satchel.is_open or _player.is_hidden or _player.archive_ui.is_open or not eye.current
		var crosswind := Vector2(right.x, right.z).dot(wind)
		var drops := Vector4(elapsed.x, _face, crosswind, 0.0)
		_film.set_instance_shader_parameter(&"lashes", Vector4.ZERO if blocked else drops)
	for i in WAVES.size():
		var hit := _hits[i]
		if hit.w > 0.0:
			hit.z += dt
			_update_wave(i, hit if hit.z < 0.93 else Vector4.ZERO)


func _update_wave(i: int, hit: Vector4) -> void:
	_hits[i] = hit
	for mat in _water:
		mat.set_shader_parameter(WAVES[i], hit)
	_sprays[i].visible = hit.w > 0.0 and hit.z < 0.53
	if _sprays[i].visible:
		_sprays[i].set_instance_shader_parameter(&"kick", Vector3(hit.z, hit.w, _seeds[i]))


## Reserve the first three slots for the player, even among several
## running guards. The remaining five cycle independently.
func kick(pose: Transform3D, pos: Vector3, energy: float, other: bool) -> void:
	if not _moving:
		return
	var i := _others if other else _splash
	_sprays[i].transform = pose
	_seeds[i] = _rng.randf()
	_update_wave(i, Vector4(pos.x, pos.z, 0.0, energy))
	if other:
		_others = i + 1 if i + 1 < WAVES.size() else PLAYER_WAVES
	else:
		_splash = (i + 1) % PLAYER_WAVES


func _contact(pos: Vector3, side: float, ground: Vector2) -> void:
	if not _enabled:
		return
	var base := _player.global_basis
	var yaw := -0.084 * side + _rng.randf_range(-0.034, 0.034)
	var pose := to_local(pos)
	var contact := Transform3D(global_basis.inverse() * base.rotated(Vector3.UP, yaw), pose)
	var loud := _player.last_step_loudness
	var energy := 0.24 + 0.76 * loud
	if ground.y >= 0.5:
		Sfx.play_at("step_puddle", pos, loud, self)
		kick(contact, pos, energy, false)
		return
	Sfx.play_at("step_mud", pos, loud * _wet, self)
	batch.set_instance_transform(_cursor, contact)
	batch.set_instance_custom_data(_cursor, Color(elapsed.x, elapsed.y, _rng.randf(), side))
	batch.visible_instance_count = mini(batch.visible_instance_count + 1, CAPACITY)
	_cursor = (_cursor + 1) % CAPACITY
