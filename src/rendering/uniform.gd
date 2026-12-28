extends RefCounted
## Detail the original sectioned uniform in place. Body parts keep their
## pivots and each material still reads a single indexed triangle surface.
## Negative relief is occlusion. Blue marks plain metal fittings only.

const Shoulders := preload("res://src/rendering/shoulders102.gd")
static var _gorget: ArrayMesh


# The original Gorget node is centred at (0, 1.38, -0.165). Its existing
# material can still displace the closely sampled upper edge under fear.
static func gorget() -> ArrayMesh:
	if _gorget == null:
		var cut := Pattern.new()
		cut.v = PackedVector3Array()
		cut.n = PackedVector3Array()
		cut.c = PackedColorArray()
		cut.idx = PackedInt32Array()
		cut.crescent()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = cut.v
		arrays[Mesh.ARRAY_NORMAL] = cut.n
		arrays[Mesh.ARRAY_COLOR] = cut.c
		arrays[Mesh.ARRAY_INDEX] = cut.idx
		_gorget = ArrayMesh.new()
		_gorget.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _gorget


static func tailor(key: String, variant: int, folded: float,
		vertices: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, index: PackedInt32Array, side: float = 0.0, equipped := false) -> void:
	var cut := Pattern.new()
	cut.v = vertices
	cut.n = normals
	cut.c = colors
	cut.idx = index
	match key:
		"Coat": cut.coat(variant, equipped)
		"Cap": cut.cap(variant)
		"Helmet": cut.helmet()
		"Leg": cut.boot(variant)
		"Arm": cut.sleeve(folded, side)


