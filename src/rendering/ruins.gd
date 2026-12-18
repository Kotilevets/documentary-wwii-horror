extends "res://src/rendering/hamlet.gd"
## The first ruined house and eight fireplaces along the Act II road.
## Keep relief against the existing solids, never across a route.

const CRUST := preload("res://src/rendering/shaders/ruins.gdshader")
const Tiles := preload("res://src/rendering/road_wear.gd")
const VOID_GREY := 0.006
const LIME := 0.337
const CLAY := 0.146
const HALF_TURN := PI * 0.5
var _roll := RandomNumberGenerator.new()


func attach(root: Node3D, act: int) -> void:
	if act != 0 and act != 1:
		return
	var patina := ShaderMaterial.new()
	patina.shader = CRUST
	patina.set_shader_parameter(&"field", Tiles.noise_tile())
	if act == 0:
		_homestead(root, patina)
		return
	var village := root.get_parent().get_node("Layout/BurnedVillage")
	# Match by footprint rather than the auto-generated names of CSG children.
	var pads: Array[CSGBox3D] = []
	var solids: Array[CSGBox3D] = []
	for body in village.get_children():
		if body is CSGBox3D:
			if body.has_meta(&"ash_pad"):
				pads.append(body)
			elif body.use_collision:
				solids.append(body)
	for pad in pads:
		var site := Vector3(pad.position.x, 0, pad.position.z)
		var oven: CSGBox3D
		var stack: CSGBox3D
		var beams: Array[CSGBox3D] = []
		for box in solids:
			var delta := box.position - site
			if absf(delta.x) > pad.size.x * 0.5 or absf(delta.z) > pad.size.z * 0.5:
				continue
			if box.size.y > 3.0:
				stack = box
			elif box.size.y > 1.0:
				oven = box
			else:
				beams.append(box)
		if oven == null or stack == null:
			continue
		var row := roundi((-18.0 - site.z) / 8.0)
		var id := row + (4 if site.x > 0.0 else 0)
		var label := "Scorched%d" % id
		_place(root, label, site, 46.0, _kitchen.bind(id, site, oven, stack, beams))
		(root.get_node(label) as MeshInstance3D).material_override = patina


func _homestead(root: Node3D, patina: ShaderMaterial) -> void:
	var house := root.get_parent().get_node("BurnedHouse") as Node3D
	var smoke := house.get_node("Smoke") as Node3D
	_place(root, "BurnedHomestead", house.position, 51.0, _first_stove.bind(house))
	var present := root.get_node("BurnedHomestead") as MeshInstance3D
	present.material_override = patina
	# MemoryFlash already hides Smoke, including on interrupted memories.
	# Inherit FieldScenery visibility normally. Never change the effect itself.
	var follow := func() -> void:
		if is_instance_valid(present):
			present.visible = smoke.is_visible_in_tree()
	smoke.visibility_changed.connect(follow)
	follow.call()


