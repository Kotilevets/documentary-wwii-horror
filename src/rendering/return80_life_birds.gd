extends Node3D
## A small bird on a slanted roof. Origin is between the feet, front +Z.
## The two shoulders open on takeoff. They fold along the tail on landing.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const BLACK := Color(.014,.02,.026,.64)
const CLOUD := Color(.757,.709,.59,.63)
const OLIVE := Color(.186,.193,.074,.63)
const BREAST := Color(.69,.45,.047,.63)
const SLATE := Color(.053,.081,.099,.63)
const TIPS := Color(.115,.139,.161,.63)
const LEG := Color(.102,.092,.079,.69)
const TIMBER := Color(.212,.116,.068,.23)
const PINE := Color(.397,.25,.114,.19)
const DARK := Color(.036,.024,.021,.63)
const IRON := Color(.062,.041,.025,.5)
const FLIGHT := 2.45
enum State { EMPTY, LANDING, PERCHED, LEAVING }
var state := State.EMPTY
var flight_distance := 3.11
var _root := Node3D.new()
var _head := Node3D.new()
var _legs := Node3D.new()
var _wings: Array[Node3D] = []
var _home: Vector3
var _heading := .0
var _phase := .0
var _start := .0
var _next_call := .0
var _appeared := false


# The poles stay in the same places when the schoolyard is revisited.
static func house(parent: Node3D, w: Joinery, point: Vector3, yaw: float, broken: bool) -> Vector3:
	var pole := Node3D.new()
	pole.position = point
	pole.rotation.y = yaw
	parent.add_child(pole)
	w.begin()
	var wood := DARK if broken else TIMBER
	var cut := TIMBER if broken else PINE
	w.tube(Vector3.DOWN*.06,Vector3.UP*2.293,.082,wood,.051)
	for i in 12:
		var a := TAU*i/12.
		var side := Vector3(sin(a),0,cos(a))
		var low := side*.080 + Vector3.UP*(.017+.016*(i%4))
		w.tube(low,side*.052+Vector3.UP*(1.9+.072*(i%5)),.006,wood.darkened(.29),.002,6)
	# The yellowish boards were cut on different days. The roof droops
	# to the left, as in Kolya's drawing. The ruined post has lost its roof.
	var base := Vector3(.0,1.975,.167)
	w.box(base+Vector3.UP*.009,Vector3(.228,.018,.232),wood)
	w.box(base+Vector3(0,.172,-.106),Vector3(.224,.347,.022),cut)
	for sign_x: float in [-1,1]:
		var h := .33-.021*sign_x
		w.box(base+Vector3(.101*sign_x,h*.5,.0),Vector3(.021,h,.197),wood)
		w.box(base+Vector3(.076*sign_x,.164,.109),Vector3(.071,.317,.018),cut)
		for height: float in [.044,.287]:
			var pin := base+Vector3(.102*sign_x,height,.114)
			w.tube(pin,pin+Vector3.BACK*.008,.005,IRON,-1,7)
	w.box(base+Vector3(0,.16,.098),Vector3(.196,.317,.009),DARK)
	w.box(base+Vector3(0,.092,.109),Vector3(.079,.184,.018),cut)
	w.box(base+Vector3(0,.287,.109),Vector3(.079,.055,.018),cut)
	var hole := base+Vector3(0,.222,.114)
	w.tube(hole,hole+Vector3.BACK*.008,.05,wood,.048,22)
	w.tube(hole+Vector3.BACK*.008,hole+Vector3.BACK*.009,.038,Color(.005,.004,.003,.61),-1,22)
	w.tube(base+Vector3(0,.141,.114),base+Vector3(0,.141,.146 if broken else .211),.011,wood,.009)
	var roof := base+Vector3(.0,.347,.025)
	var tilt := Basis(Vector3.BACK,-.201)
	if broken:
		roof = Vector3(.24,.041,.214)
		tilt = Basis(Vector3.UP,.57)*Basis(Vector3.BACK,-.19)
	for i in 3:
		var board := roof+tilt*Vector3(.105*(i-1),.0,.0)
		w.box(board,Vector3(.104,.028,.344-.006*i),wood.lightened(i*.019),tilt)
	for i in 6:
		var x := -.092+.034*i
		if broken:
			var splinter := base+Vector3(x,.322,.104)
			w.tube(splinter,splinter+Vector3(-.007,.019+.009*(i%3),.002),.016,cut,.002,5)
		else:
			var fill := .019-x*.201
			w.box(base+Vector3(x,.315+fill*.5,.109),Vector3(.034,fill,.018),cut)
	w.end(pole,"NestBox")
	return point+pole.basis*(roof+Vector3(0,.016,.072))


