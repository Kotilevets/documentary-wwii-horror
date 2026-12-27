extends Node3D
## The runner from the dugout, walking towards Kolya along the central path.
## His right thumb and Kolya's thumb pinch opposite edges of the same sheet.
const Runner := preload("res://src/rendering/courier_actor.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const STEPS := [.41,.87,1.33,1.79,2.25,2.71,3.17,3.63,4.13]
const FOOTFALL := [-3.75,-3.16,-2.57,-1.98,-1.39,-.80,-.21,.35,.526]
const PALM := Vector3(-.135,-.018,-.079)
const PINCH := Vector3(.144,-.017,-.025)
var actor := Runner.new()
var receiving := Node3D.new()
var hand := Hand.new()
var _page := Transform3D.IDENTITY
var _thumb := Node3D.new()


func _ready() -> void:
	add_child(actor)
	actor.build(GameState.graphics_quality())
	# Several days have passed since the soaked parcel. The cap and the
	# tunic have dried, and the runner has good news this time.
	actor._thread.shader.code = Runner.WET.replace(
			"float wet=smoothstep(-.62,.46,rain+.29*salt);","float wet=.07;")
	actor._skin.shader.code = Runner.FACE.replace("uniform float jaw;",
			"uniform float jaw;\nuniform float smile;").replace(
			"+2.26*u*u;","+(2.26-6.1*smile)*u*u;")
	_grip()
	add_child(receiving)
	hand.mount(receiving)
	sample(0.,0.,0.,0.,false)


func paper() -> Transform3D:
	return transform*_page


func face() -> Vector3:
	return actor.face()


func _grip() -> void:
	# Replace the fingers that cupped the parcel. In wrist space the fold
	# starts at x=.060 and the two faces are at z=.079, a millimetre apart.
	var palm := actor._hands[0]
	for old in palm.get_children():
		old.free()
	actor._begin()
	actor._oval(Vector3(.026,.004,.032),Vector3(.031,.037,.051),Runner.SKIN,
			Vector3(.06,.64,.05),22)
	actor._oval(Vector3(.049,.002,.056),Vector3(.03,.036,.017),Runner.SKIN,
			Vector3(.0,-.18,.02),18)
	for i in 4:
		var y := .032-.0188*i
		var tip := .134-.007*absf(i-1)-.014*float(i==3)
		actor._finger([Vector3(.045,y*.78,.052),Vector3(.079,y*.95,.061),
				Vector3(tip-.023,y+.003,.067),Vector3(tip,y+.002,.071)],
				.0102-.00061*i,-1.)
	actor._end(palm)
	_thumb.position = Vector3(.029,.024,.043)
	palm.add_child(_thumb)
	actor._begin()
	actor._finger([Vector3.ZERO,Vector3(.014,.01,.035),
			Vector3(.042,.013,.051),Vector3(.070,.01,.046)],.0132,-1.)
	actor._oval(Vector3(.07,.01,.055),Vector3(.0081,.0063,.0018),
			Color(.487,.334,.253,.11),Vector3(.0,.18,.0))
	actor._end(_thumb)


func _lane(z: float) -> float:
	var u := clampf((z+4.34)/4.8,0.,1.)
	return -.26*(1.-smoothstep(.0,1.,u))-.09*sin(TAU*u)*sin(PI*u)


func _foot(i: int, t: float, hip: Vector3) -> void:
	# During support the sole stays in world space. Only the other boot
	# rolls off its toe, swings past the planted leg and lands heel first.
	var side := float(i*2-1)
	var z := -4.47 if i==0 else -4.302
	var rise := 0.
	var roll := 0.
	for hit in range(i,STEPS.size(),2):
		var land: float = STEPS[hit]
		var lift: float = 0. if hit==0 else STEPS[hit-1]
		var swing := clampf((t-lift)/(land-lift),0.,1.)
		z = lerpf(z,FOOTFALL[hit],smoothstep(.0,1.,swing))
		rise += .077*sin(PI*swing)
		roll += .181*sin(TAU*swing)
	var x := _lane(z)+side*(.085+.041*smoothstep(3.49,4.12,t))
	var sole := Vector3(x,.092+rise+.008*sin(x*5.)*cos(z*2.7),z)
	var boot := actor._feet[i]
	boot.position = sole
	boot.rotation = Vector3(roll,.09*side+.093*(1.-smoothstep(2.82,4.13,t)),0.)
	actor._solve(hip,sole,Vector3(.17*side,0,1),.406,.406,
			actor._thighs[i],actor._boots[i],false)


func _arms(wave: float, give: float, offer: Transform3D) -> void:
	var release := smoothstep(.59,.64,give)
	var rest := smoothstep(.609,.936,give)
	_thumb.rotation.y = -.44*release
	for i in 2:
		var side := float(i*2-1)
		var shoulder := actor._body.transform*Vector3(.195*side,.433,0.)
		var wrist := shoulder+Vector3(.087*side,-.562+.029*wave*wave,.053+.204*wave*side)
		var basis := Basis.from_euler(Vector3(1.24-.42*wave*side,-.07*side,-.23*side))
		if i==0:
			wrist = (offer*PALM).lerp(wrist,rest)
			wrist += Vector3(-.054,.035,-.063)*sin(PI*rest)
			basis = offer.basis.slerp(basis,rest)
		actor._hands[i].transform = Transform3D(basis,wrist)
		actor._solve(shoulder,wrist,Vector3(.69*side,-1.,-.58),.324,.304,
				actor._sleeves[i],actor._arms[i],true)


func _receive(give: float) -> void:
	receiving.visible = give>.5
	if not receiving.visible:
		return
	# The pads slide behind the paper. Swing the opposed thumb around
	# its right edge, then let the arm and the page move as one unit.
	var reach := smoothstep(.501,.587,give)
	var close := smoothstep(.561,.595,give)
	var wrist := hand.wrist
	hand.pose(Vector4(.06,.04,.07,.13)*close,.0,.19)
	wrist.basis = _page.basis*Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
	wrist.position = _page*(PINCH+Vector3(.225,-.168,.222)*(1.-reach))
	var point := PINCH+Vector3(-.026,.019,0.)
	var aim := [Vector3(.098,.014,-.001), Vector3(.08,.014,.015), Vector3(.060,.017,.010)]
	var parent := Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
	for j in 3:
		var target: Vector3 = aim[j]+Vector3(.011,.012,.012)*(1.-close)
		var b := Basis.looking_at(target-point,Vector3.UP)
		wrist.set_bone_pose_rotation(13+j,(parent.inverse()*b).get_rotation_quaternion())
		point -= b.z*Hand.LENGTH[4][j]*.001
		parent = b
	hand.aim_sleeve(wrist.position+Vector3(.191,-.114,.409))


func sample(clock: float, approach: float, give: float, voice: float, still: bool) -> void:
	var t := 4.4 if still else 4.4*clampf(approach,0.,1.)
	var u := .0 if still else clock
	var talk := .0 if still else clampf(voice,0.,1.)
	# Ramp speed up for .30 s and down over the final .90 s.
	var travel := t*t/.60 if t<.3 else t-.15
	if t>3.5:
		travel -= (t-3.5)*(t-3.5)/1.8
	var z := -4.34+travel*(4.8/3.8)
	var phase := PI*(t-.41)/.46
	var stepping := smoothstep(.0,.3,t)*(1.-smoothstep(3.68,4.29,t))
	var wave := cos(phase)*stepping
	var breath := Runner.Motion.breath(u,2.26,1.08)
	var out := smoothstep(.027,.467,give)
	var lean := out*(1.-smoothstep(.618,.99,give))
	var height := .912+.004*breath-.019*stepping-.026*wave*wave-.018*lean
	var x := _lane(z)+.025*sin(phase)*stepping-.022*lean
	var body := actor._body
	body.position = Vector3(x,height,z)
	var turn := .065*stepping-.094*wave+.119*lean
	body.basis = Basis.from_euler(Vector3(.071+.105*lean+.009*breath,turn,.024*wave))
	for i in 2:
		var hip := body.position+Basis(Vector3.UP,.09*wave)*Vector3((i*2-1)*.101,-.031,0.)
		_foot(i,t,hip)
	var p := body.transform*Vector3(-.103,.284,.202)
	var give_at := body.position+Vector3(.007,.344,.69)
	var center := p.lerp(give_at,out)+Vector3(0,.044*sin(out*PI)+.013*wave,0.)
	var tilt := Basis.from_euler(Vector3(-.23-.041*wave,.083-.126*wave,-.191+.055*wave))
	var flat := Basis.from_euler(Vector3(-.286,.063,.045+.013*breath))
	var offer := Transform3D(tilt.slerp(flat,out),center)
	_arms(wave,give,offer)
	_page = offer
	_page.origin += Vector3(.046,-.053,.177)*smoothstep(.602,.713,give)
	_receive(give)
	var glance := smoothstep(.024,.15,give)*(1.-smoothstep(.211,.39,give))
	glance += .47*smoothstep(.525,.623,give)*(1.-smoothstep(.68,.91,give))
	var nod := .039*sin(PI*smoothstep(.28,.497,give))
	actor._head.position = body.transform*Vector3(0,.605,.041)
	var look := Vector3(.05,1.374,1.76)-actor._head.position
	var yaw := atan2(look.x,look.z)-.094*glance+.013*sin(1.37*u)
	var pitch := .77*atan2(-look.y,Vector2(look.x,look.z).length())+.197*glance
	actor._head.basis = Basis.from_euler(Vector3(pitch+.023*wave+.01*breath+nod,
			yaw,-.031-.04*out+.013*wave))*Basis(Vector3.UP,PI)
	actor._head.scale = Vector3(.889,.96,.928)
	var blink := 1.-smoothstep(.017,.119,absf(fposmod(u,4.19)-2.42))
	actor._skin.set_shader_parameter("jaw",talk)
	Runner.Portrait.Acting.react(self,actor._skin,t,talk,.19,.28,.0,&"jaw")
	Runner.Hair.move_locks(actor._head,t,still,.7)
	actor._skin.set_shader_parameter("blink",blink)
	var focus := Runner.Motion.fixation(u,.92)*(.93-.68*glance)
	actor._skin.set_shader_parameter("glance",Vector2(-.43,-.7-2.89*glance)+focus)
	actor._skin.set_shader_parameter("smile",.25+.65*smoothstep(3.41,4.33,t)-.46*glance)
