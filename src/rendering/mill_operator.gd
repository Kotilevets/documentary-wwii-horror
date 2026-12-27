extends "res://src/rendering/depot_operator.gd"
## Right hand lifts the wired microphone from its recess. The other
## hand stays on the left earcup from the end of tuning to final rest.
const LIPS := Vector3(0,-0.042,-0.099)
const CRADLE := Vector3(0.411,0.081,0.039)
const HEAD := Vector3(0,0.106,0)
const OUTLET := Vector3(0.351,0.026,0.113)
const ONSETS := [42.05,44.35,46.85]
# Voiced energy at the centre of each 50 ms interval.
const SYLLABLES := [
	[1,10,18,30,39,61,86,36,13,5,2,1,1,2,35,100,53,44,39,44,36,24,9,3,1,0],
	[1,32,24,91,73,46,70,28,95,74,37,43,78,93,71,7,55,7,3,1,2,55,100,70,52,67,58,15,6,1,1,0],
	[1,17,59,81,100,28,51,98,47,19,7,3,2,1,44,92,87,62,31,24,23,28,21,3,1,0]
]
const LINKS := 16
var handset := Node3D.new()
var _cord := MultiMesh.new()


func connect_set(box: Node3D) -> void:
	var tray := box.get_node("RadioLining")
	tray.add_child(handset)
	handset.name = "Microphone"
	Kit.new().fit_radio(handset)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.079,0.073,0.061)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.004
	tube.bottom_radius = 0.004
	tube.height = 1.0
	tube.radial_segments = 7
	tube.rings = 0
	tube.material = material
	_cord.transform_format = MultiMesh.TRANSFORM_3D
	_cord.mesh = tube
	_cord.instance_count = LINKS
	var wire := MultiMeshInstance3D.new()
	wire.multimesh = _cord
	wire.name = "MicrophoneLead"
	wire.visibility_range_end = 18.0
	wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tray.add_child(wire)
	stow()


func stow() -> void:
	handset.transform = Transform3D(Basis(Vector3.RIGHT,-PI*0.5),CRADLE)
	_cable(0)
	preload("res://src/rendering/performance84.gd").guard_mouth(_head,-.1,.0)


func _cable(lift: float) -> void:
	var tip := handset.transform * Vector3(0,-0.086,0)
	var point := OUTLET
	var sag := Vector3(-0.02,-0.026,-0.02).lerp(Vector3(0.045,-0.188,0.082),lift)
	for i in LINKS:
		var k := (i+1.0)/LINKS
		var next := OUTLET.lerp(tip,k)+sag*(4.0*k*(1.0-k))
		next.y = maxf(0.032,next.y)
		var axis := next-point
		var frame := Basis(Quaternion(Vector3.UP,axis.normalized()))
		frame.y *= axis.length()+0.001
		_cord.set_instance_transform(i,Transform3D(frame,point.lerp(next,0.5)))
		point = next


static func _jaw(t: float) -> float:
	for i in ONSETS.size():
		var tick: float = (t-ONSETS[i])*20.0-0.5
		var envelope: Array = SYLLABLES[i]
		if tick>=0 and tick<envelope.size()-1:
			var j := int(tick)
			return lerpf(envelope[j],envelope[j+1],tick-j)/100.0
	return 0.0


func transmit(t: float, dt: float, crate: Node3D, radio: Node3D) -> void:
	grip = 0.0
	worn = 1.0
	_march.backing = false
	var take := _window(t,40.07,40.91,49.78,50.46)
	var lean := _window(t,40.0,40.78,41.00,41.86)+_window(t,48.81,49.61,49.83,50.50)
	var up := _window(t,40.93,41.95,48.71,49.76)
	var say := _jaw(t)
	var attention := _window(t,41.65,42.08,48.38,48.84)
	var bend := 0.14 + 0.78*lean + attention*(0.024+0.019*sin(2.4*t))
	var yaw := -0.14+0.08*sin(26.0*1.63)+attention*(0.22+0.053*sin(t*3.05))
	var pitch := -0.07-0.31*lean+attention*(0.10+0.029*cos(5.0*t)-0.026*say)
	gait.brace = Vector4(bend,0,-0.15*lean,0)
	gait.look_towards(yaw,pitch)
	gait._physics_process(dt)
	gait._patrol.face(Vector2(yaw,pitch))
	_head.rotate_object_local(Vector3.BACK,0.10-0.085*up)
	_expression(dt,0,bend,yaw)
	preload("res://src/rendering/performance84.gd").guard_mouth(_head,t,0.64*say)
	gear.advance(dt,gait.cycle_fraction(),0.0,0.0,false)
	radio.wear(_head.global_transform,1.0)
	contact_error = 0
	_reach(false,radio.ear(false),_head.global_basis.y,1.0)
	var aim := _head.global_basis * Basis(Vector3.BACK,0.37) * Basis(Vector3.RIGHT,-0.03)
	var mouthpiece := _head.to_global(LIPS+Vector3(0.035,-0.018,-0.114))
	var hold := crate.to_local(mouthpiece-aim*HEAD)
	var centre := CRADLE.lerp(hold,up)+Vector3(0.075,0.062,0.026)*sin(PI*up)
	var turn := Basis(Vector3.RIGHT,-PI*0.5).slerp(crate.global_basis.inverse()*aim,up)
	handset.transform = Transform3D(turn,centre)
	_cable(up)
	_reach(true,handset.global_position,handset.global_basis.y,take)


class Kit extends "res://src/rendering/radio_case.gd":
	func fit_radio(mic: Node3D) -> void:
		_place(mic,"CarbonHandset",Vector3.ZERO,20,_microphone)
		_place(mic.get_parent(),"HandsetSocket",OUTLET,20,_plug)

	func _plug() -> void:
		_board(Vector3.ZERO,Vector3(0.029,0.017,0.029),0.27)
		_board(Vector3.UP*0.013,Vector3(0.015,0.021,0.015),0.042)

	func _microphone() -> void:
		_turn_profile(Vector3.ZERO,PackedVector2Array([
			Vector2(0.004,-0.087),Vector2(0.009,-0.079),Vector2(0.011,-0.067),
			Vector2(0.024,-0.064),Vector2(0.024,-0.057),Vector2(0.02,-0.056),
			Vector2(0.017,0.051),Vector2(0.024,0.054),Vector2(0.024,0.072)
		]),PackedFloat32Array([0.3,0.9,1.3,2.7,1.1,0.7,1.2,2.6]),1.0,0.082)
		_board(Vector3(-0.019,0.032,0),Vector3(0.01,0.05,0.018),0.19)
		_disc(HEAD-Vector3.BACK*0.031,0.031,0.012,0.21)
		_disc(HEAD-Vector3.BACK*0.019,0.046,0.036,0.045)
		_disc(HEAD+Vector3.BACK*0.017,0.045,0.008,0.269)
		_disc(HEAD+Vector3.BACK*0.025,0.038,0.005,0.016)
		for i in 7:
			var y := (i-3)*0.009
			_board(HEAD+Vector3(0,y,0.032),Vector3(2*sqrt(0.037*0.037-y*y),0.004,0.004),0.186)
		for i in 3:
			_board(HEAD+Vector3((i-1)*0.011,0,-0.032),Vector3(0.005,0.032,0.003),0.024)
