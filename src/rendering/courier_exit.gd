extends Node3D
## The messenger uses the truck bed, the inner release and the rear bow as
## supports. The right glove and the sealed pouch are posed by the caller.
const NorthLorry := preload("res://src/rendering/north_lorry.gd")
const Field := preload("res://src/rendering/field_lorry.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
const HANDOFF := Vector3(9.64,0,-97.85)
const DECK := 1.102
const CATCH := Vector3(0.39,0.494,-0.12)
const RAIL := Vector3(0.56,2.035,2.823)
const TAKEOFF := 4.66
const LAND := 5.18
const SQUAT := 0.171
const DROP := DECK+0.80
const VERTICAL := (0.808-DROP)/(LAND-TAKEOFF)+4.905*(LAND-TAKEOFF)
var contact_error := 0.0
var clearance := 0.0
var grip := 0.0
var _truck: NorthLorry
var _man: Runner
var _shadow: Node3D
var _time := 0.0


func build(truck: NorthLorry, man: Runner) -> void:
	_truck = truck
	_man = man
	# A short field tunic. The standard greatcoat hangs almost to the
	# boots and catches under the courier when he folds into the bed.
	var cut := Runner.Tailor.SECTIONS.Coat.slice(5)
	_man.gait._patrol._coat.mesh = Runner.Tailor._surface(
			"Coat",cut,36,0.0,Enemy.Kind.SOLDIER,0.0,true)
	_shadow = man.get_node_or_null("BootShadow")
	Fittings.new().install(truck)
	reset()


func reset() -> void:
	_man.hide()
	_man.gait.rest()
	Arms.clear(_man)
	_truck.open_gate(0.0)
	grip = 0.0
	contact_error = 0.0
	clearance = 1.0
	_time = 0.0
	if _shadow:
		_shadow.position = Vector3.ZERO
		_shadow.show()


static func _pulse(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))


static func _gate(t: float) -> float:
	var u := clampf((t-1.32)/0.82,0.0,1.0)
	var hit := clampf((t-2.14)/0.24,0.0,1.0)
	return u*u - 0.049*sin(PI*hit)*(1.0-hit)


# Travel along the truck's +Z, then a short ballistic arc. The hips keep
# moving at contact. Decelerate to zero over the first deep knee bend.
static func _hips(t: float) -> Vector2:
	var z := 1.39+0.54*Runner._distance(t,0.07,0.94)
	z += 0.093*smoothstep(1.09,1.61,t)
	z += 0.453*Runner._distance(t,2.33,3.54)
	z += 0.168*smoothstep(3.43,4.23,t)
	var push := clampf((t-4.22)/(TAKEOFF-4.22),0,1)
	const SPEED := 1.48
	z += 0.5*SPEED*(TAKEOFF-4.22)*push*push
	z += SPEED*clampf(t-TAKEOFF,0,LAND-TAKEOFF)
	var brake := clampf((t-LAND)/0.236,0,1)
	z += SPEED*0.236*brake*(1.0-0.5*brake)
	z = lerpf(z,4.36,Runner._distance(t,5.87,6.99))
	var h := DECK+0.331-0.036*_pulse(t,0.72,1.16,1.51,1.94)
	h += 0.111*smoothstep(3.49,3.97,t)
	h += 0.358*smoothstep(4.17,TAKEOFF,t)
	if t>=TAKEOFF:
		var air := minf(t,LAND)-TAKEOFF
		h = DROP + VERTICAL*air - 4.905*air*air
	if t>=LAND:
		var sink := clampf(t-LAND,0,SQUAT)
		h += (VERTICAL-9.81*(LAND-TAKEOFF))*sink*(1.0-0.5*sink/SQUAT)
		h = lerpf(h,0.844,smoothstep(LAND+SQUAT,6.32,t))
	return Vector2(h,z)


