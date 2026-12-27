extends Node3D
## Directly inspect the triangles, lids and their travel in unscaled space.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Hair := preload("res://src/rendering/cilia96.gd")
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


func _lashes(c: RefCounted, side: int, role: int, street: bool, label: String) -> void:
	var p: PackedVector3Array = c._points
	var code: PackedColorArray = c._tones
	var move: PackedVector2Array = c._closure
	var width := Portrait.Carving.eye_steps96(role,street)+1
	var globe := -1
	var brow := 0
	var brow_ok := true
	var counts := Vector2i.ZERO
	var attached := true
	var tapered := true
	var finite := true
	var peak := .0
	for i in p.size():
		if p[i].x*side<=0.:
			continue
		if code[i].b>.65 and globe<0:
			globe=i
		if code[i].b>.505 and code[i].b<.531:
			brow+=1
			var mm := p[i]*1000.
			var lift: float = c._depth(mm.x,mm.y)-mm.z
			brow_ok = brow_ok and lift>-.32 and lift<1.46 and mm.y>32. and mm.y<55.
		if code[i].b8 not in [144,145,146,147]:
			continue
		if i>0 and code[i].b8==code[i-1].b8:
			continue
		var upper := code[i].b8<146
		if upper: counts.x+=1
		else: counts.y+=1
		var line := globe+(12 if upper else -2)*width
		var root := .5*(p[i]+p[i+1])
		var mid := .5*(p[i+2]+p[i+3])
		var tip := p[i+4]
		var j := line
		while j<line+width-2 and p[j+1].x<root.x:
			j+=1
		var f := inverse_lerp(p[j].x,p[j+1].x,root.x)
		var adjacent := p[j].lerp(p[j+1],f)
		var delta := move[j].lerp(move[j+1],f)
		for edge in [i,i+1]:
			attached = attached and move[edge].distance_to(delta)<.000001
		for fraction: float in [.0,.25,.5,.75,1.]:
			var r := Vector2(root.y,root.z)+move[i]*fraction
			var lid := Vector2(adjacent.y,adjacent.z)+delta*fraction
			var end := Vector2(tip.y,tip.z)+move[i+4]*fraction
			peak=maxf(peak,r.distance_to(lid)*1000.)
			tapered = tapered and r.y-end.y>.0008 and end.distance_to(r)<.0076
		tapered = tapered and p[i].distance_to(p[i+1])>p[i+2].distance_to(p[i+3]) and mid.z<root.z
		for index in range(i,i+5):
			finite = finite and c._normals[index].is_normalized() and c._points[index].is_finite()
	var expected := Vector2i(Hair.FAR_UPPER,Hair.FAR_LOWER) if street else Vector2i(Hair.UPPER,Hair.LOWER)
	check(counts==expected,label+" upper/lower lash count "+str(counts))
	check(attached and peak<.13,label+" largest root offset %.4f mm"%peak)
	check(tapered and finite,label+" taper, curvature, normals and blink clearance")
	check(brow_ok and brow==(144 if street else 456),label+" follicles on ridge, "+str(brow)+" vertices")


func _run() -> void:
	guard.begin("Cilia96")
	for role in 5:
		for street in [true,false]:
			var c := Portrait.Carving.new()
			c.build(Shape.SECTIONS.Head,role,street,true)
			for side in [-1,1]:
				_lashes(c,side,role,street,"%s role %d side %d"%["far" if street else "near",role,side])
			await get_tree().process_frame
	guard.end("Cilia96")
	guard.finish(passed,failed)
