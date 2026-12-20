extends Node3D
## Powered head saw. All travel is sampled from one clock, including the
## belt stitches and chip trajectories. The machine has no gameplay clock.
const Vapour := preload("res://src/rendering/garrison_vapour.gd")
const ARBOR := Vector3(3.4, 0.966, -2.86)
const WHEEL := Vector3(6.7, 0.774, -2.278)
const STACK := Vector3(-4.82, 8.44, -4.18)
const FEED := 0.52
const LENGTH := 2.64
const RPM := 435.0
const PULLEY := 0.126
const DRIVE := 0.286
const CHIP_COUNT := 164
const Wear := preload("res://src/rendering/road_wear.gd")
# Local grain travels with a moving timber. Fixed room siding uses the
# vertical axis, sawn pieces are longitudinal along the direction of feed.
const GRAIN := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform bool siding = false;
uniform bool bark = false;
varying vec3 p;
varying vec3 axis;
void vertex() {
	p = VERTEX;
	axis = abs(NORMAL);
}
void fragment() {
	vec2 plane = axis.y > 0.7 ? p.xz : (axis.x > 0.7 ? p.zy : p.xy);
	if (siding && p.y < 3.73 && axis.y < 0.2) {
		plane = plane.yx;
	}
	vec3 knot = texture(field, plane * 0.027).rgb;
	vec2 line = vec2(plane.x*0.058, plane.y*0.921 + 0.015*knot.r);
	float stripe = texture(field,line).g;
	float dark = texture(field,plane*0.42).b;
	float slope = clamp(0.61+stripe*0.59+dark*0.21,0.44,1.26);
	float shade = slope*(0.66+knot.g*0.55);
	if (bark) {
		shade *= clamp(0.22+texture(field,line*0.48).b*1.41,0.29,1.54);
	} else if (siding) {
		shade = mix(shade,1.0,step(0.53,COLOR.r));
		shade *= 0.68+0.32*smoothstep(0.1,1.0,p.y);
	}
	ALBEDO = vec3(COLOR.r*shade);
	ROUGHNESS = 0.93;
}
"""
const LAMPS := [Vector3(2.31, 2.91, -2.175), Vector3(5.86, 2.88, -2.33),
		Vector3(-2.6, 2.68, -2.42), Vector3(3.92, 2.66, -7.84)]
var _blade := Node3D.new()
var _wheel := Node3D.new()
var _belt: Array[Node3D] = []
var _feed: Array[Node3D] = []
var _slabs: Array[Node3D] = []
var _chips := MultiMeshInstance3D.new()
var _smoke := Vapour.new(Vapour.Kind.HEARTH, 0.47)


func _ready() -> void:
	var builder := Works.new()
	builder.install(self)
	_grain()
	add_child(_smoke)
	_smoke.position = STACK
	_build_dust()
	for i in LAMPS.size():
		_light(i)
	sample(0.0, 0.0)


func _grain() -> void:
	var shader := Shader.new()
	shader.code = GRAIN
	for key in ["Sawhouse", "SawPlant", "PineCant", "BarkSlab"]:
		var timber := ShaderMaterial.new()
		timber.shader = shader
		timber.set_shader_parameter(&"field", Wear.noise_tile())
		timber.set_shader_parameter(&"siding", key=="Sawhouse")
		timber.set_shader_parameter(&"bark", key=="BarkSlab")
		for item in find_children(key, "MeshInstance3D", true, false):
			item.material_override = timber


func _light(i: int) -> void:
	var bulb := MeshInstance3D.new()
	var glass := SphereMesh.new()
	glass.radius = 0.068
	glass.height = 0.164
	glass.radial_segments = 12
	glass.rings = 6
	bulb.mesh = glass
	bulb.name = "Glass%d" % i
	bulb.position = LAMPS[i]
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 1.2
	bulb.material_override = mat
	add_child(bulb)
	var lamp := OmniLight3D.new()
	lamp.set_meta(&"visual_bounce", true)
	lamp.name = "Pendant%d" % i
	add_child(lamp)
	lamp.position = bulb.position + Vector3.DOWN*0.115
	lamp.omni_range = 5.4 if i < 2 else 4.7
	lamp.omni_attenuation = 1.2
	lamp.light_energy = [1.23, 1.2, 1.09, 1.21][i]
	lamp.shadow_enabled = i == 0
	lamp.light_size = 0.13
	lamp.light_color = Color("fff3dc")


func focus() -> Vector3:
	return to_global(ARBOR + Vector3.UP * 0.49)


static func cutting(t: float) -> float:
	var cycle := fposmod(t, 10.0)
	return smoothstep(0.94, 1.57, cycle) * (1.0 - smoothstep(7.46, 8.06, cycle))


func sample(t: float, _dt: float) -> void:
	var angle := -t * (TAU * RPM / 60.0)
	_blade.rotation.z = angle
	_wheel.rotation.z = angle * PULLEY / DRIVE
	var hub := Vector3(ARBOR.x, ARBOR.y, WHEEL.z)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var n := Works.tangent(side)
		var a := hub + PULLEY*n
		var b := WHEEL + DRIVE*n
		var travel := fposmod(-angle*PULLEY*side, a.distance_to(b))
		_belt[i].position = a + a.direction_to(b)*travel
		_belt[i].rotation.z = atan2(b.y-a.y, b.x-a.x)
		# Each cant enters through the dark feed hood and leaves behind
		# the siding. Only the first offcut tips onto the lower outfeed.
		var x := -1.8 + fposmod(7.54 + i*5.2 - t*FEED, 10.4)
		_feed[i].position = Vector3(x, 1.264, ARBOR.z)
		var fall := 1.0 - smoothstep(1.12, 1.54, x)
		_slabs[i].position = Vector3(0,-0.265*fall,0.403*fall)
		_slabs[i].rotation.x = -1.41*fall
	_smoke.pose(t)
	_chips_at(t)


func _build_dust() -> void:
	var chip := BoxMesh.new()
	chip.size = Vector3(0.017,0.009,0.033)
	var fibre := StandardMaterial3D.new()
	fibre.albedo_color = Color("dcd3bc")
	chip.material = fibre
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = chip
	batch.instance_count = CHIP_COUNT
	_chips.multimesh = batch
	_chips.name = "FlyingChips"
	_chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chips.position = ARBOR
	add_child(_chips)


func _chips_at(t: float) -> void:
	# After a timber clears the saw, the chips already airborne finish
	# their own flight. Only the birth rate follows contact with the wood.
	var used := 0
	for i in CHIP_COUNT:
		var life := fposmod(t + float(i)*0.74/CHIP_COUNT, 0.74)
		var seed_value := float(i)*2.399963
		if cutting(t-life) <= fposmod(i*0.7381, 1.0):
			continue
		var velocity := Vector3(1.24+0.94*cos(seed_value), 1.11+0.83*sin(3.7*seed_value), 0.96*sin(seed_value))
		var p := Vector3(0.372,0.469,0) + velocity*life + Vector3.DOWN*4.905*life*life
		if p.y < 0.134 and p.z < 0.333:
			continue
		if p.y < -0.835:
			continue
		var turn := Basis(Vector3(0.4,0.2,0.7).normalized(), seed_value+life*13.7)
		var radius := 0.34+0.59*fposmod(i*0.3791, 1.0)
		_chips.multimesh.set_instance_transform(used, Transform3D(turn.scaled(Vector3.ONE*radius),p))
		used += 1
	_chips.multimesh.visible_instance_count = used


class Works extends "res://src/rendering/hamlet.gd":
	## Find an external tangent of the two pulleys in the drive plane.
	static func tangent(side: float) -> Vector3:
		var span := WHEEL - Vector3(ARBOR.x, ARBOR.y, WHEEL.z)
		var edge := span.normalized()
		var cosine := (PULLEY-DRIVE) / span.length()
		return edge*cosine + Vector3.BACK.cross(edge)*(side*sqrt(1.0-cosine*cosine))


	func install(root: Node3D) -> void:
		_place(root,"Sawhouse",Vector3.ZERO,64,_framing)
		_place(root,"SawPlant",Vector3.ZERO,47,_plant)
		for key in ["Sawhouse","SawPlant"]:
			root.get_node(NodePath(key)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_word(root)
		root.add_child(root._blade)
		root._blade.name = "Arbor"
		root._blade.position = ARBOR
		_place(root._blade,"HeadSaw",Vector3.ZERO,38,_saw)
		root.add_child(root._wheel)
		root._wheel.name = "Flywheel"
		root._wheel.position = WHEEL
		_place(root._wheel,"BeltDrive",Vector3.ZERO,38,_drive_wheel)
		for i in 2:
			var stitch := Node3D.new()
			root.add_child(stitch)
			root._belt.append(stitch)
			_place(stitch,"BeltJoint",Vector3.ZERO,29,_joint)
			var log_node := Node3D.new()
			root.add_child(log_node)
			root._feed.append(log_node)
			_place(log_node,"PineCant",Vector3.ZERO,42,_cant)
			var slab := Node3D.new()
			log_node.add_child(slab)
			root._slabs.append(slab)
			_place(slab,"BarkSlab",Vector3.ZERO,42,_bark)


	func _bar(a: Vector3, b: Vector3, width: float, depth: float, tone: float) -> void:
		var r := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
		_board((a+b)*0.5,Vector3(width,a.distance_to(b),depth),tone,r)


	func _pin(p: Vector3, radius: float, length: float, tone: float, axis := Vector3.BACK) -> void:
		_turn_profile(p,PackedVector2Array([Vector2(0,-length*0.5),Vector2(radius,-length*0.5),
				Vector2(radius,length*0.5),Vector2(0,length*0.5)]),
				PackedFloat32Array([1.0,0.81,1.0]),1,tone,Basis(Quaternion(Vector3.UP,axis)))


	func _word(root: Node3D) -> void:
		var text := TextMesh.new()
		text.text = "SÄGEWERK"
		text.font_size = 72
		text.pixel_size = 0.00735
		text.depth = 0.006
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color("191918")
		var letters := MeshInstance3D.new()
		letters.name = "MillSign"
		letters.mesh = text
		letters.position = Vector3(3.73,3.796,-2.036)
		letters.material_override = ink
		letters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(letters)


	func _badge() -> void:
		var p := Vector3(1.88,3.822,-2.039)
		for i in 14:
			var a := Basis(Vector3.BACK,i*TAU/14).x
			var b := Basis(Vector3.BACK,(i+1)*TAU/14).x
			_quad(p+a*0.051,p+b*0.051,p+b*0.177,p+a*0.177,CHAR)
			_triangle(p+a*0.177,p+b*0.177,p+b*0.238,CHAR)
		for i in 2:
			_board(p+Vector3(i*0.025,-0.25-i*0.043,0),Vector3(0.431,0.024,0.004),CHAR)


	func _pendant(p: Vector3) -> void:
		_bar(p,Vector3(p.x,4.11,p.z),0.015,0.015,IRON)
		_turn_profile(p,PackedVector2Array([Vector2(0,0.224),Vector2(0.055,0.224),Vector2(0.065,0.13),
				Vector2(0.183,0.058),Vector2(0.197,0.038),Vector2(0.197,0.026),Vector2(0.057,0.087)]),
				PackedFloat32Array([0.74,0.57,0.94,1.18,0.67,3.8]),1,0.133)
		for i in 4:
			var off := Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)*0.084
			_bar(p+off+Vector3.UP*0.065,p+off*0.73+Vector3.DOWN*0.095,0.008,0.008,IRON)
		_pin(p+Vector3.DOWN*0.094,0.067,0.011,0.069,Vector3.UP)


	func _framing() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 2707
		# Tie beams with king posts and opposing knee braces. The open gable
		# makes a second silhouette against the rafters at the far end.
		for z: float in [-2.47,-5.06,-7.61,-10.26]:
			_board(Vector3(3.43,4.08,z),Vector3(9.04,0.259,0.25),0.189)
			_board(Vector3(3.43,5.64,z),Vector3(0.229,3.15,0.225),0.133)
			for side: float in [-1,1]:
				var x := 3.43 + 4.04*side
				_board(Vector3(x,2.06,z),Vector3(0.29,4.08,0.29),0.174)
				_board(Vector3(x,0.26,z),Vector3(0.38,0.48,0.38),0.098)
				for y: float in [0.47,3.12,3.89]:
					_board(Vector3(x,y,z),Vector3(0.306,0.098,0.31),IRON)
					_pin(Vector3(x,y,z+0.157),0.025,0.021,0.34)
				_bar(Vector3(x,2.87,z),Vector3(x-side,4.06,z),0.164,0.21,0.146)
				_bar(Vector3(3.43+4.54*side,3.89,z),Vector3(3.43,7.176,z),0.26,0.258,0.191)
				_bar(Vector3(3.43,4.12,z),Vector3(x-1.67*side,5.47,z),0.193,0.16,0.162)
				_board(Vector3(x-2.085*side,4.906,z),Vector3(0.12,1.616,0.14),0.092)
				_board(Vector3(3.43+0.142*side,4.251,z+0.14),Vector3(0.075,0.59,0.028),IRON)
				_pin(Vector3(3.43+0.142*side,4.097,z+0.168),0.027,0.025,0.259)
		_board(Vector3(3.43,7.26,-6.39),Vector3(0.25,0.225,8.97),0.131)
		_board(Vector3(3.43,5.23,-2.47),Vector3(5.38,0.187,0.141),0.147)
		for side: float in [-1,1]:
			var angle := -0.627*side
			var turn := Basis(Vector3.BACK,angle)
			var peak := Vector3(3.43,7.27,-6.435)
			for i in 7:
				_board(peak+turn*Vector3(side*(0.26+i*0.842),0,0),Vector3(0.126,0.125,8.58),0.099)
			for i in 37:
				var q := peak+turn*Vector3(side*2.864,0.112,(i-18)*0.237)
				_board(q,Vector3(5.825,0.076,0.236),rng.randf_range(0.09,0.153),turn)
				_board(q+Vector3.BACK*0.116+turn.y*0.053,Vector3(5.834,0.057,0.034),0.19,turn)
			_board(peak+turn*Vector3(side*2.873,0.032,4.424),Vector3(5.879,0.254,0.14),0.236,turn)
			_board(Vector3(3.43+4.693*side,3.827,-6.447),Vector3(0.081,0.242,8.865),0.189)
			_board(Vector3(3.43+4.04*side,3.89,-6.42),Vector3(0.262,0.224,8.47),0.136)
		for i in 39:
			var x := -0.58+0.21*i
			var high := 7.09 - absf(x-3.43)*0.72
			_board(Vector3(x,high*0.5,-10.28),Vector3(0.204,high,0.075),rng.randf_range(0.086,0.169))
			if high > 5.32:
				_board(Vector3(x,(5.28+high)*0.5,-2.475),Vector3(0.203,high-5.28,0.078),rng.randf_range(0.155,0.242))
		for x: float in [0.43,3.43,6.43]:
			_window(Vector3(x,2.34,-10.167),0,false,0.26)
		for j in 24:
			_board(Vector3(3.43,0.121,-2.498-0.33*j),Vector3(8.04,0.152,0.326),rng.randf_range(0.087,0.146))
		# Sheltered engine-room, downspout, stone base, sliding doors.
		_board(Vector3(-4.175,0.258,-6.43),Vector3(6.98,0.51,7.83),0.183)
		_board(Vector3(-4.171,3.777,-6.44),Vector3(7.598,0.14,8.68),0.101,Basis(Vector3.BACK,0.092))
		for i in 34:
			var x := -7.535+i*0.204
			var h := 3.25+0.093*(x+7.534)
			_board(Vector3(x,h*0.5,-2.485),Vector3(0.201,h,0.139),rng.randf_range(0.103,0.203))
			_board(Vector3(x+0.091,h*0.5,-2.393),Vector3(0.028,h,0.05),0.194)
			_board(Vector3(x,0.218,-2.377),Vector3(0.208,0.394,0.151),rng.randf_range(0.114,0.196))
		for side: float in [-1,1]:
			var x := -2.617+side*0.751
			for j in 8:
				_board(Vector3(x+(j-3.5)*0.187,1.324,-2.30),Vector3(0.184,2.611,0.092),0.061+0.012*(j%3))
			for y: float in [0.19,2.49]:
				_board(Vector3(x,y,-2.22),Vector3(1.46,0.136,0.09),0.148)
			_bar(Vector3(x+side*0.651,0.24,-2.22),Vector3(x-side*0.651,2.464,-2.22),0.116,0.084,0.165)
			_pin(Vector3(-2.617+side*0.124,1.42,-2.12),0.046,0.21,0.24)
		_board(Vector3(-2.617,2.676,-2.226),Vector3(3.447,0.098,0.091),IRON)
		_window(Vector3(-6.034,1.756,-2.257),0,false,0.296)
		# Thick brick chimney courses and iron cap.
		for i in 23:
			var y := 3.48+i*0.204
			var span := 0.845-float(i)*0.009
			var ring := i in [0,1,19,21,22]
			var r := span+0.14 if ring else span
			_board(Vector3(STACK.x,y,STACK.z),Vector3(r,0.204,r),0.084 if ring else rng.randf_range(0.129,0.191))
			for j in 3:
				_board(Vector3(STACK.x+(j-1)*r/3,y,STACK.z+r*0.5),Vector3(r/3-0.009,0.19,0.021),rng.randf_range(0.119,0.206))
		for z: float in [-3.2,-7.8]:
			_bar(Vector3(STACK.x,7.41,STACK.z),Vector3(-1.1,4.11,z),0.017,0.017,IRON)
		_board(Vector3(STACK.x,8.174,STACK.z),Vector3(0.93,0.137,0.93),0.068)
		_pin(STACK+Vector3.DOWN*0.091,0.297,0.18,0.035,Vector3.UP)
		# The infeed shed hides the upstream end of the roller chains.
		_board(Vector3(8.58,3.515,-5.94),Vector3(2.77,0.155,7.81),0.126,Basis(Vector3.BACK,-0.26))
		for j in 12:
			_board(Vector3(7.448+j*0.212,1.545,-2.29),Vector3(0.205,3.05,0.112),0.098+0.021*(j%4))
		_board(Vector3(8.61,3.126,-2.285),Vector3(2.667,0.146,0.153),0.19)
		for x: float in [7.46,9.73]:
			_board(Vector3(x,1.596,-2.225),Vector3(0.15,3.18,0.154),0.116)
		# Whitewashed enamel sign. Its saw-tooth pictogram matches the order.
		var sign_at := Vector3(3.39,3.785,-2.113)
		_board(sign_at,Vector3(4.09,0.837,0.105),0.039)
		_board(sign_at+Vector3.BACK*0.057,Vector3(4.013,0.765,0.01),0.78)
		_badge()
		for x: float in [-1.935,1.935]:
			for y: float in [-0.305,0.305]:
				_pin(sign_at+Vector3(x,y,0.069),0.023,0.029,0.095)
		for p: Vector3 in LAMPS:
			_pendant(p)


	func _plant() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 21991
		# Sills, bearing caps, brass grease cups and paired iron feed rails.
		for x: float in [-0.05,1.29,2.56,3.39,4.22,5.48,6.94]:
			_board(Vector3(x,0.229,-2.896),Vector3(0.269,0.134,0.803),0.065)
			_board(Vector3(x,0.612,-2.903),Vector3(0.156,0.798,0.654),0.093)
			_board(Vector3(x,0.31,-2.533),Vector3(0.255,0.165,0.091),IRON)
			_pin(Vector3(x,0.31,-2.481),0.034,0.041,0.253)
		for z: float in [-3.233,-2.549]:
			_board(Vector3(3.46,0.905,z),Vector3(8.18,0.144,0.132),0.068)
			_board(Vector3(3.46,1.015,z),Vector3(8.16,0.075,0.094),0.201)
		for i in 21:
			var x := -0.244+0.364*i
			if absf(x-ARBOR.x) < 0.64:
				continue
			_pin(Vector3(x,1.019,-2.894),0.095,0.565,0.223)
			for z: float in [-2.549,-3.233]:
				_pin(Vector3(x,1.019,z),0.051,0.206,0.089)
				_pin(Vector3(x,1.019,z),0.025,0.225,0.362)
		for side: float in [-1,1]:
			_board(ARBOR+Vector3(0,0.12,0.163*side),Vector3(1.331,0.057,0.291),0.234)
			_board(ARBOR+Vector3(0,0,0.332*side),Vector3(0.282,0.225,0.178),0.122)
			_pin(ARBOR+Vector3(0,0,0.332*side),0.114,0.24,0.079)
			_pin(ARBOR+Vector3(0,0.144,0.332*side),0.041,0.111,0.228,Vector3.UP)
		# A sloping apron catches the slab below the outfeed.
		for i in 5:
			_board(Vector3(0.969,0.906,-2.548+0.125*i),Vector3(3.752,0.059,0.12),0.257+0.022*(i%3))
		_board(Vector3(0.977,0.987,-1.959),Vector3(3.801,0.196,0.063),0.129)
		for x: float in [0.2,1.34,2.591]:
			_bar(Vector3(x,0.338,-2.532),Vector3(x,0.881,-1.976),0.084,0.078,0.113)
		# Scattered planer chips collect in a mound below the machine.
		for i in 380:
			var a := rng.randf_range(0,TAU)
			var r := sqrt(rng.randf())
			var d := Vector3(4.233+1.62*r*cos(a),0.074+0.248*(1-r),-2.241+0.33*r*sin(a))
			_board(d,Vector3(0.098+0.079*rng.randf(),0.046,0.042),
					rng.randf_range(0.223,0.483),Basis(Vector3.UP,a*0.927)*Basis(Vector3.BACK,0.147*cos(6*a)))
		# Drive shafts, pulleys and leather belt. The blade and its pulley
		# occupy different Z planes on a shared spindle.
		var hub := Vector3(ARBOR.x,ARBOR.y,WHEEL.z)
		_pin(ARBOR+Vector3.BACK*0.163,0.073,1.153,0.175)
		_pin(hub,PULLEY,0.114,0.165)
		_pin(hub+Vector3.BACK*0.048,0.071,0.072,0.397)
		_pin(WHEEL+Vector3.FORWARD*0.521,0.061,1.267,0.204)
		_board(WHEEL+Vector3(0,-0.286,-0.264),Vector3(0.349,0.571,0.246),0.119)
		_pin(WHEEL+Vector3.FORWARD*0.232,0.127,0.22,0.085)
		for side: float in [-1,1]:
			var n := tangent(side)
			_bar(hub+n*PULLEY,WHEEL+n*DRIVE,0.023,0.093,0.089)
		for i in 2:
			var p := Vector3(6.817,0.91,-6.38-i*1.67)
			_pin(p,0.705,1.787,0.104,Vector3.RIGHT)
			for side: float in [-1,1]:
				_pin(p+Vector3.RIGHT*(0.711*side),0.728,0.088,0.055,Vector3.RIGHT)
			_pin(p+Vector3.UP*1.76,0.093,2.439,0.182,Vector3.UP)
		# Stickered cut boards under the rear rafters.
		for corner in [Vector3(0.34,0.197,-4.63),Vector3(1.71,0.197,-6.09),Vector3(1.11,0.197,-7.69)]:
			for i in 12:
				for j in 5:
					var p: Vector3 = corner + Vector3(0.077*cos(i*1.77+j),i*0.114+0.081,j*0.215)
					_board(p,Vector3(2.625,0.074,0.209),rng.randf_range(0.176,0.357))
				for side: float in [-1,1]:
					_board(corner+Vector3(side*1.14,i*0.114+0.022,0.44),Vector3(0.087,0.043,1.134),0.138)


	func _ring(r0: float, r1: float, z: float, thick: float, tone: float) -> void:
		for i in 48:
			var a := Basis(Vector3.BACK,i*TAU/48).x
			var b := Basis(Vector3.BACK,(i+1)*TAU/48).x
			var f := Vector3.BACK * (z+thick*0.5)
			var h := Vector3.BACK * (z-thick*0.5)
			_quad(f+a*r0,f+b*r0,f+b*r1,f+a*r1,tone)
			_quad(h+a*r0,h+a*r1,h+b*r1,h+b*r0,tone*0.78)
			_quad(f+a*r1,f+b*r1,h+b*r1,h+a*r1,tone*0.87)
			_quad(f+a*r0,h+a*r0,h+b*r0,f+b*r0,tone*0.52)


	func _saw() -> void:
		_ring(0.04,0.496,0,0.012,0.251)
		_ring(0.496,0.551,0,0.012,0.452)
		for i in 36:
			var a := Basis(Vector3.BACK,i*TAU/36).x
			var b := Basis(Vector3.BACK,(i+1)*TAU/36).x
			var tip := Basis(Vector3.BACK,(i+0.1)*TAU/36).x*0.608
			var c := a*0.549
			var d := b*0.549
			var f := Vector3.BACK*0.008
			_triangle(c+f,d+f,tip+f,0.68)
			_triangle(c-f,tip-f,d-f,0.46)
			_quad(c+f,tip+f,tip-f,c-f,0.79)
			_quad(d+f,d-f,tip-f,tip+f,0.286)
		for i in 9:
			var r := Basis(Vector3.BACK,i*TAU/9)
			_board(r*Vector3(0.437,0.01,0.007),Vector3(0.097,0.014,0.002),0.046,r)
			_pin(r*Vector3(0.384,0.01,0.007),0.011,0.004,0.055)
		_pin(Vector3.ZERO,0.115,0.128,0.084)


	func _drive_wheel() -> void:
		_ring(0.417,0.461,0.108,0.084,0.178)
		_ring(0.435,0.46,0.153,0.015,0.304)
		_ring(0.256,DRIVE,0,0.114,0.114)
		_pin(Vector3.BACK*0.102,0.103,0.172,0.114)
		_pin(Vector3.BACK*0.195,0.06,0.026,0.284)
		for i in 7:
			var r := Basis(Vector3.BACK,TAU*i/7.0)
			_board(r*Vector3(0.244,0,0.111),Vector3(0.373,0.056,0.054),0.16,r)
			_board(r*Vector3(0.169,0,0.051),Vector3(0.216,0.045,0.063),0.101,r)
			_pin(r*Vector3(0.387,0,0.148),0.018,0.032,0.318)


	func _joint() -> void:
		for i in 3:
			_board(Vector3(0.017*(i-1),0,0),Vector3(0.007,0.028,0.099),0.49)


	func _cant() -> void:
		# Three faces of the cant retain their bark. The fourth turns bright
		# when the near slab peels away on the far side of the saw.
		_board(Vector3(0,0,-0.112),Vector3(LENGTH,0.302,0.206),0.372)
		for i in 8:
			_board(Vector3(0,0.153,-0.024-0.0245*i),Vector3(LENGTH,0.01,0.0243),0.158+0.048*sin(i))
		for i in 15:
			_board(Vector3(0,0.018*(i-7),-0.008),Vector3(LENGTH*0.993,0.004,0.002),0.324+0.156*sin(i*7.44))
		for side: float in [-1,1]:
			for i in 5:
				_pin(Vector3((LENGTH*0.5+0.001*i)*side,0,-0.11),0.09-i*0.019,0.005,
						0.373 if i%2 else 0.289,Vector3.RIGHT)


	func _bark() -> void:
		_board(Vector3(0,0,0.039),Vector3(LENGTH,0.301,0.058),0.421)
		for i in 14:
			var a := (i-6.5)*0.169
			var turn := Basis(Vector3.RIGHT,a)
			var centre := Vector3(0,0,-0.005) + turn.z*0.179
			_board(centre,Vector3(LENGTH,0.034,0.021),0.092+0.031*sin(i*0.76),turn)
			_board(centre-turn.z*0.053,Vector3(LENGTH,0.032,0.093),0.208,turn)
			for j in 5:
				var x := 0.51*(j-2)+0.047*cos(i*3.71+j)
				var q := centre+Vector3.RIGHT*x+turn.z*0.012
				_board(q,Vector3(0.241+0.156*sin(i+j),0.007,0.003),0.076+0.028*sin(i+j*2.67),turn)
