extends Node
## Breathing in staged performances and fixed wrist contacts.
const Body := preload("res://src/rendering/stage84.gd")
const Air := Body.Air
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ",label)


func _panel(rig: Node3D, key := &"_stage_jacket102") -> MeshInstance3D:
	return rig.get_meta(key) as MeshInstance3D


func _read(panel: MeshInstance3D) -> Vector2:
	var air: Vector4 = panel.get_instance_shader_parameter(&"air103")
	return Vector2(air.x,air.y)


func _family(standing: bool) -> void:
	var pair: Variant
	if standing:
		pair = preload("res://src/rendering/first_family.gd").new()
	else:
		pair = preload("res://src/rendering/lida_family.gd").new()
	add_child(pair)
	pair.build(0)
	var a := _panel(pair._lida._body)
	var b := _panel(pair._boy._body)
	check(_read(a)==Vector2.ZERO and _read(b)==Vector2.ZERO,"still frame at build")
	if standing:
		pair.sample(.52,.46,.12,.17,.18,.2,false)
	else:
		pair.sample(.52,Vector3(-.012,.76,.165),.46,.12,.17,.18,.2,false)
	check(a.get_instance_shader_parameter(&"cage103")==Air.ADULT and
		b.get_instance_shader_parameter(&"cage103")==Air.CHILD,"separate cuts on Lida and grandson")
	check(_read(a).distance_to(_read(b))>.02 or GameState.flag("reduce_motion"),"independent phases")
	pair.free()


func _camp() -> void:
	var mother := preload("res://src/rendering/camp_mother.gd").new()
	add_child(mother)
	mother.build(0)
	mother.pose(.65,1,.4,false)
	var coat := _panel(mother._body)
	var wrap := _panel(mother._body,&"_wrap103")
	check(coat!=wrap and coat.get_instance_shader_parameter(&"cage103")==Air.MOTHER and
		wrap.get_instance_shader_parameter(&"cage103")==Air.WRAP,"camp coat and diagonal quilt")
	mother.farewell(.52,"girl",.21,true,.7,false)
	check(_read(coat)==Vector2.ZERO and _read(wrap)==Vector2.ZERO,"departure clears both fields")
	mother.free()
	var pair := preload("res://src/rendering/road_refuge.gd").Travellers.new()
	add_child(pair)
	pair.sit(0)
	pair.listen(.53,.12,.7)
	var shared := _panel(pair._body)
	var child: Vector2 = shared.get_instance_shader_parameter(&"daughter103")
	check(shared.get_instance_shader_parameter(&"cage103")==Air.REFUGE and
		(_read(shared).distance_to(child)>.02 or GameState.flag("reduce_motion")),"two centres in one shelter draw")
	pair.free()


func _canvas() -> void:
	var commander := preload("res://src/rendering/dugout_commander.gd").new()
	add_child(commander)
	var coat := _panel(commander._body)
	var mesh := coat.mesh
	check(coat.get_blend_shape_count()==2 and coat.material_override is StandardMaterial3D,
		"two breathing shapes under the canvas shoulder rig")
	var follows := true
	for i in 12:
		commander.pose(i*.41,.24,false)
		var air: Vector2 = commander._body.get_meta(&"_air103")
		follows = follows and Vector2(coat.get_blend_shape_value(0),coat.get_blend_shape_value(1)).is_equal_approx(air)
		var wrist := commander._lower[0].transform*(Vector3.UP*.28)
		follows = follows and wrist.distance_to(commander._writing.transform*commander.WRIST)<.0001
	commander.pose(5.2,.33,true)
	check(follows and coat.mesh==mesh and coat.get_blend_shape_value(0)==0. and
		coat.get_blend_shape_value(1)==0.,"stable mesh, wrist and still reset")
	commander.free()


func _run() -> void:
	guard.begin("stage breathing")
	var father := preload("res://src/rendering/fishing_father.gd").new()
	add_child(father)
	father.build(0)
	var chest := father._chest
	var coat := _panel(chest)
	var follows := true
	var quiet := GameState.flag("reduce_motion")
	for i in 16:
		var t := i*.27
		father.sample(t,.36,.71,.3,.2,false)
		var air := Air.Resp.cycle(t,.97,.15+.17*.3,.36,false,quiet)
		follows = follows and _read(coat).is_equal_approx(air)
		var end := father._lower[0].transform*(Vector3.UP*.28)
		follows = follows and end.distance_to(father._pole.transform*Vector3(.031,.019,.11))<.0001
	check(follows and coat.get_instance_shader_parameter(&"cage103")==Air.FISHER,
		"reverse-facing ribs track the same clock while the rod stays gripped")
	father.sample(2.,.12,.4,.6,.35,true)
	check(_read(coat)==Vector2.ZERO,"freeze after active breath")
	father.free()
	_family(true)
	_family(false)
	_camp()
	_canvas()
	await get_tree().process_frame
	guard.finish(passes,failures)
