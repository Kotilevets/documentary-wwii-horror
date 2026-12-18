extends RefCounted
## Sectioned silhouettes for the undistorted figure under the patrol skin,
## the investigator and peripheral figures. Each profile is shared across
## instances. Existing limb names, shoulder/hip pivots and materials stay put.
## A section is height, half-width, depth radius and forward/back offset.
const SECTIONS := {
	"Coat": [
		[-0.525, 0.237, 0.178, 0.025], [-0.503, 0.24, 0.182, 0.024],
		[-0.460, 0.233, 0.176, 0.018], [-0.26, 0.214, 0.154, 0.005],
		[-0.06, 0.186, 0.139, 0.0], [0.02, 0.172, 0.138, -0.003],
		[0.043, 0.181, 0.145, -0.003], [0.091, 0.18, 0.144, -0.003],
		[0.103, 0.176, 0.136, -0.003], [0.27, 0.206, 0.162, -0.01],
		[0.38, 0.226, 0.152, -0.006], [0.445, 0.232, 0.135, 0.001],
		[0.48, 0.185, 0.116, 0.008], [0.513, 0.125, 0.105, 0.004],
		[0.525, 0.097, 0.083, 0.005]],
	"Leg": [
		[-0.25, 0.078, 0.146, -0.055], [-0.225, 0.079, 0.147, -0.055],
		[-0.188, 0.076, 0.135, -0.051], [-0.146, 0.065, 0.085, -0.01],
		[-0.119, 0.061, 0.074, 0.003], [0.022, 0.077, 0.09, 0.014],
		[0.097, 0.081, 0.092, 0.008], [0.11, 0.075, 0.087, 0.01],
		[0.138, 0.086, 0.096, -0.001], [0.25, 0.082, 0.103, -0.007]],
	"Arm": [
		[-0.365, 0.022, 0.03, -0.116], [-0.342, 0.036, 0.048, -0.13],
		[-0.289, 0.042, 0.054, -0.123], [-0.246, 0.036, 0.04, -0.097],
		[-0.238, 0.057, 0.066, -0.093], [-0.191, 0.059, 0.068, -0.075],
		[-0.181, 0.055, 0.062, -0.069], [-0.08, 0.069, 0.076, -0.016],
		[-0.038, 0.068, 0.076, 0.012], [0.012, 0.067, 0.076, 0.028],
		[0.072, 0.065, 0.068, 0.012], [0.105, 0.066, 0.069, 0.004],
		[0.212, 0.068, 0.071, 0.0], [0.265, 0.075, 0.089, 0.003],
		[0.306, 0.071, 0.081, 0.0], [0.33, 0.035, 0.047, 0.0]],
	"Head": [
		[-0.154, 0.069, 0.069, 0.014], [-0.118, 0.06, 0.069, 0.017],
		[-0.096, 0.054, 0.079, -0.002], [-0.085, 0.059, 0.091, -0.011],
		[-0.073, 0.067, 0.095, -0.011], [-0.059, 0.076, 0.098, -0.005],
		[-0.051, 0.079, 0.101, -0.006], [-0.046, 0.08, 0.103, -0.006],
		[-0.042, 0.081, 0.103, -0.004], [-0.038, 0.082, 0.105, -0.006],
		[-0.031, 0.084, 0.105, -0.004], [-0.021, 0.087, 0.106, -0.001],
		[-0.016, 0.088, 0.107, 0], [-0.011, 0.089, 0.108, 0.001],
		[-0.004, 0.091, 0.111, 0.002], [0.006, 0.095, 0.112, 0.003],
		[0.012, 0.097, 0.113, 0.004], [0.018, 0.098, 0.112, 0.005],
		[0.023, 0.098, 0.111, 0.005], [0.027, 0.098, 0.111, 0.005],
		[0.031, 0.098, 0.111, 0.005], [0.037, 0.098, 0.113, 0.005],
		[0.046, 0.099, 0.116, 0.005], [0.053, 0.099, 0.117, 0.005],
		[0.061, 0.099, 0.116, 0.006], [0.079, 0.099, 0.112, 0.008],
		[0.093, 0.094, 0.106, 0.009], [0.116, 0.072, 0.086, 0.009],
		[0.125, 0.03, 0.035, 0.012]],
	# Inner lip, rolled edge, flared skirt and crown. Keep the 1.82 m
	# ceiling/visibility probe used for the peripheral soldier.
	"Helmet": [
		[-0.040, 0.105, 0.107, 0.005], [-0.043, 0.149, 0.159, 0.006],
		[-0.040, 0.152, 0.162, 0.006], [-0.034, 0.152, 0.162, 0.006],
		[-0.029, 0.146, 0.156, 0.006], [0.006, 0.132, 0.137, 0.005],
		[0.069, 0.128, 0.132, 0.005], [0.100, 0.120, 0.125, 0.005],
		[0.125, 0.104, 0.109, 0.005], [0.144, 0.079, 0.084, 0.005],
		[0.156, 0.042, 0.049, 0.004], [0.160, 0.009, 0.01, 0.004]],
	"Cap": [
		[-0.045, 0.114, 0.122, 0.0], [-0.032, 0.119, 0.143, -0.018],
		[-0.023, 0.115, 0.126, 0.0], [0.009, 0.122, 0.134, 0.0],
		[0.028, 0.141, 0.148, -0.004], [0.044, 0.127, 0.134, 0.0],
		[0.045, 0.025, 0.032, 0.0]],
}

