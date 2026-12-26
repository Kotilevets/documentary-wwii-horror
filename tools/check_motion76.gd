extends Node3D
## Geometry and timing of gestures, independent of frame rate or input.
const Crowd := preload("res://src/rendering/village_people.gd")
const Captives := preload("res://src/rendering/road_captives.gd")
const Refuge := preload("res://src/rendering/road_refuge.gd")
const Leaf := preload("res://src/rendering/garrison_leaf.gd")
const Post := preload("res://src/scenes/act3_garrison/act3_garrison.tscn")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if ok:
		passes += 1
	else:
		failures += 1


func _walker(role: int) -> Crowd.Walker:
	var person := Crowd.Walker.new()
	add_child(person)
	var cloth := Shader.new()
	cloth.code = Crowd.Cloth
	person.fit(role,cloth,0,Crowd.Pattern.new().make(role,0))
	return person


func _crossing() -> void:
	var mother := _walker(Crowd.Role.MOTHER)
	var child := _walker(Crowd.Role.CHILD)
	var worst := .0
	var stretch := .0
	for frame in 401:
		var d := 12.+.02*frame
		for person in [mother,child]:
			var i: int = person.role
			person.position = Vector3(d+Crowd.OFFSET[i],.013,Crowd.LANE[i])
			person.gait(d,Crowd.EAST,false)
			for bone in [7,8,10,11]:
				stretch = maxf(stretch,person.get_bone_pose_scale(bone).y)
		var hand := mother.to_global(mother.get_bone_pose(6)*(Vector3.DOWN*.31))
		var grip := child.to_global(child.get_bone_pose(4)*(Vector3.DOWN*.31))
		worst = maxf(worst,hand.distance_to(grip))
		if frame == 200:
			check(mother.get_bone_pose(1).basis.z.x < -.65 and child.get_bone_pose(1).basis.z.x > .65,"answering looks")
	check(worst < .002,"shared grip through independent strides")
	check(stretch < 1.055,"bounded leg length during support")
	var escort := _walker(Crowd.Role.ESCORT)
	escort.gait(.166,Crowd.EAST,false)
	var contact := escort.to_global(escort.get_bone_pose_position(9))
	escort.position.x += .216
	escort.gait(.382,Crowd.EAST,false)
	check(contact.distance_to(escort.to_global(escort.get_bone_pose_position(9)))<.001,"the planted foot stays fixed")
	escort.gait(.0,Crowd.EAST,false)
	var first := escort.get_bone_pose(9).basis.z.y
	escort.gait(.754,Crowd.EAST,false)
	check(first<-.1 and escort.get_bone_pose(9).basis.z.y>.12,"roll from heel to toe")
	for p in [mother,child,escort]:
		p.free()


func _road() -> void:
	var yard := Captives.new()
	yard.attach(self)
	yard.pose(1.,-1.,.0,.73)
	var giver := yard._people[0]
	var child := yard._people[1]
	check(is_equal_approx(giver.fabric.get_shader_parameter("speech"),.73),"woman's voice reaches her lips")
	var stretch := 1.
	var low := 1.
	for frame in 161:
		var t := frame/30.
		yard.pose(t+1.45,t)
		for bone in [3,4,5,6,7,8,10,11]:
			stretch = maxf(stretch,giver.get_bone_pose_scale(bone).y)
		low = minf(low,giver.get_bone_pose_position(8).y)
	check(stretch < 1.055 and low>.07 and low<.09,"anchored knee, no overextended reach")
	yard.pose(3.,2.82)
	check(child.get_bone_pose_position(13).x < -.13 and child.get_bone_pose_position(14).x > .11,"near hand first")
	yard.pose(4.,3.51)
	var gift := yard._piece.global_position
	check(giver.to_global(giver.get_bone_pose_position(13)).distance_to(gift)<.085,"adult still holds the bread")
	check(child.to_global(child.get_bone_pose_position(14)).distance_to(gift)<.105,"child has both hands on the bread before release")
	yard.free()
	var tent := Refuge.new()
	tent.attach(self)
	tent.pose(3.,.0,-1.)
	var dir := tent._pair._little.transform.basis.z
	tent.pose(3.,.0,1.2)
	check(tent._pair._little.transform.basis.z.angle_to(dir)>.4,"daughter turns to ask")
	tent.pose(3.,.0,4.)
	check(tent._pair._clasp.basis.z.y>.07,"reassuring touch during the reply")
	tent.pose(3.,.0,6.85)
	check(tent._pair._clasp.transform.is_equal_approx(Transform3D.IDENTITY),"hands settle")
	tent.free()


func _street() -> void:
	var wall := Leaf.new()
	wall.attach(self)
	wall.pose(1.24,1.24,.0,.83)
	var child := wall._younger
	var old := wall._older
	var tip := child.get_bone_pose(13)*Vector3(.028,.101,.0)
	check(tip.distance_to(child.get_bone_pose(1)*Vector3(.0,-.069,-.141))<.002,"lookout's raised fingertip tracks the mouth")
	check(is_equal_approx(child.fabric.get_shader_parameter("speech"),.83),"lookout speaks")
	wall.pose(2.68,2.68,.52)
	check(old.get_bone_pose_position(9).y>.139 and old.get_bone_pose_position(12).y<.09,"one foot bears the turn")
	check(is_equal_approx(old.fabric.get_shader_parameter("speech"),.52) and child.fabric.get_shader_parameter("speech")==.0,"only the older boy speaks")
	wall.pose(3.45,3.45)
	check(child.get_bone_pose_position(9).y>.13,"lookout takes a small step")
	wall.pose(6.,6.)
	check(not wall._page.visible and old.get_bone_pose_position(9).y<.09,"paper hidden and feet down")
	wall.free()


func _desk() -> void:
	var level := Post.instantiate()
	level.play_intro = false
	add_child(level)
	var desk: Interrogation = level.interrogation
	var pose := desk.investigator.get_node("Visual/InterviewPose")
	desk.typing.emit()
	check(pose._reading == .0 and not pose.is_processing(),"no motion through the shell")
	desk.shell.shattered.emit()
	pose._process(1.)
	desk.typing.emit()
	pose._process(.4)
	check(pose._reading>.95,"look down on the keystrokes")
	pose._process(.66)
	check(pose._reading==.0,"return to the seated boy")
	level.queue_free()


func _run() -> void:
	guard.begin("Motion")
	var old := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_crossing()
	_road()
	_street()
	_desk()
	GameState.settings["reduce_motion"] = old
	for i in 10:
		await get_tree().process_frame
	guard.end("Motion")
	guard.finish(passes,failures)
