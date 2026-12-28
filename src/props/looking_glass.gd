extends Node3D
## A small, tarnished mirror. The frustum passes exactly through the frame.
## Behind the silver is an isolated room with a portrait and static scenery:
## no rendering of the navigation scene, other players' cameras or patrols.
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Portrait := preload("res://src/rendering/portrait.gd")
const Hair := preload("res://src/rendering/hair84.gd")
const SIZE := Vector2(0.474, 0.632)
const TILE := Vector2i(336, 448)
var _glass: ShaderMaterial
var _face: ShaderMaterial
var _view: SubViewport
var _eye: Camera3D
var _head: MeshInstance3D
var _shoulders: Node3D
var _jumper: Node3D
var _dream := false
var _behind := Vector2.ZERO
var _boy: Player
var imprint := 0.0
var _watch := .0


static func hang(parent: Node3D, dream := false) -> void:
	var mirror = new()
	mirror.name = "LookingGlass"
	mirror.position = Vector3(-2.15, 1.37, 2.246 if dream else 8.246)
	mirror.rotation.y = PI
	mirror._dream = dream
	parent.add_child(mirror)


func _ready() -> void:
	_frame()
	Perception.suppression_changed.connect(_refresh)
	Perception.act_changed.connect(_refresh)
	GameState.settings_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = GameState.flag("scenery")
	if not visible or Perception.is_suppressed():
		_sleep()
	elif GameState.flag("reduce_motion") or Perception.illusion_factor <= 0.0:
		_still()


func _still() -> void:
	imprint = 0.0
	if _jumper:
		_jumper.transform = Transform3D.IDENTITY
		_neck103(false)
		_face.set_shader_parameter(&"mirror_air103",Vector2.ZERO)
	_glass.set_shader_parameter(&"print_amount", 0.0)
	if _face:
		_face.set_shader_parameter(&"living88", Vector4.ZERO)
		_face.set_shader_parameter(&"blink100", .0)
		Hair.move_locks(_head,_watch,true)
		_face.set_shader_parameter(&"fear", 0.0)


func _sleep() -> void:
	if _view != null:
		_glass.set_shader_parameter(&"has_image", false)
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_still()


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var boy := Stealth.player as Player
	if not is_visible_in_tree() or not is_instance_valid(boy) or camera != boy.camera \
			or boy.is_input_locked() or boy.is_hidden or boy.archive_ui.is_open or Perception.is_suppressed():
		if _boy != null:
			_sleep()
			_boy = null
		return
	var pos := to_local(camera.get_camera_transform().origin)
	if pos.z < 0.06 or pos.z > 4.65 or absf(pos.x) > 4.98 or not _in_view(camera):
		if _boy != null:
			_sleep()
			_boy = null
		return
	if _view == null:
		_mount()
	var waking := _view.render_target_update_mode == SubViewport.UPDATE_DISABLED
	if waking:
		_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_glass.set_shader_parameter(&"has_image", true)
	_boy = boy
	_eye.position = pos
	_eye.set_frustum(SIZE.y, -Vector2(pos.x, pos.y), pos.z, pos.z + 7.0)
	var k: float = boy.unease.strength
	if GameState.flag("reduce_motion") or Perception.in_safe_zone() or Perception.sepia > 0.0:
		k = 0.0
	var at := Vector2(pos.x, pos.y)
	if waking or k < 0.001 or at.distance_to(_behind) > 0.52:
		_behind = at
	else:
		_behind = _behind.lerp(at, 1.0 - exp(-delta * lerpf(28.0, 3.1, k)))
	var seen := at.lerp(_behind, smoothstep(0.12, 0.82, k))
	_shoulders.position = Vector3(seen.x, seen.y - 0.023, -pos.z - 0.082)
	var look := global_basis.inverse() * -camera.global_basis.z
	var turn := smoothstep(0.25, 0.91, k)
	var face_angle := clampf(atan2(look.x, -look.z), -1.32, 1.32)
	_shoulders.rotation.y = face_angle * 0.55
	_head.rotation = Vector3(-clampf(look.y, -0.5, 0.5) - 0.24 * turn,
			PI + face_angle * 0.45 - 0.69 * turn, 0.19 * turn)
	imprint = smoothstep(0.42, 0.985, k)
	_glass.set_shader_parameter(&"print_amount", imprint)
	_face.set_shader_parameter(&"fear", turn)
	_watch += delta
	var air := preload("res://src/rendering/respiration103.gd").solve(self,_watch,1.58,turn,.0,true,GameState.flag("reduce_motion"))
	_face.set_shader_parameter(&"mirror_air103",air)
	var inhale := air.x
	_jumper.position = Vector3(0.,.0026*inhale+.004*turn,.0012*inhale)
	_jumper.rotation.z = -.025*turn
	_neck103()
	var lid := Portrait.Acting.Gaze.Blink.sample(_watch,1.58,3.83,1.22)
	_face.set_shader_parameter(&"blink100",.0 if GameState.flag("reduce_motion") else lid)
	Hair.move_locks(_head,_watch,GameState.flag("reduce_motion"))
	Portrait.Acting.stage(_face,_watch,.0,turn,.67,1.58)


