extends Node3D
## A passing vehicle, independent of the parked trucks in the scout yard.
## Distances are measured along local -Z. Axles roll on the ground while
## the sprung body rides above them. The caller owns the route and clock.
const RADIUS := 0.45
const FRONT := -1.94
const REAR := 1.66
var spin := 0.0
var body: Node3D
var wheels: Array[MeshInstance3D] = []


func _ready() -> void:
	_assemble(Coachworks.new())


func _assemble(shop: Coachworks) -> void:
	# The shed lorry has an empty cab and a separate tailboard. Keep the
	# cached shells distinct, sharing the wheels and canvas on both.
	var label := "DepotLorry" if shop.unloading else "Lorry"
	body = Node3D.new()
	body.name = "Springs"
	add_child(body)
	shop.fit(body, label + "Steel", shop.steel, 0.68)
	shop.fit(body, "LorryHood", shop.canvas, 0.98)
	var glass := shop.fit(body, label + "Glass", shop.windows, 0.23)
	var mat := glass.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.34)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z: float in [FRONT, REAR]:
		for side: float in [-1.0, 1.0]:
			var wheel := shop.fit(self, "LorryWheel", shop.wheel_mesh, 0.86)
			wheel.name = ("Front" if z == FRONT else "Rear") + ("L" if side < 0 else "R")
			wheel.position = Vector3(0.822 * side, RADIUS, z)
			wheels.append(wheel)
	pose(0.0, 0.0)


func pose(distance: float, speed: float) -> void:
	spin = -distance / RADIUS
	var roll := Basis(Vector3.RIGHT, fposmod(spin, TAU))
	for wheel in wheels:
		wheel.basis = roll * Basis(Vector3.UP, PI if wheel.position.x < 0.0 else 0.0)
	var amount := smoothstep(0.0, 3.6, absf(speed))
	# Both axles cross the same low ridges a wheelbase apart.
	var lead := _road(distance - FRONT)
	var trail := _road(distance - REAR)
	body.position.y = amount * (0.5 * (lead + trail) + 0.0012 * sin(13.0 * distance))
	body.rotation = Vector3((lead - trail) / (REAR - FRONT), 0.0, 0.0065 * sin(distance * 2.45)) * amount


static func _road(at: float) -> float:
	return 0.012 * sin(at * 1.84) + 0.006 * sin(at * 4.65 + 0.59)


