extends Node3D
## Sample live limb solvers with a turned torso and no actor scene.
const Shoulders := preload("res://src/rendering/shoulders102.gd")
const Crowd := preload("res://src/rendering/village_people.gd")
const Captives := preload("res://src/rendering/road_captives.gd")
const Stride := preload("res://src/ai/patrol_stride.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")

@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _motion() -> void:
	var mirror := Vector3(-1.,1.,1.)
	var symmetric := true
	var continuous := true
	var scaled := true
	var last := Vector3.ZERO
	for i in 181:
		var a := PI*i/180.
		var wrist := Vector3(.09*sin(a),-.52*cos(a),-.48*sin(a))
		var d := Shoulders.reach(1.,wrist)
		symmetric = symmetric and (d*mirror).is_equal_approx(Shoulders.reach(-1.,wrist*mirror))
		scaled = scaled and (.72*d).distance_to(Shoulders.reach(1.,.72*wrist,.72))<.000001
		continuous = continuous and d.distance_to(last)<.0015 and d.length()<.034
		last = d
	check(symmetric and scaled,"mirrored and scaled clavicle paths")
	check(continuous and last.y>.018,"continuous rise from rest through overhead reach")
	check(Shoulders.reach(1.,Vector3.DOWN*.59).is_zero_approx(),"relaxed arm")
	check(Shoulders.reach(1.,Vector3(-.33,-.12,-.22)).z<-.015,"cross-body reach")


func _limbs() -> void:
	var person := Captives.Prisoner.new()
	person.add_child(person.piece)
	for bone in Crowd.BONE_NAMES:
		person.add_bone(bone)
	person.add_bone("PalmL")
	person.add_bone("PalmR")
	var chest := Basis.from_euler(Vector3(.19,.52,-.08))
	person.spine = chest
	person.hips = Vector3(.04,.79,.08)
	person._joint(0,person.hips,chest)
	var street := true
	var captive := true
	var relocated := true
	for j in 2:
		var side := 2.*j-1.
		var id := 3+2*j
		var origin := person.hips+chest*Vector3(.174*side,.485,0.)
		for i in 31:
			var angle := PI*i/30.
			var palm := origin+chest*Vector3(.062*side,-.50*cos(angle),-.45*sin(angle))
			person._bend(id,origin,palm,chest*Vector3(.5*side,-.77,.23),.31)
			var tip := person.get_bone_pose(id+1)*(Vector3.DOWN*.31)
			street = street and tip.distance_to(palm)<.00001
			if i==15:
				relocated = relocated and person.get_bone_pose_position(id).distance_to(origin)>.013
			person._arm(j,palm,float(i)/30.)
			tip = person.get_bone_pose(id+1)*(Vector3.DOWN*.327)
			captive = captive and tip.distance_to(palm)<.00001
			captive = captive and person.get_bone_pose_position(13+j).distance_to(palm)<.00001
	check(street and relocated,"street sleeve follows shoulder and keeps wrist target")
	check(captive,"road sleeve and palm agree at 62 arm angles")
	person.free()


func _geometry() -> void:
	var placket := Vector3(.022,.47,-.146)
	var front := Vector3(.098,.46,-.112)
	var yoke := Vector3(.084,.501,.05)
	check(Shoulders.torso(placket,1.,false)==placket and Shoulders.torso(front,1.,false).z<front.z-.004,
			"clavicle relief clear of buttons")
	check(Shoulders.torso(yoke,1.,false).y>yoke.y+.008,"trapezius slope")
	var elbow := Vector3(.04,-.31,.013)
	check(Shoulders.deltoid(elbow,1.,1.)==elbow,"preserve elbow crease")
	var arm := Shape._surface("Arm",Shape.SECTIONS.Arm,20,.0,0,1.)
	var arrays := arm.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var outer := 15*20+5
	check(vertices[outer].x>.077 and normals[outer].is_finite(),"patrol deltoid on fitted sleeve")
	var target := Vector3(-.12,-.21,-.31)
	var socket := Shoulders.reach(1.,target)
	var above := Stride.ELBOW-Stride.SHOULDER
	var below := Stride.WRIST-Stride.ELBOW
	var solve := Stride._solve(above,below,socket,target,Vector3(.64,-1.,.44))
	var rotation: Basis = solve[0]
	var hand := socket+rotation*(above+below.rotated(Vector3.RIGHT,solve[1]))
	check(hand.distance_to(target)<.00001,"patrol wrist after socket translation")


func _signals() -> void:
	var stride := Stride.new()
	for i in 2:
		stride._arms.append(MeshInstance3D.new())
	stride._right_base = Transform3D(Basis.IDENTITY,Vector3(.25,1.16,0.))
	var anchor := stride._right_base*Stride.SHOULDER
	var accurate := true
	var high := .0
	for cue: Vector4 in [Vector4(1.35,1.32,.82,1.),Vector4(.56,1.43,.57,1.),Vector4(1.16,-.16,.23,1.)]:
		var aim := Basis(Vector3.UP,-.72*smoothstep(1.,1.43,cue.y))*Basis(Vector3.RIGHT,cue.x)*Basis(Vector3.BACK,cue.z)
		var below := Stride.PALM-Stride.ELBOW
		var palm := anchor+aim*(Stride.ELBOW-Stride.SHOULDER+below.rotated(Vector3.RIGHT,cue.y))
		stride.signal_hand(cue)
		var solved := stride._arms[1].transform
		var actual := solved*(Stride.ELBOW+below.rotated(Vector3.RIGHT,stride._signal_flex))
		accurate = accurate and actual.distance_to(palm)<.00002
		high = maxf(high,(solved*Stride.SHOULDER-anchor).y)
	check(accurate and high>.004,"signal palm retains its path above a moving shoulder")
	stride.signal_hand(Vector4.ZERO)
	check(stride._arms[1].transform.is_equal_approx(stride._right_base),"signal release returns to rest")
	for arm in stride._arms:
		arm.free()


func _run() -> void:
	guard.begin("Shoulders102")
	_motion()
	_limbs()
	_geometry()
	_signals()
	guard.end("Shoulders102")
	guard.finish(passed,failed)
