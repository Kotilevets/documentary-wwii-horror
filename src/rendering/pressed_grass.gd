extends MultiMeshInstance3D
## Act II, grass fringing the crawl and two stretches of the guard's beat.
## Its flattened shape belongs only to this draw. No scent or noise events.
const FOLD := preload("res://src/rendering/shaders/pressed_grass.gdshader")
const CAMP := [Vector2(-3.2, -90), Vector2(-3.2, -106)]
static var _tuft: ArrayMesh
var _actors: Array[Node3D] = []
var _previous: Dictionary[Node3D, Vector2] = {}
var _roots := PackedVector2Array()
var _load := PackedVector2Array()
var _bend := PackedVector2Array()
var _mat := ShaderMaterial.new()
var _gap: Vector2
var _time := 0.0
var _recovering := false


static func attach(level: LevelBase) -> void:
	if level.has_node("PressedGrass"):
		return
	var bed = new()
	bed.name = "PressedGrass"
	level.add_child(bed)
	bed._plant(level)


func _plant(level: LevelBase) -> void:
	var wire := level.get_node("Layout/FieldWire/WireGap") as WireGap
	_gap = Vector2(wire.global_position.x, wire.global_position.z)
	_actors.append(level.player)
	for child in level.get_children():
		var man := child as Enemy
		if man and man.gait and man.gait.body == Gait.Body.HUMAN:
			_actors.append(man)
	if _tuft == null:
		_tuft = _make_tuft()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31817
	var poses: Array[Transform3D] = []
	# Keep the middle of the scrape, forked stick and low sightline open.
	for side: float in [-1.0, 1.0]:
		_strip(poses, rng, _gap + Vector2(0.61 * side, 0), Vector2(0.27, 2.92), 3, 21, 0.66)
		_strip(poses, rng, _gap + Vector2(0, 1.09 * side), Vector2(0.93, 0.56), 8, 4, 0.36)
	for p: Vector2 in CAMP:
		_strip(poses, rng, p, Vector2(0.99, 2.27), 6, 14, 0.81)
	_load.resize(poses.size())
	_bend.resize(poses.size())
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _tuft
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
		batch.set_instance_custom_data(i, Color(0, 0, 0))
	multimesh = batch
	_mat.shader = FOLD
	material_override = _mat
	extra_cull_margin = 0.55
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	GameState.settings_changed.connect(_refresh)
	Perception.suppression_changed.connect(_refresh)
	_refresh()


func _strip(poses: Array[Transform3D], rng: RandomNumberGenerator, centre: Vector2, extent: Vector2,
		cols: int, rows: int, height: float) -> void:
	for row in rows:
		for col in cols:
			var u := (col + rng.randf()) / cols
			var v := (row + rng.randf()) / rows
			var p := centre + (Vector2(u, v) - Vector2.ONE * 0.5) * extent
			var edge := maxf(absf(u - 0.5), absf(v - 0.5)) * 2.0
			var outer := smoothstep(0.5, 1.0, edge)
			# Sparser outlying clumps, staggered rather than cut along a line.
			var drift := Vector2.from_angle(rng.randf() * TAU)
			p += drift * outer * rng.randf_range(0.04, 0.48)
			if centre.distance_squared_to(_gap) > 4.0:
				p.x += 0.14 * sin(4.5 * p.y) + 0.044 * sin(8.7 * p.y)
			elif absf(p.x - _gap.x) < 0.46 and absf(p.y - _gap.y) < 0.77:
				continue
			if outer > 0.73 and rng.randf() < 0.22:
				continue
			var scale_xz := rng.randf_range(0.56, 0.86)
			var scale_y := height * rng.randf_range(0.45, 1.12) * (1.0 - 0.46 * outer)
			var turn := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			var pose := turn.scaled(Vector3(scale_xz, scale_y, scale_xz))
			poses.append(Transform3D(pose, to_local(Vector3(p.x, 0.0, p.y))))
			_roots.append(p)


## A few splayed, tapering leaves and one fine ear. The roots start
## below the terrain and narrow into the crown of the plant.
static func _make_tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 16852
	var start := 0
	for i in 12:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var side := out.cross(Vector3.UP)
		var root := out * rng.randf_range(0.009, 0.116) - Vector3.UP * 0.029
		var reed := i == 0
		var low := i >= 9
		var h := 0.42 if reed else rng.randf_range(0.15, 0.34)
		var reach := 0.061 if reed else rng.randf_range(0.086, 0.24)
		var width := 0.0027 if reed else rng.randf_range(0.0043, 0.0081)
		var tone := rng.randf_range(0.067, 0.194)
		if low:
			h = 0.115
			reach *= 1.28
		var end := root
		var sections := 3 if low else 4
		for j in sections + 1:
			var t := float(j) / sections
			var arch := t * t * (0.03 if reed else (0.58 if low else 0.29))
			end = root + Vector3.UP * h * (t + arch * (1.0 - 1.8 * t)) + out * reach * t * t
			var edge := side.rotated(Vector3.UP, 0.55 * t) * width * (1.0 - 0.96 * t * t)
			var n := (Vector3.UP + out * 2.0 * t * reach / h).cross(edge).normalized()
			st.set_normal(n)
			st.set_uv(Vector2(tone * 0.72, t))
			st.add_vertex(end - edge)
			st.set_uv(Vector2(tone, t))
			st.add_vertex(end + edge)
			if j > 0:
				var p := start + 2 * (j - 1)
				for k in [0, 1, 2, 1, 3, 2]:
					st.add_index(p + k)
		start += 2 * (sections + 1)
		if reed:
			start = _ear(st, start, end, out, side)
	return st.commit()


