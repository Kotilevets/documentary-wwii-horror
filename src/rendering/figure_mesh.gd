extends RefCounted
## Sectioned silhouettes for the undistorted figure under the patrol skin,
## the investigator and peripheral figures. Each profile is shared across
## instances. Existing limb names, shoulder/hip pivots and materials stay put.
## A section is height, half-width, depth radius and forward/back offset.
const SECTIONS := {
	"Coat": [
		[-0.525, 0.237, 0.178, 0.025], [-0.503, 0.24, 0.182, 0.024],
		# Closely spaced hem and knee sections for the cloth deformation.
		[-0.460, 0.233, 0.176, 0.018], [-0.393, 0.227, 0.169, 0.014],
		[-0.326, 0.221, 0.162, 0.009], [-0.26, 0.214, 0.154, 0.005],
		[-0.193, 0.205, 0.149, 0.003], [-0.126, 0.196, 0.144, 0.001],
		[-0.06, 0.186, 0.139, 0.0], [0.02, 0.172, 0.138, -0.003],
		[0.043, 0.181, 0.145, -0.003], [0.091, 0.18, 0.144, -0.003],
		[0.103, 0.176, 0.136, -0.003], [0.27, 0.206, 0.162, -0.01],
		[0.333, 0.216, 0.159, -0.007], [0.38, 0.219, 0.152, -0.006],
		[0.407, 0.225, 0.146, -0.003], [0.44, 0.224, 0.135, 0.001],
		[0.467, 0.202, 0.122, 0.004], [0.487, 0.158, 0.113, 0.005],
		[0.505, 0.131, 0.107, 0.004], [0.513, 0.125, 0.105, 0.004],
		[0.525, 0.097, 0.083, 0.005]],
	"Leg": [
		[-0.25, 0.078, 0.146, -0.055], [-0.225, 0.079, 0.147, -0.055],
		[-0.207, 0.077, 0.147, -0.054], [-0.188, 0.074, 0.135, -0.051],
		[-0.169, 0.068, 0.103, -0.03], [-0.146, 0.063, 0.085, -0.01],
		[-0.119, 0.057, 0.071, 0.003], [-0.084, 0.056, 0.065, 0.003],
		[-0.046, 0.062, 0.074, 0.009], [0.022, 0.074, 0.088, 0.015],
		[0.097, 0.081, 0.092, 0.008], [0.11, 0.075, 0.087, 0.01],
		[0.138, 0.081, 0.088, -0.001], [0.181, 0.078, 0.092, -0.009],
		[0.215, 0.081, 0.097, -0.012], [0.25, 0.082, 0.103, -0.007]],
	"Arm": [
		[-0.365, 0.022, 0.03, -0.116], [-0.342, 0.036, 0.048, -0.13],
		[-0.289, 0.042, 0.054, -0.123], [-0.246, 0.036, 0.04, -0.097],
		[-0.238, 0.057, 0.066, -0.093], [-0.191, 0.059, 0.068, -0.075],
		[-0.181, 0.055, 0.062, -0.069], [-0.08, 0.069, 0.076, -0.016],
		[-0.038, 0.068, 0.076, 0.012], [0.012, 0.067, 0.076, 0.028],
		[0.042, 0.067, 0.071, 0.023], [0.072, 0.063, 0.067, 0.012],
		[0.105, 0.066, 0.069, 0.004], [0.158, 0.071, 0.075, 0.001],
		[0.212, 0.068, 0.071, 0.0], [0.248, 0.073, 0.081, 0.003],
		[0.278, 0.074, 0.084, 0.002], [0.302, 0.067, 0.075, 0.0],
		[0.32, 0.055, 0.064, 0.0], [0.33, 0.035, 0.047, 0.0]],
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

const Portrait := preload("res://src/rendering/portrait.gd")
const Uniform := preload("res://src/rendering/uniform.gd")
const SURFACES := {"Head": 1.0, "Coat": 2.0, "Leg": 3.0, "Arm": 4.0, "Cap": 5.0, "Helmet": 6.0}
static var _shared := {}


static func fit(visual: Node3D, role := 0, equipped := false) -> void:
	var shell := visual.get_node_or_null("Shell") as InvestigatorShell
	var folded_skin: ShaderMaterial
	if shell != null:
		role = 4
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
				if not folded_skin:
					var original := (visual.get_node("Head") as MeshInstance3D).material_override
					folded_skin = original.duplicate() as ShaderMaterial
					preload("res://src/rendering/hand_maps91.gd").bind(folded_skin)
					folded_skin.set_shader_parameter(&"hand_age91",Portrait.AGE87[Portrait.Cast.EGOR])
					folded_skin.set_shader_parameter(&"hand_seed91",float(Portrait.Cast.EGOR))
				mi.material_override = folded_skin
			else:
				mi.rotation.z = -side * 0.046
				mi.position.z = side * 0.018
			var band := visual.get_node_or_null("Armband") as MeshInstance3D
			if side < 0 and band != null:
				band.transform = mi.transform.translated_local(Vector3.UP * 0.16)
		mi.set_instance_shader_parameter(&"fabric", 7.0 if folded != 0.0 else SURFACES[key])
		var variant := (str(part) if key == "Arm" else key) + str(role)
		var separate := equipped and key == "Coat" and shell == null
		if separate:
			variant += "_webbing"
		if not _shared.has(variant):
			var steps := 36 if key in ["Helmet", "Coat"] else 20
			if key == "Head":
				_shared[variant] = Portrait.make(SECTIONS.Head, role)
			else:
				var hand := signf(mi.position.x) if key == "Arm" else 0.0
				_shared[variant] = _surface(key, SECTIONS[key], steps, folded, role, hand, separate)
		mi.mesh = _shared[variant]
		if key == "Head" and mi.material_override is ShaderMaterial:
			# Shared meshes, separate material values for each guard. The
			# roster may subsequently duplicate this block for its scar maps.
			var skin := mi.material_override.duplicate() as ShaderMaterial
			var cast := [Portrait.Cast.SOLDIER, Portrait.Cast.SENTRY, Portrait.Cast.NEIGHBOUR,
					Portrait.Cast.YOUTH, Portrait.Cast.EGOR]
			Portrait.bind_skin(skin,cast[clampi(role,0,4)],"investigator" if shell!=null else "")
			Portrait.Cornea.track(mi,skin)
			mi.material_override = skin
			preload("res://src/rendering/throat97.gd").uniform103(mi,visual.get_node_or_null("Coat") as Node3D)
		if key == "Leg" or key == "Coat":
			mi.extra_cull_margin = 0.58
	var gorget := visual.get_node_or_null("Gorget") as MeshInstance3D
	if gorget and gorget.mesh is BoxMesh:
		gorget.mesh = Uniform.gorget()
	if shell != null:
		preload("res://src/rendering/interview_pose.gd").new().attach(visual, shell)


# Two unsigned channels carry highlights and occlusion respectively.
static func _tone(value: float) -> Color:
	return Color(maxf(value, 0.0), maxf(-value, 0.0), 0.0)


## The investigator rests one hand over the other. Turn each cross
## section around the bend, keeping the outer elbow rounded.
static func _fold(p: Vector3, centre_z: float, side: float) -> Vector3:
	if p.y >= .105:
		return p
	var elbow := Vector3(0, 0.012, 0.028)
	var wrist := Vector3(-side * 0.165, -0.103 - side * 0.014, -0.228 + side * 0.031)
	var t := clampf((elbow.y - p.y) / 0.25, 0.0, 1.0)
	var centre := elbow.lerp(wrist, t)
	var turn := Quaternion(Vector3.UP, wrist.direction_to(elbow))
	var ray := Vector3(p.x,0.,p.z-centre_z)
	# Rotate on both sides of the elbow. Twisting only the distal half
	# used to fold the inside triangles back across the central loop.
	if p.y>-.08:
		var phase := inverse_lerp(.105,-.08,p.y)
		# The forearm is held across the chest. Measure compression in
		# its actual plane so a left and right sleeve fold towards each other.
		var inner := (wrist-elbow).slide(Vector3.UP).normalized()
		var lateral := Vector3.DOWN.cross(inner)
		var direction := ray.normalized()
		var flex := .5-.5*cos(turn.get_angle())
		var contour := preload("res://src/rendering/elbow106.gd").relief(phase,
				direction.dot(lateral),direction.dot(inner),flex,.0,side,false)
		var strain := clampf(ray.dot(inner)*turn.get_angle()/.185,.0,.72)
		var slack := sqrt(strain*(2.-strain))
		var wave := sin(phase*12.4+side*ray.x*18.)
		ray *= 1.+contour+(.087*slack*wave-.15*strain)*pow(sin(phase*PI),2.)
		var high := Vector3(0,.105,.004)
		var low := elbow.lerp(wrist,.092/.25)
		centre = high.lerp(elbow,phase).lerp(elbow.lerp(low,phase),phase)
		turn = Quaternion.IDENTITY.slerp(turn,phase)
	if p.y < -0.238:
		var hand := clampf((-p.y - 0.238) / 0.127, 0.0, 1.0)
		centre += Vector3(-side * 0.087, -0.008, -0.014) * hand
		turn = turn.slerp(Quaternion(Vector3.UP, Vector3.RIGHT * side), hand)
	return centre + Basis(turn) * ray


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


# Palm-local control points for the investigator. The upper hand
# follows the wrist more loosely than the hand supporting its weight.
static func folded_path93(i: int, side: float) -> Array:
	var palm := Vector3(-side*.251,-.111-side*.014,-.239+side*.031)
	if i==4:
		var root := palm+Vector3(side*.079,.021,-.021)
		return [root,root+Vector3(-side*.026,.016,-.013),
				root+Vector3(-side*.049,.026,-.012),root+Vector3(-side*.068,.025,-.003)]
	var at := palm+Vector3(side*(.008+.001*i),.028-.018*i,-.017+.0007*i)
	var along: float = [.075,.081,.074,.061][i]
	var lateral := .0011*(1.15-i)-.003
	var bend := .84+.144*i+.095*side
	return [at,at+Vector3(-side*along*.469,lateral*.61,-.0046+.00074*i),
			at+Vector3(-side*along*.764,lateral*.89,.0016*bend),
			at+Vector3(-side*along,lateral,.0138*bend)]


static func opposite107(side: float) -> RefCounted:
	# Both Arm nodes sit 250 mm from centre. Express the other sleeve
	# in this hand's coordinates before applying the common interview pose.
	var across := Vector3(-side*.5,.0,.0)
	var elbow := Vector3(.0,.012,.028)
	var wrist := Vector3(side*.165,-.103+side*.014,-.228-side*.031)
	return preload("res://src/rendering/support107.gd").new(across+elbow,across+wrist,.069)


static func _fingers(vertices: PackedVector3Array, normals: PackedVector3Array,
		colors: PackedColorArray, index: PackedInt32Array, side: float,
		chart: PackedVector2Array, phase: PackedVector2Array) -> void:
	# Follow the back of each crossed hand around the other wrist.
	# Convert the digit's nail and crease values to the two channels
	# expected by the interview shader, below its sleeve threshold.
	const Body := preload("res://src/rendering/stage84.gd")
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skin := Color(.5,.4,.3)
	var support := opposite107(side)
	var paths := []
	var widths := PackedFloat32Array()
	for i in 5:
		paths.append(folded_path93(i,side))
		widths.append(.0145 if i==4 else .0103-.0005*i)
	var join := Body.seat108(paths,widths,support)
	Body.posed_hand108(s,0,paths,widths,Vector3.FORWARD,Vector3(-.35*side,.49,-.84),
			skin,true,side,support,join)
	# Keep root indices stable. SurfaceTool.generate_normals() would
	# reindex in triangle order before we attach the four root rings.
	var data := s.commit_to_arrays()
	var face_start := index.size()
	var offset := vertices.size()
	for i in 4: join.starts[i]+=offset
	index.append_array(Body.Knuckles.seam(vertices.slice(0,20),0,join.roots,join.starts))
	vertices.append_array(data[Mesh.ARRAY_VERTEX])
	normals.resize(vertices.size())
	chart.append_array(data[Mesh.ARRAY_TEX_UV])
	phase.append_array(data[Mesh.ARRAY_TEX_UV2])
	for c: Color in data[Mesh.ARRAY_COLOR]:
		colors.append(_tone(c.r-.842))
	for j: int in data[Mesh.ARRAY_INDEX]:
		index.append(offset+j)
	# Average across both sides of the actual web, including the palm.
	for k in range(face_start,index.size(),3):
		var a := index[k]
		var b := index[k+1]
		var c := index[k+2]
		var n := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a]).normalized()
		for q: int in [a,b,c]:
			normals[q]+=n*(.22 if q<offset else 1.)
	for k in 20: normals[k]=normals[k].normalized()
	for k in range(offset,vertices.size()): normals[k]=normals[k].normalized()