func _first_stove(house: Node3D) -> void:
	_roll.seed = 72639
	var stove := house.get_node("Chimney") as CSGBox3D
	var beam := house.get_node("Beam") as CSGBox3D
	var back := house.get_node("WallStub1") as CSGBox3D
	var end := house.get_node("WallStub2") as CSGBox3D
	var foot := stove.position - Vector3.UP * stove.size.y * 0.5
	var height := stove.size.y
	var radius := stove.size.x * 0.5
	var east := Basis(Vector3.UP, HALF_TURN)
	_surface.set_uv(Vector2.ZERO)
	for i in 4:
		var face := east * Basis(Vector3.UP, i * HALF_TURN)
		var base := foot + face.z * (radius + 0.006)
		_wall(base + Vector3.UP * 0.545, face, stove.size.x + 0.012, 1.09,
				0.448 + i * 0.021, 2.0, 0.61 if i == 0 else 0.29)
		_wall(base + Vector3.UP * (height + 1.09) * 0.5, face,
				stove.size.x + 0.012, height - 1.09, 0.411 + 0.032 * (i % 3), 1.0, 0.01)
		_fissure(base + face * Vector3(-0.299, height - 0.124, 0.007),
				face, 0.924 + i * 0.095, 0.033)
		_fissure(base + face * Vector3(0.201, 2.16, 0.007), face, 0.814, 0.017)
		if i != 0:
			_fissure(base + face * Vector3(0.075, 1.025, 0.007), face, 0.776, 0.026)
		# This wide stove stood against the back wall. A cracked iron tie
		# survives on two sides just below the lost lintel.
		if i == 0 or i == 1:
			var strap := base + Vector3.UP * 1.822 + face.z * 0.016
			_board(strap, Vector3(1.122, 0.041, 0.019), IRON, face)
			for pin in 3:
				_board(strap + face * Vector3((pin - 1) * 0.459, 0.0, 0.012),
						Vector3(0.031, 0.029, 0.018), 0.134, face)
		# Wind has stripped the crown on the road side of the flue.
		for column in 4:
			var courses := 1 + (column * 3 + i * 5) % 4
			if i == 0 or i == 3:
				courses = 1 if column == 2 else 0
			for j in courses:
				var p := Vector3((column - 1.5) * 0.24 + 0.073, height + 0.043 + j * 0.087, radius - 0.073)
				_brick(foot + face * p, Vector3(0.235, 0.086, 0.155), face, 0.122 - j * 0.014)
	_course(foot, 0.103, radius + 0.06, 0.121, 0.73, 2)
	_course(foot, 1.102, radius + 0.073, 0.097, 1.37, 3)
	_course(foot, 1.199, radius + 0.045, 0.09, 1.04, 4)
	_course(foot, height - 0.176, radius + 0.041, 0.082, 0.72, 0)
	_course(foot, height - 0.079, radius + 0.064, 0.107, 0.61, 2)
	_board(foot + Vector3.UP * height, Vector3(1.113, 0.027, 1.113), CHAR)
	_firebox(foot + east.z * radius, east, 3)
	_fallen(beam.position, beam.basis, beam.size)
	_stub(back.position, Basis.IDENTITY, back.size.x, back.size.y, 3)
	_stub(end.position, east, end.size.z, end.size.y, 2)


func _stub(centre: Vector3, turn: Basis, span: float, height: float, rows: int) -> void:
	# Round the charred edges along both faces of the surviving wall.
	# Alternating end lengths expose the broken lap joint at the corner.
	var pitch := height / rows
	for i in rows:
		var y := (i + 0.5) * pitch - height * 0.5
		var p := centre + turn.y * y
		var over := 0.241 if (i + rows) % 2 == 0 else 0.032
		var shade := 0.041 + 0.019 * i
		for side in [-1, 1]:
			var s := float(side)
			var skin := p + turn.z * (0.157 * s)
			_board(skin, Vector3(span, pitch * 0.68, 0.044), shade, turn)
			for edge in [-1, 1]:
				var e := float(edge)
				var tilt := turn * Basis(Vector3.RIGHT, -s * e * 0.615)
				_board(skin + turn.y * (0.369 * pitch * e),
						Vector3(span, pitch * 0.276, 0.031), shade * 0.84, tilt)
			for grain in 4:
				var x := span * (grain - 1.5) * 0.222
				var scar := skin + turn * Vector3(x, _roll.randf_range(-0.038, 0.038), s * 0.026)
				var run := turn.x * _roll.randf_range(0.17, 0.42)
				_triangle(scar - run, scar + turn.y * 0.014, scar + run, CHAR)
			var cap := p + turn.x * (span + over) * (0.5 * s)
			_board(cap, Vector3(over + 0.007, pitch * 0.898, 0.297), shade * 0.84, turn)
			var cut := cap + turn.x * ((0.5 * over + 0.006) * s)
			_face(cut, turn.y * (pitch * 0.353), turn.z * 0.119, shade * 1.72)
			_triangle(cut + turn.x * (s * 0.004) - turn.y * 0.044,
					cut + turn.x * (s * 0.004) + turn.z * 0.121,
					cut + turn.x * (s * 0.004) + turn.y * 0.009, CHAR)
	# Charred splinters rise only centimetres above the old collision.
	for j in 17:
		var mark := centre + turn * Vector3((j - 8) * span / 17.0, height * 0.5, 0.0)
		var lean := turn * Basis(Vector3.BACK, _roll.randf_range(-0.22, 0.18))
		_board(mark, Vector3(span / 17.2, _roll.randf_range(0.03, 0.17), 0.267),
				_roll.randf_range(0.036, 0.122), lean)


