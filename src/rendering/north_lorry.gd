extends "res://src/rendering/depot_lorry.gd"
## Seven. The rear axle follows a straight, a circular fillet and another
## straight. The front axle and four tyre paths follow from the wheelbase.
const Runner := preload("res://src/rendering/supply_runner.gd")
const HOLD := -108.15
const RUN_IN := 14.15
const DEPART := 23.50
const ARRIVE := 34.30
const STRAIGHT := 6.26
const CURVE := 5.70
const FINISH := STRAIGHT + CURVE*PI/2 + 6.64
const FACE := Vector3(0,1.45,-2.765)
const DOOR_PLATE := Vector3(0.911,1.202,-1.035)
var marks: Array[Node3D] = []
var opened := 0.0
var speed := 0.0
var travelled := 0.0
var _glass: MeshInstance3D
var _bulbs := StandardMaterial3D.new()


func _ready() -> void:
	super()
	_glass = door.get_node("DepotDoorGlass")
	var signboard := Stencil.new()
	for i in 3:
		var frame := Node3D.new()
		frame.name = ["GrilleSeven","PassengerSeven","DriverSeven"][i]
		body.add_child(frame)
		frame.position = [FACE,DOOR_PLATE,DOOR_PLATE*Vector3(-1,1,1)][i]
		frame.rotation.y = [PI,PI/2,-PI/2][i]
		signboard._place(frame,"ConvoySeven",Vector3.ZERO,38,signboard.plate)
		marks.append(frame)
	_bulbs.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bulbs.emission_enabled = true
	_bulbs.emission = Color(1.0,0.93,0.76)
	for side: float in [-1,1]:
		var slit := MeshInstance3D.new()
		slit.name = "SlitL" if side<0 else "SlitR"
		var strip := BoxMesh.new()
		strip.size = Vector3(0.204,0.029,0.012)
		slit.mesh = strip
		slit.material_override = _bulbs
		slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slit.position = Vector3(side*0.71,1.187,-2.626)
		body.add_child(slit)
	drive(0.0,false)


# Distance beyond the inspection stop. A negative value is the approach.
static func route(t: float) -> float:
	if t<5.5:
		return -RUN_IN*(1.0-Runner._distance(t,0.0,5.50))
	return FINISH*Runner._distance(t,DEPART,ARRIVE)


static func frame_at(d: float) -> Transform3D:
	var arc := clampf((d-STRAIGHT)/CURVE,0,PI/2)
	var rear := Vector3(CURVE*(1.0-cos(arc)),0,HOLD-REAR+minf(d,STRAIGHT)+CURVE*sin(arc))
	rear.x += maxf(0,d-STRAIGHT-CURVE*PI/2)
	var orientation := Basis(Vector3.UP,PI+arc)
	return Transform3D(orientation,rear-orientation.z*REAR)


func drive(t: float, stopped: bool) -> void:
	var d := route(t)
	travelled = d+RUN_IN
	transform = frame_at(d)
	speed = 0.0 if stopped else maxf(0.0,(route(t+0.01)-route(t-0.01))/0.02)
	pose(travelled,speed)
	var arc := clampf((d-STRAIGHT)/CURVE,0,PI/2)
	var steer := smoothstep(STRAIGHT-0.7,STRAIGHT+0.7,d)*(1.0-smoothstep(FINISH-7.34,FINISH-5.94,d))
	for i in wheels.size():
		var wheel := wheels[i]
		var inside := wheel.position.x<0
		var radius := CURVE+wheel.position.x
		var angle := atan2(REAR-FRONT,radius)*steer if i<2 else 0.0
		var lane := Vector2(radius,REAR-FRONT).length() if i<2 else radius
		var roll := -(travelled+arc*(lane-CURVE))/RADIUS
		wheel.basis = Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,roll)*Basis(Vector3.UP,PI if inside else 0.0)
	opened = smoothstep(5.70,6.36,t)*(1.0-smoothstep(16.90,17.80,t))
	_glass.position.y = -0.59*opened
	_glass.visible = opened<0.98
	var fade := 1.0-smoothstep(34.56,35.04,t)
	_bulbs.emission_energy_multiplier = 1.12*fade
	_bulbs.albedo_color = Color(0.08,0.08,0.08).lerp(Color.WHITE,fade)


func nearest_mark(ear: Vector3) -> Node3D:
	var direction := body.to_local(ear).normalized()
	var best := -1.0
	var visible_mark: Node3D
	for mark in marks:
		var score := direction.dot(mark.basis.z)
		if score>best:
			best = score
			visible_mark = mark
	return visible_mark if best>0.42 else null


class Stencil extends "res://src/rendering/hamlet.gd":
	func plate() -> void:
		_board(Vector3.ZERO,Vector3(0.403,0.419,0.031),0.225)
		_board(Vector3(0,0,0.016),Vector3(0.385,0.40,0.006),0.013)
		_board(Vector3(0,0.125,0.021),Vector3(0.212,0.044,0.004),0.89)
		_board(Vector3(0.018,-0.009,0.021),Vector3(0.047,0.287,0.004),0.89,
				Basis(Vector3.BACK,-0.484))
		_board(Vector3(0.015,-0.012,0.023),Vector3(0.131,0.024,0.003),0.89)
		for s: float in [-1,1]:
			for h: float in [-1,1]:
				_board(Vector3(0.163*s,0.17*h,0.022),Vector3(0.016,0.016,0.011),0.39)
