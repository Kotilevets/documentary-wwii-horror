extends Node3D
## Contact geometry is evaluated in millimetres, independent of the camera.
const Palm := preload("res://src/rendering/palm87.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Refuge := preload("res://src/rendering/road_refuge.gd")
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


func _pair(a: Array,b: Array) -> bool:
	for i in 4:
		if not a[i].is_equal_approx(b[i]*Vector3(-1,1,1)):
			return false
		if i>0 and (a[i].distance_to(a[i-1])<.009 or a[i].distance_to(a[i-1])>.045):
			return false
	return true


func _street() -> void:
	for form in Palm.Form.size():
		var pair := true
		for i in 5:
			var left := Palm.path(i,-1.,form)
			var right := Palm.path(i,1.,form)
			pair = pair and _pair(Array(left),Array(right))
		check(pair,"paired paths "+str(Palm.Form.keys()[form]))
	for side: float in [-1.,1.]:
		var lead := Palm.path(0,side,Palm.Form.HUSH)
		check(lead[3].is_equal_approx(Vector3(-.028*side,.101,.0)),"hush fingertip at lips "+str(side))
		var reach := Palm.path(1,side,Palm.Form.REACH)
		check(reach[3].is_equal_approx(Vector3(-.00976*side,.094,-.013)),"reach target "+str(side))
		var graded := true
		var last := .0
		for i in 4:
			var points := Palm.path(i,side,Palm.Form.LOOSE)
			var bend := points[0].direction_to(points[1]).angle_to(points[1].direction_to(points[2]))
			var tip := points[1].direction_to(points[2]).angle_to(points[2].direction_to(points[3]))
			var length := .0
			for j in 3:
				length += points[j].distance_to(points[j+1])
			graded = graded and bend>last+.035 and tip>.4*bend and tip<.65*bend
			graded = graded and is_equal_approx(length,Palm.LENGTH[i])
			last = bend
		check(graded,"progressive loose arc and fixed finger lengths "+str(side))
		var free := Palm.path(4,side,Palm.Form.LOOSE)
		var closed := Palm.path(4,side,Palm.Form.CLASP)
		check(absf(closed[3].x)<absf(free[3].x)-.015 and closed[3].z<free[3].z,"opposition "+str(side))


func _stage() -> void:
	for i in 5:
		var low := Refuge.Travellers.resting_path93(i,1.,false)
		var turned := Refuge.Travellers.resting_path93(i,-1.,false)
		var high := Refuge.Travellers.resting_path93(i,1.,true)
		check(_pair(low,turned) and high[3].y<low[3].y,"refuge paired digit and shoulder wrap "+str(i))
	for side: float in [-1.,1.]:
		var last := -.1
		var falls := true
		var group := PackedFloat32Array()
		for i in 4:
			var path := Figure.folded_path93(i,side)
			var dz: float = path[3].z-path[0].z
			falls = falls and dz>last+.001
			group.append(side*(path[0].x-path[3].x))
			last = dz
		check(falls and group[1]>group[0] and group[3]<group[2]-.01,"interview wrist contour "+str(side))
		var thumb := Figure.folded_path93(4,side)
		check(thumb[3].y>thumb[0].y+.02 and thumb[3].z>thumb[1].z,"interview thumb curves around wrist "+str(side))


func _run() -> void:
	guard.begin("Gestures93")
	_street()
	_stage()
	guard.end("Gestures93")
	guard.finish(passes,failures)