func _kitchen(id: int, site: Vector3, oven: CSGBox3D, stack: CSGBox3D, beams: Array[CSGBox3D]) -> void:
	_roll.seed = 4661 + id * 109
	var road := Basis(Vector3.UP, -signf(site.x) * HALF_TURN)
	var stove := oven.position - site
	var stack_base := stack.position - site
	stack_base.y = 0.0
	var memory := id == 1
	var mouth := stove + road.z * (oven.size.x * 0.5)
	mouth.y = 0.0
	# All parts use a single opaque surface. UV.x selects masonry only on
	# large vertical planes. Other parts keep the tones of their vertex paint.
	_surface.set_uv(Vector2.ZERO)
	if not memory:
		_stack(stack_base, stack.size, road, id)
		# The enamel kettle and cups are immediately beside this flue.
		if id != 5:
			_shoulder(stack_base, road, id)
		_stove(stove, oven.size, road, id)
		_firebox(mouth, road, id)
	# Keep the entire house with bread intact during the flashback. Only
	# its fallen wood gets relief, inside the old foundation at floor level.
	for timber in beams:
		_fallen(timber.position - site, timber.basis, timber.size)
	if id % 4 != 1:
		_footing(signf(site.x), id)


func _wall(at: Vector3, turn: Basis, width: float, height: float,
		threshold: float, kind: float, soot: float) -> void:
	_surface.set_uv(Vector2(kind, soot))
	_face(at, turn.x * (width * 0.5), turn.y * (height * 0.5), threshold)
	_surface.set_uv(Vector2.ZERO)


func _stack(base: Vector3, size: Vector3, road: Basis, id: int) -> void:
	var break_y := 2.77 + 0.11 * ((id * 3) % 7)
	var sooted := (break_y - 2.77) / 0.74
	for side in 4:
		var turn := road * Basis(Vector3.UP, side * HALF_TURN)
		var plane := base + turn.z * (0.5 * size.x + 0.006)
		_wall(plane + Vector3.UP * 2.74, turn, size.x + 0.012, 3.29,
				0.448 + 0.035 * (id % 4), 1.0, sooted)
		# A stepped fracture running down from the roof scar.
		_fissure(plane + turn * Vector3(-0.15, break_y + 0.2, 0.005),
				turn, 0.67 + 0.081 * (id % 5), 0.021)
		if side % 2 == 0:
			_fissure(plane + turn * Vector3(0.143, 4.35, 0.005), turn, 0.61, 0.016)
	# A course of projecting bricks where the roof once met the stack.
	_course(base, break_y, 0.425, 0.105, 0.68, id)
	if id % 2 == 0:
		_course(base, break_y + 0.099, 0.403, 0.096, 0.92, id + 2)
	# The old mesh has one segment missing from the crown. Never build
	# bricks suspended above its gap. The intact corners vary in height.
	_course(base, size.y - 0.13, 0.396, 0.092, 0.89, id + 1)
	for side in 4:
		if (side + id) % 4 == 1:
			continue
		var turn := Basis(Vector3.UP, side * HALF_TURN)
		var height := 1 + ((side + id * 3) % 3)
		if id == 3 or id == 4:
			height = 1
		for row in height:
			for col in 2:
				if row > 0 and row == height - 1 and col == side % 2:
					continue
				var p := Vector3(-0.064 + col * 0.27, size.y + 0.184 + row * 0.089, 0.269)
				_brick(base + turn * p, Vector3(0.264, 0.091, 0.157), turn, 0.069)
	if id == 0 or id == 6:
		# A crumpled tin rain cap on the two surviving straps.
		_rain_cap(base + Vector3.UP * (size.y + 0.429), road, id == 0)


