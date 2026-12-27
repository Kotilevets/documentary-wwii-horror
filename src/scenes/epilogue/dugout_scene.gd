extends Control
## A self-contained reverse shot of the report table. The boy is the
## listener behind the camera. The old overhead shot resumes at the cup.
const Room := preload("res://src/rendering/dugout_room.gd")
const Commander := preload("res://src/rendering/dugout_commander.gd")
const Sheet := preload("res://src/rendering/dugout_map.gd")
const Sound := preload("res://src/rendering/dugout_audio.gd")
const DURATION := 31.25
const FRAME := Vector2(1920,1080)
# Recorded envelope at the centre of each 50 ms bin, commander only.
const SPEECH := {
	"dugout_01":[0,0,29,85,11,46,100,100,28,24,11,51,81,48,8,10,46,76,100,60,24,20,89,100,73,22,16,8,0,79,98,87,49,14,8,0,59,100,59,17,53,71,55,31,17,0,0,0,0,0,0,0,0],
	"dugout_03":[0,9,12,80,100,41,8,7,77,100,100,97,100,24,13,95,100,55,13,30,56,59,48,31,22,10,0,0,0,0,0,0,0,15,16,46,90,75,6,60,93,46,40,52,55,48,33,11,0,0,0,0,0,0,0,0,0,0,8,98,100,100,70,92,100,99,25,0,78,62,66,56,0,33,61,74,68,60,33,37,29,20,8,0,0,0,0,0,0],
	"dugout_05":[0,17,61,30,13,0,18,100,100,25,100,96,30,19,56,65,94,89,70,62,26,14,12,8,0,0,0,0,0,0],
	"dugout_07":[0,0,57,100,90,7,50,94,81,58,94,100,46,14,70,100,72,99,100,68,57,52,32,15,10,0,0,0,0,0,0,0,0,6,0,82,98,45,11,10,44,82,19,70,90,20,0,18,76,94,80,44,56,39,27,11,0,0,0,0,0,0,0,0,52,100,100,96,56,6,23,100,46,9,56,100,52,15,91,100,55,71,69,47,6,15,18,27,26,11,0,0,0,0,0,0,0,0,0,0,0,0],
}
var room: Room
var man: Commander
var chart: Sheet
var sound: Sound
var elapsed := 0.0
var still := false
var rows: Array
var next: Button
var caption: Label
var role: Label
var _black: ColorRect
var _speaker := -1


func open(words: Dictionary, quiet: bool, mix: Sound, go_on: Callable) -> void:
	size = FRAME
	still = quiet
	rows = words.lines
	mouse_filter = Control.MOUSE_FILTER_STOP
	var screen := SubViewportContainer.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	var view := SubViewport.new()
	view.size = Vector2i(FRAME)
	view.gui_disable_input = true
	view.own_world_3d = true
	if GameState.graphics_quality() > 0:
		view.msaa_3d = Viewport.MSAA_2X
	screen.add_child(view)
	room = Room.new()
	view.add_child(room)
	room.build(screen)
	chart = Sheet.new()
	room.add_child(chart)
	man = Commander.new()
	room.add_child(man)
	sound = mix
	_titles(words.skip,go_on)
	sample(0.0)


func _titles(skip_text: String, go_on: Callable) -> void:
	var backdrop := ColorRect.new()
	backdrop.material = room._shader("""
shader_type canvas_item;
void fragment(){
	float f = 0.88*smoothstep(0.705,1.012,UV.y);
	float band = 0.56*smoothstep(0.72,1.0,UV.x)*(1.-smoothstep(0.,0.19,UV.y));
	COLOR = vec4(0.021,0.015,0.009,f+band);
}""")
	backdrop.size = FRAME
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	role = MenuStyle.label("",24,Color("e7c89c"))
	role.position = Vector2(70,901)
	role.size.x = FRAME.x-140
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(role)
	caption = MenuStyle.label("",38,Color("fff6e6"))
	caption.add_theme_color_override("font_shadow_color",Color(0,0,0,0.9))
	caption.add_theme_constant_override("shadow_offset_y",2)
	caption.add_theme_constant_override("shadow_outline_size",2)
	caption.position = Vector2(70,947)
	caption.size.x = FRAME.x-140
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	next = MenuStyle.button(skip_text,25)
	next.position = Vector2(1600,37)
	next.size = Vector2(265,58)
	next.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next.add_theme_color_override("font_color",Color("dacfbf"))
	next.pressed.connect(go_on)
	add_child(next)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.size = FRAME
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)


