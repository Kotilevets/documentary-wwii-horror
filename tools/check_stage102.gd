extends Node
## Joint continuity and mesh contracts for close-up performers.
const Body := preload("res://src/rendering/stage84.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
	print("PASS " if ok else "FAIL ",label)


func _chain(upper: Node3D, lower: Node3D, a: float, b: float, target: Vector3) -> bool:
	var elbow := upper.transform*(Vector3.UP*a)
	var wrist := lower.transform*(Vector3.UP*b)
	return elbow.distance_to(lower.position)<.0001 and wrist.distance_to(target)<.0001


func _follows(chest: Node3D, upper: Node3D, rest: Vector3) -> bool:
	if not chest.has_meta(&"_stage_jacket102"):
		return false
	var coat := chest.get_meta(&"_stage_jacket102") as MeshInstance3D
	var key := &"left102" if rest.x<0. else &"right102"
	var value: Variant = coat.get_instance_shader_parameter(key)
	if not value is Vector4:
		return false
	var delta: Vector4 = value
	var pos := rest+Vector3(delta.x,delta.y,delta.z)
	return is_equal_approx(rest.y,delta.w) and (chest.transform*pos).distance_to(upper.position)<.0001


func _weights(panel: MeshInstance3D, rig: Skeleton3D) -> bool:
	if panel.get_node_or_null(panel.skeleton)!=rig or rig.get_bone_count()!=3:
		return false
	if not panel.material_override is StandardMaterial3D:
		return false
	var data := panel.mesh.surface_get_arrays(0)
	if data[Mesh.ARRAY_WEIGHTS]==null or data[Mesh.ARRAY_BONES]==null:
		return false
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var sides := 0
	for i in points.size():
		var p := points[i]
		var w := weights[4*i+1]
		if absf(weights[4*i]+w-1.)>.0001 or bones[4*i]!=0:
			return false
		if w>0. and (absf(p.x)<.071 or p.y<.174 or p.y>.387):
			return false
		if w>.65:
			if bones[4*i+1]!=(1 if p.x<0. else 2):
				return false
			sides |= bones[4*i+1]
	return sides==3


func _commander(role: int) -> void:
	var actor: Variant
	var left := Vector3(-.208,.301,.016)
	var right := Vector3(.210,.301,.015)
	match role:
		0: actor = preload("res://src/rendering/dugout_commander.gd").new()
		1:
			actor = preload("res://src/rendering/garrison_dugout.gd").Briefing.new()
			left.x = -.209
			right = Vector3(.209,.301,.016)
		2:
			actor = preload("res://src/rendering/morning_commander.gd").new()
			left = Vector3(-.211,.301,.014)
			right = Vector3(.211,.301,.014)
	add_child(actor)
	var rig: Skeleton3D = actor._coat_rig102
	var chest: Node3D = actor._body
	var panel := chest.get_child(0) as MeshInstance3D
	var mesh := panel.mesh
	check(_weights(panel,rig),"bound canvas, two weighted seams, fixed centre %d" % role)
	var aligned := true
	var changed := false
	var initial := Vector3.ZERO
	for step in 5:
		var u := step*.25
		match role:
			0: actor._write(26.*u)
			1: actor.brief(9.*u,.5)
			2: actor.sample(6.*u,u,.3,.55,.16,false,u)
		var combined := rig.get_bone_pose_position(1)-rig.get_bone_pose_position(2)
		if step==0:
			initial = combined
		changed = changed or combined.distance_to(initial)>.0001
		for i in 2:
			var rest := left if i==0 else right
			var seam := chest.transform*(rest+rig.get_bone_pose_position(i+1))
			aligned = aligned and seam.distance_to(actor._upper[i].position)<.0001
		aligned = aligned and panel.mesh==mesh and rig.get_bone_pose_position(0)==Vector3.ZERO
	check(aligned and changed,"moving shoulders follow both sleeves without remeshing %d" % role)
	actor.free()


func _run() -> void:
	guard.begin("stage shoulders")
	for role in 3:
		_commander(role)
	var rest := Vector3(.20,.4,0)
	var lower := Body.socket(Transform3D.IDENTITY,rest,rest+Vector3.DOWN*.55,.62)
	var up := Body.socket(Transform3D.IDENTITY,rest,rest+Vector3.UP*.55,.62)
	var target := rest+Vector3(.04,.015,.55)
	var p := Body.socket(Transform3D.IDENTITY,rest,target,.62)
	check(up.y>lower.y+.02 and p.z>rest.z+.018,"lift, lower and protract")
	var flip := Vector3(1.,1.,-1.)
	check((p*flip).is_equal_approx(Body.socket(Transform3D.IDENTITY,rest,target*flip,.62,-1.)),"reverse facing")
	check((p*.65).is_equal_approx(Body.socket(Transform3D.IDENTITY,rest*.65,target*.65,.62*.65)),"child scale")
	var shirt := Body.panel([[-.065,.005],[.274,.061]],.339,.082)
	var orchard := Body.panel([[-.065,.016],[.389,.003]],.454,.080)
	var cuff := Body.panel([[-.049,.014],[.282,.01]],.331,.074)
	var boot := Body.panel([[-.059,.011],[.405,.044]],.464,.076)
	check(shirt==Body.Region84.UPPER and orchard==shirt and cuff==Body.Region84.FOREARM and
		boot==Body.Region84.LEG,"rolled shirt, long cap, forearm, boot")
	var q := Vector3(.062,0.,.0)
	check(Body.fit(shirt,q,.219,1.,0.,1.).x>q.x and Body.fit(shirt,q,.455,1.,0.,1.).x<q.x and
			Body.fit(shirt,q,1.,1.,0.,1.)==q,"rounded deltoid, taper, untouched seam")
	var father := preload("res://src/rendering/fishing_father.gd").new()
	var courier := preload("res://src/rendering/courier_actor.gd").new()
	add_child(father)
	add_child(courier)
	father.build(2)
	courier.build(2)
	for step in 13:
		var t := step/12.
		father.sample(t*6.,.52,.62,t,.23,false)
		courier.sample(t*9.,.95,t,.41,.26,false)
		var connected := _chain(father._upper[1],father._lower[1],.324,.28,father._hand.position)
		for i in 2:
			connected = connected and _chain(courier._sleeves[i],courier._arms[i],.324,.304,courier._hands[i].position)
		connected = connected and _chain(father._upper[0],father._lower[0],.324,.28,
			father._pole.transform*Vector3(.031,.019,.11))
		for i in 2:
			var side := -1. if i==0 else 1.
			connected = connected and _follows(father._chest,father._upper[i],Vector3(.203*side,.458,0))
			connected = connected and _follows(courier._body,courier._sleeves[i],Vector3(.195*side,.433,0))
		check(connected,"both jackets track the sleeve roots and all four wrists stay planted %d" % step)
	await get_tree().process_frame
	guard.finish(passes,failures)
