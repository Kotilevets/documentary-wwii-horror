extends Node3D
## Low saplings beside the actual village rounds. Only the outer spray
## brushes the coat. No bodies, probes, audio events or path obstacles.
const TIP := Vector3(0.70, 1.03, 0)
const BEND := """
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
instance uniform vec2 deflection = vec2(0.0);

void vertex() {
	// Rotate about the rooted foot. The angle grows along the shoot;
	// twigs and their leaf stalks share the same bend at each junction.
	vec3 p = VERTEX - MODEL_MATRIX[3].xyz;
	float amount = length(deflection);
	vec2 d = deflection / max(amount, 0.00001);
	float a = amount * smoothstep(0.08, 1.21, length(p));
	float s = sin(a);
	float c = cos(a) - 1.0;
	float along = dot(p.xz, d);
	VERTEX.xz += d * (along * c + p.y * s);
	VERTEX.y += p.y * c - along * s;
	float facing = dot(NORMAL.xz, d);
	NORMAL.xz += d * (facing * c + NORMAL.y * s);
	NORMAL.y += NORMAL.y * c - facing * s;
}

void fragment() {
	// Folded leaves have a narrow, pale rib. Bare wood uses UV.y = 1.
	float rib = 1.0 - smoothstep(0.0, 0.14, UV.y);
	ALBEDO = vec3(UV.x * (1.0 + 0.42 * rib));
	EMISSION = ALBEDO * 0.105;
	ROUGHNESS = 0.92;
}
"""
static var _forms: Array[ArrayMesh] = []
## Tip bending angles in world X/Z, in radians.
var offsets: Array[Vector2] = []
var _rates: Array[Vector2] = []
var _shoots: Array[MeshInstance3D] = []
var _men: Array[Enemy] = []


static func attach(level: LevelBase) -> void:
	if level.has_node("PatrolBrush"):
		return
	var bed = new()
	bed.name = "PatrolBrush"
	level.add_child(bed)
	bed._plant(level)


func _plant(level: LevelBase) -> void:
	for child in level.get_children():
		var man := child as Enemy
		if man and man.gait and man.gait.body == Gait.Body.HUMAN:
			_men.append(man)
	if _forms.is_empty():
		var shader := Shader.new()
		shader.code = BEND
		var material := ShaderMaterial.new()
		material.shader = shader
		for i in 2:
			_forms.append(Grower.new().make(material, 1532 + i))
	# Keep the forest path and the centre of the road clear. The last two
	# shoots lean into the diagonal stretches of the gendarme's round.
	_plant_one(Vector3(-8, 0, -23), Vector3.BACK)
	_plant_one(Vector3(9.4, 0, -23), Vector3.FORWARD)
	_plant_one(Vector3(1.6, 0, -9.4), Vector3(2, 0, 8).normalized())
	_plant_one(Vector3(-3, 0, -3.25), Vector3(9.5, 0, -2).normalized())
	GameState.settings_changed.connect(_refresh)
	Perception.suppression_changed.connect(_refresh)
	_refresh()


func _plant_one(path: Vector3, direction: Vector3) -> void:
	var shoot := MeshInstance3D.new()
	shoot.name = "Sapling%d" % _shoots.size()
	shoot.mesh = _forms[_shoots.size() % _forms.size()]
	shoot.position = path - direction * 0.90
	shoot.rotation.y = atan2(-direction.z, direction.x)
	shoot.extra_cull_margin = 0.57
	shoot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shoot.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(shoot)
	_shoots.append(shoot)
	offsets.append(Vector2.ZERO)
	_rates.append(Vector2.ZERO)


func _refresh() -> void:
	visible = GameState.flag("scenery")
	var moving := visible and not GameState.flag("reduce_motion") and not Perception.is_suppressed()
	set_physics_process(moving)
	if not moving:
		offsets.fill(Vector2.ZERO)
		_rates.fill(Vector2.ZERO)
		for shoot in _shoots:
			shoot.set_instance_shader_parameter(&"deflection", Vector2.ZERO)


func _physics_process(dt: float) -> void:
	advance(dt)


func _contact(shoot: MeshInstance3D) -> Vector2:
	var tip := shoot.to_global(TIP)
	var push := Vector2.ZERO
	for man in _men:
		if not is_instance_valid(man) or not man.is_visible_in_tree() or not man.can_process():
			continue
		var gap := tip - man.global_position
		if absf(gap.y - TIP.y) > 0.32:
			continue
		var away := Vector2(gap.x, gap.z)
		var overlap := 0.43 - away.length()
		if overlap <= push.length():
			continue
		if away.is_zero_approx():
			away = Vector2(-shoot.global_basis.x.x, -shoot.global_basis.x.z)
		push = away.normalized() * overlap
	return push


