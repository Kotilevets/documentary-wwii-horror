extends Node
## Measure the real skinned surface and its edge incidence.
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


func _tube(rig: Skeleton3D) -> bool:
	var item := rig.get_node_or_null(^"Continuous") as MeshInstance3D
	if not item or rig.get_bone_count()!=9:
		return false
	var a := item.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bone: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var sides := {}
	var used := 0
	for i in points.size():
		var id := bone[4*i]
		var p := rig.get_bone_pose(id)*points[i]
		if not p.is_finite() or weights[4*i]<.99:
			return false
		used |= 1<<id
	for i in range(0,indices.size(),3):
		for j in 3:
			var u := indices[i+j]
			var v := indices[i+(j+1)%3]
			if u==v:
				return false
			var key := Vector2i(mini(u,v),maxi(u,v))
			sides[key] = int(sides.get(key,0))+1
	for key: Vector2i in sides:
		var n: int = sides[key]
		if n==2:
			continue
		var b := bone[4*key.x]
		if n!=1 or b not in [0,8] or b!=bone[4*key.y]:
			return false
	# Euler characteristic of an open cylinder. No gap at a middle ring.
	return used==511 and 3*(points.size()-sides.size())+indices.size()==0


func _run() -> void:
	guard.begin("joints85")
	var expected := {"fishing_father":2,"courier_actor":4,"courier_boy":2,"camp_mother":1,
			"morning_commander":2,"dugout_commander":2,"lida_family":4,"old_friends":8,
			"orchard_friend":2,"before_neighbors":12,"camp_worker":4,"garrison_dugout":2}
	for role: String in expected:
		var actor = load("res://src/rendering/"+role+".gd").new()
		if role=="garrison_dugout":
			var stand := Node3D.new()
			add_child(stand)
			actor.attach(stand)
			actor.pose(4.3,.5)
			actor = stand
		else:
			add_child(actor)
			match role:
				"camp_worker": actor.dress(0)
				"camp_mother":
					actor.build(1)
					actor.pose(.3,1,.12,true)
				"before_neighbors": actor.build()
				"morning_commander","dugout_commander": pass
				_: actor.build(1)
		var rigs: Array = actor.find_children("Flexure85","Skeleton3D",true,false)
		check(rigs.size()==expected[role],role+" joint count "+str(rigs.size()))
		var clean := not rigs.is_empty()
		for rig: Skeleton3D in rigs:
			clean = clean and _tube(rig)
		check(clean,role+" continuous panels")
		if role=="fishing_father" and rigs.size()==2:
			actor.sample(0.,0.,.4,0.,.3,false)
			var pose: Transform3D = rigs[1].get_bone_pose(4)
			actor.sample(2.,0.,.4,1.,.3,false)
			check(not pose.is_equal_approx(rigs[1].get_bone_pose(4)),"elbow follows pointing hand")
			actor.sample(0.,0.,.4,0.,.3,false)
			check(pose.is_equal_approx(rigs[1].get_bone_pose(4)),"rewind reproduces bend")
		actor.free()
		await get_tree().process_frame
	guard.end("joints85")
	guard.finish(passes,failures)
