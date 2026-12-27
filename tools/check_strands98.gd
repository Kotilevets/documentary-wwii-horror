extends Node3D
## Inspect the actual swept cross sections of the locks in local space.
const Hair := preload("res://src/rendering/hair84.gd")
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


func _test(style: int, fine: bool, street: bool) -> void:
	var model := Hair.new()
	model._phase96 = 48.47 if street else 1.77
	model._grow(style,Color(.127,.081,.05),fine,street)
	var count := 0
	var tapered := true
	var pinned := true
	var smooth := true
	var safe := true
	var peak := .0
	var rows := 7 if fine else 5
	var label := "%s %s detail=%s "%[Hair.Style.keys()[style],"street" if street else "stage",fine]
	for i in model._points.size():
		var uv := model._uv[i]
		var point := model._points[i]*1000.
		# Braids hang behind the pinna. The upper front attachment of
		# the ear sits outside the tucked root of the crown.
		if uv.y<.99 and absf(point.z+6.)<15. and absf(point.y-model._offset-14.)<13. and style!=Hair.Style.SCARF:
			peak=maxf(peak,absf(point.x))
		if uv.x<.54 or uv.x>=.77 or absf(uv.y-.389)>.00001:
			continue
		if i>0 and absf(model._uv[i-1].y-.389)<.00001:
			continue
		count+=1
		var start := model._points[i].distance_to(model._points[i+1])
		var last := i+2*(rows-1)
		var tip := model._points[last].distance_to(model._points[last+1])
		tapered = tapered and start>.00018 and start<.00057 and tip<.19*start and tip>.000009
		pinned = pinned and model._paint[i].a8==226 and model._paint[i+1].a8==226
		var prev := model._points[i+1]-model._points[i]
		for row in rows:
			var p := i+2*row
			var axis := model._points[p+1]-model._points[p]
			safe = safe and axis.is_finite() and axis.length_squared()>1.e-12
			smooth = smooth and model._normals[p].is_normalized() and model._normals[p+1].is_normalized()
			safe = safe and prev.dot(axis)>=.0
			prev=axis
	check(count>6 and count<=64 and pinned,label+"fixed shafts "+str(count))
	check(tapered,label+"fine tips")
	check(smooth and safe,label+"frames and ribbon orientation")
	check(peak<(90. if street else 97.),label+"upper ear attachment %.3f mm"%peak)


func _run() -> void:
	guard.begin("Strands98")
	for style in Hair.Style.values():
		for street in [false,true]:
			for fine in [false,true]:
				_test(style,fine,street)
		await get_tree().process_frame
	guard.end("Strands98")
	guard.finish(passed,failed)
