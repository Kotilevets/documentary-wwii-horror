extends Node3D
## The runner from the dugout, walking towards Kolya along the central path.
## His right thumb and Kolya's thumb pinch opposite edges of the same sheet.
const Runner := preload("res://src/rendering/courier_actor.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const Transfer := preload("res://src/rendering/transfer106.gd")
const BOTH := .573
const FREE := .621
const STEPS := [.41,.87,1.33,1.79,2.25,2.71,3.17,3.63,4.13]
const FOOTFALL := [-3.75,-3.16,-2.57,-1.98,-1.39,-.80,-.21,.35,.526]
const PALM := Vector3(-.141,-.018,-.079)
const PINCH := Vector3(.130,-.017,-.025)
var actor := Runner.new()
var receiving := Node3D.new()
var hand := Hand.new()
var _page := Transform3D.IDENTITY


func _ready() -> void:
	add_child(actor)
	actor.build(GameState.graphics_quality())
	# Several days have passed since the soaked parcel. The cap and the
	# tunic have dried, and the runner has good news this time.
	actor._thread.shader.code = Runner.WET.replace(
			"float wet=smoothstep(-.62,.46,rain+.29*salt);","float wet=.07;")
	_grip()
	var spare := actor._hands[1]
	for part in spare.get_children():
		part.free()
	var free_hand := Runner.Grasp87.new()
	free_hand.open(1.)
	free_hand.place(spare,Runner.SKIN,GameState.graphics_quality()>0)
	actor._fingers87[1] = free_hand
	add_child(receiving)
	hand.mount(receiving)
	sample(0.,0.,0.,0.,false)


func paper() -> Transform3D:
	return transform*_page


func face() -> Vector3:
	return actor.face()


func _grip() -> void:
	var palm := actor._hands[0]
	for old in palm.get_children():
		old.free()
	var fingers := Runner.Grasp87.new()
	fingers.page()
	fingers.place(palm,Runner.SKIN,GameState.graphics_quality()>0)
	actor._fingers87[0] = fingers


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


func _arms(wave: float, give: float, offer: Transform3D, release: float, weight: float, lag108 := .0) -> void:
	var rest := smoothstep(FREE,.936,give)
	actor._fingers87[0].spread(smoothstep(.13,.96,release),release)
	actor._fingers87[1].spread(.46+.09*wave)
	for i in 2:
		var side := float(i*2-1)
		var shoulder := actor._body.transform*Vector3(.195*side,.433,0.)
		var wrist := shoulder+Vector3(.087*side,-.562+.029*wave*wave,.053+.204*wave*side)
		var basis := Basis.from_euler(Vector3(1.24-.42*wave*side,-.07*side,-.23*side))
		if i==0:
			var edge := (_page*PALM).lerp(offer*PALM,smoothstep(FREE,.708,give))
			wrist = edge.lerp(wrist,rest)
			wrist += Vector3(-.054,.035,-.063)*sin(PI*rest)
			basis = _page.basis.slerp(basis,rest)
		else:
			wrist.z+=.056*lag108
			basis*=Basis(Vector3.RIGHT,-.28*lag108)
		actor._hands[i].transform = Transform3D(basis,wrist)
		actor._solve(shoulder,wrist,Vector3(.69*side,-1.,-.58),.324,.304,
				actor._sleeves[i],actor._arms[i],true,null,_page if i==0 else null,weight)


func _receive(give: float, close: float) -> void:
	receiving.visible = give>.5
	if not receiving.visible:
		hand.pose(Vector4.ZERO,.0,.19)
		return
	# The pads slide behind the paper. Swing the opposed thumb around
	# its right edge, then let the arm and the page move as one unit.
	var reach := smoothstep(.501,BOTH,give)
	var wrist := hand.wrist
	var bend := Vector4(.06,.04,.07,.13)
	for i in 4:
		bend[i] *= smoothstep(.034*i,.83+.034*i,close)
	hand.pose(bend,.0,.19)
	wrist.basis = _page.basis*Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
	wrist.position = _page*(PINCH+Vector3(.225,-.168,.222)*(1.-reach))
	var point: Vector3 = PINCH+Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)*(Hand.BASE[4]*.001)
	var aim := [Vector3(.095,.014,-.001), Vector3(.072,.014,.017), Vector3(.044,.017,.010)]
	var parent := Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
	for j in 3:
		var target: Vector3 = aim[j]+Vector3(.011,.012,.012)*(1.-smoothstep(.15,1.,close))
		var b := Basis.looking_at(target-point,Vector3.UP)
		wrist.set_bone_pose_rotation(13+j,(parent.inverse()*b).get_rotation_quaternion())
		point -= b.z*Hand.LENGTH[4][j]*.001
		parent = b
	hand.aim_sleeve(wrist.position+Vector3(.191,-.114,.409))
	var paper := wrist.transform.affine_inverse()*_page
	preload("res://src/rendering/grip105.gd").sheet(hand,paper,close)


# Reply retraces the blocking on a different clock. Reconstruct seconds
# so settling still follows contact rather than playing backwards.
static func _reply_time(give: float) -> float:
	return 2.16*Transfer.time_at((.712-give)/.211)


func sample(clock: float, approach: float, give: float, voice: float, still: bool, returning := false) -> void:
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
	var breath := Runner.Costume.Body.Air.breathe(actor._body,u,1.08,.28+.44*stepping,talk,false,still)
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
	var elapsed := (give-BOTH)/.12
	var duration := (FREE-BOTH)/.12
	if returning:
		elapsed = _reply_time(give)-_reply_time(FREE)
		duration = _reply_time(BOTH)-_reply_time(FREE)
	var load106 := Transfer.sample(elapsed,.0,duration,.012,still)
	var grips := Transfer.pressures(elapsed/duration)
	_page = offer
	_page.basis *= Basis(Vector3.BACK,load106.w if returning else -load106.w)
	_page.origin.y -= load106.z
	_page.origin += Vector3(.046,-.053,.177)*smoothstep(.602,.713,give)
	_arms(wave,give,offer,1.-(grips.y if returning else grips.x),load106.y if returning else load106.x,
			(cos(phase-.37)-cos(phase))*stepping)
	actor._fingers87[0].paper105(actor._hands[0].transform.affine_inverse()*_page)
	_receive(give,grips.x if returning else grips.y)
	actor._pair109()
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
	var blink := .0 if still else Runner.Motion.Blink.sample(u,.92,4.19,2.403)
	actor._skin.set_shader_parameter("jaw",talk)
	var relief := .25+.65*smoothstep(3.41,4.33,t)-.46*glance
	Runner.Portrait.Acting.react(self,actor._skin,u,talk,relief,.28,.0,&"jaw")
	Runner.Hair.move_locks(actor._head,t,still,.7)
	preload("res://src/rendering/throat97.gd").bind_pose(actor._skin,actor._head,body,Vector3(.0,.473,.015),.058,.061,.061)
	actor._skin.set_shader_parameter("blink",blink)
	var focus := Runner.Motion.fixation(u,.92)*(.93-.68*glance)
	actor._skin.set_shader_parameter("glance",Vector2(-.43,-.7-2.89*glance)+focus)
