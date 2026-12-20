extends Node3D
## An empty zinc pail hanging on the boarded window. Animate the two
## halves of the Dust study around the centres of its original rivets.
const Studies := preload("res://src/rendering/study_props.gd")
const WALL := Vector3(-6,1.49,-92.46)
const HOOK := Vector3(-5.69,1.49,-92.46)
const AXLE := Vector3(0,0.24,0)
const HUB := Vector3(0,0.13,0)
const RELEASE := 0.13
const FALL := 0.476
const HIT := RELEASE + FALL
const HOP := 0.19
const ROLL := 1.07
const GRAVITY := 9.81
var dust_model := false
var centre := Node3D.new()
var bail: MeshInstance3D
var drum: MeshInstance3D
var _shade: Decal
var _sides: PackedVector3Array
var _wire: PackedVector3Array


func _ready() -> void:
	var maker := Smith.new()
	maker._place(self, "BentPeg", WALL, 25.0, maker.peg)
	maker.parts = Studies.read_parts(Studies.DIR+"can.glb", Studies.SIZES.can,4096)
	var zinc := false
	var grip := false
	for part: Dictionary in maker.parts:
		zinc = zinc or part.label == "pail"
		grip = grip or part.label == "bail"
	dust_model = zinc and grip
	if not dust_model:
		maker.parts.clear()
	centre.name = "Vessel"
	add_child(centre)
	var label := "DustPail" if dust_model else "StockPail"
	maker._place(centre,label,Vector3.ZERO,25.0,maker.vessel.bind(false))
	maker._place(centre,label+"Bail",AXLE,25.0,maker.vessel.bind(true))
	drum = centre.get_child(0)
	bail = centre.get_child(1)
	for piece: MeshInstance3D in [drum,bail]:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sides = drum.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_wire = bail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_shade = Studies.contact(self,"PailShade",Vector3.ZERO,Vector2(0.52,0.42))
	sample(-1.0)


# The ear, rolled lip and grip can all be the low point at different times.
static func low(points: PackedVector3Array, pose: Transform3D) -> float:
	var normal := pose.basis.transposed().y
	var bottom := INF
	for p in points:
		bottom = minf(bottom, normal.dot(p))
	return bottom + pose.origin.y


func sample(age: float) -> void:
	var t := maxf(0,age-RELEASE)
	var slip := smoothstep(0.036,RELEASE,age)
	var air := minf(t,FALL)
	var after := maxf(0.0,t-FALL)
	var bounce := minf(HOP,after)
	var u := clampf((after-HOP)/ROLL,0.0,1.0)
	var spin := 1.0-(1.0-u)*(1.0-u)
	var pitch := 1.46 * air / FALL
	pitch += (0.078 + 0.16*sin(after*24.0)*exp(-6.3*after)) * smoothstep(0.0,0.074,after)
	var wobble := exp(-4.3*after)*(1.0-smoothstep(0.52,1.2,after))
	var roll := 0.11*air + 2.85*spin
	var twist := -PI/2 + roll
	var rot := Basis(Vector3.FORWARD,pitch)*Basis(Vector3.UP,twist)
	var swing := -0.75*smoothstep(0,FALL,t) + 1.05*smoothstep(0,HOP,after)
	swing += 1.75*smoothstep(0.19,0.93,after) + 0.54*wobble*sin(27.5*after)
	bail.rotation.x = swing
	var p := HOOK-Vector3.UP*0.278
	p += Vector3(0.048,0.012,0.0)*slip
	p += Vector3(1.42,0.115,0.42)*air
	p.y -= 0.5*GRAVITY*air*air
	p += Vector3(0.53,0,0.71)*bounce
	p.z += 0.155*2.85*spin
	centre.transform = Transform3D(rot, -(rot*HUB))
	var ground := 0.003 - minf(low(_sides,centre.transform), low(_wire,centre.transform*bail.transform))
	if after > 0.0:
		p.y = ground + 0.5*GRAVITY*bounce*(HOP-bounce)
		p.y += 0.012*absf(sin(29.0*after))*wobble
	else:
		p.y = maxf(p.y,ground)
	centre.position += p
	if _shade:
		_shade.visible = p.y < 0.45
		_shade.position = Vector3(p.x,0.001,p.z)


class Smith extends "res://src/rendering/hamlet.gd":
	var parts: Array

	func peg() -> void:
		_board(Vector3(0.112,0,0), Vector3(0.026,0.142,0.083), IRON)
		_board(Vector3(0.223,-0.017,0), Vector3(0.206,0.015,0.016),0.095)
		_board(Vector3(0.31,-0.009,0),Vector3(0.015,0.028,0.016),0.061)
		for s: float in [-1,1]:
			_board(Vector3(0.128,s*0.049,0),Vector3(0.013,0.014,0.014),0.18)


	func vessel(handle: bool) -> void:
		if parts.is_empty():
			if handle:
				_handle(Vector3.ZERO,Basis.IDENTITY,0.171,0.007,22)
				_board(Vector3(0,0.171,0),Vector3(0.1,0.022,0.021),0.094)
			else:
				_turn_profile(Vector3.ZERO,PackedVector2Array([Vector2(0.0,0.002),Vector2(0.11,0.002),
						Vector2(0.149,0.249),Vector2(0.155,0.255),Vector2(0.147,0.26),
						Vector2(0.143,0.252),Vector2(0.106,0.01),Vector2(0,0.01)]),
						PackedFloat32Array([0.52,1,1.4,1.3,1,0.63,0.35]),1.0,0.238)
				for s: float in [-1,1]:
					_board(Vector3(0.158*s,0.24,0),Vector3(0.035,0.026,0.035),0.185)
			return
		for part: Dictionary in parts:
			if (part.label in ["bail","grip"]) != handle:
				continue
			var pose: Transform3D = part.pose
			var normals := pose.basis.inverse().transposed()
			var points: PackedVector3Array = part.raw[Mesh.ARRAY_VERTEX]
			var dirs: PackedVector3Array = part.raw[Mesh.ARRAY_NORMAL]
			var mat := part.material as BaseMaterial3D
			var tone := 0.19 if not mat else clampf(mat.albedo_color.srgb_to_linear().get_luminance(),0.053,0.58)
			for index: int in part.ids:
				var p := pose*points[index]
				var v := tone*(0.84 + 0.09*sin(49.0*p.x+25.0*p.y) + 0.069*sin(65.0*p.z-27.0*p.y))
				_surface.set_color(Color(v,v,v))
				_surface.set_normal((normals*dirs[index]).normalized())
				_surface.add_vertex(p - (AXLE if handle else Vector3.ZERO))