func _in_view(camera: Camera3D) -> bool:
	if camera.is_position_in_frustum(global_position):
		return true
	for x: float in [-0.237, 0.237]:
		for y: float in [-0.316, 0.316]:
			if camera.is_position_in_frustum(to_global(Vector3(x, y, 0.0))):
				return true
	return false


func _piece(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _bar(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var block := BoxMesh.new()
	block.size = size
	return _piece(parent, block, mat, at)


func _tone(value: float, flat := true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(value, value, value)
	if flat:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _frame() -> void:
	var walnut := Surfaces.material("wood")
	var trim := _tone(0.38, false)
	var pin := _tone(0.68, false)
	pin.metallic = 0.46
	pin.roughness = 0.41
	_bar(self, Vector3(0.597, 0.756, 0.035), Vector3(0, 0, -0.022), walnut)
	for sign_x in [-1, 1]:
		_bar(self, Vector3(0.043, 0.72, 0.042), Vector3(sign_x * 0.266, 0, 0.004), walnut)
		_bar(self, Vector3(0.008, 0.65, 0.031), Vector3(sign_x * 0.24, 0, 0.003), trim)
		_bar(self, Vector3(0.492, 0.009, 0.03), Vector3(0, sign_x * 0.32, 0.003), trim)
		_bar(self, Vector3(0.596, 0.044, 0.049), Vector3(0, sign_x * 0.347, 0.006), walnut)
		_bar(self, Vector3(0.63, 0.014, 0.068), Vector3(0, sign_x * 0.373, 0.006), trim)
		for sign_y in [-1, 1]:
			var stud := SphereMesh.new()
			stud.radius = 0.008
			stud.height = 0.015
			_piece(self, stud, pin, Vector3(sign_x * 0.267, sign_y * 0.346, 0.031))
	_glass = ShaderMaterial.new()
	_glass.shader = preload("res://src/rendering/shaders/silver.gdshader")
	var pane := QuadMesh.new()
	pane.size = SIZE
	_piece(self, pane, _glass, Vector3.ZERO).name = "Silver"


func _mount() -> void:
	_view = SubViewport.new()
	_view.name = "SilveredRoom"
	_view.size = TILE
	_view.world_3d = World3D.new()
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var room := Node3D.new()
	_view.add_child(room)
	_eye = Camera3D.new()
	_eye.environment = Environment.new()
	_eye.environment.background_mode = Environment.BG_COLOR
	_eye.environment.background_color = Color(0.14, 0.14, 0.14)
	room.add_child(_eye)
	_glass.set_shader_parameter(&"image", _view.get_texture())
	_interior(room)
	_shoulders = Node3D.new()
	room.add_child(_shoulders)
	_face = ShaderMaterial.new()
	_face.shader = preload("res://src/rendering/shaders/reflected_face.gdshader")
	Portrait.bind_skin(_face, Portrait.Cast.YOUTH, "kolya")
	Portrait.Cornea.track(self,_face,_view)
	_head = _piece(_shoulders, Portrait.make(Shape.SECTIONS.Head, 0), _face, Vector3.ZERO)
	_head.scale = Vector3(0.905, 0.83, 0.92)
	_hair()
	_head.rotation.y = PI
	_jumper = Node3D.new()
	_shoulders.add_child(_jumper)
	_neck103()
	# A continuous cloth silhouette from the base of the neck over
	# the outer shoulder. The collar and sleeves share its breath.
	var rows := [[-.493,.126,.074,-.038],[-.399,.167,.102,-.035],
			[-.328,.184,.118,-.031],[-.271,.202,.114,-.025],
			[-.238,.208,.108,-.023],[-.214,.201,.103,-.02],
			[-.197,.182,.094,-.015],[-.186,.157,.089,-.012],
			[-.177,.127,.081,-.01],[-.16,.087,.071,-.005],[-.139,.055,.054,0.]]
	var yoke := _piece(_jumper,Shape._surface("Jumper",rows,32,.0,0,.0),_face,Vector3.ZERO)
	yoke.set_instance_shader_parameter(&"wool",.185)
	yoke.set_instance_shader_parameter(&"panel103",Vector4(0.,0.,0.,1.))
	_oval(Vector3(0, -0.544, -0.043), Vector3(0.161, 0.28, 0.105), 0.159)
	var sleeve_rows := [[-.613,.034,.046,-.038],[-.58,.045,.055,-.035],
			[-.492,.049,.06,-.033],[-.455,.047,.058,-.031],[-.419,.052,.063,-.032],
			[-.366,.056,.066,-.031],[-.315,.057,.068,-.029],[-.28,.06,.071,-.026],
			[-.25,.059,.07,-.023],[-.227,.053,.064,-.021],[-.212,.042,.05,-.019],
			[-.202,.028,.034,-.017],[-.197,.013,.017,-.016]]
	var sleeve_mesh := Shape._surface("BoySleeve",sleeve_rows,24,.0,0,.0)
	for side in [-1, 1]:
		_oval(Vector3(0.048 * side, -0.151, 0.018), Vector3(0.066, 0.036, 0.080), 0.245,_jumper).rotation.z = 0.46 * side
		var sleeve := _piece(_jumper,sleeve_mesh,_face,Vector3(.116*side,0.,0.))
		sleeve.rotation.z = .139*side
		sleeve.set_instance_shader_parameter(&"wool",.17)
		sleeve.set_instance_shader_parameter(&"panel103",Vector4(.15*side,0.,0.,1.))
		_oval(Vector3(0.046 * side, -0.21, 0.051), Vector3(0.021, 0.073, 0.022), 0.20,_jumper).rotation.z = -side * 0.55
	for i in 3:
		var at := Vector3(0, -0.25 - i * 0.052, 0.084)
		var button := _oval(at, Vector3(0.006, 0.006, 0.004), 0.36,_jumper)
		button.set_instance_shader_parameter(&"panel103",Vector4(at.x,at.y,at.z,2.))


func _neck103(active := true) -> void:
	if not active and has_meta(&"_cervical104"): remove_meta(&"_cervical104")
	# The former wool-coloured ellipsoid obscured the moving throat.
	# Sink the actual head loop into the inner edge of the jumper.
	preload("res://src/rendering/throat97.gd").bind_pose(_face,_head,_jumper,
			Vector3(.0,-.15,-.002),.050,.051,.083,true,&"_respiratory104",self if active else null)


func _hair() -> void:
	var locks := Hair.new().stage(_head,Hair.Style.BOY,Color(.118,.118,.118),GameState.graphics_quality()>0)
	# This mesh is shared with portraits outside the mirror. Override only
	# this instance, leaving their light response and colours untouched.
	var silver := ShaderMaterial.new()
	silver.shader = preload("res://src/rendering/shaders/reflected_hair101.gdshader")
	silver.set_shader_parameter(&"fibres93",Hair.FIBRES)
	locks.material_override = silver


func _oval(at: Vector3, radii: Vector3, value: float, base: Node3D = null) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 18
	mesh.rings = 10
	var part := _piece(base if base else _shoulders, mesh, _face, at)
	part.set_instance_shader_parameter(&"wool", value)
	part.scale = radii * 2.0
	return part


func _interior(room: Node3D) -> void:
	var dark := _tone(0.088)
	var sill := _tone(0.30)
	for row in 16:
		var tint := 0.225 + 0.034 * sin(11.7 * row)
		_bar(room, Vector3(5.6, 0.171, 0.04), Vector3(-2.15, -1.37 + row * 0.18, -4.55), _tone(tint))
		_bar(room, Vector3(0.04, 0.171, 4.6), Vector3(0.65, -1.37 + row * 0.18, -2.3), _tone(tint * 0.89))
	_bar(room, Vector3(2.0, 0.05, 2.0), Vector3(-0.74, -0.65, -1.1), dark)
	var window := Node3D.new()
	room.add_child(window)
	window.position = Vector3(0.60, 0.13, -2.24) if _dream else Vector3(-0.65, 0.13, -4.45)
	window.rotation.y = -PI / 2.0 if _dream else 0.0
	_bar(window, Vector3(0.89, 0.70, 0.04), Vector3.ZERO, dark)
	_bar(window, Vector3(0.80, 0.60, 0.015), Vector3(0, 0, 0.03), _tone(0.51))
	_bar(window, Vector3(0.027, 0.64, 0.05), Vector3(0, 0, 0.06), dark)
	_bar(window, Vector3(0.84, 0.027, 0.05), Vector3(0, 0.042, 0.06), dark)
	_bar(window, Vector3(0.95, 0.035, 0.10), Vector3(0, -0.36, 0.05), sill)
