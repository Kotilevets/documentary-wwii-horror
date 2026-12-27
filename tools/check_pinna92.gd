extends Node3D
## Validate the actual indexed shells and rest coordinates, including the
## hidden folds and the mirrored ear. Coordinates here are in millimetres.
const Portrait := preload("res://src/rendering/portrait.gd")
const Pinna := preload("res://src/rendering/pinna92.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _topology(c: RefCounted, label: String) -> void:
	var points: PackedVector3Array = c._points
	var ns: PackedVector3Array = c._normals
	var ids: PackedInt32Array = c._ids
	var edges := {}
	var directed := {}
	var least_area := INF
	var least_dot := INF
	var volume := 0.
	for i in range(0,ids.size(),3):
		var a := ids[i]
		var b := ids[i+1]
		var d := ids[i+2]
		var p := points[a]*1000.
		var q := points[b]*1000.
		var r := points[d]*1000.
		var axis := (r-p).cross(q-p)
		volume+=p.dot(axis)/6.
		least_area=minf(least_area,.5*axis.length())
		least_dot=minf(least_dot,axis.normalized().dot((ns[a]+ns[b]+ns[d]).normalized()))
		for edge: Vector2i in [Vector2i(a,b),Vector2i(b,d),Vector2i(d,a)]:
			var key := Vector2i(mini(edge.x,edge.y),maxi(edge.x,edge.y))
			edges[key]=edges.get(key,0)+1
			directed[key]=directed.get(key,0)+signi(edge.x-edge.y)
	var watertight := true
	for key in edges:
		watertight=watertight and edges[key]==2 and directed[key]==0
	check(watertight and (points.size()-edges.size())*3+ids.size()==6,label+" sealed, consistent edges")
	check(least_area>.01 and least_dot>0. and volume>1000.,label+" min area %.3f, normal %.3f, volume %.0f"%[least_area,least_dot,volume])


func _probe(vertices: PackedVector3Array, x: float, y: float) -> float:
	var nearest := INF
	var depth := 0.
	for v in vertices:
		var distance := Vector2(v.x-x,v.y-y).length_squared()
		if distance<nearest:
			nearest=distance
			depth=v.z
	return depth


func _anatomy(c: RefCounted, side: float, street: bool, label: String) -> void:
	var chart := true
	var front := PackedVector3Array()
	var shape: Vector4 = Pinna.FORM[c._role]
	shape.x+=side*.29
	shape.y-=side*.009
	var max_x := 0.
	var min_x := INF
	var min_y := INF
	var max_y := -INF
	var lobe := INF
	var bound := (11*24 if street else 22*48)
	for i in c._points.size():
		var p: Vector3 = c._points[i]*1000.
		var uv: Vector2 = c._uv[i]
		var normal: Vector3 = c._normals[i]
		var local := Vector2(side*p.x-94.2,p.z+4.)
		var h := (p.y-3.3)/32.5
		var u := local.dot(Vector2(.56,.8285))
		var x := (u-5.7*h)/(15.8+3.5*h)
		var d := local.dot(Vector2(.8285,-.56))+.194*u
		if i<bound:
			# Probe the anatomical chart. On a narrow ear the same atlas
			# coordinate can otherwise land beyond the crest of the helix.
			var vh := (p.y-3.3)/shape.x
			var width := shape.y*(15.8+3.5*vh)
			var vx := (u-5.7*vh)/width
			var notch := exp(-pow(absf((vh+.38)/.211),2.))*(1.-smoothstep(-.88,-.36,vx))
			front.append(Vector3(vx/(1.-.104*notch),vh,d))
		max_x=maxf(max_x,p.x*side)
		min_x=minf(min_x,p.x*side)
		min_y=minf(min_y,p.y)
		max_y=maxf(max_y,p.y)
		lobe=minf(lobe,p.distance_to(Vector3(98.*side,-29.,-11.)))
		chart=chart and absf(x)<1.09 and absf(h)<1.09 and uv==Pinna.PIN
		chart=chart and absf(p.z)<39. and c._closure[i]==Vector2.ZERO and normal.is_normalized()
	check(chart and c._points.size()==Pinna.vertex_count(street),label+" map, normals and packed depth")
	check(max_x>107. and max_x<118. and min_x<91. and max_y-min_y>60. and lobe<5.,label+" insertion and lobe %.2f"%lobe)
	var canal := _probe(front,-.24,-.16)
	var tragus := _probe(front,-.555,-.135)
	var anti := _probe(front,.065,-.39)
	var roll := _probe(front,.82,.345)-_probe(front,.68,.26)
	var ridge := _probe(front,.48,.06)-_probe(front,.13,-.08)
	check(minf(tragus,anti)-canal>3. and roll>2. and ridge>2.,label+" canal %.1f, tragus %.1f, antitragus %.1f, helix %.1f, ridge %.1f"%[canal,tragus,anti,roll,ridge])
	if not street:
		var fossa := _probe(front,.03,.43)
		var upper := _probe(front,.112,.55)-fossa
		var lower := _probe(front,-.101,.275)-fossa
		check(minf(upper,lower)>.7,label+" fork %.1f and %.1f"%[upper,lower])


func _run() -> void:
	guard.begin("Pinna92")
	for street in [true,false]:
		for style in 5:
			for side in [-1,1]:
				var c := Portrait.Carving.new()
				c._role=style
				Pinna.build(c,float(side),street)
				var label := "%s %d side %d"%["far" if street else "near",style,side]
				_topology(c,label)
				_anatomy(c,side,street,label)
			var arrays := Portrait.Carving.new().build(Figure.SECTIONS.Head,style,street).surface_get_arrays(0)
			var ears := 0
			for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV]:
				if uv.x>.49:
					ears+=1
			check(ears==2*Pinna.vertex_count(street),"both ears mounted %d street %s"%[style,street])
			await get_tree().process_frame
	guard.end("Pinna92")
	guard.finish(passed,failed)
