extends Node3D
## Inspect the carved enamel in the contact solver's rest frame.
const Portrait := preload("res://src/rendering/portrait.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Solver := preload("res://src/rendering/oral_contact90.gd").Solver
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _level(p: Vector3) -> float:
	return p.y+42.-.0023*p.x*p.x


func _measure(style: int, street: bool) -> PackedVector3Array:
	var head := Portrait.Carving.new()
	head.build(Figure.SECTIONS.Head,style,street)
	var z0 := head._depth(.0,-42.)
	var columns := 5 if street else 9
	var rings := 4 if street else 6
	var tips := PackedVector3Array()
	var label := ("street " if street else "detail ")+str(style)
	var safe := true
	var curve := true
	var separation := true
	var rise := true
	for top: bool in [true,false]:
		var code := head.CROWN_HI89 if top else head.CROWN_LO89
		var count := 0
		var start := tips.size()
		var sign_y := 1. if top else -1.
		var plane := Solver.TOP if top else Solver.BOTTOM
		var wall := Solver.MAXILLA if top else Solver.MANDIBLE
		for i in head._tones.size():
			if not is_equal_approx(head._tones[i].b,code): continue
			count+=1
			var q: Vector3 = head._points[i]*1000.
			safe = safe and (_level(q)-plane)*sign_y>-.001 and q.z-z0-.0145*q.x*q.x>=wall-.001
			if i>0 and is_equal_approx(head._tones[i-1].b,code): continue
			var first := i+(0 if top else (rings-1)*columns)
			var mid := first+(columns>>1)
			var left: Vector3 = head._points[first]*1000.
			var right: Vector3 = head._points[first+columns-1]*1000.
			var center: Vector3 = head._points[mid]*1000.
			var g := i+rings*columns+(0 if top else 2*columns)
			var gum_middle: Vector3 = head._points[g+(columns>>1)]*1000.
			var papilla: Vector3 = head._points[g]*1000.
			curve = curve and sign_y*(_level(gum_middle)-_level(papilla))>1.
			separation = separation and (left.x*right.x>.0 and right.x>left.x)
			var corners := minf(sign_y*(_level(left)-_level(center)),sign_y*(_level(right)-_level(center)))
			rise = rise and corners>.14
			tips.append(center-Vector3(0.,0.,z0))
		var n := 6 if street else 8
		check(tips.size()-start==n and count==columns*rings*n,label+" complete arcade "+str(top))
		if tips.size()-start!=n: return tips
		for side in 2:
			var central := tips[start+side]
			var lateral := tips[start+2+side]
			var canine := tips[start+4+side]
			curve = curve and canine.z>lateral.z and lateral.z>central.z
			if top: rise = rise and _level(lateral)-_level(central)>.25
	check(safe,label+" crowns stay behind the contact walls")
	check(curve,label+" scalloped gum and receding arch")
	check(separation,label+" separate left and right central crowns")
	check(rise,label+" rounded corners, offset lateral incisors")
	return tips


func _run() -> void:
	guard.begin("Dental94")
	for style in 5:
		var high := _measure(style,false)
		var low := _measure(style,true)
		var matched := low.size()==12 and high.size()==16
		if matched:
			for i in 12:
				matched = matched and low[i].distance_to(high[i+(2 if i>=6 else 0)])<.001
		check(matched,"matching front teeth at both resolutions "+str(style))
	guard.end("Dental94")
	guard.finish(passed,failed)
