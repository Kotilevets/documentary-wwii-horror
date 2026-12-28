extends Node
## Moving sleeve caps, cuff alignment and fixed hand contacts.
const Body := preload("res://src/rendering/stage84.gd")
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
	if not joint or not joint.cap104 or joint.cap104.points.is_empty():
		return false
	var cap := joint.cap104
	var last := cap.points.size()-cap._columns
	var changed := false
	for i in cap.points.size():
		var d := cap.points[i].distance_to(cap._bind[i])
		if not cap.points[i].is_finite() or d>.047 or (i>=last and d>.00001):
			return false
		changed = changed or d>.001
	var cuff := joint.get_bone_pose(8)
	var end := (upper.transform*joint.transform)*cuff
	return changed and fore.position.distance_to(upper.transform*(Vector3.UP*a))<.0001 and \
			(fore.transform*(Vector3.UP*b)).distance_to(wrist)<.0001 and \
			(end*(Vector3.UP*(a+b))).distance_to(wrist)<.0001 and \
			end.basis.x.dot(fore.basis.x)>.999


func _run() -> void:
	guard.begin("sleeve fit")
	var start := Vector3(.19,.42,.0)
	var joint := Vector3(.14,.16,.03)
	var grip := Vector3(.09,.22,.36)
	var corrected := Tailor.clear_ribs(start,joint,grip,Transform3D.IDENTITY,.065)
	check(corrected.x>joint.x and absf(corrected.distance_to(start)-joint.distance_to(start))<.00001 and
			absf(corrected.distance_to(grip)-joint.distance_to(grip))<.00001,"swivel away from ribs at fixed lengths")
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
	var before := rig.cap104.points.duplicate()
	man.sample(4.,.22,.62,.96,.2,false)
	check(before!=rig.cap104.points and _chain(man._upper[1],man._lower[1],.324,.28,man._hand.position)
			and _chain(man._upper[0],man._lower[0],.324,.28,man._pole.transform*Vector3(.031,.019,.11)),
			"rolled sleeves, pointing gesture and rod")
	man.sample(1.,.2,.5,.07,.2,false)
	check(before==rig.cap104.points,"rewind sleeve without accumulating drift")
	man.free()
	var officer := preload("res://src/rendering/dugout_commander.gd").new()
	add_child(officer)
	officer.pose(11.,.25,false)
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
