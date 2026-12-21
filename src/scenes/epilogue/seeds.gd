extends "res://src/scenes/epilogue/porridge.gd"
## A second errand on the same walk. No extra record in the evidence or save file.
const Farewell := preload("res://src/scenes/epilogue/farewell.gd")
const Rain := preload("res://src/scenes/epilogue/first_rain.gd")
const Mail := preload("res://src/scenes/epilogue/road_mail.gd")
const Reply := preload("res://src/scenes/epilogue/reply.gd")
const Boy := preload("res://src/rendering/seed_walk.gd")
const Bed := preload("res://src/rendering/seed_bed.gd")
const Hands := preload("res://src/rendering/plant_hands.gd")
const SoilSound := preload("res://src/rendering/seed_audio.gd")
const STORY := "res://assets/data/seeds.json"
enum Part { CAMP, POCKET, PICK, PATH, DIG, SOW, COVER, WATER, MARK, RETURN, VISIT }
const WORK := ["dig","sow","cover","water","mark"]
const LENGTH := [3.7,4.5,3.54,4.26,3.48]
const WALK := 7.1
const RUSTLE := {
	Part.POCKET:[[2.83,"cloth"]],
	Part.DIG:[[.78,"dirt"],[1.82,"dirt"]],
	Part.SOW:[[1.42,"pip"],[2.02,"pip"],[2.62,"pip"]],
	Part.COVER:[[.87,"cover"],[2.07,"cover"]],
	Part.WATER:[[.53,"cup"],[1.58,"water"]],
	Part.MARK:[[1.53,"stick"]]
}
var by_bench := false
var send_off := false
var goodbye: Farewell
var night_plot := -1
var rain: Rain
var mail: Mail
var letter_plot := -1
var postscript := -1
var next_letter := false
var write_reply := false
var next_reply := false
var next_years := false
var reply: Reply
var invitation: String = Farewell.copy().invite
var tale := story()
var part := Part.CAMP
var plot := -1
var planted := false
var bed: Bed
var hands: Hands
var bundle: Boy
var _rate := 0.
var _before := Vector2.ZERO


static func story() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(STORY))


func _ready() -> void:
	if send_off or night_plot>=0 or letter_plot>=0:
		var caption := Reply.story() if write_reply else Mail.copy() if letter_plot>=0 else (
				Rain.copy() if night_plot>=0 else Farewell.copy())
		words = words.duplicate()
		words.where = caption.where
		words.entry = caption.entry
	elif by_bench:
		words = words.duplicate()
		words.where = tale.where
		words.entry = tale.entry
	super()
	if send_off or night_plot>=0 or letter_plot>=0:
		_start(Step.DONE)
		planted = true
		plot = maxi(0,plot) if send_off else maxi(letter_plot,night_plot)
		bed = Bed.new()
		world.add_child(bed)
		bed.position = Clearing.BEDS[plot]
		bed.rotation.y = PI
		bed.sample(1.,1.,1.,1.,1.,still)
		if write_reply:
			reply = Reply.new()
			reply.begin_reply(self,bed)
		elif letter_plot>=0:
			mail = Mail.new()
			mail.begin(self,bed,postscript)
		elif night_plot>=0:
			_night()
		else:
			_depart()
	elif by_bench:
		_start(Step.DONE)
		_lifted = -35.
		_invite()
		_present()


func _start(to: Step) -> void:
	super(to)
	if to==Step.DONE:
		_skip = -1


func _at_bench() -> bool:
	return step==Step.DONE and not planted and talking<0 and guided<0 and (
			near(Place.FAMILY) and target()==Place.FAMILY)


func _at_marker() -> bool:
	if not planted or talking>=0 or guided>=0:
		return false
	var d := Vector2(bed.position.x,bed.position.z)-walking
	return d.length()<1.74 and cos(d.angle()+yaw+PI*.5)>.74


func _invite() -> void:
	_cast = tale.lines
	_line_base = 200
	bundle = Boy.new()
	bundle.prepare(world.family.boy)
	_begin(Part.POCKET)


func _send_off_here() -> bool:
	return planted and talking<0 and guided<0 and near(Place.FAMILY) and target()==Place.FAMILY


