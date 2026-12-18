extends RefCounted
## Static undergrowth between the moving tufts. Plant only on known bare
## shoulders. Each patch is rooted in the ground, never on a prop or its LOD.
## One opaque surface per zone, shared by every visit to the same act.

const LEAF := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void fragment() {
	// UV stores linear grey and how exposed this point is to the sky.
	ALBEDO = vec3(UV.x);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * (0.105 * UV.y);
}
"""
static var _zones: Dictionary = {}


static func attach(parent: Node3D, act: int) -> void:
	if act < 0 or act > 2 or parent.has_node("Verge"):
		return
	if not _zones.has(act):
		var grower := Grower.new()
		var shader := Shader.new()
		shader.code = LEAF
		grower.material.shader = shader
		_zones[act] = grower.plant(act)
	var root := Node3D.new()
	root.name = "Verge"
	for zone: Dictionary in _zones[act]:
		var chunk := MeshInstance3D.new()
		chunk.name = zone.label
		chunk.position = zone.centre
		chunk.mesh = zone.surface
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		chunk.visibility_range_end = 42.0
		chunk.visibility_range_end_margin = 3.0
		root.add_child(chunk)
	parent.add_child(root)


class Grower:
	enum { OAT, MUGWORT, DOCK, BRIAR }
	const UP := Vector3.UP
	var material := ShaderMaterial.new()
	var _forms: Array[ArrayMesh] = []
	var _beds: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()
	var _st := SurfaceTool.new()
	var _origin: Vector3
	var _name := ""


	func plant(act: int) -> Array[Dictionary]:
		# Two silhouettes per species. Only the small prototypes are built
		# triangle by triangle. Bake the whole stand with native mesh copies.
		_rng.seed = 36007
		for i in 2:
			for species in 4:
				_st.begin(Mesh.PRIMITIVE_TRIANGLES)
				match species:
					OAT: _oats()
					MUGWORT: _mugwort()
					DOCK: _dock()
					BRIAR: _briar()
				_st.index()
				_forms.append(_st.commit())
				_st = SurfaceTool.new()
		_rng.seed = 58119 + act
		match act:
			0: _village()
			1: _road()
			2: _garrison()
		_close()
		return _beds


	func _zone(label: String, x: float, z: float) -> void:
		_close()
		_name = label
		_origin = Vector3(x, 0, z)
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)


	func _close() -> void:
		if _name.is_empty():
			return
		_st.set_material(material)
		_beds.append({"label": _name, "centre": _origin, "surface": _st.commit()})


	func _one(kind: int, x: float, z: float, size: float) -> void:
		var turn := Basis(UP, _rng.randf() * TAU)
		var height := size * _rng.randf_range(0.88, 1.09)
		var axes := turn.scaled(Vector3(size, height, size))
		var pose := Transform3D(axes, Vector3(x, 0, z) - _origin)
		var shape := kind + 4 * _rng.randi_range(0, 1)
		_st.append_from(_forms[shape], 0, pose)


	func _strip(x: float, start: float, end: float, spread: float,
			count: int, size: float, brush := false) -> void:
		# Scatter pairs with irregular gaps. The lower companion sits a
		# little farther from the wheel track. No hard rectangular edge.
		var step := (end - start) / count
		for i in count:
			var z := start + (i + _rng.randf_range(0.15, 0.85)) * step
			var u := x + _rng.randf_range(-spread, spread)
			var h := size * _rng.randf_range(0.68, 1.09)
			var roll := _rng.randf()
			var kind := OAT if roll < 0.58 else MUGWORT
			if roll > 0.86:
				kind = BRIAR if brush and i % 2 == 0 else DOCK
			_one(kind, u, z, h)
			if _rng.randf() < 0.68:
				_one(OAT, u + _rng.randf_range(-0.2, 0.2), z + 0.26, h * 0.69)


	func _village() -> void:
		_zone("DrawWell", -6.5, 3.7)
		# The bucket side and the walk from the front door stay open.
		_one(DOCK, -5.86, 3.6, 0.97)
		_one(OAT, -5.91, 3.93, 0.87)
		_one(MUGWORT, -4.46, 3.04, 0.66)
		_one(OAT, -4.23, 3.22, 0.53)
		_one(DOCK, -3.72, 4.32, 0.72)
		_one(BRIAR, -6.72, 4.51, 0.83)
		_one(BRIAR, -10.49, 3.65, 1.03)
		_one(OAT, -9.98, 3.41, 1.16)
		_one(MUGWORT, -9.62, 3.29, 0.91)
		_one(DOCK, -8.13, 3.53, 1.01)
		_one(OAT, -7.52, 3.64, 0.79)
		_one(OAT, -7.24, 3.95, 1.13)
		_one(OAT, -7.71, 2.92, 0.48)
		_one(MUGWORT, -2.72, 2.58, 0.73)
		_one(DOCK, -1.99, 2.64, 0.7)
		_one(OAT, -0.83, 2.59, 0.77)

		_zone("CartWheels", 11.5, 0.48)
		# Front wheel touches at (11.93, 1.35). Frame it on both
		# sides, leaving the axle and the gap under the shafts readable.
		_one(OAT, 11.46, 1.5, 0.69)
		_one(DOCK, 11.21, 1.37, 0.75)
		_one(OAT, 12.24, 1.61, 0.68)
		_one(MUGWORT, 12.61, 1.46, 0.9)
		_one(OAT, 12.94, 1.29, 0.81)
		_one(OAT, 12.46, -0.17, 0.72)
		_one(MUGWORT, 10.01, 0.94, 0.53)
		_one(DOCK, 9.83, 0.41, 0.56)
		_one(BRIAR, 13.42, -0.8, 1.1)
		_one(OAT, 12.78, -0.98, 1.05)
		_one(OAT, 9.08, -0.89, 0.91)
		_one(MUGWORT, 8.67, -1.77, 0.93)

		_zone("Lane", 5.85, -8)
		_strip(3.21, 1.6, -4.25, 0.24, 5, 0.93)
		_strip(3.16, -7.8, -16.8, 0.24, 6, 1.04)
		_strip(8.98, -7.65, -17.9, 0.43, 7, 1.08, true)
		_one(BRIAR, 9.91, -7.43, 1.12)
		_one(DOCK, 2.58, -7.29, 0.91)
		_zone("Meadow", -2.9, -8.5)
		_strip(-1.41, 0.5, -12.4, 1.68, 8, 1.12, true)
		_strip(-5.76, 1.3, -17.6, 0.51, 6, 1.21, true)
		_zone("Woods", 4.35, -25.5)
		_strip(2.94, -17.6, -31.4, 0.39, 8, 1.07, true)
		_strip(9.54, -18.4, -28.9, 0.68, 7, 1.11, true)
		_strip(-3.71, -18.3, -27.8, 1.32, 5, 1.22, true)


	func _road() -> void:
		_zone("Ditch", 0, -2)
		for s: float in [-1.0, 1.0]:
			_strip(s * 3.27, 8.0, -12.95, 0.61, 11, 1.06, true)
		_zone("AshMargin", 0, -26)
		# Stop at the ash pads. The wall is at x=5.33, on a surface
		# 4 cm above the earth. Only use the soil in front of it.
		_one(MUGWORT, 4.28, -16.71, 0.68)
		_one(OAT, 4.21, -17.29, 0.66)
		_one(OAT, 4.26, -19.35, 0.47)
		_one(DOCK, 4.33, -32.93, 0.67)
		_one(OAT, 4.19, -33.45, 0.67)
		_one(MUGWORT, 4.29, -35.3, 0.73)
		for s: float in [-1.0, 1.0]:
			_strip(s * 3.08, -14.1, -22.5, 0.39, 5, 0.68)
			_strip(s * 3.23, -29.45, -38.1, 0.48, 4, 0.59)
		# No planting in the minefield, the wire gap or the crossroads.
		_zone("CampRoad", 0, -106)
		_strip(3.43, -91.4, -122.3, 0.69, 13, 0.92)
		_strip(-3.06, -90.5, -103.4, 0.44, 5, 0.78)
		_strip(-3.18, -114.1, -122.96, 0.43, 5, 0.82)
		_zone("FarTrees", 0, -144)
		_strip(-3.77, -133.6, -154.4, 0.83, 10, 1.21, true)
		_strip(3.66, -132.4, -156.1, 0.85, 10, 1.12, true)


	func _garrison() -> void:
		_zone("PineTrack", 0, -8)
		_strip(2.93, 1.67, -18.9, 0.61, 10, 1.13, true)
		_strip(-3.29, 1.98, -10.27, 0.94, 7, 1.0, true)
		_one(DOCK, -2.71, -10.95, 1.01)
		_zone("Windfall", 0, -29)
		_strip(-3.13, -14.31, -30.4, 0.87, 8, 1.14, true)
		_strip(2.92, -26.6, -38.83, 0.62, 8, 0.99, true)
		_strip(-3.61, -35.2, -40.08, 0.64, 3, 0.78)
		_one(MUGWORT, 2.93, -22.4, 1.04)
		_zone("Quarters", -0.8, -60)
		_strip(-5.45, -49.4, -66.5, 0.29, 8, 0.68)
		_strip(3.05, -49.24, -67.25, 0.3, 7, 0.54)
		_zone("StreetEnd", -0.5, -85)
		_strip(-5.64, -69.1, -84, 0.19, 7, 0.62)
		_strip(2.86, -77.2, -100.4, 0.39, 11, 0.57)
		_strip(-4.83, -92.1, -100, 0.49, 4, 0.55)
		_zone("BeyondGate", 0, -119)
		_strip(-3.29, -108.1, -130.36, 0.87, 12, 1.19, true)
		_strip(3.21, -107.41, -129.8, 0.8, 13, 1.13, true)


	# Oat grass. Each tapered panicle starts on the end of a bent culm.
	func _oats() -> void:
		for i in 12:
			var d := _direction(i * 2.4)
			var r := d * _rng.randf_range(0.012, 0.096) - UP * 0.018
			var h := _rng.randf_range(0.14, 0.34)
			var end := r + d * _rng.randf_range(0.14, 0.25) + UP * h * 0.62
			var knee := r + UP * h + d * 0.075
			var edge := d.cross(UP) * _rng.randf_range(0.009, 0.017)
			var grey := _rng.randf_range(0.077, 0.22)
			_face(r - edge, r + edge, knee - edge * 0.56, grey)
			_face(r + edge, knee + edge * 0.56, knee - edge * 0.56, grey)
			_face(knee - edge * 0.56, knee + edge * 0.56, end, grey * 1.16)
		for i in 4:
			var d := _direction(i * 2.4 + _rng.randf_range(-0.49, 0.49))
			var root := d * 0.052 - UP * 0.02
			var h := _rng.randf_range(0.43, 0.67)
			var bend := root + d * 0.054 + UP * h * 0.56
			var tip := root + d * _rng.randf_range(0.09, 0.205) + UP * h
			var tangent := bend.direction_to(tip)
			var side := d.cross(UP)
			_stem(root, bend, 0.007, 0.005, 0.128)
			_stem(bend, tip, 0.005, 0.003, 0.211)
			_face(bend, bend + side * 0.016 + UP * 0.066,
					bend + side * 0.112 + UP * 0.18, 0.186)
			_face(bend, bend - d * 0.03 + UP * 0.069,
					bend - d * 0.168 + UP * 0.076, 0.175)
			var crown := tangent + d * 0.33
			_stem(tip, tip + crown * 0.106, 0.005, 0.002, 0.29)
			for k in 6:
				var p := tip + crown * (k * 0.015)
				var axis := _direction(2.4 * k + i)
				var t := p + axis * (0.029 - 0.0027 * k) + crown * 0.04
				_diamond(p, t, axis.cross(UP) * 0.012, 0.32 - 0.015 * (k % 3))
				_diamond(p, t, d * 0.009, 0.22)


	# Upright, silver-grey wormwood with divided leaves and open seed sprays.
	func _mugwort() -> void:
		for i in 3:
			var d := _direction(i * 2.4)
			var root := d * 0.022 - UP * 0.02
			var h := _rng.randf_range(0.39, 0.64)
			var top := root + d * (0.045 + i * 0.067) + UP * h
			_stem(root, top, 0.011, 0.003, 0.147)
			for k in 5:
				var p := root.lerp(top, 0.22 + 0.128 * k)
				var b := _direction(i + k * 2.43)
				var crosswise := b.cross(UP)
				var aim := b * (0.165 - 0.021 * k) + UP * (0.056 + 0.022 * k)
				_diamond(p, p + aim, crosswise * 0.017, 0.201)
				for s: float in [-1.0, 1.0]:
					var split := p + aim * 0.35
					var end := split + aim * 0.51 + crosswise * (s * 0.046)
					_diamond(split, end, (UP + crosswise) * 0.011, 0.16 + 0.036 * s)
				if k > 2:
					_seed(p + aim, b, 0.81)
			_seed(top, d, 1.17)


	func _seed(p: Vector3, d: Vector3, size: float) -> void:
		var side := d.cross(UP)
		for i in 3:
			var q := p + (UP * (0.079 - 0.008 * i) + side * (i - 1) * 0.044) * size
			_face(p, q - UP * 0.011, q + side * 0.007, 0.195)
			_diamond(q - UP * 0.026, q + UP * 0.018, (side + d) * 0.011 * size, 0.287)


	# Broad, pleated burdock leaves. The blade first arches up, then folds
	# down towards the soil. Every petiole meets the same basal crown.
	func _dock() -> void:
		var root := -UP * 0.016
		for i in 9:
			var d := _direction(i * 2.4 + _rng.randf_range(-0.21, 0.21))
			var side := d.cross(UP)
			var h := (0.16 + i * 0.024) * _rng.randf_range(0.81, 1.05)
			var length := _rng.randf_range(0.29, 0.425) - i * 0.019
			var neck := d * length * 0.31 + UP * h * 0.76
			var crest := d * length * 0.56 + UP * h
			var rib := d * length * 0.81 + UP * h * 0.88
			var tip := d * length + UP * h * _rng.randf_range(0.17, 0.58)
			var width := _rng.randf_range(0.065, 0.116) - i * 0.003
			var tone := _rng.randf_range(0.08, 0.186)
			_stem(root, neck, 0.012, 0.007, 0.1)
			for s: float in [-1.0, 1.0]:
				var edge := side * width * s
				var a := neck - d * 0.022 + edge * 0.61 - UP * 0.015
				var b := crest + edge - UP * _rng.randf_range(0.012, 0.034)
				var c := rib + edge * 0.72 - UP * 0.029
				_face(neck, a, crest, tone * 0.65)
				_face(a, b, crest, tone * (0.84 + 0.14 * s))
				_face(crest, b, rib, tone * 1.24)
				_face(b, c, rib, tone * 0.91)
				_face(c, tip, rib, tone * (1.0 - 0.18 * s))


	# Low thorny scrub. Give each limb a crooked joint and a sparse fork,
	# alternating leaf fans with bare projecting shoots.
	func _briar() -> void:
		for i in 6:
			var d := _direction(i * 2.4)
			var side := d.cross(UP)
			var root := d * 0.06 - UP * 0.033
			var h := _rng.randf_range(0.39, 0.79)
			var fork := root + d * 0.137 + UP * h * 0.47
			var top := root + d * _rng.randf_range(0.195, 0.416) + UP * h
			var b := fork + side * 0.196 + d * 0.135 + UP * 0.096
			_stem(root, fork, 0.021, 0.011, 0.052)
			_stem(fork, top, 0.013, 0.002, 0.083)
			_stem(fork, b, 0.008, 0.002, 0.068)
			for j in 4:
				var p := fork.lerp(top, 0.23 + j * 0.212)
				var aim := _direction(i + 2.4 * j)
				_diamond(p, p + aim * 0.102 + UP * 0.032,
						aim.cross(UP) * 0.046 + UP * 0.011, 0.095 + 0.026 * j)
				_diamond(p, p - aim * 0.09 - UP * 0.02, side * 0.038 + UP * 0.029, 0.11)
			for j in 3:
				var end := b + d * 0.078 + side * ((j - 1) * 0.091) + UP * (j * 0.061 - 0.043)
				_diamond(b, end, side * 0.036 + UP * 0.022, 0.119 + 0.021 * j)


	func _direction(a: float) -> Vector3:
		return Vector3(cos(a), 0, sin(a))


	func _diamond(root: Vector3, tip: Vector3, across: Vector3, grey: float) -> void:
		var centre := root.lerp(tip, 0.55)
		_face(root, centre + across, tip, grey)
		_face(root, tip, centre - across, grey * 0.78)


	func _stem(a: Vector3, b: Vector3, w: float, t: float, grey: float) -> void:
		var axis := a.direction_to(b)
		var d := axis.cross(Vector3.RIGHT).normalized()
		for n: Vector3 in [d, d.cross(axis)]:
			_face(a - n * w, a + n * w, b - n * t, grey)
			_face(a + n * w, b + n * t, b - n * t, grey)


	func _face(a: Vector3, b: Vector3, c: Vector3, grey: float) -> void:
		_st.set_normal((c - a).cross(b - a).normalized())
		_vertex(a, grey)
		_vertex(b, grey)
		_vertex(c, grey)


	func _vertex(point: Vector3, grey: float) -> void:
		var sun := clampf(point.y * 3.2, 0.0, 1.0)
		_st.set_uv(Vector2(grey * (0.34 + 0.66 * sun), sun))
		_st.add_vertex(point)
