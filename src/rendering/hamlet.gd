extends RefCounted
## Set dressing only. Keep the existing collision, sound walls, cover and
## interaction rays. Batch by place, not by component, so the far end of
## a street and the inside of a house can drop out of view independently.

const Studies := preload("res://src/rendering/study_props.gd")
const Household := preload("res://src/rendering/household82.gd")
const TIMBER := 0.095
const EDGE := 0.17
const IRON := 0.032
const LINEN := 0.34
const CHAR := 0.016
const FLUE := Vector3(1.95, 4.65, 7.07)
const WINDOW_TOY := Vector3(2.684, 1.178, 0.981)
static var _cache: Dictionary = {}
var _surface: SurfaceTool


func attach(root: Node3D, act: int) -> void:
	match act:
		0:
			_place(root, "InsideIzba", Vector3(0, 0, 6), 19.0, _room)
			Household.new().place(root,"Household",Vector3(0,0,6))
			_place(root, "Supper", Vector3(-1.7, 0.75, 7.2), 12.0, _supper)
			var linen := preload("res://src/rendering/linen.gd").new()
			linen.name = "Linen"
			root.add_child(linen)
			if Studies.place(root, "lantern", Vector3(-1.4, 1.2 - Studies.LANTERN_CENTRE, 7.2), -0.29) == null:
				_place(root, "StockLamp", Vector3(-1.4, 1.2, 7.2), 16.0, _stock_lamp)
			Studies.place(root, "bottle", Vector3(-0.106, 1.6, 3.86), 0.12)
			Studies.place(root, "bowl", Vector3(-0.313, 1.6, 3.864))
			Studies.rest(root, "iron", Vector3(-1.628, 1.2, 3.799), -0.19)
			var bobbin := Vector3(-1.345, 1.2, 3.807)
			if Studies.rest(root, "spool", bobbin, 0.0):
				_place(root, "Mending", bobbin, 9.0, _mending)
			_place(root, "IzbaWoodwork", Vector3(0, 0, 6), 50.0, _cabin)
			_place(root, "Neighbour", Vector3(-9, 0, 8), 50.0, _neighbour)
			_place(root, "BarnTimber", Vector3(12, 0, -4), 68.0, _barn)
		1:
			_place(root, "Hearths", Vector3(0, 0, -30), 46.0, _hearths)
			Household.new().place(root,"BrokenPots")
			_place(root, "CampDishes", Vector3(-6.66, 0, -97.28), 28.0, _camp_dishes)
			Studies.place(root, "mug", Vector3(-6.629, 0.656, -96.587), -0.22, 1.32)
			var luggage := Vector3(5.346, 0.04, -25.605)
			if Studies.rest(root, "case", luggage, -1.31):
				_place(root, "Cinders", luggage, 15.0, _cinders)
			Studies.rest(root, "shoe", Vector3(5.135, 0.04, -25.142), -0.37)
		2:
			_place(root, "Bunks", Vector3(0, 0, 8), 20.0, _shelter)
			Household.new().place(root,"ForestShelf",Vector3(0,0,8))
			Studies.place(root, "messkit", Vector3(-1.702, 0.5575, 10.321), 1.82)
			Studies.place(root, "can", Vector3(-1.913, 0, 6.884), 0.55)
			var optics := Vector3(0.937, 0.78, 9.222)
			if Studies.rest(root, "glasses", optics, -0.2):
				_place(root, "NeckStrap", optics, 10.0, _neck_strap)
			Studies.rest(root, "flask", Vector3(1.222, 0.78, 9.126), -0.28)
			_place(root, "VillageStreet", Vector3(0, 0, -70), 54.0, _street)


## A loose end leads from the spindle, between two buttons and over the
## front edge of the sill. The camera can approach from the room or outside.
func _mending() -> void:
	var path := PackedVector3Array([
		Vector3(0.015, 0.035, 0.005), Vector3(0.025, 0.018, 0.02),
		Vector3(0.036, 0.004, 0.032), Vector3(0.038, 0.0014, 0.04),
		Vector3(0.029, 0.0014, 0.051), Vector3(0.012, 0.0014, 0.052),
		Vector3(-0.019, 0.0014, 0.045), Vector3(-0.047, 0.0014, 0.048),
		Vector3(-0.061, 0.0014, 0.059), Vector3(-0.059, 0.0014, 0.069),
		Vector3(-0.044, 0.0014, 0.077), Vector3(-0.03, 0.0014, 0.087),
		Vector3(-0.022, 0.0014, 0.105), Vector3(-0.023, 0.0014, 0.129),
		Vector3(-0.023, -0.003, 0.131), Vector3(-0.024, -0.058, 0.131),
		Vector3(-0.016, -0.098, 0.137), Vector3(-0.018, -0.11, 0.139)])
	for i in path.size() - 1:
		var a := path[i]
		# Follow the arc of the loose strand, pinning it to the wood
		# until it goes over the edge rather than cutting through the sill.
		for j in range(1, 5):
			var b := path[i].cubic_interpolate(path[i + 1], path[maxi(0, i - 1)],
					path[mini(i + 2, path.size() - 1)], float(j) * 0.25)
			if i < 13:
				b.y = maxf(0.0014, b.y)
			var turn := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
			_board((a + b) * 0.5, Vector3(0.0011, a.distance_to(b) + 0.00023, 0.0011), 0.54, turn)
			a = b
	for at in [Vector3(-0.036, 0, 0.061), Vector3(0.011, 0, 0.08)]:
		_turn_profile(at, PackedVector2Array([Vector2(0.009, 0), Vector2(0.01, 0.002),
				Vector2(0.009, 0.003), Vector2(0.007, 0.003), Vector2(0.006, 0.002),
				Vector2(0.0, 0.002)]), PackedFloat32Array([0.58, 1, 0.8, 0.68, 0.9]), 1.0, 0.36)
		for pin in [-1, 1]:
			_board(at + Vector3(0.002 * pin, 0.002, 0), Vector3(0.0019, 0.0005, 0.0019), IRON)


