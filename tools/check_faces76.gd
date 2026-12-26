extends Node3D
## The crowd shares its face with a skinned surface. Check the packed values
## after upload, including quantisation and both eyes on a child's scaled head.
const Crowd := preload("res://src/rendering/village_people.gd")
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


func _profile(role: int) -> void:
	var mesh := Crowd.Pattern.new().make(role,role % 2)
	var data := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var ink: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var valid := mesh.get_surface_count() == 1
	var up := Vector2.ZERO
	var down := Vector2.ZERO
	var lips := Vector2.ZERO
	for i in v.size():
		if ink[i].a >= .65:
			continue
		valid = valid and bones[i*4] == 1 and weights[i*4] > .999 and uv[i].is_finite()
		var side := int(v[i].x > 0.)
		if ink[i].g > .64:
			var travel := (ink[i].b-.50196)*.016
			up[side] = maxf(up[side],travel)
			down[side] = minf(down[side],travel)
		elif ink[i].a < .2 and absf(uv[i].x) < 24. and absf(uv[i].y+42.) < 3.:
			lips[side] += 1.
	var actor: String = Crowd.Role.keys()[role]
	check(valid,actor+" face belongs to Head on a single surface")
	check(up.x>.001 and up.y>.001 and down.x<-.003 and down.y<-.003, actor+" both lids move")
	check(lips.x>5. and lips.y>5.,actor+" both lips can part")


func _run() -> void:
	guard.begin("Faces")
	for role in Crowd.Role.size():
		_profile(role)
	var person := Crowd.Walker.new()
	add_child(person)
	var cloth := Shader.new()
	cloth.code = Crowd.Cloth
	person.fit(Crowd.Role.CHILD,cloth,0,Crowd.Pattern.new().make(Crowd.Role.CHILD,0))
	var shut := 0
	var open := 0
	for frame in 240:
		var t := frame/30.
		person.expression(t,.52,Vector2(-1.,.5))
		var gaze: Vector4 = person.fabric.get_shader_parameter("gaze")
		shut += int(gaze.z>.93)
		open += int(gaze.z<.01)
	check(shut>=2 and open>210,"blinks are brief and return to rest")
	person.expression(1.23,.0,Vector2.RIGHT)
	var before: Vector4 = person.fabric.get_shader_parameter("gaze")
	person.expression(4.9,.8,Vector2.LEFT)
	var after: Vector4 = person.fabric.get_shader_parameter("gaze")
	check(before.x>after.x and before.w<after.w,"eyes follow the focus and alarm")
	person.expression(1.23,.0,Vector2.RIGHT)
	check(before==person.fabric.get_shader_parameter("gaze"),"same pose after rewind")
	person.queue_free()
	for i in 3:
		await get_tree().process_frame
	guard.end("Faces")
	guard.finish(passes,failures)