func pose(t: float, dt: float) -> void:
	_time = t
	_man.show()
	_truck.open_gate(_gate(t))
	var hip := _hips(t)
	var stoop := 2.98*(1.0-smoothstep(4.12,4.91,t))
	var brace := stoop+0.55*_pulse(t,3.96,4.59,5.34,6.24)
	var absorb := _pulse(t,5.03,5.36,5.40,6.21)
	brace += 1.29*absorb
	var lean := 0.107*(1.0-smoothstep(3.76,4.79,t))
	var origin := Vector3(lean,hip.x-0.844+0.11*brace,hip.y+0.031*brace)
	_man.global_position = _truck.body.to_global(origin) if t<7 else HANDOFF
	_man.rotation.y = PI*0.5
	if _shadow:
		_shadow.visible = t>=5.07
		_shadow.position.y = -_man.global_position.y
	var aim := 0.31*_pulse(t,0,0.82,1.41,1.89) + 0.45*_pulse(t,2.61,3.18,3.56,4.03)
	aim -= 0.61*_pulse(t,5.92,6.61,6.83,7.66)
	var pitch := 0.327*(1.0-smoothstep(3.47,4.51,t))-0.32*_pulse(t,4.33,4.69,5.22,5.76)
	var gait := _man.gait
	gait.look_towards(aim,pitch)
	gait.brace = Vector4(brace,0,0,0)
	# Count the landings from the two planted feet, never the displacement
	# of the body while airborne or crouched in the bed.
	gait._last = _man.global_position
	gait._physics_process(maxf(dt,0.0001))
	_man._expression(dt,_pulse(t,5.13,5.21,5.26,5.38),minf(brace,1.0),aim)
	_man.gear.advance(dt,0.0,0.0,0.0,false)
	if t<7.36:
		_legs(t,hip,brace)
	_grasp(t)
	var head := _truck.body.to_local(_man._head.global_position)
	var outside := maxf(head.z-2.80,0)
	var below := maxf(2.19-head.y,0)
	clearance = Vector2(outside,below).length()-0.227


# Local, relative to the moving shoulder. Keep the seal outside the knee
# and let the weight swing forward as his boots meet the ground.
func bag_grip() -> Vector3:
	var t := _time
	var stride := _man.gait._patrol
	var shoulder := _man.gait._visual.transform*(stride._right_base*Stride.SHOULDER)
	var lift := 0.242*(1.0-smoothstep(4.17,4.70,t))+0.084*_pulse(t,4.94,5.34,5.48,5.89)
	var swing := 0.079*_pulse(t,4.08,4.61,4.73,5.19)-0.115*_pulse(t,5.02,5.34,5.41,5.86)
	return shoulder+Vector3(0.148,-0.425+lift,0.055+swing)


func _grasp(t: float) -> void:
	var release := _pulse(t,0.40,0.93,1.55,1.83)
	var rail := _pulse(t,2.74,3.26,3.86,4.22)
	grip = maxf(release,rail)
	contact_error = 0.0
	var key := _truck.gate.to_global(CATCH) if t<2.30 else _truck.body.to_global(RAIL)
	var target := _man.to_local(key)
	var stride := _man.gait._patrol
	var shoulder := _man.gait._visual.transform*(stride._left_base*(Stride.SHOULDER*Vector3(-1,1,1)))
	var spread := _pulse(t,4.02,4.88,5.12,5.86)
	var free := shoulder+Vector3(-0.15-0.28*spread,-0.374+0.29*spread,-0.04-0.12*spread)
	var along := Vector3.FORWARD.lerp(Vector3.LEFT,grip).normalized()
	Arms.reach(_man,false,free.lerp(target,grip),along,1.0-smoothstep(5.65,6.83,t))
	if grip>=1.0:
		var arm := stride._arms[0]
		var p: Vector4 = arm.get_instance_shader_parameter(&"joint")
		contact_error = arm.to_global(Vector3(p.y,p.z,p.w)).distance_to(key)


