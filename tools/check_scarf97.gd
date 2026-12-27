extends Node3D
## Compare the actual triangle panels and binding to the convex hair volume.
const Hair := preload("res://src/rendering/hair84.gd")
const Cloth := preload("res://src/rendering/cloth83.gd")
const Mother := preload("res://src/rendering/camp_mother.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


class Pattern extends RefCounted:
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	var fine := true
	var count := 0
	var cloth_tag := .0
	var surface: RefCounted:
		get: return self

	func point(at: Vector3,_normal: Vector3,_uv: Vector2,_tone: Color) -> void:
		points.append(at)
		count+=1

	func add_index(i: int) -> void:
		indices.append(i)

	func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,_tone: Color) -> void:
		points.append_array(PackedVector3Array([a,b,c,d]))
		for i: int in [0,1,2,0,2,3]:
			indices.append(count+i)
		count+=4

	func egg(_at,_size,_tone,_angles,_n) -> void:
		# The knot is below the chin and outside the fixed hood.
		pass


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _volume(h: Hair, street: bool, label: String) -> void:
	var tilt := Hair.TILT97.x if street else Hair.TILT97.y
	var gap := INF
	var mobile := 0
	var brow := 0
	for i in h._points.size():
		var p := h._points[i]*1000.
		var y := p.y+12.
		var r := Vector2(p.x,y*(.84 if y>=0. else 1.3)).length()
		var weight := clampf((h._paint[i].a8-226.)/11.,.0,1.)
		var travel := 4.5*weight
		mobile+=int(weight>0.)
		brow+=int(p.z< -99. and p.y>51. and absf(p.x)<43.)
		gap=minf(gap,minf(Hair.BACK97-p.z,p.y-Hair.BASE97)-travel)
		for cone: Vector2 in (Hair.STREET97 if street else Hair.STAGE97):
			var slope := absf(cone.y)
			var bound := Vector2(1.3+tilt*slope,slope).length()
			gap=minf(gap,(cone.x+cone.y*(p.z+tilt*y)-r)/bound-travel)
	check(gap>.09,label+" hair inside, reserve %.3f mm"%gap)
	check(mobile>10 and brow>10,label+" retains motion and front wave")


func _reserve(a: Vector3,b: Vector3,c: Vector3,street: bool,depth: int) -> float:
	var tilt := Hair.TILT97.x if street else Hair.TILT97.y
	var center := (a+b+c)/3.
	var k := .84 if center.y>=0. else 1.30
	var axis := Vector2(center.x,k*center.y).normalized()
	var best := maxf(minf(a.z,minf(b.z,c.z))-Hair.BACK97,Hair.BASE97+12.-maxf(a.y,maxf(b.y,c.y)))
	for cone: Vector2 in (Hair.STREET97 if street else Hair.STAGE97):
		var n := Vector3(axis.x,k*axis.y-tilt*cone.y,-cone.y)
		var dist := minf(n.dot(a),minf(n.dot(b),n.dot(c)))-cone.x
		best=maxf(best,dist/n.length())
	if best>.1 or depth==0:
		return best
	# Large low-detail triangles can span a change of support plane.
	# Prove separation on all four subtriangles in that case.
	var ab := (a+b)*.5
	var bc := (b+c)*.5
	var ca := (c+a)*.5
	return minf(minf(_reserve(a,ab,ca,street,depth-1),_reserve(b,bc,ab,street,depth-1)),
		minf(_reserve(c,ca,bc,street,depth-1),_reserve(ab,bc,ca,street,depth-1)))


func _panels(points: PackedVector3Array, indices: PackedInt32Array, street: bool, label: String) -> void:
	var gap := INF
	for i in range(0,indices.size(),3):
		var a := points[indices[i]]*1000.+Vector3.UP*12.
		var b := points[indices[i+1]]*1000.+Vector3.UP*12.
		var c := points[indices[i+2]]*1000.+Vector3.UP*12.
		# A supporting plane chosen at the barycentre must separate all
		# three vertices. The same plane then separates their interior.
		gap=minf(gap,_reserve(a,b,c,street,4))
	check(indices.size()>1500 and gap>0.,label+" fabric outside, reserve %.3f mm"%gap)


func _run() -> void:
	guard.begin("Scarf97")
	for fine: bool in [true,false]:
		for street: bool in [true,false]:
			var label := ("walk" if street else "stage")+" fine="+str(fine)
			for phase: float in [0.,1.24,2.77,42.82,145.9]:
				var h := Hair.new()
				h._phase96=phase
				h._grow(Hair.Style.SCARF,Color.WHITE,fine,street)
				_volume(h,street,label+" phase="+str(phase))
			if street:
				for distant: bool in [false,true]:
					var pattern := Pattern.new()
					pattern.fine=fine
					Cloth.scarf_front(pattern,Color.WHITE,1.,distant)
					_panels(pattern.points,pattern.indices,street,label+" distant="+str(distant))
			else:
				var actor := Mother.new()
				add_child(actor)
				actor.build(2 if fine else 0)
				var shawl := actor._head.get_child(-1) as MeshInstance3D
				var data := shawl.mesh.surface_get_arrays(0)
				_panels(data[Mesh.ARRAY_VERTEX],data[Mesh.ARRAY_INDEX],street,label)
				actor.free()
			await get_tree().process_frame
	guard.end("Scarf97")
	guard.finish(passed,failed)