func _course(base: Vector3, y: float, radius: float, h: float, factor: float, key: int) -> void:
	for face in 4:
		var turn := Basis(Vector3.UP, face * HALF_TURN)
		var pitch := (radius * 2.0 - 0.148) / 3.0
		for part in 3:
			if (part + 3 * face + key) % 8 == 3:
				continue
			var p := Vector3(0.074 + (part - 1) * pitch, y, radius - 0.074)
			_brick(base + turn * p, Vector3(pitch - 0.004, h, 0.148), turn, CLAY * factor)


func _brick(at: Vector3, size: Vector3, turn: Basis, tone: float) -> void:
	var skew := Basis(Vector3.BACK, _roll.randf_range(-0.039, 0.039))
	var gap := _roll.randf_range(-0.012, 0.009)
	_board(at + turn.z * gap, size, tone * _roll.randf_range(0.73, 1.42), turn * skew)


func _rain_cap(at: Vector3, turn: Basis, crooked: bool) -> void:
	var lean := -0.21 if crooked else 0.11
	var lid := turn * Basis(Vector3.BACK, lean)
	for sign_i in 2:
		var side := float(sign_i * 2 - 1)
		var start := at + turn * Vector3(0.35 * side, -0.508, -0.077)
		var tip := at + lid.x * 0.369 * side
		_strut(start, tip, 0.034, IRON)
		var pitch := lid * Basis(Vector3.BACK, -0.44 * side)
		var panel := at + lid * Vector3(0.234 * side, 0.049, 0)
		_board(panel, Vector3(0.531, 0.017, 0.903), 0.087 if side > 0 else 0.049, pitch)
		_board(panel + pitch.x * (0.26 * side), Vector3(0.019, 0.051, 0.914), IRON, pitch)


func _strut(a: Vector3, b: Vector3, width: float, shade: float) -> void:
	var axis := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	_board(a.lerp(b, 0.5), Vector3(width, a.distance_to(b), width), shade, axis)


func _fissure(top: Vector3, turn: Basis, length: float, width: float) -> void:
	var a := top
	for i in 7:
		var w := turn.x * width * (1.0 - 0.114 * i)
		var shift := _roll.randf_range(-0.04, 0.077)
		var b := a + turn * Vector3(shift, -length / 7.0, 0.0)
		var offset := (b - top).dot(turn.x)
		b += turn.x * (clampf(offset, -0.112, 0.123) - offset)
		_quad(a, b, b + w * 0.8, a + w, VOID_GREY)
		if i == 2 or i == 4:
			var tip := b + turn * Vector3(-0.086, -0.07, 0)
			_triangle(a.lerp(b, 0.85), tip, b, CHAR)
		a = b


func _shoulder(base: Vector3, turn: Basis, id: int) -> void:
	var top := 1.44 + (id % 4) * 0.166
	var sill := base + turn * Vector3(signf(turn.z.x) * 0.067, 1.1, 0.071)
	# A sloping, battered chimney breast. Draw all four faces to a common
	# upper rim, each with a different bite taken out of its limewash.
	var collar := base + Vector3.UP * top
	for i in 4:
		var face := turn * Basis(Vector3.UP, i * HALF_TURN)
		var lower := sill + face.z * 0.49
		var upper := collar + face.z * 0.361
		_surface.set_uv(Vector2(2.0, 0.0))
		_quad(lower - face.x * 0.49, upper - face.x * 0.361, upper + face.x * 0.361,
				lower + face.x * 0.49, 0.418 + 0.043 * ((i + id) % 3))
		_surface.set_uv(Vector2.ZERO)
	_course(base, top, 0.388, 0.082, 1.0, id)
	# Broken damper slide with a bent loop for a handle.
	var latch := collar + turn * Vector3(0, 0.113, 0.387)
	_board(latch, Vector3(0.37, 0.047, 0.08), IRON, turn)
	_board(latch + turn.z * 0.048, Vector3(0.156, 0.014, 0.086), 0.084, turn)
	_handle(latch + turn.z * 0.084, turn, 0.051, 0.014, 7)