func _depart() -> void:
	goodbye = Farewell.new()
	goodbye.begin(self,bed,bundle)


func _night() -> void:
	_actions.hide()
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	goodbye = null
	rain = Rain.new()
	rain.begin(self,bed)


func finish() -> void:
	if reply and not ended:
		reply.sound.player.stop()
	if rain and not ended:
		rain.audio.stop()
	super()


func _input(event: InputEvent) -> void:
	if reply and not ended and is_visible_in_tree() and reply.draw_event(event):
		get_viewport().set_input_as_handled()
		return
	super(event)


func look(turn: Vector2) -> void:
	if reply:
		reply.look(turn)
	elif mail:
		mail.look(turn)
	elif rain:
		rain.look(turn)
	elif part==Part.CAMP and not goodbye:
		super(turn)


func _limit(p: Vector2) -> Vector2:
	var point := super(p)
	if planted:
		var center := Vector2(bed.position.x,bed.position.z)
		var offset := point-center
		if offset.length_squared()<.23:
			var direction := offset.normalized() if not offset.is_zero_approx() else Vector2.UP
			point = super(center+direction*.48)
	return point


func interact() -> void:
	if ended:
		return
	if reply:
		reply.interact()
		return
	if mail:
		mail.interact()
		return
	if rain:
		rain.interact()
		return
	if goodbye:
		goodbye.interact()
		return
	if part==Part.CAMP:
		if _send_off_here():
			_depart()
		elif _at_bench():
			_invite()
		elif _at_marker():
			_before = Vector2(yaw,pitch)
			_begin(Part.VISIT)
		else:
			super()
		return
	if elapsed<ready_at:
		return
	match part:
		Part.PATH: _begin(Part.DIG)
		Part.DIG: _begin(Part.SOW)
		Part.SOW: _begin(Part.COVER)
		Part.COVER: _begin(Part.WATER)
		Part.WATER: _begin(Part.MARK)
		Part.MARK: _begin(Part.RETURN)
		Part.VISIT:
			yaw = _before.x
			pitch = _before.y
			_release(false)


func answer(i: int) -> void:
	if ended or i not in [0,1]:
		return
	if reply:
		if reply.part==Reply.Part.GIVE and _actions.visible:
			next_years = i==1
			finish()
		else:
			reply.choose(i)
	elif mail:
		if mail.beat==Mail.Beat.BUD and _actions.visible:
			next_reply = i==1
			finish()
		else:
			mail.choose(i)
	elif rain:
		if rain.beat==Rain.Beat.ECHO and _actions.visible:
			next_letter = i==1
			finish()
	elif goodbye:
		if goodbye.beat==Farewell.Beat.MARKER and _actions.visible:
			if i==1:
				_night()
			elif i==0:
				finish()
		else:
			goodbye.choose(i)
	elif part==Part.CAMP:
		super(i)
	elif part==Part.PICK and not ended and i in [0,1]:
		plot = i
		_actions.hide()
		if _previous_mouse>=0:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		bed = Bed.new()
		world.add_child(bed)
		bed.position = Clearing.BEDS[i]
		bed.rotation.y = PI
		hands = Hands.new()
		world.add_child(hands)
		hands.transform = bed.transform
		bundle.head_for(bed.position)
		_begin(Part.PATH)


func _begin(to: Part) -> void:
	_reset_beat()
	part = to
	_rate = 0.
	match part:
		Part.POCKET:
			_say(1,1.26)
			_say(2,.76)
			_say(3)
			_say(4,.59)
			_say(5,.8)
			_say(6)
		Part.PICK:
			_question.text = tale.lines[5].text
			for i in 2:
				MenuStyle.set_text(buttons[i],tale.places[i])
			_actions.show()
			if _previous_mouse>=0:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			buttons[0].grab_focus()
		Part.PATH:
			_say(7+plot,.65)
			ready_at = maxf(ready_at,WALK)
			_say(9,.41)
		Part.DIG:
			_say(10,3.12)
		Part.SOW:
			bundle.carrying = false
			_say(11,1.32)
			_say(12,1.26)
		Part.COVER:
			_say(13,2.52)
		Part.WATER:
			_say(14,3.67)
			_say(15,.71)
		Part.MARK:
			_say(16,4.33)
			_say(17,1.13)
			_say(18,.87)
		Part.RETURN:
			ready_at = 1.36
		Part.VISIT:
			ready_at = .71
	if not _queue.is_empty():
		ready_at += .52
	if part>=Part.DIG and part<=Part.MARK:
		ready_at = maxf(ready_at,LENGTH[part-Part.DIG])


