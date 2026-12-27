extends RefCounted
## One indexed surface, including lids, irises, closed lips and pinnae.
## Local measurements in millimetres. Forward is -Z. The caller retains
## the original Head transform, material, animation, and per-role cache.

const ATLAS := preload("res://assets/textures/cast/portraits83.png")
const Cornea := preload("res://src/rendering/cornea90.gd")
const Acting := preload("res://src/rendering/performance84.gd")
const RETURN := preload("res://assets/textures/cast/return83.png")
# All landmarks refer to the unmodified sheet. Midpoint, eye height, half
# eye span and nostril height, followed by lip seam, chin and mouth width.
enum Cast { MOTHER, TEACHER, ELDER, GIRL, BOY, YOUTH, FATHER, NEIGHBOUR, SOLDIER,
	LIZA, ANNA, POLYA, VERA, SASHKA, MITYA, EGOR, SENTRY, MILLER }
const LANDMARKS := [
	[216,174,66,261,318,404,53], [629,160,64,256,314,400,51],
	[1051,170,65,257,310,394,54], [218,575,63,654,712,795,47],
	[631,561,63,634,695,789,49], [1052,557,64,641,699,789,49],
	[216,989,68,1072,1136,1232,57], [633,988,66,1070,1129,1222,57],
	[1051,992,65,1081,1140,1232,50],
	[221,171,63,258,309,386,47], [633,168,65,256,306,387,53],
	[1053,167,61,246,297,384,52], [222,586,58,664,709,784,43],
	[632,569,61,650,704,785,46], [1053,584,57,651,704,786,44],
	[220,990,66,1080,1140,1222,57], [633,982,63,1068,1124,1216,55],
	[1057,986,63,1073,1128,1213,56]
]
# Linear iris reflectance and pupil radius (millimetres). Linked to the
# actor, so changing a headscarf or a coat cannot change their eyes.
const IRIS87 := [
	Vector4(.125,.065,.028,2.38), Vector4(.061,.108,.122,2.32), Vector4(.092,.123,.119,2.06),
	Vector4(.097,.107,.052,2.64), Vector4(.057,.104,.145,2.66), Vector4(.096,.080,.045,2.54),
	Vector4(.067,.098,.105,2.23), Vector4(.130,.071,.032,2.28), Vector4(.071,.083,.061,2.23),
	Vector4(.089,.107,.066,2.39), Vector4(.115,.069,.032,2.24), Vector4(.089,.103,.124,2.13),
	Vector4(.069,.096,.131,2.58), Vector4(.122,.079,.036,2.64), Vector4(.098,.112,.071,2.63),
	Vector4(.081,.109,.133,2.36), Vector4(.117,.079,.037,2.28), Vector4(.073,.094,.084,2.14)
]
# Age and relative mottling of the exposed skin. Values are artistic,
# independent of the actors' historical prototypes.
const AGE87 := [.40,.36,.95,.08,.07,.18,.51,.69,.32,.33,.51,.73,.11,.08,.06,.52,.36,.68]
const NEIGHBOURS := {
	"mother":Cast.MOTHER, "teacher":Cast.TEACHER, "grandma":Cast.ELDER, "girl":Cast.GIRL,
	"boy":Cast.BOY, "father":Cast.FATHER, "neighbour":Cast.NEIGHBOUR, "guard":Cast.SOLDIER
}
const NAMED := {
	"Лиза":Cast.LIZA, "Митя":Cast.MITYA, "Анна Павловна":Cast.ANNA, "Тётя Поля":Cast.POLYA,
	"Вера":Cast.VERA, "Сашка":Cast.SASHKA, "Егор":Cast.EGOR, "Мельник":Cast.MILLER,
	"Сторожиха":Cast.POLYA, "Женщина из шалаша":Cast.ANNA,
	"Женщина с рынка":Cast.TEACHER, "Женщина с подводы":Cast.LIZA
}


static func identity(role: String, tag: String) -> int:
	return NAMED.get(tag, NEIGHBOURS.get(role, Cast.NEIGHBOUR))


# Hair growth belongs to the identity, independent of the mesh variant.
# Density of short hair, upper lip, proportion of silver, brow depth.
static func grooming88(face: int) -> Vector4:
	match face:
		Cast.FATHER: return Vector4(.89,.18,.09,.83)
		Cast.NEIGHBOUR: return Vector4(.67,.97,.36,.91)
		Cast.SOLDIER: return Vector4(.41,.03,.0,.76)
		Cast.EGOR: return Vector4(.52,.14,.08,.91)
		Cast.SENTRY: return Vector4(.76,.11,.08,.85)
		Cast.MILLER: return Vector4(.56,.87,.61,.89)
		Cast.ELDER, Cast.POLYA: return Vector4(.0,.0,.62,.48)
		Cast.GIRL, Cast.BOY, Cast.VERA, Cast.MITYA, Cast.SASHKA: return Vector4(.0,.0,.0,.35)
	return Vector4(.0,.0,.08,.64)


