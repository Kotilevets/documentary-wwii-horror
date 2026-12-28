extends "res://src/rendering/courier_actor.gd"
## Reuse the courier's rig and face controls. Each job has its own
## headdress, posture, and hand targets in the space of the held object.
enum Job { COOK, NURSE, RADIO }
const LINEN := Color(.60,.545,.446,.25)
const CREAM := Color(.73,.681,.59,.31)
const RUBBER := Color(.029,.022,.018,.55)
const METAL := Color(.15,.144,.14,.88)
var job: Job
var invitation_voice := 0.
var _prop := Node3D.new()


func _grip87(i: int) -> Grasp87:
	var hand := Grasp87.new()
	if job!=Job.RADIO:
		hand.dishes(float(2*i-1),job==Job.NURSE)
	elif i==1:
		hand.handset()
	else:
		hand.open(-1.)
	return hand


func dress(as_job: Job) -> void:
	job = as_job
	build(0)
	_head.name = "Head"
	# Replace the wet cloth finish with a dry weave.
	_thread.shader.code = WET.replace("float wet=smoothstep(-.62,.46,rain+.29*salt);","float wet=.07;")
	add_child(_prop)
	_begin()
	match job:
		Job.COOK:
			_form([[0,.067,.067,0],[.009,.078,.078,0],[.071,.125,.125,0],
					[.078,.128,.128,0],[.081,.122,.122,0],[.075,.119,.119,0],
					[.019,.073,.073,0],[.018,.001,.001,0]],Color(.111,.121,.113,.85),0.,36)
			_rod(Vector3(0,.055,0),Vector3(0,.06,0),.103,Color(.21,.139,.073,.16),.001,32)
			_rod(Vector3(.071,.052,0),Vector3(.198,.125,.006),.009,METAL,.013)
		Job.NURSE:
			for i in 3:
				var p := Vector3(-.008*i,.021+i*.049,0)
				_oval(p,Vector3(.164,.034,.096),CREAM.darkened(.065*i),Vector3(.02*i,.09*i,.028*i),22)
				_curved(p+Vector3(-.121,.007,.065),p+Vector3(.121,.008,.065),
						Vector3(0,0,.033),.006,LINEN,.006)
		Job.RADIO:
			# A field handset, with earpiece at the temple and
			# transmitter angled towards the corner of the mouth.
			_curved(Vector3(0,.072,0),Vector3(0,-.078,0),Vector3(.023,0,0),.017,RUBBER,.018)
			for side: float in [-1.,1.]:
				var center := Vector3(-.018,side*.077,0)
				_oval(center,Vector3(.036,.037,.037),RUBBER)
				_rod(center+Vector3.LEFT*.009,center+Vector3.LEFT*.054,.027,RUBBER,.043,20)
				_oval(center+Vector3.LEFT*.053,Vector3(.008,.043,.043),METAL)
	_end(_prop)
	# Replace the courier's parcel pose before the first displayed frame.
	work(.0,-1,.0,true)


