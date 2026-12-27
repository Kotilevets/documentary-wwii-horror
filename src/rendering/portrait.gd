extends RefCounted
## One indexed surface, including lids, irises, closed lips and pinnae.
## Local measurements in millimetres. Forward is -Z. The caller retains
## the original Head transform, material, animation, and per-role cache.

const ATLAS := preload("res://assets/textures/cast/portraits83.png")
const Cornea := preload("res://src/rendering/cornea90.gd")
const Acting := preload("res://src/rendering/performance84.gd")
const Chart95 := preload("res://src/rendering/face_chart95.gd")
const Likeness := preload("res://src/rendering/likeness94.gd")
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
# Independent of the five topology variants used for costumes. Values
# are in millimetres, in Cast order. They are artistic character choices.
const SCULPT92 := [
	Vector4(-2.2,.35,1.3,1.7), Vector4(-3.1,1.9,-.35,2.4), Vector4(-1.6,1.4,-1.7,-.3),
	Vector4(-3.5,-2.1,2.8,-3.2), Vector4(-1.8,-1.9,2.15,-3.), Vector4(-1.55,.55,.3,1.15),
	Vector4(2.35,1.8,-.4,1.9), Vector4(3.35,2.25,-1.2,.7), Vector4(1.7,1.1,-.85,1.5),
	Vector4(-2.65,-.55,1.65,-.9), Vector4(-.75,1.03,1.34,.9), Vector4(-1.2,2.36,-1.,-.66),
	Vector4(-2.55,-1.2,2.53,-2.56), Vector4(-.94,-1.53,1.8,-2.4), Vector4(-2.13,-2.4,2.9,-3.66),
	Vector4(1.43,2.45,-1.72,1.8), Vector4(.4,1.52,-.96,2.67), Vector4(3.05,1.6,-.6,.64)
]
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


static func individualise94(material: ShaderMaterial, key: String, age := -1.) -> void:
	var tone: Vector3 = material.get_shader_parameter(&"complexion87")
	var face := clampi(roundi(tone.y)-1,0,AGE87.size()-1)
	Likeness.apply(material,face,key,AGE87[face] if age<0. else age)
	Chart95.bind(material,str(Cast.keys()[face]).to_lower(),key)


static func bind_skin(material: ShaderMaterial, face: int, role94 := "") -> void:
	var row: Array = LANDMARKS[face]
	# Resolve just this identity. ResourceLoader shares the two maps between
	# skinned crowds, cutscenes and reflections while they are resident.
	var path := "res://assets/textures/cast/heads91/" + str(Cast.keys()[face]).to_lower()
	material.set_shader_parameter(&"head_colour91",load(path + "_color.png"))
	material.set_shader_parameter(&"head_surface91",load(path + "_surface.png"))
	material.set_shader_parameter(&"sculpt92",SCULPT92[face])
	material.set_shader_parameter(&"groom88",grooming88(face))
	material.set_shader_parameter(&"iris87",IRIS87[face])
	material.set_shader_parameter(&"complexion87", Vector3(AGE87[face],float(face)+1.,
			.83 if face in [Cast.GIRL,Cast.BOY,Cast.MITYA,Cast.VERA] else .32))
	material.set_shader_parameter(&"cast_atlas", ATLAS if face < 9 else RETURN)
	material.set_shader_parameter(&"cast_eyes", Vector4(row[0], row[1], row[2], row[3]))
	material.set_shader_parameter(&"cast_lips", Vector4(row[4], row[5], row[6], face % 9))
	Likeness.apply(material,face,role94,AGE87[face])
	Chart95.bind(material,str(Cast.keys()[face]).to_lower(),role94)


# Geometry is read-only. Scene-local expression, complexion and outline
# belong to ShaderMaterial instances. Keep collar profiles separate.
static var _sculpts92 := {}


static func make(profile: Array, variant: int, moustache := false) -> ArrayMesh:
	var role := clampi(variant,0,4)
	var key := [profile,role,moustache]
	if not _sculpts92.has(key):
		_sculpts92[key.duplicate(true)] = Carving.new().build(profile,role,false,moustache)
	return _sculpts92[key]