## Use the same vertex tones and cached batches as the street furniture.
## One shared wheel mesh, one opaque body, one cloth shell and one glass pass.
class Coachworks extends "res://src/rendering/hamlet.gd":
	const PAINT := 0.084
	const RIM := 0.159
	const VOID_TONE := 0.006
	const RUBBER := 0.021
	var unloading := false

	func fit(parent: Node3D, label: String, build: Callable, roughness: float) -> MeshInstance3D:
		_place(parent, label, Vector3.ZERO, 0.0, build)
		var piece := parent.get_node(NodePath(label)) as MeshInstance3D
		var mat := piece.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		mat.roughness = roughness
		piece.material_override = mat
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		return piece


	func _rod(a: Vector3, b: Vector3, width: float, tone: float) -> void:
		var frame := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
		_board((a + b) * 0.5, Vector3(width, a.distance_to(b) + 0.002, width), tone, frame)


	func wheel_mesh() -> void:
		# Radial profile across the sidewall and the pressed dish of the rim.
		var profile := PackedVector2Array([
			Vector2(-0.109, 0), Vector2(-0.109, 0.25), Vector2(-0.13, 0.33),
			Vector2(-0.127, 0.398), Vector2(-0.094, 0.434), Vector2(0.094, 0.434),
			Vector2(0.127, 0.398), Vector2(0.13, 0.362), Vector2(0.133, 0.356),
			Vector2(0.13, 0.347), Vector2(0.113, 0.271), Vector2(0.126, 0.261),
			Vector2(0.126, 0.243), Vector2(0.065, 0.219), Vector2(0.091, 0.175),
			Vector2(0.121, 0.156), Vector2(0.121, 0.108), Vector2(0.151, 0.09),
			Vector2(0.16, 0.067), Vector2(0.16, 0)])
		var tones := PackedFloat32Array([IRON, RUBBER, RUBBER, 0.032, 0.014,
				0.031, RUBBER, 0.049, 0.035, RUBBER, 0.074, RIM, 0.056, IRON,
				0.081, PAINT, RIM, 0.064, 0.131])
		for i in 36:
			var a := Basis(Vector3.RIGHT, TAU * i / 36.0)
			var b := Basis(Vector3.RIGHT, TAU * (i + 1) / 36.0)
			for j in tones.size():
				var p := Vector3(profile[j].x, profile[j].y, 0)
				var q := Vector3(profile[j+1].x, profile[j+1].y, 0)
				if j == 0:
					_triangle(a*p, a*q, b*q, tones[j])
				elif j == tones.size() - 1:
					_triangle(a*p, a*q, b*p, tones[j])
				else:
					_quad(a*p, a*q, b*q, b*p, tones[j])
			for side: float in [-1.0, 1.0]:
				var tread := a * Basis(Vector3.UP, 0.32 * side)
				var centre := a * Vector3(0.052 * side, 0.44, 0.012 * side)
				_board(centre, Vector3(0.108, 0.017, 0.045), 0.029, tread)
			if i % 6 == 0:
				_board(a * Vector3(0.132, 0.137, 0), Vector3(0.032, 0.026, 0.025), RIM, a)
				_board(a * Vector3(0.1, 0.188, 0), Vector3(0.006, 0.029, 0.058), VOID_TONE, a)


	func steel() -> void:
		# Subframe, differential, leaf springs, tail pipe, fuel tank and step.
		for z: float in [FRONT, REAR]:
			_board(Vector3(0, 0.45, z), Vector3(1.63, 0.132, 0.146), 0.022)
			_board(Vector3(0, 0.45, z), Vector3(0.354, 0.259, 0.291), IRON)
		_board(Vector3(0, 0.48, -0.07), Vector3(0.129, 0.131, 3.68), IRON)
		_board(Vector3(0, 0.728, 0.047), Vector3(1.32, 0.233, 5.2), 0.029)
		_rod(Vector3(-0.55, 0.44, 1.98), Vector3(-0.55, 0.44, 2.73), 0.083, IRON)
		for side: float in [-1.0, 1.0]:
			_board(Vector3(0.491 * side, 0.642, 0.02), Vector3(0.13, 0.193, 5.44), IRON)
			_board(Vector3(0.753 * side, 0.62, 0.296), Vector3(0.431, 0.39, 1.03), 0.058)
			for z: float in [-0.032, 0.632]:
				_board(Vector3(0.964 * side, 0.62, z), Vector3(0.041, 0.394, 0.067), IRON)
			_board(Vector3(side * 0.809, 0.584, -0.823), Vector3(0.417, 0.072, 1.013), IRON)
			for i in 5:
				_board(Vector3((0.82 + 0.04 * i) * side, 0.628, -0.823), Vector3(0.014, 0.016, 0.947), PAINT)
			_arch(side)
		_bonnet()
		_cab()
		_bed()


	func _arch(side: float) -> void:
		# Continuous bent sheet over the front wheel with a rolled outer edge.
		for i in 18:
			var a := lerpf(-1.35, 1.26, i / 18.0)
			var b := lerpf(-1.35, 1.26, (i + 1) / 18.0)
			var turn := Basis(Vector3.RIGHT, 0.5 * (a + b))
			var at := Vector3(0.78 * side, 0.45, FRONT) + turn.y * 0.601
			_board(at, Vector3(0.482, 0.031, 0.092), PAINT, turn)
			_board(at + Vector3(0.232 * side, 0, 0) - 0.031 * turn.y,
					Vector3(0.036, 0.087, 0.091), 0.117, turn)
		_board(Vector3(0.825 * side, 0.981, REAR), Vector3(0.38, 0.034, 1.174), IRON)
		_board(Vector3(0.828 * side, 0.575, 2.231), Vector3(0.35, 0.8, 0.038), RUBBER)


	func _bonnet() -> void:
		# Tapered bonnet with a rounded crown, centre hinge and vent louvres.
		var rim := PackedVector2Array([Vector2(0.524, 0.785), Vector2(0.524, 1.405),
				Vector2(0.49, 1.49), Vector2(0.404, 1.545), Vector2(0, 1.575)])
		for side: float in [-1.0, 1.0]:
			for j in rim.size() - 1:
				var p := Vector3(side * rim[j].x, rim[j].y, -2.626)
				var q := Vector3(side * rim[j+1].x, rim[j+1].y, -2.626)
				var offset := Vector3(side * 0.061, 0.055, 1.104)
				if j == 3:
					offset.x = 0.0
				_quad(p, q, q + offset, p + Vector3(side*0.061, 0.055, 1.104), PAINT + 0.011 * j)
			for i in 11:
				var shift := 0.31 + i * 0.053
				_board(Vector3((0.529 + 0.055 * shift) * side, 1.278, -2.626 + shift),
						Vector3(0.02, 0.232, 0.027), 0.031, Basis(Vector3.BACK, -0.07 * side))
			var lamp := Vector3(side * 0.71, 1.2, -2.416)
			_rod(lamp, Vector3(side * 0.432, 0.91, -2.395), 0.053, IRON)
			_turn_profile(lamp, PackedVector2Array([Vector2(0.003, -0.063), Vector2(0.115, 0.005),
					Vector2(0.145, 0.102), Vector2(0.145, 0.171), Vector2(0.127, 0.182),
					Vector2(0.003, 0.197)]), PackedFloat32Array([0.081, PAINT, IRON, 0.243, 0.49]),
					1.0, 1.0, Basis(Vector3.RIGHT, -PI * 0.5))
			_board(lamp + Vector3(0, 0.071, -0.203), Vector3(0.261, 0.116, 0.061), IRON)
		_rod(Vector3(0, 1.576, -2.63), Vector3(0, 1.631, -1.52), 0.018, RIM)
		_board(Vector3(0, 1.141, -2.625), Vector3(1.046, 0.834, 0.06), PAINT)
		_board(Vector3(0, 1.147, -2.662), Vector3(0.939, 0.724, 0.039), VOID_TONE)
		for i in 17:
			_board(Vector3((i - 8) * 0.054, 1.147, -2.692), Vector3(0.022, 0.727, 0.027), 0.128)
		for y: float in [0.798, 1.503]:
			_board(Vector3(0, y, -2.702), Vector3(0.93, 0.033, 0.052), RIM)
		_board(Vector3(0, 0.663, -2.775), Vector3(2.077, 0.178, 0.145), 0.092)
		for x: float in [-0.935, -0.498, 0.498, 0.935]:
			_board(Vector3(x, 0.667, -2.849), Vector3(0.039, 0.04, 0.018), RIM)

	func _cab() -> void:
		if not unloading:
			_board(Vector3(0, 1.162, -1.02), Vector3(1.702, 0.878, 1.138), PAINT)
		_board(Vector3(0, 1.876, -0.472), Vector3(1.695, 0.654, 0.064), 0.039)
		_board(Vector3(0, 2.227, -0.999), Vector3(1.784, 0.073, 1.208), RIM)
		_board(Vector3(0, 2.264, -0.991), Vector3(1.671, 0.054, 1.124), PAINT)
		for x: float in [-0.815, 0.0, 0.815]:
			_rod(Vector3(x, 1.562, -1.57), Vector3(x, 2.204, -1.46), 0.061, 0.063)
		for side: float in [-1.0, 1.0]:
			var x := side * 0.823
			_board(Vector3(x, 1.887, -0.559), Vector3(0.074, 0.63, 0.108), PAINT)
			if not unloading or side > 0.0:
				_board(Vector3(x, 1.886, -1.267), Vector3(0.031, 0.61, 0.028), IRON)
				_board(Vector3(x, 1.594, -1.029), Vector3(0.112, 0.047, 1.053), RIM)
				_board(Vector3(side * 0.864, 1.171, -1.001), Vector3(0.028, 0.729, 0.913), IRON)
				_board(Vector3(side * 0.879, 1.171, -1.001), Vector3(0.018, 0.701, 0.887), 0.101)
				_board(Vector3(side * 0.911, 1.476, -0.692), Vector3(0.057, 0.025, 0.178), 0.252)
			var mirror := Vector3(side * 1.066, 1.969, -1.669)
			_rod(Vector3(x, 1.697, -1.534), mirror, 0.019, IRON)
			_board(mirror, Vector3(0.108, 0.186, 0.035), IRON, Basis(Vector3.UP, side * 0.31))
			var pivot := Vector3(side * 0.591, 1.61, -1.611)
			var joint := pivot + Vector3(-0.141, 0.24, 0.049)
			_rod(pivot, joint, 0.013, CHAR)
			_rod(joint + Vector3(-0.09, 0.172, 0.029), joint - Vector3(-0.09, 0.172, 0.029), 0.019, CHAR)
		if unloading:
			return
		# A dark seated figure behind the two oblique panes.
		var chest := Vector3(-0.402, 1.643, -0.827)
		_turn_profile(chest, PackedVector2Array([Vector2(0.239, -0.109), Vector2(0.224, 0.059),
				Vector2(0.112, 0.123), Vector2(0.086, 0.187), Vector2(0.131, 0.251),
				Vector2(0.134, 0.37), Vector2(0.069, 0.435)]),
				PackedFloat32Array([0.024, 0.032, 0.059, 0.115, 0.132, 0.04]), 1.0, 1.0)
		_board(chest + Vector3(0, 0.349, -0.039), Vector3(0.273, 0.039, 0.337), IRON)
		_board(chest + Vector3(0, 0.27, -0.136), Vector3(0.044, 0.052, 0.053), 0.129)
		for side: float in [-1.0, 1.0]:
			_rod(chest + Vector3(side * 0.185, 0, 0),
					chest + Vector3(side * 0.156, 0.032, -0.471), 0.105, 0.035)


	func windows() -> void:
		for side: float in [-1.0, 1.0]:
			var x := side * 0.821
			_quad(Vector3(0, 1.598, -1.564), Vector3(0, 2.198, -1.462),
					Vector3(x, 2.198, -1.462), Vector3(x, 1.598, -1.564), 0.116)
			if not unloading or side > 0.0:
				_quad(Vector3(x, 1.599, -1.564), Vector3(x, 2.199, -1.462),
						Vector3(x, 2.199, -0.564), Vector3(x, 1.599, -0.564), 0.103)


	func _bed() -> void:
		_board(Vector3(0, 1.039, 1.212), Vector3(2.023, 0.126, 3.125), IRON)
		for j in 4:
			var y := 1.157 + 0.148 * j
			var tone := 0.077 + 0.011 * ((j + 1) % 3)
			if not unloading:
				_board(Vector3(0, y, 2.748), Vector3(1.984, 0.14, 0.062), tone)
			for side: float in [-1.0, 1.0]:
				_board(Vector3(side * 0.984, y, 1.21), Vector3(0.064, 0.14, 3.119), tone)
		for side: float in [-1.0, 1.0]:
			for i in 5:
				var z := -0.299 + i * 0.753
				_board(Vector3(side * 1.022, 1.352, z), Vector3(0.039, 0.67, 0.075), 0.046)
				for y: float in [1.141, 1.5]:
					_board(Vector3(side * 1.044, y, z), Vector3(0.016, 0.024, 0.024), RIM)
				for l: float in [-1.0, 1.0]:
					_rod(Vector3(side * 1.043, 1.401, z), Vector3(side * 1.018, 1.664, z + l * 0.083),
							0.016, 0.292)
			for x: float in [0.41, 0.91]:
				if not unloading:
					_board(Vector3(side * x, 1.35, 2.798), Vector3(0.072, 0.661, 0.052), IRON)
				_board(Vector3(side * x, 1.06, 2.819), Vector3(0.134, 0.046, 0.062), RIM)
			_board(Vector3(side * 0.803, 0.884, 2.691), Vector3(0.176, 0.126, 0.122), IRON)
			_board(Vector3(side * 0.803, 0.884, 2.763), Vector3(0.139, 0.056, 0.026), 0.186)
		if not unloading:
			_board(Vector3(0, 1.715, 2.367), Vector3(1.947, 1.113, 0.082), VOID_TONE)
		_board(Vector3(0, 2.318, 2.739), Vector3(1.697, 0.121, 0.105), 0.127)
		for x: float in [-0.62, 0.58]:
			_board(Vector3(x, 2.323, 2.746), Vector3(0.059, 0.138, 0.12), IRON)


	# Four bays of loose tarpaulin drawn down between tubular bows.
	func _cloth(i: int, j: int) -> Vector3:
		var z := -0.333 + 3.089 * j / 32.0
		var slack := absf(sin(PI * j / 8.0))
		var high := 2.679 - 0.047 * slack + 0.006 * cos(4.0 * z)
		if i >= 4 and i <= 20:
			var a := PI * (i - 4) / 16.0
			return Vector3(-0.993 * cos(a), lerpf(2.205, high, sin(a)), z)
		var below := float(4 - mini(i, 24 - i)) * 0.25
		var crease := 0.015 * sin(z * 14.5 + below * 3.4) + 0.017 * slack
		return Vector3((-1.0 if i < 4 else 1.0) * (0.993 + crease * below),
				2.205 - below * (0.591 + slack * 0.039), z)


	func canvas() -> void:
		for j in 32:
			for i in 24:
				var tone := 0.213 + 0.011 * sin(i * 3.52 + j * 2.37)
				if j % 8 == 0:
					tone *= 0.73
				if i == 0 or i == 23:
					tone *= 0.62
				_quad(_cloth(i, j), _cloth(i+1, j), _cloth(i+1, j+1), _cloth(i, j+1), tone)
		for j: int in [0, 32]:
			for i in range(4, 20):
				var a := _cloth(i, j)
				var b := _cloth(i+1, j)
				_quad(a, b, Vector3(b.x, 2.19, b.z), Vector3(a.x, 2.19, a.z), 0.179)
			if j == 0:
				_board(Vector3(0, 1.846, -0.326), Vector3(1.98, 0.741, 0.022), 0.123)
			else:
				for side: float in [-1.0, 1.0]:
					_board(Vector3(side * 0.892, 1.91, 2.741), Vector3(0.204, 0.634, 0.024), 0.178)
