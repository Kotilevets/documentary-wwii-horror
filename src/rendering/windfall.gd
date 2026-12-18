extends RefCounted
## Dress the three existing forest-path obstacles. The original CSG keeps
## casting shadows and supplying collision, sight and navigation.
## These meshes have no distance cutoff: the trail is visible from its end.

const TIMBER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 p;
void vertex() {
	p = VERTEX;
}
void fragment() {
	float grey = UV.x;
	if (UV.y > 1.5) {
		vec2 grain = p.yz * vec2(1.0, 0.94);
		float r = length(grain + vec2(0.06, 0.019));
		float ring = sin(196.0 * r + 0.76 * sin(grain.y * 45.0));
		grey *= 0.91 + 0.09 * ring;
	} else if (UV.y > 0.5) {
		vec2 coords = vec2(atan(p.z, p.y) / 6.2831853, p.x * 0.38);
		vec3 fibres = texture(bark, coords).rgb;
		float grain = dot(fibres, vec3(0.2126, 0.7152, 0.0722));
		grey *= clamp(grain / 0.108, 0.28, 2.45);
	} else if (UV.y < -0.5) {
		vec3 coverage = texture(bark, p.xz * 0.63 + vec2(0.7, 0.5) * p.y).rgb;
		grey *= clamp(0.51 + coverage.g * 6.42, 0.61, 1.71);
	}
	ALBEDO = vec3(grey);
	ROUGHNESS = 0.97;
	EMISSION = ALBEDO * (UV.y < 0.5 ? 0.152 : 0.074);
}
"""
const UP := Vector3.UP
static var _cache: Dictionary = {}
static var _finish: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _blocks: Dictionary = {}


func show_foliage(active: bool) -> void:
	# Preserve the original shadow silhouette. Only the opaque face behind
	# the leaves is replaced, and only while this optional layer is on.
	for block: CSGBox3D in _blocks:
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if active else _blocks[block]


func attach(parent: Node3D, layout: Node3D) -> void:
	if not layout or parent.has_node("Windfall"):
		return
	var root := Node3D.new()
	root.name = "Windfall"
	for child in layout.get_children():
		var box := child as CSGBox3D
		if not box or not box.has_meta(&"windfall"):
			continue
		var log_shape := box.size.x > 3.0
		if not log_shape:
			_blocks[box] = box.cast_shadow
		if not _cache.has(box.size):
			_cache[box.size] = _build(box.size, log_shape)
		var cover := MeshInstance3D.new()
		cover.name = "Snag" if log_shape else "Thicket%d" % root.get_child_count()
		cover.transform = parent.global_transform.affine_inverse() * box.global_transform
		cover.mesh = _cache[box.size]
		cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cover.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(cover)
	parent.add_child(root)


func _build(size: Vector3, log_shape: bool) -> ArrayMesh:
	if _finish == null:
		var shader := Shader.new()
		shader.code = TIMBER
		_finish = ShaderMaterial.new()
		_finish.shader = shader
		_finish.set_shader_parameter(&"bark", preload("res://assets/textures/pbr/bark/albedo.png"))
	_rng.seed = 9662 + int(size.x * 100.0)
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_material(_finish)
	if log_shape:
		_trunk(size)
	else:
		_thicket(size * 0.5)
	_st.index()
	return _st.commit()


func _trunk(size: Vector3) -> void:
	var half := size.x * 0.5
	var radius := Vector2(size.y, size.z).length() * 0.5
	var prev := PackedVector3Array()
	for j in 9:
		var ring := PackedVector3Array()
		for i in 20:
			var a := i * TAU / 20.0
			var d := Vector3(0, cos(a), sin(a))
			var x := lerpf(-half, half, j / 8.0)
			if j == 0:
				x -= _rng.randf_range(0.016, 0.18)
			if j == 8:
				x += _rng.randf_range(0.013, 0.062)
			var r := radius + _rng.randf_range(0.013, 0.037) + (8 - j) * 0.004
			ring.append(Vector3.RIGHT * x + d * r)
		for i in 20:
			var n := (i + 1) % 20
			if j > 0:
				var grey := 0.085 + 0.025 * cos(i * 1.4) + ring[i].y * 0.08
				_face(prev[i], ring[i], ring[n], grey, 1)
				_face(prev[i], ring[n], prev[n], grey * 0.94, 1)
			if j == 0 or j == 8:
				var sign_x := -1.0 if j == 0 else 1.0
				var core := Vector3.RIGHT * (half + 0.012) * sign_x
				var a := core.lerp(ring[i], 0.87)
				var b := core.lerp(ring[n], 0.87)
				_face(a, ring[i], ring[n], 0.075)
				_face(a, ring[n], b, 0.054)
				_face(a, b, core, _rng.randf_range(0.204, 0.26), 2)
				if i % 4 == 1:
					var crack := Vector3.RIGHT * sign_x * 0.002
					_face(a + crack, a.lerp(b, 0.16) + crack, a.lerp(core, 0.69) + crack, 0.035)
		prev = ring
	# Stubs rise irregularly, with one broken fork on the near side.
	for i in 9:
		var d := UP.rotated(Vector3.RIGHT, _rng.randf_range(-1.39, 1.55))
		var p := Vector3.RIGHT * (-1.88 + i * 0.423) + d * 0.25
		var tip := p + d * _rng.randf_range(0.24, 0.42) + Vector3.RIGHT * 0.17
		_stick(p, tip, 0.09, 0.034)
		if i % 3 == 0:
			_stick(p.lerp(tip, 0.66), tip + d * 0.085 - Vector3.RIGHT * 0.143, 0.026, 0.009)


# A broad, uneven mass of shade behind the individual leaf sprays.
func _thicket(ext: Vector3) -> void:
	var previous := PackedVector3Array()
	var ring := PackedVector3Array()
	var centre := UP * (ext.y * 1.06)
	for layer in 4:
		ring = PackedVector3Array()
		for i in 20:
			var angle := PI * 0.25 + i * TAU / 20.0
			var d := Vector3(cos(angle), 0, sin(angle))
			var box_edge := d * ext / pow(pow(absf(d.x), 3.3) + pow(absf(d.z), 3.3), 1.0 / 3.3)
			var high := 0.12 * sin(angle * 3.0 + ext.x * 2.8) + 0.09 * cos(angle * 5.0)
			var h := -ext.y - 0.048
			var pad := _rng.randf_range(-0.09, 0.036)
			if layer == 1:
				h = ext.y * _rng.randf_range(-0.28, 0.21)
				pad += 0.065
			elif layer == 2:
				h = ext.y * 0.67 + high
				box_edge *= _rng.randf_range(0.69, 0.96)
			elif layer == 3:
				h = ext.y + high + _rng.randf_range(-0.12, 0.06)
				box_edge *= _rng.randf_range(0.28, 0.54)
			ring.append(box_edge + UP * h + d * pad)
		for i in 20:
			var k := (i + 1) % 20
			if layer > 0:
				var g := _rng.randf_range(0.013, 0.029) * layer
				_face(previous[i], ring[i], ring[k], g, -1.0)
				_face(previous[i], ring[k], previous[k], g * 0.76, -1.0)
				_spray(ring[i], layer)
				_spray(previous[i].lerp(ring[k], 0.49), layer)
				_spray(ring[i].lerp(ring[k], 0.46), layer)
				_spray(previous[i].lerp(ring[i], 0.39), layer)
				if layer == 2 and i % 2 == 0:
					var shoot := ring[i] + UP * _rng.randf_range(0.27, 0.61)
					shoot += (ring[i] * Vector3(1, 0, 1)) * 0.18
					_stick(ring[i], shoot, 0.016, 0.005)
					_spray(shoot, 3)
					_spray(shoot.lerp(ring[i], 0.41), 3)
			if layer == 3:
				_face(ring[i], ring[k], centre, _rng.randf_range(0.036, 0.083))
		previous = ring
	# Lower, bare runners come out of the shaded core, turn and fork.
	for i in 15:
		var d := Vector3.RIGHT.rotated(UP, i * TAU / 15.0)
		var side := d.cross(UP)
		var edge := d * ext * 0.97
		var root := edge * 0.83 - UP * (ext.y + 0.018)
		var knee := edge + d * 0.256 - UP * ext.y * 0.53
		var end := knee + side * 0.24 + UP * _rng.randf_range(0.31, 0.83)
		_spray(end, 2)
		_stick(root, knee, 0.033, 0.018)
		_stick(knee, end, 0.019, 0.006)
		_stick(knee, knee - side * 0.105 + UP * 0.254, 0.014, 0.004)


func _spray(p: Vector3, layer: int) -> void:
	var out := Vector3(p.x, 0, p.z).normalized()
	var side := out.cross(UP)
	var stem := p - out * 0.037 - UP * 0.045
	var tip := p + out * _rng.randf_range(0.08, 0.25) + side * _rng.randf_range(-0.17, 0.17)
	tip.y += _rng.randf_range(-0.033, 0.184) - 0.012 * layer
	_face(stem - side * 0.011, stem + side * 0.011, tip, 0.061)
	for i in 6:
		var axis := out.rotated(UP, i * 2.4)
		var neck := stem.lerp(tip, 0.2 + i * 0.149)
		var end := neck + axis * _rng.randf_range(0.105, 0.229) + UP * _rng.randf_range(-0.087, 0.082)
		var mid := neck.lerp(end, 0.48)
		var edge := axis.cross(UP) * _rng.randf_range(0.045, 0.096)
		var g := _rng.randf_range(0.072, 0.197) * (0.63 + 0.2 * layer)
		_face(neck, mid + edge - UP * 0.032, end, g)
		_face(neck, end, mid - edge - UP * 0.032, g * 0.69)


func _stick(a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var axis := a.direction_to(b)
	var x := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else UP).normalized()
	for i in 5:
		var u := x.rotated(axis, i * TAU / 5.0)
		var v := x.rotated(axis, (i + 1) * TAU / 5.0)
		_face(a + u * ra, b + u * rb, a + v * ra, 0.05)
		_face(a + v * ra, b + u * rb, b + v * rb, 0.079)
		_face(b + u * rb, b + v * rb, b, 0.189)


func _face(a: Vector3, b: Vector3, c: Vector3, tone: float, grain := 0.0) -> void:
	_st.set_normal((c - a).cross(b - a).normalized())
	_st.set_uv(Vector2(tone, grain))
	_st.add_vertex(a)
	_st.add_vertex(b)
	_st.add_vertex(c)
