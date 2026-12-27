extends Node3D
## Sampling, geometry and skin bindings. No renderer readback is needed.
const Portrait := preload("res://src/rendering/portrait.gd")
const Play := preload("res://src/rendering/performance84.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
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


func _filaments(data: Array, street: bool, moustache: bool, label: String) -> void:
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var upper := 0
	var brow := 0
	var valid := true
	for i in vertices.size():
		if street and colors[i].a>=.65:
			continue
		var zone := colors[i].g if street else colors[i].b
		if zone<=.505 or zone>.558:
			continue
		var p := uv[i] if street else Vector2(vertices[i].x,vertices[i].y)*1000.
		var hair := zone>.531
		if hair:
			upper+=1
			valid = valid and p.y< -15. and p.y> -55. and absf(p.x)<43.
		else:
			brow+=1
			valid = valid and p.y>23. and p.y<60.
		valid = valid and normals[i].is_finite() and normals[i].length()>.96
	check(valid,label+" valid roots, tips and normals")
	check(brow==912 or (street and brow==288),label+" eyebrow geometry")
	check((upper in [816,2272]) if moustache else upper==0,label+" growth limited to the intended face")


func _time() -> void:
	var visible := .0
	var response := .0
	var delta := .0
	var prev := Vector4.ZERO
	for i in 1201:
		var tick := float(i)/120.
		var eye := Play.micro88(tick,1.3,.28)
		visible = maxf(visible,Vector2(eye.x,eye.y).length())
		response = maxf(response,absf(eye.z))
		if i>0:
			delta=maxf(delta,(eye-prev).length())
		prev=eye
	check(visible>.12 and visible<.25 and response>.05 and response<.082,"small fixation and pupil movement")
	check(delta<.192,"no jumps at a fixation boundary")
	var sample := Play.micro88(2.07,.62,.34)
	Play.micro88(22.,.62,.34)
	check(sample==Play.micro88(2.07,.62,.34),"seek returns to identical eyes")
	check(sample!=Play.micro88(2.07,1.61,.34),"independent gaze phases")
	check(Play.micro88(2.07,.62,.34,true)==Vector4.ZERO,"reduced motion bypass")
	var scene := Node3D.new()
	add_child(scene)
	var mat := ShaderMaterial.new()
	var id := "way_0_1"
	var moment := .0
	for i in 400:
		if Play.follow88(id,.01*i).length()>.26:
			moment=.01*i
			break
	check(moment>0. and Play.follow88(id,-.01)==Vector3.ZERO and Play.follow88(id,181.)==Vector3.ZERO,"delayed impulse in clip only")
	Play.mark(scene,id,moment)
	Play.react(scene,mat,.47,.6,.35,.2,.24)
	var during: Vector3 = mat.get_shader_parameter("follow88")
	check(during.length()>.25 and during==Play.follow88(id,moment),"speaker gets the recorded tissue delay")
	check(mat.get_shader_parameter("mouth84")==Play.lips(id,moment),"mouth retains original timing")
	Play.shape(scene,mat,.0)
	check(mat.get_shader_parameter("follow88")==Vector3.ZERO,"listener at rest")
	Play.mark(scene,"",.0)
	Play.shape(scene,mat,.58)
	check(mat.get_shader_parameter("follow88")==Vector3.ZERO,"cancel clears delayed compression")
	scene.free()


func _run() -> void:
	guard.begin("Tissue88")
	_time()
	for i in Portrait.LANDMARKS.size():
		var hair := Portrait.grooming88(i)
		var adult := i in [6,7,8,15,16,17]
		check(hair.w>.0 and (hair.x>.0)==adult and (hair.y>.0)==adult,"hair profile "+str(i))
	for i in 5:
		var mesh := Portrait.make(Figure.SECTIONS.Head,i,i==1 or i==4)
		_filaments(mesh.surface_get_arrays(0),false,i==1 or i==4,"staged "+str(i))
	for role in ["boy","mother","neighbour","guard","girl"]:
		var actor := Neighbour.new()
		add_child(actor)
		actor.build(role,1)
		actor.pose(1.63,.0,.13,.0,Vector3(.1,1.23,-1.7))
		var fabric := actor._actor.fabric
		var eye: Vector4 = fabric.get_shader_parameter("living88")
		actor.pose(1.63,.0,.13,.0,Vector3(.1,1.23,-1.7))
		check(eye==fabric.get_shader_parameter("living88"),role+" paused eyes")
		_filaments(actor._actor.piece.mesh.surface_get_arrays(0),true,role=="neighbour",role)
		actor.free()
	var father := Father.new()
	add_child(father)
	father.build(2)
	father.sample(2.26,.1,.25,.5,.5,false)
	var pose: Vector4 = father._skin.get_shader_parameter("living88")
	father.sample(2.58,.1,.25,.5,.5,false)
	check(pose!=father._skin.get_shader_parameter("living88"),"staged eye animation")
	father.sample(2.26,.1,.25,.5,.5,false)
	check(pose==father._skin.get_shader_parameter("living88"),"staged eye rewind")
	father.free()
	for i in 8:
		await get_tree().process_frame
	guard.end("Tissue88")
	guard.finish(passed,failed)
