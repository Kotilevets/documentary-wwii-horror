extends "res://src/rendering/camp_clearing.gd"
## One lens for the viewfinder and the print. HUD and subtitles are
## siblings of this viewport and can never enter the exposure.
const Orchard := preload("res://src/rendering/first_orchard.gd")
const Pair := preload("res://src/rendering/first_family.gd")
const Toy := preload("res://src/rendering/clockwork_tit.gd")
const GATE := Rect2i(240,60,1440,960)
const SIZE := Vector2i(1200,800)
var garden := Orchard.new()
var pair := Pair.new()
var bird := Toy.new()
var _focus := CameraAttributesPractical.new()


func assemble(_screen: SubViewportContainer, still: bool, quality: int) -> void:
	_still = still
	_rich = quality>0 and RenderingServer.get_current_rendering_method()=="forward_plus"
	camera.near = .019
	camera.far = 120.
	add_child(camera)
	camera.current = true
	if _rich:
		camera.attributes = _focus
		_focus.dof_blur_far_enabled = true
	add_child(garden)
	garden.build(quality,still)
	add_child(pair)
	pair.build(quality)
	add_child(bird)
	bird.build(quality)
	bird.sample(1.,1.,1.,.0)


func frame(eye: Vector3, aim: Vector3, angle: float, extra := .36, blur := .07) -> void:
	camera.position = eye
	camera.look_at(aim,Vector3.UP)
	camera.fov = angle
	camera.reset_physics_interpolation()
	if _rich:
		_focus.dof_blur_far_distance = eye.distance_to(aim)+extra
		_focus.dof_blur_far_transition = .53 if extra<.18 else 1.74
		_focus.dof_blur_amount = blur


func compose(turn: Vector2, zoom: float) -> void:
	# Step round the bough and move closer, preserving parallax between
	# the apple, the bird and Lida. The base stays inside the frame.
	var wide := 1.-smoothstep(.0,.91,zoom)
	var z := lerpf(1.875,.542,zoom)
	var side := turn.x*(.258+wide*.317)
	var eye := Vector3(side,1.346-turn.y*(.147+wide*.14),z)
	var aim := Vector3(-.198*wide+turn.x*(.033+.042*wide),
			1.219+.119*wide-turn.y*(.034+.062*wide),0.)
	frame(eye,aim,lerpf(33.,26.5,zoom),.058+.48*wide,.133-.076*wide)


func pose(t: float, put: float, chin: float, boy: float, look: float, smile: float,
		flap: float, taking: bool) -> void:
	garden.sample(t)
	pair.photographer(taking,camera.position)
	pair.sample(t,put,chin,boy,look,smile,_still)
	bird.position = to_local(pair.toy_position())
	bird.sample(1.,1.,1.,flap)


func expose() -> Image:
	if DisplayServer.get_name()=="headless":
		return null
	return develop(get_viewport().get_texture().get_image())


static func develop(frame_image: Image) -> Image:
	if frame_image==null or frame_image.get_size()!=Vector2i(1920,1080):
		return null
	var shot := frame_image.get_region(GATE)
	shot.convert(Image.FORMAT_RGB8)
	shot.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_LANCZOS)
	return shot