class Carving:
	const Cranial := preload("res://src/rendering/cranial92.gd")
	const Cilia := preload("res://src/rendering/cilia96.gd")
	const Pinna := preload("res://src/rendering/pinna92.gd")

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
		_profile = Cranial.loft(profile,street)
		_jaw = JAW[role]
		_bridge = BRIDGE[role]
		_tired = FATIGUE[role]
		_stubble = BEARD[role]
		# Street figures share a narrower sampling of the same facial planes.
		_skull(56 if street else 128)
		for side in [-1, 1]:
			_eye(float(side), eye_steps96(role,street))
			Cilia.brows(self,float(side),street)
			Pinna.build(self,float(side),street)
			if moustache:
				_moustache96(float(side),51 if street else 142)
		_lips(street)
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
				if first==0 and j>0 and j+1<rows:
					# Bisect unit tangents, not a chord biased to the longer
					# interval. Critical along the jaw and near the tip.
					rise = (_points[above]-_points[at]).normalized()+(_points[at]-_points[below]).normalized()
				var run := _points[right] - _points[left]
				if first==0:
					# Angular steps widen towards the nape. An ordinary
					# chord biases the light towards the longer facet.
					run = (_points[right]-_points[at]).normalized()+(_points[at]-_points[left]).normalized()
				_normals[at] = rise.cross(run).normalized()
				if j + 1 < rows and right != at:
					_ids.append_array(PackedInt32Array([at, right, at + columns,
							right, right + columns, at + columns]))


	func _g(x: float, width: float) -> float:
		var t := x / width
		return exp(-t * t)


	func _width(y: float) -> float:
		# Ease a wide mandibular angle into the masseter without adding
		# a sharp point on the sparse cheek rings of the distant mesh.
		var spread := 31.+5.6*smoothstep(.04,.09,_jaw-1.)
		return 1.0 + (_jaw - 1.0) * _g(y + 64.0, spread)


	# A swept temple, short sideburn in front of the ear and close-cut nape.
	func _hairline(y: float, front: float) -> float:
		var temple := 0.412 + 0.29 * smoothstep(13.0, 78.0, y)
		var line := 1.0 - smoothstep(temple - 0.05, temple + 0.053, front)
		var sideburn := _g(front - 0.342, 0.135)
		var base := -32.0 + 51.0 * smoothstep(-0.2, 0.20, front) - 36.0 * sideburn
		var cap := smoothstep(77.,101.,y)
		return lerpf(line*smoothstep(base-10.,base+12.,y),1.,cap)


	# All dimensions in the head's bind space. Return forward projection
	# and signed cavity tint, shared with the eye and lip attachment query.
	func _nose98(x: float, y: float) -> Vector2:
		if absf(x)>43. or y< -31. or y>64.:
			return Vector2.ZERO
		var side := signf(x)
		var axis := x+.82*_tired+.36*_g(y+7.,10.)
		var across := absf(axis)
		var tip_y := y+7.8+.51*(_tired-.5)
		# Bone above a slightly concave radix, lower cartilage planes,
		# then a small break immediately before the paired tip domes.
		var root := _g(axis,13.6*_bridge)*_g(y-32.,12.)
		var radix := _g(axis,9.8)*_g(y-28.,8.3)
		var bridge := _g(axis,(10.35+.057*maxf(0.,y))*_bridge)*_g(y-10.,30.)
		var wall := _g(across-8.6*_bridge,5.6)*_g(y-7.,14.1)
		var joint := _g(axis,7.3)*_g(y-1.6,4.76)
		var shape := 11.84*bridge+2.55*root-3.04*radix+1.29*wall-.79*joint
		var dome := _g(axis-4.1*_bridge,5.27)*_g(tip_y+.22,6.43)
		dome += _g(axis+4.1*_bridge,5.49)*_g(tip_y-.22,6.57)
		var tip := _g(axis,12.77*_bridge)*_g(tip_y,8.35)
		var column := _g(axis,4.19)*_g(y+16.,5.55)
		shape += 9.94*tip+2.31*dome+7.49*column
		# The wing folds back along a curved alar groove. The medial end
		# of the opening is narrower and higher than its outer end.
		var wing_x := absf(x)-14.59*_bridge-.146*(y+12.)
		var wing := _g(wing_x,5.88)*_g(y+11.79+.29*side,6.52)
		var turn := _g(wing_x-5.22+.062*(y+12.)*(y+12.),2.77)*_g(y+12.5,6.45)
		var a := (absf(x)-10.49*_bridge)/4.3
		var h := 2.27+.38*tanh(1.84*a)
		var b := (y+15.93+1.03*a+.24*side-.29*a*a)/h
		var oval := sqrt(a*a+b*b)
		var opening := 1.-smoothstep(.15,1.21,oval)
		var rim := _g(oval-1.24,.39)
		shape += 10.77*wing-1.38*turn-6.46*opening+1.08*rim
		var tone := .118*bridge+.072*tip-.92*opening+.055*rim-.16*turn
		tone -= .35*_g(x,20.)*_g(y+19.,4.)
		var bound := (1.-smoothstep(33.,43.,absf(x)))*smoothstep(-31.,-23.,y)
		return Vector2(shape,tone)*bound*(1.-smoothstep(51.,64.,y))


	# Frontal depth, counter-rotation and lateral projection in mm. The
	# head loft is elliptical. Without this correction the sclera inherits
	# the steep slope of the temple and points away from the gaze target.
	const SOCKET100 := [
		Vector3(.83,4.51,1.22), Vector3(1.43,4.81,1.45),
		Vector3(1.15,4.68,1.33), Vector3(.69,4.62,1.17),
		Vector3(1.59,4.84,1.39)
	]


	func _bowl100(u: float, y: float) -> float:
		if u<=9. or u>=82. or y<=1. or y>=58.:
			return 0.
		var shape: Vector3 = SOCKET100[_role]
		var d := u-42.
		var turn := d/sqrt(d*d+113.)
		# The medial wall retreats beside the nasal bridge. The lateral
		# wall turns forward into the zygoma, sweeping above the temple.
		# Keep the entire wet margin inside the constant vertical band.
		var wall := smoothstep(9.,27.,u)*(1.-smoothstep(57.,82.,u))
		var bowl := smoothstep(1.,21.,y)*(1.-smoothstep(31.,52.,y))
		var depth := (shape.x-shape.y*turn)*wall*bowl
		var rim := _g(d-14.,14.6)*_g(y-20.+.27*d,12.7)
		var arch := 45.4-.013*d*d-.061*d
		var shelf := _g(d-8.,16.8)*_g(y-arch,8.5)
		# Carry the rim onto the upper cheek, but soften the brow at
		# the glabella to avoid a straight ledge over both eyes.
		var bridge := _g(d+13.5,12.)*_g(y-43.,9.)
		var blend := smoothstep(1.,9.,y)*(1.-smoothstep(50.,58.,y))
		return depth+wall*blend*(.94*bridge-shape.z*rim-.72*shelf)


	# The moving lids and corneal meridians share this depth with the brows.
	func _face(x: float, y: float, front: float) -> Vector2:
		var u := absf(x)
		if front < 0.17 or y < -98.0:
			return Vector2(0, -0.53)
		var f := smoothstep(0.17, 0.63, front)
		var eye := u - 42.0
		var orbit := _g(eye, 23.0) * _g(y - 27.0, 14.0)
		var brow := _g(eye, 26.0) * _g(y - 44.0 + eye * 0.085, 10.0)
		var bag := _g(eye, 24.0) * _g(y - 11.9 - eye * eye * 0.011, 5.8)
		var cheek := _g(u - 49.0, 35.0) * _g(y + 4.0, 31.0)
		var hollow := _g(u - 59.0, 23.0) * _g(y + 34.0, 25.0)
		var jowl := _g(u - 49.0, 21.0) * _g(y + 51.0, 24.0)
		var z := 2.05 * orbit - 4.6 * brow - 5.2 * cheek + 1.52 * _tired * hollow
		z += _bowl100(u,y)
		z += 1.62 * bag * _tired - 2.9 * _g(u - 39.0, 29.0) * _g(y - 18.0, 8.2)
		# The frontal rim turns around the temple, then joins the malar
		# eminence. The shallow oblique tear trough starts beside the nose.
		# Use the same bed for the skin, the moving folds and the brow roots.
		if y>3. and y<61. and u<84.:
			var arc := 43.1-.0117*eye*eye-.082*eye
			var outer := _g(eye-18.1,8.6)*_g(y-26.1,12.4)
			var ledge := _g(eye+4.3,20.7)*_g(y-arc,5.9)
			var groove96 := _g(eye+9.3,10.8)*_g(y-13.7+.34*(eye+9.),3.8)
			var recess := _g(eye+1.,17.2)*_g(y-30.5,9.7)
			var taper := smoothstep(3.,10.,y)*(1.-smoothstep(51.,61.,y))
			var relief := (1.24+.32*_tired)*recess-1.42*outer-.91*ledge
			relief += (.38+.77*_tired)*groove96
			z += relief*taper*(1.-smoothstep(72.,84.,u))
		z -= (2.1+.92*_tired) * jowl
		var shade := -0.175 + 0.093 * cheek - 0.51 * orbit - 0.13 * brow
		shade -= 0.37 * _tired * bag + 0.11 * hollow + 0.077 * jowl
		var nasal := _nose98(x,y)
		z -= nasal.x
		shade += nasal.y
		# The ridges along the upper lip end on either side of the bow.
		# A soft turn behind each nostril prevents the nose from reading
		# as a bright, isolated triangle in a single overhead light.
		var fold := _g(u-17.8*_bridge,3.8)*_g(y+16.9,4.58)
		var ridge := _g(u - 5.1 + .087*(y+27.), 3.3) * _g(y + 30., 9.)
		z += .69*fold - 1.25*ridge
		shade += .054*ridge - .11*fold
		# Broad bed of the nasolabial fold. The narrower, moving lip of
		# the fold is evaluated on the same curve in sulcus99.
		var t99 := (-y-14.)*.025
		var course99 := 18.75+t99*(28.-11.35*t99)
		var furrow := _g(u-course99,7.65)*_g(y+33.,18.7)*smoothstep(-60.,-48.,y)
		var muzzle := _g(u, 36.0) * _g(y + 38.0, 17.0)
		var chin := _g(u, 25.0) * _g(y + 72.0, 10.0)
		var groove := _g(x, 3.8) * _g(y + 29.0, 9.0)
		z += (.78 + .63 * _tired) * furrow + 1.03 * groove - 3.42 * muzzle - 3.9 * chin
		var dimple := _g(u - 31.7, 5.3) * _g(y + 45. + .035*x, 4.7)
		# A sublabial sulcus separates the vermilion roll from the paired
		# mental pads. Retain the dental/inner lip clearance above it.
		var sulcus := _g(u,24.)*_g(y+57.,4.7)
		var mental := _g(u-9.2,17.)*_g(y+76.8,12.)
		var cleft := _g(x-.34,4.4)*_g(y+73.,7.)
		z += 1.32*sulcus-1.54*mental+.72*cleft+1.15*dimple
		z -= 1.16*_g(u-53.,22.)*_g(y-5.,17.)
		z += .94*_g(u-65.,19.)*_g(y+25.,18.)
		shade -= .19 * dimple
		shade -= 0.061 * furrow + 0.16 * groove + 0.26 * _g(u, 23.0) * _g(y + 58.0, 6.2)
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
				# Spend the smallest angular steps on the septum and alae.
				a -= .53*sin(a)+.11*sin(2.*a)
				var x := 1000.0 * float(section[1]) * _width(y) * sin(a)
				var front := cos(a)
				var relief := _face(x, y, front)
				var z := 1000.0 * (float(section[3]) - front * float(section[2]))
				z += relief.x
				# Ease into the clearance under the officer's mask. A hard
				# clamp flattens adjacent samples on the nasal tip.
				if z< -126.25:
					z = -126.25-2.45*(1.-exp((z+126.25)/2.45))
				# The centre row follows the closed lip line. Keep the two
				# neighbouring rings intact under the outer labial rolls.
				var lip_y := y
				var lining94 := .0
				if front>.69 and absf(y+42.)<.01:
					var cavity := 1.-smoothstep(12.,24.,absf(x))
					lip_y = lerpf(y,_line89(x),cavity)
					z += 17.4*cavity
					# The skull folds behind the lower lip in open vowels.
					# The lining behind the lip pocket has its own code
					# above the rigid-tooth range of the motion mask.
					lining94 = smoothstep(.08,.81,cavity)
				elif front>.69 and absf(y+46.)<.01:
					# Hidden support under the lower roll. Feather back
					# into skin before the lateral edge can be exposed.
					lining94 = .91*(1.-smoothstep(11.,20.,absf(x)))
				var hair := _hairline(y, front)
				var comb := sin(23.0 * a + y * 0.164 + 0.6 * sin(y * 0.21))
				var length_mm := (2.12+.32*comb)*hair*(1.-smoothstep(80.,121.,y))
				x += sin(a) * length_mm
				z -= front * length_mm
				var tone := lerpf(relief.y, -0.945 + 0.041 * comb, hair)
				var p := Cranial.side_planes(x,lip_y,z,front,_tired)
				_point(p,tone,lerpf(lerpf(SKIN,HAIR,hair),POCKET94,lining94))
		_grid(0, steps, _profile.size(), true)
		# A round crown needs no flat duplicate disc. Continue the loft
		# through its last row and share one pole and its normal.
		var top := (_profile.size()-1)*steps
		var pole := _points.size()
		_point(Vector3(0.,126.,12.),-.94,HAIR)
		_normals[pole] = Vector3.UP
		for i in steps:
			var j := (i+1)%steps
			_ids.append_array(PackedInt32Array([top+i,top+j,pole]))
			var dir := _points[top+i]-_points[pole]
			_normals[top+i] = Vector3(dir.x*7.1,1.,dir.z*5.2).normalized()
		var base := _points.size()
		_point(Vector3(0.,_profile[0][0]*1000.,_profile[0][3]*1000.),-.53,SKIN)
		_normals[base] = Vector3.DOWN
		for i in steps:
			var src := _points[i]
			_point(src*1000.,-.53,SKIN)
			_normals[base+1+i] = Vector3.DOWN
			_ids.append_array(PackedInt32Array([base+1+(i+1)%steps,base+1+i,base]))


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


	# Derive the depth of each exposed meridian from its own orbital bed.
	# Positive q is temporal on both sides, so the lacrimal lake is always
	# beside the nose. Keep all measurements in the portrait's bind space.
	static func eye_steps96(role: int, street: bool) -> int:
		return 16 if street else (28 if role==4 else 24)


	const LID_RINGS93 := 8
	const WET_ROWS93 := 11
	const EDGE_OFFSET93 := [.39,1.08,2.52,4.14,5.69,7.26,9.61,12.85]
	const EDGE_SPREAD93 := [.11,.36,.91,1.81,2.6,3.54,4.72,6.14]
	const EDGE_FOLLOW93 := [1.,.992,.887,.696,.483,.273,.096,0.]
	const LOWER_RETURN93 := [.016,.073,.29,.564,.748,.883,.975,1.]
	const UPPER_RETURN93 := [.006,.049,.147,.419,.721,.848,.952,1.]
	const LOWER_ROLL93 := [-.39,-.74,-.88,-.73,-.57,-.39,-.21,.88]
	const UPPER_ROLL93 := [-.46,-.93,-1.21,-.91,-.32,-1.02,-.64,.89]
	# Tilt, upper lid bias, hood thickness and lower temporal fullness.
	const ORBIT96 := [
		Vector4(.86,.21,.31,.16), Vector4(1.13,.26,.45,.25),
		Vector4(.48,.17,.57,.29), Vector4(.96,.24,.22,.11),
		Vector4(.21,.23,.68,.33)
	]
	const LOWER_TONE93 := [-.54,-.34,-.16,-.21,-.37,-.62,-.51,-.42]
	const UPPER_TONE93 := [-.95,-.68,-.34,-.31,-.85,-.54,-.31,-.26]
	# Skin row codes in the existing UNORM8 channel. Interpolation gives
	# the shader a material coordinate tied to the fold, even in profile.
	const LID_CODE97 := [86,76,73,71,69,67,65,64]


	# Resolve the curvature approaching the canthi without duplicating
	# meridians at either end of the aperture.
	func _meridian93(i: int, steps: int) -> float:
		var t := 2.*i/steps-1.
		return .43*t+.57*sin(.5*PI*t)


	func _eye(side: float, steps: int) -> void:
		var first := _points.size()
		var form: Vector4 = ORBIT96[_role]
		var lid := float(LID[_role])*(1.-.038*side*_tired)
		var gaze := Vector2(40.65*side,26.57-_tired*.55)
		var iris_shade := .53+.047*_role
		var seam := PackedVector2Array()
		var section := PackedVector4Array()
		var bed := PackedVector2Array()
		var width := steps+1
		for i in width:
			var u := _meridian93(i,steps)
			var q := side*u
			var x := 42.*side+15.93*u
			var arch := maxf(.017,1.-u*u)
			var duct := _g(q+.813,.127)
			var axis := 26.34-.43*_tired+(form.x+.11*side)*q-.28*duct
			# The upper arc peaks medially. The lower lid is shallower
			# under the pupil and holds the tear lake in the inner corner.
			var lower: float = axis-3.67*pow(arch,.72)*lid*(1.+form.w*q)
			var upper: float = axis+(4.83-.49*_tired)*pow(arch,.76)*lid*(1.-form.y*q)
			upper -= .17*duct+.31*form.z*_g(q-.64,.28)
			var apex := _depth(x,axis)-(.51+(3.23-.43*_tired)*arch)
			var dome := .89*_g(x-gaze.x,6.82)*arch
			# The upper lid sweeps over the dome. Keep the two corners
			# inside the skull even at full closure, including on an upgaze.
			var shut := lerpf(lower,upper,.251+.029*q)
			var contact := lerpf(_depth(x,shut)+.66,apex-dome-.28*arch,smoothstep(.017,.131,arch))
			seam.append(Vector2(shut,contact))
			section.append(Vector4(x,axis,lower,upper))
			bed.append(Vector2(apex,dome))
		# Independent skin and corneal UVs meet at duplicate vertices. Both
		# copies use identical rest coordinates and the same closed seam.
		var low := LID_RINGS93
		var high := low+WET_ROWS93+1
		var total := high+1+LID_RINGS93
		for ring in total:
			for i in width:
				var u := _meridian93(i,steps)
				var q := u*side
				var arch := maxf(.017,1.-u*u)
				var x := section[i].x
				var y := lerpf(section[i].z,section[i].w,clampf(float(ring-low-1)/(WET_ROWS93-1),0.,1.))
				var dy := y-section[i].y
				var projection := bed[i].x+.028*dy*dy-bed[i].y*_g(dy,7.52)
				var skin := _depth(x,y)
				# The translucent inner corner covers the medial end of the
				# sclera. Bury only the last sliver of each canthus.
				projection-=.53*_g(q+.814,.107)*_g(dy+.23,1.09)
				# The semilunar fold cups the lateral edge of the tear lake.
				projection+=.18*_g(q+.689,.069)*_g(dy+.13,1.38)
				var z := lerpf(skin+.66,minf(projection,skin-.58),smoothstep(.017,.124,arch))
				# Preserve a convex tear meniscus on its own chord. Its
				# amplitude goes to zero at closure.
				if ring==low+3:
					var at := _points.size()-width
					var crest := .5*(_points[at-width].z+z*.001)-.000071*arch
					_points[at].z = crest
					_closure[at].y = seam[i].y*.001-crest
				var travel := seam[i]-Vector2(y,z)
				if ring==low or ring==high:
					_point(Vector3(x,y,z),-.84 if ring==high else -.37,.367,Vector2.ZERO,travel)
				elif ring>low and ring<high:
					var v := Vector2(x,y)-gaze
					var r := v.length()
					var row := ring-low-1
					var shade := .17-.29*u*u-.37*smoothstep(5.,10.,row)
					if r<6.8:
						shade = -iris_shade-.23*smoothstep(4.5,6.7,r)
						shade = lerpf(-.997,shade,smoothstep(2.9,3.65,r))
					_point(Vector3(x,y,z),shade,(EYE_BASE89+EYE_STEP89*row)/255.,v*.001,travel)
				else:
					var upper := ring>high
					var j := ring-high-1 if upper else low-1-ring
					var span := .49+.51*arch
					var hood := form.z*_g(q-.47,.53)
					var plate := smoothstep(.5,4.,j)*(1.-smoothstep(4.,7.,j))
					# The supratarsal fold is narrower under the outer hood.
					# Its two free ends turn back toward the lid margin.
					x += u*float(EDGE_SPREAD93[j])
					y += float(EDGE_OFFSET93[j])*span*(1. if upper else -.855)
					if upper:
						y -= plate*(.87*hood+.29*q*q)
					else:
						y -= plate*.37*_g(q-.27,.49)
					var socket := _depth(x,y)
					var weight := float(UPPER_RETURN93[j] if upper else LOWER_RETURN93[j])
					var roll := float(UPPER_ROLL93[j] if upper else LOWER_ROLL93[j])
					var tone := float(UPPER_TONE93[j] if upper else LOWER_TONE93[j])
					# Tarsal plate, upper crease and softer lower roll merge
					# into the cheek and brow. The rim moves with the eyeball.
					if upper:
						roll += .22*plate*_tired
						roll -= hood*(.79 if j==5 else .41 if j==6 else .0)
					else:
						# A narrow preseptal roll leading into the cheek.
						roll += .21*plate*_g(q+.43,.49)
						roll -= form.w*_g(q-.36,.57)*_g(j-4.8,1.15)
					z = lerpf(z,socket,weight)+roll*span
					z = lerpf(socket+.76,z,smoothstep(.017,.154,arch))
					var zone := (float(LID_CODE97[j])+.125)/255.
					var motion := travel*float(EDGE_FOLLOW93[j])
					var padded := smoothstep(.058,.54,arch)
					if upper:
						# The tarsal plate rolls out under the hood. Release
						# the trough into the corneal dome during a blink.
						var furrow := _g(j-4.,.74)
						var shelf := _g(j-5.31,.84)
						var pad := _g(j-2.02,.92)
						var relief := (.21+.31*hood+.14*_tired)*padded
						z += relief*(furrow-.66*shelf-.45*pad)
						motion.y += padded*(.36*shelf-.31*pad)-furrow*(.83*padded+relief)
					else:
						# Lower orbicularis gathers below the narrow dry edge.
						var bolster := _g(j-2.86,1.07)*padded
						var hollow := _g(j-4.4,.74)*padded
						z += (.18+.34*_tired)*hollow-(.28+.28*form.w)*bolster
						motion.y -= .31*bolster
					if j==0:
						# Keep the entire wet margin welded to the globe.
						motion = travel
					var edge_uv := (Vector2(x,y)-gaze)*.001 if j==0 else Vector2.ZERO
					_point(Vector3(x,y,z),tone,zone,edge_uv,motion)
		_grid(first,width,low+1)
		_grid(first+(low+1)*width,width,WET_ROWS93)
		_grid(first+high*width,width,LID_RINGS93+1)
		for j in LID_RINGS93:
			for i in width:
				var edge := 1.-smoothstep(.0,.163*steps,mini(i,steps-i))
				var amount := maxf(edge,1.-smoothstep(.7,3.66,j))
				_blend(first+width*j+i,amount)
				_blend(first+width*(total-1-j)+i,amount)
		_lashes87(first+high*width,side,steps)


	func _lashes87(top: int, side: float, steps: int) -> void:
		Cilia.lashes(self,top,side,steps,steps==eye_steps96(_role,true))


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


	# Narrow tapered locks share the skin's vertex function, so there is no
	# second rigid transform to detach under speech, frowns or a smile.
	func _moustache96(side: float, number: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 8121+_role*123+int(side)*17
		for i in number:
			var u := (float(i)+rng.randf())/number
			var offset := rng.randf_range(-1.,1.)
			var x := 1.1+30.3*u
			var y := -23.3-2.7*u-6.3*u*u+offset*3.37
			var run := lerpf(2.,6.1,u)+rng.randf_range(-2.21,2.1)
			var fall := -9.82-3.1*u*u+.48*offset+rng.randf_range(-2.2,2.2)
			var half_width := rng.randf_range(.13,.239) if number>60 else .35
			var start := _points.size()
			var normal := Vector3(fall,-run*side,0.).normalized()
			var root := Vector2(side*x,y)
			var end := root+Vector2(side*run,fall)
			var base := _depth(root.x,root.y)-.16
			var tip := _depth(end.x,end.y)-2.67
			var bend := rng.randf_range(1.67,3.54)
			var tone := rng.randf()
			# B codes are separated from the scalp, lashes and cornea.
			var region := .534+.018*tone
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
	const POCKET94 := .166
	const LINING89 := .176


	# Crown towards the gum, with the mesial edge facing the midline on
	# both sides. Cutting edges on the lateral incisors sit a little higher
	# than the centre pair. Keep the contact solver's two wall envelopes.
	func _edge94(kind: int, distal: float, phase: float) -> float:
		var u := absf(distal)
		if kind<2:
			var lobes := .032*(1.-cos(9.42*distal+phase))
			var rounding := .36 if kind==0 else .58
			return lobes+rounding*(1.+.32*distal)*u*u*u
		var offset := absf(distal+.13)
		var slope := 1.18 if kind==2 else .83
		return slope*(sqrt(.034+offset*offset)-.184)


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
					var phase := 4.32*i+sign_x*1.72+_role*1.38+.51*sign_y
					var offset := .044*(1.+sin(phase))
					var inset := .46 if i==1 and upper else .0
					var bottom := (-2.47 if upper else -3.09)+sign_y*(offset+inset)
					var height := (6.53 if upper else 5.92)-.34*i+.19*cos(phase)
					var lean := sign_x*(.11+.17*cos(phase*1.63))
					var cusp := i>=2
					for j in rings:
						var v := float(j)/(rings-1)
						var h := v if upper else 1.-v
						var crown := 1.-smoothstep(.0,.28,h)
						var breadth := .991-.169*smoothstep(.5,1.,h)-(.091 if cusp else .046)*crown
						for k in columns:
							var u := 2.*k/(columns-1)-1.
							var distal := u*sign_x
							var x := middle*sign_x+pitch*.5*u*breadth+lean*(h-.28)
							var tip := _edge94(i,distal,phase)*(1.-h)
							var y := bottom+sign_y*(h*height+tip)+.0023*x*x
							# Rounded labial face with a ridge on the canine. The
							# apron rolls back into the shadow between neighbours.
							var ridge := .52 if cusp else .29
							var shape := ridge*u*u+.62*pow(absf(u),4.)
							shape += .041*(1.-cos(9.42*distal+phase))*crown
							var z := z0+4.32+.0145*x*x+shape+.53*pow(2.*h-1.,2.)
							z += (.0 if upper else 2.32+2.56*h*h)+.09*i
							z += .08*(1.+sin(phase)*distal)+.093*maxf(0.,absf(x)-16.)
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
							var scallop := height-.89-1.48*pow(absf(u),2.6)+.13*u*sin(phase)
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


	# Rest-space lip sections, each (height from seam, outward projection,
	# tone) in mm. Keep the four contact rows and lining fixed for oral89.
	# Extra rows follow the rolls, the pale ridge and the return into skin.
	const LIP_SECTIONS93 := [
		Vector3(-13.6,-.84,-.23),Vector3(-11.8,-.25,-.24),Vector3(-10.,.28,-.225),
		Vector3(-8.6,.89,-.18),Vector3(-7.3,1.56,-.11),Vector3(-6.1,2.18,-.034),
		Vector3(-5.,2.67,.022),Vector3(-3.9,3.04,.063),Vector3(-2.85,3.21,.052),
		Vector3(-2.15,3.13,-.11),Vector3(-1.61,2.81,-.36),Vector3(-1.25,2.3,-.62),
		Vector3(-1.,1.37,-.79),Vector3(-.78,-9.,-.94),Vector3(0.,-17.,-.99),
		Vector3(.62,-10.6,-.94),Vector3(.87,1.33,-.77),Vector3(1.12,2.32,-.69),
		Vector3(1.48,2.65,-.56),Vector3(1.93,2.79,-.43),Vector3(2.4,2.84,-.37),
		Vector3(3.24,2.78,-.34),Vector3(4.25,2.58,-.32),Vector3(5.18,2.24,-.29),
		Vector3(6.,1.87,-.25),Vector3(6.89,1.52,-.18),Vector3(7.7,1.12,-.19),
		Vector3(8.67,.62,-.23),Vector3(9.74,.22,-.25),Vector3(11.02,-.27,-.23),
		Vector3(12.53,-.79,-.22)]
	const LIP_REDUCED93 := [1,3,5,7,9,19,21,23,26,28]


	# Cross sections of the dry vermilion, in mm. Shift the rolls only,
	# leaving the wet surfaces at the positions used for speech contacts.
	# Return (height multiplier, extra projection) before the end taper.
	func _pads99(x: float, offset: float) -> Vector2:
		if absf(offset)<=1.25 or absf(offset)>=11.8:
			return Vector2(1.,.0)
		var u := absf(x)
		var bias := float(BROW[_role])*x/11.
		var fullness := 1.08-.31*_tired
		var fade := smoothstep(1.25,2.4,absf(offset))*(1.-smoothstep(7.,11.8,absf(offset)))
		if offset>0.:
			# Central tubercle projects between the shorter lateral pads.
			# The two crests above it continue the ridges of the philtrum.
			var middle := _g(x-.36*_tired,4.6)
			var crest := _g(u-6.7,3.8)*(1.+bias)
			var bow := -.213*middle+.141*crest
			var centre := .65*middle*_g(offset-2.94,1.96)
			var side := .46*_g(u-12.,6.15)*_g(offset-3.85,2.64)*(1.-bias)
			var ridge := (.19+.165*crest)*_g(offset-6.72,1.34)
			return Vector2(1.+fade*bow,fade*fullness*(centre+side+ridge))
		# The central notch on the lower lip receives the upper tubercle.
		# Broader paired lobes turn underneath towards the mental crease.
		var lobes := _g(u-8.37,6.3)*(1.-.86*bias)
		var notch := _g(x+.29*_tired,4.7)
		var volume := (.63*lobes-.27*notch)*_g(offset+4.18,2.39)
		var rim := .24*lobes*_g(offset+7.13,1.87)
		return Vector2(1.+fade*(.065*lobes-.028*notch),fade*fullness*(volume+rim))


	func _lips(street: bool) -> void:
		var first := _points.size()
		var columns := 31 if street else 43
		var rows := 0
		var return_normal := PackedFloat32Array()
		for row in LIP_SECTIONS93.size():
			if street and row in LIP_REDUCED93:
				continue
			var section: Vector3 = LIP_SECTIONS93[row]
			rows+=1
			for i in columns:
				var t := 2.*i/(columns-1)-1.
				var x := (30.4+_jaw*2.3)*t
				var u := absf(x)
				var edge := 1.-t*t
				var offset := section.x
				var pads := _pads99(x,offset)
				var y := _line89(x)+offset*(.23+.77*edge)*pads.x
				var projection := section.y
				if absf(offset)<=1.12:
					# The lining turns into the commissure in front of the cheek.
					projection=maxf(projection,lerpf(-17.,.84,smoothstep(10.,21.,u)))
				var roll := (projection+pads.y)*edge
				# Sink the perimeter below the adjoining cheek. Attenuate the
				# constant stand-off as well, or the corners remain visible
				# as two vertical ledges in an oblique close-up.
				var return93 := maxf(smoothstep(.70,1.,absf(t)),smoothstep(5.1,13.,absf(offset)))
				var advance := roll+.49-1.42*return93
				var z := _depth(x,y)-advance
				# The projected skin intersects different rows as the rolls
				# narrow. Match its normal before the first crossing on
				# either LOD, but never average across the inner recess.
				var outer := maxf(smoothstep(2.5,4.7,absf(offset)),smoothstep(.59,.83,absf(t)))
				return_normal.append(outer*(1.-smoothstep(.78,2.69,advance)))
				var zone := lerpf(LINING89,SKIN,smoothstep(.79,1.5,absf(offset)))
				# Finish the lining before the last exposed column. The
				# edge otherwise cuts the dark seam off at a straight line.
				zone = lerpf(zone,SKIN,smoothstep(.61,.91,absf(t)))
				_point(Vector3(x,y,z),section.z-absf(t)*.143,zone)
		_grid(first,columns,rows)
		for k in return_normal.size():
			_blend(first+k,return_normal[k])
