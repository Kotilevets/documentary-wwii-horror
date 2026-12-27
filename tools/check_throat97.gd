extends Node3D
## Read back the live neck binding and check the loop in the actor's frame.
const Bind := preload("res://src/rendering/throat97.gd")
const Family := preload("res://src/rendering/lida_family.gd")
const Orchard := preload("res://src/rendering/orchard_friend.gd")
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


func _measure(material: ShaderMaterial, head: Node3D, chest: Node3D, expect: Transform3D, label: String) -> void:
	var value = material.get_shader_parameter(&"collar_frame97")
	if not value is Transform3D:
		check(false,label+" missing collar frame")
		return
	var actual: Transform3D = chest.transform.affine_inverse()*head.transform*value
	var peak := .0
	var open: bool = material.get_shader_parameter(&"open_collar97")==true
	for k in 64:
		var theta := k*TAU/64.
		var sample := Vector3(sin(theta),.0,cos(theta))
		if open:
			var inset := smoothstep(.47,.99,-sample.z)
			sample.y -= .352*inset
			sample.z -= .671*inset
		peak=maxf(peak,(actual*sample).distance_to(expect*sample))
	check(peak<.000002 and actual.basis.determinant()>.0 and open==label.begins_with("orchard"),label+" rim drift %.6f mm"%(peak*1000.))


func _street() -> void:
	const Person := preload("res://src/rendering/neighbours77.gd")
	for style in Person.STATURE:
		var person := Person.new()
		add_child(person)
		person.build(style,1)
		var walker = person._actor
		var width: float = walker.collar_width97
		var expected := Bind.opening(Vector3(.0,.492,-.006),.063*width,.062*(.27+.73*width),.087,false)
		var peak := .0
		var turn := .0
		var initial := Vector3.ZERO
		for i in 42:
			var t := i/30.
			person.pose(t,.23,.0,.08,Vector3(1.7*cos(t*3.1),1.64+.27*sin(t*4.),-.84))
			var origin: Transform3D = walker.get_bone_pose(0)
			var neck = walker.fabric.get_shader_parameter(&"collar_frame97")
			if not neck is Transform3D:
				peak=1.
				break
			var ring: Transform3D = origin.affine_inverse()*neck
			for v: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
				peak=maxf(peak,(ring*v).distance_to(expected*v))
			var facing: Vector3 = walker.get_bone_pose(1).basis.z
			if i==0:
				initial=facing
			turn=maxf(turn,initial.angle_to(facing))
		check(peak<.000002 and turn>.05,"%s walker, turn %.1f degrees, rim drift %.6f mm"%[style,rad_to_deg(turn),peak*1000.])
		person.free()
		await get_tree().process_frame


func _run() -> void:
	guard.begin("Throat97")
	var family := Family.new()
	add_child(family)
	family.build(2)
	var young := Orchard.new()
	add_child(young)
	young.build(2)
	var mother := Bind.opening(Vector3(.0,.424,.012),.053,.055,.083)
	var child := Bind.opening(Vector3(.0,.302,.008),.043,.047,.066)
	var brother := Bind.opening(Vector3(.0,.471,.029),.063,.068,.084)
	for i in 12:
		var t := .45*i
		young.sample(t,.1,.24,Vector3(.88*cos(t),1.1+.36*sin(t),.67),true)
		_measure(young._face,young._head,young._chest,brother,"orchard "+str(i))
		family.sample(t,Vector3(.35*cos(t),.86+.23*sin(t),.165),.42,.24,.14,.5+.48*cos(t),.32,false)
		_measure(family._lida._skin,family._lida._head,family._lida._body,mother,"Lida "+str(i))
		_measure(family._boy._skin,family._boy._head,family._boy._body,child,"grandson "+str(i))
		await get_tree().process_frame
	family.queue_free()
	young.queue_free()
	await _street()
	guard.end("Throat97")
	guard.finish(passed,failed)
