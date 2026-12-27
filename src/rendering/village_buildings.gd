extends Node3D
## The commission names a school, a dairy farm, a stable and a bathhouse.
## Their orientation, architecture and state during the escape are invented.
## All the buildings and fences lie outside the walkable area. The clear
## strip across the dairy yard is the continuation of the east lane.
const Fire := preload("res://src/rendering/village_fire.gd")
const SCHOOL := Vector3(38.60, 0.0, -4.05)
const DAIRY := Vector3(39.0, 0.0, -21.50)
const STABLE := Vector3(-38.4, 0.0, -16.9)
const BATH := Vector3(36.55, 0.0, 8.3)
const ARCH := Vector3(33.42, 3.15, -4.05)
var _source: Fire
var _sparks: Array[MultiMeshInstance3D] = []
var _pools: Array[OmniLight3D] = []
var _power: Array[float] = []
var _caps: Array[OmniLight3D] = []
var _rng := RandomNumberGenerator.new()
var _roofs: Array[Node3D] = []
var _waves: Array[int] = []
var _details := true


func attach(level: LevelBase) -> void:
	name = "VillageBuildings"
	_source = level.get_node("VillageFire") as Fire
	level.add_child(self)
	_rng.seed = 9251942
	var work := Framing.new()
	# All dimensions in the builder face +Z. Turning whole plots also
	# turns their doorways, charring, fires and the shadows between logs.
	_plot("School", SCHOOL, -PI * .5, work, work.school, Vector3(4.5, 3.58, 3.74), 4.7, 1)
	_plot("Stable", STABLE, PI * .5, work, work.stable, Vector3(-1.9, 2.45, 2.72), 5.8, 0)
	_plot("MilkFarm", DAIRY, -PI * .5, work, work.dairy, Vector3(-2.2, 2.89, 3.1), 3.4, 1)
	_plot("Bathhouse", BATH, -PI * .5, work, work.bath, Vector3(.65, 2.0, 2.1), 2.1, 1)
	_plot("SouthHouse", Vector3(-8.8, 0, 31.7), PI - .08, work, work.house,
			Vector3(-1.6, 2.7, 2.84), 3.2, 1)
	_plot("SouthLoft", Vector3(13.45, 0, 31.1), PI + .07, work, work.loft,
			Vector3(2.45, 3.22, 3.05), 2.4, 0)
	GameState.settings_changed.connect(_refresh)
	_refresh()