func _cinders() -> void:
	# Charred splinters lie on the exposed ash, clear of the brass handle.
	for i in 32:
		var a := float(i) * 2.4
		var at := Vector3(cos(a) * (0.28 + 0.041 * (i % 5)), 0, sin(a) * (0.39 + 0.084 * (i % 3)))
		if at.x < -0.11 and at.z > 0.32:
			continue
		var h := 0.002 + 0.002 * (i % 4)
		_board(at + Vector3.UP * h * 0.5, Vector3(0.009 + 0.013 * (i % 5), h, 0.009),
				CHAR + (i % 3) * 0.014, Basis(Vector3.UP, a * 0.38))


func _neck_strap() -> void:
	# Both tips go through the two brass eyes. Keep the loop behind the
	# instrument, away from the sample pass and the stack to the right.
	var turn := Basis(Vector3.UP, -0.2)
	var half := PackedVector3Array([
		Vector3(0.079, 0.032, -0.01), Vector3(0.086, 0.032, -0.01),
		Vector3(0.098, 0.011, -0.012), Vector3(0.106, 0.002, -0.018),
		Vector3(0.119, 0.002, -0.038), Vector3(0.123, 0.002, -0.068),
		Vector3(0.116, 0.002, -0.103), Vector3(0.102, 0.002, -0.124),
		Vector3(0.079, 0.002, -0.139), Vector3(0.044, 0.002, -0.142),
		Vector3(0, 0.002, -0.137)])
	for side in [-1.0, 1.0]:
		var mirror := Vector3(side, 1, 1)
		for i in half.size() - 1:
			var a := turn * (half[i] * mirror)
			var b := turn * (half[i + 1] * mirror)
			var along := a.direction_to(b)
			var across := along.cross(Vector3.UP).normalized()
			var axes := Basis(across, along.cross(across), along)
			var width := 0.009 if i < 3 else 0.016
			_board((a + b) * 0.5, Vector3(width, 0.0023, a.distance_to(b) + 0.003), 0.089, axes)
			if i == 3:
				_board((a + b) * 0.5, Vector3(width + 0.002, 0.003, 0.008), 0.284, axes)


func _place(root: Node3D, label: String, origin: Vector3, distance: float, make: Callable) -> void:
	if not _cache.has(label):
		_surface = SurfaceTool.new()
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.92
		if label == "NeckStrap" or label == "Mending":
			# Retain a trace of reflected light on leather and thread.
			mat.emission_enabled = true
			mat.emission = Color(0.115, 0.115, 0.115)
		_surface.set_material(mat)
		make.call()
		_surface.index()
		_cache[label] = _surface.commit()
		_surface = null
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.position = origin
	piece.mesh = _cache[label]
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	piece.visibility_range_end = distance
	piece.visibility_range_end_margin = 3.0
	root.add_child(piece)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: float) -> void:
	_surface.set_normal((c - a).cross(b - a).normalized())
	_surface.set_color(Color(tone, tone, tone))
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)
	_surface.add_vertex(a)
	_surface.add_vertex(c)
	_surface.add_vertex(d)


func _triangle(a: Vector3, b: Vector3, c: Vector3, tone: float) -> void:
	_surface.set_normal((c - a).cross(b - a).normalized())
	_surface.set_color(Color(tone, tone, tone))
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)


func _face(p: Vector3, u: Vector3, v: Vector3, tone: float) -> void:
	_quad(p - u - v, p - u + v, p + u + v, p + u - v, tone)


func _board(p: Vector3, size: Vector3, tone: float, basis := Basis.IDENTITY) -> void:
	var x := basis.x * (size.x * 0.5)
	var y := basis.y * (size.y * 0.5)
	var z := basis.z * (size.z * 0.5)
	_face(p + x, y, z, tone * 0.88)
	_face(p - x, z, y, tone * 0.88)
	_face(p + y, z, x, tone)
	_face(p - y, x, z, tone * 0.64)
	_face(p + z, x, y, tone)
	_face(p - z, y, x, tone)


## Lathe the sides, rim and inside of a vessel from a hand-drawn profile.
func _vessel(at: Vector3, scale_factor: float, tone: float) -> void:
	var profile := PackedVector2Array([Vector2(0.062, 0), Vector2(0.115, 0.11),
			Vector2(0.116, 0.15), Vector2(0.081, 0.21), Vector2(0.088, 0.22),
			Vector2(0.086, 0.23), Vector2(0.071, 0.23), Vector2(0.054, 0.04)])
	var shades := PackedFloat32Array([0.85, 1.0, 0.92, 0.65, 1.28, 1.08, 0.28])
	_turn_profile(at, profile, shades, scale_factor, tone)
	_board(at + Vector3.UP * 0.037 * scale_factor, Vector3(0.109, 0.01, 0.109) * scale_factor, CHAR)


func _turn_profile(at: Vector3, profile: PackedVector2Array, shades: PackedFloat32Array,
		scale_factor: float, tone: float, turn := Basis.IDENTITY) -> void:
	for i in 14:
		var a := turn * Vector3.RIGHT.rotated(Vector3.DOWN, TAU * i / 14.0)
		var b := turn * Vector3.RIGHT.rotated(Vector3.DOWN, TAU * (i + 1) / 14.0)
		for j in profile.size() - 1:
			var r := profile[j] * scale_factor
			var s := profile[j + 1] * scale_factor
			var p := at + turn.y * r.y
			var q := at + turn.y * s.y
			_quad(p + a * r.x, p + b * r.x, q + b * s.x, q + a * s.x, tone * shades[j])


## Open wire guards around the existing point light. No glass pass or
## additional light. The tank hangs above the two pickups on the table.
func _lamp(at: Vector3) -> void:
	# Tin reflector on the suspension rod just above the wire bail.
	_turn_profile(at, PackedVector2Array([Vector2(0.004, 0.255), Vector2(0.032, 0.25),
			Vector2(0.108, 0.227), Vector2(0.11, 0.222)]),
			PackedFloat32Array([0.75, 1, 0.35]), 1.0, EDGE)
	_board(at + Vector3.UP * 0.772, Vector3(0.009, 1.14, 0.009), IRON)


