extends Node
## Test the actual cloth control cage and the fine mesh stream, including on the dummy renderer.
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


func _sound(rig) -> bool:
	var cloth = rig.sleeve
	if not cloth._solved or cloth.points.size()!=108 or cloth._updated.size()!=7*cloth._steps:
		return false
	for k in cloth.SIZE:
		var p: Vector3 = cloth.points[k]
		if not p.is_finite():
			return false
		if k<cloth.SECTORS or k>=cloth.LAST:
			if p!=cloth._posed[k]:
				return false
		elif p.distance_to(cloth._posed[k])>cloth._radius*.55:
			return false
	for k in cloth._updated.size():
		if not cloth._updated[k].is_finite() or not cloth._lighting[k*(cloth._stride>>2)]:
			return false
	return true


func _contact(rig) -> void:
	var s = rig.sleeve
	var a: Transform3D = s._last_a
	var b: Transform3D = s._last_b
	var frame: Array[Transform3D] = rig._frames
	s.solve(frame,a,b,Transform3D.IDENTITY,-INF,null)
	var original: PackedVector3Array = s._updated.duplicate()
	var low := INF
	var edge := Vector3(-INF,0.,0.)
	for k in s._updated.size():
		var p: Vector3 = frame[1+floori(float(k)/s._steps)]*s._updated[k]
		low = minf(low,p.y)
		if p.x>edge.x:
			edge = p
	var desk := b.origin.y+low+.006
	s.solve(frame,a,b,Transform3D.IDENTITY,desk,null)
	var flat: bool = s.contacts>0 and original!=s._updated
	for k in s._updated.size():
		var p: Vector3 = frame[1+floori(float(k)/s._steps)]*s._updated[k]
		flat = flat and p.y+b.origin.y>=desk-.00001
	check(flat,"fine fabric contacts tabletop")
	var axes := Basis(Vector3.RIGHT,.37)
	var box := Transform3D(axes,edge+b.origin+axes*Vector3(.093,-.062,.0))
	s.solve(frame,a,b,Transform3D.IDENTITY,-INF,box)
	var clear: bool = s.contacts>0 and original!=s._updated
	for k in s._updated.size():
		var p: Vector3 = frame[1+floori(float(k)/s._steps)]*s._updated[k]
		var q := (box.affine_inverse()*(p+b.origin)-Vector3(.0,.062,.0)).abs()
		clear = clear and (q.x>=.09799 or q.y>=.06599 or q.z>=.06999)
	check(clear,"fine fabric clears turned parcel")
	s.solve(frame,a,b,Transform3D.IDENTITY,-INF,null)
	check(original==s._updated,"release from both contacts")


func _run() -> void:
	guard.begin("sleeves86")
	var actor := preload("res://src/rendering/courier_actor.gd").new()
	add_child(actor)
	actor.build(1)
	actor.sample(3.13,1.,.47,.11,.28,false)
	var rig = actor._sleeves[0].get_node("Flexure85")
	var saved: PackedVector3Array = rig.sleeve._updated.duplicate()
	var normals: PackedInt32Array = rig.sleeve._lighting.duplicate()
	var clean := true
	var peak := .0
	for i in 18:
		actor.sample(.35*i,clampf(i*.12,.0,1.),i/17.,.11,.28,false)
		for joint in actor.find_children("Flexure85","Skeleton3D",true,false):
			clean = clean and _sound(joint)
			peak = maxf(peak,joint.sleeve.largest_fold)
	check(clean,"pinned seams, bounded sleeves and knees in 18 poses")
	check(peak>.002 and rig.sleeve._updated!=saved and rig.sleeve._lighting!=normals,"compression changes geometry and lighting")
	actor.sample(3.13,1.,.47,.11,.28,false)
	check(saved==rig.sleeve._updated and normals==rig.sleeve._lighting,"identical pose after rewind")
	_contact(rig)
	check(not actor._boots[0].get_child(0).visible,"continuous boot top, no detached band")
	actor.free()
	var boy := preload("res://src/rendering/courier_boy.gd").new()
	add_child(boy)
	boy.build(1)
	boy.sample(1.98,.11,false)
	var contacts := 0
	clean = true
	for joint in boy.find_children("Flexure85","Skeleton3D",true,false):
		var s = joint.sleeve
		contacts += s.contacts
		for k in s._updated.size():
			var p: Vector3 = joint._frames[1+floori(float(k)/s._steps)]*s._updated[k]
			var d: Vector3 = p-s._chest
			d -= s._axis*clampf(d.dot(s._axis),-s._length,.0)
			clean = clean and d.length()>=s._torso-.00001
	check(clean and contacts>0,"boy's sleeves clear jacket at a close grip")
	boy.free()
	for job in 3:
		var worker := preload("res://src/rendering/camp_worker.gd").new()
		add_child(worker)
		worker.dress(job)
		clean = true
		for i in 13:
			if i>0:
				worker.work(.37*i,8+3*job,.19*i,false)
			for joint in worker.find_children("Flexure85","Skeleton3D",true,false):
				clean = clean and _sound(joint)
		check(clean,"camp, initial frame and reach "+str(job))
		worker.free()
	guard.end("sleeves86")
	guard.finish(passes,failures)
