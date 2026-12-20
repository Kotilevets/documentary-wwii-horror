extends Control
## Epilogue viewport, letterboxing and captions. Concrete scenes own their cast, branching and timing.
signal closed
const FRAME := Vector2(1920,1080)
const Interior := preload("res://src/rendering/morning_room.gd")
var words: Dictionary
var still := false
var clock := 0.
var elapsed := 0.
var _interior: Interior
var _stage := Control.new()
var _chapter := Control.new()
var _actions := Control.new()
var _caption: Label
var _role: Label
var _cue: Label
var _noise: Label
var _black := ColorRect.new()


func _prepare(body: Interior) -> void:
	_interior = body
	var screen := _screen(body)
	body.build(screen)
	_titles()


func _screen(body: Node3D) -> SubViewportContainer:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	still = GameState.flag("reduce_motion")
	add_child(_stage)
	_stage.size = FRAME
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)
	_fit()
	var screen := SubViewportContainer.new()
	_viewport(screen,body)
	return screen


func _viewport(screen: SubViewportContainer, body: Node3D) -> void:
	_stage.add_child(screen)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.size = Vector2i(FRAME)
	view.gui_disable_input = true
	view.own_world_3d = true
	if GameState.graphics_quality()>0:
		view.msaa_3d = Viewport.MSAA_2X
	else:
		view.scaling_3d_scale = .72
	screen.add_child(view)
	view.add_child(body)


func _fit() -> void:
	var ratio := minf(size.x/FRAME.x,size.y/FRAME.y)
	_stage.scale = Vector2.ONE*ratio
	_stage.position = (size-FRAME*ratio)*.5


func _text(parent: Control, at: Vector2, size_px: int, shade: Color) -> Label:
	var label := MenuStyle.label("",size_px,shade)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = at
	label.add_theme_color_override("font_shadow_color",Color(0,0,0,.95))
	label.add_theme_constant_override("shadow_offset_y",2)
	label.add_theme_constant_override("shadow_outline_size",3)
	parent.add_child(label)
	return label


func _titles() -> void:
	var white := Color("fff8e9")
	var tint := Color("e7c99b")
	var shade := ColorRect.new()
	shade.size = FRAME
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := ShaderMaterial.new()
	gradient.shader = Shader.new()
	gradient.shader.code = """
shader_type canvas_item;
void fragment(){
	float a=.79*smoothstep(.688,1.017,UV.y);
	a+=.34*(1.-smoothstep(0.,.26,UV.y));
	COLOR=vec4(.015,.014,.012,a);
}"""
	shade.material = gradient
	_stage.add_child(shade)
	_chapter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_chapter)
	_text(_chapter,Vector2(92,76),21,tint).text = words.where
	_text(_chapter,Vector2(88,112),55,white).text = words.entry
	_role = _text(_stage,Vector2(70,882),24,tint)
	_caption = _text(_stage,Vector2(70,927),36,white)
	_cue = _text(_stage,Vector2(70,934),36,white)
	for label in [_caption,_cue,_role]:
		label.size.x = 1780
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_noise = _text(_stage,Vector2(1230,74),24,white)
	_noise.size.x = 600
	_noise.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_noise.visible = GameState.flag("sound_captions")
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_actions)
	_actions.hide()
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.size = FRAME
	_black.color = Color.BLACK
	_stage.add_child(_black)


func _frame(eye: Vector3, aim: Vector3, field: float) -> void:
	_interior.camera.position = eye
	_interior.camera.look_at(aim,Vector3.UP)
	_interior.camera.fov = field
	_interior.camera.reset_physics_interpolation()