func _stock_lamp() -> void:
	var at := Vector3.ZERO
	_turn_profile(at, PackedVector2Array([Vector2(0.003, -0.162), Vector2(0.081, -0.162),
			Vector2(0.091, -0.149), Vector2(0.083, -0.111), Vector2(0.044, -0.087),
			Vector2(0.039, -0.061), Vector2(0.015, -0.061), Vector2(0.006, -0.025)]),
			PackedFloat32Array([0.45, 1.2, 0.62, 1.0, 0.55, 1.18, 3.5]), 1.0, 0.105)
	_turn_profile(at, PackedVector2Array([Vector2(0.043, 0.074), Vector2(0.137, 0.093),
			Vector2(0.136, 0.108), Vector2(0.053, 0.16), Vector2(0.04, 0.208),
			Vector2(0.006, 0.208)]), PackedFloat32Array([1.7, 0.72, 0.51, 0.28, 0.7]), 1.0, 0.15)
	for i in 4:
		var turn := Basis(Vector3.UP, PI * (0.25 + 0.5 * i))
		_board(at + turn * Vector3(0.081, -0.018, 0), Vector3(0.009, 0.239, 0.009), IRON, turn)


## A folded length of homespun. The two woven bands follow the folds.
func _linen(at: Vector3, width: float, length: float, tilt := 0.0,
		turn := Basis.IDENTITY, overhang := 0.0) -> void:
	var depths := PackedFloat32Array([0.0, 0.018, 0.007, 0.036, 0.023, 0.006, 0.032, 0.012, 0.0])
	var hems := PackedFloat32Array([0, 0.78, 0.83, 0.86, 0.89, 1])
	for i in depths.size() - 1:
		var a := at + turn * Vector3(width * (i / 8.0 - 0.5), 0, depths[i])
		var b := at + turn * Vector3(width * ((i + 1) / 8.0 - 0.5), 0, depths[i + 1])
		if overhang > 0.0:
			_quad(b, a, a - turn.z * (depths[i] + overhang),
					b - turn.z * (depths[i + 1] + overhang), LINEN)
		var u := turn * Vector3(tilt, -length - depths[i] * 0.46, 0.013)
		var v := turn * Vector3(tilt, -length - depths[i + 1] * 0.46, 0.013)
		for j in hems.size() - 1:
			var tone := TIMBER if j == 1 or j == 3 else LINEN
			_quad(a + u * hems[j], b + v * hems[j], b + v * hems[j + 1], a + u * hems[j + 1], tone)


## The loaf model stops 10 mm above the tabletop. A worn board closes
## that gap without changing the pickup transform, even after it is taken.
func _supper() -> void:
	var turn := Basis(Vector3.UP, 0.1)
	_board(Vector3.UP * 0.005, Vector3(0.27, 0.01, 0.173), 0.096, turn)
	_board(turn * Vector3(0.157, 0.0045, 0), Vector3(0.057, 0.009, 0.052), 0.093, turn)
	var rng := RandomNumberGenerator.new()
	rng.seed = 285
	for i in 28:
		var at := turn * Vector3(rng.randf_range(-0.115, 0.12), 0.0102, rng.randf_range(-0.071, 0.07))
		var cut := turn * Basis(Vector3.UP, rng.randf_range(-0.42, 0.32))
		_face(at, cut.x * 0.00042, cut.z * rng.randf_range(0.004, 0.017), 0.054)
	for i in 14:
		var at := turn * Vector3(rng.randf_range(-0.114, 0.116), 0.0116, rng.randf_range(-0.079, -0.058))
		_board(at, Vector3(rng.randf_range(0.002, 0.007), 0.003, 0.004),
				rng.randf_range(0.16, 0.38), Basis(Vector3.UP, i * 0.6))
	# A bent teaspoon beside the mug.
	var tip := Vector3(-0.148, 0.001, -0.145)
	var spoon := Basis(Vector3.UP, 1.18)
	_turn_profile(tip, PackedVector2Array([Vector2(0.003, 0), Vector2(0.016, 0.006),
			Vector2(0.015, 0.007), Vector2(0.007, 0.002), Vector2(0.0, 0.002)]),
			PackedFloat32Array([0.19, 0.57, 0.32, 0.23]), 1.0, 0.45,
			Basis(spoon.x * 1.51, spoon.y, spoon.z))
	_board(tip + spoon * Vector3(-0.073, 0.004, 0), Vector3(0.105, 0.002, 0.008), 0.19,
			spoon * Basis(Vector3.BACK, 0.039))
	_board(tip + spoon * Vector3(-0.129, 0.002, 0), Vector3(0.021, 0.002, 0.012), 0.12, spoon)


