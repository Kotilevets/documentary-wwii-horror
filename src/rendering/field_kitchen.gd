extends Node3D
## A cook wagon on iron wheels, viewed from the serving side (+Z).
## The exterior clock owns all movement, including heat and pressure.
const STEAM := Vector3(-0.299, 1.296, 0.047)
const FLUE := Vector3(0.552, 2.748, -0.381)
const BOILER := Vector3(0.467, 1.345, 0.149)
const HOOK := Vector3(0.222, 1.194, 0.623)
var _cap: MeshInstance3D
var _ladle: MeshInstance3D
var _broth: MeshInstance3D
var _embers: MeshInstance3D


func _ready() -> void:
	var maker := Smith.new()
	maker._place(self, "CookWagon", Vector3.ZERO, 42.0, maker.stove)
	maker._place(self, "WaterLid", BOILER + Vector3(0, 0, -0.267), 42.0, maker.lid)
	maker._place(self, "Ladle", HOOK, 26.0, maker.ladle)
	maker._place(self, "Broth", STEAM - Vector3.UP * 0.037, 32.0, maker.broth)
	maker._place(self, "Coals", Vector3(-0.299, 0.765, 0.594), 32.0, maker.coals)
	_cap = $WaterLid
	_ladle = $Ladle
	_broth = $Broth
	_embers = $Coals
	var soup := ShaderMaterial.new()
	soup.shader = Shader.new()
	soup.shader.code = SIMMER
	_broth.material_override = soup
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.vertex_color_use_as_albedo = true
	fire.cull_mode = BaseMaterial3D.CULL_DISABLED
	_embers.material_override = fire
	pose(0.0)


func work_lamp(lamp: Node3D) -> void:
	var maker := Smith.new()
	maker._place(lamp,"YardBracket",Vector3.ZERO,31.0,maker.bracket)
	maker._place(lamp,"TinLamp",Vector3.ZERO,31.0,maker._stock_lamp)
	var wick := MeshInstance3D.new()
	wick.name = "Wick"
	var bulb := CylinderMesh.new()
	bulb.top_radius = 0.032
	bulb.bottom_radius = 0.051
	bulb.height = 0.122
	bulb.radial_segments = 12
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1,1,1)
	bulb.material = flame
	wick.mesh = bulb
	wick.position.y = 0.016
	wick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(wick)


func pose(t: float) -> void:
	# Two small lifts followed by a longer vent. The hinge remains seated.
	var pulse := maxf(0.0, sin(t * 3.9 - 0.69 * sin(t * 1.33)))
	_cap.rotation.x = -0.008 - 0.038 * pulse * pulse * absf(sin(t * 13.3))
	_ladle.rotation.z = -0.081 + 0.054 * sin(t * 4.1) + 0.017 * sin(t * 5.23)
	_broth.set_instance_shader_parameter(&"simmer_time", t)
	var glow := 0.86 + 0.083 * sin(3.2 * t) + 0.029 * sin(6.7 * t)
	(_embers.material_override as StandardMaterial3D).albedo_color = Color(glow, glow, glow)


# Small rings break through a skin of foam. Work in metres on the disk
# itself so the ripples stay local when the wagon is turned in the street.
const SIMMER := """
shader_type spatial;
render_mode cull_disabled;
instance uniform float simmer_time = 0.0;
varying vec2 pan;
void vertex() {
	pan = VERTEX.xz;
}
void fragment() {
	float t = simmer_time;
	vec2 p = pan * 8.0;
	vec2 wave = vec2(sin(11.0 * p.y + t * 1.7), cos(7.0 * p.x - t * 1.41));
	vec2 tile = p + wave * 0.047;
	vec2 key = floor(tile);
	float seed = fract(sin(dot(key, vec2(21.3, 83.1))) * 2719.81);
	float phase = fract(seed + (0.32 + 0.53 * seed)*t);
	vec2 r = fract(tile) - 0.5 + 0.094 * vec2(sin(33.0 * seed), cos(42.0 * seed));
	float d = length(r);
	float rim = length(pan);
	float ring = (1.0 - smoothstep(0.012, 0.046, abs(d - phase * 0.39))) * (1.0 - phase);
	float bead = (1.0 - smoothstep(0.072, 0.098, d)) * (1.0 - smoothstep(0.18, 0.43, phase));
	float foam = smoothstep(0.275, 0.35, rim + 0.012 * wave.x + 0.021 * wave.y);
	float shade = 0.126 + 0.28 * ring + 0.17 * bead + foam * 0.12 + 0.026 * wave.x * wave.y;
	ALBEDO = vec3(shade);
	ROUGHNESS = 0.21 + 0.4 * foam;
	NORMAL = normalize(NORMAL + vec3(0.069 * wave + r * ring * 1.5, 0.0));
}
"""


