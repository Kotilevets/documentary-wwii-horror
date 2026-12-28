extends "res://src/scenes/epilogue/dugout_view.gd"
## The visitor answers from this run's observations, never the wider
## museum collection. Only the answers seen in this showing are crossed off.
const Room := preload("res://src/rendering/courier_room.gd")
const Commander := preload("res://src/rendering/morning_commander.gd")
const Boy := preload("res://src/rendering/courier_boy.gd")
const Runner := preload("res://src/rendering/courier_actor.gd")
const Parcel := preload("res://src/rendering/courier_parcel.gd")
const Hands := preload("res://src/rendering/courier_hands.gd")
const Meal := preload("res://src/rendering/morning_breakfast.gd")
const Sounds := preload("res://src/rendering/courier_audio.gd")
enum Stage { KNOCK, NEWS, ASK, REPLY, BUNDLE, OPEN, CALL, END }
const OFFICER := [2,6,11,12]
const MARKS := {
	Stage.KNOCK:[[.32,&"knock"]],Stage.NEWS:[[1.03,&"steps"]],
	Stage.BUNDLE:[[4.87,&"drips"],[6.54,&"rest"]],
	Stage.OPEN:[[.17,&"cloth"],[1.54,&"wrap"]],
	Stage.CALL:[[.94,&"flute"],[2.64,&"run"]]
}
const DOOR_READY := 3.68
const UNWRAP := 8.03
const WHISTLE := 15.81
const FINISH := 9.14
var observations: Array
var room := Room.new()
var officer := Commander.new()
var runner := Runner.new()
var boy := Boy.new()
var parcel := Parcel.new()
var meal := Meal.new()
var hands := Hands.new()
var sound := Sounds.new()
var stage := Stage.KNOCK
var completed := false
var pending: Array[int] = []
var buttons: Array[Button] = []
var _queue: Array = []
var _current := 0
var _last := 0
var _end := 0.


static func questions(facts: Array) -> Array[int]:
	var ids: Array[int] = []
	if facts.has("GunNest"):
		ids.append(8)
	if facts.has("Trucks"):
		ids.append(9)
	if facts.has("Drums"):
		ids.append(10)
	if facts.has("Route"):
		ids.append(11 if facts.has("MillRadio") else 12)
	return ids


static func account(facts: Array) -> Array[int]:
	var ids: Array[int] = [2,3]
	if facts.has("Route") and facts.has("Intercept"):
		ids.append_array([4,5,6])
	else:
		ids.append(7)
	return ids


func _ready() -> void:
	_prepare(room)
	var quality := GameState.graphics_quality()
	for person in [officer,runner,parcel,meal,hands,boy]:
		room.add_child(person)
	officer.position.x = .2
	runner.build(quality)
	boy.build(quality)
	boy.rotation.y = .79
	parcel.build(quality)
	hands.build(parcel.bird)
	meal.position = Vector3(.162,0,.086)
	meal.build(quality)
	meal.sample(0.,1.,true)
	add_child(sound)
	pending = questions(observations)
	_menu()
	_next(Stage.KNOCK)


func _menu() -> void:
	var shade := ColorRect.new()
	shade.position.y = 570
	shade.size = Vector2(1920,510)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.material = room._shader("""
shader_type canvas_item;
void fragment(){
	COLOR = vec4(.022,.019,.017,.75*smoothstep(.0,.43,UV.y)*(1.-smoothstep(.62,1.,UV.y)));
}""")
	_actions.add_child(shade)
	var ids := pending.duplicate()
	ids.append(0)
	for id in ids:
		var button := MenuStyle.button(words.questions[str(id)],33)
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size = Vector2(646,58)
		button.add_theme_color_override("font_color",Color("e4ddd0"))
		button.add_theme_color_override("font_focus_color",Color("ffe0a4"))
		button.add_theme_color_override("font_hover_color",Color("ffe0a4"))
		button.add_theme_color_override("font_outline_color",Color("181715"))
		button.add_theme_constant_override("outline_size",6)
		button.pressed.connect(answer.bind(id))
		button.set_meta("line",id)
		_actions.add_child(button)
		buttons.append(button)


func _offer() -> void:
	var y := 1008.-(1+pending.size())*63.
	for button in buttons:
		var id: int = button.get_meta("line")
		button.visible = id==0 or pending.has(id)
		if button.visible:
			button.position = Vector2(637,y)
			y += 63.
	_actions.show()
	for button in buttons:
		if button.visible:
			button.grab_focus()
			break


func answer(id: int) -> void:
	if stage!=Stage.ASK:
		return
	if id==0:
		_next(Stage.BUNDLE)
	elif pending.has(id):
		pending.erase(id)
		_next(Stage.REPLY,id)


