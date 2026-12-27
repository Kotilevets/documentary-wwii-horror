extends Node3D
## Use actual compressed mesh buffers after both portrait builders. The
## moving tear edge must follow the lid, independent of the iris texture.
const Face := preload("res://src/rendering/portrait.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Walker := preload("res://src/rendering/neighbours77.gd")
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


func _validate(arrays: Array, street: bool, label: String) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var coord: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var travel: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var ink: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var meridians := {}
	var edges := {}
	var encoded := true
	for i in vertices.size():
		if street and ink[i].a>=.65:
			continue
		var m := ink[i].g if street else ink[i].b
		if absf(m-.367)<.005 and travel[i]!=Vector2.ZERO:
			edges[vertices[i]]=travel[i]
		if m<.65:
			continue
		var code := m*255.
		var ring := roundi((code-194.)/3.)
		encoded = encoded and ring>=0 and ring<=10 and absf(194.+ring*3.-code)<.01
		var x := Vector2i(signi(int(vertices[i].x*10000.)),roundi(coord[i].x*(1000. if street else 1000000.)))
		if not meridians.has(x):
			meridians[x]={}
		encoded = encoded and not meridians[x].has(ring)
		meridians[x][ring]=i
	var complete := meridians.size()>=22
	var attached := true
	var ordered := true
	var peak := .0
	var wedge := .0
	var min_wedge := INF
	for col: Dictionary in meridians.values():
		for j in 11:
			complete = complete and col.has(j)
		if not complete:
			break
		for j in [0,10]:
			var i: int = col[j]
			attached = attached and edges.has(vertices[i]) and edges.get(vertices[i])==travel[i]
		var a: Vector3 = vertices[col[0]]
		var b: Vector3 = vertices[col[1]]
		var c: Vector3 = vertices[col[2]]
		# Independent of the half-width and the side. The convex contour
		# flattens under the sweeping upper lid, leaving no wet silhouette.
		var depth := ((a.z+c.z)*.5-b.z)*1000.
		wedge = maxf(wedge,depth)
		if absf(coord[col[0]].x)<(3.8 if street else .0038):
			min_wedge = minf(min_wedge,depth)
		for j in range(1,11):
			var i: int = col[j]
			var above := vertices[i].y-vertices[col[j-1]].y
			var shift := travel[i].x-travel[col[j-1]].x
			ordered = ordered and above>0. and above+.55*shift>0.
			var seam := Vector2(a.y,a.z)+travel[col[0]]
			var closed := Vector2(vertices[i].y,vertices[i].z)+travel[i]
			peak=maxf(peak,Vector3(vertices[i].x-a.x,seam.x-closed.x,seam.y-closed.y).length()*1000.)
	check(complete and encoded,label+" eleven wet rows per meridian")
	check(complete and attached,label+" wet edge remains welded to the lid")
	check(complete and ordered,label+" no inversion during blink")
	check(complete and peak<.04,label+" rim vanishes at closure")
	print("MENISCUS ",label," central minimum ",min_wedge," mm, peak ",wedge," mm, closed ",peak," mm")
	check(complete and is_finite(min_wedge) and min_wedge>.043 and wedge>.064 and wedge<.14,label+" lower meniscus relief")


func _run() -> void:
	guard.begin("Tear89")
	for style in 5:
		for coarse in [false,true]:
			var mesh := Face.Carving.new().build(Figure.SECTIONS.Head,style,coarse)
			_validate(mesh.surface_get_arrays(0),false,"style %d low %s"%[style,coarse])
	for role in ["boy","girl","grandma","mother","teacher","guard","father","neighbour"]:
		var actor := Walker.new()
		add_child(actor)
		actor.build(role,1)
		_validate(actor._actor.piece.mesh.surface_get_arrays(0),true,role)
		actor.free()
	for i in 12:
		await get_tree().process_frame
	guard.end("Tear89")
	guard.finish(passed,failed)
