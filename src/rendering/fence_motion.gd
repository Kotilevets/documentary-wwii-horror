extends Node3D
## Visual spans of the field and transit camp fences. Posts, the invisible
## barriers, the fork and the gap's interaction and injury all stay in place.
const WIRE := """
shader_type spatial;
render_mode cull_disabled;
instance uniform vec2 vibration = vec2(0.0);

void vertex() {
	// Each ring and its tied barbs have the same weight. Both ends are
	// fixed to their posts. Only the lowest strand rides over the sleeve.
	VERTEX.y += vibration.x * UV.x * UV.y;
	VERTEX.z += vibration.y * UV.x * (1.0 - 0.63 * UV.y);
}

void fragment() {
	float iron = COLOR.r;
	ALBEDO = vec3(iron);
	METALLIC = 0.56;
	ROUGHNESS = 0.49;
	EMISSION = vec3(0.05 * iron);
}
"""
static var _forms: Dictionary[String, ArrayMesh] = {}
static var _metal: ShaderMaterial
var gap_lift := 0.0
var peak := 0.0
var _gap: WireGap
var _boy: Player
var _guards: Array[Enemy] = []
var _positions: Array[Vector3] = []
var _original: Array[CSGBox3D] = []
var _bays: Array[MeshInstance3D] = []
var _half: Array[float] = []
var _offset: Array[Vector2] = []
var _speed: Array[Vector2] = []
var _opening := -1


static func attach(level: LevelBase) -> void:
	if level.has_node("FenceMotion"):
		return
	var fence = new()
	fence.name = "FenceMotion"
	level.add_child(fence)
	fence._build(level)


func _build(level: LevelBase) -> void:
	_boy = level.player
	_gap = level.get_node("Layout/FieldWire/WireGap")
	for child in level.get_children():
		var man := child as Enemy
		if man and man.gait and man.gait.body == Gait.Body.HUMAN:
			_guards.append(man)
	_spans(_gap.get_parent(), false)
	_spans(level.get_node("Layout/Camp"), true)
	GameState.settings_changed.connect(_refresh)
	Perception.suppression_changed.connect(_refresh)
	_refresh()


## Use the positions of the posts themselves. The opening omits a post,
## making a double span. A separate mesh for each span keeps the ends pinned.
func _spans(fence: Node, camp: bool) -> void:
	var rows := PackedFloat32Array([0.5, 1.1, 1.7, 2.3] if camp else [0.3, 0.65, 1.0, 1.25])
	for child in fence.get_children():
		var wire := child as CSGBox3D
		if not wire or wire.use_collision or wire.size.y > 0.025 or wire.size.z > 0.025:
			continue
		_original.append(wire)
		if not is_equal_approx(wire.position.y, rows[0]):
			continue
		var pins: Array[float] = []
		for piece in fence.get_children():
			var post := piece as CSGBox3D
			if not post or not post.use_collision or post.size.x > 0.16 or post.size.z > 0.16:
				continue
			var local := wire.to_local(post.global_position)
			if absf(local.z) < 0.025 and absf(local.x) <= 0.5 * wire.size.x + 0.025:
				pins.append(local.x)
		pins.sort()
		for j in pins.size() - 1:
			var width := pins[j + 1] - pins[j]
			if width < 0.1: # shared corner posts
				continue
			var span := MeshInstance3D.new()
			span.mesh = _form(rows, width)
			span.extra_cull_margin = 0.12
			span.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			add_child(span)
			span.global_transform = wire.global_transform.translated_local(
					Vector3(pins[j] + width * 0.5, -rows[0], 0))
			var point := span.to_local(_gap.global_position)
			if not camp and absf(point.x) < width * 0.5:
				_opening = _bays.size()
			_bays.append(span)
			_half.append(width * 0.5)
			_offset.append(Vector2.ZERO)
			_speed.append(Vector2.ZERO)


func _refresh() -> void:
	visible = GameState.flag("scenery")
	for wire in _original:
		wire.visible = not visible
	var moving := visible and not GameState.flag("reduce_motion") and not Perception.is_suppressed()
	set_physics_process(moving)
	if not moving:
		peak = 0.0
		gap_lift = 0.0
		_offset.fill(Vector2.ZERO)
		_speed.fill(Vector2.ZERO)
		for span in _bays:
			span.set_instance_shader_parameter(&"vibration", Vector2.ZERO)


func _exit_tree() -> void:
	for wire in _original:
		if is_instance_valid(wire) and wire.is_inside_tree():
			wire.show()


func _physics_process(dt: float) -> void:
	advance(dt)


## Walking close to the fence presses the wire away from the passer-by.
## Never carry a deflection over a post into the next span.
func _brush(i: int, at: Vector3) -> float:
	var p := _bays[i].to_local(at)
	if absf(p.z) > 0.47 or absf(p.y) > 0.22:
		return 0.0
	var free := smoothstep(0.07, 0.52, _half[i] - absf(p.x))
	return -signf(p.z) * free * minf(0.061, (0.47 - absf(p.z)) * 0.52)


