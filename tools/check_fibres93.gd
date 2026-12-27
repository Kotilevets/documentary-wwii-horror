extends Node3D
## Validate the actual generated meshes and the imported fibre atlas.
const Hair := preload("res://src/rendering/hair84.gd")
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


func _run() -> void:
	var atlas: Image = Hair.FIBRES.get_image()
	check(atlas != null and atlas.get_size()==Vector2i(2048,2048) and atlas.has_mipmaps(),"imported linear atlas with mipmaps")
	if atlas.is_compressed():
		atlas.decompress()
	var previous := 1.
	for row in 4:
		var count := 0
		var slopes := 0
		for col in 8:
			for y in range(84,340,8):
				for x in range(8,248,4):
					var c := atlas.get_pixel(256*col+x,512*row+y)
					count += int(c.b>.28)
					slopes += int(absf(c.g-.5*c.b)>.09)
		var ratio := float(count)/(8.*32.*60.)
		check(ratio>.05 and ratio<previous and slopes>80,"density %d = %.3f, transverse highlights" % [row,ratio])
		previous = ratio
	var head := Node3D.new()
	add_child(head)
	var seen := {}
	for style in Hair.Style.values():
		for fine in [false,true]:
			var item := Hair.new().stage(head,style,Color(.18,.13,.084),fine)
			var mat := item.material_override as ShaderMaterial
			var data := item.mesh.surface_get_arrays(0)
			var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var pigment: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var roots := 0
			var tips := 0
			var shell := 0
			var safe := true
			for i in uv.size():
				var p := uv[i]
				safe = safe and points[i].is_finite() and absf(normals[i].length_squared()-1.)<.003
				if p.x<-.6:
					shell += 1
					safe = safe and p.y>=0. and p.y<.17 and pigment[i].a<.89
				if p.x<.9: continue
				var slot := floori(p.x)-1
				seen[slot] = true
				safe = safe and slot>=0 and slot<32 and p.y>=0. and p.y<.801
				if p.y<.001:
					roots += 1
					safe = safe and pigment[i].a<.89
				tips += int(p.y>.799)
			var label := "%s, fine %s " % [Hair.Style.keys()[style],fine]
			check(safe and shell>200 and roots==tips and roots>12,label+"unit normals, UVs and pinned roots")
			check(mat.get_shader_parameter(&"fibres93")==Hair.FIBRES,label+"atlas bound")
			item.free()
	guard.begin("atlas")
	check(seen.size()==32,"all 32 fibre groups in use")
	head.free()
	guard.finish(passed,failed)
