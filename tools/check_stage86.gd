extends Node3D
const Fabric := preload("res://src/rendering/stage_fabric86.gd")
const Family := preload("res://src/rendering/camp_mother.gd")
const Boy := preload("res://src/rendering/courier_boy.gd")
const Courier := preload("res://src/rendering/courier_actor.gd")
const Visitors := preload("res://src/rendering/before_neighbors.gd")
const Refuge := preload("res://src/rendering/road_refuge.gd")
const Standing := preload("res://src/rendering/first_family.gd")
const Seated := preload("res://src/rendering/lida_family.gd")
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


func _field(mat: ShaderMaterial, key := &"shell86") -> bool:
	var data: PackedVector3Array = mat.get_shader_parameter(key)
	var width := Fabric.AROUND if key==&"shell86" else Fabric.ACROSS
	if data.size()!=width*Fabric.ROWS:
		return false
	var varied := false
	for i in data.size():
		if not data[i].is_finite() or data[i].length()>.16 or (i<width and data[i]!=Vector3.ZERO):
			return false
		if i>width and data[i].distance_to(data[width])>.0001:
			varied = true
	return varied


func _solver() -> void:
	var panel := Fabric.new(false)
	panel.strip(Vector3.ZERO,Vector3.RIGHT*.084,Vector3.DOWN*.21,Vector3(.084,-.21,0))
	var xf := Transform3D.IDENTITY
	panel.advance(0.,xf,false)
	for i in range(1,16):
		xf.origin.x = .056*sin(.55*i)
		panel.advance(i/30.,xf,false)
	var old := panel.point.duplicate()
	panel.advance(.5,xf,false)
	check(old==panel.point and panel.velocity[-1].length()>.0001,"frame held exactly")
	panel.advance(.6,xf,true)
	check(panel.point==panel.rest and panel.velocity[-1]==Vector3.ZERO,"still clears history")
	panel.advance(.1,xf,false)
	check(panel.point==panel.rest,"reverse seek")
	var a := panel.rest[21]+Vector3.BACK*.002
	var b := panel.rest[23]+Vector3.BACK*.002
	panel.capsule(a,b,.014)
	panel.advance(.15,xf,false)
	var depth := INF
	for p in panel.point:
		depth = minf(depth,p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b)))
	check(panel.contacts>0 and depth>.01399,"project onto a moving capsule")
	panel.clear_contacts()
	panel.point[27] = panel.point[7]+Vector3.BACK*.001
	panel._separate()
	check(panel.self_contacts>0 and panel.point[27].distance_to(panel.point[7])>.0059,"nonadjacent cloth rows repel")
	xf.origin.z += 1.6
	panel.advance(.2,xf,false)
	check(panel.point==panel.rest,"cut resets inertia")


func _walk() -> void:
	var mother := Family.new()
	add_child(mother)
	mother.build(2)
	var peak := .0
	var hits := 0
	var worst := INF
	for i in 161:
		mother.farewell(i/24.,"mother",.1,false,i/24.,false)
		var cloth := mother._dress86
		hits += cloth.contacts
		for j in range(Fabric.AROUND,cloth.point.size()):
			peak = maxf(peak,cloth.shift[j].length())
			for foot in mother._feet:
				var base := foot.position-mother._skirt.position
				var closest := Geometry3D.get_closest_point_to_segment(cloth.point[j],
						base+foot.basis*Vector3(0,.103,.022),base+foot.basis*Vector3(0,.247,.022))
				worst = minf(worst,cloth.point[j].distance_to(closest))
	check(worst>.07899 and hits>0 and peak<.15,"161 seated/rising/walking poses, boot clearance %.5f m, max shift %.4f m"%[worst,peak])
	check(_field(mother._wool) and _field(mother._jacket),"skirt and padded jacket")
	check(_field(mother._shawl,&"sash86") and _field(mother._shawl,&"end86"),"two kerchief ends")
	mother.free()


func _stage() -> void:
	var roadside := Refuge.Travellers.new()
	add_child(roadside)
	roadside.sit(2)
	for i in 21:
		roadside.listen(i*.04,.28,i*.04)
	check(_field(roadside._wool) and _field(roadside._small86) and _field(roadside._jacket,&"sash86"),"roadside skirts and fringed shawl")
	roadside.free()
	var boy := Boy.new()
	add_child(boy)
	boy.build(0)
	for i in 23:
		boy.sample(i/30.,.27,false)
	check(_field(boy._thread) and _field(boy._thread,&"sash86"),"child coat and muffler")
	boy.free()
	var courier := Courier.new()
	add_child(courier)
	courier.build(2)
	for i in 29:
		courier.sample(i/30.,i/28.,.21,.17,.14,false)
	check(_field(courier._thread) and _field(courier._thread,&"sash86"),"courier belt to hem")
	courier.free()
	var neighbor := Visitors.Neighbor.new()
	add_child(neighbor)
	neighbor.dress(1)
	for i in 23:
		neighbor.listen(i*.04)
	check(_field(neighbor._thread),"neighbor seated")
	neighbor.free()
	var first := Standing.new()
	add_child(first)
	first.build(2)
	for i in 22:
		first.sample(i*.04,i/21.,.13,.11,.17,.1,false)
	check(_field(first._lida._hem86) and _field(first._boy._thread),"standing skirt and sailor shirt")
	first.free()
	var last := Seated.new()
	add_child(last)
	last.build(0)
	for i in 22:
		last.sample(i*.04,Vector3(-.2,.92,.05),i/21.,.0,.0,.3,.2,false)
	check(_field(last._lida._hem86) and _field(last._lida._thread),"seated lap and cardigan")
	last.free()


func _run() -> void:
	guard.begin("Stage86")
	var quiet := GameState.flag("reduce_motion")
	GameState.settings["reduce_motion"] = false
	_solver()
	_walk()
	_stage()
	GameState.settings["reduce_motion"] = quiet
	for i in 3:
		await get_tree().process_frame
	guard.end("Stage86")
	guard.finish(passes,failures)