func _portrait() -> void:
	var head := MeshInstance3D.new()
	head.mesh = Portrait.make(Shape.SECTIONS.Head,[1,3,4][job],job==Job.COOK)
	Portrait.bind_skin(_skin, [Portrait.Cast.EGOR, Portrait.Cast.LIZA, Portrait.Cast.YOUTH][job],
			["camp_cook", "camp_nurse", "camp_radio"][job])
	Portrait.Cornea.track(_head,_skin)
	if job==Job.COOK:
		_skin.set_shader_parameter(&"groom88",Vector4(.52,.92,.11,.91))
	head.material_override = _skin
	_head.add_child(head)
	_begin()
	Hair.new().stage(_head,Hair.Style.CAP,HAIR,_fine)
	match job:
		Job.COOK:
			_form([[.043,.105,.119,0],[.071,.112,.133,0],[.129,.121,.151,.019],
					[.158,.09,.091,.046],[.166,.005,.003,.061]],SCARF,.74,42)
			_form([[.043,.111,.127,0],[.048,.115,.131,0],[.079,.116,.135,.004],
					[.082,.11,.126,.002]],HEM,.15,44)
			for j in 7:
				var a := j*TAU/7
				_curved(Vector3(.11*sin(a),.076,.131*cos(a)),Vector3(0,.16,.06),
						Vector3(.017*sin(a),.031,.028*cos(a)),.0025,HEM,.002)
		Job.NURSE:
			_oval(Vector3(0,.083,.038),Vector3(.114,.092,.139),CREAM)
			_form([[.048,.103,.124,.001],[.086,.113,.138,.009],
					[.145,.099,.12,.032],[.17,.072,.082,.049],[.174,.006,.01,.031]],CREAM,1.,36)
			for s: float in [-1.,1.]:
				_curved(Vector3(.082*s,.074,-.074),Vector3(.033*s,-.084,.103),
						Vector3(.048*s,0,.011),.034,LINEN,.048)
				_oval(Vector3(s*.031,-.095,.147),Vector3(.026,.081,.022),LINEN,Vector3(-.33,0,.42*s))
		Job.RADIO:
			_form([[.048,.105,.125,0],[.091,.111,.132,.007],
					[.128,.089,.116,.012],[.157,.028,.089,.006],[.158,.002,.019,0]],WOOL,.89,46)
			_form([[.056,.109,.125,0],[.063,.112,.13,0],[.108,.103,.131,.001]],HEM,.31,42)
			_oval(Vector3(0,.074,-.131),Vector3(.044,.01,.006),WOOL)
	_end(_head)


func _jacket() -> void:
	if job==Job.RADIO:
		super._jacket()
		return
	_begin()
	var cloth := WOOL if job==Job.COOK else LINEN
	_form([[-.241,.268,.195,.001],[-.173,.262,.183,0],[-.071,.247,.158,0],[.0,.216,.142,0],
			[.11,.177,.133,0],[.17,.178,.124,0],[.34,.211,.152,.002],
			[.424,.226,.132,.004],[.464,.218,.104,0],[.498,.108,.081,0],
			[.513,.001,.001,0]],cloth,.98,42)
	_oval(Vector3(0,.478,.012),Vector3(.041,.045,.04),SKIN)
	for s: float in [-1.,1.]:
		_oval(Vector3(.052*s,.463,.062),Vector3(.065,.033,.057),
				HEM if job==Job.COOK else CREAM,Vector3(.27,-.3*s,.42*s))
	if job==Job.COOK:
		_form([[-.321,.278,.217,.014],[-.204,.279,.206,.008],
				[.053,.199,.143,.008],[.113,.193,.141,.004]],LINEN,1.4,48)
		_form([[.094,.201,.149,.004],[.127,.196,.145,.006]],CREAM,.19,46)
		_form([[.098,.139,.032,.145],[.243,.128,.031,.143],
				[.344,.124,.029,.151],[.378,.114,.017,.135]],LINEN,1.,27)
		for s: float in [-1.,1.]:
			_curved(Vector3(.093*s,.36,.146),Vector3(.089*s,.51,.014),
					Vector3(.004*s,.037,.025),.013,LINEN,.011)
	else:
		for j in 5:
			_oval(Vector3(.023,.166+.054*j,.127+.017*sin(j*.64)),
					Vector3(.009,.009,.006),BELT)
		_form([[.044,.198,.148,0],[.086,.191,.151,.003]],BELT,.05,46)
		_oval(Vector3(0,.066,.154),Vector3(.029,.019,.007),BRASS)
	_end(_body)


func cord_tip() -> Vector3:
	return _prop.to_global(Vector3(0,-.102,0))


