extends "res://src/scenes/epilogue/camp_choices.gd"
## A repair at Lida's table. Each action can be finished using interact
## alone. There is no timer, and no new item in the wartime inventory.
const Home := preload("res://src/rendering/lida_home.gd")
const Pair := preload("res://src/rendering/lida_family.gd")
const Shop := preload("res://src/rendering/lida_repair.gd")
const RoomSound := preload("res://src/rendering/lida_sound.gd")
enum Beat { HOME, OPEN, LIFT, TRAY, ALIGN, PRESS, CHECK, LESSON, WIND, FLY, GIVE, KEEP }
const WAIT := [6.8,7.77,7.26,5.86,1.52,4.52,4.82,5.83,1.33,7.28,7.92,5.21]
const VOICES := {
	Beat.HOME:[[1.74,1]],Beat.OPEN:[[2.84,2]],Beat.LIFT:[[4.12,3]],Beat.TRAY:[[1.1,4]],
	Beat.CHECK:[[2.18,5]],Beat.LESSON:[[.86,6]],Beat.FLY:[[3.22,7]],Beat.GIVE:[[1.06,8]]
}
const FOLEY := {
	Beat.OPEN:[[.58,"box"],[.92,"lid"]],Beat.LIFT:[[3.64,"touch"]],
	Beat.ALIGN:[[.14,"pick"]],Beat.PRESS:[[3.02,"click"]],
	Beat.GIVE:[[.22,"cloth"],[5.88,"notes"]]
}
var part := Beat.HOME
var ready_at := .0
var from_photo := false
var next_first := false
var resume_pose := false
var home := Home.new()
var pair := Pair.new()
var shop := Shop.new()
var slot := 2
var adjusted := 0
var ticks := 0
var raised := .0
var angle := .0
var gift := .0
var lift := .0
var _hint: Label
var _voice: Dictionary
var _voice_at := .0
var _focus_slot: Vector3 = Shop.OBJECTS[2]
var _aim := Vector2.ZERO
var _look := Vector2.ZERO
var _tick := -1
var _repeat := -10.
var _driven := 0


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/lida.json"))


func _ready() -> void:
	words = story()
	world = home
	sound = RoomSound.new()
	super()
	home.add_child(pair)
	pair.build(GameState.graphics_quality())
	home.add_child(shop)
	shop.build(GameState.graphics_quality())
	_hint = _text(_stage,Vector2(70,1006),23,Color("eedabc"))
	_hint.size.x = 1780
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.move_child(_hint,_black.get_index())
	_offer_pair(words.pose if from_photo else words.prompts[Beat.KEEP],words.later)
	_enter(Beat.HOME)
	advance(.0,Vector2.ZERO)


func _enter(beat: Beat) -> void:
	part = beat
	elapsed = .0
	ready_at = WAIT[part]
	_cue.hide()
	_hint.hide()
	_aim = Vector2.ZERO
	_look = Vector2.ZERO
	_tick = -1
	_repeat = -10.
	_role.text = ""
	_caption.text = ""


func _available() -> bool:
	return not ended and elapsed>=ready_at and not line


func interact() -> void:
	if not _available():
		return
	if part==Beat.TRAY and slot!=2:
		_select(2)
		return
	if part==Beat.ALIGN and adjusted<4:
		_adjust(4)
		return
	if part==Beat.WIND and ticks<8:
		_wind(4 if ticks<4 else 8)
		return
	if part==Beat.KEEP:
		resume_pose = from_photo
		finish()
		return
	_enter((part+1) as Beat)


func answer(index: int) -> void:
	if part==Beat.KEEP and _actions.visible and _available():
		next_first = index==1
		interact()


func _select(index: int) -> void:
	slot = posmod(index,3)
	_aim = Vector2.ZERO
	_look = Vector2.ZERO


func _adjust(to: int) -> void:
	adjusted = clampi(to,0,4)
	ready_at = elapsed+absf(raised-float(adjusted)/4.)*1.14+.26


func _wind(to: int) -> void:
	ticks = clampi(to,ticks,8)
	ready_at = elapsed+(ticks-angle*8.)*.46+.42


