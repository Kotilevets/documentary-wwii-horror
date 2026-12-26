extends Node
## Sample absolute times so these checks also exercise seeking and replay.
const Home := preload("res://src/rendering/before_home.gd")
const Neighbors := preload("res://src/rendering/before_neighbors.gd")
const School := preload("res://src/rendering/before_school.gd")
const Family := preload("res://src/rendering/camp_family.gd")
const ReturnView := preload("res://src/rendering/homecoming_view.gd")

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


func _run() -> void:
	guard.begin("Family")
	var home := Home.new()
	add_child(home)
	home.build()
	home.pose(6.92)
	var held := home._slice.transform
	home.pose(7.09)
	check(held.is_equal_approx(home._slice.transform),"bread pauses between pushes")
	home.pose(8.84)
	check(home._slice.position.z > held.origin.z+.04,"second push brings bread closer")
	home.pose(9.81)
	check(home._hands[0].wrist.position.y > home._hands[1].wrist.position.y+.02,"hands release in sequence")
	home.free()

	var room := School.new()
	add_child(room)
	room.build()
	room.pose(5.4)
	var sill := room._bird.position.y
	check(room._bird.visible and not room._grass.visible,"first landing with an empty beak")
	room.pose(19.05)
	check(room._bird.position.y > sill+.03,"starling hops above the sill")
	room.pose(19.64)
	check(room._bird.visible and room._grass.visible and is_equal_approx(room._bird.position.y,sill),"second landing with a stem")
	room.free()

	var neighbors := Neighbors.new()
	add_child(neighbors)
	neighbors.build()
	var teller := neighbors._men[0]
	neighbors.pose(13.6)
	var fingertip := teller._hands[0].transform * Vector3(-.012,.013,.124)
	var mouth := teller._head.transform * Vector3(.038,-.026,-.116)
	check(fingertip.distance_to(mouth)<.005,"fingertip follows the moustache")
	neighbors.pose(19.9)
	neighbors.pose(13.6)
	check(fingertip.is_equal_approx(teller._hands[0].transform * Vector3(-.012,.013,.124)),"gesture repeats on seek")
	neighbors.free()

	var family := Family.new()
	add_child(family)
	family.sample(.5,2,Family.ENVELOPE[2].size()*.025,false)
	check(family.mother._head.basis.z.x * family.boy._head.basis.z.x < -.08,"boy and mother turn to one another")
	for t in [.6,1.5]:
		family.sample(t,17,t,false)
		var vent := family.boy.toy.transform * Vector3(.067,.016,0)
		check(vent.distance_to(family.boy._head.transform * Vector3(0,-.034,-.103))<.001,"whistle at the lips at "+str(t))
	family.sample(.6,17,.6,true)
	var toy := family.boy.toy.transform
	family.sample(5.,17,2.1,true)
	check(toy.is_equal_approx(family.boy.toy.transform),"still pose freezes the whistle")
	family.free()

	var view := ReturnView.new()
	add_child(view)
	view.build()
	view._waiting(3,0.)
	var woman := view.neighbor
	var hand := woman.get_bone_pose(14).origin
	var left := woman.get_bone_pose(9)
	var right := woman.get_bone_pose(12)
	view._waiting(3,2.85)
	check(woman.get_bone_pose(14).origin.y > hand.y+.21,"neighbor raises her hand to the kerchief")
	check(left.is_equal_approx(woman.get_bone_pose(9)) and right.is_equal_approx(woman.get_bone_pose(12)),"neighbor's boots stay planted")
	view.free()
	guard.end("Family")
	guard.finish(passes,failures)