func _room() -> void:
	for z in [-1.6, -0.2, 1.2]:
		_board(Vector3(0, 2.615, z), Vector3(5.6, 0.17, 0.157), TIMBER)
	_lamp(Vector3(-1.4, 1.2, 1.2))
	# Leave the hatch and the view from below clear.
	for i in 20:
		var z := -2.185 + 0.23 * i
		var tone := 0.081 + float((i * 13) % 7) * 0.007
		if i >= 5 and i < 10:
			_floorboard(-2.8, -1.08, z, tone)
			_floorboard(-0.12, 2.8, z, tone)
		else:
			_floorboard(-2.8, 2.8, z, tone)
	# Inside window casings, the table cupboard and a hanging towel.
	_window(Vector3(-1.5, 1.5, -2.3), 0.0, false)
	_window(Vector3(-2.8, 1.5, 0), PI * 0.5, false)
	_window_cloth(Vector3(-1.5, 1.5, -2.3), Basis.IDENTITY)
	_window_cloth(Vector3(-2.8, 1.5, 0), Basis(Vector3.UP, PI * 0.5))
	# At the left jamb, just clear of the line to the far farm.
	_toy_horse(Vector3(-2.639, 1.203, 0.31), Basis(Vector3.UP, PI * 0.34))
	# The floorboards stop at the edge of five courses. Close the exposed
	# strips of soil around the lid, with the cellar sight line above them.
	for side in [-1, 1]:
		_board(Vector3(-0.6 + side * 0.465, 0.01, -0.6), Vector3(0.03, 0.021, 0.9), EDGE)
	_board(Vector3(-0.6, 0.01, -1.1), Vector3(0.96, 0.021, 0.1), TIMBER)
	_board(Vector3(-0.6, 0.01, -0.075), Vector3(0.96, 0.021, 0.15), TIMBER)
	# Worn door sill and skirting on either side of the door swing.
	_board(Vector3(-1.0, 0.066, -2.278), Vector3(3.6, 0.121, 0.044), TIMBER)
	_board(Vector3(-2.778, 0.066, 0.0), Vector3(0.044, 0.121, 4.6), TIMBER)
	_board(Vector3(-1.4, 0.71, 0.84), Vector3(1.26, 0.077, 0.07), EDGE)
	for i in 6:
		_board(Vector3(-1.895 + 0.198 * i, 0.354, 0.837),
				Vector3(0.188, 0.605, 0.039), TIMBER + float(i % 3) * 0.012)
	for x in [-1.52, -1.28]:
		_board(Vector3(x, 0.53, 0.8), Vector3(0.108, 0.03, 0.05), IRON)
	_board(Vector3(-0.795, 0.42, 1.2), Vector3(0.06, 0.054, 0.59), EDGE)
	# Shelf with bowls on the wall beside the front window, not in its opening.
	_board(Vector3(-0.15, 1.57, -2.155), Vector3(1.38, 0.06, 0.29), EDGE)
	for x in [-0.69, 0.39]:
		_board(Vector3(x, 1.44, -2.18), Vector3(0.056, 0.28, 0.046), TIMBER, Basis(Vector3.RIGHT, 0.8))
	_vessel(Vector3(-0.58, 1.6, -2.16), 1.0, 0.17)
	if Studies.load_mesh("bowl") == null:
		_vessel(Vector3(-0.29, 1.6, -2.13), 0.69, 0.27)
	if Studies.load_mesh("bottle") == null:
		_vessel(Vector3(-0.106, 1.6, -2.14), 0.53, 0.27)
	_linen(Vector3(0.215, 1.597, -2.005), 0.31, 0.635, 0.018)
	# Flue above the stove, dark opening, cast rim and ash drawer.
	_board(Vector3(1.95, 2.18, 1.07), Vector3(0.62, 1.09, 0.58), 0.26)
	_board(Vector3(1.9, 1.766, 1.0), Vector3(1.46, 0.082, 1.46), 0.27)
	# The arched mouth and its projecting shelf belong to Household.
	_board(Vector3(1.184, 0.44, 1.01), Vector3(0.04, 0.21, 0.48), IRON)
	_board(Vector3(1.15, 0.48, 1.01), Vector3(0.045, 0.04, 0.16), EDGE)
	_vessel(Vector3(1.507, 1.807, 0.586), 1.25, 0.11)
	# The top of the door is above the swing of its leaf.
	_board(Vector3(1.5, 2.155, -2.266), Vector3(1.56, 0.16, 0.105), TIMBER)
	for x in [0.83, 2.17]:
		_board(Vector3(x, 1.035, -2.271), Vector3(0.116, 2.07, 0.085), EDGE)


## Sill and rod. The tied linen has its own moving surface.
func _window_cloth(at: Vector3, turn: Basis) -> void:
	_board(at + turn * Vector3(0, -0.333, 0.073), Vector3(1.19, 0.066, 0.326), EDGE, turn)
	_board(at + turn * Vector3(0, 0.455, 0.109), Vector3(1.46, 0.029, 0.033), TIMBER, turn)


## Carved pull toy. A child's possession, deliberately outside the pickup tint.
func _toy_horse(at: Vector3, turn: Basis) -> void:
	var wood := 0.153
	_board(at + turn.y * 0.041, Vector3(0.298, 0.022, 0.094), TIMBER, turn)
	for side in [-1, 1]:
		var x := 0.084 * float(side)
		_board(at + turn * Vector3(x, 0.094, 0), Vector3(0.04, 0.105, 0.038), wood, turn * Basis(Vector3.BACK, x))
		for z in [-0.052, 0.052]:
			var hub := at + turn * Vector3(x, 0.031, z)
			for i in 10:
				var rot := turn * Basis(Vector3.BACK, i * TAU / 10.0)
				_board(hub + rot.x * 0.021, Vector3(0.017, 0.016, 0.014), EDGE, rot)
	_board(at + turn.y * 0.157, Vector3(0.236, 0.08, 0.065), wood, turn)
	_board(at + turn * Vector3(0.081, 0.223, 0), Vector3(0.063, 0.135, 0.055), wood, turn * Basis(Vector3.BACK, -0.26))
	_board(at + turn * Vector3(0.129, 0.27, 0), Vector3(0.111, 0.051, 0.05), wood, turn * Basis(Vector3.BACK, -0.41))
	_board(at + turn * Vector3(0.079, 0.297, 0), Vector3(0.02, 0.04, 0.041), EDGE, turn * Basis(Vector3.BACK, 0.38))
	_board(at + turn * Vector3(-0.134, 0.139, 0), Vector3(0.028, 0.108, 0.035), IRON, turn * Basis(Vector3.BACK, -0.48))
	for side in [-1, 1]:
		_board(at + turn * Vector3(0.119, 0.28, 0.026 * side), Vector3(0.011, 0.011, 0.004), IRON, turn)
		_board(at + turn * Vector3(-0.025, 0.155, 0.034 * side), Vector3(0.108, 0.083, 0.004), TIMBER, turn)
	_board(at + turn * Vector3(-0.025, 0.2, 0), Vector3(0.113, 0.009, 0.074), TIMBER, turn)
	_board(at + turn * Vector3(0.152, 0.261, 0), Vector3(0.012, 0.054, 0.055), IRON, turn * Basis(Vector3.BACK, -0.41))


func _floorboard(left: float, right: float, z: float, tone: float) -> void:
	_board(Vector3((left + right) * 0.5, 0.002, z), Vector3(right - left, 0.01, 0.225), tone)
	for x in [left + 0.085, right - 0.085]:
		_face(Vector3(x, 0.008, z), Vector3.BACK * 0.012, Vector3.RIGHT * 0.009, IRON)