# Ankle coordinates in the vertical plane of each boot. Their supports
# move only during a swing, so crouching never slides a planted sole.
static func _foot(t: float, left: bool) -> Vector3:
	var z := 1.633 if left else 1.271
	var lift := 0.0
	for step: Vector3 in ([Vector3(0.65,1.03,2.067),Vector3(2.94,3.65,2.643)]
			if left else [Vector3(0.12,0.68,1.958),Vector3(2.36,2.91,2.406)]):
		var s := smoothstep(step.x,step.y,t)
		z = lerpf(z,step.z,s)
		lift += 0.077*sin(PI*s)
	var ankle := DECK+Stride.ANKLE+lift
	var angle := 0.0
	if t>=4.22:
		var start := 4.38 if left else 4.26
		var touch := LAND if left else LAND+0.07
		var progress := smoothstep(TAKEOFF-0.032 if left else 4.37,touch,t)
		z = lerpf(z,4.087 if left else 3.776,progress)
		angle = (-0.33 if left else -0.46)*_pulse(t,start,4.69,4.87,touch)
		ankle += -0.203*sin(angle)+Stride.ANKLE*(cos(angle)-1)
		ankle += (0.157 if left else 0.215)*_pulse(t,TAKEOFF if left else 4.39,4.89,4.90,touch)
		ankle -= DECK*smoothstep(4.83 if left else 4.86,touch,t)
		# Extend toward the ground without pulling the thigh out of
		# its socket while the forward heel is still in the air.
		if t<touch:
			var hip := _hips(t)
			ankle = maxf(ankle,hip.x - sqrt(maxf(0,0.772*0.772-(hip.y-z)*(hip.y-z))))
		var walk := smoothstep(6.43,6.99,t) if left else smoothstep(5.83,6.45,t)
		z = lerpf(z,4.36,walk)
		ankle += 0.082*sin(PI*walk)
	return Vector3(ankle,z,angle)


func _legs(t: float, hip: Vector2, bend: float) -> void:
	var stride := _man.gait._patrol
	var hem := Vector4.ZERO
	var ankles := Vector2.ZERO
	for i in 2:
		var foot := _foot(t,i==0)
		var delta := Vector2(hip.x-foot.x,foot.y-hip.y)
		var d := maxf(delta.length(),0.01)
		var along := clampf((d*d+Stride.SHIN*Stride.SHIN-Stride.THIGH*Stride.THIGH)/(2*d),0,Stride.SHIN)
		var knee := (delta*along+Vector2(delta.y,-delta.x)*sqrt(maxf(0,Stride.SHIN*Stride.SHIN-along*along)))/d
		var settle := smoothstep(6.99,7.36,t)
		var lower := lerp_angle(knee.angle(),0.0,settle)
		var upper := lerp_angle((delta-knee).angle(),0.0,settle)
		var leg := stride._legs[i]
		var at := Vector3(stride._rest[i].origin.x,0.844-0.11*bend-delta.x,0.031*bend-delta.y)
		leg.position = at-Stride.HINGE
		leg.set_instance_shader_parameter(&"joint",Vector4(lower,foot.z,upper,0))
		hem[i] = clampf((at.z+knee.y)*(1.0-settle)-0.062*bend,-0.422,0.13)
		hem[i+2] = 0.63
		ankles[i] = at.z
	stride._coat.set_instance_shader_parameter(&"joint",hem)
	stride._coat.set_instance_shader_parameter(&"ankles",ankles)


class Fittings extends Field.Coachworks:
	func install(truck: NorthLorry) -> void:
		fit(truck.gate,"InnerBail",_inside,0.71)
		fit(truck.body,"GripRail",_side,0.61)


	func _inside() -> void:
		_rod(CATCH-Vector3.RIGHT*0.15,CATCH+Vector3.RIGHT*0.15,0.026,0.233)
		for s: float in [-1,1]:
			var p := CATCH+Vector3.RIGHT*0.136*s
			_rod(p,p+Vector3.BACK*0.072,0.019,RIM)
			_board(p+Vector3.BACK*0.058,Vector3(0.041,0.057,0.016),IRON)


	func _side() -> void:
		_rod(RAIL-Vector3.RIGHT*0.126,RAIL+Vector3.RIGHT*0.281,0.034,RIM)
		_rod(RAIL+Vector3.RIGHT*0.28,Vector3(0.84,2.035,2.70),0.037,IRON)
		_rod(RAIL-Vector3.RIGHT*0.114,Vector3(0.446,2.31,2.75),0.025,0.12)
		_rod(Vector3(0.84,2.035,2.70),Vector3(0.96,1.64,2.70),0.041,IRON)
