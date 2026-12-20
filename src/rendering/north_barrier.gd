extends Node3D
## North gate, outer face. The axle, crank and beam are one rigid part.
## The two existing gateposts carry the bearings. No gameplay collision.
const Runner := preload("res://src/rendering/supply_runner.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
const AXLE := Vector3(2.04,1.18,-104.35)
const PIN := Vector3(-0.334,-0.094,-0.424)
const CRANK := Vector3(2.117,0,-105.18)
const WATCH := Vector3(2.53,0,-105.47)
const OPEN := -86.0*PI/180.0
var lift := 0.0
var grip := 0.0
var contact_error := 0.0
var arm := Node3D.new()


func _ready() -> void:
	arm.name = "Boom"
	arm.position = AXLE
	add_child(arm)
	Fittings.new().install(self,arm)
	reset()


func handle() -> Vector3:
	return arm.to_global(PIN)


func reset() -> void:
	lift = 0.0
	grip = 0.0
	contact_error = 0.0
	arm.rotation.z = 0.0


static func _window(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))


func pose(t: float, dt: float, alert: float, guard: Runner) -> void:
	contact_error = 0.0
	lift = _window(t,19.70,22.10,28.90,31.30)
	arm.rotation.z = OPEN*lift
	if t<18.0:
		return
	var approach := Runner._distance(t,18.05,18.96)-Runner._distance(t,32.12,33.18)
	var step := Runner._distance(t,22.57,23.20)-Runner._distance(t,27.50,28.25)
	guard.position = Runner.STATIONS[0].lerp(CRANK,approach).lerp(WATCH,step)
	var yaw := PI+0.58*_window(t,18.0,18.31,18.64,19.04)
	yaw = lerp_angle(yaw,0.64,smoothstep(22.40,23.13,t))
	yaw = lerp_angle(yaw,2.24,smoothstep(23.62,25.79,t))
	yaw = lerp_angle(yaw,PI,smoothstep(27.27,28.32,t))
	yaw = lerp_angle(yaw,1.49,smoothstep(31.87,32.27,t))
	guard.rotation.y = lerp_angle(yaw,2.67,smoothstep(32.92,33.49,t))
	grip = _window(t,18.95,19.66,22.14,22.59)+_window(t,28.28,28.87,31.32,31.88)
	var wave := _window(t,22.79,23.19,23.68,24.17)
	var flinch := _window(alert,0.70,0.92,1.13,1.46)
	var blast := _window(alert,5.08,5.35,5.93,6.52)
	var duck := maxf(flinch,blast)
	var lean := grip*lerpf(0.42,0.05,lift)+0.12*step
	var bend := maxf(lean,duck*lerpf(0.67,0.28,grip))
	var scan := _window(t,23.51,24.61,25.06,26.70)
	var gaze := -0.29*grip+0.43*scan+0.08*step*sin(2.6*t)
	var bow := grip*lerpf(-0.54,-0.07,lift)+0.18*step-0.18*duck
	guard.gait.brace = Vector4(bend,0.0,0.0,0.0)
	guard.gait.look_towards(gaze,bow)
	guard.gait._physics_process(maxf(dt,0.0001))
	guard.gait.signal_hand(&"flank",wave,clampf(t-22.80,0,1))
	guard._expression(dt,duck,bend,gaze)
	guard.gear.advance(dt,guard.gait.cycle_fraction(),minf(1,guard.gait.speed/1.36),guard.gait.speed,false)
	if grip<=0.0:
		return
	var point := handle()
	Arms.reach(guard,true,guard.to_local(point),guard.global_basis.inverse()*arm.global_basis.z,grip)
	if grip>=1.0:
		var sleeve := guard.gait._patrol._arms[1]
		var joint: Vector4 = sleeve.get_instance_shader_parameter(&"joint")
		var palm := sleeve.to_global(Vector3(joint.y,joint.z,joint.w))
		contact_error = point.distance_to(palm)