func _plot(label: String, site: Vector3, turn: float, work: Framing, build: Callable,
		focus: Vector3, span: float, wave: int) -> void:
	var lot := Node3D.new()
	lot.name = label
	add_child(lot)
	lot.position = site
	lot.rotation.y = turn
	work._place(lot, "Glinnoye" + label, Vector3.ZERO, 114., build)
	var shell := lot.get_child(0) as MeshInstance3D
	# Reuse the two material pairs and the smoke field of the west yards.
	# VillageFire drives their heat, motion under pause and post-pass order.
	shell.material_override = _source._houses[wave]
	var sky := Node3D.new()
	sky.name = "Eaves"
	lot.add_child(sky)
	sky.position = focus
	_roofs.append(sky)
	_waves.append(wave)
	sky.visible = _source.intensity[wave] > .001
	var flames := []
	var sparks := []
	# At the dairy the roof is still mostly sound. Smoke comes through
	# the vents. The open rafters of the stable burn in separate bays.
	var strength := .53 if site == DAIRY else (.72 if site == BATH else 1.)
	var width := span * .9 + 2.7
	if site == DAIRY:
		_source._add(flames, Vector3(.0, .48, -2.72), width * 1.26, 11., .41, .12)
		_source._add(flames, Vector3(-.25, 1.37, -2.9), width * .91, 13., .41, .23)
	_source._add(flames, Vector3(.0, -.2, -2.), width, 9.2 + span, .41, .15)
	_source._add(flames, Vector3(.12, -3.1, .34), (width + 2.) * strength, 5. + 3. * strength, .71, .06)
	if span >= 3.:
		_source._add(flames, Vector3(-1.23, .42, -.52), width * .7, 7.5, .41, .32)
	var count := ceili(span * 3.25)
	for i in count:
		var x := span * ((i + .5) / count - .5)
		var loss := absf(x / span)
		var height := strength * (.86 + .21 * sin(x * 2.7 + site.z))
		var split := site == STABLE and absf(x - .27) < .84
		if not split:
			_source._add(flames, Vector3(x, -.49 + .21 * sin(x * 3.), .19),
					_rng.randf_range(.8, 1.6), (_rng.randf_range(1.7, 3.7) - loss) * height, .1, loss * .6)
		if i % 2 == 0 and site != DAIRY:
			_source._add(flames, Vector3(x, 1.36, -2.83), 1.75,
					_rng.randf_range(1.7, 4.1) * height, .1, .31)
	for i in 20:
		_source._add(sparks, Vector3(_rng.randf_range(-span, span) * .5, .05, -.4),
				.032, .105, 1., .42)
	_source._batch(sky, _source._fires[wave], flames, "Plumes")
	_sparks.append(_source._batch(sky, _source._fires[wave], sparks, "Sparks"))
	if span >= 3.:
		var glow := OmniLight3D.new()
		glow.set_meta(&"visual_bounce", true)
		glow.position = Vector3(0, -.85, 1.48)
		glow.light_specular = .0
		glow.light_volumetric_fog_energy = .12
		glow.omni_range = span + 4.2
		glow.omni_attenuation = .71
		glow.light_energy = .0
		glow.shadow_enabled = false
		sky.add_child(glow)
		_pools.append(glow)
		_power.append(strength * strength)
		_caps.append(_source._pools[wave])


func _refresh() -> void:
	var moving := not GameState.flag("reduce_motion")
	_details = GameState.flag("scenery") and GameState.graphics_quality() > 0
	for mesh in _sparks:
		mesh.visible = moving and _details


func _process(_delta: float) -> void:
	for i in _roofs.size():
		_roofs[i].visible = _source.intensity[_waves[i]] > .001
	for i in _pools.size():
		_pools[i].light_energy = _caps[i].light_energy * _power[i] * (1.08 if _details else .82)