static var _shared := {}


static func fit(visual: Node3D) -> void:
	var shell := visual.get_node_or_null("Shell") as InvestigatorShell
	for part in ["Coat", "LegL", "LegR", "ArmL", "ArmR", "Head", "Cap", "Helmet"]:
		var mi := visual.get_node_or_null(NodePath(part)) as MeshInstance3D
		if mi == null or not mi.mesh is PrimitiveMesh:
			continue
		var key := str(part) if SECTIONS.has(part) else str(part).left(3)
		var folded := 0.0
		if key == "Arm":
			var side := signf(mi.position.x)
			mi.position.x = side * 0.25
			if shell != null:
				# The seated boy sees bare hands folded at the waist. The
				# sleeve and skin share a shader and a single draw surface.
				folded = side
				mi.material_override = (visual.get_node("Head") as MeshInstance3D).material_override
			else:
				mi.rotation.z = -side * 0.046
				mi.position.z = side * 0.018
			var band := visual.get_node_or_null("Armband") as MeshInstance3D
			if side < 0 and band != null:
				band.transform = mi.transform.translated_local(Vector3.UP * 0.16)
		var variant := key if folded == 0.0 else "Folded" + str(part)
		if not _shared.has(variant):
			var steps := 36 if key in ["Helmet", "Coat"] else 20
			_shared[variant] = _surface(key, SECTIONS[key], 72 if key == "Head" else steps, folded)
		mi.mesh = _shared[variant]
	if shell != null:
		preload("res://src/rendering/interview_pose.gd").new().attach(visual, shell)


# Two unsigned channels carry highlights and occlusion respectively.
static func _tone(value: float) -> Color:
	return Color(maxf(value, 0.0), maxf(-value, 0.0), 0.0)


static func _falloff(offset: float, width: float) -> float:
	var t := offset / width
	return exp(-t * t)