static func _surface(key: String, sections: Array, steps: int, folded: float, role: int, hand: float,
		equipped := false) -> ArrayMesh:
	var chart := PackedVector2Array()
	var phase := PackedVector2Array()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for row in sections:
		for i in steps:
			var a := TAU * i / steps
			var y := float(row[0])
			var x := sin(a) * float(row[1])
			var z := float(row[3]) - cos(a) * float(row[2])
			var relief := 0.0
			if key == "Helmet":
				# Raise only the brow, leaving a skirt over the nape and ears.
				var lip := 1.0 - smoothstep(-0.02, 0.12, y)
				relief = -0.42 if float(row[1]) < 0.11 and y < 0.0 else 0.12 * lip
				y += 0.081 * lip * smoothstep(0.25, 0.72, cos(a))
			elif key == "Coat":
				# Shoulder blade contours and a hollow along the spine. The
				# breast insignia and kit on the front retain their depth.
				var shoulder := smoothstep(.34,.459,y)*(1.-smoothstep(.461,.511,y))
				y -= .015*shoulder*absf(sin(a))
				if z>0.:
					var blade := smoothstep(.166,.35,y)*(1.-smoothstep(.414,.503,y))
					var ridge := smoothstep(.027,.121,absf(x))*(1.-smoothstep(.151,.221,absf(x)))
					z += blade*(.011*ridge-.004*(1.-smoothstep(.0,.052,absf(x))))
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
				# The arms fold in opposite directions. Register the thenar
				# side and the extensor surface before twisting the wrist.
				chart.append(Vector2(-folded*sin(a),cos(a)))
				phase.append(Vector2(clampf((-y-.246)/.119,.0,1.),-1. if y<=-.238 else .0))
				point = _fold(point, float(row[3]), folded)
				if y<-.28:
					# Orient the palm along the metacarpals, ending just
					# proximal to the web instead of covering the digits.
					var centre := Vector3(-folded*.165,-.103-folded*.014,-.228+folded*.031)
					var along := .062 if y<-.35 else (.044 if y<-.31 else .019)
					var width := .039 if y<-.31 else .036
					var depth := .017 if y<-.35 else (.022 if y<-.31 else .028)
					# The resting thumb crosses the radial edge obliquely.
					var thenar := smoothstep(.09,.76,-folded*sin(a))*smoothstep(-.62,.29,cos(a))
					thenar *= 1.-smoothstep(.033,.065,along)
					point=centre+Vector3(-folded*along,-.092*along-folded*width*sin(a),
							-.28*along-depth*cos(a))
					point+=Vector3(-.001*folded,.005,-.0042)*thenar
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
			if folded != 0.0:
				chart.append(chart[int(end) * steps + i])
				phase.append(phase[int(end) * steps + i])
		if end==0 and key=="Arm" and (folded!=.0 or hand!=.0): continue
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
	elif folded != 0.0:
		_fingers(vertices, normals, colors, index, folded, chart, phase)
	Uniform.tailor(key, role, folded, vertices, normals, colors, index, hand, equipped)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	if folded != 0.0:
		# Uniform.tailor appends buttons and piping after the fingers.
		chart.resize(vertices.size())
		phase.resize(vertices.size())
		arrays[Mesh.ARRAY_TEX_UV] = chart
		arrays[Mesh.ARRAY_TEX_UV2] = phase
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
