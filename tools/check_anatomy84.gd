extends Node3D
const Crowd := preload("res://src/rendering/village_people.gd")
const Road := preload("res://src/rendering/road_captives.gd")
const Actor := preload("res://src/rendering/neighbours77.gd")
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


func _inspect(mesh: ArrayMesh, label: String, digits := -1) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var mixed := {}
	var lowest := [1.,1.]
	var marked := 0
	var valid := true
	for i in positions.size():
		var p := positions[i]
		var a := bones[4*i]
		var b := bones[4*i+1]
		var w := weights[4*i+1]
		valid = valid and p.is_finite() and absf(weights[4*i]+w-1.)<.0001
		if w>.08 and w<.92:
			var key := 16*a+b
			mixed[key] = mixed.get(key,0)+1
		if a in [9,12]:
			var k := int(a==12)
			lowest[k] = minf(lowest[k],p.y-Crowd.Body.REST[a].y)
		if colors[i].a>.65 and colors[i].a<.68 and absf(uv[i].x)>1.5:
			marked |= 1 if uv[i].x<0. else 2
			valid = valid and (a==4 if uv[i].x<0. else a==6)
	for key in [48,52,80,86,120,137,171,188]:
		valid = valid and mixed.get(key,0)>3
	check(valid,label+" weighted shoulders, elbows, knees and ankles")
	check(absf(lowest[0]+.079)<.001 and absf(lowest[1]+.079)<.001,label+" heels and toes")
	if digits>=0:
		check(marked==digits,label+" free fingers only")


func _actor(role: String) -> void:
	var person := Actor.new()
	add_child(person)
	person.build(role,1)
	var rig := person._actor
	_inspect(rig.piece.mesh,role,0 if role=="guard" else 1 if role=="teacher" else 3)
	var valid := rig.get_bone_count()==13
	for i in 13:
		var bind := rig.piece.skin.get_bind_pose(i)
		valid = valid and bind.origin.is_equal_approx(-Crowd.Body.REST[i])
	check(valid,role+" rest offsets match the skin")
	var target := Vector3(.3,1.35,-1.1)
	person.pose(.13,.0,.0,.0,target)
	var before: Vector3 = rig.fabric.get_shader_parameter("curl_left")
	person.pose(.31,.0,.84,.16,target)
	var after: Vector3 = rig.fabric.get_shader_parameter("curl_left")
	check(before.distance_to(after)>.001 and after.length()<.026,role+" restrained flexion")
	person.free()


func _run() -> void:
	guard.begin("Anatomy84")
	for role: String in Actor.STATURE:
		_actor(role)
	for quality in 2:
		_inspect(Crowd.Pattern.new().make(Crowd.Role.CHILD,quality),"child %d"%quality)
		_inspect(Crowd.Pattern.new().make(Crowd.Role.ESCORT,quality),"escort %d"%quality)
		_inspect(Road.Tailor.new().cut(0,quality),"prisoner %d"%quality)
	for i in 3:
		await get_tree().process_frame
	guard.end("Anatomy84")
	guard.finish(passes,failures)
