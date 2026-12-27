extends Node3D
## Test the scene-time controls before any GPU deformation.
const Acting := preload("res://src/rendering/performance84.gd")
const Mood := Acting.Mood
const Neighbour := preload("res://src/rendering/neighbours77.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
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


func _step(fps: int) -> Vector4:
	var mat := ShaderMaterial.new()
	Mood.direct(mat,.0,Vector4.ZERO,false)
	for i in range(1,1+fps/5):
		Mood.direct(mat,float(i)/fps,Vector4.ONE,false)
	return mat.get_shader_parameter("action84")


func _time() -> void:
	var mat := ShaderMaterial.new()
	var goal := Vector4(1.,.75,.75,.3)
	Mood.direct(mat,1.,Vector4.ZERO,false)
	Mood.direct(mat,1.033,goal,false)
	var first: Vector4 = mat.get_shader_parameter("action84")
	var soft: Vector2 = mat.get_shader_parameter("response89")
	check(first.z>first.y and first.y>first.x and first.x>.0,"brow precedes corners")
	check(soft.x<.0 and first.x+soft.x>.0 and soft.y>.0,"cheek lags and lid responds")
	Mood.direct(mat,1.033,-goal,false)
	Mood.direct(mat,1.033,goal,false)
	check(mat.get_shader_parameter("action84")==first and mat.get_shader_parameter("response89")==soft,"same frame override does not integrate twice")
	var copy := mat.duplicate() as ShaderMaterial
	Mood.direct(copy,1.05,Vector4.ZERO,false)
	Mood.direct(mat,1.033,goal,false)
	check(copy.get_shader_parameter("action84")==Vector4.ZERO and mat.get_shader_parameter("action84")==first,"duplicated materials have private state")
	Mood.direct(mat,1.18,goal,false)
	var held: Vector4 = mat.get_shader_parameter("action84")
	check(held.y>.5 and held.y<goal.y,"concern settles over several frames")
	Mood.direct(mat,1.18,goal,false)
	check(mat.get_shader_parameter("action84")==held,"pause does not drift")
	Mood.direct(mat,1.19,Vector4.ZERO,false)
	var easing: Vector4 = mat.get_shader_parameter("action84")
	check(easing.x>.5 and easing.y>.5,"expression does not vanish at end of cue")
	Mood.direct(mat,1.,goal,false)
	check(mat.get_shader_parameter("action84")==goal,"rewind discards future state")
	Mood.direct(mat,3.,Vector4.ZERO,false)
	check(mat.get_shader_parameter("action84")==Vector4.ZERO,"cut resets motion")
	Mood.reset(mat)
	Mood.direct(mat,3.01,goal,false)
	check(mat.get_shader_parameter("action84")==goal,"explicit reset")
	check(_step(30).distance_to(_step(60))<.00001 and _step(60).distance_to(_step(120))<.00001,"30, 60 and 120 fps match for held target")
	GameState.settings["reduce_motion"] = true
	Acting.stage(mat,3.03,.5,.75,.7,.1,.4)
	check(mat.get_shader_parameter("action84")==Vector4(.5,.75,0.,0.) and mat.get_shader_parameter("living88")==Vector4.ZERO,"reduced motion retains authored emotion")
	GameState.settings["reduce_motion"] = false


func _actors() -> void:
	var neighbour := Neighbour.new()
	add_child(neighbour)
	neighbour.build("mother",1)
	var target := Vector3(.1,1.23,-1.7)
	neighbour.pose(1.63,.0,.0,.0,target)
	neighbour.pose(1.66,.0,.0,1.,target)
	var fabric := neighbour._actor.fabric
	var alarm: Vector4 = fabric.get_shader_parameter("action84")
	check(alarm.y>.0 and alarm.y<.5,"street alarm eases in")
	neighbour.pose(1.66,.0,.0,1.,target)
	check(fabric.get_shader_parameter("action84")==alarm,"street pause")
	neighbour.position.x += 3.
	neighbour.pose(1.69,.0,.0,.0,target)
	check(fabric.get_shader_parameter("action84").y==.0,"teleport discards tension")
	neighbour.free()
	var father := Father.new()
	add_child(father)
	father.build(2)
	father.sample(2.,.0,.25,.5,.0,false)
	var id := "way_0_1"
	var moment := .0
	for i in 400:
		if Acting.lips(id,.01*i).length()>.26:
			moment=.01*i
			break
	Acting.mark(father,id,moment)
	father.sample(2.03,.7,.25,.5,1.,false)
	var smile: float = father._skin.get_shader_parameter("smile")
	check(smile>.0 and smile<.25,"staged local smile eases in")
	check(moment>.0 and father._skin.get_shader_parameter("mouth84")==Acting.lips(id,moment),"speaker articulation has no extra delay")
	father.sample(2.03,.7,.25,.5,1.,false)
	check(father._skin.get_shader_parameter("smile")==smile,"staged pause")
	father.sample(2.05,.0,.25,.5,1.,false)
	check(father._skin.get_shader_parameter("mouth84")==Vector4.ZERO,"speech stops independently")
	father.free()


func _run() -> void:
	guard.begin("Mood89")
	var reduced := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_time()
	_actors()
	GameState.settings["reduce_motion"] = reduced
	for i in 8:
		await get_tree().process_frame
	guard.end("Mood89")
	guard.finish(passed,failed)