func _navigate(direction: int) -> void:
	var select := buttons.filter(func(b: Button) -> bool: return b.visible)
	if select.is_empty():
		return
	var i := select.find(get_viewport().gui_get_focus_owner())
	select[posmod(i+direction,select.size())].grab_focus()


func _input(event: InputEvent) -> void:
	if stage==Stage.END or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		finish()
		return
	var act := event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")
	if stage==Stage.ASK:
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):
			_navigate(-1)
		elif event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):
			_navigate(1)
		elif act:
			for button in buttons:
				if button.has_focus():
					answer(button.get_meta("line"))
					break
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if act or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		if stage==Stage.KNOCK and elapsed>=DOOR_READY:
			_next(Stage.NEWS)
		elif stage==Stage.BUNDLE and elapsed>=UNWRAP:
			_next(Stage.OPEN)
		elif stage==Stage.OPEN and elapsed>=WHISTLE:
			_next(Stage.CALL)


func finish() -> void:
	if stage==Stage.END:
		return
	stage = Stage.END
	set_process(false)
	set_process_input(false)
	sound.stop()
	hide()
	closed.emit()


func _line(id: int, start: float) -> void:
	_end = start+float(words.lines[id-1].seconds)+.24
	_queue.append([id,start,_end])


func _next(to: Stage, reply := 0) -> void:
	stage = to
	elapsed = 0.
	_queue.clear()
	_end = 0.
	_last = 0
	_actions.hide()
	match stage:
		Stage.KNOCK:
			_line(1,1.06)
		Stage.NEWS:
			for id in account(observations):
				_line(id,.23 if id==2 else (4.45 if id==3 else _end+.31))
		Stage.ASK:
			_offer()
		Stage.REPLY:
			_line(reply,.26)
		Stage.BUNDLE:
			_line(13,.29)
			_line(14,4.13)
		Stage.OPEN:
			_line(15,4.18)
			_line(16,5.72)
			_line(17,9.04)
			_line(18,12.45)
		Stage.CALL:
			_line(19,4.77)
			_line(20,6.33)
	_present()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if stage==Stage.END:
		return
	var dt := clampf(delta,0.,.15)
	var last := elapsed
	elapsed += dt
	clock += dt
	for mark: Array in MARKS.get(stage,[]):
		if last<mark[0] and elapsed>=mark[0]:
			sound.cue(mark[1])
	if (stage==Stage.NEWS or stage==Stage.REPLY) and elapsed>=_end+.27:
		_next(Stage.ASK)
	elif stage==Stage.CALL and elapsed>=FINISH:
		completed = true
		finish()
	else:
		_present()


func _dialogue() -> float:
	var id := 0
	var offset := 0.
	for item: Array in _queue:
		if elapsed>=item[1] and elapsed<item[2]:
			id = item[0]
			offset = elapsed-float(item[1])
			break
	if id!=_current:
		_current = id
		_caption.text = ""
		_role.text = ""
		if id:
			_last = id
			var row: Dictionary = words.lines[id-1]
			_role.text = row.speaker.to_upper()
			_caption.text = row.text
			sound.say(id,row.clip,offset)
	preload("res://src/rendering/performance84.gd").mark(self,str(words.lines[id-1].clip) if id and not still else "",offset,sound.voice)
	if still or not Sounds.ENVELOPE.has(id):
		return .0
	return preload("res://src/rendering/performance84.gd").speaker_level(self,Sounds.mouth(id,offset))


