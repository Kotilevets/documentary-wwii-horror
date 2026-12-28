extends Node3D
## One dispatch wallet, held at opposite edges for both exchanges. The
## seat and controls ride on the springs, while the sentry walks on the road.
const Transfer := preload("res://src/rendering/transfer106.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
const Lorry := preload("res://src/rendering/depot_lorry.gd")
const WATCH := Vector3(1.48,0.017,-107.04)
const READ := Vector3(1.63,0,-106.95)
const DRIVER_EDGE := Vector3(-0.027,0.111,0)
const SENTRY_EDGE := Vector3(0.055,-0.109,0)
var driver := CabDriver.new(1)
var paper := Node3D.new()
var held_by_guard := false
var inspecting := 0.0
var contact_error := 0.0
var _guard: Runner
var _cab: Node3D
var _last := INF
var support106 := Vector4.ZERO
var closure106 := Vector2.ZERO


func build(truck: Lorry, guard: Runner) -> void:
	_guard = guard
	_cab = truck.body
	driver.name = "CabDriver"
	_cab.add_child(driver)
	paper.name = "Dispatch"
	add_child(paper)
	Wallet.new().fit(paper)
	reset()


func reset() -> void:
	paper.hide()
	held_by_guard = false
	inspecting = 0.0
	contact_error = 0.0
	_last = INF
	support106=Vector4.ZERO
	closure106=Vector2.ZERO
	driver.gait.rest()
	Arms.clear(driver)
	_guard.gait.signal_hand(&"",0.0)
	Arms.clear(_guard)


static func _window(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))


func pose(t: float, dt: float, alert: float) -> void:
	if t<_last:
		reset()
	_last = t
	contact_error = 0.0
	held_by_guard = t>=8.5 and t<15.4
	inspecting = _window(t,9.17,10.40,13.40,14.82)
	var shock := maxf(_window(alert,0.69,0.91,1.05,1.43),_window(alert,5.08,5.32,5.91,6.49))
	var glance := _window(t,11.38,11.77,12.06,12.49)
	if t<=18.0:
		_sentry(t,dt,shock,glance)
	_document(t,glance)
	_seat(t,dt,shock)
	if t>7.38 and t<16.13:
		var hand := _window(t,7.38,8.43,15.48,16.13)
		var check := _window(t,9.76,10.56,13.26,14.01)
		# Once the wallet is in his hands the second grip carries part of it.
		var left_share := .41*check*support106.y
		_hold(_guard,true,paper.to_global(SENTRY_EDGE),paper.global_basis.y,hand,
				closure106.y,support106.y-left_share,SENTRY_EDGE)
		if check>0:
			var left := Vector3(-0.081,-0.014+0.050*glance,0.0)
			_hold(_guard,false,paper.to_global(left),paper.global_basis.y,check,check,left_share,left)


func _sentry(t: float, dt: float, shock: float, glance: float) -> void:
	var approach := Runner._distance(t,5.53,7.25)
	var leave := Runner._distance(t,16.23,18.0)
	var watch := _window(t,7.10,7.59,15.69,16.05)
	var returning := smoothstep(15.91,16.56,t)
	var p: Vector3 = Runner.STATIONS[0].lerp(WATCH,approach)
	p = p.lerp(READ,inspecting).lerp(Runner.STATIONS[0],leave)
	var face := lerpf(2.67,0.23,smoothstep(0.48,1.92,t))
	face = lerpf(face,PI/2,smoothstep(6.76,7.51,t))
	face = lerpf(face,0.88,inspecting)
	face = lerpf(face,PI,returning)
	var aim := -0.07*watch + 0.29*glance + 0.09*sin(2.7*t)*inspecting
	var down := 0.11*watch-0.64*inspecting+0.53*glance
	var bend := maxf(0.46*shock,0.12*inspecting)
	_guard.position = p
	_guard.rotation.y = face
	_guard.gait.signal_hand(&"halt",_window(t,2.2,2.69,4.14,4.50))
	_guard.gait.look_towards(aim,down)
	_tick(_guard,dt,bend,shock,aim)


func _tick(man: Runner, dt: float, bend: float, shock: float, aim: float) -> void:
	var gait := man.gait
	gait.brace = Vector4(bend,0,0,0)
	gait._physics_process(maxf(dt,0.0001))
	man._expression(dt,shock,bend,aim)
	man.gear.advance(dt,gait.cycle_fraction(),minf(1.0,gait.speed/1.36),gait.speed,false)


