extends Node3D
## Validate actual imported maps, both resolutions of the mesh, and the
## rest-space data reaching the single-draw crowd shader.
const Portrait := preload("res://src/rendering/portrait.gd")
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
const Street := preload("res://src/rendering/street_portrait.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passes += int(ok)
	failures += int(not ok)


class Capture:
	var count := 0
	var surface := SurfaceTool.new()
	var lid_motion87 := Vector2.ZERO
	var ink := PackedColorArray()

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func point(at: Vector3,_normal: Vector3,_uv: Vector2,c: Color) -> void:
		ink.append(c)
		surface.add_vertex(at)
		count+=1


func _charts() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = Father.FACE
	var unique := {}
	for face in Portrait.Cast.size():
		var name91 := str(Portrait.Cast.keys()[face]).to_lower()
		Portrait.bind_skin(mat,face)
		for kind: String in ["colour","surface"]:
			var tex := mat.get_shader_parameter("head_"+kind+"91") as Texture2D
			var label := name91+" "+kind
			var suffix := "color" if kind=="colour" else "surface"
			check(tex!=null and tex.resource_path.ends_with("/"+name91+"_"+suffix+".png"),label+" binding")
			if not tex:
				continue
			var im := tex.get_image()
			check(im!=null and im.get_size()==Vector2i(1536,1152) and im.has_mipmaps(),label+" size and mip chain")
			if not im or im.get_width()!=1536:
				continue
			# A forced normal-map import renormalises RGB at a distance and
			# turns skin orange. Compare channel means over matching blocks.
			var mip_bytes := im.get_data().slice(im.get_mipmap_offset(3),im.get_mipmap_offset(4))
			var level := Image.create_from_data(192,144,false,im.get_format(),mip_bytes)
			var mean_error := 0.
			for i in 12:
				var x := 8+14*i
				var sample91 := im.get_region(Rect2i(x*8,640,8,8))
				sample91.resize(1,1,Image.INTERPOLATE_LANCZOS)
				var a91 := sample91.get_pixel(0,0)
				var b91 := level.get_pixel(x,80)
				mean_error+=absf(a91.r-b91.r)+absf(a91.g-b91.g)+absf(a91.b-b91.b)
			check(mean_error/36.<.055,label+" stable mip colours")
			var key := im.get_region(Rect2i(75,168,96,96)).get_data().hex_encode().sha256_text()
			check(not unique.has(key),label+" independent roots")
			unique[key] = true
			var seam := 0.
			var populated := true
			for i in 4:
				var low := 1.
				var high := 0.
				for y in range(804,1115,14):
					for x in range(i*384+42,i*384+339,12):
						var c := im.get_pixel(x,y)
						low=minf(low,c.g)
						high=maxf(high,c.g)
						populated=populated and c.a>.99 and (kind=="colour" or c.b>.24)
				populated=populated and high-low>.044
			for y in range(0,768,4):
				var a := im.get_pixel(0,y)
				var b := im.get_pixel(1535,y)
				seam+=absf(a.g-b.g)/192.
			check(populated and seam<.087,label+" ears, crown, pores and wrapped back seam")
	check(unique.size()==36,"all identities have two independent charts")


func _geometry() -> void:
	for detail in [false,true]:
		for style in 5:
			var capture := Capture.new()
			Street.mount(capture,style,1.,false,false,"teacher",detail)
			var arrays := Portrait.Carving.new().build(Figure.SECTIONS.Head,style,not detail).surface_get_arrays(0)
			var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var travel: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			var ears := Vector2i.ZERO
			var ok := capture.count==p.size()
			for i in p.size():
				var c := capture.ink[i]
				var b := floorf(255.*clampf(c.b,0.,1.))/255.
				if c.g>.64:
					ok=ok and is_equal_approx(c.b,.50196+travel[i].x/.016)
					continue
				var pinna := uv[i].x>.49
				if pinna:
					ears[int(p[i].x>0.)]+=1
				var z := (b-.875)/2.9 if pinna else (b-.37)*(.14/.37)
				ok=ok and pinna==(b>.75) and absf(z-p[i].z)<.0015
			var count92 := preload("res://src/rendering/pinna92.gd").vertex_count(not detail)
			check(ears==Vector2i(count92,count92) and ok,"depth, ears and lid travel %d detail %s"%[style,detail])


func _run() -> void:
	guard.begin("HeadMaps91")
	_charts()
	_geometry()
	guard.end("HeadMaps91")
	guard.finish(passes,failures)
