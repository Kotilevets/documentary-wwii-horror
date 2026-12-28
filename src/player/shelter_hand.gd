extends TextureRect
## A small, isolated view of the boy's right hand on the near face of
## the wood. The Slits rect remains the parent, so nothing can draw this
## over the satchel, a document or the world once the hiding view closes.

const TILE := Vector2i(504, 336)
const HEIGHT := 0.245
const WRIST := Vector3(-0.027, 0, 0.018)
var _view: SubViewport
var _rig: HandRig
var _key: DirectionalLight3D
var _grip := 0.0
var _start := 0.0
var _shine := 0.0
var _wrist108 := .0
var _speed108 := .0


func _ready() -> void:
	name = "ShelterHand"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	hide()
	GameState.settings_changed.connect(_refresh)


func _refresh() -> void:
	if GameState.flag("reduce_motion"):
		stop()


func stop() -> void:
	hide()
	texture = null
	if _view != null:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.queue_free()
		_view = null
		_rig = null
		_key = null
	_grip = 0.0
	_start = 0.0
	_shine = 0.0
	_wrist108=.0
	_speed108=.0


func present(strain: float, pressure: float, impact: float, leak: float, delta: float) -> void:
	var boards := get_parent() as ColorRect
	if not boards.is_visible_in_tree() or GameState.flag("reduce_motion") or Perception.is_suppressed():
		stop()
		return
	var wood := boards.material as ShaderMaterial
	var vertical := bool(wood.get_shader_parameter("vertical"))
	var slots := maxf(1.0, float(wood.get_shader_parameter("slit_count")))
	var width := float(wood.get_shader_parameter("slit_width"))
	if width > 0.5:
		stop()
		return
	if _view == null:
		_mount()
	# The nearest board takes the pressure at the middle joints. Tighten
	# the little and ring fingers first, with a much shorter recoil at the wrist.
	var target := clampf(1.13 * strain + 0.16 * pressure, 0.0, 1.0)
	_grip = lerpf(_grip, target, 1.0 - exp(-delta * (8.0 if target > _grip else 3.2)))
	_start = move_toward(_start, clampf(impact, 0, 1), delta * (14.0 if impact > _start else 3.8))
	_shine = lerpf(_shine, clampf(leak, 0, 1), 1.0 - exp(-delta * 9.0))
	var k := minf(1.0, _grip + 0.51 * _start)
	# Exact step of a damped spring under a held load. The pads take
	# the impact first. At rest the wrist catches up without drift.
	var omega := 30.
	var decay := exp(-omega*delta)
	var offset108 := _wrist108-k
	var drive := _speed108+omega*offset108
	_wrist108=k+(offset108+drive*delta)*decay
	_speed108=(_speed108-omega*drive*delta)*decay
	_rig.pose(Vector4(0.36, 0.46, 0.51, 0.65) + k * Vector4(0.43, 0.41, 0.44, 0.34),
			0.31 + k * 0.52, 0.48 - 0.36 * k)
	var wrist := _rig.wrist
	wrist.position = WRIST + Vector3(-0.006, -0.004, -0.005) * k + Vector3(0.002, 0, -0.003) * _start
	wrist.rotation_degrees = Vector3(4 - 9 * k, (53 if vertical else 48) + 3 * k, 16 + 11 * k)
	var hinge := wrist.get_bone_global_pose(5)
	var pivot := hinge*Vector3(.0,-.0079,.0)
	var contact := wrist.transform*pivot
	wrist.rotate_object_local(Vector3.RIGHT,(_wrist108-k)*.125)
	wrist.position=contact-wrist.basis*pivot
	_rig.touch_surface(hinge*Vector3(.0,-.0079,.0),hinge.basis.y,.37+.63*k)
	# Keep the cuff concentric around the forearm, including the portion
	# inside the sleeve. The arm leaves through the bottom of the frame.
	_rig.sleeve.transform = wrist.transform.translated_local(Vector3.FORWARD * 0.005)
	_key.light_energy = 0.36 + 0.66 * _shine + 0.09 * _grip
	var shade := 0.60 + 0.12 * _shine
	self_modulate = Color(shade, shade, shade, 1.0 - smoothstep(0.35, 0.5, width))

	# Looking down -Y with screen up along -Z. Scale by height so that a
	# wider monitor never stretches the fingers. Leave the centre unobscured.
	var extent := boards.size
	var pixels := minf(extent.y, extent.x * 0.78) / 0.59
	size = Vector2(TILE) * (HEIGHT / TILE.y * pixels)
	var edge := 1.0 - (0.50 - 0.40 * width) / slots
	var anchor := Vector2(0.895 * extent.x, maxf(0.76, edge) * extent.y + 0.052 * pixels)
	if vertical:
		anchor = Vector2(maxf(0.612, edge) * extent.x + 0.096 * pixels, extent.y - 0.059 * pixels)
	position = anchor - size * 0.5 - Vector2(WRIST.x, WRIST.z) * pixels
	show()


func _mount() -> void:
	_view = SubViewport.new()
	_view.size = TILE
	_view.transparent_bg = true
	_view.world_3d = World3D.new()
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_view.msaa_3d = Viewport.MSAA_2X
	_view.gui_disable_input = true
	add_child(_view)
	var root := Node3D.new()
	_view.add_child(root)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = HEIGHT
	camera.position = Vector3.UP * 0.52
	camera.rotation.x = -PI * 0.5
	camera.near = 0.02
	camera.far = 1.15
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.027
	camera.environment = env
	root.add_child(camera)
	_key = _light(root, Vector3(0.37, -0.24, 0.90), 0.36)
	_light(root, Vector3(-0.77, -0.12, 0.48), 0.17)
	_rig = HandRig.new()
	_rig.mount(root)
	var wool := StandardMaterial3D.new()
	wool.vertex_color_use_as_albedo = true
	wool.albedo_color = Color(0.55, 0.55, 0.55)
	wool.roughness = 1.0
	wool.metallic_specular = 0.05
	_rig.sleeve.material_override = wool
	texture = _view.get_texture()


func _light(root: Node3D, ray: Vector3, energy: float) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	lamp.set_meta(&"visual_bounce", true)
	lamp.light_color = Color.WHITE
	lamp.light_energy = energy
	lamp.basis = Basis.looking_at(ray.normalized(), Vector3.UP)
	root.add_child(lamp)
	return lamp