func _stove(centre: Vector3, size: Vector3, road: Basis, id: int) -> void:
	for i in 4:
		var turn := road * Basis(Vector3.UP, i * HALF_TURN)
		var reach := size.x * 0.5 if i % 2 == 0 else size.z * 0.5
		var span := size.z if i % 2 == 0 else size.x
		var wall := centre + turn.z * (reach + 0.006)
		_wall(wall, turn, span + 0.012, size.y, 0.39 + 0.05 * ((i + id) % 4),
				2.0, 0.59 if i == 0 else 0.17)
		_fissure(wall + turn * Vector3(0.527, 0.546, 0.006), turn, 0.71, 0.021)
		# Partial projecting footing. More of the brickwork has been pulled
		# out around the fireplaces nearest the trees.
		for j in 6:
			if (j + i * 5 + id) % 5 == 1:
				continue
			var w := span / 6.0
			var at := wall + turn * Vector3((j - 2.5) * w, -0.435, -0.008)
			_brick(at, Vector3(w - 0.008, 0.146, 0.126), turn, 0.091)
		if i == 0 or i == 1:
			var rail := wall + turn * Vector3(0, 0.503, 0.013)
			_board(rail, Vector3(span + 0.031, 0.057, 0.051), 0.217, turn)
			_board(rail - turn.y * 0.051, Vector3(span, 0.034, 0.024), 0.068, turn)
			# The iron corners have left a pale, uneven scar on the plaster.
			for j in 3:
				var patch := wall + turn * Vector3(-span * 0.5 + 0.135, -0.266 + 0.229 * j, 0.004)
				_brick(patch, Vector3(0.208 + 0.104 * (j % 2), 0.097, 0.081), turn, 0.14)


func _firebox(front: Vector3, turn: Basis, id: int) -> void:
	var intact := id == 2 or id == 5
	var sag := -0.117 if id % 2 == 0 else 0.18
	var rim := front + turn * Vector3(-0.066, 0.695, 0.015)
	var threshold := rim - turn.y * 0.37
	_board(threshold, Vector3(0.942, 0.074, 0.15), 0.188, turn)
	# Cool black soot in the throat. This false recess is only used on
	# the seven sealed ovens, never on the one with the real CSG cut-out.
	_face(rim - turn.y * 0.172, turn.x * 0.311, turn.y * 0.174, VOID_GREY)
	for side in [-1, 1]:
		var s := float(side)
		for j in 3:
			var jamb := rim + turn * Vector3(0.375 * s, -0.057 - j * 0.116, 0.016)
			_brick(jamb, Vector3(0.144, 0.112, 0.143), turn, CLAY)
	if intact:
		_face(rim + turn.y * 0.087, turn.x * 0.307, turn.y * 0.089, VOID_GREY)
		_board(rim + turn * Vector3(0, 0.194, 0.012), Vector3(0.883, 0.096, 0.093), 0.145, turn)
		_door(rim + turn * Vector3(0, -0.092, 0.068), turn, true)
	else:
		_arch(rim, turn, id)
		if id == 0 or id == 7:
			# Hanging by a single pin. The fire has pulled the outer edge down.
			var swing := turn * Basis(Vector3.BACK, sag) * Basis(Vector3.UP, -sag * 0.75)
			var pin := rim + turn * Vector3(-0.342, -0.009, 0.098)
			_door(pin + swing * Vector3(0.213, -0.143, 0), swing, false)
		else:
			var rubble := 7 if id == 3 else 4
			for i in rubble:
				var stone := threshold + turn * Vector3(-0.193 + 0.132 * (i % 4),
						0.059 + 0.061 * floorf(i / 4.0), 0.041)
				var axis := turn * Basis(Vector3.BACK, _roll.randf_range(-0.55, 0.55))
				_brick(stone, Vector3(0.153, 0.08, 0.064), axis, 0.083)
	# Small slotted ash vent below the sill.
	var vent := front + turn * Vector3(-0.055, 0.177, 0.075)
	_board(vent, Vector3(0.43, 0.137, 0.044), IRON, turn)
	for slot in 7:
		var p := vent + turn * Vector3(0.048 * (slot - 3), 0, 0.024)
		_face(p, turn.x * 0.012, turn.y * 0.045, VOID_GREY)


