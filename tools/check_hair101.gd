extends Node3D
## Check the two banks of the part, free tips and the separate silver pass.
const Hair := preload("res://src/rendering/hair84.gd")
const Mirror := preload("res://src/props/looking_glass.gd")
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _geometry(style: int, fine: bool, street: bool) -> void:
	var hair := Hair.new()
	hair._phase96 = 1.212 if street else 55.73
	hair._grow(style,Color(.23,.14,.061),fine,street)
	var label := "%s fine=%s street=%s "%[Hair.Style.keys()[style],fine,street]
	var valid := true
	var fibres := 0
	var rows := 0
	for i in hair._uv.size():
		var st := hair._uv[i]
		if st.x<.77 or st.x>=.9: continue
		rows+=1
		if not is_zero_approx(st.y): continue
		if i>0 and is_zero_approx(hair._uv[i-1].y): continue
		fibres+=1
		var axis := hair._points[i+1]-hair._points[i]
		var width := axis.length()
		valid = valid and width>.00024 and width<.00053
		for j in 7:
			var at := i+j*2
			var edge := hair._points[at+1]-hair._points[at]
			valid = valid and hair._points[at].is_finite() and edge.dot(axis)>.0
			valid = valid and hair._normals[at].is_normalized() and hair._paint[at].a==hair._paint[at+1].a
			valid = valid and edge.length()<=width*1.001
			axis = edge
		valid = valid and axis.length()<.14*width and axis.length()>.00002
	var expected := 48 if fine and style in [Hair.Style.BOY,Hair.Style.BONNET] else 0
	check(valid and fibres==expected and rows==14*expected,label+"taper and orientation %d"%fibres)
	if not hair._short and not hair._wrap:
		var delta := 0.
		for i in 10:
			var u := .22+i*.043
			var a := hair._split
			var left := hair._root(a-.093,u)
			var right := hair._root(a+.093,u)
			var part := hair._root(a,u)
			var valley := (left+right)*.5-part
			delta+=valley.dot(hair._outward(part))
		check(delta>12.,label+"parting relief %.2f mm"%(delta*.1))


func _mirror() -> void:
	var model := Mirror.new()
	model._head = MeshInstance3D.new()
	model._hair()
	var locks := model._head.get_node("Locks") as MeshInstance3D
	var silver := locks.material_override as ShaderMaterial
	check(locks.mesh.get_surface_count()==1 and silver.get_shader_parameter("fibres93")==Hair.FIBRES,"mirror atlas and single surface")
	var other := Hair.new().stage(model._head,Hair.Style.BOY,Color(.118,.118,.118),GameState.graphics_quality()>0)
	check(other.material_override!=silver,"silver confined to mirror")
	other.free()
	if DisplayServer.get_name()!="headless":
		var view := SubViewport.new()
		view.size = Vector2i(192,192)
		view.world_3d = World3D.new()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK
		view.world_3d.environment = env
		var camera := Camera3D.new()
		view.add_child(camera)
		camera.near = .01
		camera.far = 3.
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = .277
		camera.position = Vector3(.0,.064,-.5)
		camera.look_at(Vector3(0,.064,.0),Vector3.UP)
		view.add_child(model._head)
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var pixels := view.get_texture().get_image()
		var lit := 0
		var tint := 0
		for y in pixels.get_height():
			for x in pixels.get_width():
				var c := pixels.get_pixel(x,y)
				lit+=int(c.r>.018)
				tint+=int(absf(c.r-c.g)+absf(c.r-c.b)>.015)
		check(lit>2000 and tint==0,"GPU mirror locks %d pixels, %d tinted"%[lit,tint])
		view.free()
	else:
		model._head.free()
	model.free()


func _run() -> void:
	guard.begin("Hair101")
	for style in Hair.Style.values():
		for street in [false,true]:
			for fine in [false,true]:
				_geometry(style,fine,street)
		await get_tree().process_frame
	await _mirror()
	guard.end("Hair101")
	guard.finish(passed,failed)
