extends Node3D
## Loose ballast on the camp guard's beat and on both turns of the burned
## village round. Only the stones under the boot move. No physics bodies,
## extra footsteps, player evidence or changes to the navigation surface.
signal scuffed(at: Vector3, strength: float)

const GRAVITY := 9.81
const RECOVERY := 0.20
const MAX_CHIPS := 4
var kick_count := 0
var flying: int:
	get:
		return _skips.size()
var _rest := 0.0
var _rng := RandomNumberGenerator.new()
var _beds: Array[Bed] = []
var _skips: Array[Skip] = []


static func attach(level: LevelBase) -> void:
	if level.has_node("LooseStones"):
		return
	var gravel = new()
	gravel.name = "LooseStones"
	level.add_child(gravel)
	gravel._prepare(level)


func _prepare(level: LevelBase) -> void:
	_rng.seed = 132679
	var flint := _chip()
	_scatter(flint, Vector3(-3.2, 0, -96.5), 4.7)
	_scatter(flint, Vector3(-2.78, 0, -30), 3.2)
	_scatter(flint, Vector3(2.78, 0, -30), 3.7)
	for child in level.get_children():
		var man := child as Enemy
		if man and man.gait and man.gait.body == Gait.Body.HUMAN:
			man.gait.stepped.connect(_step.bind(man))
	GameState.settings_changed.connect(_refresh)
	Perception.suppression_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = GameState.flag("scenery")
	if not visible or GameState.flag("reduce_motion") or Perception.is_suppressed():
		for skip in _skips:
			skip.land()
		_skips.clear()
		_rest = 0.0


func _step(at: Vector3, boards: bool, man: Enemy) -> void:
	if _rest > 0.0 or boards or not can_process() or not is_visible_in_tree() or Perception.is_suppressed() \
			or not man.is_visible_in_tree() or not man.can_process():
		return
	var foot := man.gait.boot_contact(at)
	if absf(foot.y) > 0.15:
		return
	var run := clampf(inverse_lerp(man.gait.walk_speed, man.gait.run_speed, man.gait.speed), 0.0, 1.0)
	for bed in _beds:
		if not bed.area.has_point(Vector2(foot.x, foot.z)):
			continue
		var ids: Array[int] = []
		var outside := 1.0 if man.gait.cycle_fraction() >= 0.5 else -1.0
		var edge := -INF
		var outer := 0
		var here := foot - bed.position
		here.y = 0.0
		var inv := man.global_basis.transposed()
		for i in bed.poses.size():
			var d := inv * (bed.poses[i].origin - here)
			if absf(d.x) < 0.11 and absf(d.z) < 0.17 and not bed.busy.has(i):
				# The outer edge of the sole kicks one chip clear of the boot.
				if d.x * outside > edge:
					edge = d.x * outside
					outer = ids.size()
				ids.append(i)
		if ids.is_empty():
			return
		_rest = RECOVERY
		kick_count += 1
		scuffed.emit(foot, lerpf(0.58, 1.0, run))
		if GameState.flag("reduce_motion"):
			return
		# A private stream keeps this independent of gameplay RNG. Each
		# piece leaves its original place and settles where it came down.
		for j in mini(ids.size(), MAX_CHIPS):
			var id: int = ids.pop_at(outer if j == 0 else _rng.randi_range(0, ids.size() - 1))
			var d := inv * (bed.poses[id].origin - here)
			var kick := Skip.new()
			kick.bed = bed
			kick.id = id
			bed.busy.append(id)
			var force := (1.0 + run * 0.27) * _rng.randf_range(0.77, 1.12)
			var side := 1.0 if d.x >= 0.0 else -1.0
			var lateral := 0.84 if j == 0 else 0.61
			kick.drift = man.global_basis * Vector3(side * lateral, 0, d.z * 2.4 - 0.32) * force
			kick.lift = force * (1.18 if j == 0 else _rng.randf_range(0.34, 0.81))
			kick.turn = side * _rng.randf_range(0.82, 3.4)
			_skips.append(kick)
		return


func _physics_process(dt: float) -> void:
	advance(dt)


func advance(dt: float) -> void:
	_rest = maxf(0.0, _rest - dt)
	for i in range(flying - 1, -1, -1):
		if _skips[i].move(dt):
			_skips.remove_at(i)


