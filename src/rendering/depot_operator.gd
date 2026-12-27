extends "res://src/rendering/supply_runner.gd"
## The boots stay on the ground while the hands follow the equipment.
## All grasp points are on the actual rail, rod, receiver or earcups.
const Arms := preload("res://src/rendering/mess_arms.gd")
const Cases := preload("res://src/rendering/cargo_cases.gd")
var grip := 0.0
var worn := 0.0
var contact_error := 0.0
var _last_time := INF
var _march := Portage.new()


# When backing away from the table, reverse both support and swing.
# Keep the original odometer and step rate for sounds and prints.
class Portage extends March:
	var backing := false

	func cycle_fraction() -> float:
		var step := super.cycle_fraction()
		return fposmod(0.5-step,1.0) if backing else step


func _ready() -> void:
	_fit(Enemy.Kind.SOLDIER,_march)
	gait._visual.get_node("Helmet").hide()
	gear.bottle.hide()
	var face := _head.material_override.duplicate() as ShaderMaterial
	face.set_shader_parameter(&"physique",Vector4(-5,-1,-2,2))
	face.set_shader_parameter(&"grooming",Vector4(22,0.12,0,-3))
	preload("res://src/rendering/patrol_roster.gd").finish94(face, "depot_operator")
	face.set_shader_parameter(&"features",Vector4(2,-1,-2,0))
	_head.material_override = face
	gait._patrol.manner = Vector4(1.7,0.91,1.14,0.68)
	_blink = 1.73
	Fittings.new().fit(gear)
	reset()


static func _window(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))


func pose(t: float, dt: float, alert: float, crate: Node3D, rig: Node3D) -> void:
	if t < _last_time or t-_last_time>0.3:
		gait.rest()
		Arms.clear(self)
	_last_time = t
	contact_error = 0.0
	grip = _window(t,6.0,6.9,11.8,12.45)
	worn = smoothstep(17.2,20.35,t)
	_march.backing = grip>0.5
	var mast := _window(t,12.5,13.5,15.6,16.22)
	var high := smoothstep(14.20,15.60,t)
	var take := _window(t,16.3,17.2,20.35,21.1)
	var tune := _window(t,21.1,21.86,24.7,25.30)
	var listen := _window(t,24.55,25.25,31.33,32.20)
	var duck := maxf(_window(alert,0.69,0.91,1.05,1.43),_window(alert,5.08,5.32,5.91,6.49))
	var reply := _window(t,25.35,25.57,25.68,25.96)+0.62*_window(t,27.20,27.39,27.54,27.87)
	reply += 0.87*_window(t,29.10,29.32,29.49,29.81)
	var nod := _window(t,31.14,31.46,31.54,32.04)
	# Bend further as the load settles onto the lower stand. Turn the
	# far shoulder toward the hanging cups before lifting them free.
	var load_up := _window(t,6.8,7.53,10.94,11.77)
	var bend := grip*(0.50-0.18*load_up+0.18*smoothstep(10.85,11.78,t))
	var lean := take*(1.0-smoothstep(0.18,0.55,worn))
	bend += mast*(0.58-0.58*high)+0.56*lean+0.47*tune+0.14*listen
	bend = maxf(bend,duck*0.52*(1.0-mast*high))
	var turn := -0.38*mast*high+0.08*tune+0.18*lean
	var away := _window(t,7.42,8.02,9.79,10.7)
	var yaw := 0.44*away+0.46*mast-0.45*lean+0.11*tune-0.14*listen
	yaw += 0.08*sin(t*1.63)*(1.0-grip)+0.12*reply
	var down := 0.16+grip*(0.28-0.34*away)+mast*(0.32-0.79*high)
	down += 0.17*lean+0.27*tune-0.09*listen+0.30*nod-0.10*reply
	gait.brace = Vector4(bend,0,turn,0)
	gait.look_towards(yaw,-down)
	gait._physics_process(maxf(dt,0.0001))
	_head.rotate_object_local(Vector3.BACK,0.10*listen+0.062*reply)
	_expression(dt,duck,bend,yaw)
	gear.advance(dt,gait.cycle_fraction(),minf(1.0,gait.speed/1.36),gait.speed,false)
	rig.wear(_head.global_transform,worn)
	if grip>0.0:
		for side: float in [-1,1]:
			var rail := Vector3(side*Cases.RAIL,0,0.095)
			_reach(side>0,crate.to_global(rail),-crate.global_basis.z,grip)
	elif mast>0.0:
		# Let the shoulder rise in its sleeve at the end of the pull.
		var shrug := 0.043*mast*smoothstep(0.65,1.0,high)
		gait._patrol._left_base.origin.y += shrug
		_reach(false,rig.grip(),rig.grip_axis(),mast)
	elif take>0.0:
		# Lift off the hook with one hand, then catch the second cup.
		var left := take*smoothstep(0.03,0.25,worn)
		_reach(false,rig.ear(false),Vector3.UP,left)
		_reach(true,rig.ear(true),Vector3.UP,take)
	else:
		if tune>0.0:
			_reach(true,rig.knob(),rig.wheel.global_basis.x,tune)
		if listen>0.0:
			_reach(false,rig.ear(false),_head.global_basis.y,listen)


func _reach(right: bool, target: Vector3, along: Vector3, weight: float) -> void:
	Arms.reach(self,right,to_local(target),global_basis.inverse()*along,weight)
	if weight>=1.0:
		var arm := gait._patrol._arms[1 if right else 0]
		var joint: Vector4 = arm.get_instance_shader_parameter(&"joint")
		var actual := arm.to_global(Vector3(joint.y,joint.z,joint.w))
		contact_error = maxf(contact_error,target.distance_to(actual))


class Fittings extends "res://src/rendering/hamlet.gd":
	func fit(belt: Node3D) -> void:
		_place(belt,"SignalSatchel",Vector3.ZERO,25,_satchel)

	func _satchel() -> void:
		var p := Vector3(0.126,0.063,0.173)
		var axes := Basis(Vector3.UP,0.46)
		_board(p,Vector3(0.216,0.198,0.082),0.105,axes)
		_board(p+axes*Vector3(0,0.053,0.043),Vector3(0.222,0.103,0.017),0.157,axes)
		for s: float in [-1,1]:
			_board(p+axes*Vector3(0.061*s,0,0.054),Vector3(0.02,0.151,0.007),0.047,axes)
			_board(p+axes*Vector3(0.061*s,-0.023,0.059),Vector3(0.028,0.022,0.005),0.31,axes)
			_board(p+axes*Vector3(0.061*s,-0.023,0.062),Vector3(0.017,0.011,0.004),0.052,axes)
