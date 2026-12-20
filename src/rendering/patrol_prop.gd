extends RefCounted
## An unmarked silhouette carried across the coat. One draw surface,
## no collision or interaction. +Y is up, -Z is forward. Local zero
## is the grip, with the supporting palm 0.355 m farther along the wood.
const REAR := Vector3(0, -0.112, 0.224)
const FRONT := Vector3(0, -0.036, -0.512)
static var _mesh: ArrayMesh
static var _finish: ShaderMaterial


static func build() -> MeshInstance3D:
	if _mesh == null:
		_mesh = Carving.new().make()
		_finish = ShaderMaterial.new()
		_finish.shader = Shader.new()
		_finish.shader.code = SURFACE
	var item := MeshInstance3D.new()
	item.name = "PatrolProp"
	item.mesh = _mesh
	item.material_override = _finish
	item.extra_cull_margin = 1.65
	return item


class Carving:
	var _v := PackedVector3Array()
	var _n := PackedVector3Array()
	var _c := PackedColorArray()
	var _idx := PackedInt32Array()
	var _steel := false

	func make() -> ArrayMesh:
		_stock()
		_steel = true
		_fittings()
		_loop(REAR * 1000.0, 17.0)
		_loop(FRONT * 1000.0, 20.0)
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _v
		data[Mesh.ARRAY_NORMAL] = _n
		data[Mesh.ARRAY_COLOR] = _c
		data[Mesh.ARRAY_INDEX] = _idx
		var shared := ArrayMesh.new()
		shared.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		return shared


	# Rows run from back to front in millimetres. Each row gives the
	# longitudinal position, half-width, bottom, top and surface tone.
	# A lower exponent squares the sides of an otherwise oval section.
	func _loft(rows: Array, steps := 12, exponent := 0.71, frame := Transform3D.IDENTITY) -> void:
		var start := _v.size()
		for row: Array in rows:
			var shade := float(row[4])
			var wear := smoothstep(0.23, 0.52, shade)
			for i in steps:
				var a := TAU * i / steps
				var x := signf(sin(a)) * pow(absf(sin(a)), exponent)
				var y := signf(cos(a)) * pow(absf(cos(a)), exponent)
				var p := Vector3(x * float(row[1]), lerpf(row[2], row[3], 0.5 + 0.5 * y), row[0])
				_v.append((frame * p) * 0.001)
				_c.append(Color(shade * (0.94 + 0.06 * y), wear, float(_steel)))
		for j in rows.size():
			var base := start + j * steps
			for i in steps:
				var k := base + i
				var right := base + (i + 1) % steps
				var tangent := _v[right] - _v[base + posmod(i - 1, steps)]
				var along := _v[k if j == rows.size() - 1 else k + steps] - _v[k if j == 0 else k - steps]
				_n.append(tangent.cross(along).normalized())
				if j < rows.size() - 1:
					_idx.append_array(PackedInt32Array([k, k + steps, right, right, k + steps, right + steps]))
		# Separate cap normals leave a crisp line on a rolled edge.
		for end in 2:
			var offset := start + end * steps * (rows.size() - 1)
			var cap := _v.size()
			for i in steps:
				var j := offset + (i if end == 0 else posmod(-i, steps))
				_v.append(_v[j])
				_n.append(frame.basis.z * (1.0 if end == 0 else -1.0))
				_c.append(_c[j])
			for i in range(1, steps - 1):
				_idx.append_array(PackedInt32Array([cap, cap + i, cap + i + 1]))


	func _rod(a: Vector3, b: Vector3, radius: float, shade: float, sides := 8) -> void:
		var frame := Transform3D(Basis(Quaternion(Vector3.FORWARD, a.direction_to(b))), a)
		_loft([[0, radius, -radius, radius, shade], [-a.distance_to(b), radius, -radius, radius, shade]],
				sides, 1.0, frame)


	func _loop(p: Vector3, height: float) -> void:
		# The webbing turns around the lower bar, not the top screw.
		for side: float in [-1, 1]:
			var corner := p + Vector3(19 * side, 0, 0)
			_rod(corner, corner + Vector3(-3 * side, 10, 0), 2.4, 0.37)
		_rod(p + Vector3(-19, 0, 0), p + Vector3(19, 0, 0), 2.3, 0.47)
		_rod(p + Vector3(-17, 10, 0), p + Vector3(17, 10, 0), 2.4, 0.29)
		_rod(p + Vector3.UP * 8, p + Vector3.UP * (height + 5), 5, 0.28)


	func _stock() -> void:
		# Tall, rounded heel falling into the palm swell, then a long
		# taper. The restrained bright patches follow polished wood.
		_loft([
			[284, 21, -103, 1, 0.31], [281, 24, -105, 3, 0.42],
			[265, 25, -103, 5, 0.46], [224, 25, -95, 8, 0.43],
			[163, 24, -80, 14, 0.45], [114, 22, -61, 17, 0.47],
			[102, 22, -55, 16, 0.48], [90, 21, -50, 9, 0.46],
			[75, 20, -47, 7, 0.44], [56, 19, -43, 9, 0.45],
			[39, 19, -38, 13, 0.48], [21, 19, -30, 17, 0.51],
			[0, 19, -24, 21, 0.49], [-26, 21, -22, 24, 0.44],
			[-51, 23, -22, 24, 0.40], [-105, 25, -22, 24, 0.44],
			[-186, 24, -22, 24, 0.43], [-224, 23, -21, 22, 0.41],
			[-310, 22, -21, 19, 0.49], [-355, 21, -20, 18, 0.47],
			[-406, 20, -19, 18, 0.41], [-489, 19, -16, 18, 0.44],
			[-547, 18, -15, 17, 0.35]], 16)
		_loft([[-243, 17, 15, 34, 0.39], [-250, 18, 13, 38, 0.44],
				[-362, 17, 13, 38, 0.48], [-511, 16, 13, 36, 0.41],
				[-541, 15, 12, 35, 0.32]])


	func _fittings() -> void:
		# Rounded end cap with a thin brighter lip and two inset studs.
		_loft([[291, 20, -100, 0, 0.21], [289, 24, -104, 3, 0.43],
				[285, 25, -106, 4, 0.23], [282, 25, -106, 4, 0.40]], 16)
		for y: float in [-86, -15]:
			_rod(Vector3(0, y, 289), Vector3(0, y, 292), 4, 0.47)
		# Bands wrap all the way around the stock and the raised wood.
		for z: float in [-406, -512, -548]:
			var r := 22.0 if z == -406 else 20.0
			var low := -21.0 if z == -406 else -18.0
			var high := 40.0 if z == -406 else 38.0
			_loft([[z + 9, r - 1, low + 1, high - 1, 0.45], [z + 8, r, low, high, 0.23],
					[z - 8, r, low, high, 0.25], [z - 9, r - 1, low + 1, high - 1, 0.49]])
			_rod(Vector3(-r - 1, 0, z), Vector3(r + 1, 0, z), 3, 0.49)
		# A hollow-looking tip, dark at the centre, with a bright chamfer.
		_loft([[-549, 13, 14, 40, 0.26], [-566, 13, 14, 40, 0.36],
				[-569, 11, 16, 38, 0.25], [-723, 10, 17, 37, 0.28],
				[-725, 12, 15, 39, 0.38], [-748, 12, 15, 39, 0.23],
				[-750, 10, 17, 37, 0.46], [-767, 10, 17, 37, 0.29],
				[-770, 9, 18, 36, 0.58], [-770, 6, 21, 33, 0.18],
				[-763, 6, 21, 33, 0.04]], 16, 1.0)
		_loft([[-726, 6, 36, 41, 0.23], [-734, 4, 36, 52, 0.36],
				[-743, 3, 37, 53, 0.46], [-746, 6, 35, 40, 0.23]], 8, 0.48)
		_rod(Vector3(0, 1, -553), Vector3(0, 1, -689), 3, 0.32)
		_rod(Vector3(0, 1, -678), Vector3(0, 1, -697), 4.5, 0.38)
		# Stepped upper silhouette and the dark slot below its top edge.
		_loft([[-20, 9, 17, 33, 0.27], [-31, 16, 14, 42, 0.44],
				[-43, 16, 14, 42, 0.24], [-53, 19, 13, 45, 0.36],
				[-72, 19, 13, 45, 0.21], [-74, 16, 14, 41, 0.53],
				[-157, 16, 14, 41, 0.39], [-160, 20, 13, 45, 0.23],
				[-185, 20, 13, 45, 0.29], [-190, 18, 14, 40, 0.42],
				[-252, 17, 14, 39, 0.21]])
		_loft([[-169, 11, 33, 47, 0.23], [-174, 11, 38, 54, 0.42],
				[-196, 10, 38, 51, 0.28], [-265, 8, 36, 42, 0.35]], 8, 0.40)
		for side: float in [-1, 1]:
			_rod(Vector3(16 * side, 26, -73), Vector3(16 * side, 26, -165), 3, 0.16)
			for z: float in [-66, -173]:
				_rod(Vector3(side * 22, 0, z), Vector3(side * 26, 0, z), 5, 0.27)
				_rod(Vector3(side * 25, 0, z), Vector3(side * 27, 0, z), 3, 0.53)
		_rod(Vector3(9, 32, -65), Vector3(36, 31, -65), 6, 0.45)
		_rod(Vector3(34, 31, -65), Vector3(48, 1, -53), 5, 0.36)
		var ball := Transform3D(Basis.IDENTITY, Vector3(48, 1, -53))
		_loft([[11, 4, -4, 4, 0.31], [8, 9, -9, 9, 0.37], [0, 12, -12, 12, 0.44],
				[-8, 9, -9, 9, 0.42], [-11, 4, -4, 4, 0.36]], 12, 1.0, ball)
		# Negative space under the grip keeps the shape readable in silhouette.
		_loft([[-110, 13, -27, -16, 0.25], [-120, 17, -35, -16, 0.35],
				[-179, 17, -35, -16, 0.25], [-191, 14, -23, -16, 0.38]], 12, 0.45)
		var arch := PackedVector2Array([Vector2(-30, -18), Vector2(-43, -40),
				Vector2(-56, -47), Vector2(-96, -47), Vector2(-106, -42), Vector2(-114, -21)])
		for i in arch.size() - 1:
			var a := arch[i]
			var b := arch[i + 1]
			var axis := a.direction_to(b) * 0.9
			a -= axis
			b += axis
			var frame := Transform3D(Basis(Vector3.RIGHT, atan2(axis.y, -axis.x)), Vector3(0, a.y, a.x))
			_loft([[0, 8, -2.3, 2.3, 0.35], [-a.distance_to(b), 8, -2.3, 2.3, 0.31]], 8, 0.55, frame)
		_rod(Vector3(0, -19, -64), Vector3(0, -31, -62), 3.5, 0.28)
		_rod(Vector3(0, -31, -62), Vector3(0, -38, -70), 3.5, 0.43)


