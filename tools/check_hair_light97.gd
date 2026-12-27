extends Node3D
## Capture the actual hair material in an isolated viewport. A zero-light
## pass catches any highlight still painted in camera coordinates.
const Hair := preload("res://src/rendering/hair84.gd")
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


func _read(view: SubViewport) -> PackedFloat32Array:
	for frame in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var pixels := view.get_texture().get_image()
	var values := PackedFloat32Array()
	for y in range(0,pixels.get_height(),2):
		for x in range(0,pixels.get_width(),2):
			values.append(pixels.get_pixel(x,y).get_luminance())
	return values


func _probe() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(192,192)
	view.world_3d = World3D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	view.world_3d.environment = env
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.near = .01
	camera.far = 3.
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .222
	camera.position = Vector3(.01,.162,-.53)
	camera.look_at(Vector3(0,.068,.0),Vector3.UP)
	var lamp := DirectionalLight3D.new()
	view.add_child(lamp)
	var skull := Node3D.new()
	view.add_child(skull)
	for style: int in [Hair.Style.PINNED,Hair.Style.SCARF,Hair.Style.SILVER]:
		var grey := style==Hair.Style.SILVER
		var locks := Hair.new().stage(skull,style,Color(.25,.22,.19) if grey else Color(.139,.063,.029),true)
		lamp.visible = false
		var dark := await _read(view)
		lamp.visible = true
		lamp.look_at(Vector3(-.84,-.59,.48),Vector3.UP)
		var left := await _read(view)
		lamp.look_at(Vector3(.84,-.59,.48),Vector3.UP)
		var right := await _read(view)
		var present := 0
		var shift := 0
		for i in left.size():
			present += int(maxf(left[i],right[i])>.08)
			shift += int(absf(right[i]-left[i])>.05)
		var who := str(Hair.Style.keys()[style])
		check(dark.size()==96*96 and dark.count(.0)>.995*dark.size(),who+" no emission in darkness")
		check(present>540 and shift>present*.2,who+" responds to both lamp positions %d/%d"%[shift,present])
		locks.free()
	view.free()


func _run() -> void:
	guard.begin("HairLight97")
	for style in Hair.Style.values():
		for high in [false,true]:
			var mesh := Hair.new().bake(style,Color(.18,.13,.084),high)
			var arrays := mesh.surface_get_arrays(0)
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var valid := uv.size()>0 and uv.size()==normals.size()
			for i in uv.size():
				valid = valid and uv[i].is_finite() and normals[i].is_finite() and normals[i].length_squared()>.99
			check(valid,"%s detail=%s finite fibre coordinates and normals"%[Hair.Style.keys()[style],high])
	if DisplayServer.get_name()!="headless":
		await _probe()
	else:
		print("GPU probe requires a rendering device")
	guard.end("HairLight97")
	guard.finish(passed,failed)
