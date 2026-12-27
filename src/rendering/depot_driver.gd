extends "res://src/rendering/supply_runner.gd"
## Time relative to the stop. Cab and footholds are in the lorry's
## frame. The first ordinary stride only starts after both feet land.
const Arms := preload("res://src/rendering/mess_arms.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const Smoke := preload("res://src/rendering/depot_break.gd")
const SEAT := Vector3(-0.41,0.358,-0.83)
const STEP := Vector3(-0.966,0.632,-0.77)
const LANDED := Vector3(-1.55,0,-0.50)
const REST := Vector3(-1.60,0,0.75)
const WHEEL := Vector3(-0.41,1.52,-1.30)
var smoke: Smoke
var _last_time := INF


func _ready() -> void:
	super()
	position = SEAT
	rotation.y = 0.0
	gait.rest()
	gait._visual.get_node("Helmet").hide()
	gait._visual.get_node("Cap").show()
	var face := _head.material_override as ShaderMaterial
	face.set_shader_parameter(&"physique",Vector4(4,4,0,-2))
	face.set_shader_parameter(&"grooming",Vector4(45,0.96,2,-1))
	preload("res://src/rendering/patrol_roster.gd").finish94(face, "depot_driver")
	gear.bottle.hide()
	smoke = Smoke.new()
	smoke.name = "SmokeBreak"
	add_child(smoke)
	smoke.hide()
	get_node("BootShadow").hide()


static func _window(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))


func pose(t: float, dt: float, alert: float) -> void:
	if t < _last_time:
		gait.rest()
		Arms.clear(self)
		smoke.lit = false
		smoke.inhale = 0.0
		smoke.flame.hide()
		smoke.paper.hide()
		smoke.plume.hide()
	_last_time = t
	var door := _window(t,0.67,1.60,3.98,4.55)
	get_parent().open_door(door)
	var outside := smoothstep(1.34,2.50,t)
	var drop := smoothstep(2.42,2.99,t)
	var start := _distance(t,4.98,6.18)
	# Lean under the door frame before pushing off from the step.
	position = SEAT.lerp(Vector3(-1.10,0.44,-0.85),outside)
	position = position.lerp(Vector3(-1.37,0.03,-0.72),drop)
	position = position.lerp(LANDED,smoothstep(2.94,3.51,t)).lerp(REST,start)
	if t < 0:
		position += get_parent().body.position
	var yaw := 1.53*smoothstep(0.94,2.04,t)
	yaw = lerpf(yaw,-0.98,smoothstep(2.59,3.58,t))
	yaw = lerpf(yaw,-1.10,smoothstep(3.84,4.58,t))
	yaw = lerpf(yaw,-3.22,smoothstep(4.54,5.25,t))
	rotation.y = lerpf(yaw,-3.90,smoothstep(5.96,6.72,t))
	get_node("BootShadow").visible = t >= 2.92
	var recoil := _window(alert,0.73,0.88,1.04,1.43)
	var shock := _window(alert,5.12,5.32,5.95,6.48)
	var duck := maxf(recoil*0.68,0.62*_window(alert,0.79,1.24,9.37,11.67)+0.38*shock)
	var lean := 0.89*_window(t,1.01,2.07,2.88,3.58)
	var light := _window(t,7.79,8.48,9.46,10.26)
	var draw := Smoke.breath(t)
	var bend := maxf(lean+0.21*_window(t,3.56,3.92,4.17,4.66),0.19*light)
	bend = maxf(bend,duck*lerpf(0.39,1.0,drop))
	var aim := 0.61*_window(t,0.15,0.62,1.31,1.98)+0.54*_window(t,2.51,3.43,4.14,4.61)
	aim += smoothstep(6.26,7.12,t)*(0.23*sin(1.13*t)-0.36)*(1.0-draw)
	aim = lerpf(aim,0.63,duck)
	var pitch := -0.17*_window(t,0.35,0.87,2.72,3.37)-0.17*light+0.075*draw-0.09*shock
	gait.brace = Vector4(bend,0,0,0)
	gait.look_towards(aim,pitch)
	# Suppress distance-based footfalls while travelling in the cab.
	if t < 4.98:
		gait._last = global_position
	gait._physics_process(maxf(dt,0.0001))
	_expression(dt,maxf(recoil,shock),bend,aim)
	gear.advance(dt,gait.cycle_fraction(),minf(1.0,gait.speed/1.36),gait.speed,false)
	if t < 3.51:
		_footholds(t,bend)
	if t < 4.78:
		_controls(t)
	smoke.visible = t >= 6.46
	if smoke.visible:
		smoke.pose(self,t,duck)
	else:
		preload("res://src/rendering/performance84.gd").guard_mouth(_head,-.1,.0)


