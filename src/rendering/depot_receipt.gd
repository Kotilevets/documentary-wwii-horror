extends Node3D
## A continuation of the same delivery. Keep the two original storemen,
## the top case and the clock that survived the walk from the lorry.
const LoadCrew := preload("res://src/rendering/depot_load.gd")
const Cases := preload("res://src/rendering/cargo_cases.gd")
const Clerk := preload("res://src/rendering/depot_clerk.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const Room := preload("res://src/rendering/quarters.gd")
const DOOR := Vector3(15.96,0,-77)
const DESK := Vector3(15,0,-74.875)
const FINISH := 28.36
var clerk := Clerk.new(0)
var hinge := Node3D.new()
var crate: Node3D
var clock := 0.0
var lid := 0.0
var radio: GazeTarget
var _bay: LoadCrew
var _light: OmniLight3D
var _last := 0.0
var _stopped := false


func build(level: LevelBase, bay: LoadCrew) -> void:
	_bay = bay
	crate = bay.cases[1]
	radio = level.get_node("Radio")
	_light = level.get_node("Environment/HandLamp")
	var doorway := Node3D.new()
	doorway.position = DOOR
	doorway.name = "StoreDoor"
	add_child(doorway)
	var wood := Room.Joiner.new()
	wood._place(doorway,"DoorFrame",Vector3.ZERO,36,wood.frame)
	hinge.name = "Hinge"
	hinge.position = Vector3(0.432,0.073,0.111)
	doorway.add_child(hinge)
	wood._place(hinge,"OakDoor",Vector3.ZERO,36,wood.leaf)
	var joiner := Fixtures.new()
	joiner._place(doorway,"StoreInterior",Vector3.ZERO,36,joiner.dark)
	joiner._place(self,"LanternShelf",Cases.BENCH,35,joiner.shelf)
	clerk.name = "Clerk"
	add_child(clerk)
	reset()


func silence() -> void:
	clerk.gait.silence()


func _disable_view() -> void:
	radio.active = false
	radio.held = 0.0
	radio.looking = false


func reset() -> void:
	silence()
	clock = 0.0
	_last = 0.0
	lid = 0.0
	_stopped = false
	clerk.hide()
	clerk.position = DOOR+Vector3(0,0,-0.52)
	clerk.rotation.y = PI
	clerk.gait.rest()
	hinge.rotation.y = 0
	_light.light_energy = 0
	_disable_view()
	Cases.open(crate,0.0)
	hide()


# A short step out of the doorway, round the right end of the bench,
# and back along the same route. A man never walks through the table.
static func route(t: float) -> Vector3:
	var d := Runner._distance(t,1.15,5.83)
	var p := DOOR+Vector3(0,0,-0.52)
	if d < 0.674:
		p.z += (2.31/0.674)*d
	else:
		var u := (d-0.674)/0.326
		var b := Vector3(DOOR.x,0,-74.87)
		p = Vector3(DOOR.x,0,-75.21).lerp(b,u).lerp(b.lerp(DESK,u),u)
	p.y = 0.064*(1.0-smoothstep(-76.78,-76.40,p.z))
	return p


func _pose(dt: float, alert: float) -> void:
	var t := clock
	var back := t>=22.67
	var age := 5.83-(t-22.67)*1.07 if back else minf(5.83,t)
	var p := route(age)
	var aim := route(age+0.15)-route(age-0.18)
	if back:
		aim = -aim
	var facing := atan2(-aim.x,-aim.z) if aim.length_squared()>0.000001 else 0.0
	if not back:
		facing = lerp_angle(PI,facing,smoothstep(0.84,1.21,t))
		facing = lerp_angle(facing,0.0,smoothstep(5.38,5.88,t))
		facing = lerp_angle(facing,-1.92,smoothstep(21.3,21.88,t))
	else:
		facing = lerp_angle(-1.92,facing,smoothstep(22.67,23.09,t))
	clerk.position = p
	clerk.rotation.y = facing
	clerk.pose(t,dt,alert,Cases.handle(crate))
	var glow := smoothstep(-76.99,-76.41,p.z)
	_light.global_position = clerk.lantern.global_position
	_light.light_energy = glow*(0.24+0.011*sin(8.5*t))


func crew(i: int, dt: float, alert: float, t: float, subject: Vector3, back: float) -> void:
	var man := _bay.men[i]
	var yield_way := smoothstep(0.08,1.94,t)*(1.0-smoothstep(back,back+2.35,t))
	var wait := Vector3(13.71,0,-75.55) if i==0 else Vector3(16.08,0,-73.40)
	man.position = _bay._home[i].lerp(wait,yield_way)
	var turn := atan2(man.position.x-subject.x,man.position.z-subject.z)
	var walk := i==1 and ((t>0 and t<1.63) or (t>back-0.08 and t<back+2.35))
	if walk:
		turn = PI if t<1.63 else 0.0
	if alert<0:
		man.rotation.y = rotate_toward(man.rotation.y,turn,dt*3.86)
	var recoil := smoothstep(0.78,1.16,alert)*(1.0-smoothstep(10.3,11.76,alert))
	var blast := smoothstep(5.14,5.35,alert)*(1.0-smoothstep(6,6.52,alert))
	var attention := smoothstep(6.52,9.12,t)*(1.0-smoothstep(20.37,21.83,t))
	man.gait.brace = Vector4(0.54*recoil+0.46*blast,blast,0,0)
	man.gait.look_towards((0.21 if i==0 else -0.21)*attention,-0.32*attention)
	man.gait._physics_process(dt)
	man._expression(dt,blast,recoil,0)
	man.gear.advance(dt,man.gait.cycle_fraction(),minf(1,man.gait.speed/1.36),man.gait.speed,false)


func observe(ear: Vector3) -> void:
	# The label alone is insufficient. His line of sight must reach the
	# exposed scale from the front of the case, outside the office.
	if lid>=0.985 and not _stopped and crate.to_local(ear).z>0.23 and not radio.done:
		radio.global_position = Cases.dial(crate)
		radio.active = true
	else:
		_disable_view()


func advance(dt: float, alert: float) -> bool:
	show()
	if not _bay.done:
		return false
	_stopped = alert>=0
	_last = clock
	clock = minf(FINISH,_bay.clock-_bay.FINISH)
	lid = smoothstep(11.12,12.73,clock)
	Cases.open(crate,lid)
	if _last>=FINISH:
		return false
	hinge.rotation.y = 1.56*(smoothstep(0.18,1.30,clock)*(1-smoothstep(2.98,4.04,clock))+
			smoothstep(23.86,25.15,clock)*(1-smoothstep(27.27,28.33,clock)))
	clerk.visible = clock>0.67 and clock<27.36
	_pose(dt,alert)
	for i in 2:
		crew(i,dt,alert,clock,clerk.position,25.95)
	if not _stopped:
		_sound()
	return true


func _crossed(t: float) -> bool:
	return _last<t and clock>=t


func _sound() -> void:
	var fx := _bay.sounds
	if _crossed(0.21) or _crossed(23.94):
		fx.cue(&"hinge",DOOR+Vector3.UP)
	if _crossed(4.01) or _crossed(28.30):
		fx.cue(&"latch",DOOR+Vector3.UP)
	if _crossed(6.90) or _crossed(20.64):
		fx.cue(&"lantern",clerk.lantern.global_position)
	if _crossed(7.31) or _crossed(19.89):
		fx.cue(&"paper",clerk.paper.global_position)
	if _crossed(11.06):
		fx.cue(&"clasp",Cases.handle(crate))
	if _crossed(11.28):
		fx.cue(&"lid",crate.global_position)
	if _crossed(16.83):
		fx.cue(&"pencil",clerk.paper.global_position)


class Fixtures extends "res://src/rendering/hamlet.gd":
	func dark() -> void:
		_board(Vector3(0,1.035,0.021),Vector3(0.895,1.98,0.026),0.002)
		for i in 7:
			_board(Vector3(0,0.19+i*0.265,0.04),Vector3(0.872,0.259,0.012),0.004+0.002*(i%2))

	func shelf() -> void:
		_board(Vector3(-0.55,0.68,0.354),Vector3(0.236,0.048,0.159),0.143)
		for x: float in [-0.636,-0.464]:
			_board(Vector3(x,0.643,0.293),Vector3(0.034,0.026,0.295),IRON)
			_board(Vector3(x,0.70,0.408),Vector3(0.017,0.019,0.018),EDGE)