func _input(event: InputEvent) -> void:
	if ended or not is_visible_in_tree():
		return
	var extra: bool = (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE) or (
			event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT) or (
			event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_X)
	var down: bool = event.is_action_pressed("ui_down") or (event is InputEventMouseButton and event.pressed
			and event.button_index==MOUSE_BUTTON_WHEEL_DOWN)
	var up: bool = event.is_action_pressed("ui_up") or (event is InputEventMouseButton and event.pressed
			and event.button_index==MOUSE_BUTTON_WHEEL_UP)
	var right := event.is_action_pressed("ui_right")
	var left := event.is_action_pressed("ui_left")
	if part in [Beat.FLY,Beat.KEEP] and extra:
		if _available():
			_actions.hide()
			_repeat = elapsed
			_tick = -1
			ready_at = elapsed+2.01
	elif part in [Beat.TRAY,Beat.ALIGN,Beat.WIND] and (up or down or right or left):
		if _available():
			if part==Beat.TRAY:
				_select(slot+(1 if down or right else -1))
			elif part==Beat.ALIGN:
				_adjust(adjusted+(1 if up or right else -1))
			elif (down or right) and ticks<8:
				_wind(ticks+1)
	else:
		super(event)
		return
	get_viewport().set_input_as_handled()


func look(turn: Vector2) -> void:
	if ended or turn.is_zero_approx():
		return
	if GameState.flag("invert_y"):
		turn.y *= -1.
	var cap := Vector2(.08,.042) if part in [Beat.HOME,Beat.GIVE,Beat.LESSON] else Vector2(.018,.012)
	_aim = (_aim+turn).clamp(-cap,cap)


func _dialogue(before: float) -> void:
	if line:
		speech = elapsed-_voice_at
		if speech>=float(_voice.seconds):
			_role.text = ""
			_caption.text = ""
			line = 0
	for cue: Array in VOICES.get(part,[]):
		if before<cue[0] and elapsed>=cue[0]:
			_voice_at = elapsed
			speech = .0
			line = 640+int(cue[1])
			_voice = words.lines[cue[1]-1]
			_role.text = str(_voice.speaker).to_upper()
			_caption.text = _voice.text
			ready_at = maxf(ready_at,elapsed+float(_voice.seconds)+.53)
			sound.say(line,_voice.clip)


func _mouth() -> float:
	if not line:
		return .0
	var levels: Array = _voice.levels
	var frame := speech*20.
	var i := mini(levels.size()-1,int(frame))
	var strength := lerpf(levels[i],levels[mini(i+1,levels.size()-1)],frame-i)*.01
	return preload("res://src/rendering/performance84.gd").speaker_level(self,strength)


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	var dt := clampf(delta,.0,.1)
	var before := elapsed
	elapsed += dt
	clock += dt
	sound.left = maxf(.0,sound.left-dt)
	if movement.length_squared()>.016 and part not in [Beat.TRAY,Beat.ALIGN,Beat.WIND]:
		look(movement.limit_length()*dt*.34)
	_look = _look.lerp(_aim,1.-exp(-dt*9.))
	for cue: Array in FOLEY.get(part,[]):
		if before<cue[0] and elapsed>=cue[0]:
			sound.cue(cue[1])
	_dialogue(before)
	_animate(dt)
	_shot(dt)
	_present()