func _release(leave: bool) -> void:
	if leave:
		bundle.back()
		planted = true
		walking = STOPS[Place.FAMILY]
		yaw = -PI*.5-_bearing(Place.FAMILY)
		pitch = -.15
	_cast = meal.lines
	_line_base = 100
	part = Part.CAMP
	_reset_beat()
	_present()


func _follow_up(back: String, invite := "") -> void:
	_cue.hide()
	if _actions.visible:
		return
	_question.text = ""
	MenuStyle.set_text(buttons[0],back)
	if invite.is_empty():
		invite = Reply.story().invite if mail else (Mail.copy().invite if rain else Rain.copy().invite)
	MenuStyle.set_text(buttons[1],invite)
	_actions.show()
	if _previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	buttons[0].grab_focus()


func advance(delta: float, movement: Vector2) -> void:
	if ended:
		return
	if reply:
		reply.advance(delta,movement)
		if reply.part==Reply.Part.GIVE and elapsed>=ready_at:
			_follow_up(reply.info.prompts[Reply.Part.GIVE],reply.info.later)
		return
	if mail:
		mail.advance(delta,movement)
		if mail.beat==Mail.Beat.BUD and elapsed>=ready_at:
			_follow_up(mail.info.prompts[Mail.Beat.BUD])
		return
	if rain:
		rain.advance(delta,movement)
		if rain.beat==Rain.Beat.ECHO and elapsed>=ready_at:
			_follow_up(rain.text.prompts[Rain.Beat.ECHO])
		return
	if goodbye:
		goodbye.advance(delta)
		if goodbye.beat==Farewell.Beat.MARKER and elapsed>=ready_at:
			postscript = goodbye.decision
			_follow_up(goodbye.text.finish)
		return
	if part==Part.CAMP:
		super(delta,movement)
		return
	var dt := clampf(delta,0.,.1)
	clock += dt
	var prev := elapsed
	elapsed += dt
	sound.sample(dt,5.,smoothstep(0.,.62,clock))
	for cue: Array in RUSTLE.get(part,[]):
		if prev<cue[0] and elapsed>=cue[0]:
			SoilSound.play(sound,cue[1])
	_dialogue()
	if part==Part.POCKET and elapsed>=ready_at:
		_begin(Part.PICK)
	elif part==Part.RETURN and elapsed>=ready_at:
		_release(true)
		return
	_present()


func _present() -> void:
	if part==Part.CAMP:
		super()
		if _cue.visible:
			if _send_off_here():
				_cue.text = invitation
			elif _at_bench():
				_cue.text = tale.invite
			elif _at_marker():
				_cue.text = tale.visit
		return
	world.live(clock,line,speech)
	_dish()
	_chapter.modulate.a = 1.-smoothstep(2.5,3.81,clock)
	_black.modulate.a = 1.-smoothstep(0.,.61,clock)
	_cue.visible = part>=Part.PATH and part!=Part.RETURN and elapsed>=ready_at
	if _cue.visible:
		_cue.text = tale.stand if part==Part.VISIT else tale.prompts[part-Part.PATH]
	if _noise.visible:
		_noise.text = tale.get(sound.caption,words.get(sound.caption,"")) if sound.left>0. else words.breeze
	if part!=Part.VISIT:
		_pose_boy()
	if part>=Part.PATH:
		_soil()
	_camera_seed()


