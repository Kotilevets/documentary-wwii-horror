extends "res://src/rendering/dugout_commander.gd"
## Same man and coat as at the map, this time with empty hands.
## sitting tracks the approach, weight transfer to the desk and settling
## on the stool. None of the poses depend on the previous frame.
const Props := preload("res://src/rendering/study_props.gd")
const BOY := Vector3(-.08,.41,.8)
const BOWL := Vector3(0,.034,.23)
var _middle := Node3D.new()
var _shadows: Array[Decal] = []
var _thighs: Array[Node3D] = []
var _boots: Array[Node3D] = []
var _feet: Array[Node3D] = []


func _ready() -> void:
	super()
	_writing.name = "RightPalm"
	_folding.name = "LeftPalm"
	_stool()
	sample(0,0,0,0,0,false)


func face() -> Vector3:
	return _head.to_global(Vector3(0,-.002,-.116))


func _stool() -> void:
	var seat := Vector3(.016,-.307,-.822)
	_pin(self,seat-Vector3.UP*.021,seat+Vector3.UP*.021,.199,.39,-1,32)
	for i in 4:
		var offset := Vector3(sin(PI*.5*i+.74),0,cos(PI*.5*i+.74))
		_pin(self,seat+offset*.155,seat+offset*.208-Vector3.UP*.446,.025,.32,.022)


func _hands() -> void:
	for i in 2:
		var side := -1. if i==0 else 1.
		var hand := _writing if i==0 else _folding
		_shadows.append(Props.contact(self,"Palm%d"%i,Vector3.ZERO,Vector2(.115,.161)))
		# The hand origin stays on the wrist. Give the knuckles a slight
		# arch. Both thumbs point inwards, toward the middle of the desk.
		_oval(hand,Vector3(0,-.012,.045),Vector3(.046,.026,.067),.61).rotation.x=.12
		_oval(hand,Vector3(-.022*side,-.016,.043),Vector3(.029,.026,.041),.61).rotation.y=-.34*side
		_digit(hand,[Vector3(-.026*side,-.015,.043),Vector3(-.050*side,-.022,.071),
				Vector3(-.061*side,-.032,.094),Vector3(-.058*side,-.035,.112)],.013,Vector3(-.56*side,1,.05))
		for j in 4:
			var x := side*(.0215*j-.031)
			var spread := side*(j-1.6)*.0037
			var reach := .167-.007*absf(j-1.)-.005*j*j+.004*j
			var r := .0117-.00063*j
			var root := Vector3(x,-.013-.001*j,.076-.002*j)
			var finger := hand
			var pivot := Vector3.ZERO
			if i==1 and j==1:
				hand.add_child(_middle)
				_middle.position = root
				finger = _middle
				pivot = root
			_digit(finger,[root-pivot,Vector3(x+spread*.56,-.012-.002*j,reach-.043)-pivot,
					Vector3(x+spread,-.026,reach-.018)-pivot,Vector3(x+spread*1.08,-.046+r*.82,reach)-pivot],r,Vector3.UP)
			_pin(hand,Vector3(x*.39,.002,.006),root+Vector3.UP*.009,.0054,.61,.007,8)
		var upper := Node3D.new()
		var boot := Node3D.new()
		_thighs.append(upper)
		_boots.append(boot)
		add_child(upper)
		add_child(boot)
		_pin(upper,Vector3.ZERO,Vector3.UP*.431,.103,-.376,.082,16)
		_oval(boot,Vector3.ZERO,Vector3(.084,.093,.083),-.382)
		_pin(boot,Vector3.ZERO,Vector3.UP*.411,.073,.193,.054,16)
		_pin(boot,Vector3.UP*.057,Vector3.UP*.088,.078,.147,.079,16)
		var shoe := Node3D.new()
		_feet.append(shoe)
		add_child(shoe)
		_oval(shoe,Vector3(0,-.071,.078),Vector3(.064,.037,.149),.133)
		_oval(shoe,Vector3(0,-.049,.074),Vector3(.062,.047,.145),.187)
		_oval(shoe,Vector3(0,-.017,.006),Vector3(.057,.066,.079),.181)


# Keep the long axes of the two sleeves aligned with the solved bones.
# The same construction puts the knees in front as the hips sink.
func _bend(a: Vector3, b: Vector3, towards: Vector3, length_a: float, length_b: float,
		first: Node3D, second: Node3D, desk: bool) -> void:
	var axis := a.direction_to(b)
	var span := a.distance_to(b)
	var along := (span*span + length_a*length_a - length_b*length_b)/(2.*span)
	var centre := a+axis*along
	var radius := sqrt(maxf(0.,length_a*length_a-along*along))
	var pole := towards.slide(axis).normalized()
	var joint := centre+radius*pole
	if desk and joint.y<.078:
		# Rotate around the shoulder-wrist axis until the elbow rests
		# against the tabletop without changing either sleeve length.
		var up := Vector3.UP.slide(axis).normalized()
		var tangent := axis.cross(up)
		var h := clampf((.078-centre.y)/maxf(.00001,radius*up.y),-1.,1.)
		joint = centre + radius*(up*h+tangent*signf(pole.dot(tangent))*sqrt(1.-h*h))
	for pair in [[first,a,joint,length_a],[second,joint,b,length_b]]:
		var bone: Node3D = pair[0]
		var line: Vector3 = pair[2]-pair[1]
		var basis_y := Basis(Quaternion(Vector3.UP,line.normalized()))
		basis_y.y *= line.length()/float(pair[3])
		bone.transform = Transform3D(basis_y,pair[1])
	if desk:
		Costume.Bend.follow(first,second,length_a,.071,false,_body,.003)


