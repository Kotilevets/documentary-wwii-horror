extends Node3D
## The receiver stays bolted to the lid. Transport its parent, with both
## grips, dial and headphones in that same frame, right out to the post.
const Receipt := preload("res://src/rendering/depot_receipt.gd")
const Cases := preload("res://src/rendering/cargo_cases.gd")
const Operator := preload("res://src/rendering/depot_operator.gd")
const Transmission := preload("res://src/rendering/field_transmission.gd")
const START := Receipt.LoadCrew.FINISH + Receipt.FINISH + 3.2
const ORIGIN := Cases.BENCH+Vector3.UP*(Cases.TOP+1.5*Cases.HEIGHT)
const POST := Vector3(12.85,1.03,-73.73)
const TURN := -0.21
var man := Operator.new(0)
var air := Transmission.new()
var clock := 0.0
var extension := 0.0
var tuning := 0.0
var strength := 0.0
var rig: Cases.Radio.Rig
var crate: Node3D
var _receipt: Receipt
var _bay: Receipt.LoadCrew
var _halt := false


func build(receipt: Receipt, bay: Receipt.LoadCrew) -> void:
	_receipt = receipt
	_bay = bay
	crate = receipt.crate
	rig = Cases.Radio.rig(crate)
	var table := Node3D.new()
	table.name = "WirelessStand"
	table.position = Vector3(POST.x,0,POST.z)
	table.rotation.y = TURN
	add_child(table)
	var wood := FoldTable.new()
	wood._place(table,"FoldingTrestle",Vector3.ZERO,35,wood.make)
	table.get_node("FoldingTrestle").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	FoldTable.Studies.contact(table,"FootShade",Vector3.ZERO,Vector2(1.38,0.64))
	add_child(man)
	air.name = "Wireless"
	add_child(air)


func silence() -> void:
	man.gait.silence()
	air.silence()


func reset() -> void:
	silence()
	hide()
	man.hide()
	man.gait.rest()
	man.position = Receipt.route(0)
	man.rotation.y = PI
	clock = 0.0
	_halt = false
	extension = 0.0
	tuning = 0.0
	strength = 0.0
	rig.extend_rod(0.0)
	rig.tune(0.0,0.0)
	rig.wear(man._head.global_transform,0.0)


func _approach(t: float) -> void:
	var direction := Receipt.route(t+0.15)-Receipt.route(t-0.18)
	var face := PI
	if direction.length_squared()>0.000001:
		face = atan2(-direction.x,-direction.z)
	man.position = Receipt.route(t)+Vector3.FORWARD*(0.095*smoothstep(4.92,5.83,t))
	man.rotation.y = lerp_angle(face,0.0,smoothstep(5.34,5.88,t))


func _carry(t: float) -> void:
	# Step back from the full-width bench before sidestepping left
	# between the canvas post and the guard. Lower onto the cross legs.
	var slide := Receipt.Runner._distance(t,7.81,10.94)
	var step := Receipt.Runner._distance(t,7.33,10.25)
	var walking := smoothstep(7.33,7.80,t)*(1.0-smoothstep(10.49,10.94,t))
	var level := lerpf(ORIGIN.y,1.236,smoothstep(6.91,7.56,t))
	level = lerpf(level,POST.y,smoothstep(10.96,11.74,t))
	level += 0.011*walking*sin(t*9.3)
	var centre := Vector3(lerpf(ORIGIN.x,POST.x,slide),level,lerpf(ORIGIN.z,POST.z,step))
	var yaw := TURN*smoothstep(9.68,10.86,t)+0.19*walking
	crate.rotation = Vector3(0,yaw,0.012*walking*sin(4.65*t))
	crate.position = centre
	var reach := lerpf(0.52,0.46,smoothstep(12.22,12.96,t))
	man.position = centre+Basis(Vector3.UP,yaw)*Vector3(0,-level,reach)
	man.rotation.y = yaw


func advance(dt: float, alert: float) -> bool:
	var before := clock
	clock = maxf(0.0,_bay.clock-START)
	if alert>=0 and not _halt:
		silence()
	_halt = alert>=0
	var t := clock
	if t<12.5:
		for i in 2:
			_receipt.crew(i,dt,alert,t,man.position,9.52)
	if t<=0:
		return true
	if t<4.2:
		_receipt.hinge.rotation.y = 1.56*smoothstep(0.18,1.30,t)*(1.0-smoothstep(2.98,4.04,t))
	man.visible = t>0.67
	if t<5.90:
		_approach(t)
	else:
		_carry(t)
	extension = 0.18*smoothstep(13.5,14.2,t)+0.82*smoothstep(14.2,15.6,t)
	tuning = Transmission.tune_at(t)
	strength = smoothstep(21.82,22.26,t)*exp(-pow((tuning-0.624)*6.8,2))
	strength *= 0.86+0.08*sin(17.2*t)+0.06*cos(27.1*t)
	strength *= 1.0-smoothstep(31.03,31.70,t)
	rig.extend_rod(extension)
	rig.tune(tuning,strength)
	man.pose(t,dt,alert,crate,rig)
	if not _halt and t<=32.0:
		air.advance(before,t,_bay,crate,rig)
	return t<12.5


class FoldTable extends "res://src/rendering/hamlet.gd":
	const TOP := POST.y-Cases.HEIGHT*0.5

	func make() -> void:
		for i in 4:
			_board(Vector3(0,TOP-0.024,(i-1.5)*0.128),Vector3(1.19,0.048,0.124),0.105+i*0.016)
		for s: float in [-1,1]:
			var x := 0.417*s
			_board(Vector3(x,TOP-0.086,0),Vector3(0.121,0.076,0.5),0.117)
			for e: float in [-1,1]:
				var ax := Basis(Vector3.RIGHT,0.527*e)
				var leg := Vector3(x+0.032*e,0.399,0)
				_board(leg,Vector3(0.061,0.918,0.057),TIMBER,ax)
				_board(leg+ax.y*0.319,Vector3(0.066,0.053,0.063),IRON,ax)
				_board(leg-ax.y*0.407,Vector3(0.065,0.067,0.059),IRON,ax)
				_board(Vector3(x,TOP+0.001,e*0.203),Vector3(0.017,0.003,0.014),EDGE)
			_board(Vector3(x,0.4,0),Vector3(0.154,0.034,0.034),IRON)
			_board(Vector3(x+0.078*s,0.4,0),Vector3(0.01,0.026,0.026),0.35)
			_board(Vector3(0,0.182,s*0.138),Vector3(0.87,0.048,0.045),0.095)
			_board(Vector3(0,TOP-0.086,s*0.218),Vector3(0.82,0.071,0.047),0.137)
