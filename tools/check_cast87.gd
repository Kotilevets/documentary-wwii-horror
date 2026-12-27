extends Node3D
## Read geometry as well as actor state. Scene clocks can jump both ways.
const Hand := preload("res://src/rendering/cast_hand87.gd")
const Runner := preload("res://src/rendering/courier_actor.gd")
const Staff := preload("res://src/rendering/camp_worker.gd")
const Angler := preload("res://src/rendering/fishing_father.gd")
const Commander := preload("res://src/rendering/dugout_commander.gd")
const Meal := preload("res://src/rendering/morning_commander.gd")
const Post := preload("res://src/rendering/letter_messenger.gd")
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


func _valid(h: Hand) -> bool:
	var m := h.mesh.mesh as ArrayMesh
	if m.get_blend_shape_count()!=2 or h.fingers.size()!=5:
		return false
	var arrays := m.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var param: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var nails := 0
	var inside := false
	for i in positions.size():
		if not positions[i].is_finite() or not normals[i].is_finite():
			return false
		var nail := param[i].x>2.42 and param[i].x<3.12 and uv[i].y>.7
		if nail and not inside:
			nails += 1
		inside = nail
	# At least two rings of nail data per fingertip, also at low detail.
	return positions.size()>1000 and nails>=10


func _bundle() -> void:
	var actor := Runner.new()
	add_child(actor)
	actor.build(2)
	for hand in actor._fingers87:
		check(_valid(hand),"closed courier hand")
	var worst := .0
	for j in 17:
		actor.sample(j*.17,j*.0625,j*.045,.0,.3,false)
		for hand in actor._fingers87:
			var grip := actor.parcel().affine_inverse()*hand.mesh.global_transform
			var thumb := grip*hand.tips[4]
			worst = maxf(worst,absf(thumb.y-.097))
			worst = maxf(worst,absf(absf(thumb.x)-.048))
	check(worst<.0005,"thumbs follow the tilted binding")
	actor.sample(3.,1.,.79,.0,.3,false)
	var palm := actor._fingers87[0].mesh
	check(palm.get_blend_shape_value(1)>palm.get_blend_shape_value(0),"thumb leads release")
	actor.sample(3.,1.,1.,.0,.3,false)
	check(palm.get_blend_shape_value(0)>.99,"fingertips uncurl after setting down")
	actor.sample(3.,1.,.41,.0,.3,false)
	check(palm.get_blend_shape_value(0)==.0 and palm.get_blend_shape_value(1)==.0,"seek restores the grip")
	actor.free()


func _camp() -> void:
	for job in 3:
		var actor := Staff.new()
		add_child(actor)
		actor.dress(job)
		var hand := actor._fingers87[1]
		check(_valid(hand),"camp hand "+str(job))
		var saved := actor._prop.global_transform.affine_inverse()*hand.mesh.global_transform
		var gap := .0
		for i in 12:
			actor.work(.45*i,8+job*3,.12*i,false)
			var pose := actor._prop.global_transform.affine_inverse()*hand.mesh.global_transform
			gap = maxf(gap,(pose*hand.tips[2]).distance_to(saved*hand.tips[2]))
		check(gap<.0001,"object coordinates remain fixed "+str(job))
		var p := saved*hand.tips[4]
		if job==Staff.Job.COOK:
			check(p.y>.081 and p.y<.096,"thumb clears the ladle and bears on the rim")
		elif job==Staff.Job.NURSE:
			check(absf(p.x-.159)<.001 and p.y>.10,"thumb on the top bundle")
		else:
			var wrap := true
			for i in 4:
				var q := saved*hand.tips[i]
				var x := .023-(q.y+.003)*(q.y+.003)*4.089
				var distance := Vector2(q.x-x,q.z).length()
				wrap = wrap and distance>.024 and distance<.03
			check(wrap and p.z>0.,"finger pads opposite the thumb around the handset")
		actor.free()
	var messenger := Post.new()
	add_child(messenger)
	messenger.sample(4.5,1.,.54,.0,false)
	var pinch := messenger.actor._fingers87[0]
	var fold := messenger.paper().affine_inverse()*pinch.mesh.global_transform
	check((fold*pinch.tips[0]).z<-.005 and (fold*pinch.tips[4]).z>.005,"paper between opposed pads")
	messenger.sample(4.6,1.,.68,.0,false)
	check(pinch.release>.94,"messenger yields the sheet")
	messenger.free()


func _memory() -> void:
	var father := Angler.new()
	add_child(father)
	father.build(0)
	father.sample(2.,0.,.42,.0,.53,false)
	check(_valid(father._point87) and father._point87.release>.8,"pointing hand at rest")
	father.sample(2.,0.,.42,1.,.53,false)
	check(father._point87.release==0. and _valid(father._rod87),"point without releasing the rod")
	var gap := .0
	for i in 4:
		var p := father._rod87.tips[i]
		var d := Vector3(.266,-.244,1.) if p.z<0. else Vector3(.142,-.174,1.)
		gap = maxf(gap,absf(p.slide(d.normalized()).length()-.021))
	check(gap<.002,"pads meet the tapered rod")
	father.free()
	var officer := Commander.new()
	add_child(officer)
	officer.pose(5.3,.0,false)
	check(_valid(officer._reader87) and officer._reader87.release<.01,"pinched map")
	officer.pose(10.73,.0,false)
	check(_valid(officer._writer87) and officer._writer87.release<.01,"pressure on the pencil")
	var axis := officer.AXIS.normalized()
	var pressure := true
	for index in [0,1,4]:
		var tip := officer._writer87.tips[index]
		# 4.8 mm of wood and three different fingertip pads.
		var radius := tip.slide(axis).length()
		pressure = pressure and radius>.012 and radius<.016 and tip.dot(axis)>.018
	check(pressure,"three pads surround the pencil above the sharpened tip")
	officer.free()
	var meal := Meal.new()
	add_child(meal)
	meal.sample(4.,1.,.0,.0,.0,false,.5)
	check(meal._reader87.release>.7,"reaching above crust")
	meal.sample(4.,1.,.0,.0,.0,false,1.)
	check(meal._reader87.release<.01,"fingers settle on bread")
	meal.free()


func _run() -> void:
	guard.begin("Cast87")
	_bundle()
	_camp()
	_memory()
	for i in 8:
		await get_tree().process_frame
	guard.end("Cast87")
	guard.finish(passes,failures)
