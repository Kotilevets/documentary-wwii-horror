extends Node3D
const Crowd := preload("res://src/rendering/village_people.gd")
const Road := preload("res://src/rendering/road_captives.gd")
const Wall := preload("res://src/rendering/garrison_leaf.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
const Palm := preload("res://src/rendering/palm87.gd")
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


func _hands() -> void:
	for i in 5:
		var left := Palm.path(i,-1.,Palm.Form.LOOSE)
		var right := Palm.path(i,1.,Palm.Form.LOOSE)
		var valid := left.size()==4 and right.size()==4
		for j in 4:
			valid = valid and left[j].is_equal_approx(right[j]*Vector3(-1,1,1))
			if j:
				valid = valid and left[j].distance_to(left[j-1])>.009
		check(valid,"paired joint centres "+str(i))
	var finger := Palm.path(0,-1.,Palm.Form.HUSH)
	check(finger[3].is_equal_approx(Vector3(.028,.101,0.)),"lookout reaches lips")
	var person := Actor.new()
	add_child(person)
	person.build("teacher",1)
	var mesh := person._actor.piece.mesh.surface_get_arrays(0)
	var cover := Transform3D(Basis.from_euler(Vector3(.19,.0,-.214)),Palm.BOOK).affine_inverse()
	var contacts := 0
	var count := 0
	var nails := 0
	var deepest := -1.
	for i in mesh[Mesh.ARRAY_VERTEX].size():
		var c: Color = mesh[Mesh.ARRAY_COLOR][i]
		if mesh[Mesh.ARRAY_BONES][4*i]!=0 or absf(c.a-.665)>.005:
			continue
		var p: Vector3 = cover*mesh[Mesh.ARRAY_VERTEX][i]
		if absf(p.x)>.075 or absf(p.y)>.107 or p.z>.0:
			continue
		count+=1
		deepest=maxf(deepest,p.z)
		contacts+=int(p.z>-.014)
		nails+=int(c.r>.38)
	check(count>400 and deepest<=-.013 and contacts>16,"cover contact, %d of %d vertices"%[contacts,count])
	check(nails>10,"nail beds visible on the cover")
	person.free()


func _bread() -> void:
	var yard := Road.new()
	yard.attach(self)
	var worst := .0
	var root := yard._people[0]
	var child := yard._people[1]
	var stable := true
	for i in range(19,53):
		var t := i*.1
		yard.pose(t,t)
		var loaf := yard._piece.global_transform
		if t<3.63:
			var palm := root.global_transform*root.get_bone_pose(13)
			worst=maxf(worst,palm.origin.distance_to(loaf*Palm.loaf(false,-1.).origin))
		if t>3.56:
			for j in 2:
				var palm := child.global_transform*child.get_bone_pose(13+j)
				worst=maxf(worst,palm.origin.distance_to(loaf*Palm.loaf(true,j*2.-1.).origin))
		if t>3.83:
			stable=stable and child.fabric.get_shader_parameter("open_l87")==Vector3.ZERO
			stable=stable and child.fabric.get_shader_parameter("open_r87")==Vector3.ZERO
	check(worst<.0002,"two-sided grip moves with the bread")
	check(stable,"child closes both hands")
	var opened: Vector3 = root.fabric.get_shader_parameter("open_l87")
	check(opened.length()>.02,"adult releases after transfer")
	var hand := child.get_bone_pose(14)
	yard.pose(1.3,1.3)
	yard.pose(5.2,5.2)
	check(hand.is_equal_approx(child.get_bone_pose(14)),"repeat gift after seeking")
	var pail := yard._people[4]
	var local := pail.get_bone_pose(2).affine_inverse()
	check(absf((local*pail.get_bone_pose(13).origin).x+.126)<.0001 and
			absf((local*pail.get_bone_pose(14).origin).x-.126)<.0001,"palms follow pail tilt")
	yard.free()


func _paper() -> void:
	var wall := Wall.new()
	wall.attach(self)
	var boy := wall._older
	var worst := .0
	for i in range(17,34):
		wall.pose(i*.1,i*.1)
		var palm := boy.global_transform*boy.get_bone_pose(14)
		var local := wall._folds[1].to_local(palm.origin)
		worst=maxf(worst,local.distance_to(Vector3(.092,.066,.0212*.928)))
	check(worst<.0002,"palm travels with the hinged paper")
	check(boy.fabric.get_shader_parameter("open_r87")==Vector3.ZERO,"paper still in the right hand")
	wall.pose(4.2,4.2)
	var open: Vector3 = boy.fabric.get_shader_parameter("open_r87")
	check(open.length()>.02,"release at lapel")
	wall.free()


func _run() -> void:
	guard.begin("Palm87")
	_hands()
	_bread()
	_paper()
	for i in 8:
		await get_tree().process_frame
	guard.end("Palm87")
	guard.finish(passes,failures)