class Bed extends MultiMeshInstance3D:
	var area: Rect2
	var poses: Array[Transform3D] = []
	var busy: Array[int] = []


class Skip:
	var bed: Bed
	var id: int
	var drift: Vector3
	var lift: float
	var turn: float
	var age := 0.0

	## The first arc ends on the ground. The one short bounce loses
	## both normal and tangential speed. Solve both from the contact
	## time so even a long frame leaves the same settled position.
	func move(dt: float) -> bool:
		age += dt
		var flight := 2.0 * lift / GRAVITY
		var t := minf(age, flight)
		var bounce := clampf(age - flight, 0.0, flight * 0.31)
		var travel := t + 0.43 * bounce
		var k := travel / (flight * (1.0 + 0.43 * 0.31))
		var rise := t * (lift - 0.5 * GRAVITY * t) + bounce * (lift * 0.31 - 0.5 * GRAVITY * bounce)
		var pose := bed.poses[id]
		pose.origin += drift * travel + Vector3.UP * rise
		# The road is raised two centimetres. Keep ballast on the verge.
		var x := pose.origin.x + bed.position.x
		pose.origin.x = signf(x) * maxf(absf(x), 2.04) - bed.position.x
		pose.basis = pose.basis.rotated(Vector3.UP, turn * k)
		pose.basis = pose.basis.rotated(Vector3.RIGHT, sin(PI * k) * turn * 0.53)
		bed.multimesh.set_instance_transform(id, pose)
		if age < flight * 1.31:
			return false
		bed.poses[id] = pose
		bed.busy.erase(id)
		return true

	func land() -> void:
		move(1.0)


func _scatter(flint: ArrayMesh, centre: Vector3, length: float) -> void:
	var bed := Bed.new()
	bed.position = centre
	bed.area = Rect2(Vector2(centre.x - 0.72, centre.z - length * 0.5 - 0.25), Vector2(1.44, length + 0.5))
	bed.visibility_range_end = 17.0
	bed.visibility_range_end_margin = 1.5
	bed.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)
	_beds.append(bed)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = flint
	batch.use_colors = true
	# Irregular margins and small clusters of chips between larger stones.
	for row in ceili(length / 0.072):
		var z := row * 0.072 - length * 0.5
		var middle := 0.07 * sin(3.2 * z) + 0.045 * cos(5.1 * z)
		var spread := 0.36 + 0.083 * cos(3.8 * z)
		for col in range(-7, 8):
			var x := middle + col * 0.069
			var border := maxf(absf(x - middle) - spread, absf(z) - length * 0.5 + 0.21)
			if _rng.randf() < 0.87 * smoothstep(-0.15, 0.17, border):
				continue
			var pos := Vector3(x + _rng.randf_range(-0.027, 0.027), 0.0, z + _rng.randf_range(-0.03, 0.03))
			var grain := _rng.randf()
			var radius := 0.009 + 0.025 * grain * grain
			var size := Vector3(radius, radius * _rng.randf_range(0.48, 1.06), radius * _rng.randf_range(0.51, 1.18))
			var turn := Basis(Vector3.UP, TAU * _rng.randf()) * Basis.from_scale(size)
			bed.poses.append(Transform3D(turn, pos))
	batch.instance_count = bed.poses.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i, bed.poses[i])
		var tone := _rng.randf_range(0.09, 0.49)
		batch.set_instance_color(i, Color(tone, tone, tone))
	bed.multimesh = batch


func _chip() -> ArrayMesh:
	var st := SurfaceTool.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var rim := [Vector3(1, 0, 0.07), Vector3(0.62, 0.05, 0.81), Vector3(-0.52, -0.02, 0.9),
			Vector3(-0.98, 0.1, 0.13), Vector3(-0.44, -0.13, -0.73), Vector3(0.57, 0.03, -0.9)]
	var apex := Vector3(0.22, 0.84, -0.09)
	for i in rim.size():
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		var c := a * 0.68 + Vector3(-0.13, 0.54, 0.12)
		var d := b * 0.68 + Vector3(-0.13, 0.54, 0.12)
		_facet(st, a, b, d, 0.60)
		_facet(st, a, d, c, 0.48)
		_facet(st, c, d, apex, 0.90)
		_facet(st, b, a, Vector3(0.06, -0.59, 0.07), 0.30)
	return st.commit()


func _facet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, shade: float) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	st.set_color(Color(shade, shade, shade))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
