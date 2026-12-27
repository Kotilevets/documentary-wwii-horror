extends Node3D
## A short timber vestibule around the boarded ground-floor window.
## Entirely outside the sound wall. The officer waits inside the return,
## pushes the leaf out and pulls the hold-open cord on his way back in.
const Runner := preload("res://src/rendering/supply_runner.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
const MEET := Vector3(-4.33,0,-92.46)
const INSIDE := Vector3(-5.362,0.02,-92.46)
const HINGE := Vector3(-4.965,0,-91.835)
const LAMP := Vector3(-4.716,2.025,-93.35)
const HANDLE := Vector3(-0.109,1.173,-0.956)
const CORD := Vector3(-5.545,1.923,-91.972)
const OPEN := -1.74
var lift := 0.0
var contact_error := 0.0
var door := Node3D.new()
var _officer: Runner
var _pull := Node3D.new()
var _rod := Node3D.new()


func build(man: Runner) -> void:
	_officer = man
	door.name = "PorchDoor"
	add_child(door)
	door.position = HINGE
	add_child(_pull)
	add_child(_rod)
	var wood := Joiner.new()
	wood.install(self,door,_pull,_rod)
	var uniform := man.gait._visual
	uniform.get_node("Helmet").hide()
	uniform.get_node("Cap").show()
	wood.trim(uniform)
	man.gear.bottle.hide()
	for pouch in man.gear.bags:
		pouch.hide()
	var face := man._head.material_override as ShaderMaterial
	face.set_shader_parameter(&"physique",Vector4(-2,3,-4,-1))
	face.set_shader_parameter(&"grooming",Vector4(49,0.64,1,2))
	preload("res://src/rendering/patrol_roster.gd").finish94(face, "dispatch_officer")
	face.set_shader_parameter(&"features",Vector4(3,3,2,-2))
	man._blink = 2.71
	reset()


func reset() -> void:
	_officer.hide()
	_officer.position = INSIDE
	_officer.rotation.y = -PI/2
	_officer.gait.silence()
	_officer.gait.rest()
	Arms.clear(_officer)
	contact_error = 0.0
	_move_door(0.0)


func _move_door(t: float) -> void:
	lift = smoothstep(15.62,16.99,t)*(1.0-smoothstep(32.06,33.67,t))
	door.rotation.y = OPEN*lift
	# The leather loop hangs from a guide on the inner jamb.
	var pull := smoothstep(31.45,31.76,t)*(1.0-smoothstep(31.83,32.10,t))
	_pull.position = CORD-Vector3.UP*(0.62+0.091*pull)
	_rod.position = CORD
	_rod.scale.y = CORD.y-_pull.position.y


func _grasp(point: Vector3, along: Vector3, weight: float) -> void:
	var man := _officer
	Arms.reach(man,false,man.to_local(point),man.global_basis.inverse()*along,weight)
	if weight>=1.0:
		var arm := man.gait._patrol._arms[0]
		var grip: Vector4 = arm.get_instance_shader_parameter(&"joint")
		var actual := arm.to_global(Vector3(grip.y,grip.z,grip.w))
		contact_error = actual.distance_to(point)


func pose(t: float, dt: float) -> void:
	contact_error = 0.0
	_move_door(t)
	var man := _officer
	man.visible = t>=15.0 and t<33.80
	if not man.visible:
		return
	var walk := Runner._distance(t,16.10,18.41)-Runner._distance(t,30.24,31.99)
	man.position = INSIDE.lerp(MEET,walk)
	man.position.y = 0.02*(1.0-smoothstep(0.39,0.67,walk))
	man.rotation.y = lerpf(-PI/2,PI/2,smoothstep(29.0,30.15,t))
	var push := smoothstep(15.04,15.41,t)*(1.0-smoothstep(15.92,16.30,t))
	var tug := smoothstep(31.09,31.44,t)*(1.0-smoothstep(31.82,32.23,t))
	var turn := smoothstep(28.72,29.24,t)*(1.0-smoothstep(29.40,30.15,t))
	var aim := 0.36*push + 0.29*tug + 0.52*turn
	aim += 0.28*smoothstep(16.52,17.41,t)*(1.0-smoothstep(18.31,19.12,t))
	var lean := 0.073*push + 0.055*tug
	man.gait.brace = Vector4(lean,0,0,0)
	var inspect := smoothstep(21.06,21.92,t)*(1.0-smoothstep(25.40,26.15,t))
	man.gait.look_towards(aim,-0.27*push-0.31*tug-0.14*turn-0.46*inspect)
	man.gait._physics_process(dt)
	man._expression(dt,0.0,lean,aim)
	man.gear.advance(dt,man.gait.cycle_fraction(),minf(1,man.gait.speed/1.36),man.gait.speed,false)
	if push>0:
		_grasp(door.to_global(HANDLE),Vector3.UP,push)
	elif tug>0:
		_grasp(_pull.global_position,Vector3.UP,tug)


class Joiner extends "res://src/rendering/hamlet.gd":
	func install(root: Node3D, leaf: Node3D, pull: Node3D, rod: Node3D) -> void:
		_place(root,"DispatchPorch",Vector3(-6,0,-92.46),52,_porch)
		_place(leaf,"CommandPostDoor",Vector3.ZERO,52,_leaf)
		_place(root,"DoorLamp",LAMP,42,_porch_lamp)
		_place(pull,"DoorLoop",Vector3.ZERO,22,_loop)
		_place(rod,"DoorCord",Vector3.ZERO,22,_cord)
		root.get_node("DispatchPorch").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		leaf.get_node("CommandPostDoor").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var letters := TextMesh.new()
		letters.text = "Kommandantur"
		letters.font_size = 60
		letters.pixel_size = 0.00365
		letters.depth = 0.002
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color(0.029,0.029,0.029)
		var label := MeshInstance3D.new()
		label.name = "Kommandantur"
		label.mesh = letters
		label.position = Vector3(-4.823,2.274,-92.46)
		label.rotation.y = PI/2
		label.material_override = ink
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.visibility_range_end = 48
		root.add_child(label)
		var lamp := MeshInstance3D.new()
		lamp.name = "PorchGlass"
		lamp.position = LAMP
		var glass := CylinderMesh.new()
		glass.top_radius = 0.066
		glass.bottom_radius = 0.080
		glass.height = 0.19
		glass.radial_segments = 12
		lamp.mesh = glass
		var wick := StandardMaterial3D.new()
		wick.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wick.albedo_color = Color(1.0,0.91,0.73)
		wick.emission_enabled = true
		wick.emission = Color(1.0,0.91,0.73)
		wick.emission_energy_multiplier = 1.24
		lamp.material_override = wick
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.visibility_range_end = 46
		root.add_child(lamp)


	func trim(model: Node3D) -> void:
		_place(model.get_node("Cap"),"CapBraid",Vector3.ZERO,24,_braid)
		_place(model.get_node("Coat"),"OfficerBars",Vector3.ZERO,24,_bars)


	func _pin(p: Vector3, radius: float, length: float, tone: float, axis := Vector3.RIGHT) -> void:
		_turn_profile(p,PackedVector2Array([Vector2(0,-length*0.5),Vector2(radius,-length*0.5),
				Vector2(radius,length*0.5),Vector2(0,length*0.5)]),
				PackedFloat32Array([1.0,0.78,1.0]),1,tone,Basis(Quaternion(Vector3.UP,axis)))


	func _bar(a: Vector3, b: Vector3, d: float, tone: float) -> void:
		_board((a+b)*0.5,Vector3(d,a.distance_to(b),d),tone,Basis(Quaternion(Vector3.UP,a.direction_to(b))))


	func _braid() -> void:
		for i in 12:
			var a := (i-6)*0.19
			var b := a+0.19
			for y: float in [-0.017,-0.012]:
				_bar(Vector3(0.126*sin(a),y,-0.14*cos(a)),Vector3(0.126*sin(b),y,-0.14*cos(b)),0.004,0.47)
		_pin(Vector3(0,0.01,-0.146),0.018,0.011,0.57,Vector3.FORWARD)
		_pin(Vector3(0,0.01,-0.153),0.011,0.004,0.049,Vector3.FORWARD)


	func _bars() -> void:
		for side: float in [-1,1]:
			for z: float in [-0.023,0.024]:
				_bar(Vector3(side*0.105,0.529,z),Vector3(side*0.25,0.475,z),0.007,0.58)
			for i in 2:
				_pin(Vector3(side*(0.16+i*0.046),0.51-0.017*i,0),0.011,0.009,0.49,Vector3.UP)
		for j in 4:
			_board(Vector3(-0.071-0.016*j,0.345,-0.157+0.007*j),
					Vector3(0.016,0.026,0.011),0.51 if j%2==0 else 0.14,Basis(Vector3.UP,0.38))


	func _porch() -> void:
		# +X faces the street. The false back clears the old 15 cm deep sill.
		_board(Vector3(0.166,1.10,0),Vector3(0.022,2.20,1.52),0.018)
		_board(Vector3(0.725,0.008,0),Vector3(1.17,0.024,1.60),TIMBER)
		for j in 9:
			_board(Vector3(0.183,1.064,0.14*(j-4)),Vector3(0.009,2.09,0.136),0.023+0.006*(j%3))
		for y: float in [0.18,1.47]:
			_board(Vector3(0.194,y,0),Vector3(0.026,0.089,1.48),0.052)
		for s: float in [-1,1]:
			for i in 12:
				_board(Vector3(0.5,0.098+i*0.19,s*0.71),Vector3(1.0,0.186,0.081),0.086+0.021*(i%3))
			_board(Vector3(0.11,1.13,s*0.759),Vector3(0.197,2.26,0.062),0.17)
			_board(Vector3(0.914,1.213,s*0.76),Vector3(0.184,2.43,0.172),0.162)
			_board(Vector3(0.943,1.047,s*0.646),Vector3(0.094,2.09,0.124),TIMBER)
			for y: float in [0.285,1.793]:
				if s>0:
					_board(Vector3(1.034,y,0.694),Vector3(0.065,0.049,0.105),IRON)
			_board(Vector3(1.027,1.20,s*0.776),Vector3(0.064,2.40,0.171),0.115)
			_board(Vector3(1.064,1.21,s*0.70),Vector3(0.014,2.42,0.025),EDGE)
			_board(Vector3(1,0.158,s*0.786),Vector3(0.194,0.316,0.189),0.071)
			_board(Vector3(0.54,0.158,s*0.783),Vector3(0.891,0.316,0.128),0.071)
			_board(Vector3(0.817,2.025,s*0.784),Vector3(0.49,0.084,0.178),IRON)
			_bar(Vector3(0.75,1.81,s*0.904),Vector3(1.229,2.476,s*0.904),0.054,IRON)
			for y: float in [0.328,1.836]:
				_pin(Vector3(1.071,y,s*0.752),0.021,0.029,0.24)
		# Pulley returning a leather loop to the hold-open catch.
		_board(Vector3(0.454,1.93,0.59),Vector3(0.061,0.071,0.191),IRON)
		_pin(Vector3(0.454,1.918,0.484),0.034,0.024,EDGE,Vector3.BACK)
		_bar(Vector3(0.454,1.931,0.484),Vector3(0.855,2.046,0.611),0.006,0.37)
		_board(Vector3(0.931,2.25,0),Vector3(0.231,0.394,1.78),TIMBER)
		_board(Vector3(0.706,2.454,0),Vector3(1.423,0.074,1.98),0.072)
		for i in 8:
			_board(Vector3(0.17*i+0.074,2.571-0.017*i,0),Vector3(0.173,0.047,2.10),0.124+0.009*(i%2),
					Basis(Vector3.BACK,-0.1))
		_board(Vector3(1.389,2.444,0),Vector3(0.093,0.088,2.17),IRON)
		# Double rolled enamel edge and four bright screws.
		_board(Vector3(1.107,2.274,0),Vector3(0.12,0.322,1.935),IRON)
		_board(Vector3(1.167,2.274,0),Vector3(0.011,0.305,1.91),0.79)
		for s: float in [-1,1]:
			_board(Vector3(1.174,2.274+s*0.134,0),Vector3(0.002,0.006,1.87),IRON)
			_board(Vector3(1.174,2.274,s*0.934),Vector3(0.002,0.27,0.006),IRON)
			for y: float in [-1,1]:
				_pin(Vector3(1.178,2.274+y*0.095,s*0.896),0.011,0.005,0.16)


	func _porch_lamp() -> void:
		_board(Vector3(-0.355,0.015,0),Vector3(0.105,0.291,0.105),IRON)
		_board(Vector3(-0.172,0.138,0),Vector3(0.41,0.029,0.028),IRON)
		_bar(Vector3(-0.328,-0.024,0),Vector3(-0.153,0.135,0),0.018,IRON)
		_pin(Vector3(0,0.119,0),0.04,0.053,EDGE,Vector3.UP)
		_pin(Vector3(0,0.096,0),0.12,0.018,IRON,Vector3.UP)
		_pin(Vector3(0,-0.105,0),0.089,0.029,IRON,Vector3.UP)
		for i in 6:
			_board(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6)*0.084,Vector3(0.009,0.198,0.01),IRON)


	func _leaf() -> void:
		_board(Vector3(0,1.038,-0.623),Vector3(0.043,2.015,1.227),0.079)
		for s: float in [-1,1]:
			for y: float in [0.152,0.959,1.924]:
				_board(Vector3(s*0.028,y,-0.623),Vector3(0.022,0.20,1.22),TIMBER)
			for z: float in [-0.099,-0.623,-1.147]:
				_board(Vector3(s*0.027,1.038,z),Vector3(0.026,2.015,0.151),TIMBER)
			for z: float in [-0.361,-0.885]:
				for y: float in [0.557,1.445]:
					var h := 0.6 if y<0.7 else 0.752
					_board(Vector3(s*0.023,y,z),Vector3(0.018,h-0.068,0.302),0.107)
					for side: float in [-1,1]:
						_board(Vector3(s*0.028,y,z+side*0.177),Vector3(0.019,h,0.012),EDGE)
						_board(Vector3(s*0.028,y+side*h*0.5,z),Vector3(0.019,0.012,0.36),EDGE)
			_board(Vector3(s*0.043,HANDLE.y,HANDLE.z),Vector3(0.022,0.267,0.074),IRON)
			_pin(Vector3(s*absf(HANDLE.x),HANDLE.y,HANDLE.z),0.014,0.199,0.31,Vector3.UP)
			for side: float in [-1,1]:
				_pin(Vector3(s*0.074,HANDLE.y+0.092*side,HANDLE.z),0.013,0.072,0.256)
		for y: float in [0.285,1.793]:
			_pin(Vector3(0.026,y,0.015),0.026,0.152,0.061,Vector3.UP)
			_board(Vector3(0.047,y,-0.084),Vector3(0.011,0.085,0.212),0.059)
			for z: float in [-0.082,-0.156]:
				_pin(Vector3(0.056,y,z),0.013,0.018,EDGE)


	func _loop() -> void:
		for s: float in [-1,1]:
			for end: float in [-1,1]:
				_bar(Vector3(0,0.085*end,0),Vector3(0.032*s,0.053*end,0),0.009,0.159)
			_board(Vector3(0.032*s,0,0),Vector3(0.009,0.106,0.009),0.159)
		_pin(Vector3(0,0.082,0),0.016,0.026,0.221,Vector3.UP)


	func _cord() -> void:
		_board(Vector3(0,-0.46,0),Vector3(0.006,0.922,0.006),0.31)