func _document(t: float, glance: float) -> void:
	paper.visible = t>=6.76 and t<16.80
	if t<6.39 or t>16.91:
		return
	# Lift the wallet above the sill before sliding it out of the window.
	# In reverse the same path keeps both corners clear of the glass.
	var lift := _window(t,6.76,7.48,16.06,16.80)
	var out := _window(t,7.48,8.22,15.58,16.06)
	var passed := _window(t,8.72,9.33,14.71,15.18)
	var point := Vector3(-0.634,1.379,-1.027)
	point = point.lerp(Vector3(-0.68,1.804,-1.006),lift)
	point = point.lerp(Vector3(-0.956,1.779,-0.98),out)
	point = point.lerp(Vector3(-1.158,1.628,-0.959),passed)
	# On return the guard keeps the lower edge until the driver can
	# support the wallet. Indices always denote driver and guard.
	var returning := t>=12.
	var start := 15.32 if returning else 8.43
	var span := .16 if returning else .20
	var state := Transfer.sample(t,start,span,.19,GameState.flag("reduce_motion"))
	var grip := Transfer.pressures((t-start)/span)
	support106=Vector4(state.y,state.x,state.z,-state.w) if returning else state
	closure106=Vector2(grip.y,grip.x) if returning else grip
	point.y-=support106.z
	var tilt := lerpf(-0.63,-1.39,lift)+support106.w
	var basis := Basis(Vector3.UP,-PI/2)*Basis(Vector3.RIGHT,tilt)
	var turn := 0.065*sin(t*3.1)
	var angle := Basis.from_euler(Vector3(-0.65-0.16*glance,-0.06,turn))
	var held := Transform3D(angle,Vector3(-0.033,1.361-0.028*glance,-0.376))
	paper.global_transform = (_cab.global_transform*Transform3D(basis,point)).interpolate_with(
			_guard.global_transform*held,inspecting)


func _seat(t: float, dt: float, shock: float) -> void:
	var facing := _window(t,5.31,6.20,16.9,17.92)
	var check := _window(t,6.37,6.72,7.03,7.89)+_window(t,15.47,16.12,16.64,17.14)
	var nod := _window(t,15.19,15.36,15.52,15.83)
	var lean := 0.18*facing+0.08*nod+0.13*shock
	var aim := 0.62*facing-0.24*check
	driver.rotation.y = 0.26*facing
	driver.gait.look_towards(aim,-0.19*facing-0.32*check-0.25*nod)
	driver.gait._last = driver.global_position
	_tick(driver,dt,lean,shock,aim)
	driver._footholds(-1.0,lean)
	var wheel := driver.WHEEL
	var tangent := Vector3(0,0.71,-0.71)
	_hold(driver,true,_cab.to_global(wheel+Vector3(0.193,0.036,-0.036)),_cab.global_basis*tangent,1)
	var point := wheel+Vector3(-0.193,0.036,-0.036)
	var crank := _window(t,5.31,5.70,17.81,18.35)
	var phase := TAU*(_window(t,5.7,6.36,16.9,17.8)+0.25)
	point = point.lerp(Vector3(-0.767,1.347+0.024*cos(phase),-1.187+0.032*sin(phase)),crank)
	tangent = tangent.slerp(Vector3.RIGHT,crank)
	var give := _window(t,6.39,6.76,16.80,16.91)
	var rest := _window(t,8.63,9.17,14.66,15.32)
	if give>0:
		# Withdraw only after the sentry has the lower edge. Rest on the
		# sill while he compares the number, then reach for the same edge.
		var grip := _cab.to_local(paper.to_global(DRIVER_EDGE)).lerp(Vector3(-0.787,1.674,-1.08),rest)
		point = point.lerp(grip,give)
		tangent = tangent.slerp((_cab.global_basis.inverse()*paper.global_basis.y).normalized(),give*(1.-rest))
	# Tuck this elbow inside the cab rather than through the window sill.
	var stride := driver.gait._patrol
	var carry := stride._carry
	var tuck := 0.28*crank+1.6*_window(t,6.42,7.28,16.06,16.76)
	stride._carry.basis = Basis(Vector3.UP,tuck)*carry.basis
	_hold(driver,false,_cab.to_global(point),_cab.global_basis*tangent,1.,
			lerpf(1.,closure106.x,give),lerpf(1.,support106.x,give)*(1.-rest),
			DRIVER_EDGE if give>.999 and rest<.001 else Vector3.INF)
	stride._carry = carry


