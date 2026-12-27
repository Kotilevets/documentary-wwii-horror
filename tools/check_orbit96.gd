extends Node3D
## Inspect the moving skin of both eyelids. The tear film has its own UVs,
## one vertex at each side of the waterline and a second copy for the skin.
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


func _orbit(c: RefCounted, side: int, n: int, street: bool, label: String) -> void:
	var p: PackedVector3Array = c._points
	var ink: PackedColorArray = c._tones
	var movement: PackedVector2Array = c._closure
	var first := -1
	for i in p.size():
		if ink[i].b>.65 and p[i].x*side>0.:
			first = i
			break
	var width := n+1
	if first < 9*width or first+20*width>p.size():
		check(false,label+" missing eye rings")
		return
	var top := first+10*width
	var biggest := .0
	for k in n:
		biggest = maxf(biggest,(p[first+k+1].x-p[first+k].x)*1000.)
	check(biggest>1. and biggest<(2.75 if street else 1.99),label+" max step %.3f mm"%biggest)
	# Remove the overall cant before comparing the two halves. Upper lid
	# peaks towards the nose, lower lid descends further at the temple.
	var rise := .5*(p[top+n].y+p[first+n].y-p[top].y-p[first].y)
	var count := side*roundi(.18*n)
	var inner := (n>>1)-count
	var outer := (n>>1)+count
	var tilt := rise*(p[first+outer].x-p[first+inner].x)/(p[first+n].x-p[first].x)
	var upper := (p[top+inner].y-p[top+outer].y+tilt)*1000.
	var lower := (p[first+inner].y-p[first+outer].y+tilt)*1000.
	check(upper>.47 and lower>.19 and upper<1.2 and lower<1.2,
			label+" nasal and temporal arches %.3f / %.3f mm"%[upper,lower])
	# Only Y changes in the face plane. Both projected triangle areas
	# are linear in blink, so a positive value at 0 and 1 covers all poses.
	var positive := INF
	var valid := true
	for start: int in [first-9*width,first+11*width]:
		for j in 8:
			for i in n:
				var at := start+j*width+i
				for closed in [0.,1.]:
					var v := PackedVector2Array()
					for k: int in [at,at+1,at+width,at+width+1]:
						var pos := p[k]
						v.append(Vector2(pos.x,pos.y+movement[k].x*closed)*1000.)
						valid = valid and c._normals[k].is_normalized()
					positive = minf(positive,(v[1]-v[0]).cross(v[2]-v[0]))
					positive = minf(positive,(v[3]-v[1]).cross(v[2]-v[1]))
	check(valid and positive>.057,label+" skin winding and normals %.4f mm²"%(positive*.5))
	var ends := true
	for k: int in [first,first+n]:
		var a := p[k]*1000.
		var b := movement[k]*1000.
		ends = ends and a.z+b.y-c._depth(a.x,a.y+b.x)>.48
	check(ends,label+" both closed tear corners meet beneath the skin")


func _run() -> void:
	guard.begin("Orbit96")
	for role in 5:
		for street in [true,false]:
			var c := Portrait.Carving.new()
			c.build(Shape.SECTIONS.Head,role,street)
			var n := Portrait.Carving.eye_steps96(role,street)
			for side in [-1,1]:
				_orbit(c,side,n,street,"%s role %d side %d"%["far" if street else "near",role,side])
			await get_tree().process_frame
	guard.end("Orbit96")
	guard.finish(passed,failed)