func _pose_boy() -> void:
	var walking_now := 0.
	var hold := 0.
	var gaze := .79
	var joy := .43
	var voice := 0.
	if line>=201 and _cast[line-201].role=="boy":
		voice = _voice()
	match part:
		Part.POCKET:
			hold = smoothstep(2.15,3.63,elapsed)*(1.-smoothstep(9.8,11.,elapsed))
			gaze = .79*hold
		Part.PICK:
			gaze = .14
		Part.PATH:
			var u := clampf(elapsed/WALK,0.,1.)
			bundle.travel(u)
			if not still:
				walking_now = smoothstep(.015,.13,u)*(1.-smoothstep(.85,1.,u))
			if bundle.distance>bundle.footfall*.47+.23:
				bundle.footfall += 1
				sound.step(false)
			gaze = .23+.49*smoothstep(.83,1.,u)
		Part.DIG:
			hold = smoothstep(2.48,3.47,elapsed)
		Part.MARK:
			gaze = .84*(1.-smoothstep(3.43,4.87,elapsed))
			joy = .12+.46*smoothstep(0.,.91,speech) if line==218 else .13
	bundle.pose(0. if still else clock,voice,hold,walking_now,gaze,joy)


func _soil() -> void:
	var index := part-Part.DIG
	var p := [0.,0.,0.,0.,0.]
	for i in p.size():
		if index>i:
			p[i] = 1.
		elif index==i:
			_rate = clampf(elapsed/LENGTH[i],0.,1.)
			p[i] = _rate
	bed.sample(p[0],p[1],p[2],p[3],p[4],still)
	var moving := index>=0 and index<5 and _rate<1.
	hands.sample(WORK[index] if moving else "",_rate,still)


func _camera_seed() -> void:
	var boy := bundle.child
	var t := elapsed
	var face := boy.face()
	match part:
		Part.POCKET:
			if t>=3.88 and t<8.24:
				var p := bundle.global_position
				_lens(p+Vector3(.048,.258,.217),p,29.)
			else:
				var shot := Vector3(-.25,1.24,-3.39)
				var aim := Vector3(-.402,.993,-4.756)
				_lens(shot,aim,30.,1. if by_bench else smoothstep(0.,.76,t))
		Part.PICK:
			_lens(Vector3(-.27,1.179,-3.57),Vector3(-.453,1.029,-4.787),31.)
		Part.PATH:
			var u := clampf(elapsed/WALK,0.,1.)
			var p := boy.global_position
			if u<.24:
				var eye := Vector3(-2.51,1.35,-3.04)
				_lens(eye,p+Vector3(0,.82,0),43.)
			elif u<.86:
				var offset := Vector3(-.42,1.28,-2.05)
				var eye := p+offset if not still else Vector3(-.16,1.47,-3.09)
				_lens(eye,p+Vector3(-.18,.61,.68) if not still else bed.position+Vector3.UP*.71,
						43. if not still else 57.)
			else:
				var eye := bed.position+Vector3(-.31,1.09,-1.61)
				if plot==1:
					eye = bed.position+Vector3(1.05,1.10,-1.62)
				_lens(eye,bed.position+Vector3(.26,.64,.09),44.)
		Part.RETURN:
			var opacity := smoothstep(.0,.54,t)*(1.-smoothstep(.78,1.32,t))
			if t>.66:
				bundle.back()
				world.camera.transform = Transform3D(Basis(Vector3.RIGHT,-.15),Vector3(-.08,EYE,-2.91))
				world.camera.fov = 62.
			_black.modulate.a = opacity
		Part.VISIT:
			_lens(bed.to_global(Vector3(-.37,.431,.681)),bed.to_global(Vector3(.03,.16,0)),36.,smoothstep(0.,.6,t))
		_:
			if (part==Part.MARK and t>3.97) or (part==Part.WATER and t>4.38):
				var eye := bed.position+Vector3(-.08,1.02,-.88)
				_lens(eye,face-Vector3.UP*.068,27.)
			elif part==Part.SOW and t>4.12:
				_lens(bed.to_global(Vector3(-.057,.248,.085)),bed.to_global(Vector3(.0,.034,0.)),32.)
			elif part==Part.DIG and t>3.95:
				_lens(bed.to_global(Vector3(-.071,.432,.256)),bed.to_global(Vector3(-.03,.057,0)),37.)
			else:
				var goal := bed.to_global(Vector3(.04,.155,0.) if part==Part.MARK else Vector3(0.,.068,0.))
				var eye := bed.to_global(Vector3(0.,.74,.58))
				_lens(eye,goal,46.,smoothstep(0.,.32,t))