static func _ear(st: SurfaceTool, start: int, top: Vector3, out: Vector3, side: Vector3) -> int:
	var along := (Vector3.UP + out * 0.31).normalized()
	for k in 8:
		var base := top - along * (0.011 * k)
		var husk := side.rotated(along, 2.64 * k)
		var point := base + along * 0.027 + husk * 0.009
		var mid := base.lerp(point, 0.4)
		var wing := husk * 0.0045
		st.set_normal(husk.cross(along))
		st.set_uv(Vector2(0.144, 1.0 - k * 0.026))
		st.add_vertex(base)
		st.add_vertex(mid - wing)
		st.set_uv(Vector2(0.235, 1.0 - k * 0.026))
		st.add_vertex(mid + wing)
		st.add_vertex(point)
		for index in [0, 2, 1, 1, 2, 3]:
			st.add_index(start + index)
		start += 4
	return start


func _refresh() -> void:
	visible = GameState.flag("scenery")
	var moving := visible and not GameState.flag("reduce_motion") and not Perception.is_suppressed()
	set_physics_process(moving)
	if moving:
		return
	_previous.clear()
	for i in _bend.size():
		if _bend[i] != Vector2.ZERO:
			multimesh.set_instance_custom_data(i, Color(0, 0, 0))
	_bend.fill(Vector2.ZERO)
	_recovering = false


## A crawl uses a tween, so a body can move with zero reported velocity.
## Take just the last short displacement. A teleport cannot draw a trail.
func _press(who: Node3D) -> bool:
	var pos := who.global_position
	var p := Vector2(pos.x, pos.z)
	var previous: Vector2 = _previous.get(who, p)
	_previous[who] = p
	if absf(pos.y) > 0.26 or (p.distance_squared_to(_gap) > 5.3
			and p.distance_squared_to(CAMP[0]) > 5.3 and p.distance_squared_to(CAMP[1]) > 5.3):
		return false
	var direction := p - previous
	if direction.length_squared() < 0.000001 or direction.length_squared() > 0.42:
		direction = Vector2(-who.global_basis.z.x, -who.global_basis.z.z)
	direction = direction.normalized()
	var crawl := who is Player and (who as Player).crawling
	var radius := 0.72 if crawl else 0.41
	for i in _roots.size():
		var offset := _roots[i] - p
		if offset.length_squared() > radius * radius:
			continue
		var amount := 1.0 - smoothstep(radius * 0.43, radius, offset.length())
		if amount <= _load[i].length():
			continue
		# Shoulders part the flanks, stems directly below fold forwards.
		var sideways := offset - direction * direction.dot(offset)
		_load[i] = (direction + sideways * (2.5 / radius)).normalized() * amount
	return true


func _physics_process(dt: float) -> void:
	advance(dt)


func advance(dt: float) -> void:
	if not visible or GameState.flag("reduce_motion") or Perception.is_suppressed():
		return
	_time += dt
	_mat.set_shader_parameter(&"seconds", _time)
	_load.fill(Vector2.ZERO)
	var nearby := false
	for who in _actors:
		if not is_instance_valid(who):
			continue
		if who is Player:
			if (who as Player).is_hidden:
				continue
		elif not who.is_visible_in_tree() or not who.can_process():
			continue
		nearby = _press(who) or nearby
	if not nearby and not _recovering:
		return
	var flatten := 1.0 - exp(-27.0 * dt)
	var spring := exp(-0.56 * dt)
	_recovering = false
	for i in _bend.size():
		var old := _bend[i]
		var target := _load[i]
		if old == Vector2.ZERO and target == Vector2.ZERO:
			continue
		var next := old * spring
		if target.length_squared() > old.length_squared():
			next = old.lerp(target, flatten)
		elif target.length_squared() > next.length_squared():
			next = old.normalized() * target.length()
		if next.length_squared() < 0.000025:
			next = Vector2.ZERO
		else:
			_recovering = true
		if next != old:
			_bend[i] = next
			multimesh.set_instance_custom_data(i, Color(next.x, next.y, 0))


## Peak bend within a boot length, for the deterministic field checks.
func pressure_at(point: Vector3) -> float:
	var peak := 0.0
	var p := Vector2(point.x, point.z)
	for i in _roots.size():
		if p.distance_squared_to(_roots[i]) <= 0.09:
			peak = maxf(peak, _bend[i].length())
	return peak