## The two real openings of the playable house get only an outer casing.
## On closed houses a dark recess, muntins and folded shutters break up
## the facades without suggesting an entrance.
func _window(at: Vector3, yaw: float, closed: bool, glass := CHAR) -> void:
	var turn := Basis(Vector3.UP, yaw)
	for side in [-1.0, 1.0]:
		var sign_x := float(side)
		_board(at + turn * Vector3(sign_x * 0.455, 0, 0.033), Vector3(0.103, 0.8, 0.081), EDGE, turn)
		_board(at + turn * Vector3(0, sign_x * 0.35, 0.046), Vector3(1.14, 0.092, 0.131), EDGE, turn)
	if not closed:
		return
	_board(at + turn.z * 0.012, Vector3(0.813, 0.615, 0.041), glass, turn)
	_board(at + turn.z * 0.044, Vector3(0.032, 0.632, 0.032), TIMBER, turn)
	_board(at + turn * Vector3(0, 0.06, 0.041), Vector3(0.85, 0.032, 0.032), TIMBER, turn)
	for side in [-1.0, 1.0]:
		var centre := at + turn * Vector3(float(side) * 0.714, 0, 0.043)
		for j in 3:
			_board(centre + turn.x * (0.127 * (j - 1)), Vector3(0.121, 0.715, 0.048), TIMBER + 0.011 * j, turn)
		for y in [-0.216, 0.216]:
			_board(centre + turn * Vector3(0, y, 0.028), Vector3(0.388, 0.058, 0.036), IRON, turn)


func _gable(half_width: float, half_depth: float, base: float, rise: float, inset := 0.0) -> void:
	var pitch := atan2(rise, half_width)
	var length := Vector2(half_width, rise).length()
	_board(Vector3(0, base + rise, 0), Vector3(0.16, 0.13, half_depth * 2.0 + 0.34), EDGE)
	for side in [-1.0, 1.0]:
		var s := float(side)
		_board(Vector3(s * half_width, base, 0), Vector3(0.13, 0.17, half_depth * 2.0), TIMBER)
		for z in [-half_depth, half_depth]:
			_board(Vector3(s * half_width * 0.5, base + rise * 0.5, z),
					Vector3(length + 0.31, 0.15, 0.12), EDGE, Basis(Vector3.BACK, -s * pitch))
		# A slatted loft vent recessed behind the bargeboards. On the
		# barn the planked gable end sits further back under the eaves.
		var turn := Basis(Vector3.UP, PI if s < 0.0 else 0.0)
		var mid := Vector3(0, base + rise * 0.43, s * (half_depth - inset))
		_board(mid, Vector3(0.616, 0.422, 0.043), CHAR, turn)
		for i in 4:
			_board(mid + turn * Vector3(0, 0.147 - 0.097 * i, 0.059),
					Vector3(0.573, 0.089, 0.024), TIMBER, turn * Basis(Vector3.RIGHT, -0.72))
		for edge in [-1.0, 1.0]:
			var e := float(edge)
			_board(mid + turn * Vector3(e * 0.323, 0, 0.041), Vector3(0.076, 0.47, 0.109), EDGE, turn)
			_board(mid + turn * Vector3(0, e * 0.232, 0.057), Vector3(0.785, 0.064, 0.144), EDGE, turn)
			_board(mid + turn * Vector3(e * half_width * 0.525, -rise * 0.157, 0.027),
					Vector3(half_width * 0.52, 0.101, 0.09), TIMBER, turn * Basis(Vector3.BACK, -e * pitch))


func _chimney(at: Vector3, top: float) -> void:
	_board(at + Vector3.UP * ((top + 2.8) * 0.5), Vector3(0.48, top - 2.8, 0.47), 0.146)
	_board(at + Vector3.UP * (top - 0.11), Vector3(0.582, 0.124, 0.546), 0.173)
	_board(at + Vector3.UP * top, Vector3(0.327, 0.02, 0.33), CHAR)


func _cabin() -> void:
	_window(Vector3(-1.5, 1.5, -2.5), PI, false)
	_window(Vector3(-3.0, 1.5, 0), -PI * 0.5, false)
	_gable(3.4, 2.7, 2.8, 1.7)
	_chimney(Vector3(FLUE.x, 0, FLUE.z - 6.0), FLUE.y)
	for side in [-1.0, 1.0]:
		for z in [-2.5, 2.5]:
			for i in 12:
				var p := Vector3(2.94 * float(side), 0.116 + i * 0.23, z)
				var dims := Vector3(0.47, 0.21, 0.2) if i % 2 == 0 else Vector3(0.2, 0.21, 0.49)
				_board(p, dims, 0.083 + 0.013 * float(i % 3))
	_board(Vector3(1.5, 2.128, -2.54), Vector3(1.67, 0.21, 0.19), TIMBER)
	for x in [0.81, 2.19]:
		_board(Vector3(x, 1.01, -2.532), Vector3(0.14, 2.02, 0.151), EDGE)
	# A broken wheel leaned against the blank side of the house.
	_wheel(Vector3(3.158, 0.515, 0.37), -0.164)


func _wheel(centre: Vector3, lean: float) -> void:
	var axis := Basis(Vector3.BACK, lean)
	_board(centre, Vector3(0.212, 0.16, 0.16), TIMBER, axis)
	for i in 24:
		var rot := axis * Basis(Vector3.RIGHT, TAU * i / 24.0)
		_board(centre + rot.y * 0.482, Vector3(0.067, 0.064, 0.132), TIMBER, rot)
		_board(centre + rot.y * 0.517, Vector3(0.069, 0.014, 0.137), IRON, rot)
		if i % 2 == 0 and i != 4:
			_board(centre + rot.y * 0.263, Vector3(0.034, 0.392, 0.032), EDGE, rot)


func _neighbour() -> void:
	_gable(2.9, 2.45, 2.8, 1.5)
	_chimney(Vector3(-1.2, 0, 0.49), 4.52)
	_window(Vector3(-1.13, 1.47, -2.25), PI, true)
	_window(Vector3(1.13, 1.47, -2.25), PI, true)
	_window(Vector3(2.5, 1.47, -0.42), PI * 0.5, true)
	_wheel(Vector3(2.65, 0.515, 1.31), 0.14)


