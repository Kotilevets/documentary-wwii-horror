extends Node3D
## Pairs of curtains on the two inside rods. Share the cut of the cloth,
## not the time source or the material, between copies of the village.
const WIDTH := 28
const DROP := 24
const CLOTH := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 draft = vec3(0.0);

void vertex() {
	// In the local frame +Z is always into the room. One pin at the
	// top and a second one at the gathering cord leave two free spans.
	float u = UV.x;
	float v = UV.y;
	float side = sign(VERTEX.x);
	float t = draft.x;
	float phase = dot(MODEL_MATRIX[3].xz, vec2(0.52, -0.23)) + side * 0.79;
	float wave = sin(3.1 * t + phase - 5.2 * v);
	float ripple = sin(5.1 * t - 8.0 * v + 3.2 * u + phase);
	float pulse = draft.y * (0.73 + 0.20 * wave + 0.07 * ripple);
	float surge = draft.z * (0.96 - 0.14 * side + 0.08 * ripple);
	float upper = sin(3.141593 * clamp(v / 0.526, 0.0, 1.0));
	float hem = max((v - 0.566) / 0.434, 0.0);
	float free_edge = 1.0 - 0.45 * u;
	float sweep = (0.44 * pulse + 0.57 * surge) * free_edge;
	float lift = sweep * hem;
	// Follow an arc from the tie instead of stretching the hem.
	VERTEX.z += upper * upper * (pulse * 0.066 + surge * 0.094) * free_edge;
	VERTEX.z += 0.4 * hem * sin(lift);
	VERTEX.y += 0.4 * hem * (1.0 - cos(lift));
	VERTEX.x += side * (0.014 * upper * pulse + hem * hem * (
			0.044 * pulse + 0.084 * surge + 0.013 * ripple * draft.y));
}

float line(float dist, float width, float footprint) {
	return 1.0 - smoothstep(width - footprint, width + footprint, abs(dist));
}

void fragment() {
	vec2 px = max(fwidth(UV), vec2(0.0001));
	// Woven stripe, small row of embroidered lozenges and a turned hem.
	float cord = line(UV.y - 0.546, 0.020, px.y);
	float border = line(abs(UV.y - 0.915) - 0.037, 0.004, px.y);
	float thread = line(abs(UV.y - 0.915) - 0.047, 0.0016, px.y);
	vec2 needle = vec2(fract(UV.x * 6.0) - 0.5, (UV.y - 0.915) * 18.0);
	float diamond = abs(needle.x) + abs(needle.y);
	float stitch = line(diamond - 0.36, 0.055, 3.0 * px.x + 9.0 * px.y);
	stitch = max(stitch, line(diamond, 0.115, 3.0 * px.x + 9.0 * px.y));
	stitch *= 1.0 - smoothstep(0.007, 0.019, px.y);
	float edge = min(UV.x, 1.0 - UV.x);
	float seam = line(edge - 0.028, 0.006, px.x) + line(UV.y - 0.986, 0.003, px.y);
	float weave = sin(436.0 * UV.x) * (1.0 - smoothstep(0.003, 0.009, px.x));
	weave += cos(1210.0 * UV.y) * (1.0 - smoothstep(0.001, 0.004, px.y));
	float light = (0.31 + 0.165 * UV2.x) * (1.0 + 0.053 * weave);
	float ink = max(cord, max(stitch, border));
	light *= 1.0 - 0.76 * ink - 0.48 * thread - 0.20 * seam;
	ALBEDO = vec3(max(0.035, light));
	ROUGHNESS = 1.0;
}
"""

static var _pair: ArrayMesh
var _cloth: ShaderMaterial
var draft := Vector3.ZERO


func _ready() -> void:
	add_to_group(&"room_linen")
	if _pair == null:
		_pair = _folds()
	_cloth = ShaderMaterial.new()
	_cloth.shader = Shader.new()
	_cloth.shader.code = CLOTH
	_hang("Front", Vector3(-1.5, 1.5, 3.7), 0.0)
	_hang("West", Vector3(-2.8, 1.5, 6), PI * 0.5)


func set_draft(seconds: float, gust: float, shock: float) -> void:
	draft = Vector3(seconds, clampf(gust, 0, 1), clampf(shock, 0, 1))
	_cloth.set_shader_parameter(&"draft", draft)


func _hang(label: String, centre: Vector3, yaw: float) -> void:
	var pair := MeshInstance3D.new()
	pair.name = label
	pair.mesh = _pair
	pair.material_override = _cloth
	pair.position = centre
	pair.rotation.y = yaw
	pair.visibility_range_end = 19.0
	pair.extra_cull_margin = 0.43
	pair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pair)


## In local coordinates x = ±0.40 is the edge of the opening. The sill
## projects 236 mm from the wall. Let the skirt break over its outer lip.
func _folds() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var start := 0 if side < 0 else (WIDTH + 1) * (DROP + 1)
		for j in DROP + 1:
			var v := float(j) / DROP
			var tie := 1.0 - smoothstep(0.024, 0.46, absf(v - 0.546))
			var skirt := smoothstep(0.55, 1.0, v)
			var span := 0.302 - tie * 0.179 - 0.052 * skirt
			for i in WIDTH + 1:
				var u := float(i) / WIDTH
				var pleat := sin(7.5 * PI * u + 0.42 * side + v * (1.5 - u))
				var hem := (0.021 * u + 0.009 * pleat + side * 0.016) * skirt
				var x := 0.423 + 0.073 * tie + u * span
				var y := 0.457 - 0.947 * v + hem
				var z := 0.138 + 0.151 * smoothstep(0.48, 0.736, v)
				z += pleat * (0.027 - 0.018 * tie + 0.007 * skirt)
				if j == 0:
					z = 0.116
				surface.set_uv(Vector2(u, v))
				surface.set_uv2(Vector2(pleat * 0.5 + 0.5, 0))
				surface.add_vertex(Vector3(side * x, y, z))
				if i == 0 or j == 0:
					continue
				var p := start + j * (WIDTH + 1) + i
				var a := p - WIDTH - 2
				var b := a + 1 if side > 0 else p - 1
				var c := p - 1 if side > 0 else a + 1
				for index in [a, b, p, a, p, c]:
					surface.add_index(index)
	surface.generate_normals()
	return surface.commit()
