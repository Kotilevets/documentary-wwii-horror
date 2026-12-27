extends Node3D
## Orthographic supports in mm, measured on the indexed skin before posing.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Street := preload("res://src/rendering/street_portrait.gd")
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


class Capture:
	var count := 0
	var surface := SurfaceTool.new()
	var lid_motion87 := Vector2.ZERO
	var points := PackedVector3Array()

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func point(p: Vector3,_n: Vector3,_uv: Vector2,_ink: Color) -> void:
		points.append(p)
		surface.add_vertex(p)
		count+=1


# Project one side of the silhouette, excluding all extra geometry.
func _profile(points: PackedVector3Array, rows: Array, steps: int, angle: float) -> Dictionary:
	var axis := Vector3(cos(angle),0.,-sin(angle))*1000.
	var support := {}
	for j in rows.size():
		var extent := -INF
		for i in steps:
			extent=maxf(extent,axis.dot(points[j*steps+i]))
		support[snappedf(rows[j][0]*1000.,.01)]=extent
	return support


func _measure(style: int, street: bool) -> void:
	var c := Portrait.Carving.new()
	var mesh := c.build(Shape.SECTIONS.Head,style,street)
	var n := 56 if street else 128
	var label := "%d %s "%[style,"street" if street else "near"]
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rows := c._profile
	var width := _profile(points,rows,n,0.)
	var jaw := float(width[-59.])-lerpf(width[-85.],width[-31.],26./54.)
	check(jaw>3. and jaw<11.,label+"mandible arc %.2f mm"%jaw)
	var peak := .0
	var normal := .0
	for j in range(1,rows.size()-1):
		var y := 1000.*float(rows[j][0])
		if y< -85. or y> -22.: continue
		var b := float(width[snappedf(y,.01)])
		var a := float(width[snappedf(rows[j-1][0]*1000.,.01)])
		var d := float(width[snappedf(rows[j+1][0]*1000.,.01)])
		var u := Vector2(b-a,y-rows[j-1][0]*1000.)
		var v := Vector2(d-b,rows[j+1][0]*1000.-y)
		peak=maxf(peak,absf(u.angle_to(v)))
		for i in n:
			var k := j*n+i
			var p := points[k]
			if p.z< -.065 or p.z>.032: continue
			normal=maxf(normal,c._normals[k].angle_to(c._normals[k+n]))
	check(peak<.35,label+"peak change of outline %.3f rad"%peak)
	check(normal<.56,label+"angle of ramus, max normal change %.3f rad"%normal)
	var crown := _profile(points,rows,n,-PI*.5)
	check(crown[31.]>118. and crown[79.]>crown[93.] and crown[93.]>crown[106.] and
			crown[106.]>crown[115.],label+"occiput %.2f mm, receding parietal curve"%crown[31.])
	var capture := Capture.new()
	var role: String = ["boy","neighbour","grandma","girl","teacher"][style]
	Street.mount(capture,style,1.,role in ["girl","boy"],role=="grandma",role,not street)
	for side: float in [-1.,1.]:
		var alpha := deg_to_rad(51.)
		var contour := _profile(capture.points,rows,n,alpha if side>0. else PI-alpha)
		var rise := float(contour[-4.])-lerpf(contour[-31.],contour[27.],27./58.)
		check(rise>1. and rise<7.,label+role+" %.0f malar height relative to chord %.2f mm"%[side,rise])


func _run() -> void:
	guard.begin("Cranium99")
	for style in 5:
		for street in [true,false]:
			_measure(style,street)
			await get_tree().process_frame
	guard.end("Cranium99")
	guard.finish(passed,failed)
