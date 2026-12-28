extends Node3D
## The messenger and the officer share a single, continuously moving valise.
const Transfer := preload("res://src/rendering/transfer106.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const Truck := preload("res://src/rendering/north_lorry.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
const Bag := preload("res://src/rendering/dispatch_bag.gd")
const Porch := preload("res://src/rendering/dispatch_office.gd")
const Exit := preload("res://src/rendering/courier_exit.gd")
const DEST := Vector3(-3.49,0,-92.46)
const FINISH := 41.0
const GIVE := 23.32
var man := Runner.new(1)
var officer := Runner.new(0)
var door := Porch.new()
var descent := Exit.new()
var bag := Bag.new()
var sounds := preload("res://src/rendering/dispatch_audio.gd").new()
var clock := 0.0
var contact_error := 0.0
var offered := 0.0
var accepted := 0.0
var support106 := Vector4.ZERO
var _level: LevelBase
var _target: GazeTarget
var _truck: Truck
var _lamp: OmniLight3D
var _patrol: Enemy
var _offset := 0.0


func build(level: LevelBase, truck: Truck) -> void:
	_level = level
	_truck = truck
	_patrol = level.get_node("StreetPatrol")
	_target = level.get_node("Dispatch")
	_lamp = level.get_node("Environment/DispatchFill")
	man.name = "Courier"
	officer.name = "DutyOfficer"
	bag.name = "Valise"
	door.name = "CommandPost"
	descent.name = "Dismount"
	# The entrance stays in the facade after the interview and on reduced motion.
	level.get_node("GarrisonLife").add_child(door)
	for part in [man,officer,bag,descent,sounds]:
		add_child(part)
	man.gear.bottle.hide()
	for pouch in man.gear.bags:
		pouch.hide()
	man._head.material_override.set_shader_parameter(&"grooming",Vector4(29,0.22,0,1))
	preload("res://src/rendering/patrol_roster.gd").finish94(man._head.material_override, "dispatch_runner")
	door.build(officer)
	descent.build(truck,man)
	reset()


func silence() -> void:
	sounds.silence()
	for actor in [man,officer]:
		actor.gait.silence()
		preload("res://src/rendering/performance84.gd").guard_mouth(actor._head,-.1,.0)


func _clear() -> void:
	_target.active = false
	_target.looking = false
	_target.held = 0


func reset() -> void:
	silence()
	clock = 0.0
	contact_error = 0.0
	_offset = 0.0
	offered = 0.0
	accepted = 0.0
	support106 = Vector4.ZERO
	bag.hide()
	_lamp.light_energy = 0
	door.reset()
	descent.reset()
	_level.saw_courier = _target.done
	_level.receiving = false
	_clear()


func _observe() -> void:
	var road: bool = clock>=5.78 and clock<18.90 and not _level.saw_courier
	var exchange: bool = clock>=22.88 and clock<27.62 and _level.saw_courier
	if _target.done or not (road or exchange) or not bag.is_visible_in_tree():
		_clear()
		return
	_level.receiving = exchange
	_target.global_position = bag.to_global(Bag.SEAL)
	_target.active = true


static func route(u: float) -> Vector3:
	return Exit.HANDOFF.bezier_interpolate(Vector3(4.23,0,-97.85),Vector3(1.48,0,-92.46),DEST,u)


func _avoid(ear: Vector3, at: Vector3, u: float, dt: float) -> float:
	var people := [ear]
	if _patrol.visible:
		people.append(_patrol.global_position)
	var shift := 0.0
	for p: Vector3 in people:
		var gap := p.z-at.z
		if absf(gap)>1.2:
			continue
		var amount := (1.22-absf(gap))*(1.0-smoothstep(0.52,2.44,absf(p.x-at.x)))
		if amount>absf(shift):
			shift = amount*(-1.0 if gap>0 else 1.0)
	_offset = move_toward(_offset,shift,1.52*dt)
	return _offset*smoothstep(0,0.14,u)*(1.0-smoothstep(0.87,1,u))


func _walk(t: float, dt: float, ear: Vector3) -> void:
	var u := Runner._distance(t,8,19.37)-Runner._distance(t,29.03,40.31)
	var at := route(u)
	var path := route(minf(1,u+0.001))-route(maxf(0,u-0.001))
	at.z += _avoid(ear,at,u,dt)
	at.y = 0.021*(1.0-smoothstep(1.36,1.63,absf(at.x)))
	man.global_position = at
	var turn := smoothstep(27.98,29.24,t)
	man.rotation.y = atan2(-path.x,-path.z)-turn*PI
	var cast := 0.48*Exit._pulse(t,11.06,11.66,11.92,12.62)
	cast -= 0.29*Exit._pulse(t,14.61,15.1,15.39,16.0)
	cast -= 0.51*Exit._pulse(t,27.56,28.28,28.68,29.25)
	var dip := Exit._pulse(t,20.87,21.67,23.89,24.70)
	var nod := Exit._pulse(t,27.51,27.80,27.91,28.15)
	man.gait.look_towards(cast,-0.39*dip-0.32*nod)
	man.gait.brace = Vector4(0.10*dip,0,0,0)
	man.gait._physics_process(dt)
	man._expression(dt,0,dip*0.16,cast)
	man.gear.advance(dt,man.gait.cycle_fraction(),minf(1,man.gait.speed/1.36),man.gait.speed,false)


func _palm(actor: Runner, sign_x: float) -> Vector3:
	var stride := actor.gait._patrol
	var shoulder := actor.gait._visual.transform*(stride._right_base*Arms.Stride.SHOULDER)
	var swing := sin(TAU*actor.gait.cycle_fraction())*minf(1,actor.gait.speed/1.36)
	return actor.to_global(shoulder+Vector3(sign_x,-0.425,0.055+0.072*swing))


func _grasp(actor: Runner, local: Vector3, direction: float, weight: float, pressure: float, load_share: float) -> void:
	var p := bag.to_global(local)
	var along := actor.global_basis.inverse()*bag.global_basis.x*direction
	Arms.reach(actor,true,actor.to_local(p),along,weight,pressure,load_share,.017)
	if weight>=1.0:
		var arm := actor.gait._patrol._arms[1]
		var grip: Vector4 = arm.get_instance_shader_parameter(&"joint")
		var actual := arm.to_global(Vector3(grip.y,grip.z,grip.w))
		contact_error = maxf(contact_error,actual.distance_to(p))


func _carry(t: float) -> void:
	bag.visible = t<GIVE or officer.visible
	contact_error = 0.0
	if not bag.visible:
		return
	offered = 1.0-smoothstep(23.55,24.18,t)
	accepted = smoothstep(22.36,23.12,t)
	var lift := smoothstep(20.90,22.26,t)
	var lower := smoothstep(25.46,26.83,t)
	var inspection := Exit._pulse(t,23.43,24.00,25.11,25.60)
	var held := (DEST+Porch.MEET)*0.5+Vector3(0,1.255+0.067*inspection,-0.027)
	var origin := _palm(man,0.148)
	if t<=8.0:
		origin = man.to_global(descent.bag_grip())
	var carried := _palm(officer,0.124)
	var shift := lerp_angle(man.rotation.y+PI/2,PI,lift)
	shift = lerp_angle(shift,officer.rotation.y-PI/2,lower)
	var bearer := officer if t>GIVE else man
	var swing := minf(1,bearer.gait.speed/1.36)*sin(TAU*bearer.gait.cycle_fraction()-0.47)
	var bounce := 0.26*Exit._pulse(t,4.27,4.80,4.91,5.32)-0.25*Exit._pulse(t,5.08,5.42,5.55,6.12)
	var pitch := 0.17*inspection
	# Both hands are on the handle from 23.12 to 23.55. The seal,
	# bag and the grips all use this one moving frame.
	support106=Transfer.sample(t,23.12,.43,1.36,GameState.flag("reduce_motion"))
	var hold := Transfer.pressures((t-23.12)/.43)
	held.y-=support106.z
	var roll := bounce+0.21*swing*(1.0-lift-lower)-support106.w
	bag.basis = Basis(Vector3.UP,shift)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,pitch)
	var start := origin-bag.basis*Bag.LEFT
	var end := carried-bag.basis*Bag.RIGHT
	bag.global_position = start.lerp(held,lift).lerp(end,lower)
	if offered>0:
		_grasp(man,Bag.LEFT,1,offered,hold.x,support106.x)
	if accepted>0:
		_grasp(officer,Bag.RIGHT,-1,accepted,hold.y,support106.y)


func advance(dt: float, ear: Vector3) -> void:
	if clock>=FINISH:
		return
	var before := clock
	clock = minf(clock+minf(dt,0.10),FINISH)
	if before < GIVE and clock >= GIVE:
		_level.dispatch_delivered = true
	if clock<=8:
		descent.pose(clock,dt)
	else:
		_walk(clock,dt,ear)
	door.pose(clock,dt)
	_carry(clock)
	_observe()
	_lamp.light_energy = 0.54*Exit._pulse(clock,0,0.64,8.29,11.42)
	sounds.advance(before,clock,man,officer,bag,_truck)