class Fittings extends "res://src/rendering/hamlet.gd":
	const WHITE := 0.73
	const DISC := Vector3(-2.04,0,0)
	const SIGN := Vector3(2.12,2.185,-103.80)
	const LANTERN := Vector3(2.0,2.865,-104.0)

	func install(frame: Node3D, beam: Node3D) -> void:
		_place(frame,"GateBearings",AXLE,52,_stand)
		_place(beam,"GateRail",Vector3.ZERO,52,_beam)
		_place(frame,"NorthSign",SIGN,48,_sign)
		_place(frame,"PostLantern",LANTERN,42,_lamp_cage)
		beam.get_node("GateRail").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		frame.get_node("GateBearings").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_type(frame,"Nordtor",SIGN+Vector3.BACK*0.034,0.205,0.0,0.044)
		for s: float in [-1,1]:
			_type(beam,"HALT",DISC+Vector3.BACK*0.107*s,0.078,PI if s<0 else 0.0,0.89)
		var wick := MeshInstance3D.new()
		wick.name = "OilWick"
		wick.position = LANTERN
		var glass := CylinderMesh.new()
		glass.top_radius = 0.078
		glass.bottom_radius = 0.084
		glass.height = 0.198
		glass.radial_segments = 12
		wick.mesh = glass
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0,0.92,0.73)
		glow.emission_enabled = true
		glow.emission = Color(1.0,0.95,0.84)
		glow.emission_energy_multiplier = 1.24
		wick.material_override = glow
		wick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wick.visibility_range_end = 48
		frame.add_child(wick)

	func _type(parent: Node3D, wording: String, p: Vector3, height: float, yaw: float, tone: float) -> void:
		var letters := TextMesh.new()
		letters.text = wording
		letters.font_size = 60
		letters.pixel_size = height/45.0
		letters.depth = 0.001
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color(tone,tone,tone)
		var face := MeshInstance3D.new()
		face.mesh = letters
		face.position = p
		face.rotation.y = yaw
		face.material_override = ink
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.visibility_range_end = 42
		parent.add_child(face)

	func _brace(a: Vector3, b: Vector3, width: float, depth: float, tone: float) -> void:
		var axis := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
		_board((a+b)*0.5,Vector3(width,a.distance_to(b),depth),tone,axis)

	# Castings, pins and enamel discs are all concentric around local Z.
	func _boss(p: Vector3, r: float, length: float, tone: float) -> void:
		_turn_profile(p,PackedVector2Array([Vector2(0,-length*0.5),Vector2(r,-length*0.5),
				Vector2(r,length*0.5),Vector2(0,length*0.5)]),
				PackedFloat32Array([0.96,0.72,1.0]),1,tone,Basis(Vector3.RIGHT,PI*0.5))

	func _stand() -> void:
		# Offset the cantilever pedestal so the counterweights can swing
		# all the way down in front of it. The opposite foot carries a fork.
		for dx: float in [0,-4.04]:
			var h := 1.18 if dx==0 else 1.01
			var foot := Vector3(dx,-1.18,0.174 if dx==0 else 0.0)
			_board(foot+Vector3.UP*h*0.5,Vector3(0.165,h,0.12),TIMBER)
			_board(foot+Vector3.UP*0.127,Vector3(0.202,0.251,0.133),IRON)
			for y: float in [0.35,0.82]:
				var unit := foot+Vector3.UP*y
				if dx!=0:
					_board(unit+Vector3.BACK*0.17,Vector3(0.171,0.091,0.245),EDGE)
				_board(unit,Vector3(0.180,0.072,0.133),IRON)
				_boss(unit+Vector3.FORWARD*0.071,0.023,0.014,0.24)
		_board(Vector3(0,-0.133,0.151),Vector3(0.20,0.323,0.096),IRON)
		_boss(Vector3(0,0,0.148),0.107,0.113,0.092)
		_boss(Vector3(0,0,0.087),0.068,0.022,EDGE)
		for s: float in [-1,1]:
			_board(Vector3(-4.04,-0.087,s*0.102),Vector3(0.118,0.203,0.026),IRON)
			_board(Vector3(-4.04,0.017,s*0.108),Vector3(0.113,0.052,0.019),0.24,
					Basis(Vector3.RIGHT,s*0.26))
		_board(Vector3(-4.04,-0.126,0),Vector3(0.21,0.098,0.238),0.104)
		_board(Vector3(-4.04,-0.073,0),Vector3(0.143,0.017,0.164),CHAR)

	func _sign() -> void:
		_board(Vector3.ZERO,Vector3(1.24,0.372,0.052),0.056)
		_board(Vector3.BACK*0.028,Vector3(1.197,0.329,0.007),WHITE)
		for x: float in [-0.563,0.563]:
			for y: float in [-0.124,0.124]:
				_boss(Vector3(x,y,0.034),0.011,0.007,IRON)
		for y: float in [-0.117,0.117]:
			_board(Vector3(-0.12,y,-0.041),Vector3(0.277,0.056,0.033),IRON)

	func _lamp_cage() -> void:
		_board(Vector3(0,-0.252,0),Vector3(0.318,0.028,0.318),IRON)
		_turn_profile(Vector3.ZERO,PackedVector2Array([Vector2(0.127,-0.24),Vector2(0.084,-0.174),
				Vector2(0.116,-0.132),Vector2(0.107,-0.092),Vector2(0.074,-0.088)]),
				PackedFloat32Array([0.72,0.95,0.52,1.20]),1,0.135)
		_turn_profile(Vector3.ZERO,PackedVector2Array([Vector2(0.072,0.091),Vector2(0.107,0.098),
				Vector2(0.108,0.137),Vector2(0.148,0.129),Vector2(0.048,0.184),
				Vector2(0.048,0.213),Vector2(0.006,0.213)]),
				PackedFloat32Array([0.82,1.26,0.43,1.0,0.75,1.12]),1,0.131)
		for i in 6:
			var p := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6.0)*0.09
			_board(p,Vector3(0.012,0.198,0.012),IRON)
		_board(Vector3.ZERO,Vector3(0.182,0.009,0.182),IRON)

	func _beam() -> void:
		_board(Vector3(-1.81,0,0),Vector3(4.76,0.128,0.105),WHITE)
		# Diagonal paint cuts on both faces. Keep the top stripe continuous.
		for i in 9:
			var x := -3.968+0.453*i
			var shade := 0.031+0.008*(i%3)
			for s: float in [-1,1]:
				var a := Vector3(x-0.155,-0.064,0.053*s)
				var u := Vector3(0.206,0,0)
				var v := Vector3(0.091,0.128,0)
				if s>0:
					_quad(a,a+v,a+v+u,a+u,shade)
				else:
					_quad(a,a+u,a+v+u,a+v,shade)
				_board(Vector3(x+0.045*s,0.064*s,0),Vector3(0.206,0.002,0.107),shade)
		for x: float in [-4.16,-3.65,-2.27,-1.81,-0.46]:
			_board(Vector3(x,0,0),Vector3(0.048,0.135,0.116),IRON)
			_boss(Vector3(x,0,0),0.015,0.124,0.198)
		# Tie rod and turnbuckle above the timber.
		for x: float in [-3.65,-0.46]:
			var pin := Vector3(x,0.094,0)
			_board(pin,Vector3(0.046,0.075,0.037),IRON)
			var crown := Vector3(-1.07,0.322,0)
			_brace(pin,crown,0.012,0.014,EDGE)
			_brace(pin.lerp(crown,0.26),pin.lerp(crown,0.35),0.023,0.027,0.076)
		_board(Vector3(-1.07,0.183,0),Vector3(0.032,0.286,0.04),IRON)
		for x: float in [-3.22,-2.78,-1.34,-0.89]:
			_boss(Vector3(x,0,0),0.052,0.121,0.07)
			_boss(Vector3(x,0,0),0.043,0.128,EDGE)
			_boss(Vector3(x,0,0),0.033,0.135,0.95)
		_boss(DISC,0.206,0.154,IRON)
		_boss(DISC,0.190,0.188,WHITE)
		_boss(DISC,0.167,0.204,0.034)
		# Fixed square on the shaft, a crank on its outer face and a grip
		# centred exactly at PIN, where the guard's glove is attached.
		_board(Vector3(0.256,0,0),Vector3(0.93,0.149,0.126),0.061)
		for x: float in [-0.152,0.159,0.314]:
			_boss(Vector3(x,0,0),0.021,0.15,EDGE)
		for i in 4:
			_board(Vector3(0.48+0.10*i,0,0),Vector3(0.092,0.237,0.168),0.062+0.013*(i%2))
		_board(Vector3(0.63,0,0),Vector3(0.422,0.066,0.181),IRON)
		_boss(Vector3(0,0,-0.042),0.05,0.35,0.099)
		_boss(Vector3(0,0,-0.098),0.108,0.060,0.157)
		_boss(Vector3(0,0,-0.133),0.073,0.012,0.048)
		_boss(Vector3(0,0,-0.227),0.067,0.066,IRON)
		_boss(Vector3(0,0,-0.266),0.031,0.023,0.223)
		var pin := Vector3(PIN.x,PIN.y,-0.225)
		_brace(Vector3(0,0,pin.z),pin,0.056,0.051,0.108)
		_boss(pin,0.042,0.067,EDGE)
		_boss(Vector3(PIN.x,PIN.y,-0.360),0.012,0.260,0.158)
		_boss(PIN,0.024,0.184,0.067)
		for side: float in [-1,1]:
			_boss(PIN+Vector3.BACK*side*0.093,0.028,0.012,0.215)
