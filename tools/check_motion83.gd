extends Node3D
## Inspect the transforms used by the game, including the sole in world
## space and the same fingertip/kerchief across the whole nod.
const Actor := preload("res://src/rendering/neighbours77.gd")
const Motion := preload("res://src/rendering/motion83.gd")
const View := preload("res://src/rendering/homecoming_view.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passes += int(ok)
	failures += int(not ok)


func _sole() -> void:
	for side: float in [-1.,1.]:
		for rush: float in [.0,.5,1.]:
			var support := lerpf(.544,.346,rush)
			var stride := lerpf(1.31,2.1,rush)
			# From heel strike to flat, then flat to toe-off. A pivot at an
			# outward angle has to remain fixed in X as well as Z.
			for toe in [false,true]:
				var start := support-.137 if toe else .0
				var end := support if toe else .111
				var tap := Vector3(.0,-.079,-.171 if toe else .058)
				var base := Vector3.ZERO
				var drift := .0
				for i in 41:
					var u := lerpf(start,end,i/40.)
					var boot := Motion.shoe(side,u,stride,support,1.,rush,.112,.094,.029,1.)
					var point := boot*tap+Vector3.FORWARD*(u*stride)
					if i==0:
						base = point
					drift = maxf(drift,point.distance_to(base))
				check(drift<.00002 and absf(base.y)<.00001,"sole planted %s, %s, %s" % [side,rush,toe])
			var previous := Vector3.ZERO
			var highest := .0
			var jump := .0
			for i in 601:
				var boot := Motion.shoe(side,i/600.,stride,support,1.,rush,.112,.094,.029,1.)
				if i>0:
					jump = maxf(jump,boot.origin.distance_to(previous))
				previous = boot.origin
				highest = maxf(highest,boot.origin.y)
			check(highest>.165 and jump<.009,"smooth clearance and heel strike %s, %s"%[side,rush])


func _pace() -> void:
	var slow := Motion.Balance.new()
	var fast := Motion.Balance.new()
	for item in [slow,fast]:
		item.reset(.16,.0,1.31,.0)
	for i in 90:
		var speed := 1.31 if i<28 else (3.77 if i<74 else .0)
		var walking := float(speed>.0)
		slow.advance(1./30.,speed/30.,walking,1.31,.0)
		for j in 4:
			fast.advance(1./120.,speed/120.,walking,1.31,.0)
	check(absf(angle_difference(slow.phase*TAU,fast.phase*TAU))<.021,"same stride timing at 30 and 120 fps")
	check(slow.pace==.0 and fast.pace==.0,"both boots settle after running")
	var turn := Motion.Balance.new()
	turn.reset(.61,.0,1.28,2.95)
	var locked := Vector3.ZERO
	var shift := .0
	var left := Transform3D(Basis.IDENTITY,Vector3(-.112,.079,-.029))
	for i in 24:
		var yaw := -2.96+.01*i
		turn.advance(1./60.,.0,.0,1.28,yaw)
		var sole := Basis(Vector3.UP,yaw)*turn.plant(0,left,1.).origin
		if i==15:
			locked = sole
		elif i>15:
			shift = maxf(shift,sole.distance_to(locked))
	check(shift<.0001,"leading foot stays on the ground through the second step")


func _cast(role: String) -> void:
	var person := Actor.new()
	add_child(person)
	person.build(role,1)
	var rig := person._actor
	var head := Vector3(0.,1.51,-.059)*rig.height
	var look := head+Vector3.FORWARD*1.7
	var valid := true
	var extension := .0
	var flight := false
	var grip := .0
	for i in 242:
		var walking := i<210
		person.position.z -= (1.39 if i<75 else 3.78)/60. if walking else .0
		person.pose(i/60.,float(walking),.6 if i>195 else .0,.2,person.position+look)
		if i>115 and i<210:
			flight = flight or minf(rig.get_bone_pose_position(9).y,rig.get_bone_pose_position(12).y)>.089
		for j in rig.get_bone_count():
			valid = valid and rig.get_bone_pose(j).is_finite()
			extension = maxf(extension,rig.get_bone_pose_scale(j).y)
		if role=="teacher":
			var book := Transform3D(Basis.from_euler(Vector3(.19,.0,-.214)),Vector3(.134,.252,-.167))
			var forearm := (rig.get_bone_pose(0)*book).affine_inverse()*rig.get_bone_pose(6)
			var pad := forearm*Vector3(-.06855,-.333,-.0042)
			grip = maxf(grip,absf(pad.z+.020))
			valid = valid and absf(pad.x)<.075 and absf(pad.y)<.108
			var cuff := forearm*(Vector3.DOWN*.238)
			valid = valid and cuff.z<-.062
	check(valid and extension<1.097,"%s limbs %.3f"%[role,extension])
	check(flight,role+" catch-up run has a flight phase")
	if role=="teacher":
		check(grip<.004,"fingers on the cover, %.1f mm error"%(grip*1000.))
	check(absf(rig.get_bone_pose_position(9).y-.079)<.0001 and absf(rig.get_bone_pose_position(12).y-.079)<.0001,role+" stops")
	var frame := rig.get_bone_pose(4)
	person.pose(241./60.,.0,.6,.2,person.position+look)
	check(frame.is_equal_approx(rig.get_bone_pose(4)),role+" pause freezes gesture")
	person.pose(.1,.0,.0,.0,person.position+look)
	person.pose(.116,.0,.0,.0,person.position+look+Vector3.RIGHT*1.29)
	var gaze: Vector4 = rig.fabric.get_shader_parameter("gaze")
	if role!="guard":
		check(gaze.x>2. and absf(rig.get_bone_pose(1).basis.z.x)<.12,role+" eyes lead neck toward the target")
	var rear := rig.to_global(rig.get_bone_pose_position(12))
	person.rotation.y = .54
	person.pose(.237,.0,.0,.0,person.position+look)
	check(rig.get_bone_pose_position(9).y>.127 and rear.distance_to(rig.to_global(rig.get_bone_pose_position(12)))<.006,role+" one foot pivots")
	person.free()


func _reunion() -> void:
	var view := View.new()
	add_child(view)
	view.build()
	var woman := view.neighbor
	var worst := .0
	for i in 91:
		var t := 2.47+.01*i
		view._waiting(3,t)
		var fingertip := woman.get_bone_pose(14)*Vector3(-.00976,.094,-.013)
		var knot := woman.get_bone_pose(1)*Vector3(.0,-.125,-.099)
		worst = maxf(worst,absf(fingertip.distance_to(knot)-.035))
	check(worst<.004,"finger follows the moving kerchief")
	var wrist := woman.get_bone_pose(14)
	view._waiting(3,5.42)
	view._waiting(3,3.37)
	check(wrist.is_equal_approx(woman.get_bone_pose(14)),"watching the shot again reproduces the gesture")
	view.free()


func _run() -> void:
	guard.begin("Motion83")
	var quiet := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_sole()
	_pace()
	for role: String in Actor.STATURE:
		_cast(role)
	_reunion()
	GameState.settings["reduce_motion"] = quiet
	for i in 3:
		await get_tree().process_frame
	guard.end("Motion83")
	guard.finish(passes,failures)
