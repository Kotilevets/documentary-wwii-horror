extends Node3D
## Off-camera radiance must reach the eyes through the scene capture alone.
## Run with a real renderer, e.g. --resolution 1280x720 --fixed-fps 30.
## Optionally set CHECK90 to a directory for lossless frame comparisons.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Father := preload("res://src/rendering/fishing_father.gd")
const RED := Color(1.,.04,.04)
const BLUE := Color(.04,.04,1.)
const MANAGER := &"_cornea_director90"
const DISTANCE := .95

@onready var guard = $RunGuard
var passed := 0
var failed := 0
var camera: Camera3D
var head: MeshInstance3D
var skin: ShaderMaterial
var panel: StandardMaterial3D
var output := ""


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _compose() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.18,.18,.18)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .83
	camera = Camera3D.new()
	camera.position = Vector3(0,.02635,-DISTANCE)
	camera.rotation.y = PI
	camera.fov = 7.8
	camera.environment = env
	add_child(camera)
	camera.make_current()

	# The panel is behind the observer, with no emission, bounce or shadows.
	# Its colour cannot change the forward image by diffuse illumination.
	panel = StandardMaterial3D.new()
	panel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	panel.cull_mode = BaseMaterial3D.CULL_DISABLED
	panel.albedo_color = RED
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.2,2.4)
	screen.mesh = quad
	screen.material_override = panel
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	screen.position = Vector3(0,.02635,-1.5)
	add_child(screen)
	check(camera.is_position_behind(screen.global_position),"panel is behind the viewer")

	# Use the shipped geometry and fishing close-up shader, frozen at rest.
	skin = ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = Father.FACE
	Portrait.bind_skin(skin,Portrait.Cast.FATHER)
	head = MeshInstance3D.new()
	head.mesh = Portrait.make(Shape.SECTIONS.Head,0)
	head.material_override = skin
	add_child(head)
	Portrait.Cornea.track(head,skin)


func _settle() -> void:
	var elapsed := .0
	var frames := 0
	while frames<12 or elapsed<.39:
		await get_tree().process_frame
		frames+=1
		elapsed+=get_process_delta_time()
		if frames>=180:
			break
	await RenderingServer.frame_post_draw


func _sample(colour: Color, lid: float, key: String) -> Image:
	panel.albedo_color = colour
	skin.set_shader_parameter(&"blink",lid)
	await _settle()
	var frame := get_viewport().get_texture().get_image()
	if not output.is_empty():
		check(frame.save_png(output.path_join(key+".png"))==OK,"saved "+key)
	return frame


# Reference points in metres. The fishing shader brings the two orbits
# 4.2 mm closer to the midline. Convert using the actual frame height
# rather than the design resolution (stretch and editor embedding).
func _response(red: Image, blue: Image, side: float, cheek: bool) -> float:
	var size := Vector2(red.get_size())
	var scale_px := .5*size.y/((DISTANCE-.1)*tan(.5*deg_to_rad(camera.fov)))
	var centre := .5*size+Vector2(.03645*side,.021 if cheek else 0.)*scale_px
	var extent := Vector2(.011,.0056)*scale_px
	var rect := Rect2i(Rect2(centre-extent,2.*extent)).intersection(Rect2i(Vector2i.ZERO,red.get_size()))
	var sum := .0
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var diff := red.get_pixel(x,y)-blue.get_pixel(x,y)
			sum+=diff.r-diff.b
	return sum/maxi(1,rect.get_area())


func _run() -> void:
	if DisplayServer.get_name()=="headless":
		print("SKIP reflection readback requires a display and rendered frames")
		guard.finish(0,0)
		return
	guard.begin("Reflection90")
	var quality := GameState.graphics_quality()
	GameState.settings["graphics_quality"] = 2
	output=OS.get_environment("CHECK90")
	if not output.is_empty():
		check(DirAccess.make_dir_recursive_absolute(output)==OK,"frame directory")
	_compose()
	var red := await _sample(RED,.0,"open_red")
	var director = get_viewport().get_meta(MANAGER) if get_viewport().has_meta(MANAGER) else null
	var gain = skin.get_shader_parameter(&"world_gain90")
	check(gain!=null and float(gain)>.0 and skin.get_shader_parameter(&"world_film90") is Texture2D,
			"scene texture active on the face")
	check(is_instance_valid(director),"local viewport tracks the face")
	if is_instance_valid(director):
		var before := int(director.captures)
		get_tree().paused=true
		panel.albedo_color = BLUE
		await _settle()
		get_tree().paused=false
		check(before>0 and before==int(director.captures),"pause freezes the capture")
	var blue := await _sample(BLUE,.0,"open_blue")
	var partial_blue := await _sample(BLUE,.55,"half_blue")
	var partial_red := await _sample(RED,.55,"half_red")
	var shut_red := await _sample(RED,1.,"closed_red")
	var shut_blue := await _sample(BLUE,1.,"closed_blue")
	for side: float in [-1.,1.]:
		var eye := _response(red,blue,side,false)
		var cheek := absf(_response(red,blue,side,true))
		var partial := _response(partial_red,partial_blue,side,false)
		var shut := absf(_response(shut_red,shut_blue,side,false))
		var label := "left" if side<.0 else "right"
		print("REFLECTION ",label," R-B ",eye," partial ",partial," closed ",shut," skin ",cheek)
		check(eye>.001 and eye>5.*cheek,label+" eye tracks the off-camera panel independently of skin")
		check(partial>=-.0002 and partial<eye*.95,label+" partial lid covers part of the reflection")
		check(shut<.0002+.035*eye,label+" no scene colour through a closed lid")
	head.queue_free()
	for i in 5:
		await get_tree().process_frame
	check(not is_instance_valid(head) and get_viewport().get_camera_3d()==camera,"unload keeps the main camera")
	check(not is_instance_valid(director) or director.get_child_count(true)==0,"unload releases capture buffers")
	gain=skin.get_shader_parameter(&"world_gain90")
	check(gain==null or is_zero_approx(float(gain)),"unload releases the reflection")
	GameState.settings["graphics_quality"] = quality
	guard.end("Reflection90")
	guard.finish(passed,failed)