class Pattern:
	const FRONT := Vector3.FORWARD
	const UP := Vector3.UP
	var v: PackedVector3Array
	var n: PackedVector3Array
	var c: PackedColorArray
	var idx: PackedInt32Array


	func _point(p: Vector3, normal: Vector3, tone: float, metal: bool) -> void:
		v.append(p)
		n.append(normal)
		c.append(Color(maxf(0.0, tone), maxf(0.0, -tone), 1.0 if metal else 0.0))


	func _panel(a: Vector3, b: Vector3, d: Vector3, e: Vector3,
			outside: Vector3, tone: float, metal := false) -> void:
		var normal := (d - a).cross(b - a).normalized()
		var reverse := normal.dot(outside) < 0.0
		if reverse:
			normal = -normal
		var j := v.size()
		for p: Vector3 in [a, b, d, e]:
			_point(p, normal, tone, metal)
		if reverse:
			idx.append_array(PackedInt32Array([j, j + 2, j + 1, j, j + 3, j + 2]))
		else:
			idx.append_array(PackedInt32Array([j, j + 1, j + 2, j, j + 2, j + 3]))


	func _box(p: Vector3, size: Vector3, tone: float, yaw := 0.0, metal := false) -> void:
		var basis := Basis(UP, yaw)
		for k in 3:
			var a := (k + 1) % 3
			var b := (k + 2) % 3
			var u := basis[a] * size[a] * 0.5
			var w := basis[b] * size[b] * 0.5
			for s: float in [-1.0, 1.0]:
				var normal := basis[k] * s
				var mid := p + normal * size[k] * 0.5
				_panel(mid - u - w, mid + u - w, mid + u + w, mid - u + w,
						normal, tone - (0.12 if k == 1 and s < 0 else 0.0), metal)


	# Low, bevelled rivet or button. No stamped emblem.
	func _stud(p: Vector3, axis: Vector3, r: float) -> void:
		var u := axis.cross(UP).normalized()
		var end := p + axis * r * 0.51
		for i in 8:
			var a := u.rotated(axis, TAU * i / 8.0) * r
			var b := u.rotated(axis, TAU * (i + 1) / 8.0) * r
			var l := end + a * 0.71
			var h := end + b * 0.71
			_panel(p + a, p + b, h, l, a + b, 0.24, true)
			var j := v.size()
			_point(end, axis, 0.62, true)
			_point(h, axis, 0.45, true)
			_point(l, axis, 0.45, true)
			idx.append_array(PackedInt32Array([j, j + 1, j + 2]))


	# Width parameter u runs from -1 to 1. Heights are measured between
	# two different arcs. The ends curl around the sides of the chest.
	func _plate(u: float, t: float, inset: float, depth: float) -> Vector3:
		var x := u * (0.126 - inset)
		var r := x / 0.126
		var fillet := 0.0032 * smoothstep(0.934, 1.0, absf(u))
		var low := -0.086 + 0.112 * r * r + inset + fillet
		var high := 0.005 + 0.044 * r * r - inset - fillet
		var y := lerpf(low, high, t)
		var z := -0.029 + 0.036 * r * r + 0.107 * y + depth
		return Vector3(x, y, z)


	func crescent() -> void:
		const STEPS := 36
		# Return, roll, polished bead, recessed margin and pressed centre.
		var profile := PackedVector2Array([
			Vector2(0, 0.004), Vector2(0, 0), Vector2(0.0013, -0.002),
			Vector2(0.0028, -0.0025), Vector2(0.0046, -0.0007),
			Vector2(0.0054, 0.0012), Vector2(0.0065, 0.0004)])
		for i in STEPS:
			var u := 2.0 * i / STEPS - 1.0
			var w := 2.0 * (i + 1) / STEPS - 1.0
			_panel(_plate(u, 0, 0, 0.004), _plate(w, 0, 0, 0.004),
					_plate(w, 1, 0, 0.004), _plate(u, 1, 0, 0.004), -FRONT, -0.4, true)
			for k in 2:
				var direction := UP if k == 1 else -UP
				for j in profile.size() - 1:
					var a := profile[j]
					var b := profile[j + 1]
					_panel(_plate(u, k, a.x, a.y), _plate(w, k, a.x, a.y),
							_plate(w, k, b.x, b.y), _plate(u, k, b.x, b.y),
							direction if j == 0 else FRONT, 0.13, true)
			for k in 4:
				var f := k * 0.25
				var g := f + 0.25
				var low := 0.0004 - 0.013 * f * (1.0 - f)
				var high := 0.0004 - 0.013 * g * (1.0 - g)
				_panel(_plate(u, f, 0.0065, low), _plate(w, f, 0.0065, low),
						_plate(w, g, 0.0065, high), _plate(u, g, 0.0065, high), FRONT, 0.0, true)
		for s: float in [-1.0, 1.0]:
			for j in profile.size() - 1:
				var a := profile[j]
				var b := profile[j + 1]
				_panel(_plate(s, 0, a.x, a.y), _plate(s, 1, a.x, a.y),
						_plate(s, 1, b.x, b.y), _plate(s, 0, b.x, b.y),
						Vector3.RIGHT * s if j == 0 else FRONT, 0.13, true)
			var outward := Vector3(s * 0.46, 0.107, -1.0).normalized()
			_stud(_plate(s * 0.875, 0.58, 0, -0.0021), outward, 0.0076)
			_stud(_plate(s * 0.68, 0.213, 0, -0.0018), outward, 0.0044)
			for i in 9:
				var a := _suspension(s, (i - 0.16) / 9.0)
				var b := _suspension(s, (i + 1.16) / 9.0)
				_link(a, b, 0.65 if i % 2 == 0 else -0.65)
		_stud(_plate(0, 0.16, 0, -0.0017), Vector3(0, 0.107, -1).normalized(), 0.005)


	func _suspension(s: float, t: float) -> Vector3:
		var u := 1.0 - t
		var point := Vector3(0.109, 0.028, -0.006) * u * u * u
		point += 3.0 * Vector3(0.137, 0.084, -0.009) * t * u * u
		point += 3.0 * Vector3(0.119, 0.118, 0.048) * t * t * u
		point += Vector3(0.102, 0.11, 0.128) * t * t * t
		point.x *= s
		return point


	# Interlock alternating oval links along the curve from stud to collar.
	func _link(a: Vector3, b: Vector3, tilt: float) -> void:
		const MAJOR := 10
		const MINOR := 5
		var first := v.size()
		var axis := a.direction_to(b)
		var crosswise := Vector3.RIGHT.slide(axis).normalized().rotated(axis, tilt)
		var perpendicular := axis.cross(crosswise)
		var length := a.distance_to(b) * 0.5
		for i in MAJOR:
			var theta := TAU * i / MAJOR
			var p := a.lerp(b, 0.5) + axis * (length * cos(theta)) + crosswise * (0.0067 * sin(theta))
			var radial := (axis * (0.0067 * cos(theta)) + crosswise * (length * sin(theta))).normalized()
			for j in MINOR:
				var phi := TAU * j / MINOR
				var normal := radial * cos(phi) + perpendicular * sin(phi)
				_point(p + normal * 0.0019, normal, 0.0, false)
				var next := (j + 1) % MINOR
				var at := first + i * MINOR
				var end := first + ((i + 1) % MAJOR) * MINOR
				idx.append_array(PackedInt32Array([at + j, at + next, end + j,
						at + next, end + next, end + j]))


	# Follow the actual rings, including the rotated cross sections of the
	# folded sleeves. Sink both margins so the piping never floats free.
	func _binding(steps: int, row: int, low: float, high: float,
			thickness: float, tone: float, metal := false) -> void:
		var pivot := Vector3.ZERO
		for i in steps:
			var j := row * steps + i
			# Narrow bindings sit near either edge of a tapered section.
			# Compute their own centre instead of borrowing the midpoint.
			pivot += v[j].lerp(v[j + steps],(low+high)*.5) / steps
		for i in steps:
			var j := row * steps + i
			var k := row * steps + (i + 1) % steps
			var a := v[j].lerp(v[j + steps], low)
			var b := v[k].lerp(v[k + steps], low)
			var d := v[k].lerp(v[k + steps], high)
			var e := v[j].lerp(v[j + steps], high)
			var u := ((a + e) * 0.5 - pivot).normalized()
			var w := ((b + d) * 0.5 - pivot).normalized()
			if steps == 20 and row == 0:
				u.y = 0.0
				w.y = 0.0
			var normal := u + w
			var up := (e - a).normalized()
			var r := thickness
			_panel(a + u * r, b + w * r, d + w * r, e + u * r, normal, tone, metal)
			_panel(a - u * 0.001, b - w * 0.001, b + w * r, a + u * r, -up,
					maxf(-0.99, tone - 0.25), metal)
			_panel(e + u * r, d + w * r, d - w * 0.001, e - u * 0.001, up,
					tone + (0.024 if tone < -0.85 else 0.11), metal)


	func sleeve(folded: float, side: float) -> void:
		if side != 0.0:
			_sleeve_head(side,folded!=.0)
		# Investigator's sleeves share the skin shader. Keep its threshold
		# distinct from the palms and clear the armband at y=0.11..0.21.
		if folded != 0.0:
			_binding(20, 4, 0.04, 0.19, 0.003, -0.927)
			_binding(20, 4, 0.83, 0.98, 0.002, -0.983)
		else:
			_binding(20, 4, 0.04, 0.17, 0.0035, 0.015)
			_binding(20, 4, 0.84, 0.99, 0.002, -0.25)
			_stud(Vector3(0, -0.213, -0.148), FRONT, 0.007)
			if side != 0.0:
				_glove(side)


	# Refit a few existing section loops without moving either pivot.
	# Restore normals from the new meridians, including the first/last row.
	func _renormalize(steps: int, rows: int, start: int, finish: int) -> void:
		for j in range(start, finish + 1):
			for i in steps:
				var right := j * steps + (i + 1) % steps
				var left := j * steps + posmod(i - 1, steps)
				var up := v[mini(j + 1, rows - 1) * steps + i] - v[maxi(j - 1, 0) * steps + i]
				n[j * steps + i] = up.cross(v[right] - v[left]).normalized()


	# Lead the high point of each sleeve inwards beneath the shoulder seam.
	# The top limit remains .33 metres, the pivot used by the walking rig.
	func _sleeve_head(side: float,folded: bool) -> void:
		for i in 20:
			var a := i * TAU / 20
			var x := sin(a)
			var front := -cos(a)
			var outer := side * x
			v[15 * 20 + i] = Vector3(0.074 * x - 0.004 * side,
					0.248 - 0.004 * outer, 0.085 * front + 0.003)
			v[16 * 20 + i] = Vector3(0.077 * x - 0.008 * side,
					0.277 - 0.009 * outer, 0.087 * front + 0.002)
			v[17 * 20 + i] = Vector3(0.070 * x - 0.013 * side,
					0.300 - 0.011 * outer, 0.079 * front)
			v[18 * 20 + i] = Vector3(0.051 * x - 0.021 * side,
					0.318 - 0.007 * outer, 0.061 * front)
			var crown := Vector3(0.023 * x - 0.026 * side,
					0.327 - 0.003 * outer, 0.028 * front)
			v[19 * 20 + i] = crown
			v[21 * 20 + i] = crown
			n[21 * 20 + i] = Vector3(0.114 * side, 1, 0).normalized()
		if folded:
			_folded105(side)
		var pivot := Vector3(-.014 * side,.259,0.)
		for i in range(13*20,19*20):
			v[i] = pivot + Shoulders.deltoid(v[i]-pivot,side,1.)
		_renormalize(20, 20, 3 if folded else 12, 19)


	func _folded105(side: float) -> void:
		var centres := PackedVector3Array()
		for j in 17:
			var centre := Vector3.ZERO
			for i in 20:
				centre += v[j*20+i]
			centres.append(centre/20.)
		# Ordered attachment coordinates of the two sleeves before the
		# seated pose. No change to ring 3 or any exposed hand vertex.
		const LEVELS := [-.238,-.191,-.181,-.08,-.038,.012,.042,.072,.105,.158,.212,.248]
		for j in range(4,16):
			var lower := j<9
			var span := .25 if lower else .247
			var t := ((.012 if lower else .259)-float(LEVELS[j-4]))/span
			var roll := side*.235*smoothstep(.1,.77,t) if lower else .0
			var fit := preload("res://src/rendering/arms105.gd").contract(t,.49 if lower else .63,lower)
			var axis := centres[j+1].direction_to(centres[j-1])
			for i in 20:
				var ray := v[j*20+i]-centres[j]
				v[j*20+i] = centres[j]+ray.rotated(axis,roll)*fit.y+axis*((fit.x-t)*span)


	# A series of short tapered sections follows each curled finger.
	# Normals tilt with the pad and leave narrow dark seams at each joint.
	func _digit(path: PackedVector3Array, radii: PackedFloat32Array, side: float) -> void:
		const STEPS := 8
		for j in path.size():
			var first := v.size()
			var low := maxi(j - 1, 0)
			var high := mini(j + 1, path.size() - 1)
			var axis := path[low].direction_to(path[high])
			var width := axis.cross(Vector3.BACK).normalized()
			var depth := axis.cross(width)
			var slope := (radii[low] - radii[high]) / path[low].distance_to(path[high])
			for i in STEPS:
				var angle := TAU * i / STEPS
				var ring := width * sin(angle) + depth * cos(angle)
				# Leather rolls over the joint and gathers on the flexor side.
				var dorsal := side * ring.x
				var hinge := 1. if j == 2 else (.68 if j == 4 and path.size() == 7 else .0)
				var roll := hinge * (.019 + .074 * dorsal)
				var face := (ring + axis * slope - .074 * side * hinge * Vector3.RIGHT).normalized()
				var shade := -0.29 + 0.13 * dorsal - .08 * hinge * maxf(.0,-dorsal) - 0.22 * absf(ring.z)
				if j == 2 or j == 4:
					shade -= 0.075
				_point(path[j] + ring * radii[j] * (1. + roll), face, shade, false)
				if j > 0:
					var k := (i + 1) % STEPS
					var old := first - STEPS
					idx.append_array(PackedInt32Array([old + i, old + k, first + i, old + k, first + k, first + i]))
			if j == path.size() - 1:
				var centre := v.size()
				_point(path[j] + axis * 0.0014, axis, -0.36, false)
				for i in STEPS:
					idx.append_array(PackedInt32Array([centre, first + i, first + (i + 1) % STEPS]))


	func _glove(side: float) -> void:
		# Palm faces the body. Roll the little-finger side back towards the
		# wrist and shorten the old mitten to the metacarpal heads.
		for i in 20:
			var a := i * TAU / 20
			var x := sin(a)
			var z := -cos(a)
			var pad := Vector3(x * 0.018 + side * 0.002, -0.303 + 0.002 * z, -0.131 + 0.045 * z)
			v[i] = pad
			v[20 * 20 + i] = pad
			v[20 + i] = Vector3(0.024 * x, -0.295 + 0.003 * z, -0.13 + z * 0.049)
			v[40 + i] = Vector3(0.027 * x, -0.282 + 0.005 * z, -0.112 + z * 0.044)
			v[60 + i] = Vector3(0.028 * x, -0.246, -0.097 + z * 0.037)
			var saddle := smoothstep(.0,.72,-z)*smoothstep(.05,.81,-x*side)
			v[40+i]+=Vector3(-.0047*side,.003,-.0028)*saddle
			v[20+i]+=Vector3(-.0029*side,.001,-.001)*saddle
			for j in 4:
				var shade := 0.35 - 0.15 * x * side + 0.081 * absf(z)
				if j == 1:
					shade -= 0.06
				c[20 * j + i] = Color(0, shade, 0)
		_renormalize(20, 20, 0, 3)
		var ring108 := PackedVector3Array()
		var base108 := PackedInt32Array()
		var lengths := PackedFloat32Array([0.081, 0.088, 0.081, 0.066])
		for i in 4:
			var t := float(i)
			base108.append(v.size())
			var start := Vector3(0.001 * side, -0.314 + maxf(0, t - 1) * 0.002, -0.163 + 0.0217 * t)
			var length := lengths[i]
			var curl := -side * (0.03 - 0.0015 * t)
			var z := -.213*length
			var r := 0.0118 - 0.00032 * t - (0.001 if i == 3 else 0.0)
			_digit(PackedVector3Array([
				start, start + Vector3(side * 0.004, -length * 0.24, 0.31 * z),
				start + Vector3(side * 0.002, -length * 0.45, 0.63 * z),
				start + Vector3(0.33 * curl, -length * 0.72, 0.9 * z),
				start + Vector3(0.66 * curl, -length * 0.88, 1.03 * z),
				start + Vector3(0.91 * curl, -length * 0.96, z),
				start + Vector3(curl, -length, 0.96 * z)]),
				PackedFloat32Array([r, r, r * 0.94, r * 0.98, r * 0.86, r * 0.76, r * 0.47]), side)
			# The blue channel stays below the threshold for fittings.
			# Keep the existing alpha ring encoding for the thumb.
			for j in range(base108[-1],v.size()):
				var centre := -.163+.0217*t+.213*(v[j].y+.314)
				var shifted := v[j].z-centre
				var low := -.024 if i==0 else -.01065
				var high := .024 if i==3 else .01065
				v[j].z=centre+clampf(shifted,low,high)
				c[j].b=.08*(i+1)
				if j<base108[-1]+8:
					n[j]=n[j].lerp(Vector3(signf(n[j].x),.0,.0),.26*absf(n[j].x)).normalized()
			for j in 8: ring108.append(v[base108[-1]+7-j])
		const Seam := preload("res://src/rendering/knuckle108.gd")
		idx.append_array(Seam.seam(v.slice(0,20),0,ring108,base108,true))
		var thumb := v.size()
		_digit(PackedVector3Array([
			Vector3(-0.006 * side, -0.266, -0.136), Vector3(-0.016 * side, -0.28, -0.151),
			Vector3(-0.026 * side, -0.296, -0.165), Vector3(-0.03 * side, -0.31, -0.175),
			Vector3(-0.031 * side, -0.324, -0.18), Vector3(-0.028 * side, -0.332, -0.18)]),
			PackedFloat32Array([0.018, 0.019, 0.015, 0.014, 0.011, 0.007]), side)
		# Glove vertices reserve alpha to distinguish the opposing thumb.
		for i in range(thumb, c.size()):
			c[i].a = 0.1 * mini((i - thumb) >> 3, 5)


	func boot(variant: int) -> void:
		# Continue upward from the original knee ring at y=.25, without
		# moving that ring, the sole or the ankle. Keep the two thighs apart.
		var old := 15 * 20
		for row: Vector4 in [Vector4(0.315, 0.087, 0.103, -0.006),
				Vector4(0.423, 0.093, 0.108, 0.001), Vector4(0.57, 0.094, 0.109, 0.003)]:
			var first := v.size()
			for i in 20:
				var a := TAU * i / 20.0
				var p := Vector3(sin(a) * row.y, row.x, row.w - cos(a) * row.z)
				_point(p, Vector3(sin(a), 0.0, -cos(a)).normalized(), 0.067 * sin(a * 5), false)
				var j := (i + 1) % 20
				idx.append_array(PackedInt32Array([old + i, old + j, first + i, old + j, first + j, first + i]))
			old = first
		for i in range(1, 19):
			idx.append_array(PackedInt32Array([old, old + i, old + i + 1]))
		_binding(20, 0, 0.015, 0.7, 0.0048, -0.72)
		_binding(20, 0, 0.7, 0.88, 0.005, -0.07)
		_binding(20, 9, 0.82, 0.99, 0.004, -0.19)
		if variant < 3:
			_binding(20, 7, 0.17, 0.28, 0.0042, -0.63)


	func helmet() -> void:
		# Rolled rim follows the lifted brow. Side rivets are well behind
		# the face and below the fixed +.160 helmet visibility probe.
		_binding(36, 2, 0.08, 0.93, 0.0024, -0.19, true)
		for s: float in [-1.0, 1.0]:
			_stud(Vector3(s * 0.127, 0.067, 0.017), Vector3.RIGHT * s, 0.009)
			_stud(Vector3(s * 0.118, 0.037, -0.047), Vector3.RIGHT * s, 0.006)


	func cap(variant: int) -> void:
		# Recess the peak behind the plaster. Keep the hinge at the ears
		# above the glasses when the investigator looks down.
		for i in v.size():
			var p := v[i]
			if variant == 2:
				p.z = maxf(p.z, -0.122)
			elif variant == 4:
				p.z = maxf(p.z, -0.142 + absf(p.x) * 0.42)
			v[i] = p
		_binding(20, 2, 0.12, 0.36, 0.003, -0.71)
		_binding(20, 3, 0.83, 0.98, 0.002, 0.08)
		if variant == 2 or variant == 4:
			return
		# Crescent visor with a dark underside and fine raised welt.
		var last_base := Vector3.ZERO
		var last_edge := Vector3.ZERO
		for i in 17:
			var a := (i - 8) * 0.145
			var base := Vector3(0.111 * sin(a), -0.026, -0.132 * cos(a))
			var edge := Vector3(0.123 * sin(a), -0.031 - 0.007 * cos(a), -0.191 * cos(a))
			if i > 0:
				var down := UP * 0.006
				_panel(last_base, base, edge, last_edge, UP, -0.42)
				_panel(last_base - down, base - down, edge - down, last_edge - down, -UP, -0.73)
				_panel(last_edge, edge, edge - down, last_edge - down, FRONT, -0.03)
			last_base = base
			last_edge = edge


	# Sample the original thirty-six-sided coat instead of fitting a
	# second idealised cylinder to its varying chest, waist and hem.
	func _at(x: float, y: float, lift: float, back := false) -> Vector3:
		var j := 0
		while j < 21 and v[(j + 1) * 36].y < y:
			j += 1
		var t := inverse_lerp(v[j * 36].y, v[(j + 1) * 36].y, y)
		var left := Vector3.ZERO
		for k in 10:
			var col := 18 - k if back else k
			var i := j * 36 + col
			var right := v[i].lerp(v[i + 36], t)
			if k > 0 and right.x >= absf(x):
				var u := inverse_lerp(left.x, right.x, absf(x))
				var depth := lerpf(left.z, right.z, u)
				return Vector3(x, y, depth + (lift if back else -lift))
			left = right
		return Vector3(x, y, left.z)


	func _pocket(x: float, y: float, width: float, h: float, angle: float, tailored: bool) -> void:
		# Sewn edges, projected flap with a turned undercut and central pleat.
		for i in 6:
			var a := i / 3.0 - 1.0
			var b := (i + 1) / 3.0 - 1.0
			var x0 := x + width * a * 0.5
			var x1 := x + width * b * 0.5
			var y0 := y + angle * a
			var y1 := y + angle * b
			var lift := 0.007 if tailored else 0.012
			var bottom_a := _at(x0, y0 - h + 0.008 * pow(a, 4), lift * 0.56)
			var bottom_b := _at(x1, y1 - h + 0.008 * pow(b, 4), lift * 0.56)
			var top_a := _at(x0, y0 - 0.009, lift)
			var top_b := _at(x1, y1 - 0.009, lift)
			_panel(bottom_a, bottom_b, top_b, top_a, FRONT, -0.085)
			_panel(bottom_a, bottom_b, bottom_b - FRONT * 0.017, bottom_a - FRONT * 0.017, -UP, -0.46)
			var lip_a := _at(x0, y0 - 0.034 + absf(a) * 0.012, lift + 0.006)
			var lip_b := _at(x1, y1 - 0.034 + absf(b) * 0.012, lift + 0.006)
			var seam_a := _at(x0, y0, 0.004)
			var seam_b := _at(x1, y1, 0.004)
			_panel(seam_a, seam_b, lip_b, lip_a, FRONT, 0.15)
			_panel(lip_a, lip_b, lip_b - FRONT * 0.013, lip_a - FRONT * 0.013, -UP, -0.62)
			if i == 0 or i == 5:
				var lower := bottom_a if i == 0 else bottom_b
				var upper := top_a if i == 0 else top_b
				var rim := lip_a if i == 0 else lip_b
				var seam := seam_a if i == 0 else seam_b
				var out := Vector3.LEFT if i == 0 else Vector3.RIGHT
				_panel(lower, upper, upper - FRONT * 0.023, lower - FRONT * 0.023, out, -0.31)
				_panel(rim, seam, seam - FRONT * 0.022, rim - FRONT * 0.022, out, -0.17)
		if not tailored:
			_panel(_at(x - 0.008, y - 0.026, 0.016), _at(x + 0.008, y - 0.026, 0.016),
					_at(x + 0.008, y - h + 0.003, 0.009), _at(x - 0.008, y - h + 0.003, 0.009),
					FRONT, 0.053)
		_stud(_at(x, y - 0.023, 0.009 if tailored else 0.012), FRONT, 0.008)


	func _strap(points: PackedVector3Array, outward: Vector3, width: float, tone: float) -> void:
		var across := Vector3.RIGHT * width * 0.5
		var depth := outward * 0.009
		for i in points.size() - 1:
			var a := points[i]
			var b := points[i + 1]
			_panel(a - across, a + across, b + across, b - across, outward, tone)
			for s: float in [-1.0, 1.0]:
				var p := a + across * s
				var q := b + across * s
				_panel(p, q, q - depth, p - depth, Vector3.RIGHT * s, tone - 0.18)


	## A folded rear keeper, metal slide and two runs of pale thread.
	func _keep(back: PackedVector3Array) -> void:
		var centre := back[2].lerp(back[3], 0.32) + Vector3.BACK * 0.003
		for s: float in [-1, 1]:
			_box(centre + Vector3.UP * 0.015 * s, Vector3(0.036, 0.004, 0.008), 0.46, 0, true)
			_box(centre + Vector3.RIGHT * 0.016 * s, Vector3(0.004, 0.032, 0.009), 0.27, 0, true)
		_box(centre, Vector3(0.030, 0.006, 0.009), 0.35, 0, true)
		var loop := back[4].lerp(back[3], 0.36)
		_box(loop + Vector3.BACK * 0.004, Vector3(0.032, 0.057, 0.008), -0.33)
		_stud(loop + Vector3.BACK * 0.009, Vector3.BACK, 0.0058)
		for j in back.size() - 1:
			var a := back[j]
			var b := back[j + 1]
			var count := maxi(2, roundi(a.distance_to(b) / 0.007))
			for k in count:
				var p := a.lerp(b, (k + 0.18) / count) + Vector3.BACK * 0.0007
				var q := a.lerp(b, (k + 0.79) / count) + Vector3.BACK * 0.0007
				for s: float in [-1, 1]:
					var offset := Vector3.RIGHT * 0.0105 * s
					var width := Vector3.RIGHT * 0.00115
					_panel(p + offset, p + offset + width, q + offset + width, q + offset,
							Vector3.BACK, 0.44)


	func _kit(side: float, broad: bool) -> void:
		var yaw := -0.58 * side
		var axes := Basis(UP, yaw)
		var out := -axes.z
		var p := Vector3(0.109 * side, 0.027, -0.14)
		var w := 0.109 if broad else 0.087
		_box(p, Vector3(w, 0.115, 0.061), -0.46, yaw)
		var lid := p + out * 0.014 + UP * 0.038
		_box(lid, Vector3(w + 0.006, 0.05, 0.057), -0.29, yaw)
		_box(p + out * 0.04, Vector3(0.021, 0.074, 0.01), -0.55, yaw)
		_stud(p + out * 0.044 - UP * 0.016, out, 0.008)
		if broad:
			_box(p - out * 0.011 + UP * 0.059, Vector3(0.034, 0.041, 0.033), -0.32, yaw)


	# Start with a low standing shirt collar, then turn the outer cloth
	# down onto the lapel. Keep a notch at the throat, below the jaw.
	func _collar(officer: bool) -> void:
		# Join the two open notches across the throat. The inner cloth
		# follows the existing lapel fan before sinking into the chest.
		for s: float in [-1.0, 1.0]:
			var a := Vector3(0.026 * s, 0.522, -0.097)
			var b := Vector3(0.038 * s, 0.481, -0.128)
			var d := Vector3(0.051 * s, 0.428, -0.159)
			var e := Vector3(0.022 * s, 0.299, -0.17)
			var centre_a := Vector3(0, 0.522, -0.102)
			var centre_b := Vector3(0, 0.481, -0.133)
			var centre_d := Vector3(0, 0.428, -0.162)
			var centre_e := Vector3(0, 0.299, -0.174)
			_panel(centre_a, a, b, centre_b, FRONT, -0.12)
			_panel(centre_b, b, d, centre_d, FRONT, -0.1)
			_panel(centre_d, d, e, centre_e, FRONT, -0.08)
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		for i in 33:
			var a := TAU * i / 32
			var d := Vector3(sin(a), 0.0, -cos(a))
			var origin := Vector3(0, 0.0, 0.009)
			low.append(origin + Vector3(d.x * 0.095, 0.482, d.z * 0.112))
			high.append(origin + Vector3(d.x * 0.08, 0.548 + d.z * 0.012, d.z * 0.087))
			if i > 0:
				var p := high[i - 1]
				var q := high[i]
				_panel(low[i - 1], low[i], q, p, d, 0.49 if officer else -0.24)
				_panel(p, q, q.lerp(origin + UP * q.y, 0.2),
						p.lerp(origin + UP * p.y, 0.2), UP, 0.16)
		for s: float in [-1.0, 1.0]:
			var last_top := Vector3.ZERO
			var last_fold := Vector3.ZERO
			var last_edge := Vector3.ZERO
			for i in 17:
				var t := i / 16.0
				var a := lerpf(0.13, PI, t)
				var d := Vector3(s * sin(a), 0, -cos(a))
				var top := Vector3(d.x * 0.091, 0.556 + 0.016 * d.z, d.z * 0.101 + 0.009)
				var fold := Vector3(d.x * 0.112, 0.526 + 0.013 * d.z, d.z * 0.118 + 0.004)
				var edge := Vector3(d.x * 0.141, 0.494, d.z * 0.137 + 0.006)
				if i < 6:
					var f := absf((i - 2) / 4.0)
					edge.y = 0.439 + f * 0.055
					edge.z -= (1.0 - f) * 0.048
					if i == 0:
						edge = Vector3(s * 0.029, 0.488, -0.124)
				if i > 0:
					var outward := (d + UP * 0.54).normalized()
					_panel(last_top, top, fold, last_fold, outward, 0.02)
					_panel(last_fold, fold, edge, last_edge, outward, 0.24 if i < 6 else 0.12)
					var tuck := UP * 0.006 + d * 0.009
					_panel(last_edge, edge, edge - tuck, last_edge - tuck, -UP, -0.2)
					_panel(last_edge - tuck, edge - tuck, edge - 4.0 * tuck,
							last_edge - 4.0 * tuck, FRONT + d, -0.19)
					_panel(last_top, top, top - d * 0.017,
							last_top - d * 0.017, UP, 0.19)
				else:
					var inside := Vector3.RIGHT * s * 0.012 + FRONT * 0.008
					_panel(top, fold, fold - inside, top - inside, -inside, -0.24)
					_panel(fold, edge, edge - inside, fold - inside, -inside, -0.42)
				last_top = top
				last_fold = fold
				last_edge = edge


	func _shoulders(role: int) -> void:
		# Change only the upper two cross sections. Ease the high point
		# into the shoulder cap and keep the underarm free to swing.
		for i in 36:
			var a := i * TAU / 36
			var x := sin(a)
			var z := -cos(a)
			var t := absf(x)
			v[17 * 36 + i] = Vector3(x * 0.24, 0.445 - t * 0.014, z * 0.135 + 0.001)
			v[18 * 36 + i] = Vector3(x * 0.224, 0.472 - t * 0.014, z * 0.122 + 0.008)
		for i in range(13*36,22*36):
			v[i] = Shoulders.torso(v[i],1.,false)
		_renormalize(36, 23, 12, 22)
		for s: float in [-1.0, 1.0]:
			# Plain fabric shoulder tab, with turned edges. The plaster
			# shoulder pieces cover the shorter tabs in the interview.
			var end := 0.217 if role == 4 else 0.255
			var last_front := Vector3.ZERO
			var last_back := Vector3.ZERO
			for i in 7:
				var u := i / 6.0
				var x := lerpf(0.099, end, u)
				var y := 0.53 - (x - 0.098) * 0.374
				var width := 0.024 if i == 0 else 0.031
				var front := Vector3(x * s, y - 0.004, -width)
				var back := Vector3(x * s, y, width + 0.006)
				var depth := UP * 0.019
				if i > 0:
					_panel(last_front, front, back, last_back, UP, 0.12)
					_panel(last_front, front, front - depth, last_front - depth, FRONT, -0.235)
					_panel(last_back, back, back - depth, last_back - depth, -FRONT, -0.23)
				if i == 6:
					_panel(front, back, back - depth, front - depth, Vector3.RIGHT * s, -0.17)
				last_front = front
				last_back = back


	func coat(variant: int, equipped := false) -> void:
		# The original domed fasteners are part of the same cloth surface.
		for i in c.size():
			if c[i].r > 0.8:
				var tint := c[i]
				tint.b = 1.0
				c[i] = tint
		var officer := variant >= 3
		_shoulders(variant)
		_collar(officer)
		_binding(36, 10, 0.01, 0.98, 0.006, -0.48)
		_binding(36, 0, 0.35, 0.56, 0.0019, -0.24)
		# Plain belt slide over the leather, with no stamped decoration.
		_box(Vector3(0.0, 0.067, -0.157), Vector3(0.073, 0.043, 0.014), -0.53)
		for s: float in [-1.0, 1.0]:
			_box(Vector3(0, 0.067 + 0.021 * s, -0.165),
					Vector3(0.072, 0.005, 0.006), 0.41, 0.0, true)
			_box(Vector3(0.034 * s, 0.067, -0.165),
					Vector3(0.005, 0.042, 0.006), 0.32, 0.0, true)
			_box(Vector3(0.059 * s, 0.067, -0.147), Vector3(0.014, 0.068, 0.018), -0.24, -0.31 * s)
			_pocket(0.097 * s, 0.266, 0.098, 0.102, -0.004 * s, officer)
			_pocket(0.12 * s, -0.094, 0.114, 0.087, -0.019 * s, true)
			# Narrow folded edge of each lapel; below the gorget.
			var f := Vector3(0.009 * s, 0.257, -0.182)
			var g := Vector3(0.085 * s, 0.336, -0.157)
			var lip := Vector3(-0.005 * s, 0.003, -0.001)
			_panel(f, g, g + lip, f + lip, FRONT, 0.37)
			if variant <= 1:
				if not equipped:
					_kit(s, variant == 0)
				var webbing := v.size()
				var path := PackedVector3Array([
					Vector3(0.153 * s, 0.472, -0.076),
					Vector3(0.167 * s, 0.417, -0.124),
					Vector3(0.166 * s, 0.362, -0.128),
					_at(s * 0.164, 0.266, 0.024),
					_at(s * 0.159, 0.166, 0.023),
					Vector3(0.123 * s, 0.078, -0.133)])
				_strap(path, FRONT, 0.024, -0.42)
				var back := PackedVector3Array([_at(0.143 * s, 0.46, 0.0, true),
						_at(0.144 * s, 0.366, 0.017, true), _at(0.092 * s, 0.276, 0.018, true),
						_at(0.064 * s, 0.132, 0.018, true), _at(0.075 * s, 0.063, 0.004, true)])
				if equipped:
					back[0] = _at(0.143 * s, 0.46, 0.017, true)
					back[4] = _at(0.075 * s, 0.066, 0.021, true)
					var top := Vector3(0.148 * s, 0.511, 0.0)
					_strap(PackedVector3Array([path[0], top, back[0]]), UP, 0.027, -0.39)
					_keep(back)
				_strap(back, -FRONT, 0.027, -0.39)
				_box(path[3] + FRONT * 0.004, Vector3(0.029, 0.009, 0.011), 0.19, 0.0, true)
				if equipped:
					# Turned edges and a small adjuster sit on the moving strap.
					_box(path[3] + FRONT * 0.005 - UP * 0.026, Vector3(0.03, 0.004, 0.011), 0.49, 0.0, true)
					for edge: float in [-1, 1]:
						_box(path[3] + Vector3(edge * 0.014, -0.013, -0.005),
								Vector3(0.004, 0.029, 0.01), 0.34, 0.0, true)
					for i in range(webbing, c.size()):
						c[i].a = 0.5
		_box(Vector3(0.018, 0.067, -0.167), Vector3(0.032, 0.004, 0.004), 0.19, 0.0, true)
		# Rear storm yoke and short adjustable tab.
		for i in 12:
			var x := (i - 6) * 0.031
			var u := x + 0.031
			var a := _at(x, 0.305 + absf(x) * 0.37, 0.005, true)
			var b := _at(u, 0.305 + absf(u) * 0.37, 0.005, true)
			_panel(a, b, b + UP * 0.013, a + UP * 0.013, -FRONT, -0.26)
		_box(Vector3(0.0, 0.067, 0.141), Vector3(0.136, 0.041, 0.018), -0.29)
		for s: float in [-1.0, 1.0]:
			_stud(Vector3(s * 0.052, 0.067, 0.149), -FRONT, 0.008)
