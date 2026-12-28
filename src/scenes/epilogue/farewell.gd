extends RefCounted
## The walk owns the only camp, audio bus and choice controls. Replaying a
## farewell always has a fresh copy of the satchel, even from a legacy save.
const Camp := preload("res://src/scenes/epilogue/porridge.gd")
const Boy := preload("res://src/rendering/seed_walk.gd")
const Mother := preload("res://src/rendering/camp_mother.gd")
const Pack := preload("res://src/rendering/evac_pack.gd")
const Gift := preload("res://src/rendering/float_gift.gd")
const Transfer := preload("res://src/rendering/transfer106.gd")
const TOUCH := 1.32
const OVERLAP := .38
const Yard := preload("res://src/rendering/yard.gd")
const Effects := preload("res://src/rendering/farewell_audio.gd")
const STORY := "res://assets/data/farewell.json"
enum Beat { NEWS, SHAWL, CUP, TIE, OPEN, CHOICE, GIVE, KEEP, PROMISE, LEAVE, EMPTY, MARKER }
const CART := Vector3(-2.77,.013,1.97)
const PLACE := Vector3(.665,.46,-5.22)
const CUES := {
	Beat.NEWS:[[.32,"wheel"]],
	Beat.SHAWL:[[.72,"cloth"],[2.41,"soft"]],
	Beat.CUP:[[.73,"cup"],[2.49,"enamel"]],
	Beat.TIE:[[.92,"cord"],[2.72,"clasp"]],
	Beat.OPEN:[[1.25,"clasp"],[2.27,"cloth"]],
	Beat.GIVE:[[1.13,"soft"]],
	Beat.KEEP:[[1.55,"cloth"],[2.87,"clasp"]],
	Beat.LEAVE:[[.32,"creak"],[1.33,"cloth"],[9.66,"wheel"]]
}
var f: Camp
var bed: Node3D
var actor: Boy
var pack := Pack.new()
var gift := Gift.new()
var text := copy()
var beat := Beat.NEWS
var decision := -1
var delivered := false
var cart := false
var foot := 0


static func copy() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(STORY))


func begin(camp: Camp, spot: Node3D, helper: Boy) -> void:
	f = camp
	bed = spot
	actor = helper
	if actor==null:
		actor = Boy.new()
		actor.prepare(f.world.family.boy)
	actor.back()
	actor.distance = 0.
	f.bowl.hide()
	f.world.family.served = false
	if f.world.stations.contact:
		f.world.stations.contact.hide()
	cart = Yard.place(f.world,"cart",CART,PI*.5,false)
	f.world.add_child(pack)
	pack.position = PLACE
	f.world.add_child(gift)
	f._cast = text.lines
	f._line_base = 300
	_next(Beat.NEWS)
	present()


func interact() -> void:
	if f.ended or f.elapsed<f.ready_at:
		return
	match beat:
		Beat.NEWS: _next(Beat.SHAWL)
		Beat.SHAWL: _next(Beat.CUP)
		Beat.CUP: _next(Beat.TIE)
		Beat.TIE: _next(Beat.OPEN)
		Beat.GIVE,Beat.KEEP: _next(Beat.PROMISE)
		Beat.PROMISE: _next(Beat.LEAVE)
		Beat.EMPTY: _next(Beat.MARKER)
		Beat.MARKER: f.finish()


func choose(which: int) -> void:
	if f.ended or beat!=Beat.CHOICE or which not in [0,1]:
		return
	decision = which
	f._actions.hide()
	if f._previous_mouse>=0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_next(Beat.GIVE if decision==0 else Beat.KEEP)


func _next(to: Beat) -> void:
	f._reset_beat()
	beat = to
	match beat:
		Beat.NEWS:
			f._say(1,1.21)
			f._say(2,.54)
			f._say(3,.51)
			f._say(4,.59)
			f._say(5,.56)
		Beat.SHAWL:
			f._say(6,3.54)
			f._say(7,.42)
		Beat.CUP:
			f._say(8,3.33)
		Beat.TIE:
			f._say(9,3.67)
		Beat.OPEN:
			pack.wear(true)
			f._say(10,.46)
			f._say(11,.49)
			f._say(12,.54)
		Beat.CHOICE:
			f._question.text = text.question
			for i in 2:
				MenuStyle.set_text(f.buttons[i],text.answers[i])
			f._actions.show()
			if f._previous_mouse>=0:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			f.buttons[0].grab_focus()
		Beat.GIVE:
			f._say(13,.33)
			f._say(14,.67)
			f._say(15,.68)
		Beat.KEEP:
			f._say(16,.54)
			f._say(17,.82)
		Beat.PROMISE:
			f._say(18,.93)
			f._say(19,.74)
			f._say(20,.64)
			f._say(21,.65)
			f._say(22,.88)
		Beat.LEAVE:
			f._say(23,2.14)
		Beat.EMPTY:
			f.ready_at = 2.67
		Beat.MARKER:
			f.ready_at = 3.65
	if not f._queue.is_empty():
		f.ready_at += .52