static func bind_skin(material: ShaderMaterial, face: int) -> void:
	var row: Array = LANDMARKS[face]
	# Resolve just this identity. ResourceLoader shares the two maps between
	# skinned crowds, cutscenes and reflections while they are resident.
	var path := "res://assets/textures/cast/heads91/" + str(Cast.keys()[face]).to_lower()
	material.set_shader_parameter(&"head_colour91",load(path + "_color.png"))
	material.set_shader_parameter(&"head_surface91",load(path + "_surface.png"))
	material.set_shader_parameter(&"groom88",grooming88(face))
	material.set_shader_parameter(&"iris87",IRIS87[face])
	material.set_shader_parameter(&"complexion87", Vector3(AGE87[face],float(face)+1.,
			.83 if face in [Cast.GIRL,Cast.BOY,Cast.MITYA,Cast.VERA] else .32))
	material.set_shader_parameter(&"cast_atlas", ATLAS if face < 9 else RETURN)
	material.set_shader_parameter(&"cast_eyes", Vector4(row[0], row[1], row[2], row[3]))
	material.set_shader_parameter(&"cast_lips", Vector4(row[4], row[5], row[6], face % 9))


static func make(profile: Array, variant: int, moustache := false) -> ArrayMesh:
	return Carving.new().build(profile, clampi(variant, 0, 4), false, moustache)


