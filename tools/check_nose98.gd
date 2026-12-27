extends Node3D
## Measure the real indexed skull in its bind pose, not the analytic pads.
## Forward is -Z and the millimetre chart has the lip seam at Y=-42.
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


func _near(points: PackedVector3Array, limit: int, x: float, y: float) -> int:
	var best := INF
	var index := -1
	for i in limit:
		var p := points[i]*1000.
		if p.z> -82.:
			continue
		var d := Vector2(p.x-x,p.y-y).length_squared()
		if d<best:
			best=d
			index=i
	return index


func _analyse(style: int, street: bool) -> void:
	var carver := Portrait.Carving.new()
	var mesh := carver.build(Shape.SECTIONS.Head,style,street)
	var arrays := mesh.surface_get_arrays(0)
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var ink: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := carver._profile.size()*(56 if street else 128)
	var label := "style %d %s "%[style,"street" if street else "near"]
	var width: float = Portrait.Carving.BRIDGE[style]
	var tip := -1000.*p[_near(p,count,0.,-7.9)].z
	var bridge := -1000.*p[_near(p,count,0.,6.)].z
	var root := -1000.*p[_near(p,count,0.,27.)].z
	var column := -1000.*p[_near(p,count,0.,-16.)].z
	check(root+3.<bridge and bridge+3.<tip and tip<129.,label+"radix, bridge and tip %.2f / %.2f / %.2f mm"%[root,bridge,tip])
	var faces := 0
	var valid := true
	for i in range(0,(carver._profile.size()-1)*(56 if street else 128)*6,3):
		var j := index[i]
		var a := p[j]*1000.
		if absf(a.x)>23. or a.z> -85. or a.y< -23. or a.y>32.:
			continue
		var b := p[index[i+1]]*1000.
		var c := p[index[i+2]]*1000.
		faces+=1
		valid = valid and (c-a).cross(b-a).z<-.001 and normal[j].z<0.
	check(valid and faces>80,label+"continuous outward nasal triangles %d"%faces)
	for s: float in [-1.,1.]:
		var pit := _near(p,count,s*10.49*width,-16.)
		var wing := _near(p,count,s*14.59*width,-11.)
		var groove := _near(p,count,s*20.8*width,-11.)
		var inner := column+p[pit].z*1000.
		var under := (p[pit].z-p[wing].z)*1000.
		var outer := (p[groove].z-p[wing].z)*1000.
		var side := label+("left " if s<0. else "right ")
		check(inner>4. and inner<22.,side+"columella above recess %.2f mm"%inner)
		check(under>3. and under<18. and outer>3.,side+"wing to entrance and groove %.2f / %.2f mm"%[under,outer])
		check(ink[pit].g>ink[wing].g+.25 and ink[pit].b8==ink[wing].b8,side+"cavity shaded in one skin surface")


func _run() -> void:
	guard.begin("Nose98")
	for style in 5:
		for street in [true,false]:
			_analyse(style,street)
			await get_tree().process_frame
	guard.end("Nose98")
	guard.finish(passed,failed)
