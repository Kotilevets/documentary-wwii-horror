extends Node3D
## Test the actual mesh buffers, before and after the street proportions.
const Face := preload("res://src/rendering/portrait.gd")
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


const Shape := preload("res://src/rendering/figure_mesh.gd")


func _validate(arrays: Array, street: bool, label: String) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var travel: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var zones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var eye := {}
	var margins := {}
	var meridians := {}
	var normal_ok := true
	var welded := true
	var peak := .0
	for i in points.size():
		var ink := zones[i]
		if street and ink.a>=.65:
			continue
		var m := ink.g if street else ink.b
		if m>.65:
			eye[i] = true
			var p := points[i]
			var seam := Vector2(p.y,p.z)+travel[i]
			var meridian := roundi(p.x*100000.)
			if meridians.has(meridian):
				peak = maxf(peak,seam.distance_to(meridians[meridian]))
			meridians[meridian] = seam
			normal_ok = normal_ok and directions[i].is_normalized() and travel[i].is_finite()
		if absf(m-.367)<.005 and travel[i]!=Vector2.ZERO:
			margins[points[i]]=travel[i]
	var matching := 0
	for i in eye:
		var p := points[i]
		if margins.has(p):
			matching+=1
			welded = welded and travel[i].distance_to(margins[p])<.000001
	var separate := true
	for k in range(0,ids.size(),3):
		if eye.has(ids[k])!=eye.has(ids[k+1]) or eye.has(ids[k])!=eye.has(ids[k+2]):
			separate=false
			break
	check(separate and eye.size()>=242,label+" isolated cornea coordinates")
	check(normal_ok and welded and matching==margins.size() and matching>=44,label+" common moving rims")
	print("LIDS ",label,"   ",matching," edges, max gap ",peak*1000.," mm")
	check(peak<.00018,label+" closed blink")


func _run() -> void:
	guard.begin("Portrait87")
	var unique := {}
	for i in Face.LANDMARKS.size():
		var mat := ShaderMaterial.new()
		Face.bind_skin(mat,i)
		var eye: Vector4 = mat.get_shader_parameter("iris87")
		var skin: Vector3 = mat.get_shader_parameter("complexion87")
		check(not unique.has(eye) and eye.w>1.8 and eye.w<3. and skin.x>0. and skin.x<=1.,
				"iris and skin "+str(i))
		unique[eye]=true
	for variant in 5:
		var mesh := Face.make(Shape.SECTIONS.Head,variant)
		_validate(mesh.surface_get_arrays(0),false,"portrait "+str(variant))
	for role in ["boy","girl","grandma","mother","teacher","guard","father","neighbour"]:
		var actor := Actor.new()
		add_child(actor)
		actor.build(role,1)
		actor.pose(1.3,.0,.0,.14,Vector3(.1,1.3,-1.7))
		_validate(actor._actor.piece.mesh.surface_get_arrays(0),true,role)
		actor.free()
	for i in 12:
		await get_tree().process_frame
	guard.end("Portrait87")
	guard.finish(passes,failures)