func _barn() -> void:
	_gable(3.31, 2.81, 3.49, 1.28, 0.31)
	var pitch := atan2(1.28, 3.31)
	var length := Vector2(3.31, 1.28).length()
	for side in [-1.0, 1.0]:
		var s := float(side)
		for i in 19:
			_board(Vector3(s * 1.655, 4.13, (i - 9) * 0.296),
					Vector3(length, 0.095, 0.29), 0.052 + float(i % 4) * 0.006, Basis(Vector3.BACK, -s * pitch))
		# Flush boards close the triangle above the existing wall.
		for i in 21:
			var x := (i - 10) * 0.284
			var h := 1.27 * (1.0 - absf(x) / 3.31)
			_board(Vector3(x, 3.5 + h * 0.5, 2.47 * s), Vector3(0.278, h, 0.056), TIMBER)
		_board(Vector3(-3.02, 1.25, 1.498 * s), Vector3(0.16, 2.5, 0.17), EDGE)
		# Folded-back remnants of the gate. The missing planks on the
		# outer edges expose the ends of the braces.
		for i in 5:
			var wear := 0.045 * float((i * 3) % 4) + (0.32 if i == 4 and s > 0 else 0.0)
			_board(Vector3(-3.041, 1.24 + wear * 0.5, s * (1.667 + 0.18 * i)),
					Vector3(0.072, 2.364 - wear, 0.172), TIMBER + float(i % 3) * 0.018)
		_board(Vector3(-3.096, 1.24, s * 2.04), Vector3(0.062, 1.78, 0.115),
				EDGE, Basis(Vector3.RIGHT, 0.473 * s))
		for y in [0.418, 2.062]:
			_board(Vector3(-3.104, y, 2.02 * s), Vector3(0.079, 0.119, 1.08), EDGE)
			_board(Vector3(-3.146, y, 1.786 * s), Vector3(0.024, 0.068, 0.637), IRON)
	_board(Vector3(-3.032, 2.554, 0), Vector3(0.19, 0.19, 3.31), TIMBER)
	# Edge cleats and strap hinges on the supply chest. The lid stays
	# flush under the bandage instead of burying the pickup.
	for x in [-1.35, -0.65]:
		_board(Vector3(x, 0.4, 1.184), Vector3(0.085, 0.79, 0.049), EDGE)
		_board(Vector3(x, 0.789, 1.6), Vector3(0.059, 0.04, 0.8), IRON)
	for y in [0.09, 0.71]:
		_board(Vector3(-1, y, 1.184), Vector3(0.801, 0.072, 0.064), TIMBER)
		_board(Vector3(-1.416, y, 1.6), Vector3(0.045, 0.072, 0.819), TIMBER)


## The road looks west at this gable. The surviving stove and chimney
## already stand inside its footprint. Everything here is non-colliding.
func remembered_house() -> Node3D:
	var ghost := Node3D.new()
	ghost.name = "RememberedHouse"
	_place(ghost, "BeforeTheFire", Vector3.ZERO, 28.0, _before_the_fire)
	return ghost


func _before_the_fire() -> void:
	var east := Basis(Vector3.UP, PI * 0.5)
	# Stagger the corner joints, with dark chinking behind the log courses.
	_board(Vector3(0, 1.30, 0), Vector3(4.87, 2.60, 3.87), 0.043)
	for row in 13:
		var y := 0.10 + row * 0.20
		var grain := 0.22 + 0.052 * sin(row * 2.7)
		for side in [-1.0, 1.0]:
			var s := float(side)
			_board(Vector3(s * 2.45, y, 0), Vector3(0.13, 0.189, 4.17 if row % 2 else 4.03), grain)
			_board(Vector3(0, y, s * 1.93), Vector3(5.04 if row % 2 else 5.26, 0.19, 0.14), grain)
	# The ridge runs east-west. Complete the old roof around the real flue.
	var slope := atan2(1.50, 2.22)
	for side in [-1.0, 1.0]:
		var s := float(side)
		for i in 8:
			_board(Vector3(s * 2.47, 2.695 + 0.19 * i, 0),
					Vector3(0.09, 0.186, (7.5 - i) * 0.55), 0.18 + (i % 3) * 0.025)
		var tilt := Basis(Vector3.RIGHT, s * slope)
		for j in 22:
			_board(Vector3((j - 10.5) * 0.254, 3.35, s * 1.11), Vector3(0.255, 0.115, 2.78),
					0.093 + 0.027 * cos(j * 2.1), tilt)
		for x in [-2.81, 2.81]:
			_board(Vector3(x, 3.32, s * 1.11), Vector3(0.105, 0.18, 2.89), 0.34, tilt)
		_board(Vector3(0, 2.51, s * 2.19), Vector3(5.69, 0.14, 0.12), EDGE)
	_board(Vector3(0, 4.105, 0), Vector3(5.81, 0.122, 0.206), EDGE)
	_board(Vector3(2.543, 3.09, 0), Vector3(0.045, 0.417, 0.46), CHAR)
	for i in 4:
		_board(Vector3(2.57, 2.933 + 0.10 * i, 0), Vector3(0.061, 0.063, 0.52), EDGE)
	# The toy in the first room is repeated here, at the child's eye level.
	for z in [-0.96, 0.96]:
		var pane := Vector3(2.535, 1.48, z)
		_window(pane, PI * 0.5, true, 0.98 if z > 0 else 0.61)
		_board(pane + Vector3(0.09, -0.34, 0), Vector3(0.29, 0.074, 1.24), 0.39)
		_board(pane + Vector3(0.06, 0.445, 0), Vector3(0.157, 0.094, 1.28), 0.37)
		# Scalloped timber edging and a pair of notched sill brackets.
		for i in 12:
			var top := pane + Vector3(0.126, 0.404, (i - 5.5) * 0.099)
			_triangle(top - east.x * 0.045, top + east.x * 0.045, top - Vector3.UP * 0.075, 0.42)
		for side in [-1, 1]:
			var bracket := pane + Vector3(0.07, -0.452, side * 0.44)
			_board(bracket, Vector3(0.094, 0.188, 0.074), EDGE, Basis(Vector3.BACK, -0.58))
			_board(bracket - Vector3.UP * 0.106, Vector3(0.092, 0.076, 0.094), TIMBER)
	_toy_horse(WINDOW_TOY, east)
	_vessel(Vector3(2.675, 1.178, -1.05), 1.05, 0.36)
	_window(Vector3(-0.88, 1.43, 2.02), 0, true)
	_window(Vector3(0.65, 1.43, -2.02), PI, true)
	for j in 7:
		_board(Vector3(0.55 + j * 0.158, 0.966, 2.043), Vector3(0.15, 1.907, 0.087), 0.09 + 0.01 * j)
	for y in [0.42, 1.57]:
		_board(Vector3(1.011, y, 2.095), Vector3(1.094, 0.085, 0.05), IRON)
	_board(Vector3(1.011, 2.006, 2.05), Vector3(1.35, 0.17, 0.176), EDGE)
	_board(Vector3(1.011, 0.07, 2.245), Vector3(1.355, 0.14, 0.44), 0.15)