class Framing:
	extends "res://src/rendering/hamlet.gd"

	# One continuous trunk per crown. Flattened joints, moss in the
	# seams and a different length at each corner survive close views.
	func _crown(p: Vector3, arm: Vector3, radius: float, tone: float) -> void:
		var u := Vector3.UP*radius
		var v := arm.normalized().cross(Vector3.UP)*minf(.104,radius)
		var lower := p-arm
		var upper := p+arm
		var a := u*cos(PI/10.)-v*sin(PI/10.)
		for i in 10:
			var rad := (i+.5)*TAU/10.
			var b := u*cos(rad)+v*sin(rad)
			var dry := .78+.21*absf(sin(i*TAU/10.))
			_quad(lower+a,upper+a,upper+b,lower+b,tone*dry)
			_triangle(lower,lower+a,lower+b,tone*1.14)
			_triangle(upper,upper+b,upper+a,tone*1.14)
			a = b

	func _logs(w: float, d: float, h: float, rows: int, wash: float) -> void:
		_board(Vector3(0, .08, 0), Vector3(w * 2. + .17, .27, d * 2. + .17), .068)
		_board(Vector3(0,h*.5,0),Vector3(w*2.+.064,h,d*2.+.064),.029)
		var pitch := h/rows
		for j in rows:
			var tone := wash * (.88 + .043 * ((j * 17) % 6))
			var at := pitch*(j+.5)
			var cap := .025*sin(j*4.77)
			for i in [-1, 1]:
				_crown(Vector3(0,at,i*d),Vector3.RIGHT*(w+.207+cap),pitch*.519,tone)
				_crown(Vector3(i*w,at-pitch*.5,0),Vector3.BACK*(d+.225-cap),pitch*.519,tone*.93)
		for s in [-1.,1.]:
			_crown(Vector3(s*w,h-.05,0),Vector3.BACK*(d+.204),pitch*.49,wash*.76)
			_board(Vector3(0,.29,s*(d+.11)),Vector3(w*2.-.42,.09,.148),.115)
			_board(Vector3(0,h-.172,s*(d+.094)),Vector3(w*2.-.38,.182,.098),wash*1.46)

	# Broken section at the left of the stable. Below the exposed ridge
	# one end of each split rafter still rests on the long plate.
	func _roof(w: float, d: float, h: float, rise: float, broken := false) -> void:
		var angle := atan2(rise, d)
		var length := Vector2(d, rise).length()
		var count := ceili(2 * w / .31)
		var pitch := 2. * w / count
		_board(Vector3(0, h + rise, 0), Vector3(w * 2. + .21, .134, .17), TIMBER)
		for i in [-1, 1]:
			var s := float(i)
			var rot := Basis(Vector3.RIGHT, s * angle)
			_board(Vector3(0, h, s * d), Vector3(w * 2., .145, .158), TIMBER)
			for j in count:
				var x := (j + .5) * pitch - w
				var at := Vector3(x, h + rise * .5, s * d * .5)
				var wood := .036 + .006 * (j % 4)
				if broken and (x < -.45 and i == 1 or x < -3.1):
					if j % 4 == 1:
						var r := rot.rotated(Vector3.RIGHT, .19 * sin(float(j)))
						_board(at - r.y * .12, Vector3(.12, .17, length + .13), CHAR, r)
					continue
				_board(at, Vector3(pitch - .008, .124, length + .15), wood, rot)
			for j in 17:
				var z := d * ((j + .5) / 8.5 - 1.)
				var high := rise * (1. - absf(z / d))
				_board(Vector3(s * (w - .32), h + high * .5, z), Vector3(.064, high, d / 8.5), TIMBER)
			_board(Vector3(s * (w - .31), h + rise * .45, .0), Vector3(.085, .54, .69), CHAR)
			for end in [-1, 1]:
				_board(Vector3(end * w, h + rise * .5, s * d * .5),
						Vector3(.12, .153, length + .27), EDGE, rot)

	func _rails(base: Vector3, bays: int, width: float, broken := false) -> void:
		for i in bays + 1:
			var b := base + Vector3.RIGHT * i * width
			var lean := .033 * sin(i * 5.82)
			_board(b + Vector3.UP * .58, Vector3(.147, 1.21, .125), TIMBER, Basis(Vector3.BACK, lean))
			if i == bays:
				break
			for row in 2:
				var fallen := broken and i == 1 and row == 1
				var t := -.33 if fallen else lean
				_board(b + Vector3(.5 * width, .44 + .49 * row - (.27 if fallen else .0), .082),
						Vector3(width + .159, .122, .082), EDGE, Basis(Vector3.BACK, t))

	func _door(at: Vector3, width: float, height: float, dark := false) -> void:
		_board(at + Vector3.UP * (height * .5), Vector3(width, height, .1), CHAR if dark else .066)
		for i in [-1, 1]:
			_board(at + Vector3(i * width * .52, height * .5, .01),
					Vector3(.105, height + .14, .16), EDGE)
			if not dark:
				_board(at + Vector3(0, height * (.5 + .31 * i), .074), Vector3(width, .116, .1), TIMBER)
		_board(at + Vector3.UP * height, Vector3(width + .29, .15, .16), EDGE)
		if not dark:
			var count := ceili(width/.18)
			for j in count:
				var u := ((j+.5)/count-.5)*width
				_board(at+Vector3(u,height*.5,.047),Vector3(width/count-.008,height-.03,.031),.09+.021*sin(j*8.15))
			_board(at+Vector3(width*.37,height*.48,.096),Vector3(.034,.209,.037),IRON)
			_board(at + Vector3(0, height * .5, .075), Vector3(.1, Vector2(width, height * .6).length(), .09),
					TIMBER, Basis(Vector3.BACK, atan2(width, height * .6)))

	func _school_window(p: Vector3, side: int, bay: int) -> void:
		_board(p,Vector3(1.09,1.68,.052),CHAR if bay==0 or (side<0 and bay==2) else .89)
		if bay==1:
			_board(p+Vector3(0,-.34,.037),Vector3(1.12,.165,.018),CHAR,Basis(Vector3.BACK,-.29*side))

	func school() -> void:
		_logs(7.10, 3.42, 3.61, 17, .245)
		_roof(7.45, 3.83, 3.61, 1.94)
		for s in [-1, 1]:
			_chimney(Vector3(4.17 * s, .0, -.5), 6.41)
			for i in 3:
				var p := Vector3((2.61 + i * 1.77) * s, 1.93, 3.55)
				_school_window(p,s,i)
				_board(p + Vector3.BACK * .042, Vector3(.057, 1.69, .047), TIMBER)
				for k in [-1, 1]:
					_board(p + Vector3(.0, k * .277, .047), Vector3(1.09, .055, .052), TIMBER)
					_board(p + Vector3(k * .593, .0, .046), Vector3(.11, 1.86, .099), .395)
					_board(p + Vector3(.0, k * .889, .054), Vector3(1.41, .131, .175), .435)
				_board(p + Vector3(.0, 1.01, .052), Vector3(1.49, .08, .206), TIMBER)
			for z in [-1.46, 1.46]:
				_window(Vector3(s * 7.206, 1.7, z), s * PI * .5, true, .86 if s > 0 else CHAR)
			_rails(Vector3(-7.12 if s < 0 else 1.96, .0, 5.79), 4, 1.29)
		_door(Vector3(.0, .44, 3.59), 1.37, 2.19)
		_board(Vector3(.0, 1.53, 3.735), Vector3(.064, 2.14, .065), EDGE)
		# Three steps, posts, canopy, fretwork, small circular loft window.
		for i in 3:
			_board(Vector3(.0, .09 + .165 * i, 4.54 - .15 * i),
					Vector3(3.21 - i * .085, .167, 2.04 - .3 * i), .147)
		for s in [-1, 1]:
			for z in [3.69, 4.76]:
				_board(Vector3(s * 1.39, 1.81, z), Vector3(.17, 2.66, .182), .345)
				_board(Vector3(s * 1.39, 2.79, z), Vector3(.265, .17, .24), .43)
			_board(Vector3(s * 1.38, 1.24, 4.25), Vector3(.18, .093, 1.2), EDGE)
			_board(Vector3(s * .92, 3.97, 4.18), Vector3(2.33, .134, 1.98),
					.061, Basis(Vector3.BACK, -s * .537))
			_board(Vector3(s * .92, 3.93, 5.18), Vector3(2.37, .168, .083),
					.425, Basis(Vector3.BACK, -s * .537))
		for j in 17:
			var x := (j - 8) * .22
			var h := 1.08 - absf(x) * .58
			_board(Vector3(x, 3.39 + h * .5, 5.068), Vector3(.22, h, .069), .196)
		_board(Vector3(0, 3.15, 5.053), Vector3(3.49, .57, .086), TIMBER)
		for s in [-1, 1]:
			_board(Vector3(.006 * s, 3.15 + .139 * s, 5.115), Vector3(2.62, .272, .095), .202 + .034 * s)
			_board(Vector3(1.23 * s, 3.16, 5.166), Vector3(.039, .039, .012), IRON)
		for j in 12:
			var b := Basis(Vector3.BACK, j * TAU / 12.)
			_board(Vector3(0, 3.88, 5.117) + b.y * .193, Vector3(.114, .044, .051), .38, b)
		# Sloping braces under the porch and a cut valance between posts.
		for s in [-1.,1.]:
			_board(Vector3(1.14*s,2.644,4.76),Vector3(.126,.774,.125),.281,Basis(Vector3.BACK,-.77*s))
			for j in 5:
				_board(Vector3(1.382*s,.847,3.83+j*.195),Vector3(.052,.79,.068),.213)
		for j in 16:
			var b := Basis(Vector3.BACK,j*TAU/16.)
			var c := Vector3(0,3.88,5.106)
			_triangle(c,c+b.y*.176,c+b.y.rotated(Vector3.BACK,TAU/16.)*.176,CHAR)
		_school_name()

	func _school_name() -> void:
		# Hand-painted "ШКОЛА", on the board itself. No HUD or system font.
		var strokes := [
			[Vector2(0,1), Vector2(0,0), Vector2(.42,0), Vector2(.42,1)],
			[Vector2(.21,0), Vector2(.21,1)], [Vector2(.63,0), Vector2(.63,1)],
			[Vector2(1.05,1), Vector2(.63,.5), Vector2(1.05,0)],
			[Vector2(1.34,0), Vector2(1.27,.1), Vector2(1.27,.9), Vector2(1.34,1),
				Vector2(1.6,1), Vector2(1.68,.9), Vector2(1.68,.1), Vector2(1.6,0), Vector2(1.34,0)],
			[Vector2(1.87,0), Vector2(1.99,1), Vector2(2.28,1), Vector2(2.28,0)],
			[Vector2(2.49,0), Vector2(2.71,1), Vector2(2.93,0)],
			[Vector2(2.57,.35), Vector2(2.85,.35)]]
		for row in strokes:
			for i in row.size() - 1:
				var a: Vector2 = row[i] * Vector2(1.,.51)
				var b: Vector2 = row[i+1] * Vector2(1.,.51)
				var p := (a+b)*.5
				_face(Vector3((p.x - 1.465) * .77, 3.15 + (p.y - .255) * .77, 5.165),
						Vector3.RIGHT.rotated(Vector3.BACK, (b-a).angle()) * ((b-a).length()*.385 + .026),
						Vector3.UP.rotated(Vector3.BACK, (b-a).angle()) * .033, .531)

	func stable() -> void:
		# The top courses have gone from the near wall. Empty stalls,
		# an open corner and charred rafters are visible from the lane.
		_roof(6.88, 3.10, 2.83, 1.79, true)
		_board(Vector3(.0, 1.42, -2.72), Vector3(13.13, 2.88, .21), .044)
		_board(Vector3(.0, .31, 2.71), Vector3(13.17, .648, .18), .076)
		for j in 7:
			var x := 2.18 * (j - 3)
			_board(Vector3(x, 1.4, 2.71), Vector3(.21, 2.89, .22), .076)
			_board(Vector3(x, .62, -.343), Vector3(.157, 1.25, 4.95), .089)
			_board(Vector3(x, 2.74, .0), Vector3(.16, .19, 5.57), .091)
			if j < 3:
				var far := 2.46 if j != 1 else 1.61
				_board(Vector3(x + 1.09, far * .5, -.8), Vector3(1.97, far, .052), CHAR if j == 1 else .87)
				_board(Vector3(x + .37, 2.37, 2.72), Vector3(.141, 1.19, .152), TIMBER,
						Basis(Vector3.BACK, -.765))
			elif j < 6:
				_door(Vector3(x + 1.09, .0, 2.72), 2.01, 2.52, j == 4)
		_board(Vector3(6.54, 1.44, .0), Vector3(.117, 2.84, 5.24), TIMBER)
		_board(Vector3(-3.29, .72, 3.47), Vector3(4.77, .177, .14), CHAR,
				Basis(Vector3.UP, .24) * Basis(Vector3.BACK, -.264))
		_rails(Vector3(-6.19, .0, 4.71), 4, 1.55, true)
		_rails(Vector3(2.23, .0, 4.79), 3, 1.42)
		_wheel(Vector3(2.84, .51, 4.12), .116)
		# Trough in front of the open stall.
		for s in [-1, 1]:
			_board(Vector3(4.51, .49, 3.67 + .216 * s), Vector3(2.07, .44, .061), EDGE,
					Basis(Vector3.RIGHT, s * .37))
			_board(Vector3(4.51 + .94 * s, .35, 3.67), Vector3(.136, .72, .552), TIMBER)

	func dairy() -> void:
		_logs(4.68, 3.09, 3.03, 14, .133)
		_roof(5.04, 3.49, 3.03, 1.56)
		for s in [-1, 1]:
			_door(Vector3(s * .74, .0, 3.24), 1.38, 2.43)
			_window(Vector3(s * 3.13, 1.98, 3.19), .0, true, .82 if s < 0 else CHAR)
			# Raised ventilation shafts with little gabled caps.
			_board(Vector3(s * 2.23, 4.82, .0), Vector3(.57, 1.01, .77), .24)
			for u in [-1, 1]:
				_board(Vector3(s * 2.23 + u * .198, 5.405, .0), Vector3(.541, .085, .965),
						.042, Basis(Vector3.BACK, -.47 * u))
				_board(Vector3(s * 2.23, 5.14, u * .389), Vector3(.478, .232, .057), CHAR)
		# Cooling platform and two tall churns under the outer window.
		_board(Vector3(3.02, .44, 3.89), Vector3(2.17, .129, .89), .163)
		for i in [-1, 1]:
			_board(Vector3(3.02 + i * .89, .21, 3.89), Vector3(.17, .471, .771), .087)
			var p := Vector3(3.22 + i * .252, .505, 3.86)
			_turn_profile(p, PackedVector2Array([Vector2(.174,0),Vector2(.19,.035),
					Vector2(.19,.494),Vector2(.122,.558),Vector2(.122,.64),Vector2(.139,.65),
					Vector2(.139,.686),Vector2(.0,.691)]), PackedFloat32Array([.6,.89,1.,.79,.57,.97,.8]),
					1., .326)
			for e in [-1, 1]:
				_board(p + Vector3(.201 * e, .491, .0), Vector3(.057, .044, .156), IRON)
		_rails(Vector3(-4.84, .0, 4.96), 3, 1.19, true)

	func bath() -> void:
		_logs(2.41, 1.93, 2.2, 10, .086)
		_roof(2.73, 2.22, 2.18, 1.31)
		_chimney(Vector3(1.28, .0, -.55), 4.09)
		_window(Vector3(1.13, 1.16, 2.038), .0, true, .81)
		_door(Vector3(-.93, .12, 2.08), 1.12, 1.83)
		_board(Vector3(-.93, .074, 2.43), Vector3(1.39, .15, .55), EDGE)
		for i in 7:
			_board(Vector3(1.19, .079 + .127 * i, 2.47), Vector3(1.79 - .084 * i, .121, .49),
					TIMBER + (i % 3) * .027, Basis(Vector3.UP, .063 * sin(float(i))))
		_vessel(Vector3(-1.85, .0, 2.37), 1.56, .28)

	func house() -> void:
		_logs(4.01, 2.68, 2.81, 13, .157)
		_roof(4.32, 3.01, 2.81, 1.64)
		_chimney(Vector3(.92, .0, .79), 5.09)
		for i in 3:
			_window(Vector3(2.87 - i * 1.88, 1.48, 2.795), .0, true, .93)
		_door(Vector3(-2.87, .0, 2.81), 1.1, 2.05)
		_rails(Vector3(-4.12, .0, 4.52), 5, 1.44)

	func loft() -> void:
		_logs(4.83, 2.69, 3.32, 15, .106)
		_roof(5.14, 3.04, 3.3, 2.04)
		_door(Vector3(.0, .0, 2.84), 3.36, 2.99)
		_wheel(Vector3(-3.26, .515, 3.32), -.087)
		_rails(Vector3(1.86, .0, 4.05), 3, 1.28)
