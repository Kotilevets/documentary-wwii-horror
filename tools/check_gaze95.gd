extends Node3D
## Analytic timing and response on real acoustic tracks.
const Play := preload("res://src/rendering/performance84.gd")
const Gaze := preload("res://src/rendering/gaze95.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _clock() -> void:
	check(is_equal_approx(Gaze.vergence(1.),.42) and Gaze.vergence(.7)>Gaze.vergence(3.),
			"inward pupil offset follows the distance of the target")
	check(Gaze.vergence(.0)<.8 and Gaze.vergence(.7,.0)==.0,"near clamp and release")
	for phase in [.36,1.3,3.54,5.47]:
		var last := Vector3.ZERO
		var fine := Vector4.ZERO
		var quiet := 0
		var count := 0
		var moving := 0
		var jump := .0
		var large := .0
		var max_reach := .0
		var valid := true
		for i in 2881:
			var t := float(i)/120.
			var pose := Gaze.street(t,phase,Vector2.ZERO,.25,Vector2.ZERO,false)
			var small := Play.micro88(t,phase,.28)
			if i>0:
				if last.z<.96 and pose.z>=.96:
					count += 1
				var step := Vector2(small.x-fine.x,small.y-fine.y).length()
				if step<.001:
					quiet += 1
				if step>.009:
					moving += 1
				jump = maxf(jump,step)
				large = maxf(large,Vector2(last.x-pose.x,last.y-pose.y).length())
			var reach := Vector2(pose.x,pose.y).length()
			max_reach = maxf(max_reach,reach)
			valid = valid and pose.is_finite() and small.is_finite() and pose.z>=.0 and pose.z<=1.
			last = pose
			fine = small
		check(valid and max_reach<1.14,"finite restrained look "+str(phase))
		check(count>=4 and count<=9,"complete blinks "+str(phase))
		check(jump<.14 and large<.39,"bounded fixation changes "+str(phase))
		check(quiet>1800 and moving>50,"saccades separated by actual holds "+str(phase))
	var aim := Vector2(2.83,-.63)
	var pose := Gaze.street(3.21,1.3,aim,.0,Vector2.ONE,false)
	check(Vector2(pose.x,pose.y).is_equal_approx(aim),"directed look dominates incidental movement")
	var frozen := Gaze.street(1.58,.5,Vector2.ZERO,.0,Vector2.ONE,true)
	check(frozen.x==.0 and frozen.y==.0,"reduced motion keeps the directed target")
	check(Gaze.micro(1.58,.5,.5,true,Vector2.ONE)==Vector4.ZERO,"reduced motion suppresses phrase glances")


func _lines() -> void:
	var real_rests := 0
	var valid := true
	for id in Play.tracks():
		var keys: String = Play.tracks()[id][0]
		var previous := -INF
		for gap in Gaze.gaps(keys,Play.FPS):
			valid = valid and gap.x>.25 and gap.x-previous>1.18 and gap.y*Play.FPS<keys.length()
			valid = valid and Play.phrase_rest(id,gap.x+.093).length()>.5
			valid = valid and Play.phrase_rest(id,gap.y)==Vector2.ZERO
			previous = gap.y
			real_rests += 1
	check(real_rests>100 and valid,"interior rest windows in all tracks "+str(real_rests))
	check(Play.phrase_rest("missing",.1)==Vector2.ZERO and Play.phrase_rest("",.4)==Vector2.ZERO,
			"missing tracks and cancelled lines have no cue")
	for id in ["way_0_1","way_8_5","path_0_0","wood_3_0","bank_1_0","lida_04"]:
		var keys: String = Play.tracks()[id][0]
		var delta := .0
		var previous := Vector2.ZERO
		for i in keys.length():
			var current := Play.phrase_rest(id,float(i)/Play.FPS)
			delta = maxf(delta,previous.distance_to(current))
			previous = current
		check(delta<.24 and previous==Vector2.ZERO,"continuous phrase response and release "+id)


func _binding() -> void:
	var scene := Node3D.new()
	add_child(scene)
	var mat := ShaderMaterial.new()
	mat.set_shader_parameter("relief94",Vector4(4.,.0,.0,.0))
	var other := ShaderMaterial.new()
	other.set_shader_parameter("relief94",Vector4(9.,.0,.0,.0))
	var id := "way_0_1"
	Play.speak(mat,id,1.64)
	Play.stage(mat,3.7,.1,.1,.57,.6)
	var rest: Vector4 = mat.get_shader_parameter("living88")
	Play.speak(mat,"",.0)
	Play.stage(mat,3.7,.1,.1,.57,.6)
	var idle: Vector4 = mat.get_shader_parameter("living88")
	check(rest.distance_to(idle)>.22,"street actor releases fixation at an aligned gap")
	Play.mark(scene,id,1.64)
	Play.react(scene,mat,3.7,.0,.1,.1,.6)
	Play.react(scene,other,3.7,.0,.1,.1,.6)
	var staged: Vector4 = mat.get_shader_parameter("living88")
	check(staged!=other.get_shader_parameter("living88"),"individual phases on shared staging")
	check(mat.get_shader_parameter("mouth84")==Vector4.ZERO and staged.distance_to(idle)>.22,
			"silent listener can glance without articulating the line")
	Play.mark(scene,id,3.21)
	Play.react(scene,mat,5.27,.5,.1,.1,.6)
	Play.mark(scene,id,1.64)
	Play.react(scene,mat,3.7,.0,.1,.1,.6)
	check(mat.get_shader_parameter("living88")==staged,"rewind restores identical fixation")
	Play.mark(scene,"",.0)
	Play.react(scene,mat,3.7,.0,.1,.1,.6)
	check(mat.get_shader_parameter("living88")==Gaze.micro(3.7,.6+Gaze.identity(mat),.42,false),
			"release clears the previous line immediately")
	scene.free()


func _run() -> void:
	guard.begin("Gaze95")
	var before := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_clock()
	_lines()
	_binding()
	GameState.settings["reduce_motion"] = before
	for i in 8:
		await get_tree().process_frame
	guard.end("Gaze95")
	guard.finish(passed,failed)