## Forward relief and tonal modelling share the same landmarks. The eyes
## sit behind the wire rims at 1.648 m. The entire profile stays behind
## the policeman's flat plaster face, 13 cm forward of the head origin.
static func _face(x: float, y: float, front: float) -> Vector2:
	var u := absf(x)
	var hair := smoothstep(-0.049, 0.008, y) * (1.0 - smoothstep(0.08, 0.49, front))
	var shade := -0.28 - 0.58 * hair
	if front < 0.18 or y < -0.098:
		return Vector2(0, shade - 0.27 * (1.0 - hair))
	var eye := u - 0.042
	var brow := _falloff(eye, 0.028) * _falloff(y - 0.051 + eye * 0.18, 0.007)
	var socket := _falloff(eye, 0.027) * _falloff(y - 0.027, 0.016)
	var lid := _falloff(eye, 0.018) * _falloff(y - 0.029 + eye * 0.09, 0.0047)
	var pupil := _falloff(eye, 0.0065) * _falloff(y - 0.025, 0.006)
	var bag := _falloff(eye, 0.023) * _falloff(y - 0.012 - 9.0 * eye * eye, 0.006)
	var cheek := _falloff(u - 0.053, 0.033) * _falloff(y + 0.005, 0.024)
	var z := 0.008 * socket + 0.002 * bag - 0.009 * cheek - 0.005 * brow
	shade += 0.12 * cheek - 0.3 * socket - 0.31 * bag - 0.7 * brow - 0.31 * lid - 0.47 * pupil

	var bridge := _falloff(x, 0.012) * _falloff(y - 0.013, 0.035)
	var tip := _falloff(x, 0.015) * _falloff(y + 0.008, 0.01)
	var wing := _falloff(u - 0.014, 0.008) * _falloff(y + 0.012, 0.008)
	var nostril := _falloff(u - 0.011, 0.006) * _falloff(y + 0.016, 0.004)
	z -= 0.012 * bridge + 0.012 * tip + 0.008 * wing
	shade += 0.09 * bridge - 0.61 * nostril - 0.24 * _falloff(x, 0.02) * _falloff(y + 0.019, 0.005)

	# Thin, closed lips and a shallow crease running down each cheek.
	var line := y + 0.042 + x * 0.052 + 0.004 * smoothstep(0.018, 0.034, u)
	var mouth := 1.0 - smoothstep(0.024, 0.036, u)
	var fold := _falloff(u - 0.012 + y * 0.51, 0.005) * _falloff(y + 0.036, 0.024)
	z += 0.0025 * fold - 0.002 * mouth * _falloff(line, 0.009)
	shade -= 0.27 * fold + mouth * (0.66 * _falloff(line, 0.004) + 0.31 * _falloff(line + 0.016, 0.006))
	shade -= 0.23 * (1.0 - smoothstep(-0.07, -0.024, y)) + 0.12 * _falloff(u - 0.07, 0.016)
	return Vector2(z, clampf(shade, -1.0, 0.0))


## The investigator rests one hand over the other. Turn each cross
## section around the bend, keeping the outer elbow rounded.
static func _fold(p: Vector3, centre_z: float, side: float) -> Vector3:
	if p.y >= 0.012:
		return p
	var elbow := Vector3(0, 0.012, 0.028)
	var wrist := Vector3(-side * 0.165, -0.103 - side * 0.014, -0.228 + side * 0.031)
	var t := clampf((elbow.y - p.y) / 0.25, 0.0, 1.0)
	var centre := elbow.lerp(wrist, t)
	var turn := Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, wrist.direction_to(elbow)),
			smoothstep(0.0, 0.39, t))
	if p.y < -0.238:
		var hand := clampf((-p.y - 0.238) / 0.127, 0.0, 1.0)
		centre += Vector3(-side * 0.087, -0.008, -0.014) * hand
		turn = turn.slerp(Quaternion(Vector3.UP, Vector3.RIGHT * side), hand)
	return centre + Basis(turn) * Vector3(p.x, 0, p.z - centre_z)