func _present() -> void:
	var t := elapsed
	var speech := _dialogue()
	var arrival := 1.
	var give := 0.
	var open := 0.
	var lift := 0.
	var door := 0.
	var look := 1.
	var listen := 0.
	var heat := .43
	var prompt := ""
	var noise: String = words.fire
	var fade := 1.-smoothstep(0.,.54,clock)
	match stage:
		Stage.KNOCK:
			arrival = 0.
			listen = smoothstep(.38,1.42,t)
			if t>=.3 and t<1.4: noise = words.knock
			if t>=DOOR_READY: prompt = words.door
		Stage.NEWS:
			arrival = clampf((t-.93)/3.3,0.,1.)
			door = smoothstep(.37,1.1,t)*(1.-smoothstep(1.8,3.3,t))
			look = -.89+1.89*smoothstep(3.58,5.13,t)
			listen = 1.-smoothstep(7.67,8.95,t)
			if t>1.03 and t<4.34: noise = words.step
		Stage.ASK:
			pass
		Stage.REPLY:
			listen = 0. if OFFICER.has(_last) else .72
		Stage.BUNDLE:
			give = clampf((t-4.09)/3.4,0.,1.)
			look = 1.-smoothstep(3.57,4.54,t)
			if t>=4.87 and t<6.56: noise = words.water
			if t>=UNWRAP: prompt = words.unwrap
		Stage.OPEN:
			give = 1.
			open = minf(t/3.9,1.)
			look = smoothstep(4.86,5.76,t)
			heat += .25*open
			if t<3.92: noise = words.cloth
			if t>=WHISTLE: prompt = words.call
		Stage.CALL:
			give = 1.
			open = 1.
			heat = .68
			lift = smoothstep(.0,.89,t)*(1.-smoothstep(2.21,3.13,t))
			if t>=.94 and t<2.48: noise = words.flute
			if t>=2.64 and t<4.59: noise = words.run
			door = smoothstep(4.06,4.79,t)
			listen = smoothstep(3.05,4.,t)
			fade = smoothstep(7.91,9.03,t)
	_black.modulate.a = fade
	_cue.text = prompt
	_noise.text = noise
	_chapter.modulate.a = 1.-smoothstep(2.43,3.57,clock)
	sound.hearth.volume_linear = (1.-fade)*db_to_linear(-26. if _current else -23.)
	room.daylight(clock,door,give,heat,still)
	var giving := stage==Stage.CALL and t>=6.27
	var delivery := t-6.27 if giving else -1.
	boy.visible = stage==Stage.CALL and t>=4.64
	if boy.visible:
		var step := 1. if still else smoothstep(4.37,5.08,t)
		boy.position = Vector3(-1.724,-.75,-.569).lerp(Vector3(-1.64,-.75,-.518),step)
		var call := 0.
		if _current==19:
			call = (.55+.4*sin((t-4.77)*31.))*smoothstep(4.78,4.93,t)*(1.-smoothstep(5.56,5.87,t))
		boy.sample(maxf(0.,t-4.06),call,still,delivery)
	officer.sample(clock,1.,speech if OFFICER.has(_current) else 0.,maxf(look,listen*.93),0.,still)
	if not still:
		officer._head.basis = Basis(Vector3.UP,-.19-1.06*listen)*officer._head.basis
	runner.visible = stage!=Stage.KNOCK and (stage!=Stage.NEWS or t>=.9)
	runner.sample(clock,arrival,give,0. if OFFICER.has(_current) else speech,look,still)
	parcel.visible = runner.visible
	parcel.transform = runner.parcel()
	parcel.sample(clock,open,still)
	hands.sample(clock,open,stage==Stage.CALL or (stage==Stage.OPEN and t>=8.85),lift,still,
			delivery,boy.gift() if giving else Vector3.ZERO)
	_camera()


func _door_view() -> void:
	_frame(Vector3(-.931,.359,.238),Vector3(-1.74,.266,-.577),49.)


func _pair() -> void:
	_frame(Vector3(-.15,.456,.937),Vector3(-.215,.428,-.54),47.)


func _guest(field := 35.) -> void:
	_frame(Vector3(-.179,.632,.231),runner.face()+Vector3(.009,.007,0.),field)


func _parcel_view() -> void:
	_frame(Vector3(-.192,.355,.284),Room.BUNDLE+Vector3(.009,.038,.0),34.)


func _camera() -> void:
	var t := elapsed
	match stage:
		Stage.KNOCK:
			_door_view()
		Stage.NEWS:
			if t<2.39:
				_frame(Vector3(-.48,.5,.48),Vector3(.131,.452,-.536),36.)
			elif t<5.56 or _last==4:
				_pair()
			elif _last==6:
				_frame(Vector3(-.007,.424,.248),officer.face()+Vector3(0,.034,0),35.)
			else:
				_guest()
		Stage.ASK:
			_frame(Vector3(-.151,.448,.898),Vector3(-.16,.403,-.47),51.)
		Stage.REPLY:
			if not _queue.is_empty() and OFFICER.has(_queue[0][0]):
				_frame(Vector3(-.047,.396,.294),officer.face()+Vector3(0,.018,0),37.)
			else:
				_guest(33.)
		Stage.BUNDLE:
			if t<3.93:
				_guest(43.)
			elif t<6.18:
				_frame(Vector3(-.14,.458,.873),Vector3(-.273,.425,-.43),50.)
			else:
				_parcel_view()
		Stage.OPEN:
			if t<5.61:
				_parcel_view()
			elif t<8.85 or (t>=12.29 and t<15.52):
				_guest(34.)
			else:
				_frame(Vector3(-.109,.393,.651),Vector3(-.066,.261,.326),33.)
		Stage.CALL:
			if t<3.05:
				_frame(Vector3(.018,.399,.811),Vector3(-.066,.197,.332),48.)
			elif t<4.73:
				_door_view()
			elif t<6.27:
				_frame(Vector3(-1.129,.317,.041),Vector3(-1.549,.332,-.442),42.)
			else:
				_frame(Vector3(-.943,.332,.142),Vector3(-1.489,.26,-.352),40.)
