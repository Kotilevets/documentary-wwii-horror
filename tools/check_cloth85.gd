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


const Drape := preload("res://src/rendering/cloth85.gd")
const Family := preload("res://src/rendering/camp_mother.gd")
const Courier := preload("res://src/rendering/courier_boy.gd")
const Standing := preload("res://src/rendering/first_family.gd")
const Refuge := preload("res://src/rendering/road_refuge.gd")


func _inertia() -> void:
	var row := Drape.new()
	var neck := Vector3.UP*.56
	row.advance(.0,Vector3.ZERO,neck,false,.0)
	row.advance(.01,Vector3.ZERO,neck,false,.0)
	row.advance(.02,Vector3.RIGHT*.02,neck+Vector3.RIGHT*.03,false,.0)
	check(row.hem.x<0. and row.knot.x<0.,"cloth trails the moving body without wind")
	var snapshot := row.hem
	row.advance(.02,Vector3.RIGHT*.02,neck+Vector3.RIGHT*.03,false,.0)
	check(row.hem==snapshot,"pause")
	for i in range(3,141):
		row.advance(i*.01,Vector3.RIGHT*.02,neck+Vector3.RIGHT*.03,false,.0)
	check(row.hem.length()<.0001 and row.knot.length()<.0001,"settling")
	var valid := true
	for i in range(80):
		var anchor := Vector3(.21*sin(i*.88),.12*sin(i*.44),.17*sin(i*1.04))
		row.advance(2.+i*.042,anchor,neck+anchor,false,3.)
		valid = valid and row.hem.is_finite() and row.middle.length()<=.0311 and row.hem.distance_to(row.middle)<=.0431 and row.knot.length()<=.0291
	check(valid,"bounded in abrupt turns")
	row.advance(.1,Vector3.ZERO,neck,false)
	check(row.hem==Vector3.ZERO and row.knot==Vector3.ZERO,"rewind resets inertia")
	row.advance(.12,Vector3.ZERO,neck,false)
	row.advance(.14,Vector3.ZERO,neck,true)
	check(row.hem==Vector3.ZERO and row.knot==Vector3.ZERO,"reduced motion")


func _tags(mesh: ArrayMesh, label: String, shawl: bool) -> void:
	var data := mesh.surface_get_arrays(0)
	var tags: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var labels := {}
	var valid := true
	for i in tags.size():
		var marker := roundi(tags[i].x)
		if marker==0:
			continue
		if marker>=4:
			valid = valid and marker<=7 and bones[4*i]==[3,5,7,10][marker-4]
			valid = valid and absf(weights[4*i+1]-tags[i].y)<.00015
			if tags[i].y<.18 or tags[i].y>.82:
				continue
		labels[marker] = labels.get(marker,0)+1
	for part in [1,4,5,6,7]:
		valid = valid and labels.get(part,0)>10
	if shawl:
		valid = valid and labels.get(2,0)>8 and labels.get(3,0)>8
	check(valid,label+" free edges and four weighted joint bands")


func _walk(role: String) -> void:
	var p := Actor.new()
	add_child(p)
	p.set_meta("costume",["Октябрь 1942",""])
	p.build(role,1)
	var rig := p._actor
	_tags(rig.piece.mesh,role,role in ["grandma","mother"])
	for i in 12:
		p.position.z = -.049*i
		p.pose(.01+i*.033,.86,.12,.1,Vector3(.1,1.34,-1.7))
	var coat: Vector3 = rig.fabric.get_shader_parameter("hem85")
	var elbow: Vector3 = rig.fabric.get_shader_parameter("right_elbow85")
	var leg: Vector4 = rig.fabric.get_shader_parameter("left_leg85")
	check(coat.length()>.0001 and coat.length()<.075 and elbow.is_equal_approx(rig.get_bone_pose_position(6)) and leg.w>=.0 and leg.w<=1.,role+" hem and pivots bound to pose")
	p.free()


func _stage() -> void:
	var family := Family.new()
	add_child(family)
	family.build(2)
	for i in 78:
		family.farewell(i/24.,"mother",.1,false,i/24.,false)
	var edge: Vector3 = family._wool.get_shader_parameter("edge85")
	var tie: Vector3 = family._shawl.get_shader_parameter("flaps85")
	check(edge.length()>.0001 and tie.length()>.0001,"walking mother, hem and kerchief")
	var ankle_a: Vector3 = family._wool.get_shader_parameter("ankle_a85")
	var ankle_b: Vector3 = family._wool.get_shader_parameter("ankle_b85")
	check(ankle_a.is_equal_approx(family._feet[0].position-family._skirt.position) and ankle_b.is_equal_approx(family._feet[1].position-family._skirt.position),"skirt collision volumes follow each moving boot")
	check(family._head.position.y>1.16 and family._little.position.y>1.03,"enter departure directly with both head anchors above shoulders")
	family.farewell(0.,"",.0,true,.0,false)
	check(family._wool.get_shader_parameter("edge85")==Vector3.ZERO,"still portrait")
	family.free()
	var boy := Courier.new()
	add_child(boy)
	boy.build(2)
	for i in 17:
		boy.sample(1.2+i*.03,.3,false)
	check(boy._coat_spring.knot.length()>.0001,"messenger muffler")
	boy.free()
	var pair := Standing.new()
	add_child(pair)
	pair.build(2)
	for i in 13:
		pair.sample(i/24.,i/13.,.12,.1,.42,.0,false)
	check(pair._lida._coat_spring.hem.length()>.0001,"Lida skirt")
	pair.free()
	var roadside := Refuge.Travellers.new()
	add_child(roadside)
	roadside.sit(2)
	for i in 12:
		roadside.listen(i*.04,.22,i*.04)
	check(roadside._shawl.get_shader_parameter("flaps85")!=Vector3.ZERO,"roadside kerchief")
	roadside.free()


func _run() -> void:
	guard.begin("Cloth85")
	var quiet := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_inertia()
	for role: String in Actor.STATURE:
		_walk(role)
	for quality in 2:
		_tags(Crowd.Pattern.new().make(Crowd.Role.MOTHER,quality),"street %d"%quality,true)
		_tags(Road.Tailor.new().cut(0,quality),"prisoner %d"%quality,true)
	_stage()
	GameState.settings["reduce_motion"] = quiet
	for i in 3:
		await get_tree().process_frame
	guard.end("Cloth85")
	guard.finish(passes,failures)