func work(t: float, line: int, elapsed: float, still: bool) -> void:
	var offering := job==Job.COOK and line in [101,102]
	var active := line==8+3*job or line==10+3*job or offering
	if still:
		t = 0.
		active = false
	var talk := 0.
	if active:
		talk = Portrait.Acting.aperture("camp_%02d"%line,elapsed)
		talk = Portrait.Acting.speaker_level(self,talk)
	if offering and not still:
		talk = invitation_voice
	var time := t+job*2.3
	var breath := Costume.Body.Air.breathe(_body,t,2.76+job*2.03,.44,talk,false,still)
	var gesture := sin(1.32*time)*.5+.5
	var engagement := .5-.5*cos(TAU*clampf(elapsed*.34,0.,1.)) if active else 0.
	var lag108 := .0 if still else .5*(sin(1.32*(time-.064))-sin(1.32*time))
	var lean := .065+.013*breath+.031*gesture-.041*engagement
	_body.transform = Transform3D(Basis(Vector3.RIGHT,lean),Vector3(.008*breath,.916+.003*breath,0))
	var yaw := sin(time*.84)*.128+.21*engagement
	var pitch := .102+.16*gesture-.18*engagement+.019*talk
	if job==Job.RADIO:
		yaw = -.1+.04*breath
		pitch = .17+.05*gesture-.082*engagement
	_head.position = _body.transform*Vector3(0,.603,.041)
	var gaze := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	_head.basis = gaze*Basis(Vector3.BACK,.028*sin(time*.74))*Basis(Vector3.UP,PI)
	_head.scale = Vector3(.891,.938,.923) if job==Job.NURSE else Vector3(.946,.988,.945)
	_skin.set_shader_parameter("jaw",talk)
	Portrait.Acting.react(self,_skin,time,talk,.18*float(offering),.19,float(job),&"jaw")
	Hair.move_locks(_head,time,still,.56)
	preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,_body,Vector3(.0,.449,.014),.059,.06,.076)
	_skin.set_shader_parameter("blink",.0 if still else Motion.Blink.sample(time,.59+job,3.74,1.003))
	_skin.set_shader_parameter("glance",Vector2(-2.*yaw,-1.8*gesture+1.1*engagement))
	if job==Job.RADIO:
		var tilt := gaze*Basis(Vector3.RIGHT,-.407)*Basis(Vector3.BACK,-.19)
		_prop.transform = Transform3D(tilt,_head.position+gaze*Vector3(.14,-.064,.033))
	else:
		_prop.position = Vector3(.045*breath,1.019+.064*gesture+.069*engagement,.347+.091*engagement)
		# Move the common prop first. Both active grips must follow.
		_prop.position.y+=.038*lag108
		_prop.basis = Basis(Vector3.UP,.137*breath)*Basis(Vector3.RIGHT,.32*lag108)
	for i in 2:
		var side := -1. if i==0 else 1.
		var foot := Vector3(.154*side,.092,-.065*side)
		_feet[i].position = foot
		_feet[i].rotation.y = .153*side
		_solve(_body.transform*Vector3(.109*side,-.03,0),foot,Vector3(.21*side,0,1),.406,.406,_thighs[i],_boots[i],false)
		var wrist: Vector3
		var hand: Basis
		if job!=Job.RADIO:
			var anchor := Vector3(side*.134,.023,-.075) if job==Job.COOK else Vector3(side*.171,.016,-.078)
			wrist = _prop.transform*anchor
			hand = _prop.basis
		elif i==1:
			wrist = _prop.transform*Vector3(.064,-.019,.078)
			hand = _prop.basis
		else:
			wrist = Vector3(-.146-.039*gesture,.857,.353+.052*breath)
			wrist.x-=.039*lag108
			hand = Basis.from_euler(Vector3(.132+.66*lag108,.39,1.32-.42*lag108))
		_hands[i].transform = Transform3D(hand,wrist)
		var loose := job==Job.RADIO and i==0
		_fingers87[i].spread(.47+.17*gesture if loose else .076+.12*engagement)
		var shoulder := _body.transform*Vector3(.193*side,.432,0)
		_solve(shoulder,wrist,Vector3(.55*side,-1.,-.18),.324,.304,_sleeves[i],_arms[i],true)
	_pair109()
