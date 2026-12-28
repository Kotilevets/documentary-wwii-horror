extends Node3D
const Transfer := preload("res://src/rendering/transfer106.gd")
const Family := preload("res://src/rendering/road_captives.gd")
const Palm := preload("res://src/rendering/palm87.gd")

@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _curve() -> void:
	var ordered := true
	var finite := true
	var quiet := true
	var peak := PackedFloat32Array()
	for mass in [.11,.31,.55,1.36,3.10]:
		var height := .0
		for d in [.04,.17,.34,.65]:
			var last := 0.
			for i in range(-10,241):
				var t: float = i*.005
				var sample := Transfer.sample(t,0.,d,mass)
				var fixed := Transfer.sample(t,0.,d,mass,true)
				var pressure := Transfer.pressures(t/d)
				ordered = ordered and sample.y>=last and absf(sample.x+sample.y-1.)<.000001
				ordered = ordered and maxf(pressure.x,pressure.y)==1. and pressure.x>=sample.x-.02 and pressure.y>=sample.y-.02
				quiet = quiet and fixed==Vector4(sample.x,sample.y,.0,.0)
				finite = finite and sample.is_finite() and absf(sample.z)<.024 and absf(sample.w)<.11
				if d==.34: height = maxf(height,sample.z)
				last = sample.y
		peak.append(height)
	check(ordered,"support conserved, no release without an opposing contact")
	check(quiet,"same load without secondary motion")
	check(finite and Transfer.sample(.1,0.,0.,0.).is_finite(),"bounded response including short durations")
	check(peak[0]<peak[1] and peak[1]<peak[2] and peak[2]<peak[3] and peak[3]<peak[4],
			"peak displacement by mass in m "+str(peak))


# Independent small-step integration of the contact spring, including free decay.
func _integrate() -> void:
	var error := 0.
	for m in [.11,.55,1.36]:
		var stiffness: float = Transfer.STIFFNESS+345.*m
		var omega := sqrt(stiffness/(.24+m))
		var velocity := .0
		var y := .0
		var dt := .00002
		for i in 31000:
			var t := i*dt
			if i%250==0:
				error = maxf(error,absf(y-Transfer.sample(t,0.,.34,m).z))
			var target: float = 9.81*m/stiffness*pow(sin(PI*t/.34),2.) if t<.34 else .0
			velocity += dt*(omega*omega*(target-y)-2.*Transfer.DAMPING*omega*velocity)
			y += velocity*dt
	check(error<.00001,"analytical drop vs integrated displacement, error in m "+str(error))


func _loaf() -> void:
	var group := Node3D.new()
	add_child(group)
	var scene := Family.new()
	scene.attach(group)
	var balanced := true
	var worst := .0
	var last := 1.
	var saved := Transform3D.IDENTITY
	for i in 39:
		var age := 3.18+i*.02
		scene.pose(7.+age,age)
		var weights := scene.support106
		balanced = balanced and absf(weights.x+weights.y+weights.z-1.)<.00001 and weights.x<=last+.00001
		last = weights.x
		var loaf := scene._piece.global_transform
		if i==22: saved = loaf
		for j in 3:
			if weights[j]<.01: continue
			var child := j>0
			var actor := scene._people[int(child)]
			var palm: Transform3D = actor.global_transform*actor.get_bone_pose(14 if j==2 else 13)
			var target: Transform3D = loaf*Palm.loaf(child,1. if j==2 else -1.)
			worst = maxf(worst,palm.origin.distance_to(target.origin))
	check(balanced and last==0.,"one loaf, three supports, mother unloads continuously")
	check(worst<.0001,"loaded palms on the moving crust, max error in m "+str(worst))
	scene.pose(10.62,3.62)
	check(saved.is_equal_approx(scene._piece.global_transform),"seeking back restores the pose")
	GameState.settings["reduce_motion"] = true
	scene.pose(10.58,3.58)
	var rest := scene._piece.global_position.y
	GameState.settings["reduce_motion"] = false
	scene.pose(10.58,3.58)
	var offset := rest-scene._piece.global_position.y
	check(absf(offset-Transfer.sample(3.58,3.42,.34,.31).z)<.00001,"reduced motion removes the drop")
	group.free()


func _run() -> void:
	guard.begin("Transfer106")
	GameState.settings["reduce_motion"] = false
	_curve()
	_integrate()
	_loaf()
	guard.end("Transfer106")
	guard.finish(passed,failed)
