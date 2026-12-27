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


# Locate the real recess in the mesh. Test both exposed and submerged
# margins instead of checking only the nominal section constants.
func _inspect(style: int, street: bool) -> void:
	var c := Portrait.Carving.new()
	var mesh := c.build(Figure.SECTIONS.Head,style,street)
	var cols := 31 if street else 43
	var mid := 15 if street else 21
	var row0 := 9 if street else 14
	var rows := 21 if street else 31
	var label := "%s %d "%["far" if street else "near",style]
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var begin := -1
	for k in points.size():
		if absf(tones[k].b-.176)<.004 and absf(points[k].x)<.00001 and absf(points[k].y+.042)<.00001:
			begin=k-row0*cols-mid
			break
	check(begin>0 and begin+rows*cols<points.size(),label+"indexed roll")
	if begin<0:
		return
	var z0 := c._depth(0.,-42.)
	var edge := INF
	var contact := true
	var order := true
	var max_turn := 0.
	var roll := Vector2.ZERO
	var joins := 0
	var mismatch := 0.
	var min_area := INF
	for j in rows:
		for i in cols:
			var k := begin+j*cols+i
			var p := points[k]*1000.
			var at := p.y-c._line89(p.x)
			var delta := p.z-c._depth(p.x,p.y)
			if i==0 or i==cols-1 or j==0 or j==rows-1:
				edge=minf(edge,delta)
			if absf(at)>5.1 and delta>-.64 and delta<.61:
				var skin := Vector3(c._depth(p.x+1.,p.y)-c._depth(p.x-1.,p.y),
					c._depth(p.x,p.y+1.)-c._depth(p.x,p.y-1.),-2.).normalized()
				mismatch=maxf(mismatch,skin.angle_to(normals[k]))
				joins+=1
			if i==mid:
				if absf(at)<.01:
					contact=contact and absf(p.z-z0-16.51)<.01
				elif at>0.:
					roll.x=maxf(roll.x,-delta)
				else:
					roll.y=maxf(roll.y,-delta)
			if j>0:
				order=order and p.y>points[k-cols].y*1000.
				if absf(at)>4. and absf(at)<12. and absf(p.x)<21.:
					max_turn=maxf(max_turn,normals[k].angle_to(normals[k-cols]))
			if j>0 and i>0:
				var a := p-points[k-1]*1000.
				var b := p-points[k-cols]*1000.
				min_area=minf(min_area,.5*a.cross(b).length())
			order=order and p.is_finite() and normals[k].is_normalized()
	check(order and min_area>.001,label+"ordered sections, min area %.4f mm²"%min_area)
	check(contact and minf(roll.x,roll.y)>2.8 and maxf(roll.x,roll.y)<4.,label+"contact depth and rolls "+str(roll))
	check(edge>.69,label+"perimeter submerged by %.3f mm"%edge)
	check(joins>=8 and mismatch<.012,label+"matched normals at %d junctions, max %.5f rad"%[joins,mismatch])
	check(max_turn<.58,label+"skin turn %.3f rad"%max_turn)


func _run() -> void:
	guard.begin("Lips93")
	for style in 5:
		for street in [true,false]:
			_inspect(style,street)
			await get_tree().process_frame
	guard.end("Lips93")
	guard.finish(passed,failed)