const SURFACE := """
// The grain is attached to the carved surface, even under the same
// perception distortion that moves the wearer's hands.
shader_type spatial;

#include "res://src/rendering/shaders/chthonic_shape.gdshaderinc"

instance uniform bool feared = false;
varying vec3 rest_position;

void vertex() {
	rest_position = VERTEX;
	VERTEX = feared ? creature_vertex(VERTEX, MODEL_MATRIX, TIME) : dix_distort(VERTEX, MODEL_MATRIX, distortion_strength(), TIME);
}

float fleck(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float streaks(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = mix(fleck(i), fleck(i + vec2(1.0, 0.0)), t.x);
	float b = mix(fleck(i + vec2(0.0, 1.0)), fleck(i + vec2(1.0)), t.x);
	return mix(a, b, t.y) - 0.5;
}

void fragment() {
	vec3 p = rest_position;
	float span = length(fwidth(p));
	float fine = 1.0 - smoothstep(0.0007, 0.0035, span);
	float broad = 1.0 - smoothstep(0.004, 0.018, span);
	float edge = 1.0 - clamp(abs(dot(VIEW, NORMAL)), 0.0, 1.0);
	float value = COLOR.r;
	float wear = COLOR.g;
	float across = p.y + p.x * 0.42;
	if (COLOR.b > 0.5) {
		// Blueing rubbed off at rims, ridges and the exposed fasteners.
		float scuff = streaks(vec2(p.z * 57.0, across * 1390.0)) * fine;
		value += (0.05 + 0.13 * wear) * scuff + wear * 0.08 * edge;
		METALLIC = 0.44 + wear * 0.24;
		ROUGHNESS = 0.48 - 0.21 * wear + 0.075 * scuff;
	} else {
		// Growth rings bend back around a knot near the butt. Filter
		// out the narrow pores first, then the wider rings at distance.
		float wave = streaks(vec2(7.5 * p.z, 42.0 * across));
		vec2 knot = (p.zy - vec2(0.164, -0.024)) * vec2(23.0, 69.0);
		float burl = exp(-dot(knot, knot));
		float fibre = across - 0.011 * burl + 0.004 * wave;
		fibre += 0.005 * sin(p.z * 13.0 + across * 16.0);
		float growth = streaks(vec2(p.z * 6.0, fibre * 135.0));
		float pores = streaks(vec2(p.z * 43.0, fibre * 890.0));
		float band = sin(610.0 * fibre + 3.0 * growth);
		value += 0.08 * wave + (0.115 * growth + 0.026 * band - 0.06 * burl) * broad;
		value += 0.13 * pores * fine;
		METALLIC = 0.0;
		ROUGHNESS = 0.59 - 0.11 * wear + 0.057 * growth;
	}
	ALBEDO = vec3(max(value, 0.0) * max(value, 0.0) * 0.85);
}
"""