func advance(delta: float) -> void:
	var dt := clampf(delta,0.,.1)
	f.clock += dt
	var prev := f.elapsed
	f.elapsed += dt
	f.sound.sample(dt,5.,smoothstep(0.,.61,f.clock))
	for cue: Array in CUES.get(beat,[]):
		if prev<cue[0] and f.elapsed>=cue[0]:
			Effects.play(f.sound,cue[1])
	f._dialogue()
	if beat==Beat.OPEN and f.elapsed>=f.ready_at:
		_next(Beat.CHOICE)
	if beat==Beat.GIVE and f.elapsed>=TOUCH and not delivered:
		delivered = gift.satchel.remove_item(Gift.QUILL.id)
	if beat==Beat.LEAVE:
		if f.elapsed>2.16+foot*.42 and foot<21:
			f.sound.step(false)
			f.sound.foot.volume_db = -9.-foot*.54
			foot += 1
		if f.elapsed>=11.4:
			_next(Beat.EMPTY)
	if beat==Beat.MARKER and prev<.82 and f.elapsed>=.82:
		if decision==1:
			f.sound.cue("flute")
			f.sound.foley.volume_db = -22.
		else:
			Effects.play(f.sound,"river")
	present()


func present() -> void:
	f.world.live(f.clock,f.line,f.speech)
	f._chapter.modulate.a = 1.-smoothstep(2.58,3.88,f.clock)
	f._black.modulate.a = 1.-smoothstep(0.,.61,f.clock)
	if beat==Beat.LEAVE:
		f._black.modulate.a = smoothstep(10.73,11.38,f.elapsed)
	if beat==Beat.EMPTY:
		f._black.modulate.a = 1.-smoothstep(.0,.73,f.elapsed)
	if beat==Beat.MARKER:
		f._black.modulate.a = smoothstep(0.,.32,f.elapsed)*(1.-smoothstep(.38,.86,f.elapsed))
	var cue := ""
	if f.elapsed>=f.ready_at:
		match beat:
			Beat.NEWS,Beat.SHAWL,Beat.CUP,Beat.TIE: cue = text.tasks[beat]
			Beat.GIVE,Beat.KEEP: cue = text.farewell
			Beat.PROMISE: cue = text.watch
			Beat.EMPTY: cue = text.visit
			Beat.MARKER: cue = text.finish
	f._cue.text = cue
	f._cue.visible = not cue.is_empty()
	if f._noise.visible:
		f._noise.text = text.get(f.sound.caption,f.words.get(f.sound.caption,"")) if f.sound.left>0. else f.words.breeze
	var depart := f.elapsed if beat==Beat.LEAVE else -1.
	var who: String = f._cast[f.line-301].role if f.line>300 else ""
	var voice := f._voice()
	f.world.family.mother.farewell(f.clock,who,voice,f.still,depart,beat>=Beat.EMPTY)
	_family(depart,voice if who=="boy" else 0.)
	_view()


func _family(depart: float, voice: float) -> void:
	var child := actor.child
	var t := f.elapsed
	child.visible = beat<Beat.EMPTY
	pack.visible = child.visible
	if not child.visible:
		gift.hide()
		return
	var quiet := 0. if f.still else f.clock
	var gait := 0.
	var gaze := .08
	if beat<=Beat.TIE:
		var u := clampf(t/3.62,0.,1.)
		pack.sample(u if beat==Beat.SHAWL else float(beat>Beat.SHAWL),
				u if beat==Beat.CUP else float(beat>Beat.CUP),u if beat==Beat.TIE else 0.,f.still)
		gaze = .41 if beat!=Beat.NEWS else .12
	if beat==Beat.OPEN or beat==Beat.CHOICE:
		gaze = .63
	if beat==Beat.LEAVE:
		var point := Mother.trail(depart)
		var distance := maxf(0.,point.z-.25)
		var head_start := smoothstep(.96,2.31,depart)
		var turn := Mother.toward_cart(point)
		child.position = turn*Vector3(-.51+.16*head_start,.0,.275+distance)
		child.rotation.y = lerpf(.205,.0,head_start)+turn.basis.get_euler().y
		actor.distance = distance+.87*turn.basis.get_euler().y
		gait = 0. if f.still else smoothstep(2.,2.44,depart)*(1.-smoothstep(10.57,11.,depart))
		gaze = .02
	if decision==0 and beat==Beat.GIVE:
		gaze = .73*(1.-smoothstep(1.81,3.41,t))
	var smile := .14 if beat<Beat.PROMISE else .29
	if beat==Beat.PROMISE and f.line in [320,321]:
		smile = .78
	actor.stride(quiet,voice,gait,gaze,smile)
	if beat>=Beat.OPEN:
		pack.global_transform = child._body.global_transform*Pack.ON_BACK
	child.toy.visible = decision!=0 or beat<Beat.GIVE
	if child.toy.visible:
		child._hold(0,0.)
		child._hold(1,0.)
	match beat:
		Beat.OPEN:
			gift.present(smoothstep(1.94,4.52,t),quiet,f.still)
		Beat.CHOICE:
			gift.present(1.,quiet,f.still)
		Beat.KEEP:
			gift.present(1.-smoothstep(.14,2.37,t),quiet,f.still)
			if t>3.18:
				gift.hide()
	if decision==0:
		_give_float(t if beat==Beat.GIVE else 3.,f.still)