func _controls(t: float) -> void:
	var truck := get_parent()
	var local := transform.affine_inverse()
	for i in 2:
		var s := -1.0 if i==0 else 1.0
		var point := local*(WHEEL+Vector3(s*0.193,0.036,-0.036))
		var tangent := local.basis*Vector3(0,0.71,-0.71)
		var weight := 1.0-smoothstep(1.42,2.02,t)
		if i==0 and t<=2.02:
			# Push from the inside. Release as the door swings clear.
			var pull := smoothstep(0.16,0.64,t)
			point = point.lerp(to_local(truck.handle(true)),pull)
			tangent = tangent.lerp(local.basis*Vector3.BACK,pull)
			weight = 1.0-smoothstep(0.98,1.42,t)
		elif i==0:
			# Catch the outer handle from the ground, then let go
			# just before the latch seats.
			point = to_local(truck.handle(false))
			tangent = local.basis*(truck.door.basis*Vector3.BACK)
			weight = _window(t,3.28,3.90,4.31,4.66)
		Arms.reach(self,i==1,point,tangent,weight)


func _footholds(t: float, bend: float) -> void:
	var stride := gait._patrol
	var hem := Vector4.ZERO
	var ankles := Vector2.ZERO
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var floor_at := Vector3(-0.41+0.10*side,0.82,-1.204)
		var boot := floor_at
		var home := LANDED+Basis(Vector3.UP,-0.98)*Vector3(0.10*side,0,0)
		if i==0:
			var step := smoothstep(1.02,2.10,t)
			var ground := smoothstep(2.93,3.40,t)
			boot = floor_at.lerp(STEP,step).lerp(home,ground)
			boot.y += 0.125*sin(PI*step)+0.081*sin(PI*ground)
		else:
			var out := smoothstep(1.56,2.70,t)
			boot = floor_at.lerp(home,out)
			boot.z -= 0.147*sin(PI*out)
			boot.y = lerpf(0.82,0.0,smoothstep(2.24,2.94,t))+0.084*sin(PI*out)
		# Both links keep their original length. Do the same knee solve
		# as the marching pose, with the ankle fixed to its support.
		var at := transform.affine_inverse()*boot+Vector3.UP*Stride.ANKLE
		var hip := Vector2(0.844-0.11*bend,0.031*bend)
		var delta := hip-Vector2(at.y,at.z)
		var d := maxf(0.01,delta.length())
		var along := clampf((d*d+Stride.SHIN*Stride.SHIN-Stride.THIGH*Stride.THIGH)/(2*d),0,Stride.SHIN)
		var knee := (delta*along+Vector2(delta.y,-delta.x)*sqrt(maxf(0,Stride.SHIN*Stride.SHIN-along*along)))/d
		var settle := smoothstep(3.27,3.51,t)
		var lower := lerp_angle(knee.angle(),-0.493*bend,settle)
		var upper := lerp_angle((delta-knee).angle(),0.541*bend,settle)
		var leg := stride._legs[i]
		leg.position = at-Stride.HINGE
		leg.set_instance_shader_parameter(&"joint",Vector4(lower,0,upper,0))
		hem[i] = (at.z+knee.y)*(1.0-settle)-0.124*bend
		hem[i+2] = lerpf(minf(0.82,at.y+knee.x),0.5,settle)
		ankles[i] = at.z
	stride._coat.set_instance_shader_parameter(&"joint",hem)
	stride._coat.set_instance_shader_parameter(&"ankles",ankles)