func advance(dt: float) -> void:
	if not visible or GameState.flag("reduce_motion") or Perception.is_suppressed():
		return
	# Exact damped spring over this step, including the free oscillation
	# when the coat releases the tip. No wall clock while paused.
	var decay := exp(-5.4 * dt)
	var c := cos(13.0 * dt)
	var s := sin(13.0 * dt)
	for i in _shoots.size():
		var shoot := _shoots[i]
		var target := _contact(shoot)
		if target == Vector2.ZERO and offsets[i] == Vector2.ZERO and _rates[i] == Vector2.ZERO:
			continue
		var x := offsets[i] - target
		var b := (_rates[i] + x * 5.4) / 13.0
		offsets[i] = target + decay * (x * c + b * s)
		_rates[i] = decay * (_rates[i] * c - (13.0 * x + 5.4 * b) * s)
		if target == Vector2.ZERO and offsets[i].length() < 0.0005 and _rates[i].length() < 0.006:
			offsets[i] = Vector2.ZERO
			_rates[i] = Vector2.ZERO
		shoot.set_instance_shader_parameter(&"deflection", offsets[i])


class Grower:
	const UP := Vector3.UP
	var _rng := RandomNumberGenerator.new()
	var _st := SurfaceTool.new()


	func make(material: ShaderMaterial, seed_value: int) -> ArrayMesh:
		_rng.seed = seed_value
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st.set_material(material)
		var root := Vector3(0, -0.024, 0)
		var foot := Vector3(0.07, 0.31, -0.04)
		var knee := Vector3(0.27, 0.67, 0.045)
		var fork := Vector3(0.46, 0.94, -0.025)
		_stick(root, foot, 0.028, 0.022)
		_stick(foot, knee, 0.023, 0.016)
		_stick(knee, fork, 0.017, 0.009)
		_stick(fork, TIP, 0.010, 0.003)
		_spray(fork, TIP)
		for i in 9:
			var start := foot.lerp(knee, 0.25 * i) if i < 4 else knee.lerp(fork, 0.20 * (i - 4))
			var angle := i * 2.4 + _rng.randf_range(-0.2, 0.2)
			var radial := Vector3(cos(angle), 0, sin(angle))
			var length := _rng.randf_range(0.19, 0.37)
			var joint := start + (radial * 0.53 + UP * 0.45) * length
			var end := joint + (radial * 0.35 + UP * _rng.randf_range(0.1, 0.79)) * length
			var spur := joint + (radial.cross(UP) * 0.31 + radial * 0.20 + UP * 0.26) * length
			_stick(start, joint, 0.009, 0.005)
			_stick(joint, end, 0.0054, 0.0016)
			_stick(joint, spur, 0.0037, 0.001)
			if i != 3:
				_spray(joint, end)
			if i % 2 == 0:
				_spray(joint, spur)
		_st.index()
		return _st.commit()


	func _stick(a: Vector3, b: Vector3, base: float, top: float) -> void:
		var axis := a.direction_to(b)
		var n := axis.cross(Vector3.BACK).normalized()
		for i in 5:
			var l := n.rotated(axis, i * TAU / 5.0)
			var r := n.rotated(axis, (i + 1) * TAU / 5.0)
			var grey := _rng.randf_range(0.039, 0.079)
			_face(a + l * base, b + l * top, a + r * base, grey)
			_face(a + r * base, b + l * top, b + r * top, grey)


	func _spray(a: Vector3, b: Vector3) -> void:
		var along := a.direction_to(b)
		var side := along.cross(UP).normalized()
		for j in 5:
			var p := a.lerp(b, 0.16 + 0.21 * j)
			var wing := side.rotated(along, j * 2.85 + _rng.randf_range(-0.29, 0.29))
			var out := (along * 0.66 + wing - UP * 0.38).normalized() * _rng.randf_range(0.085, 0.143)
			var edge := out.cross(UP).normalized() * out.length() * 0.24
			var rib := p + out * 0.58 + UP * 0.012
			var tip := p + out - UP * _rng.randf_range(0.009, 0.036)
			var grey := _rng.randf_range(0.112, 0.26)
			for signum: float in [-1.0, 1.0]:
				var shoulder := rib + edge * signum - UP * _rng.randf_range(0.005, 0.021)
				_face(p, rib, shoulder, grey, 0.0)
				_face(rib, tip, shoulder, grey, 0.0)
				grey *= 0.72


	func _face(a: Vector3, b: Vector3, c: Vector3, grey: float, rib := 1.0) -> void:
		_st.set_normal((c - a).cross(b - a).normalized())
		_st.set_uv(Vector2(grey, rib))
		_st.add_vertex(a)
		_st.add_vertex(b)
		_st.set_uv(Vector2(grey, 1.0))
		_st.add_vertex(c)