func _present() -> void:
	if not shop.is_inside_tree():
		return
	_chapter.modulate.a = 1.-smoothstep(3.43,4.57,clock)
	_black.modulate.a = 1.-smoothstep(.0,1.14,clock)
	_cue.visible = _available()
	_hint.visible = _cue.visible and part in [Beat.TRAY,Beat.ALIGN,Beat.WIND,Beat.FLY,Beat.KEEP]
	_cue.text = words.prompts[part]
	if not line:
		_role.text = ""
		_caption.text = ""
		if _cue.visible:
			match part:
				Beat.TRAY:
					_role.text = words.items[slot]+"   ·   "+words.detail[slot]
					_hint.text = words.search
					if slot!=2:
						_cue.text = words.select
				Beat.ALIGN:
					_role.text = words.fixed if adjusted==4 else words.fit+"    ·    "+str(adjusted)+" / 4"
					_hint.text = words.wing
					if adjusted==4:
						_cue.text = words.prompts[5]
				Beat.PRESS:
					_cue.text = words.prompts[6]
				Beat.CHECK:
					_cue.text = words.prompts[7]
				Beat.LESSON:
					_cue.text = words.prompts[8]
				Beat.WIND:
					_hint.text = words.key if ticks<8 else ""
					_role.text = words.done if ticks==8 else words.turns[ticks]+"  /  2"
					if ticks>=4:
						_cue.text = words.once if ticks<8 else words.prompts[9]
				Beat.FLY:
					_cue.text = words.prompts[10]
					_hint.text = words.replay
				Beat.GIVE:
					_cue.text = words.watch
				Beat.KEEP:
					_cue.hide()
					if not _actions.visible:
						_actions.show()
						if _previous_mouse>=0:
							Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
						buttons[0].grab_focus()
					_hint.text = words.replay
	if _noise.visible:
		_noise.text = words.get(sound.caption,words.air) if sound.left>0. else words.air


func _wings() -> float:
	var t := elapsed-_repeat
	var duration := 1.8
	var height := 1.
	if _repeat<.0:
		match part:
			Beat.CHECK:
				t = elapsed-.6
				duration = .9
				height = .43
			Beat.FLY:
				t = elapsed-.41
				duration = 5.4
			Beat.GIVE:
				t = elapsed-5.67
			Beat.KEEP:
				t = elapsed-.12
				duration = 3.6
			_:
				return .0
	if t<.0 or t>=duration:
		return .0
	var pulse := int(t/.225)
	if pulse!=_tick:
		_tick = pulse
		sound.cue("wood")
	return height*pow(sin(PI*t/.45),2.)*smoothstep(.0,.13,t)*(1.-smoothstep(duration-.32,duration,t))


func _animate(dt: float) -> void:
	preload("res://src/rendering/performance84.gd").mark(self,str(_voice.get("clip","")) if line and not still else "",speech,sound.voice)
	var t := .0 if still else clock
	home.sample(t)
	var open := smoothstep(.44,2.88,elapsed) if part==Beat.OPEN else float(part>Beat.OPEN)
	lift = smoothstep(.67,3.64,elapsed) if part==Beat.LIFT else float(part>Beat.LIFT)
	gift = smoothstep(.56,6.41,elapsed) if part==Beat.GIVE else float(part>Beat.GIVE)
	var support := Shop.support106(gift,still)
	var mount := Shop.handover(gift,support.z) if part>=Beat.GIVE else Shop.unpack(lift)
	raised = move_toward(raised,float(adjusted)/4.,dt/1.14)
	angle = move_toward(angle,float(ticks)/8.,dt/3.68)
	var driven := int(angle*8.+.0001)
	if driven>_driven:
		_driven = driven
		sound.cue("wind")
	var pin := smoothstep(2.42,3.06,elapsed) if part==Beat.PRESS else float(part>Beat.PRESS)
	shop.pose(open,mount,raised,pin,angle,_wings())
	shop.tit.basis = Basis(Vector3.BACK,-support.w)
	match part:
		Beat.OPEN:
			shop.unhook(open)
		Beat.LIFT:
			shop.carry(clampf(elapsed/4.29,.0,1.))
		Beat.TRAY:
			shop.show_tray(slot,t)
		Beat.ALIGN:
			shop.support_wing(raised,smoothstep(.0,1.1,elapsed))
		Beat.PRESS:
			shop.press(clampf(elapsed/4.,.0,1.),pin)
		Beat.WIND:
			var hold := 1.-smoothstep(7.62,8.,8.*angle)
			shop.crank(angle,hold*smoothstep(.0,1.17,elapsed))
	var mouth := _mouth()
	var look_at_other := 1.-smoothstep(2.61,4.84,elapsed) if part==Beat.HOME else .0
	if part==Beat.LESSON:
		look_at_other = 1.-smoothstep(2.63,4.12,elapsed)
	elif part==Beat.GIVE:
		look_at_other = smoothstep(.0,1.31,elapsed)*(1.-smoothstep(2.59,3.81,elapsed))
	elif part==Beat.KEEP:
		look_at_other = smoothstep(2.82,4.31,elapsed)
	var smile := .38 if part<Beat.FLY else .92
	pair.work_hand(part in [Beat.OPEN,Beat.LIFT,Beat.ALIGN,Beat.PRESS,Beat.WIND])
	pair.sample(t,mount,gift,mouth if line in [642,644,646,648] else .0,
			mouth if line in [641,643,645,647] else .0,look_at_other,smile,still)