class Smith extends "res://src/rendering/hamlet.gd":
	const POT := Vector3(-0.299, 1.296, 0.047)
	const PIPE := Vector3(0.552, 0.0, -0.381)
	const SMALL := Vector3(0.467, 1.345, 0.149)
	const PLATE := 0.159
	const LIP := 0.405


	func _rod(a: Vector3, b: Vector3, thick: float, tone: float) -> void:
		_board((a + b) * 0.5, Vector3(thick, a.distance_to(b) + 0.002, thick), tone,
				Basis(Quaternion(Vector3.UP, a.direction_to(b))))


	# One point per pair of radius and height. Each segment has its own
	# value to pick out a rolled edge or the shaded inside of a pressed lid.
	func _spin(at: Vector3, profile: Array, tones: Array, turn := Basis.IDENTITY, steps := 32) -> void:
		var a := turn.x
		for i in steps:
			var b := turn.x.rotated(-turn.y, TAU * float(i + 1) / steps)
			for j in tones.size():
				var p := at + turn.y * float(profile[2 * j + 1])
				var q := at + turn.y * float(profile[2 * j + 3])
				var r := float(profile[2 * j])
				var s := float(profile[2 * j + 2])
				_quad(p + a * r, p + b * r, q + b * s, q + a * s, tones[j])
			a = b


	func _button(at: Vector3, radius: float, turn := Basis.IDENTITY) -> void:
		_turn_profile(at, PackedVector2Array([Vector2(radius, 0), Vector2(radius * 0.82, radius * 0.64),
				Vector2(0.001, radius * 0.82)]), PackedFloat32Array([0.72, 1.0]), 1.0, 0.34, turn)


	func bracket() -> void:
		_board(Vector3(1.355,0.113,0),Vector3(0.062,0.509,0.12),0.129)
		_rod(Vector3(-0.09,0.293,0), Vector3(1.38,0.293,0),0.046,0.16)
		_rod(Vector3(0.62,0.293,0), Vector3(1.36,-0.109,0),0.041,0.143)
		_rod(Vector3(0,0.293,0), Vector3(0,0.205,0),0.011,0.212)


	func stove() -> void:
		_frame()
		_front()
		_kettles()
		_stack()


	func _frame() -> void:
		# Axle, two leaf springs with their clips, and the parking feet.
		_board(Vector3(0, 0.476, 0), Vector3(2.15, 0.074, 0.074), IRON)
		for s: float in [-1.0, 1.0]:
			_board(Vector3(0.68 * s, 0.536, 0), Vector3(0.099, 0.069, 1.22), 0.102)
			for leaf in 3:
				_board(Vector3(0.794 * s, 0.501 + 0.016 * leaf, 0), Vector3(0.092, 0.014, 0.84 - 0.177 * leaf), 0.091)
			for z: float in [-0.179, 0.179]:
				_board(Vector3(0.794 * s, 0.526, z), Vector3(0.106, 0.084, 0.034), 0.22)
			_rod(Vector3(s * 0.632, 0.567, 0.411), Vector3(s * 0.712, 0.045, 0.54), 0.054, 0.112)
			_board(Vector3(s * 0.712, 0.023, 0.54), Vector3(0.188, 0.046, 0.155), 0.15)
			var hub := Vector3(0.986 * s, 0.476, 0)
			var turn := Basis(Vector3.BACK, -s * PI * 0.5)
			_spin(hub, [0.414, -0.051, 0.456, -0.056, 0.476, -0.043, 0.476, 0.043, 0.456, 0.056,
					0.434, 0.056, 0.422, 0.045, 0.414, 0.047, 0.414, -0.051],
					[0.137, 0.21, 0.093, 0.237, 0.165, 0.081, 0.196, 0.054], turn, 44)
			for j in 12:
				var spoke := Basis(Vector3.RIGHT, TAU * j/12.0)
				_board(hub + spoke.y * 0.249, Vector3(0.051, 0.353, 0.037), 0.108 + 0.022*(j%3), spoke)
				_button(hub + spoke.y * 0.444 + turn.y * 0.055, 0.011, turn)
			_spin(hub, [0.001, -0.137, 0.107, -0.134, 0.111, 0.061, 0.135, 0.074, 0.135, 0.098,
					0.081, 0.099, 0.071, 0.146, 0.056, 0.163, 0.001, 0.164],
					[0.053, 0.107, 0.201, 0.237, 0.169, 0.094, 0.272, 0.117], turn, 20)
			for j in 6:
				_button(hub + turn.y * 0.10 + Vector3.UP.rotated(Vector3.RIGHT, TAU * j/6.0)*0.109, 0.014, turn)
			# Rolled mudguards sit clear of the wheel crowns.
			for j in 14:
				var rad := Basis(Vector3.RIGHT, (j - 6.5)*0.137)
				_board(hub + rad.y * 0.545, Vector3(0.242, 0.018, 0.078), 0.182, rad)
				_board(hub + turn.y * 0.116 + rad.y * 0.528, Vector3(0.013, 0.045, 0.077), 0.112, rad)
			for z: float in [-0.39, 0.39]:
				_board(Vector3(0.899 * s, 0.827, z), Vector3(0.16, 0.034, 0.043), IRON)
		_board(Vector3(0, 0.885, 0), Vector3(1.686, 0.666, 1.106), PLATE)
		_board(Vector3(0, 0.567, 0), Vector3(1.739, 0.064, 1.173), 0.088)
		_board(Vector3(0, 1.205, 0), Vector3(1.752, 0.062, 1.162), 0.219)
		_board(Vector3(0, 1.233, 0), Vector3(1.779, 0.014, 1.193), 0.288)
		for x: float in [-0.806, 0.107, 0.804]:
			_board(Vector3(x, 0.886, 0.555), Vector3(0.052, 0.577, 0.018), 0.12)
			for j in 6:
				_button(Vector3(x, 0.645 + j * 0.095, 0.564), 0.014, Basis(Vector3.RIGHT, PI * 0.5))


	func _front() -> void:
		var face := Basis(Vector3.RIGHT, PI * 0.5)
		# Cast door with an inspection grate, draft slots and a hinged catch.
		_board(Vector3(-0.299, 0.817, 0.562), Vector3(0.742, 0.413, 0.035), CHAR)
		_board(Vector3(-0.299, 0.817, 0.584), Vector3(0.694, 0.373, 0.01), 0.097)
		_board(Vector3(-0.299, 0.765, 0.590), Vector3(0.536, 0.215, 0.003), CHAR)
		for j in 8:
			_board(Vector3(-0.537 + j * 0.068, 0.765, 0.616), Vector3(0.025, 0.234, 0.034), 0.063)
			_board(Vector3(-0.537 + j * 0.068, 0.938, 0.593), Vector3(0.037, 0.033, 0.008), CHAR)
		for y: float in [0.693, 0.941]:
			_board(Vector3(-0.665, y, 0.609), Vector3(0.114, 0.055, 0.025), 0.144)
			_button(Vector3(-0.7, y, 0.621), 0.016, face)
			_spin(Vector3(-0.648, y, 0.621), [0.021, -0.048, 0.021, 0.048, 0.001, 0.048],
					[0.219, 0.31], Basis.IDENTITY, 12)
		_board(Vector3(0.026, 0.848, 0.633), Vector3(0.045, 0.056, 0.104), IRON)
		_rod(Vector3(0.021, 0.842, 0.689), Vector3(0.141, 0.89, 0.689), 0.028, 0.25)
		_board(Vector3(0.461, 0.89, 0.562), Vector3(0.572, 0.518, 0.026), 0.117)
		# A metal dispensing tap and its cross handle, above a drip shelf.
		var tap := Vector3(0.513, 0.929, 0.577)
		_spin(tap, [0.103, 0, 0.108, 0.021, 0.045, 0.028, 0.038, 0.167, 0.028, 0.177, 0.001, 0.178],
				[0.209, 0.27, 0.313, 0.17, 0.28], face, 18)
		_spin(tap + Vector3.BACK * 0.136, [0.001, -0.062, 0.021, -0.092, 0.032, -0.092, 0.026, 0.06,
				0.04, 0.064, 0.041, 0.086, 0.017, 0.089, 0.017, 0.149], [CHAR, 0.255, 0.267, 0.19, 0.311, 0.226, 0.19])
		_rod(tap + Vector3(-0.085, 0.146, 0.13), tap + Vector3(0.085, 0.146, 0.142), 0.027, 0.168)
		_board(Vector3(0.511, 0.668, 0.682), Vector3(0.343, 0.029, 0.216), 0.224)
		for j in 6:
			_board(Vector3(0.38 + j * 0.051, 0.684, 0.691), Vector3(0.027, 0.005, 0.127), 0.058)
		_spin(Vector3(0.222, 1.193, 0.561), [0.009, 0, 0.009, 0.086, 0.021, 0.087, 0.021, 0.11, 0.001, 0.113],
				[0.259, 0.066, 0.275, 0.305], face, 12)


	func _kettles() -> void:
		_spin(POT, [0.385, -0.07, 0.394, -0.02, 0.418, -0.017, 0.422, 0.002, 0.411, 0.014,
				0.373, 0.016, 0.361, 0.003, 0.359, -0.054, 0.001, -0.055],
				[0.085, 0.313, 0.237, LIP, 0.338, 0.256, 0.094, 0.067], Basis.IDENTITY, 48)
		# Prop the larger lid against its back stop, exposing its stained inner face.
		var pivot := POT + Vector3(0, 0.019, -0.413)
		var lean := Basis(Vector3.RIGHT, -1.707)
		var lid_at := pivot + lean.z * 0.399
		_spin(lid_at, [0.001, -0.003, 0.21, -0.008, 0.227, -0.015, 0.24, -0.015, 0.25, -0.006,
				0.351, -0.006, 0.375, -0.033, 0.397, -0.034, 0.412, -0.019, 0.408, 0.009,
				0.35, 0.044, 0.137, 0.085, 0.001, 0.086],
				[0.138, 0.173, 0.212, 0.067, 0.158, 0.048, 0.105, 0.283, LIP, 0.207, 0.184, 0.245], lean, 44)
		for s: float in [-1.0, 1.0]:
			_board(pivot + Vector3(s * 0.105, -0.019, 0), Vector3(0.069, 0.114, 0.075), 0.151)
			_button(lid_at + lean * Vector3(0.09 * s, -0.009, 0), 0.018, lean * Basis(Vector3.RIGHT, PI))
			_rod(lid_at + lean * Vector3(0.09 * s, 0.08, 0), lid_at + lean * Vector3(0.105 * s, 0.169, 0), 0.027, 0.144)
			_board(POT + Vector3(0.39 * s, -0.018, 0), Vector3(0.068, 0.087, 0.094), 0.149)
		_board(lid_at + lean.y * 0.169, Vector3(0.248, 0.046, 0.044), 0.077, lean)
		_spin(SMALL, [0.287, -0.114, 0.295, -0.056, 0.309, -0.044, 0.31, -0.014, 0.3, -0.011,
				0.266, -0.013, 0.247, -0.052, 0.001, -0.054], [0.148, 0.292, 0.234, LIP, 0.157, 0.06, 0.026])
		_board(SMALL - Vector3(0, 0.048, 0.267), Vector3(0.129, 0.132, 0.078), 0.15)


	func _stack() -> void:
		# Stepped stove pipe with split collars, clips and a rain deflector.
		_spin(PIPE, [0.183, 1.234, 0.175, 1.296, 0.127, 1.373, 0.115, 1.553, 0.108, 2.411,
				0.104, 2.656, 0.122, 2.667, 0.124, 2.695, 0.092, 2.695, 0.085, 2.421],
				[0.073, 0.122, 0.095, 0.118, 0.092, 0.162, 0.213, 0.134, CHAR], Basis.IDENTITY, 24)
		for y: float in [1.435, 1.529, 2.116, 2.485]:
			_spin(PIPE + Vector3.UP * y, [0.108, -0.024, 0.127, -0.021, 0.127, 0.021, 0.103, 0.021],
					[0.051, 0.197, 0.259], Basis.IDENTITY, 24)
			_button(PIPE + Vector3(0, y, 0.123), 0.015, Basis(Vector3.RIGHT, PI * 0.5))
		for s: float in [-1.0, 1.0]:
			_rod(PIPE + Vector3(0.107 * s, 2.627, 0), PIPE + Vector3(0.107 * s, 2.805, 0), 0.016, 0.122)
		_spin(PIPE, [0.001, 2.831, 0.158, 2.775, 0.158, 2.791, 0.001, 2.854],
				[0.053, 0.217, 0.132], Basis.IDENTITY, 24)


	func lid() -> void:
		var at := Vector3.BACK * 0.267
		_spin(at, [0.001, -0.009, 0.298, -0.012, 0.31, 0.002, 0.305, 0.012, 0.269, 0.021,
				0.215, 0.065, 0.091, 0.096, 0.008, 0.098], [0.073, 0.367, 0.257, 0.34, 0.273, 0.224, 0.29])
		_spin(at, [0.044, 0.089, 0.026, 0.135, 0.055, 0.147, 0.053, 0.173, 0.001, 0.178],
				[0.148, IRON, 0.079, 0.146], Basis.IDENTITY, 16)
		_board(at + Vector3(0, 0, 0.313), Vector3(0.074, 0.028, 0.069), 0.204)


	func ladle() -> void:
		# Suspend the handle by its eye, allowing the scoop to swing freely.
		for i in 12:
			var turn := Basis(Vector3.BACK, TAU * i/12.0)
			_board(turn.y * 0.024, Vector3(0.014, 0.009, 0.009), 0.358, turn)
		_rod(Vector3(0, -0.021, 0), Vector3(0, -0.476, 0.037), 0.019, 0.302)
		_board(Vector3(0, -0.125, 0.007), Vector3(0.033, 0.192, 0.027), 0.159, Basis(Vector3.RIGHT, -0.055))
		_spin(Vector3(0, -0.592, 0.085), [0.001, 0, 0.039, 0.002, 0.076, 0.026, 0.088, 0.061,
				0.091, 0.088, 0.082, 0.091, 0.074, 0.052, 0.031, 0.019, 0.001, 0.018],
				[0.12, 0.223, 0.326, 0.286, 0.462, 0.33, 0.196, 0.137], Basis(Vector3.RIGHT, 0.37), 24)


	func broth() -> void:
		_spin(Vector3.ZERO, [0.368, 0, 0.001, 0], [0.124], Basis.IDENTITY, 44)


	func coals() -> void:
		_board(Vector3.ZERO, Vector3(0.505, 0.163, 0.004), 0.206)
		for i in 19:
			var x := 0.024*(i - 9)
			var h := 0.048 + 0.031 * sin(i * 3.7)
			_board(Vector3(x, 0.057 * cos(2.4 * i), 0.006 + 0.002*(i%3)), Vector3(0.044, h, 0.008),
					0.37 + 0.073*(i%5), Basis(Vector3.BACK, 0.79 * i))