class Carving:
	# B labels the wet cornea separately from skin and hair. R/G remain
	# positive and negative relief for the ordinary enemy material.
	const SKIN := 0.25
	const HAIR := 0.5
	# B codes 194..224 index the eleven corneal rings. Keep the coordinate
	# separate from the iris UV, which slides under each lid during a blink.
	const EYE_BASE89 := 194
	const EYE_STEP89 := 3
	# Soldier, gendarme, local policeman, officer, investigator.
	const JAW := [1.01, 1.091, 1.052, 0.984, 1.005]
	const BRIDGE := [0.94, 1.09, 1.025, 0.92, 1.04]
	const FATIGUE := [0.23, 0.48, 0.71, 0.35, 1.0]
	const BEARD := [0.27, 0.59, 0.75, 0.14, 0.43]
	const LID := [1.01, 0.88, 0.92, 1.0, 0.82]
	const BROW := [-0.06, 0.08, 0.025, 0.065, -0.073]
	var _points := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _tones := PackedColorArray()
	var _uv := PackedVector2Array()
	var _closure := PackedVector2Array()
	var _ids := PackedInt32Array()
	var _profile: Array
	var _role: int
	var _jaw: float
	var _bridge: float
	var _tired: float
	var _stubble: float


	func build(profile: Array, role: int, street := false, moustache := false) -> ArrayMesh:
		_role = role
		_profile = _contour(profile)
		_jaw = JAW[role]
		_bridge = BRIDGE[role]
		_tired = FATIGUE[role]
		_stubble = BEARD[role]
		# Street figures share a narrower sampling of the same facial planes.
		_skull(38 if street else (104 if role == 4 else 76))
		for side in [-1, 1]:
			_eye(float(side), 10 if street else (24 if role == 4 else 18))
			_brow(float(side))
			_ear(float(side))
			if not street:
				_filaments88(float(side),true,57)
			if moustache:
				_filaments88(float(side),false,51 if street else 142)
		_lips()
		_arches89(street)
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _points
		data[Mesh.ARRAY_NORMAL] = _normals
		data[Mesh.ARRAY_COLOR] = _tones
		data[Mesh.ARRAY_TEX_UV] = _uv
		data[Mesh.ARRAY_TEX_UV2] = _closure
		data[Mesh.ARRAY_INDEX] = _ids
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		return mesh


	func _point(p: Vector3, value: float, zone: float, uv := Vector2.ZERO,
			travel := Vector2.ZERO) -> void:
		_points.append(p * 0.001)
		_normals.append(Vector3.FORWARD)
		_tones.append(Color(clampf(value, 0.0, 1.0), clampf(-value, 0.0, 1.0), zone))
		_uv.append(uv)
		_closure.append(travel * 0.001)


	# Generate the smooth normals after all the relief has been carved.
	func _grid(first: int, columns: int, rows: int, wrap := false) -> void:
		for j in rows:
			var start := first + j * columns
			for i in columns:
				var at := start + i
				var left := at - 1 if i > 0 else (start + columns - 1 if wrap else at)
				var right := at + 1 if i < columns - 1 else (start if wrap else at)
				var above := at + columns if j < rows - 1 else at
				var below := at - columns if j > 0 else at
				var rise := _points[above] - _points[below]
				var run := _points[right] - _points[left]
				_normals[at] = rise.cross(run).normalized()
				if j + 1 < rows and right != at:
					_ids.append_array(PackedInt32Array([at, right, at + columns,
							right, right + columns, at + columns]))


	func _g(x: float, width: float) -> float:
		var t := x / width
		return exp(-t * t)


	func _width(y: float) -> float:
		return 1.0 + (_jaw - 1.0) * _g(y + 64.0, 31.0)


	# The older coarse profile carved the mouth into an entire ring of
	# vertices. The lip now has its own loops. Fair the cross sections here
	# so that neither cheek carries the crease all the way around to the ear.
	func _contour(profile: Array) -> Array:
		var out := profile.duplicate(true)
		for i in range(1, profile.size() - 1):
			var y := 1000.0 * float(profile[i][0])
			if y < -90.0 or y > 75.0:
				continue
			var before: Array = profile[i - 1]
			var after: Array = profile[i + 1]
			var t := inverse_lerp(float(before[0]), float(after[0]), float(profile[i][0]))
			for j in range(1, 4):
				var blend := lerpf(float(before[j]), float(after[j]), t)
				out[i][j] = lerpf(float(profile[i][j]), blend, 0.53)
		# The old flat crown only had to fit under a helmet. Subdivide
		# above the brow, preserving the original profile in rest space.
		# The identity shader can now round a cut without a sharp ridge.
		if _role < 3:
			for i in range(profile.size()-1, 0, -1):
				if float(profile[i-1][0]) < 0.079:
					break
				for step in range(3, 0, -1):
					var row := []
					for k in 4:
						row.append(lerpf(profile[i-1][k], profile[i][k], step*0.25))
					out.insert(i, row)
		return out


	# A swept temple, short sideburn in front of the ear and close-cut nape.
	func _hairline(y: float, front: float) -> float:
		var temple := 0.412 + 0.29 * smoothstep(13.0, 78.0, y)
		var line := 1.0 - smoothstep(temple - 0.05, temple + 0.053, front)
		var sideburn := _g(front - 0.342, 0.135)
		var base := -32.0 + 51.0 * smoothstep(-0.2, 0.20, front) - 36.0 * sideburn
		return line * smoothstep(base - 5.0, base + 7.0, y)


	# Z displacement and signed relief of the continuous skin. Leave the
	# actual eyeballs behind a rounded supraorbital ridge, above the cheeks.
	func _face(x: float, y: float, front: float) -> Vector2:
		var u := absf(x)
		if front < 0.17 or y < -98.0:
			return Vector2(0, -0.53)
		var f := smoothstep(0.17, 0.63, front)
		var eye := u - 42.0
		var orbit := _g(eye, 23.0) * _g(y - 27.0, 14.0)
		var brow := _g(eye, 26.0) * _g(y - 44.0 + eye * 0.085, 10.0)
		var bag := _g(eye, 24.0) * _g(y - 11.9 - eye * eye * 0.011, 5.8)
		var cheek := _g(u - 51.0, 32.0) * _g(y + 4.0, 27.0)
		var hollow := _g(u - 59.0, 23.0) * _g(y + 34.0, 25.0)
		var jowl := _g(u - 49.0, 21.0) * _g(y + 51.0, 24.0)
		var z := 2.05 * orbit - 4.6 * brow - 8.6 * cheek + 2.1 * _tired * hollow
		z += 1.62 * bag * _tired - 2.9 * _g(u - 39.0, 29.0) * _g(y - 18.0, 8.2)
		z -= 4.2 * jowl
		var shade := -0.175 + 0.093 * cheek - 0.51 * orbit - 0.13 * brow
		shade -= 0.37 * _tired * bag + 0.11 * hollow + 0.077 * jowl
		# Bridge, lobule and both nostril wings are part of the skull surface.
		var bridge := _g(x + 0.72 * _tired, 11.3 * _bridge) * _g(y - 10.0, 33.0)
		var tip := _g(x + 0.92, 12.2 * _bridge) * _g(y + 7.3, 10.0)
		var wing := _g(u - 14.0 * _bridge, 6.4) * _g(y + 11.4, 6.2)
		var nostril := _g(u - 11.1 * _bridge, 4.4) * _g(y + 15.8, 3.4)
		z -= 12.6 * bridge + 10.7 * tip + 10.1 * wing - 2.8 * nostril
		shade += 0.115 * bridge + 0.087 * tip - 0.86 * nostril
		shade -= 0.39 * _g(u, 20.0) * _g(y + 19.0, 4.0)
		# The ridges along the upper lip end on either side of the bow.
		# A soft turn behind each nostril prevents the nose from reading
		# as a bright, isolated triangle in a single overhead light.
		var fold := _g(u - 17.0 * _bridge, 3.5) * _g(y + 14.7, 6.0)
		var ridge := _g(u - 5.1 + .087*(y+27.), 3.3) * _g(y + 30., 9.)
		z += 1.11 * fold - 1.25 * ridge
		shade += .054 * ridge - .19 * fold
		# Nasolabial crease, upper lip, philtrum, and the plane of the chin.
		var furrow := _g(u - 13.0 + y * 0.52, 6.8) * _g(y + 34.0, 22.0)
		var muzzle := _g(u, 36.0) * _g(y + 38.0, 17.0)
		var chin := _g(u, 25.0) * _g(y + 72.0, 10.0)
		var groove := _g(x, 3.8) * _g(y + 29.0, 9.0)
		z += (1.72 + 1.12 * _tired) * furrow + 1.03 * groove - 3.42 * muzzle - 3.9 * chin
		var dimple := _g(u - 31.7, 5.3) * _g(y + 45. + .035*x, 4.7)
		z += 1.15 * dimple
		shade -= .19 * dimple
		shade -= 0.24 * furrow + 0.16 * groove + 0.26 * _g(u, 23.0) * _g(y + 58.0, 6.2)
		var jaw := 1.0 - smoothstep(-60.0, -15.0 - 20.0 * _g(u - 28.0, 18.0), y)
		var whiskers := 0.5 + 0.25 * sin(x * 13.7 + y * 3.21) + 0.25 * cos(x * 8.19 - y * 8.3)
		shade -= jaw * (0.13 + _stubble * (0.19 + 0.26 * whiskers))
		shade -= 0.24 * smoothstep(65.0, 92.0, u)
		return Vector2(z * f, lerpf(-0.49, shade, f))


	func _skull(steps: int) -> void:
		for section in _profile:
			var y := 1000.0 * float(section[0])
			for i in steps:
				var a := TAU * i / steps
				a -= 0.55 * sin(a)
				var x := 1000.0 * float(section[1]) * _width(y) * sin(a)
				var front := cos(a)
				var relief := _face(x, y, front)
				var z := 1000.0 * (float(section[3]) - front * float(section[2]))
				z = maxf(z + relief.x, -128.7)
				# The centre row follows the closed lip line. Keep the two
				# neighbouring rings intact under the outer labial rolls.
				var lip_y := y
				if front>.69 and absf(y+42.)<.01:
					var cavity := 1.-smoothstep(12.,24.,absf(x))
					lip_y = lerpf(y,_line89(x),cavity)
					z += 17.4*cavity
				var hair := _hairline(y, front)
				var comb := sin(47.0 * a + y * 0.164 + 0.6 * sin(y * 0.21))
				var length_mm := (3.3 + 0.62 * comb) * hair
				x += sin(a) * length_mm
				z -= front * length_mm
				var tone := lerpf(relief.y, -0.945 + 0.041 * comb, hair)
				_point(Vector3(x, lip_y, z), tone, lerpf(SKIN, HAIR, hair))
		_grid(0, steps, _profile.size(), true)
		for end in [0, _profile.size() - 1]:
			var first := _points.size()
			for i in steps:
				var src := int(end) * steps + i
				_points.append(_points[src])
				_tones.append(_tones[src])
				_uv.append(Vector2.ZERO)
				_closure.append(Vector2.ZERO)
				_normals.append(Vector3.DOWN if end == 0 else Vector3.UP)
			for i in range(1, steps - 1):
				if end == 0:
					_ids.append_array(PackedInt32Array([first, first + i + 1, first + i]))
				else:
					_ids.append_array(PackedInt32Array([first, first + i, first + i + 1]))


	func _depth(x: float, y: float) -> float:
		# Fit the borders of the eyelids, eyebrows and lips to the same section
		# interpolation as the cheek. No floating spheres or separate materials.
		for i in range(1, _profile.size()):
			var hi: Array = _profile[i]
			if y > 1000.0 * float(hi[0]):
				continue
			var lo: Array = _profile[i - 1]
			var t := inverse_lerp(float(lo[0]), float(hi[0]), 0.001 * y)
			var r := 1000.0 * lerpf(float(lo[1]), float(hi[1]), t) * _width(y)
			var front := sqrt(maxf(0.0, 1.0 - (x * x) / (r * r)))
			var z := lerpf(float(lo[3]), float(hi[3]), t) - front * lerpf(float(lo[2]), float(hi[2]), t)
			return 1000.0 * z + _face(x, y, front).x
		return 0.0


	# Upper and lower lid loops surround a shallow, curved almond. The eyelid
	# margins and exposed cornea share points, keeping the opening watertight.
	func _eye(side: float, steps: int) -> void:
		var first := _points.size()
		var lid := float(LID[_role]) * (1.0 - 0.045 * side * _tired)
		var gaze := Vector2(40.65 * side, 26.57 - _tired * 0.55)
		var iris_shade := 0.53 + 0.047 * _role
		var seam := PackedVector2Array()
		# Separate the two UV charts at each rim. Duplicate positions and
		# blink travel exactly. Never interpolate a skin coordinate over the iris.
		for ring in 25:
			var row := ring if ring<7 else ring-1 if ring<18 else ring-2
			for i in steps + 1:
				var u := 2.0 * i / steps - 1.0
				var arch := maxf(0.048, 1.0 - u * u)
				# A narrower nasal corner, fuller outer lid and visible tear duct.
				var x := 42.0 * side + 16.3 * u
				arch *= 1.0 + .095*u*side
				var axis := 26.71 - 0.31 * _tired + (0.6 - _tired * 1.21) * u * side
				# The upper lid cuts across the iris rather than tracing its rim.
				var bottom := axis - 3.64 * arch * lid
				var top := axis + (3.99 - 0.62 * _tired) * arch * lid * (1.0 - 0.148 * side * u)
				var y := lerpf(bottom, top, clampf((row - 6.0) / 10.0, 0.0, 1.0))
				var skin := _depth(x, y)
				var z := -99.69 + 5.1 * u * side + 5.18 * u * u + 0.023 * (y - axis) * (y - axis)
				z = lerpf(skin + 0.63, minf(z, skin - 1.28), smoothstep(0.032, 0.43, arch))
				# A single YZ destination per meridian. The upper lid sweeps
				# about three quarters of the opening. The iris stays round.
				if row == 0:
					seam.append(Vector2(lerpf(bottom, top, 0.24), z - 0.14 * arch))
				var dome := _g(x-gaze.x,6.85) * _g(y-axis,7.36)
				z -= .76*dome*arch
				# Measure the meniscus from the local chord. Near the nose,
				# the socket can be more concave than the whole tear film.
				if row==8:
					var at := _points.size()-(steps+1)
					var crest := .5*(_points[at-steps-1].z+z*.001)-.000071*arch
					_points[at].z = crest
					_closure[at].y = seam[i].y*.001-crest
				if row==0:
					seam[i].y = z-.23*arch
				var travel := seam[i] - Vector2(y, z)
				if ring==6 or ring==18:
					_point(Vector3(x,y,z),-.84 if ring==18 else -.37,.367,Vector2.ZERO,travel)
				elif row >= 6 and row <= 16:
					var v := Vector2(x, y) - gaze
					var r := v.length()
					var shade := 0.17 - 0.29 * u * u - 0.37 * smoothstep(11.0, 16.0, row)
					if r < 6.8:
						shade = -iris_shade - 0.23 * smoothstep(4.5, 6.7, r)
						shade = lerpf(-0.997, shade, smoothstep(2.9, 3.65, r))
					var ring_code := EYE_BASE89+EYE_STEP89*(row-6)
					_point(Vector3(x, y, z), shade, ring_code/255., v * 0.001, travel)
				else:
					var upper := row > 16
					var step_i := row - 17 if upper else 5 - row
					var offset := float([1.13, 3.07, 4.92, 6.67, 8.82, 12.62][step_i])
					x += u * float([0.45, 1.27, 2.44, 3.55, 4.88, 6.07][step_i])
					y += offset * (0.44 + 0.56 * arch) * (1.0 if upper else -0.83)
					var socket := _depth(x, y)
					var key := float([0.0, 0.25, 0.55, 0.78, 0.92, 1.0][step_i])
					var ridge := float([-0.38, -1.19, -1.14, -0.62, -0.32, 1.22][step_i])
					var tone := float([-0.71, -0.33, -0.25, -0.48, -0.62, -0.46][step_i])
					if upper:
						# Narrow folded edge below the brow casts a second dark arc.
						ridge = float([-0.99, -1.97, -1.03, -0.16, -1.17, 1.49][step_i])
						tone = float([-0.989, -0.39, -0.56, -0.88, -0.36, -0.26][step_i])
					z = lerpf(z, socket, key) + ridge * (0.43 + 0.57 * arch)
					z = lerpf(socket + 1.54, z, smoothstep(0.039, 0.26, arch))
					var falloff := float([1.0, 0.84, 0.54, 0.25, 0.08, 0.0][step_i])
					var edge_uv := (Vector2(x, y) - gaze) * 0.001 if step_i == 0 else Vector2.ZERO
					_point(Vector3(x, y, z), tone, SKIN, edge_uv, travel * falloff)
		var width := steps+1
		_grid(first,width,7)
		_grid(first+7*width,width,11)
		_grid(first+18*width,width,7)
		for j in 6:
			for i in steps + 1:
				var edge := 1.0 - smoothstep(0.0, 3.2, mini(i, steps-i))
				var amount := maxf(edge, 1.0 - smoothstep(0.4, 3.2, j))
				_blend(first + (steps + 1)*j + i, amount)
				_blend(first + (steps + 1)*(24-j) + i, amount)

		if steps>=18:
			_lashes87(first+18*width,side,steps)


	# The lash roots duplicate the upper rim travel, including its depth.
	# Short tapered ribbons turn up at the tip and fan out at the temple.
	func _lashes87(top: int, side: float, steps: int) -> void:
		for j in 35:
			var u := (float(j)+.43+.22*sin(14.69*j+side))/35.
			var along := lerpf(.089,.958,u) if side>0. else lerpf(.042,.911,u)
			var coord := along*steps
			var a := top+floori(coord)
			var w := fposmod(coord,1.)
			var root := _points[a].lerp(_points[a+1],w)*1000.
			var follow := _closure[a].lerp(_closure[a+1],w)*1000.
			var outer := u if side>.0 else 1.-u
			var size := (.58+.18*sin(12.53*j+side)+.25*outer)*sin(PI*u)
			var bend := (outer-.35)*side*1.94+.41*cos(5.23*j)
			var tip := Vector3(bend,.39+1.18*outer+.38*sin(13.71*j),-3.98)*size
			var begin := _points.size()
			for k in 3:
				var t := float(k)*.5
				var p := root+Vector3(0.,.04,-.06)+tip*t
				p.y -= sin(t*PI)*.78*size
				var width := lerpf(.159,.019,t)*(.49+.51*size)
				for s: float in [-1.,1.]:
					_point(p+Vector3(s*width,0.,0.),-.94,.589,Vector2.ZERO,follow)
			_grid(begin,2,3)


	# At the perimeter, fade each insert into the skin tone and tangent
	# of the underlying socket. Leave the wet cornea completely separate.
	func _blend(at: int, amount: float) -> void:
		if amount <= 0.0:
			return
		var p := _points[at] * 1000.0
		var skull := _face(p.x, p.y, 0.86)
		var c := _tones[at]
		var tint := lerpf(c.r - c.g, skull.y, amount)
		_tones[at] = Color(maxf(0, tint), maxf(0, -tint), c.b)
		var normal := Vector3(_depth(p.x+1.0, p.y) - _depth(p.x-1.0, p.y),
				_depth(p.x, p.y+1.0) - _depth(p.x, p.y-1.0), -2.0)
		_normals[at] = _normals[at].lerp(normal.normalized(), amount).normalized()


	func _brow(side: float) -> void:
		var first := _points.size()
		for j in 5:
			for i in 17:
				var t := float(i if side > 0 else 16 - i) / 16.0
				var x := side * (17.0 + 51.0 * t)
				var arch := 1.0 - 3.83 * (t - 0.45) * (t - 0.45)
				var h := 40.3 + 5.73 * arch + float(BROW[_role]) * (t - 0.45) * 51.0
				h += _tired * 1.08 * side + 0.33 * cos(i * 3.62 + side)
				var y := h + (j - 2) * (0.6 + 1.87 * (1.0 - t) + 0.64 * arch)
				var taper := smoothstep(0.0, 0.093, t) * (1.0 - smoothstep(0.83, 1.0, t))
				var z := _depth(x, y) + absf(j - 2) * .48 + .69 - .93 * taper
				var tone := -0.96 + 0.26 * (j - 2) * (j - 2) * 0.51 + 0.07 * sin(i * 3.77)
				_point(Vector3(x, y, z), tone, HAIR)
		_grid(first, 17, 5)
		for j in 5:
			for i in 17:
				var ends := 1.0 - smoothstep(0.0, 2.45, mini(i, 16-i))
				_blend(first + 17*j + i, maxf(ends, 0.89 if j == 0 or j == 4 else 0.0))


	# Narrow tapered locks share the skin's vertex function, so there is no
	# second rigid transform to detach under speech, frowns or a smile.
	func _filaments88(side: float, brow: bool, number: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 8121+_role*123+int(side)*17+int(brow)*51
		for i in number:
			var u := (float(i)+rng.randf())/number
			var offset := rng.randf_range(-1.,1.)
			var x := 1.1+30.3*u
			var y := -23.3-2.7*u-6.3*u*u+offset*3.37
			var run := lerpf(2.,6.1,u)+rng.randf_range(-2.21,2.1)
			var fall := -9.82-3.1*u*u+.48*offset+rng.randf_range(-2.2,2.2)
			var half_width := rng.randf_range(.13,.239) if number>60 else .35
			if brow:
				x = 17.+45.*u
				y = 40.3+5.73*(1.-3.83*(u-.45)*(u-.45))+float(BROW[_role])*(u-.45)*51.
				y += offset*(3.25-1.6*u)+1.08*side*_tired
				run = 2.+4.4*u+rng.randf_range(-1.,1.)
				fall = 3.8-6.75*u+1.51*offset
				half_width = rng.randf_range(.081,.171)
			var start := _points.size()
			var normal := Vector3(fall,-run*side,0.).normalized()
			var root := Vector2(side*x,y)
			var end := root+Vector2(side*run,fall)
			var base := _depth(root.x,root.y)-.16
			var tip := _depth(end.x,end.y)-(1.01 if brow else 2.67)
			var bend := rng.randf_range(.63,1.28) if brow else rng.randf_range(1.67,3.54)
			var tone := rng.randf()
			# B codes are separated from the scalp, lashes and cornea.
			var region := (.510 if brow else .534)+.018*tone
			for j in 4:
				var t := j/3.
				var along := root.lerp(end,t)+Vector2(side*(.91+.43*offset),.27+.54*offset)*sin(t*PI)
				var center := Vector3(along.x,along.y,lerpf(base,tip,t)-bend*sin(t*PI))
				var r := half_width*lerpf(1.,.092,t*t)
				_point(center-r*normal,-.85,region)
				_point(center+r*normal,-.85,region)
			_grid(start,2,4)


	# Recess the continuous skin locally. The lip rolls form the walls of
	# the opening. The hard surfaces in the pocket use a separate pose.
	func _line89(x: float) -> float:
		var t := x/(30.4+_jaw*2.3)
		return -42.-1.1*t-(1.42+3.64*_tired)*t*t


	# Both dental arches, gum scallops and a curved tongue remain on the
	# same head surface. Zone is constant per patch; no extra draw calls.
	const TONGUE89 := .039
	const GUM_LO89 := .065
	const GUM_HI89 := .092
	const CROWN_LO89 := .119
	const CROWN_HI89 := .144
	const LINING89 := .176


	func _arches89(street: bool) -> void:
		var z0 := _depth(.0,-42.)
		var columns := 5 if street else 9
		var rings := 4 if street else 6
		for upper in [true,false]:
			var sign_y := 1. if upper else -1.
			var widths := [8.44,6.65,7.23,6.45] if upper else [5.46,6.13,6.58,6.14]
			var edge := .06
			var stations := 3 if street else 4
			for i in stations:
				var pitch := float(widths[i])*(.94+.06*_jaw)
				var middle := edge+pitch*.5
				edge += pitch
				for sign_x: float in [-1.,1.]:
					var enamel := _points.size()
					var offset := .106*sin(4.32*i+sign_x*1.72+_role*1.38)
					var incisor := i<2
					var bottom := (-2.47 if upper else -3.09)+offset
					var height := (6.34 if upper else 5.84)-.39*i
					for j in rings:
						var v := float(j)/(rings-1)
						var h := v if upper else 1.-v
						var breadth := .992-.111*smoothstep(.5,1.,h)-.055*(1.-smoothstep(.0,.24,h))
						for k in columns:
							var u := 2.*k/(columns-1)-1.
							var x := middle*sign_x+pitch*.5*u*breadth+.13*(h-.5)*sign_x
							var tip := (.53*u*u if incisor else 1.25*absf(u))*(1.-h)
							var y := bottom+sign_y*(h*height+tip)+.0023*x*x
							var z := z0+4.32+.0145*x*x+1.06*u*u+.89*pow(2.*h-1.,2.)
							z += (.0 if upper else 2.32+2.56*h*h)+.18*sign_x*u+.08*i
							_point(Vector3(x,-42.+y,z),.14,CROWN_HI89 if upper else CROWN_LO89)
					_grid(enamel,columns,rings)
					# Gums come slightly forward at the neck of each tooth,
					# with a small papilla in the interdental space.
					var gingiva := _points.size()
					for j in 3:
						var h := .5*j if upper else 1.-.5*j
						for k in columns:
							var u := 2.*k/(columns-1)-1.
							var x := middle*sign_x+pitch*.508*u
							var scallop := height-.93-1.48*pow(absf(u),2.6)
							var y := bottom+sign_y*lerpf(scallop,10.6,h)+.0023*x*x
							var z := z0+4.57+.0145*x*x+.72*u*u+2.1*h*h
							z += .0 if upper else 3.86+3.62*h
							_point(Vector3(x,-42.+y,z),-.16,GUM_HI89 if upper else GUM_LO89)
					_grid(gingiva,columns,3)
		var tongue := _points.size()
		var n := 13 if street else 25
		for j in 8:
			var v := j/7.
			for i in n:
				var u := 2.*i/(n-1)-1.
				var x := 17.8*u*(1.-.39*pow(v,4.))
				# Curve in physical space so the narrowing tip cannot fold
				# the outermost columns back on themselves.
				var y := -53.+9.56*v-.00716*x*x
				var z := z0+9.84+3.1*u*u+1.17*pow(v*2.-1.,2.)+.54*_g(x,1.56)
				_point(Vector3(x,y,z),-.38,TONGUE89)
		_grid(tongue,n,8)


	func _lips() -> void:
		var first := _points.size()
		var rows := [-12.,-8.,-5.,-2.85,-1.61,-1.25,-1.,-.78,.0,.62,.87,1.12,1.48,2.4,4.25,6.,8.35,11.]
		var profile_z := [-1.4,1.43,2.79,3.21,2.81,2.3,1.37,-9.,-17.,-10.6,1.33,2.32,2.65,2.84,2.55,1.61,.71,-1.21]
		var shades := [-.4,-.26,.06,.052,-.36,-.62,-.89,-.97,-.99,-.92,-.81,-.77,-.66,-.37,-.32,-.27,-.23,-.21]
		for row in rows.size():
			for i in 31:
				var t := i / 15.0 - 1.0
				var x := (30.4 + _jaw * 2.3) * t
				var edge := 1.0 - t * t
				var y := _line89(x)
				var bow := 1.0 - 0.27 * _g(x, 4.3) + 0.17 * _g(absf(x) - 7.0, 3.8)
				var offset := float(rows[row])
				y += offset * (.23 + .77 * edge) * (bow if row > 11 else 1.0)
				var projection := float(profile_z[row])
				# At the commissures the two wet surfaces turn into one
				# another in front of the cheek, not through the cheek.
				var corner := smoothstep(10.,21.,absf(x))
				projection = maxf(projection,lerpf(-17.,.84,corner))
				var labial := (1. + .16 * _g(absf(x)-8.,6.) - .08 * _g(x,4.)) if row > 11 else 1.
				var z := _depth(x,y)-projection*edge*labial-.49
				var zone := lerpf(LINING89,SKIN,smoothstep(.79,1.5,absf(offset)))
				zone = lerpf(zone,SKIN,smoothstep(.63,1.,absf(t)))
				_point(Vector3(x,y,z),float(shades[row])-absf(t)*.143,zone)
		_grid(first,31,rows.size())
		for j in rows.size():
			for i in 31:
				var edge := 1.0 - smoothstep(0.0, 3.0, mini(i, 30-i))
				var rim := 1.0 - smoothstep(0.0, 1.85, mini(j, rows.size()-1-j))
				_blend(first + j*31 + i, maxf(edge, rim) * 0.85)


	func _ear(side: float) -> void:
		# Folded outer helix, antihelix, recessed concha and a turned lobule.
		# The back loops curl into the head under the helmet skirt.
		var first := _points.size()
		var across := Vector3(0.56, 0, 0.8285 * side)
		var normal := Vector3.UP.cross(across)
		var origin := Vector3(94.2 * side, 3.3, -4.0)
		var loops := [[0.08, 3.9, -0.77], [0.29, 4.7, -0.79], [0.46, 9.0, -0.29],
				[0.66, 6.9, -0.61], [0.77, 9.8, -0.23], [0.91, 10.6, -0.1],
				[1.0, 7.1, -0.33], [0.94, 1.8, -0.42], [0.59, -9.0, -0.61]]
		for section in loops:
			for i in 20:
				var a := -side * TAU * i / 20
				var h := sin(a) * float(section[0])
				var w := cos(a) * float(section[0]) * (15.8 + 3.5 * h)
				var p := origin + across * (side * (w + 5.7 * h)) + Vector3.UP * h * (32.0 + _tired)
				p += normal * (float(section[1]) + 3.3 * _g(h + 0.72, 0.19))
				# This UV channel otherwise holds eye offsets (<.03 metres).
				# Keep both folds of each detached pinna on its own chart.
				_point(p, float(section[2]), SKIN, Vector2(.5,0.))
		_grid(first, 20, loops.size(), true)
		# The axis sign cancels the mirroring in the ring traversal.
		for i in range(1, 19):
			_ids.append_array(PackedInt32Array([first, first + i + 1, first + i]))
