extends Node
## Joint continuity and mesh contracts for close-up performers.
const Body := preload("res://src/rendering/stage84.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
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


func _valid(mesh: ArrayMesh) -> bool:
	var a := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	if positions.size()!=normals.size() or positions.is_empty():
		return false
	for i in positions.size():
		if not positions[i].is_finite() or not normals[i].is_finite():
			return false
	for index: int in a[Mesh.ARRAY_INDEX]:
		if index<0 or index>=positions.size():
			return false
	return true


func _fingers(fine: bool) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 20 if fine else 8
	var rows := 33 if fine else 15
	var bed := 23 if fine else 10
	var hinge := 16 if fine else 7
	var straight := [Vector3.ZERO,Vector3(0,.032,0),Vector3(0,.052,0),Vector3(0,.068,0)]
	var hook := [Vector3(.026,0,0),Vector3(.026,.032,0),Vector3(.026,.033,.02),Vector3(.026,.018,.02)]
	var n := Body.digit(s,0,straight,.009,Vector3.UP,Color(.5,.4,.3),fine)
	n += Body.digit(s,n,hook,.008,Vector3.BACK,Color(.5,.4,.3),fine)
	s.generate_normals()
	var mesh := s.commit()
	var a := mesh.surface_get_arrays(0)
	check(_valid(mesh) and n==2*rows*count and mesh.surface_get_array_len(0)==n,"two continuous digits %d" % count)
	var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
	check(colors[count*bed].r>colors[count*hinge].r and
			colors[count*(rows+bed)].g>colors[count*(rows+hinge)].g,"both nail beds %d" % count)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	check(points[count*(rows-1)].distance_to(straight[3])<.007 and points[count*(2*rows-1)].distance_to(hook[3])<.006,"tip contact %d" % count)


func _chain(upper: Node3D, lower: Node3D, a: float, b: float, target: Vector3) -> bool:
	var elbow := upper.transform*(Vector3.UP*a)
	var wrist := lower.transform*(Vector3.UP*b)
	return elbow.distance_to(lower.position)<.0001 and wrist.distance_to(target)<.0001


func _run() -> void:
	guard.begin("stage anatomy")
	for fine in [false,true]:
		_fingers(fine)
	var rest := Vector3(.21,.36,0)
	var reach := rest+Vector3.BACK*.61
	var p := Body.socket(Transform3D.IDENTITY,rest,reach,.62)
	var turn := Transform3D(Basis(Vector3.UP,2.4),Vector3(.3,1.4,-.23))
	check(p.z>.018 and p.distance_to(rest)<.052,"shoulder range")
	check((turn*p).is_equal_approx(Body.socket(turn,rest,turn*reach,.62)),"turn with chest")
	var rear := Vector3(.1,.4,-.07)
	var blade := Body.fit(Body.Region84.TRUNK,rear,.806,.54,-.84,1.)
	var spine := Body.fit(Body.Region84.TRUNK,rear,.806,.0,-1.,1.)
	check(blade.z<rear.z and spine.z>rear.z,"back ridge and spinal groove")
	for part: String in ["Leg","Arm","Coat"]:
		var mesh := Figure._surface(part,Figure.SECTIONS[part],36 if part=="Coat" else 20,0.,1,1.,true)
		check(_valid(mesh),"patrol "+part)
	for side: float in [-1.,1.]:
		var folded := Figure._surface("Arm",Figure.SECTIONS.Arm,20,side,4,side)
		check(_valid(folded) and folded.surface_get_array_len(0)>1300,"folded hand %d" % side)
	var hand := HandRig.new()
	var stand := Node3D.new()
	add_child(stand)
	hand.mount(stand)
	hand.pose(Vector4(.76,.6,.51,.5),.72,.1)
	check(hand.wrist.get_bone_count()==16 and _valid(hand.skin.mesh),"close hand skin and bones")
	var father := preload("res://src/rendering/fishing_father.gd").new()
	var courier := preload("res://src/rendering/courier_actor.gd").new()
	var commander := preload("res://src/rendering/dugout_commander.gd").new()
	add_child(father)
	add_child(courier)
	add_child(commander)
	father.build(2)
	courier.build(2)
	for step in 13:
		var t := step/12.
		father.sample(t*6.,.52,.62,t,.23,false)
		courier.sample(t*9.,.95,t,.41,.26,false)
		commander._write(t*28.)
		var connected := _chain(father._upper[1],father._lower[1],.324,.28,father._hand.position)
		for i in 2:
			connected = connected and _chain(courier._sleeves[i],courier._arms[i],.324,.304,courier._hands[i].position)
		connected = connected and _chain(commander._upper[0],commander._lower[0],.31,.28,commander._writing.transform*commander.WRIST)
		check(connected,"four elbow / wrist contacts, frame %d" % step)
	await get_tree().process_frame
	guard.finish(passes,failures)