func build(w: Joinery, home: Vector3, yaw: float, phase: float) -> void:
	_home = home
	_heading = yaw
	_phase = phase
	add_child(_root)
	_root.position.y = .041
	_root.add_child(_head)
	_head.position = Vector3(0,.016,.027)
	w.begin()
	w.egg(Vector3.ZERO,Vector3(.022,.023,.042),BREAST,Vector3(-.21,0,0),16)
	w.egg(Vector3(0,.008,-.004),Vector3(.02,.018,.04),OLIVE,Vector3(-.167,0,0),16)
	w.egg(Vector3(0,-.013,.018),Vector3(.005,.01,.024),BLACK,Vector3(-.49,0,0),12)
	for i in 5:
		var side := .0047*(i-2)
		w.egg(Vector3(side,.001,-.059),Vector3(.0039,.002,.033),TIPS if i%4==0 else SLATE,
				Vector3(-.02,-11.*side,.0),10)
	w.end(_root,"Breast")
	_root.add_child(_legs)
	_legs.position = Vector3(0,-.016,-.009)
	w.begin()
	for s: float in [-1,1]:
		var foot := Vector3(.009*s,-.025,.014)
		w.tube(foot,foot+Vector3(0,.025,-.014),.0014,LEG,-1,6)
		for toe: float in [-1,1]:
			w.tube(foot,foot+Vector3(.005*toe,.0,.013),.0011,LEG,.0005,6)
		w.tube(foot,foot+Vector3(.001*s,.0,-.01),.001,LEG,.0006,6)
	w.end(_legs,"Feet")
	w.begin()
	w.egg(Vector3.ZERO,Vector3(.017,.018,.02),BLACK,Vector3.ZERO,16)
	w.tube(Vector3(.0,.0,.016),Vector3(.0,-.002,.032),.004,SLATE,.0006,8)
	for s: float in [-1,1]:
		w.egg(Vector3(.013*s,-.004,.003),Vector3(.0046,.007,.013),CLOUD,
				Vector3(-.12,-.16*s,.0),12)
		var eye := Vector3(.0147*s,.004,.008)
		w.egg(eye,Vector3.ONE*.0025,BLACK,Vector3.ZERO,10)
		w.egg(eye+Vector3(.002*s,.001,.001),Vector3.ONE*.0007,CLOUD,Vector3.ZERO,8)
	w.end(_head,"Cap")
	for s: float in [-1,1]:
		var wing := Node3D.new()
		_wings.append(wing)
		_root.add_child(wing)
		wing.position = Vector3(.016*s,.01,.008)
		w.begin()
		w.egg(Vector3(.007*s,-.004,-.012),Vector3(.006,.013,.024),SLATE,Vector3(-.21,0,0),12)
		for i in 7:
			var at := Vector3(.008*s,-.014+.0029*i,-.029-.002*i)
			w.egg(at,Vector3(.002,.0037,.027+.0037*i),TIPS if i%2 else SLATE,
					Vector3(.038*i-.219,.04*s,.0),10)
			w.egg(at+Vector3(.0021*s,.0,.011),Vector3(.001,.0025,.0029),CLOUD,Vector3.ZERO,8)
		w.end(wing,"Wing")
	visible = false


# Returns 1 on a call and 2 on a launch, so audio follows the visible bird.
func tick(t: float, eye: Vector3, present: bool, moving: bool) -> int:
	if not present:
		state = State.EMPTY
		visible = false
		return 0
	var distance := eye.distance_to(_home)
	var cue := 0
	if state==State.EMPTY:
		if _appeared and (distance<12. or t-_start<9.):
			return 0
		state = State.LANDING if moving and (_appeared or t>.5) else State.PERCHED
		_appeared = true
		_start = t
		_next_call = t+.34
	if state==State.LANDING and t-_start>=FLIGHT:
		state = State.PERCHED
	if state==State.PERCHED and distance<flight_distance+.54*cos(_phase) and moving and t-_start>.26:
		state = State.LEAVING
		_start = t
		cue = 2
	if state==State.LEAVING and t-_start>=FLIGHT:
		state = State.EMPTY
		visible = false
		return 0
	visible = distance<61.
	if not visible:
		return 0
	var flight := .0
	var roll := .0
	var yaw := _heading
	position = _home
	if state!=State.PERCHED:
		var sign_z := 1. if state==State.LEAVING else -1.
		var u := clampf((t-_start)/FLIGHT,.0,1.)
		var d := u if sign_z>0. else 1.-u
		flight = smoothstep(.0,.056,d)
		var forward := Vector3(sin(yaw),0,cos(yaw))
		var side := forward.cross(Vector3.UP)
		position += forward*(13.*d)+Vector3.UP*(14.*d-.21*sin(19.*d))
		position += side*(4.*d*d)
		yaw += atan2(-8.*d,13.)+(PI*smoothstep(.0,.13,d) if sign_z<0. else .0)
		roll = -.27*flight*sign_z
	elif t>=_next_call and distance<28.:
		_next_call = t+9.4+3.1*cos(t+_phase)
		cue = 1
	rotation.y = yaw
	var h := t+_phase if moving else .0
	var beat := sin(76.*h+.47*sin(11.*h))
	var turn := tanh(4.2*sin(2.27*h))*.53
	_head.rotation = Vector3(.078*sin(4.6*h),turn,-.27*turn)*(1.-flight)
	_legs.rotation.x = 1.94*flight
	_root.rotation.x = roll+.03*sin(5.1*h)
	for i in 2:
		var s := float(i*2-1)
		var wing := _wings[i]
		wing.basis = Basis(Vector3.BACK,s*flight*(.32+.94*beat)) \
				* Basis(Vector3.UP,-s*flight*(1.3+.13*beat)) \
				* Basis(Vector3.FORWARD,s*flight*1.44)
	return cue