func _limbs(i: int, u: float, sit: float, receive: float) -> void:
	var side := -1. if i==0 else 1.
	var hand := _writing if i==0 else _folding
	# Two short steps. The nearer hand takes the weight first.
	var hip := _body.transform*Vector3(.113*side,-.183,0)
	var step := smoothstep(.015+.168*i,.39+.16*i,u)
	var foot := Vector3(lerpf(.726+.131*side,.019+.166*side,step),
			-.644+.069*sin(PI*step)+.007*_window(u,.12,.19,.25,.32),-1.024+.504*sit+.061*side)
	_feet[i].position = foot
	_feet[i].rotation.y = -.82*(1.-step)+side*.22
	_bend(hip,foot,Vector3(side*.22,0,1),.431,.411,_thighs[i],_boots[i],false)
	var shoulder := _body.transform*Vector3(.211*side,.301,.014)
	var brace := smoothstep(.31+.064*i,.80+.14*i,u)
	var swing := sin(3.2*PI*u)*side
	var loose := shoulder+Vector3(.037*side,-.526,.13+.065*swing)
	var rest := Vector3(.013+.182*side,.048,-.27+.014*side)
	var wrist := loose.lerp(rest,brace)+Vector3.UP*(.164*sin(PI*brace))
	wrist.y += .051*i*_window(u,.32,.49,.575,.72)
	var yaw := -side*lerpf(.21,.645+.071*side,brace)
	var pitch := 1.18*(1.-smoothstep(.0,.55,brace))
	var roll := .14*(1.-brace)*side
	if i==1 and receive>0.:
		# Lead with the fingertips, clearing the crust before settling
		# across its uneven upper face. The offered bread stays put.
		wrist = wrist.lerp(Vector3(.168,.083,-.211),receive)
		wrist.y += .032*sin(PI*receive)
		yaw = lerpf(yaw,-.35,receive)
		pitch = .055*receive-.096*sin(PI*receive)
		roll = .07*receive
	hand.position = wrist
	hand.rotation = Vector3(pitch,yaw,roll)
	var shade := _shadows[i]
	if shade:
		shade.visible = wrist.y<.085
		shade.position = Vector3(wrist.x,0,wrist.z)+Basis(Vector3.UP,yaw)*Vector3(0,0,.087)
		shade.rotation.y = yaw
		shade.albedo_mix = .63*(1.-smoothstep(.047,.085,wrist.y))
	_bend(shoulder,wrist,Vector3(.71*side,-1,-.38),.31,.28,_upper[i],_lower[i],true)


func sample(t: float, sitting: float, speech: float, attention: float, nod: float, still: bool, accept := 0.) -> void:
	if still:
		t = 0.
		sitting = 1.
		speech = 0.
		attention = 1.
		nod = 0.
	var u := clampf(sitting,0.,1.)
	var receive := 0. if still else clampf(accept,0.,1.)*smoothstep(.94,1.,u)
	# The long central finger settles on the thicker patch of crumb.
	_middle.rotation.x = -.0183*smoothstep(.72,1.,receive)
	var glance := smoothstep(0.,.61,receive)
	var look := clampf(attention,0.,1.)*(1.-glance)
	var bow := clampf(nod,0.,1.)
	var talk := clampf(speech,0.,1.)
	var walk := smoothstep(0.,.56,u)
	var sit := smoothstep(.43,.934,u)
	var bend := _window(u,.31,.674,.721,1.)
	var step := sin(walk*PI*2.)*sin(walk*PI)
	var rise := Motion.breath(t,1.59,.67)
	var dip := .027*step-.017*_window(u,.821,.927,.94,1.)
	_body.position = Vector3(lerpf(.765,.016,walk)+.005*rise,lerpf(.326,.012,sit)+dip+.004*rise,
			lerpf(-1.102,-.766,smoothstep(.304,.68,u))-.048*bend)
	_body.rotation = Vector3(.092+.226*bend+.049*(1.-look)+.017*bow+.054*receive,
			-.79*(1.-walk)+.042*step-.024+.018*sin(.79*t)-.045*receive,.024*step+.016*rise-.028*receive)
	for i in 2:
		_limbs(i,u,sit,receive)
	_head.position = _body.transform*Vector3(0,.533,.036)
	_head.position += Vector3(0,-.015*bow-.019*(1.-look),.024*(1.-look)+.014*bow)
	var target := BOWL.lerp(BOY,look).lerp(Vector3(.10,.029,-.05),glance)-_head.position
	var yaw := atan2(target.x,target.z)-.244*(1.-walk)+.018*sin(t*1.08)
	var pitch := .79*atan2(-target.y,Vector2(target.x,target.z).length())+.167*bow+.012*rise+.029*step
	var roll := -.047*look+.014*sin(t*.83)+.044*bow
	_head.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)*Basis(Vector3.UP,PI)
	_head.scale = Vector3(.925,.994,.967)
	var blink := 0.
	var beat := fposmod(t,18.3)
	for cue: float in [1.71,5.92,8.48,8.96,12.86,16.04]:
		blink += _window(beat,cue-.088,cue-.006,cue+.031,cue+.133)
	_face.set_shader_parameter(&"jaw",talk)
	Portrait.Acting.react(self,_face,t,talk,.06,.24+.25*look,.39,&"jaw")
	Hair.move_locks(_head,t,still)
	_face.set_shader_parameter(&"blink",maxf(blink,.54*bow))
	_face.set_shader_parameter(&"surprise",.27*look+.31*talk-.15*bow)
	var focus := Motion.fixation(t,.62)+Vector2(.38*cos(t*.62),-2.42*(1.-look)+.6*bow)
	_face.set_shader_parameter(&"glance",focus)
