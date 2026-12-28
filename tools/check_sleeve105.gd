extends Node
## Forearm contraction, grip alignment and cuff contacts.
const Fore := preload("res://src/rendering/forearm105.gd")
const Joint := preload("res://src/rendering/joints85.gd")
const Tailor := preload("res://src/rendering/sleeve104.gd")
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


func _chain(upper: Node3D, fore: Node3D, a: float, b: float, wrist: Vector3) -> bool:
	var joint := upper.get_node_or_null(^"Flexure85") as Joint
	if not joint or not joint.fore105 or not joint.fore105.fore.mesh:
		return false
	var arm := joint.fore105
	var stream := arm.fore
	if absf(arm.turn)>1.32 or arm.compression>.073*b or arm.contraction>1.:
		return false
	for i in stream.points.size():
		if not stream.points[i].is_finite():
			return false
		if i<stream.columns and (arm._roll*stream.points[i]).distance_to(stream.rest[i])>.00001:
			return false
	var cuff := joint.get_bone_pose(8)
	var end := (upper.transform*joint.transform)*cuff
	return fore.position.distance_to(upper.transform*(Vector3.UP*a))<.0001 and \
			(fore.transform*(Vector3.UP*b)).distance_to(wrist)<.0001 and \
			(end*(Vector3.UP*(a+b))).distance_to(wrist)<.0001 and \
			end.basis.x.dot(fore.basis.x)>.999


func _run() -> void:
	guard.begin("sleeve105")
	var arm_test := Fore.new()
	var upper := Transform3D.IDENTITY
	var across := Vector3(1.,.0,.62)
	var hand := Fore.Grip.new(.28,across,Vector3.BACK,.0)
	arm_test.load_arm(upper,upper,hand)
	var turn := arm_test.turn
	var bent := Transform3D(Basis(Vector3.RIGHT,1.58),Vector3.ZERO)
	arm_test.load_arm(upper,bent,hand)
	var tension := arm_test.contraction
	hand.effort = .92
	arm_test.load_arm(upper,bent,hand)
	check(tension>.18 and arm_test.contraction>tension+.2,"flexion and load contribute separately")
	hand.across = -across.normalized()
	arm_test.load_arm(upper,upper,hand)
	check(absf(turn)>.1 and is_equal_approx(arm_test.turn,turn),"mirrored hands share a continuous turn")
	hand.rod(Vector3.ZERO,Vector3.UP,.022)
	check(is_equal_approx(hand.repel(Vector3(.017,.2,.0)).x,.022),"handle contact")
	hand.radius = .0
	hand.box(bent,Vector3(.1,.06,.12))
	var at := bent.affine_inverse()*hand.repel(bent*Vector3(.0,.058,.0))
	check(is_equal_approx(at.y,.06) and hand.contacts==2,"parcel in local axes")
	var pair := preload("res://src/rendering/lida_family.gd").new()
	add_child(pair)
	pair.build(1)
	var family := true
	for i in 8:
		pair.sample(.34*i,Vector3(-.012,.76,.165),i/7.,.12,.3,.15,.2,false)
		for actor in [pair._lida,pair._boy]:
			for side in 2:
				family = family and _chain(actor._upper[side],actor._lower[side],actor._length,actor._fore,
						actor._hands[side].wrist.position)
	check(family,"Lida and boy, both cuffs and hand-off")
	pair.free()
	var man := preload("res://src/rendering/fishing_father.gd").new()
	add_child(man)
	man.build(1)
	man.sample(1.,.2,.5,.07,.2,false)
	var rig := man._upper[1].get_node(^"Flexure85") as Joint
	var before := rig.fore105.fore.points.duplicate()
	man.sample(4.,.22,.62,.96,.2,false)
	check(before!=rig.fore105.fore.points and _chain(man._upper[1],man._lower[1],.324,.28,man._hand.position)
			and _chain(man._upper[0],man._lower[0],.324,.28,man._pole.transform*Vector3(.031,.019,.11)),
			"rolled sleeves, pointing gesture and rod")
	man.sample(1.,.2,.5,.07,.2,false)
	check(before==rig.fore105.fore.points,"rewind sleeve without accumulating drift")
	man.free()
	var officer := preload("res://src/rendering/dugout_commander.gd").new()
	add_child(officer)
	officer.pose(11.,.25,false)
	for i in 2:
		var sleeve := officer._upper[i].get_node(^"Flexure85") as Joint
		check(sleeve.fore105.cuff.mesh!=null and not sleeve.fore105.cuff.points.is_empty(),
				"commander cuff stream %d"%i)
	check(_chain(officer._upper[0],officer._lower[0],.31,.28,officer._writing.transform*officer.WRIST),
			"canvas sleeve while writing")
	officer.free()
	var boy := preload("res://src/rendering/camp_family.gd").Whistler.new()
	add_child(boy)
	boy.build(0)
	var mittens := true
	for t in [.0,.4,1.,1.9,2.5]:
		boy.pose(t,.11,t)
		for i in 2:
			mittens = mittens and _chain(boy._upper[i],boy._lower[i],.211,.19,boy._palms[i].position)
	check(mittens,"whistle gesture updates both hinges through the low-detail sleeves")
	boy.free()
	await get_tree().process_frame
	guard.finish(passes,failures)