func _hearths() -> void:
	# Soot-dark caps and staggered courses of broken brick. The stove
	# openings and the footprint of the house in the memory stay clear.
	for side in [-1.0, 1.0]:
		for i in 4:
			var p := Vector3(float(side) * 8.5, 4.4, 12.9 - i * 8)
			_board(p, Vector3(0.723, 0.069, 0.726), CHAR)
			for j in 4:
				if (i + j) % 4 == 1:
					continue
				var turn := Basis(Vector3.UP, j * PI * 0.5)
				_board(p + turn * Vector3(0.072, 0.086, 0.272), Vector3(0.544, 0.11, 0.152), 0.069, turn)
			# An empty pot left on the ledge, beside the flue.
			if i == 2:
				_vessel(Vector3(8.06 * float(side), 1.1, p.z - 0.795), 0.71, 0.047)
			if side < 0 and i == 1:
				_oven_arch(Vector3(-7.55, 0.8, p.z - 0.5))
	# Across the road, still set for two. The smaller cup has rolled to the lip.
	_kettle(Vector3(7.9, 1.1, 4.47))
	_enamel_cup(Vector3(7.72, 1.1, 4.81), Basis(Vector3.UP, -1.26), 1.0)
	_enamel_cup(Vector3(7.72, 1.151, 5.075), Basis(Vector3.BACK, PI * 0.5), 0.78)


func _handle(at: Vector3, turn: Basis, radius: float, thickness: float, steps: int) -> void:
	var span := 2.0 * radius * tan(PI / (2.0 * steps))
	for i in steps:
		var arc := turn * Basis(Vector3.BACK, PI * (i + 0.5) / steps)
		_board(at + arc.x * radius, Vector3(thickness, span, thickness), IRON, arc)


func _kettle(at: Vector3) -> void:
	if preload("res://src/rendering/kettle_study.gd").append(_surface, at):
		return
	# Blackened skirt, pale shoulder and a knob under the high bail.
	_turn_profile(at, PackedVector2Array([Vector2(0.135, 0), Vector2(0.176, 0.041),
			Vector2(0.187, 0.113), Vector2(0.176, 0.175), Vector2(0.116, 0.223),
			Vector2(0.129, 0.234), Vector2(0.024, 0.254), Vector2(0.031, 0.282),
			Vector2(0.001, 0.288)]), PackedFloat32Array([0.11, 0.26, 0.82, 1.0, 0.14, 0.63, 0.1, 0.22]),
			1.0, 0.33)
	var west := Basis(Vector3.UP, -PI * 0.5)
	for side in [-1, 1]:
		_board(at + Vector3(0, 0.18, 0.169 * side), Vector3(0.039, 0.097, 0.028), IRON)
	_handle(at + Vector3.UP * 0.221, west, 0.169, 0.019, 14)
	_turn_profile(at + Vector3(0, 0.108, -0.137), PackedVector2Array([Vector2(0.069, 0),
			Vector2(0.042, 0.157), Vector2(0.035, 0.246), Vector2(0.043, 0.262),
			Vector2(0.032, 0.262), Vector2(0.001, 0.221)]), PackedFloat32Array([0.6, 1, 0.22, 0.46, 0.06]),
			1.0, 0.26, Basis(Vector3.RIGHT, -0.885))


func _enamel_cup(at: Vector3, turn: Basis, size: float) -> void:
	_turn_profile(at, PackedVector2Array([Vector2(0.001, 0), Vector2(0.059, 0),
			Vector2(0.062, 0.115), Vector2(0.067, 0.12), Vector2(0.066, 0.128),
			Vector2(0.056, 0.128), Vector2(0.053, 0.008), Vector2(0.001, 0.008)]),
			PackedFloat32Array([0.34, 1, 0.21, 0.12, 0.17, 0.46, 0.23]), size, 0.41, turn)
	_handle(at + turn * Vector3(0.058, 0.064, 0) * size, turn * Basis(Vector3.BACK, -PI * 0.5),
			0.04 * size, 0.012 * size, 8)


## Inside the fence, between two posts. The same cup and striped kitchen
## cloth reappear here among the empty bowls waiting for a ration.
func _camp_dishes() -> void:
	var east := Basis(Vector3.UP, PI * 0.5)
	for i in 3:
		_board(Vector3((i - 1) * 0.15, 0.62, 0), Vector3(0.144, 0.06, 2.18), TIMBER + 0.023 * i)
	for side in [-1.0, 1.0]:
		var z := float(side) * 0.879
		_board(Vector3(0, 0.554, z), Vector3(0.45, 0.075, 0.087), EDGE)
		for x in [-0.152, 0.152]:
			_board(Vector3(x, 0.273, z), Vector3(0.072, 0.55, 0.083), TIMBER)
	_board(Vector3(-0.109, 0.405, 0), Vector3(0.053, 0.088, 1.85), TIMBER)
	_linen(Vector3(0.223, 0.652, 0.666), 0.325, 0.472, 0.021, east, 0.347)
	if Studies.load_mesh("mug") == null:
		_enamel_cup(Vector3(0.031, 0.652, 0.693), east, 1.0)
	_enamel_cup(Vector3(-0.027, 0.65, -0.886), Basis(Vector3.UP, -1.87), 0.83)
	for i in 3:
		var at := Vector3(0.058 * cos(i * 2.48), 0.65, 0.276 - i * 0.425)
		_turn_profile(at, PackedVector2Array([Vector2(0.071, 0), Vector2(0.13, 0.059),
				Vector2(0.151, 0.111), Vector2(0.141, 0.117), Vector2(0.106, 0.057),
				Vector2(0.068, 0.014), Vector2(0.001, 0.014)]),
				PackedFloat32Array([0.51, 0.89, 0.15, 1, 0.56, 0.27]), 1.0 - 0.09 * i, 0.38)
		if i == 0:
			_board(at + Vector3(0, 0.099, 0.11), Vector3(0.024, 0.011, 0.238),
					EDGE, Basis(Vector3.RIGHT, -0.65))


