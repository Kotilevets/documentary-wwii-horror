extends Node3D
## Inspect the actual close root pairs inserted before the longer moving locks.
const Hair := preload("res://src/rendering/hair84.gd")
const Portrait := preload("res://src/rendering/portrait.gd")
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


func _roots(style: int, fine: bool) -> void:
	var model := Hair.new()
	model._phase96 = 1.24
	model._grow(style,Color(.18,.13,.084),fine,false)
	var samples := 5 if fine else 4
	var roots := 0
	var left := 0
	var right := 0
	var last := model._points.size()-2*samples
	var safe := true
	# These fibres can be distinguished from the longer mobile ribbons
	# by their chart, pair of columns and immobile tips.
	for k in last+1:
		var uv := model._uv[k]
		if uv.y>.00001 or uv.x<17. or uv.x>=25. or fposmod(uv.x,1.)>.01:
			continue
		var tip := k+2*samples-2
		if model._uv[tip].y<.799 or model._paint[tip].a>.888:
			continue
		roots+=1
		var start := model._points[k].distance_to(model._points[k+1])
		var width := model._points[tip].distance_to(model._points[tip+1])
		safe = safe and start>.00064 and start<.00151 and width<.17*start and width>.00003
		var point := model._points[tip]
		left+=int(point.x<-.062)
		right+=int(point.x>.062)
		for j in 2*samples:
			var id := k+j
			safe = safe and model._paint[id].a<.888 and model._points[id].is_finite()
			safe = safe and model._normals[id].is_normalized()
			safe = safe and floori(model._uv[id].x)==floori(uv.x)
	var name96 := "%s fine=%s, %d roots "%[Hair.Style.keys()[style],fine,roots]
	check(roots==(54 if fine else 22) and left>=2 and right>=2,name96+"forehead and temples")
	check(safe,name96+"submillimetre tips, finite normals and fixed rows")
	check(model._root(-PI,.0).distance_to(model._root(PI,.0))<.001,name96+"nape closure")


func _profiles() -> void:
	var dye := Color(.163,.093,.041)
	var head := Node3D.new()
	add_child(head)
	var face := MeshInstance3D.new()
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://src/rendering/shaders/enemy_body.gdshader")
	face.material_override = skin
	head.add_child(face)
	Portrait.bind_skin(skin,Portrait.Cast.GIRL,"dunya")
	var first := Hair.new().stage(head,Hair.Style.SCARF,dye,true)
	Portrait.bind_skin(skin,Portrait.Cast.GIRL,"nyura")
	var other := Hair.new().stage(head,Hair.Style.SCARF,dye,true)
	Portrait.bind_skin(skin,Portrait.Cast.GIRL,"dunya")
	var repeat := Hair.new().stage(head,Hair.Style.SCARF,dye,true)
	check(first.mesh==repeat.mesh and first.mesh!=other.mesh,"one hair mesh per profile, repeatable on return")
	var a: PackedVector3Array = first.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = other.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var delta := .0
	for k in 88:
		delta=maxf(delta,a[k].distance_to(b[k]))
	check(delta>.0007 and delta<.009,"subtle difference between the two headscarves")
	Portrait.bind_skin(skin,Portrait.Cast.GIRL,"lida")
	var reference := Hair._head_seed96(head)
	Portrait.bind_skin(skin,Portrait.Cast.ELDER,"lida")
	check(reference!=0 and Hair._head_seed96(head)==reference,"strand phase survives a time jump")
	head.free()


func _run() -> void:
	guard.begin("Hairline96")
	for style in Hair.Style.values():
		for fine in [false,true]:
			_roots(style,fine)
	_profiles()
	guard.end("Hairline96")
	guard.finish(passed,failed)