func advance(delta: float) -> bool:
	var before := elapsed
	elapsed = minf(DURATION,elapsed+delta)
	sound.advance(before,elapsed,rows,still)
	sample(elapsed)
	return elapsed>=DURATION


func sample(t: float) -> void:
	var speech := 0.0
	var current := -1
	for i in rows.size():
		var row: Dictionary = rows[i]
		var end := float(rows[i+1].at)-0.14 if i+1<rows.size() else DURATION-0.73
		if t < row.at or t >= end:
			continue
		current = i
		if not still and SPEECH.has(row.clip):
			var shape: Array = SPEECH[row.clip]
			var cursor := maxf(0.0,(t-float(row.at))*20-0.5)
			var left := floori(cursor)
			if left+1 < shape.size():
				speech = lerpf(shape[left],shape[left+1],cursor-left)/100.0
		break
	if current != _speaker:
		_speaker = current
		role.text = str(rows[current].speaker).to_upper() if current>=0 else ""
		caption.text = str(rows[current].text) if current>=0 else ""
	_black.modulate.a = maxf(1.0-smoothstep(0,0.42,t),smoothstep(DURATION-0.62,DURATION,t))
	chart.pose(t,still)
	preload("res://src/rendering/performance84.gd").mark(self,str(rows[current].clip) if current>=0 and not still else "",t-float(rows[current].at) if current>=0 else -.1,sound.speaker)
	if current>=0 and not still and SPEECH.has(rows[current].clip):
		speech = preload("res://src/rendering/performance84.gd").speaker_level(self,speech)
	man.pose(t,speech,still)
	room.animate_room(t,still)
	_compose(t)


func _frame(eye: Vector3, aim: Vector3, fov: float) -> void:
	var lens := room.camera
	lens.position = eye
	lens.look_at(aim,Vector3.UP)
	lens.fov = fov
	lens.reset_physics_interpolation()


func _compose(t: float) -> void:
	if still:
		_frame(Vector3(-0.10,0.79,0.879),Vector3(-0.04,0.213,-0.255),43.0)
	elif t<3.44:
		_frame(Vector3(-0.085,0.475,0.82-0.029*t),Vector3(-0.037,0.288,-0.422),39.2)
	elif t<7.60:
		var move := smoothstep(3.44,7.60,t)
		_frame(Vector3(-0.368+0.194*move,0.594+0.106*move,0.391),Vector3(0,0.058,-0.146),39)
	elif t<9.89:
		_frame(Vector3(-0.397,0.428,0.13),Vector3(0.026,0.483,-0.54),33.5)
	elif t<12.62:
		_frame(Vector3(-0.15,0.39-0.018*(t-9.89),0.046),Vector3(-0.101,0,-0.081),40)
	elif t<15.58:
		_frame(Vector3(-0.29,0.50,0.679),Vector3(0,0.321,-0.45),39.5)
	elif t<19.99:
		_frame(Vector3(0.195,0.524,0.251-0.013*(t-15.58)),Vector3(0.055,0.511,-0.617),31)
	elif t<24.24:
		_frame(Vector3(0.032,0.66-0.031*(t-20),0.32),Vector3(-0.064,0.013,-0.091),40)
	elif t<26.35:
		_frame(Vector3(0.067,0.201,0.104),Vector3(-0.068,0.01,-0.051),34.0)
	elif t<28.57:
		_frame(Vector3(-0.204,0.51,0.261),Vector3(0.04,0.49,-0.60),35.5)
	else:
		var drop := smoothstep(28.66,30.82,t)
		_frame(Vector3(-0.044,0.49,0.807),Vector3(-0.035,0.319,-0.41).lerp(Vector3(0.09,0.102,-0.091),drop),40.0)
