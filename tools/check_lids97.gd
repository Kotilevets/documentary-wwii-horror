extends Node3D
## Inspect the packed skin strips on either side of the eleven corneal
## rows. Both folded and relaxed depth must survive the ArrayMesh upload.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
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


func _strip(arrays: Array, width: int, side: int, label: String) -> void:
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ink: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var motion: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var first := -1
	for i in p.size():
		if p[i].x*side>0. and ink[i].b>.65:
			first=i
			break
	if first<9*width or first+20*width>p.size():
		check(false,label+" missing eyelid strips")
		return
	var correct := true
	var ordered := true
	var release := INF
	var gather := INF
	for i in width:
		var bottom := first+i-width
		var top := first+i+11*width
		for step: int in [-width,width]:
			var rim := top if step>0 else bottom
			for j in 8:
				var a := rim+j*step
				var b := a+step
				correct = correct and roundi(ink[b].b*255.)==Portrait.Carving.LID_CODE97[j]
				# Envelope including the staged upgaze and downcast look.
				for t: float in [-.063,.0,.23,.5,.75,1.]:
					var offset := p[b].y-p[a].y+t*(motion[b].x-motion[a].x)
					ordered = ordered and offset*signi(step)>.00001
		if absf(p[top].x*1000.*side-42.)>7.:
			continue
		# Compare the change of depth to the two neighbouring rows to
		# reject rigid translation of the fold with the eyelash roots.
		var crease := top+5*width
		var roll := bottom-4*width
		var shift := motion[crease-width].y+motion[crease+width].y
		var lift := motion[roll-width].y+motion[roll+width].y
		release = minf(release,(.5*shift-motion[crease].y)*1000.)
		gather = minf(gather,(.5*lift-motion[roll].y)*1000.)
	check(correct,label+" packed material follows eight skin rows")
	check(ordered,label+" no inversion on upgaze, downgaze or closure")
	check(release>.72 and release<1.6,label+" upper fold releases %.3f mm"%release)
	check(gather>.09 and gather<.31,label+" lower roll gathers %.3f mm"%gather)


func _run() -> void:
	guard.begin("Lids97")
	for role in 5:
		for street: bool in [true,false]:
			var width := Portrait.Carving.eye_steps96(role,street)+1
			var mesh := Portrait.Carving.new().build(Shape.SECTIONS.Head,role,street)
			var arrays := mesh.surface_get_arrays(0)
			for side: int in [-1,1]:
				_strip(arrays,width,side,"%s role %d side %d"%["far" if street else "near",role,side])
			await get_tree().process_frame
	guard.end("Lids97")
	guard.finish(passed,failed)