func _target(i: int) -> Vector2:
	var target := Vector2.ZERO
	if _boy.crawling:
		if i == _opening and not (_gap.busy and _gap._cut_done):
			var point := _gap.to_local(_boy.global_position)
			if absf(point.x) < 0.36:
				target.x = 0.052 * (1.0 - smoothstep(0.03, 0.28, absf(point.z)))
	for at in _positions:
		var bend := _brush(i, at)
		if absf(bend) > absf(target.y):
			target.y = bend
	return target


func advance(dt: float) -> void:
	if not visible or GameState.flag("reduce_motion") or Perception.is_suppressed():
		return
	_positions.clear()
	if not _boy.crawling and not _boy.is_hidden:
		_positions.append(_boy.global_position)
	for guard in _guards:
		if is_instance_valid(guard) and guard.is_visible_in_tree() and guard.can_process():
			_positions.append(guard.global_position)
	# Exact damped oscillation. The strand slips free at the real tear,
	# independently of crawl speed or direction. Pausing freezes the phase.
	var decay := exp(-6.8 * dt)
	var c := cos(32.0 * dt)
	var s := sin(32.0 * dt)
	peak = 0.0
	for i in _bays.size():
		var target := _target(i)
		if target == Vector2.ZERO and _offset[i] == Vector2.ZERO and _speed[i] == Vector2.ZERO:
			continue
		var x := _offset[i] - target
		var b := (_speed[i] + x * 6.8) / 32.0
		_offset[i] = target + decay * (x * c + b * s)
		_speed[i] = decay * (_speed[i] * c - (32.0 * x + 6.8 * b) * s)
		# The fork catches the return stroke just below the resting wire.
		if i == _opening and _offset[i].x < -0.003:
			_offset[i].x = -0.003
			_speed[i].x = absf(_speed[i].x) * 0.51
		if target == Vector2.ZERO and _offset[i].length() < 0.0004 and _speed[i].length() < 0.009:
			_offset[i] = Vector2.ZERO
			_speed[i] = Vector2.ZERO
		peak = maxf(peak, _offset[i].length())
		if i == _opening:
			gap_lift = _offset[i].x
		_bays[i].set_instance_shader_parameter(&"vibration", _offset[i])


## A twisted six-sided core and little turns of binding wire with tapered
## ends. Construct once for each combination of fence and post spacing.
static func _form(rows: PackedFloat32Array, width: float) -> ArrayMesh:
	var key := "%d:%d" % [roundi(100 * rows[0]), roundi(1000 * width)]
	if _forms.has(key):
		return _forms[key]
	if _metal == null:
		var shader := Shader.new()
		shader.code = WIRE
		_metal = ShaderMaterial.new()
		_metal.shader = shader
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_metal)
	var sides := 6
	var segments := ceili(width / 0.044)
	var ties := floori(width / 0.29)
	var first := 0
	for k in rows.size():
		var h := rows[k]
		var bottom := k == 0
		var slack := 0.0 if bottom else 0.011 + 0.004 * k
		for j in segments + 1:
			var u := float(j) / segments
			var x := (u - 0.5) * width
			var w := sin(u * PI)
			for side in sides:
				var a := TAU * side / sides + x * 17.0
				var n := Vector3(0, cos(a), sin(a))
				var r := 0.009 if side % 3 == 0 else 0.0065
				tool.set_normal(n)
				tool.set_color(Color.WHITE * (0.32 if side % 3 == 0 else 0.18))
				tool.set_uv(Vector2(w, 1.0 if bottom else 0.0))
				tool.add_vertex(Vector3(x, h - slack * w, 0) + n * r)
		_join(tool, first, segments, sides)
		first += sides * (segments + 1)
		for j in ties:
			var u := (j + 0.42 + 0.12 * sin(13.5 * j + 4.0 * k)) / ties
			var w := sin(u * PI)
			var centre := Vector3((u - 0.5) * width, h - slack * w, 0)
			var phase := 2.4 * j + 0.7 * k
			for turn in 11:
				var a := phase + turn * PI * 0.33
				var normal := Vector3(0, cos(a), sin(a))
				var end := turn == 0 or turn == 10
				var r := 0.052 if end else 0.011
				var x := (turn - 5) * (0.0075 if end else 0.0026)
				var p := centre + Vector3.RIGHT * x + r * normal
				var radius := 0.00038 if end else 0.0038
				for corner in 3:
					var n := Vector3.RIGHT.rotated(Vector3(0, -normal.z, normal.y), TAU * corner / 3)
					tool.set_uv(Vector2(w, 1.0 if bottom else 0.0))
					tool.set_normal(n)
					tool.set_color(Color(0.38, 0.38, 0.38))
					tool.add_vertex(p + radius * n)
			_join(tool, first, 10, 3)
			first += 33
	var mesh := tool.commit()
	_forms[key] = mesh
	return mesh


static func _join(tool: SurfaceTool, first: int, segments: int, sides: int) -> void:
	for j in segments:
		var row := first + j * sides
		for side in sides:
			var a := row + side
			var b := row + (side + 1) % sides
			for idx: int in [a, a + sides, b, b, a + sides, b + sides]:
				tool.add_index(idx)