## The one surviving oven mouth faces east. The dark brick shoulders
## start outside the cutout, leaving the bread visible through the arch.
func _oven_arch(at: Vector3) -> void:
	_board(at + Vector3(0.038, -0.386, 0), Vector3(0.13, 0.063, 0.854), 0.134)
	for side in [-1.0, 1.0]:
		for i in 3:
			_board(at + Vector3(0.023, -0.06 - i * 0.12, float(side) * 0.326),
					Vector3(0.089, 0.114, 0.137), 0.073 + 0.017 * i)
	# Individual wedge bricks with visible soffits.
	for i in 9:
		var a := PI * (i + 0.018) / 9.0
		var b := PI * (i + 0.982) / 9.0
		var left := Vector3(0, sin(a) * 0.71, cos(a))
		var right := Vector3(0, sin(b) * 0.71, cos(b))
		var front := at + Vector3.RIGHT * 0.069
		var inside := front + left * 0.259
		var next := front + right * 0.259
		_quad(inside, front + left * 0.397, front + right * 0.397, next, 0.083 + 0.015 * (i % 3))
		_quad(inside, next, at + right * 0.259, at + left * 0.259, CHAR)
		_quad(front + left * 0.397, at + left * 0.397, at + right * 0.397, front + right * 0.397, EDGE)
		var soot := at + Vector3.RIGHT * 0.008
		_triangle(soot, soot + left * 0.26, soot + right * 0.26, CHAR)


func _shelter() -> void:
	# Rolled bedding and the folded edge of a striped blanket on the bunk.
	_board(Vector3(-2, 0.527, 1.82), Vector3(1.09, 0.061, 2.46), 0.125)
	for i in 4:
		_board(Vector3(-2, 0.566, 2.53 + 0.064 * i), Vector3(1.069, 0.011, 0.032), LINEN)
	for i in 12:
		var turn := Basis(Vector3.RIGHT, i * TAU / 12.0)
		_board(Vector3(-2, 0.633, 0.202) + turn.y * 0.128, Vector3(0.925, 0.031, 0.071), EDGE, turn)
	# Ceramic pots near the fire and two rough ceiling joists.
	_vessel(Vector3(-1.418, 0.0, -1.11), 0.85, TIMBER)
	_vessel(Vector3(-1.567, 0.0, -1.365), 0.62, 0.25)
	for z in [-2.04, 1.82]:
		_board(Vector3(0, 2.25, z), Vector3(5.28, 0.16, 0.18), TIMBER)


func _street() -> void:
	for i in 6:
		var west := i < 4
		var x := -9.0 if west else 6.5
		var z := (18.0 - 10.0 * i) if west else (18.0 - 36.0 * (i - 4))
		var sign_x := 1.0 if west else -1.0
		_chimney(Vector3(x - sign_x * 1.12, 0, z + 1.27), 4.82)
		for shift in [-1.46, 1.46]:
			_window(Vector3(x + sign_x * 2.5, 1.51, z + shift), sign_x * PI * 0.5, true)
		_board(Vector3(x + sign_x * 2.69, 3.022, z), Vector3(0.237, 0.137, 6.53), TIMBER)
	_command_post(Vector3(-9.5, 0, -25))


## The plastered block by the intersection gets a hipped roof, low
## plinth, belt course and two storeys of narrow blacked-out windows.
## This is the exterior on the street, separate from the interview set.
func _command_post(at: Vector3) -> void:
	_board(at + Vector3.UP * 0.182, Vector3(7.103, 0.365, 8.103), 0.075)
	_board(at + Vector3.UP * 2.51, Vector3(7.124, 0.118, 8.124), 0.195)
	_board(at + Vector3.UP * 4.885, Vector3(7.237, 0.153, 8.237), 0.24)
	_board(at + Vector3.UP * 5.004, Vector3(7.56, 0.098, 8.56), TIMBER)
	var peak := at + Vector3.UP * 6.36
	_board(peak, Vector3(0.106, 0.078, 2.09), TIMBER)
	for side in [-1.0, 1.0]:
		var s := float(side)
		var eave := at + Vector3(s * 3.78, 5.053, 0)
		var ridge := peak + Vector3.BACK * s
		var span := Vector3.BACK * (4.28 * s)
		_quad(eave - span, eave + span, ridge, peak - Vector3.BACK * s, 0.057)
		_triangle(eave + span, eave + span - Vector3.RIGHT * (s * 7.56), ridge, 0.071)
		for i in 2:
			var turn := Basis(Vector3.UP, (PI if s < 0.0 else 0.0) + i * PI * 0.5)
			var wall := at + turn.z * (4.0 if i == 0 else 3.5)
			for j in 3:
				var centre := wall + turn.x * ((j - 1) * (2.18 if i == 0 else 2.54))
				for k in 2:
					_office_window(centre + Vector3.UP * (1.39 + 2.294 * k), turn,
							k == 0 and ((s > 0 and j == 0) or (s < 0 and i == 1)))


func _office_window(at: Vector3, turn: Basis, boarded: bool) -> void:
	_face(at + turn.z * 0.012, turn.x * 0.479, turn.y * 0.683, CHAR)
	_board(at + turn * Vector3(0, -0.699, 0.064), Vector3(1.151, 0.089, 0.175), 0.209, turn)
	_board(at + turn * Vector3(0, 0.703, 0.038), Vector3(1.064, 0.109, 0.102), 0.204, turn)
	_face(at + turn.z * 0.026, turn.x * 0.026, turn.y * 0.676, 0.119)
	_face(at + turn * Vector3(0, 0.206, 0.028), turn.x * 0.48, turn.y * 0.023, 0.109)
	if boarded:
		for i in 3:
			_board(at + turn * Vector3(0, -0.43 + 0.265 * i, 0.067), Vector3(1.115, 0.18, 0.055),
					TIMBER + i * 0.016, turn * Basis(Vector3.BACK, 0.074 * (1 - i)))