func _shot(dt: float) -> void:
	var aim := Vector3(_look.x,-_look.y,.0)
	var bird := shop.tit.position
	match part:
		Beat.HOME:
			var near := .61 if still else smoothstep(.4,6.16,elapsed)
			home.frame(Vector3(.38,1.369,2.37).lerp(Vector3(.113,1.24,1.54),near),
					Vector3(-.052,1.009,.0)+aim,lerpf(29.6,32.6,near),.101,.29)
		Beat.OPEN:
			var q := .62 if still else smoothstep(.42,4.23,elapsed)
			home.frame(Shop.BASE+Vector3(.191,.579,.602).lerp(Vector3(.062,.551,.656),q),
					Shop.BASE+Vector3(.0,lerpf(.123,.201,q),.0)+aim,35.9,.069,.11)
		Beat.LIFT:
			var v := smoothstep(3.42,5.94,elapsed) if not still else float(elapsed>=3.88)
			home.frame(bird+Vector3(.142,.456,.463).lerp(Vector3(.026,.158,.332),v),
					bird+Vector3(.0,.082,.0)+aim,lerpf(33.,30.,v),.089,.052)
		Beat.TRAY:
			_focus_slot = _focus_slot.lerp(Shop.OBJECTS[slot],1. if still else 1.-exp(-dt*7.7))
			var recede := 1. if still else smoothstep(.11,4.76,elapsed)
			var p := Shop.BASE+_focus_slot
			home.frame(p+Vector3(.028,.298,.128).lerp(Vector3(.008,.127,.039),recede),
					p+aim*.32,34.,.086,.034)
		Beat.ALIGN:
			home.frame(bird+Vector3(.046,.179,.269),bird+Vector3(.012,.082,.022)+aim,29.4,.118,.043)
		Beat.PRESS:
			var zoom := 1. if still else smoothstep(.74,2.83,elapsed)
			home.frame(bird+Vector3(-.034,.261,.362).lerp(Vector3(-.041,.139,.176),zoom),
					bird+Vector3(.038,.076,.031).lerp(Shop.Tit.HINGE,zoom)+aim*.36,30.,.105,.018)
		Beat.CHECK:
			home.frame(bird+Vector3(-.112,.154,.298),bird+Vector3(.0,.08,.0)+aim,32.,.096,.043)
		Beat.LESSON:
			home.frame(Vector3(.47,1.091,1.36),Vector3(-.042,1.162,-.153)+aim,25.44,.113,.17)
		Beat.WIND:
			home.frame(bird+Vector3(-.077,.106,.251),bird+Vector3(.0,.022,.042)+aim*.51,24.3,.147,.033)
		Beat.FLY:
			if elapsed<2.91:
				home.frame(bird+Vector3(-.174,.195,.242),bird+Vector3(.0,.088,.0)+aim,32.3,.081,.072)
			else:
				home.frame(Vector3(-.26,.932,.927),Vector3(.195,.974,.0)+aim,26.6,.096,.32)
		Beat.GIVE:
			var zoom := .0 if still else smoothstep(2.19,4.97,elapsed)
			var eye := Vector3(-.27,1.195,1.53).lerp(Vector3(.276,1.086,.976),zoom)
			var point := Vector3(-.024,1.078,.0).lerp(bird+Vector3(.0,.103,.0),zoom)
			home.frame(eye,point+aim,lerpf(31.3,25.6,zoom),.075,.23)
		Beat.KEEP:
			var near := .6 if still else smoothstep(.0,4.61,elapsed)
			home.frame(Vector3(.371,1.018,.785).lerp(Vector3(.182,1.164,1.374),near),
					Vector3(.235,.995,-.04).lerp(Vector3(-.045,1.09,-.063),near)+aim,31.61,.083,.194)