func _hold(man: Runner, right: bool, p: Vector3, along: Vector3, weight: float,
		pressure := 1., load_share := 1., page := Vector3.INF) -> void:
	var n107 := man.global_basis.inverse()*paper.global_basis.z if page.is_finite() else Vector3.ZERO
	var edge107 := Vector2(page.x,page.y) if page.is_finite() else Vector2.ZERO
	Arms.reach(man,right,man.to_local(p),man.global_basis.inverse()*along,
			weight,pressure,load_share,.0,n107,edge107)
	if weight>=1.0:
		var arm := man.gait._patrol._arms[1 if right else 0]
		var grip: Vector4 = arm.get_instance_shader_parameter(&"joint")
		var actual := arm.to_global(Vector3(grip.y,grip.z,grip.w))
		contact_error = maxf(contact_error,actual.distance_to(p))


class CabDriver extends "res://src/rendering/depot_driver.gd":
	func _ready() -> void:
		_fit(Enemy.Kind.SOLDIER,March.new())
		position = SEAT
		rotation.y = 0
		gait.rest()
		gait._visual.get_node("Helmet").hide()
		gait._visual.get_node("Cap").show()
		gear.bottle.hide()
		get_node("BootShadow").hide()
		var face := _head.material_override.duplicate() as ShaderMaterial
		face.set_shader_parameter(&"physique",Vector4(1,2,-3,1))
		face.set_shader_parameter(&"grooming",Vector4(38,0.56,0,2))
		preload("res://src/rendering/patrol_roster.gd").finish94(face, "gate_driver")
		face.set_shader_parameter(&"features",Vector4(5,-2,2,1))
		_head.material_override = face
		_blink = 1.83


# Stitched sleeve, ivory insert, wheel emblem and a round gate stamp.
class Wallet extends "res://src/rendering/hamlet.gd":
	func fit(root: Node3D) -> void:
		_place(root,"DispatchWallet",Vector3.ZERO,24,_make)
		_print(root,"FAHRBEFEHL",0.054,0.013,false)
		_print(root,"WAGEN  7",0.018,0.022,false)
		_print(root,"NORDTOR",-0.014,0.011,false)
		_print(root,"7",-0.010,0.065,true)

	func _print(root: Node3D, words: String, y: float, height: float, back: bool) -> void:
		var text := TextMesh.new()
		text.text = words
		text.font_size = 48
		text.pixel_size = height / 36.0
		text.depth = 0.00022
		var stock := StandardMaterial3D.new()
		stock.albedo_color = Color(0.79,0.76,0.71) if back else Color(0.035,0.031,0.026)
		var type := MeshInstance3D.new()
		type.mesh = text
		type.material_override = stock
		type.position = Vector3(0,y,-0.005 if back else 0.005)
		type.rotation.y = PI if back else 0
		type.visibility_range_end = 16
		type.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(type)

	func _ring(p: Vector3, radius: float, tone: float) -> void:
		for i in 28:
			var face := Basis(Vector3.BACK,TAU*i/28.0)
			_board(p+face.y*radius,Vector3(radius*0.235,0.0016,0.0003),tone,face)

	func _make() -> void:
		_board(Vector3.ZERO,Vector3(0.172,0.237,0.008),0.032)
		_board(Vector3(0,0,0.0042),Vector3(0.157,0.219,0.0005),0.71)
		_board(Vector3(-0.081,0.0,0),Vector3(0.007,0.237,0.010),0.107)
		for s: float in [-1,1]:
			for y: float in [-1,1]:
				_board(Vector3(0.075*s,0.108*y,0),Vector3(0.022,0.021,0.011),0.28)
			_board(Vector3(0,0.035*s+0.006,0.0046),Vector3(0.141,0.0015,0.0002),0.055)
			_board(Vector3(0.062*s,0,-0.0043),Vector3(0.0015,0.189,0.0002),0.38)
			_board(Vector3(0,0.094*s,-0.0043),Vector3(0.123,0.0015,0.0002),0.38)
		for y: float in [-0.043,-0.053,-0.069,-0.079]:
			_board(Vector3(-0.024,y,0.0046),Vector3(0.079,0.002,0.0002),0.088)
		var stamp := Vector3(0.041,-0.062,0.0047)
		_ring(stamp,0.022,0.121)
		_ring(stamp,0.017,0.121)
		for i in 6:
			var frame := Basis(Vector3.BACK,TAU*i/6.0)
			_board(stamp+frame.y*0.007,Vector3(0.0014,0.014,0.0003),0.121,frame)
		for side: float in [-1,1]:
			var p := Vector3(0,0.083,side*0.0047)
			var tone := 0.055 if side>0 else 0.46
			if side<0:
				p.y = 0.055
			_ring(p,0.014,tone)
			_ring(p,0.006,tone)
			for wing: float in [-1,1]:
				for i in 3:
					_board(p+Vector3(wing*(0.032-i*0.003),0.007-i*0.005,0),
							Vector3(0.036-i*0.006,0.003,0.0004),tone)
