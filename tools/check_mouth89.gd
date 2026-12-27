extends Node3D
## Inspect actual mesh data, including packed colour IDs at both levels of detail.
const Portrait := preload("res://src/rendering/portrait.gd")
const Play := preload("res://src/rendering/performance84.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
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


const CODES := [.039,.065,.092,.119,.144]


func _inspect(mesh: ArrayMesh, small: bool, label: String) -> void:
	var a := mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var lids: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var counts := [0,0,0,0,0]
	var visible := true
	var behind := true
	var stationary := true
	var lower := -INF
	var upper := INF
	var tip := INF
	var tongue := INF
	var seam := INF
	for i in pts.size():
		var z := tones[i].b
		var p := pts[i]*1000.
		if z>.16:
			if z<.25 and absf(p.x)<1.:
				seam=minf(seam,p.z)
			continue
		var part := -1
		for k in CODES.size():
			if absf(z-CODES[k])<.005:
				part=k
		if part<0:
			check(false,label+" unknown oral surface")
			return
		counts[part]+=1
		visible=visible and normals[i].is_finite() and normals[i].z<-.15 and normals[i].length()>.96
		stationary=stationary and lids[i]==Vector2.ZERO
		behind=behind and absf(p.x)<30. and p.y< -30. and p.y> -57. and p.z< -75.
		if part==0:
			tongue=minf(tongue,p.z)
		elif part==3:
			lower=maxf(lower,p.y-.0023*p.x*p.x)
		elif part==4:
			upper=minf(upper,p.y-.0023*p.x*p.x)
			tip=minf(tip,p.z)
	var isolated := true
	for j in range(0,ids.size(),3):
		var x := tones[ids[j]].b
		var y := tones[ids[j+1]].b
		var z := tones[ids[j+2]].b
		if minf(x,minf(y,z))<.16 and (x!=y or x!=z):
			isolated=false
			break
	var expected := [104,90,90,120,120] if small else [200,216,216,432,432]
	check(counts==expected,label+" tongue, two gum arcs and both rows of crowns")
	check(isolated and mesh.get_surface_count()==1,label+" no triangles across material boundaries")
	check(visible and stationary,label+" forward normals and no eyelid travel")
	check(behind and seam+3.<tip and tip+4.<tongue,label+" lip, incisor, tongue depth order")
	check(upper-lower>.24 and upper-lower<.98,label+" clearance between cutting edges")


func _run() -> void:
	guard.begin("Mouth89")
	for style in 5:
		for small in [false,true]:
			var mesh := Portrait.Carving.new().build(Figure.SECTIONS.Head,style,small,style==1)
			_inspect(mesh,small,("street " if small else "detail ")+str(style))
	var raised := false
	var shut := false
	for i in 560:
		var pose := Play.lips("way_0_1",i*.01)
		raised=raised or (pose.w>.35 and pose.x<.2)
		shut=shut or pose.x>.55
	check(raised and shut,"recorded line drives both tongue elevation and closure")
	guard.end("Mouth89")
	guard.finish(passed,failed)
