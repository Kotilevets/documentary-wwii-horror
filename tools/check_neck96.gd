extends Node3D
## Check the actual indexed head including the narrow collar used in the album.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Loft := preload("res://src/rendering/cranial92.gd")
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


func _section(cut: int, street: bool) -> void:
	var profile: Array = Shape.SECTIONS.Head.duplicate(true)
	if cut==1:
		profile[0]=[-.13,.027,.039,.011]
		profile[1]=[-.114,.044,.056,.008]
	elif cut==2:
		profile[0]=[-.133,.028,.034,.011]
		profile[1]=[-.112,.043,.049,.008]
	var model := Portrait.Carving.new()
	model.build(profile,cut,street)
	var count := 56 if street else 128
	var tag := str(cut)+(" street" if street else " close")
	var valid := true
	var depth := -INF
	var angle := 0.
	var width := .0
	var rows := 0
	for row in model._profile.size():
		var y := 1000.*float(model._profile[row][0])
		if y> -61.:
			break
		rows+=1
		var point := row*count
		var front := -model._points[point].z*1000.
		if y>=-104. and y<=-85.:
			valid=valid and front>depth
			depth=front
		for i in count:
			var j := point+i
			var p := model._points[j]
			var normal := model._normals[j]
			valid=valid and p.is_finite() and normal.is_normalized()
			if row>0:
				valid=valid and p.y>model._points[j-count].y
				angle=maxf(angle,normal.angle_to(model._normals[j-count]))
			if absf(y+104.)<.1:
				width=maxf(width,absf(p.x)*1000.)
	check(valid and rows>=7,"continuous neck and chin "+tag)
	check(angle<1.46,"bounded normal turn "+tag+" "+str(angle))
	check(width>39. and width<63. and depth>94.,"width and jaw projection "+tag)


func _run() -> void:
	guard.begin("Neck96")
	for cut in 3:
		for street in [true,false]:
			_section(cut,street)
			await get_tree().process_frame
	for y in [-154.,-149.,-58.,0.]:
		check(Loft.cervical(y,.5,.5).is_zero_approx(),"fixed boundaries "+str(y))
	var safe := true
	for y in range(-149,-57):
		for f in range(-20,21):
			var v := Loft.cervical(float(y),f*.05,1.)
			safe=safe and v.is_finite() and v.length()<5.5
	check(safe,"bounded anatomical displacement")
	guard.end("Neck96")
	guard.finish(passed,failed)