func _arch(rim: Vector3, turn: Basis, id: int) -> void:
	for j in 11:
		# Vary the keystone and the shoulder knocked out of the brick arch.
		var a := PI * (j + 0.018) / 11.0
		var b := PI * (j + 0.982) / 11.0
		var left := turn * Vector3(cos(a), 0.69 * sin(a), 0.0)
		var right := turn * Vector3(cos(b), 0.69 * sin(b), 0.0)
		_triangle(rim, rim + left * 0.32, rim + right * 0.32, VOID_GREY)
		var crushed := ((j + id) % 9 == 2) or (id == 3 and j > 6)
		var rise := 0.022 if crushed else _roll.randf_range(0.065, 0.092)
		var inner := 0.235 if crushed else 0.304
		var outer := 0.41 if crushed else (0.471 if j == 5 else 0.449)
		var origin := rim + turn.z * rise
		var low := origin + left * inner
		var high := origin + left * outer
		var next := origin + right * inner
		var last := origin + right * outer
		var shade := _roll.randf_range(0.115, 0.262) if not crushed else 0.054
		var step_back := turn.z * (rise + 0.009)
		_quad(low, high, last, next, shade)
		_quad(low, next, next - step_back, low - step_back, CHAR)
		_quad(high, high - step_back, last - step_back, last, shade * 1.14)
		_quad(low, low - step_back, high - step_back, high, shade * 0.65)
		_quad(next, last, last - step_back, next - step_back, shade * 0.58)


func _door(at: Vector3, turn: Basis, whole: bool) -> void:
	var w := 0.625 if whole else 0.412
	var h := 0.486 if whole else 0.334
	_board(at, Vector3(w, h, 0.036), 0.044, turn)
	for side in [-1, 1]:
		var s := float(side)
		var stile := at + turn * Vector3(s * (0.5 * w - 0.023), 0, 0.022)
		var rail := at + turn * Vector3(0, s * (0.5 * h - 0.025), 0.022)
		_board(stile, Vector3(0.031, h - 0.084, 0.026), 0.105, turn)
		_board(rail, Vector3(w - 0.017, 0.036, 0.024), 0.084, turn)
		if whole or side > 0:
			var pivot := at + turn * Vector3(-w * 0.5, s * (h * 0.5 - 0.073), 0.02)
			_board(pivot, Vector3(0.068, 0.084, 0.053), IRON, turn)
			_board(pivot + turn.x * 0.059, Vector3(0.136, 0.028, 0.036), 0.134, turn)
	var radius := h * 0.31
	for j in 12:
		var angle := TAU * j / 12.0
		var bar := turn * Basis(Vector3.BACK, angle)
		_board(at + bar * Vector3(radius * 0.51, 0, 0.024),
				Vector3(radius * 0.93, 0.011, 0.015), 0.073, bar)
		_board(at + bar * Vector3(radius, 0, 0.027),
				Vector3(0.016, radius * 0.54, 0.021), 0.112, bar)
	_board(at + turn.z * 0.032, Vector3(0.036, 0.036, 0.027), 0.165, turn)
	var latch := at + turn * Vector3(w * 0.5 - 0.061, 0, 0.037)
	_board(latch, Vector3(0.112, 0.037, 0.04), IRON, turn * Basis(Vector3.BACK, 0.13))
	_board(latch + turn.z * 0.03, Vector3(0.035, 0.073, 0.034), 0.163, turn)