func _give_float(t: float, still: bool) -> void:
	var child := actor.child
	var support := Transfer.sample(t,TOUCH,OVERLAP,.015,still)
	var grip := Transfer.pressures((t-TOUCH)/OVERLAP)
	var roll := Basis(Vector3.BACK,-support.w)
	var extend := smoothstep(.0,1.25,t)*(1.-smoothstep(1.53,2.66,t))
	var at := child._body.transform*Vector3(.0,.204+.034*extend,.183+.133*extend)
	at.y -= support.z
	# Both mittens follow the shaft, including its slight incline.
	var shaft := Basis(Vector3.BACK,Gift.LEVEL).y
	for i in 2:
		var point := shaft*((i*2-1)*.063)+Vector3(.0,-.022,.002)
		actor._support(i,at+roll*point,roll,grip.y,.14+.22*support.y)
	var reach := smoothstep(.0,TOUCH,t)
	var lower := smoothstep(TOUCH+OVERLAP,2.16,t)
	gift.transfer(child.to_global(at),reach,lower,child.rotation.y,grip.x,roll)


func _faces(boy: bool, wide := false) -> void:
	if wide:
		f._lens(Vector3(-.136,1.24,-3.11),Vector3(-.091,.988,-4.88),32.)
	elif boy:
		f._lens(Vector3(-.218,1.18,-3.515),Vector3(-.464,1.018,-4.76),23.)
	else:
		f._lens(Vector3(.278,1.185,-3.581),Vector3(.059,1.077,-4.952),25.)


func _view() -> void:
	var t := f.elapsed
	match beat:
		Beat.NEWS:
			if t<4.96 and cart:
				var inset := .0 if f.still else .19*smoothstep(.0,4.96,t)
				f._lens(CART+Vector3(3.43-inset,1.27,-1.92),CART+Vector3(0,.66,0),37.)
			elif t<8.23:
				_faces(false)
			elif t<13.03:
				_faces(false,true)
			else:
				_table()
		Beat.SHAWL:
			if t>=3.65 and t<5.34:
				_faces(false)
			else:
				_table()
		Beat.CUP:
			_table()
		Beat.TIE:
			if t<3.63:
				_table()
			else:
				_faces(true)
		Beat.OPEN,Beat.CHOICE,Beat.KEEP:
			if beat==Beat.OPEN and t<1.17:
				_faces(false,true)
			elif beat==Beat.KEEP and t>3.18:
				_faces(true)
			else:
				var u := 1.
				if beat==Beat.OPEN:
					u = smoothstep(1.94,4.52,t)
				if beat==Beat.KEEP:
					u = 1.-smoothstep(.14,2.37,t)
				if f.still:
					u = .65
				var aim := Gift.HOME+Vector3(-.008,.164+.237*u,.028+.127*u)
				var eye := Gift.HOME+Vector3(.046,.556+.111*u,.473+.021*u)
				f._lens(eye,aim,lerpf(39.,33.,u))
		Beat.GIVE:
			if t<2.77:
				f._lens(Vector3(-.376,1.135,-3.842),Vector3(-.424,.879,-4.44),31.)
			else:
				f._lens(Vector3(-.201,1.162,-3.53),Vector3(-.426,.956,-4.74),28.)
		Beat.PROMISE:
			if t<3.05:
				_faces(true)
			elif t<7.98:
				f._lens(bed.to_global(Vector3(-.27,.493,.772)),bed.to_global(Vector3(.077,.149,0)),32.)
			elif t<13.58:
				_faces(true)
			else:
				_faces(false)
		Beat.LEAVE:
			if t<1.87:
				f._lens(Vector3(-.56,1.27,-2.36),Vector3(-.08,1.001,-4.8),44.)
			elif t<5.38:
				var p := f.world.family.to_global(Mother.trail(t))
				if f.still:
					f._lens(Vector3(-1.541,1.33,-.141),Vector3(.02,1.361,-3.57),36.)
				else:
					f._lens(p+Vector3(-.704,1.352,2.117),p+Vector3(-.173,1.247,.152),35.)
			elif t<7.48:
				f._lens(Vector3(-2.41,1.184,-1.599),Vector3(.033,.966,-.558),45.)
			else:
				f._lens(Vector3(.653,1.338,-2.604),Vector3(-.84,.85,2.31),37.)
		Beat.EMPTY,Beat.MARKER:
			if beat==Beat.EMPTY or t<.34:
				f._lens(Vector3(-.455,1.043,-2.41),Vector3(-.044,.556,-5.074),32.)
			else:
				var u := 0. if f.still else .069*smoothstep(.73,4.32,t)
				f._lens(bed.to_global(Vector3(-.321,.43,.715-u)),bed.to_global(Vector3(.035,.154,0)),32.)


func _table() -> void:
	f._lens(PLACE+Vector3(.082,.74,.62),PLACE+Vector3(.018,.1,0),47.)