static func _oval(vertices: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, index: PackedInt32Array, radii: Vector3, at: Vector3, shade: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.rings = 4
	ball.radial_segments = 10
	var data := ball.surface_get_arrays(0)
	var origin := vertices.size()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for point in points:
		vertices.append(at + point * radii)
		normals.append((point / radii).normalized())
		colors.append(_tone(shade))
	for i in data[Mesh.ARRAY_INDEX]:
		index.append(origin + int(i))


static func _fingers(vertices: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, index: PackedInt32Array, side: float) -> void:
	var palm := Vector3(-side * 0.251, -0.111 - side * 0.014, -0.239 + side * 0.031)
	for i in 4:
		var at := palm + Vector3(-side * (0.026 - 0.005 * i), 0.028 - 0.018 * i, -0.017)
		_oval(vertices, normals, colors, index, Vector3(0.048 - 0.004 * i, 0.009, 0.012), at, -0.36 - 0.044 * i)
	_oval(vertices, normals, colors, index, Vector3(0.038, 0.016, 0.018),
			palm + Vector3(side * 0.039, 0.034, -0.025), -0.29)


static func _surface(key: String, sections: Array, steps: int, folded: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for row in sections:
		for i in steps:
			var a := TAU * i / steps
			if key == "Head":
				# Concentrate samples around the eyes, lips and bridge.
				a -= 0.56 * sin(a)
			var y := float(row[0])
			var x := sin(a) * float(row[1])
			var z := float(row[3]) - cos(a) * float(row[2])
			var relief := 0.0
			if key == "Head":
				var face := _face(x, y, cos(a))
				z += face.x
				relief = face.y
			elif key == "Helmet":
				# Raise only the brow, leaving a skirt over the nape and ears.
				var lip := 1.0 - smoothstep(-0.02, 0.12, y)
				relief = -0.42 if float(row[1]) < 0.11 and y < 0.0 else 0.12 * lip
				y += 0.081 * lip * smoothstep(0.25, 0.72, cos(a))
			elif key == "Coat":
				if y < -0.04:
					z += 0.015 * cos(8.0 * a) * cos(a) * -y / 0.525
					relief = 0.17 * cos(8.0 * a)
				if y >= 0.043 and y <= 0.091:
					relief = -0.46
				elif i == 0:
					z += 0.005
					relief = -0.34
			elif (key == "Leg" and y < 0.11) or (key == "Arm" and y < -0.15):
				relief = -0.42
			elif key == "Cap" and y < 0.01:
				relief = -0.38
			var point := Vector3(x, y, z)
			if folded != 0.0:
				point = _fold(point, float(row[3]), folded)
				if y > -0.24:
					relief = -0.92 + relief * 0.065
				else:
					relief = -0.37
			vertices.append(point)
			colors.append(_tone(relief))
	for j in sections.size():
		for i in steps:
			var n := j * steps + i
			var right := j * steps + (i + 1) % steps
			var left := j * steps + posmod(i - 1, steps)
			var up := vertices[mini(j + 1, sections.size() - 1) * steps + i] - vertices[maxi(j - 1, 0) * steps + i]
			normals.append(up.cross(vertices[right] - vertices[left]).normalized())
			if j < sections.size() - 1:
				index.append_array(PackedInt32Array([n, right, n + steps, right, right + steps, n + steps]))
	# Separate flat ends so the edge of the cap and the soles stay crisp.
	for end in [0, sections.size() - 1]:
		var origin := vertices.size()
		for i in steps:
			vertices.append(vertices[int(end) * steps + i])
			normals.append(Vector3.DOWN if end == 0 else Vector3.UP)
			colors.append(colors[int(end) * steps + i])
		for i in range(1, steps - 1):
			if end == 0:
				index.append_array(PackedInt32Array([origin, origin + i + 1, origin + i]))
			else:
				index.append_array(PackedInt32Array([origin, origin + i, origin + i + 1]))
	if key == "Coat":
		_lapels(vertices, normals, colors, index)
		for i in 4:
			_oval(vertices, normals, colors, index, Vector3(0.013, 0.011, 0.007),
					Vector3(0.024, 0.13 + i * 0.053, -0.146 - i * 0.008), 0.82)
	elif key == "Head":
		for s in [-1, 1]:
			_oval(vertices, normals, colors, index, Vector3(0.014, 0.031, 0.021),
					Vector3(0.095 * s, 0.003, -0.005), -0.47)
	elif folded != 0.0:
		_fingers(vertices, normals, colors, index, folded)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Sharp folded edges share the coat surface. Points run from the throat to
## the overlap on the chest, with an inset notch below the collar.
static func _lapels(vertices: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, index: PackedInt32Array) -> void:
	var pattern := PackedVector3Array([
		Vector3(0.024, 0.52, -0.091), Vector3(0.108, 0.503, -0.092),
		Vector3(0.165, 0.421, -0.125), Vector3(0.119, 0.415, -0.142),
		Vector3(0.149, 0.402, -0.135), Vector3(0.009, 0.257, -0.181),
		Vector3(0.046, 0.428, -0.161)])
	for sign_x in [-1.0, 1.0]:
		var side := float(sign_x)
		for i in 5:
			var a := pattern[6]
			var b := pattern[i]
			var c := pattern[i + 1]
			a.x *= side
			b.x *= side
			c.x *= side
			# Tuck the free edge back into the cloth for side views.
			var tuck := Vector3.BACK * 0.034
			for triangle in [[a, b, c], [c, b, b + tuck], [c, b + tuck, c + tuck]]:
				var normal: Vector3 = (triangle[2] - triangle[0]).cross(triangle[1] - triangle[0]).normalized()
				var origin := vertices.size()
				if side > 0.0:
					normal = -normal
					index.append_array(PackedInt32Array([origin, origin + 2, origin + 1]))
				else:
					index.append_array(PackedInt32Array([origin, origin + 1, origin + 2]))
				for point in triangle:
					vertices.append(point)
					normals.append(normal)
					if point == a:
						colors.append(_tone(0.45))
					else:
						colors.append(_tone(0.15 if normal.z < -0.1 and i != 2 else -0.28))