func _fallen(at: Vector3, turn: Basis, size: Vector3) -> void:
	var half := size * 0.5
	var top := at + turn.y * half.y
	# Split along the grain. The ragged ends grow directly out of the
	# rectangular charred beam, a few centimetres beyond its cut faces.
	for side in [-1, 1]:
		var s := float(side)
		var end := at + turn.x * (s * (half.x - 0.012))
		for j in 6:
			var width := size.z / 6.0
			var step := turn.z * width
			var base := end + turn.z * (-half.z + j * width)
			var tip := base + turn.x * s * _roll.randf_range(0.048, 0.19)
			tip.y += _roll.randf_range(-0.02, 0.059)
			var a := base + turn.y * half.y
			var b := base - turn.y * (0.51 * half.y)
			var shade := _roll.randf_range(0.029, 0.143)
			_quad(a, a + step, tip + step * 0.71, tip, shade)
			_quad(b, tip, tip + step * 0.71, b + step, 0.032)
			_triangle(a, tip, b, CHAR)
			_triangle(a + step, b + step, tip + step * 0.71, shade * 0.34)
		# Dull ash caught inside the broken longitudinal cracks.
		var edge := top + turn.z * (half.z * s)
		for j in 6:
			var pos := edge + turn.x * (-half.x + (0.5 + j) * size.x / 6.0)
			var splinter := turn * Basis(Vector3.RIGHT, -s * _roll.randf_range(0.13, 0.73))
			_board(pos, Vector3(size.x * 0.164, 0.023, 0.033),
					_roll.randf_range(0.021, 0.079), splinter)
	# A remnant of a roof batten with one iron nail bent back over it.
	var x := _roll.randf_range(-0.71, 0.69) * half.x
	var wood := top + turn * Vector3(x, 0.017, 0)
	var skew := turn * Basis(Vector3.UP, _roll.randf_range(-0.27, 0.27))
	_board(wood, Vector3(0.146, 0.038, 0.349), 0.059, skew)
	for side in [-1, 1]:
		var foot := wood + skew * Vector3(-0.023, 0.016, 0.054 * float(side))
		var bent := foot + skew * Vector3(0.013, 0.048, 0)
		var head := bent + skew * Vector3(0.047, 0.014, 0)
		_strut(foot, bent, 0.009, IRON)
		_strut(bent, head, 0.009, IRON)
		_board(head, Vector3(0.013, 0.024, 0.021), 0.148, skew)


func _footing(side: float, id: int) -> void:
	# Two short returns of the bottom course at the back corner, under
	# a torn sill. These stay at ankle level, behind the masonry.
	var corner := Vector3(side * 2.233, 0.04, -1.846)
	for i in 2:
		var turn := Basis(Vector3.UP, -HALF_TURN if i == 0 else (PI if side > 0 else 0.0))
		var length := 1.07 + (id + i) % 3 * 0.281
		for j in 6:
			if j > 1 and (j + i + id) % 4 == 2:
				continue
			var offset := 0.14 if i == 1 else 0.0
			var stone := corner + turn.x * ((j + 0.5) * length / 6.0 + offset)
			var block := Vector3(length / 6.0 - 0.012, _roll.randf_range(0.049, 0.07), 0.235)
			_brick(stone + Vector3.UP * 0.023, block, turn, 0.125)
		var sill := corner + turn * Vector3(length * 0.364, 0.07, 0)
		_board(sill, Vector3(length * 0.81, 0.053, 0.17), 0.032, turn)
