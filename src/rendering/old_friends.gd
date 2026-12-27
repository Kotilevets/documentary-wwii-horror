extends Node3D
## The old photograph is attached by the caller. The two actors, both pieces
## of fruit, seat, camera targets and print are in one coordinate system.
const PRINT := Vector3(0,.994,.51)
var nikolai := Sitter.new()
var friend := Sitter.new()
var reply := .0
var _card := Transform3D.IDENTITY


func build(quality: int) -> void:
	var log_seat := Timber.new()
	add_child(log_seat)
	log_seat.prepare(quality)
	nikolai.name = "Nikolai"
	friend.name = "Friend"
	add_child(nikolai)
	add_child(friend)
	nikolai.prepare(quality,-1.,log_seat.fruit)
	friend.prepare(quality,1.,log_seat.second)
	sample(.0,.0,.0,.0,.0,true)


func card_pose() -> Transform3D:
	return _card


# Hold the short side throughout a half turn. The thumb and the paper
# move around the same point instead of sliding across one another.
func turn_print(amount: float) -> void:
	var pin := Vector3(.075,.017,.0)
	var spin := Basis(Vector3.RIGHT,-PI*amount)
	var lift := sin(amount*PI)
	var raised := Vector3(.0,.017,.016)*lift
	var hold := _card*pin
	_card.basis = _card.basis*spin
	_card.origin = hold-_card.basis*pin+raised+_card.basis.y*.033*amount
	friend.draw_card(_card,1.,smoothstep(.0,.69,amount))


func sample(t: float, sit: float, reach: float, together: float, voice: float, still: bool) -> void:
	if still:
		t = .0
	var read := reach*(1.-together)
	nikolai.seat(t,sit,read,together,reply,still)
	friend.seat(t+.69,sit,read,together,voice,still)
	# The top corner starts inside the friend's left breast pocket.
	# Lift clear of the seam before turning the print towards the two men.
	var pocket := friend.transform*friend._chest.transform
	var pull := smoothstep(.29,.56,reach)
	var unfold := smoothstep(.52,.98,reach)
	var pocket_at := Vector3(.093,.32,.151)+Vector3(-.052,.124,.058)*pull
	var pos := pocket*pocket_at
	pos = pos.lerp(PRINT,unfold)+Vector3(.0,.018,.062)*sin(PI*unfold)
	pos += Vector3(.082,-.195,-.057)*together
	var orient := pocket.basis*Basis(Vector3.UP,PI+.39*(1.-pull))
	var turn := Basis(Vector3.RIGHT,.765)*Basis(Vector3.UP,PI)
	orient = orient.slerp(turn,unfold)*Basis(Vector3.RIGHT,-.64*together)
	_card = Transform3D(orient,pos)
	friend.draw_card(_card,reach)
	nikolai.embrace(friend.transform*friend._chest.transform,together)


# One continuous trunk with short broken limbs and a weathered end grain.
# Reuse the same bark and fruit geometry as the tree above their heads.
class Timber extends "res://src/rendering/orchard_tree.gd":
	const END_GRAIN := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
	vec2 v=p.xz-vec2(.014,-.02);
	float a=atan(v.y,v.x);
	float r=length(v);
	float noise_value=fract(52.982*fract(dot(floor(p*531.),vec3(.06711,.00583,.12615))))-.5;
	float ring=r*704.+1.043*sin(8.*a)+2.9*sin(a*2.+r*39.);
	float striation=sin(ring)*.109+.046*sin(ring*2.7);
	float split=0.;
	for(int i=1;i<=5;i++){
		float u=a+float(i)*2.58+.012*sin(193.*r);
		split+=smoothstep(.051+.027*sin(float(i)*2.34),.211,r)
				*(1.-smoothstep(.003,.022,abs(sin(u))));
	}
	vec3 wood=mix(vec3(.173,.088,.032),vec3(.347,.237,.128),smoothstep(.028,.171,r));
	ALBEDO=wood*max(.057,1.+striation+.18*noise_value-.95*split);
	ROUGHNESS=.824;
}
"""

	func prepare(quality: int) -> void:
		name = "FallenPine"
		_rng.seed = 62122
		_wood_skin.shader = Shader.new()
		_wood_skin.shader.code = WOOD
		_wood_skin.set_shader_parameter("bark",BARK)
		_wood_skin.set_shader_parameter("relief",RELIEF)
		_wood_skin.set_shader_parameter("grain",GRAIN)
		_fruit_skin.shader = Shader.new()
		_fruit_skin.shader.code = SKIN
		_fruit_skin.set_shader_parameter("grain",GRAIN)
		_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
		_bark.set_material(_wood_skin)
		var path: Array[Vector3] = []
		var radii := []
		for i in 20:
			var x := (i-9.5)*.136
			path.append(Vector3(x,.202+.007*cos(x*3.1),-.019+.022*sin(4.*x)))
			radii.append(.233-.019*x+.008*cos(x*7.9))
		_wood(path,radii,52 if quality>0 else 28)
		for j in 6:
			var s := -1. if j%2==0 else 1.
			var theta := -.24+.64*j
			var start := Vector3(s*(.788+.086*j),.203,.0)
			var radial := Vector3(-s*.38,sin(theta),cos(theta))
			var tip := start+radial*(.305+.053*cos(j*2.7))
			_wood([start,start+radial*.187,start+radial*.244,tip,tip+radial*.017],
					[.111,.079,.053,.041,.002],14)
		var log_body := MeshInstance3D.new()
		log_body.mesh = _bark.commit()
		add_child(log_body)
		var caps := ShaderMaterial.new()
		caps.shader = Shader.new()
		caps.shader.code = END_GRAIN
		for i: int in [0,19]:
			var end := MeshInstance3D.new()
			var slice := CylinderMesh.new()
			slice.height = .015
			slice.top_radius = radii[i]*.993
			slice.bottom_radius = radii[i]*.993
			slice.radial_segments = 38
			end.mesh = slice
			end.position = path[i]
			end.rotation.z = PI*.5
			end.material_override = caps
			add_child(end)
		_apples_for_two(quality)

	func _apples_for_two(quality: int) -> void:
		var mesh := _apple_mesh(38 if quality>0 else 20,26 if quality>0 else 12)
		for item: Node3D in [fruit,second]:
			var r := .054 if item==fruit else .045
			var shell := MeshInstance3D.new()
			shell.mesh = mesh
			shell.scale = Vector3.ONE*r
			item.name = "Apple"
			item.add_child(shell)
			_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
			_vertex = 0
			_bark.set_material(_wood_skin)
			_stem(Transform3D(Basis.from_scale(Vector3.ONE*r),Vector3.ZERO),true)
			var stalk := MeshInstance3D.new()
			stalk.mesh = _bark.commit()
			item.add_child(stalk)


class Sitter extends "res://src/rendering/orchard_friend.gd":
	const Palm := preload("res://src/rendering/apple_hand.gd")
	const BLUE := Color(.091,.146,.204,.41)
	const EDGE := Color(.121,.191,.248,.42)
	const FADE := Color(.254,.326,.359,.42)
	const SAND := Color(.491,.433,.338,.41)
	const THREAD := Color(.066,.079,.084,.53)
	const STEEL := Color(.114,.077,.056,.61)
	var side := 1.
	var apple_hand := Palm.new()
	var apple: Node3D
	var _radius := .045
	var _hips := Node3D.new()
	var _thigh: Array[Node3D] = []
	var _shin: Array[Node3D] = []
	var _ankles: Array[Vector3] = []
	var _idle := Transform3D.IDENTITY

	func prepare(quality: int, sign_x: float, pick: Node3D) -> void:
		side = sign_x
		position.x = .33*side
		build(quality)
		apple = pick
		_radius = .054 if side<0. else .045
		add_child(apple_hand)
		apple_hand.build(side>0.,true)
		add_child(apple)
		if side<0.:
			_head.name = "Spectacles"
			_chest.name = "BlueJacket"

	# Different brow, jaw and bridge. The glasses, brushed-back hair and
	# moustache turn with the head even in the close reverse shot.
	func _hair() -> void:
		if side>0.:
			super()
			return
		var carving := Portrait.Carving.new()
		var skull := _head.get_child(0) as MeshInstance3D
		skull.mesh = carving.build(Shape.SECTIONS.Head,1)
		# Broader jaw and lower contours on this portrait. Let the cheeks
		# and lip corners rise above the moustache when he recognises them.
		_face.shader.code = FACE.replace("2.694*u*u","3.167*u*u").replace(".0087+",".0124+")
		Portrait.bind_skin(_face, Portrait.Cast.MILLER)
		_start()
		var n := 176 if _detail else 90
		for j in 17:
			var u := j/16.
			for i in n:
				var a := wrapf(TAU*i/n,-PI,PI)
				var arc := absf(a)
				var temple := exp(-pow(absf(arc-1.144)*8.6,2.))
				var line := .089+.009*cos(a*3.1)+.004*sin(a*13.9)
				line += .021*smoothstep(.04,.77,arc)
				line -= .08*smoothstep(.743,1.314,arc)+.091*smoothstep(1.46,2.69,arc)
				line -= .043*temple
				var y := lerpf(line,.125,u)
				var shape := _profile(y)
				var wave := sin(39.*a+.63*sin(u*8.))
				var loft := .011+.0025*wave+.002*sin(a*69.)+.002*sin(a*27.)
				var height := lerpf(-.004,loft,smoothstep(.0,.18,u))
				var r := height*(1.-smoothstep(.59,1.,u))
				var sweep := a+.24*sin(u*PI)*sin(a)+.21*sin(2.31*u)
				var p := Vector3(-(shape.x+r)*sin(sweep),y,shape.z-(shape.y+r)*cos(sweep))
				p.y += height*(.56+.44*u)
				p = p.lerp(Vector3(0,.138,.016),smoothstep(.89,1.,u))
				var grey := .47+.068*wave+.033*sin(a*47.)+.106*temple
				_surface.set_color(Color(grey*.92,grey*.97,grey,.73))
				_surface.set_uv(Vector2(a*47.,u))
				_surface.add_vertex(p)
			if j:
				_join(n)
			_total += n
		_finish(_head)
		_start()
		for sign_x: float in [-1,1]:
			var pt := Vector3.ZERO
			for i in 41:
				var a := TAU*i/40.
				var p := Vector3((.041+.0292*cos(a))*sign_x,.0287+.0234*sin(a),-.121+.0078*cos(a))
				if i:
					_cord(pt,p,.00124,STEEL)
				pt = p
			var hinge := Vector3(.071*sign_x,.029,-.112)
			var joint := Vector3(.098*sign_x,.027,-.058)
			_cord(hinge,joint,.00172,STEEL)
			_cord(joint,Vector3(.099*sign_x,.029,.008),.00158,STEEL)
			_cord(Vector3(.099*sign_x,.029,.008),Vector3(.1*sign_x,.012,.027),.002,STEEL)
			_cord(Vector3(.012*sign_x,.029,-.129),Vector3(0,.034,-.131),.00138,STEEL)
			for i in 30:
				var u := i/29.
				var x := sign_x*(.0011+.032*u)
				var y := -.021-.0042*u+.00146*sin(3.21*u)
				var end_x := x+sign_x*(.003+.002*(1.-u))
				var start := Vector3(x,y,.001*carving._depth(x*1000.,y*1000.))
				var end_y := y-.010+.004*u*u-.00134*cos(2.61*i)
				var tip := Vector3(end_x,end_y,.001*carving._depth(end_x*1000.,end_y*1000.)-.004)
				var colour := .34+.079*cos(i*2.7)+.031*sin(i*1.41)
				var tint := Color(colour,colour*.946,colour*.86,.74)
				_cord(start,tip,.0027-.0013*u,tint)
		_finish(_head)

	func _cut(rows: Array, cloth: Color, folds := .0, steps := 32, at := Transform3D.IDENTITY) -> void:
		if side<0.:
			if cloth==SHIRT:
				cloth = BLUE
			elif cloth==SEAM:
				cloth = THREAD
			elif cloth==WELT:
				cloth = EDGE
		super(rows,cloth,folds,steps,at)

	func _clothes() -> void:
		if side>0.:
			super()
			return
		_start()
		_cut([[-.086,.208,.18,0],[-.079,.208,.18,.0],[-.043,.203,.171,.0],[.008,.195,.162,.001],
			[.069,.186,.157,.002],[.13,.185,.151,.006],[.192,.183,.148,.005],
			[.267,.192,.15,.002],[.34,.216,.159,-.002],[.396,.228,.151,-.006],
			[.432,.23,.139,-.004],[.46,.21,.122,-.006],[.49,.16,.11,-.007],
			[.507,.082,.07,.009],[.515,.053,.043,.01]],BLUE,.54,64)
		_cut([[.481,.071,.073,.021],[.534,.057,.063,.029],[.584,.057,.056,.031],
			[.618,.058,.061,.03]],SKIN,.03,34)
		_cut([[.456,.104,.112,.0],[.49,.091,.088,.007],[.521,.075,.071,.011],
			[.529,.061,.061,.011]],SAND,.13,38)
		_panel(Vector3(-.014,.226,.166),Vector3(.014,.226,.166),
			Vector3(-.079,.4,.152),Vector3(.079,.4,.152),SAND,.015)
		_panel(Vector3(-.079,.4,.152),Vector3(.079,.4,.152),
			Vector3(-.047,.493,.106),Vector3(.047,.493,.106),SAND,.015)
		for s: float in [-1.,1.]:
			var p := Vector3(.009*s,.221,.173)
			var q := Vector3(.129*s,.378,.15)
			var h := Vector3(.071*s,.433,.168)
			var r := Vector3(.115*s,.393,.151)
			var neck := Vector3(.062*s,.512,.083)
			var outer := Vector3(.132*s,.479,.106)
			if s>0.:
				_panel(p,p+Vector3.RIGHT*.009,h,q,EDGE,.012)
				_panel(h,r,neck,outer,EDGE,.013)
			else:
				_panel(p-Vector3.RIGHT*.009,p,q,h,EDGE,.012)
				_panel(r,h,outer,neck,EDGE,.013)
			_cord(h,p,.0018,THREAD)
			_cord(p+Vector3.RIGHT*.009*s,q,.0016,THREAD)
			_cord(h,q,.0016,THREAD)
			_cord(r,outer,.0017,THREAD)
			var a := Vector3(.042*s,.422,.192)
			var b := Vector3(.073*s,.489,.137)
			var c := Vector3(.018*s,.51,.126)
			if s>0.:
				_panel(a,a+Vector3.RIGHT*.004,c,b,SAND,.004)
			else:
				_panel(a-Vector3.RIGHT*.004,a,b,c,SAND,.004)
			_cord(a,b,.0016,FADE)
			_cord(a,c,.0014,FADE)
			var pocket := Vector3(.071*s,.114,.154)
			_panel(pocket,pocket+Vector3(.09*s,.0,-.061),pocket+Vector3.UP*.017,
				pocket+Vector3(.09*s,.023,-.061),EDGE,.008)
		_cord(Vector3(0,.239,.182),Vector3(0,.399,.169),.0026,FADE)
		_cord(Vector3(-.016,-.086,.18),Vector3(-.016,.235,.161),.002,THREAD)
		for i in 3:
			_stud(Vector3(.004,.199-.098*i,.165),.008)
		_finish(_chest)

	# Each ankle stays planted while the two segments solve for the knee.
	# Belt and hips follow the seat, independent of the forward leaning chest.
	func _legs() -> void:
		add_child(_hips)
		_start()
		_cut([[-.221,.056,.081,-.008],[-.202,.136,.136,-.014],
			[-.169,.184,.146,-.015],[-.102,.196,.152,-.013],[-.072,.19,.152,0],
			[.022,.177,.146,0]],PANTS,.31,44)
		if side>0.:
			_cut([[-.012,.179,.154,0],[.023,.177,.151,0]],HIDE,.06,42)
			for s: float in [-1.,1.]:
				_cord(Vector3(-.032,.006+s*.018,.158),Vector3(.032,.006+s*.018,.158),.0032,BRASS)
				_cord(Vector3(.032*s,-.012,.158),Vector3(.032*s,.024,.158),.0032,BRASS)
		_finish(_hips)
		for s: float in [-1.,1.]:
			var upper := Node3D.new()
			var lower := Node3D.new()
			_thigh.append(upper)
			_shin.append(lower)
			add_child(upper)
			add_child(lower)
			_start()
			_cut([[-.089,.046,.048,0],[-.058,.09,.092,0],[.012,.102,.107,0],
				[.088,.102,.099,.003],[.206,.093,.092,0],[.32,.08,.081,0],
				[.377,.08,.087,0],[.408,.079,.081,.002],[.457,.059,.067,0],
				[.487,.017,.025,0],[.495,.002,.003,0]],PANTS,.62,32)
			_finish(upper)
			_start()
			_cut([[-.064,.023,.02,0],[-.041,.067,.059,.0],[-.012,.08,.077,.0],
				[.012,.081,.078,0],[.039,.078,.073,.0],[.062,.07,.072,0],
				[.16,.072,.077,.005],[.26,.068,.07,.008],[.31,.069,.074,0],
				[.337,.076,.079,0],[.36,.068,.072,0],[.391,.079,.076,0],
				[.427,.075,.067,.0]],PANTS,.84,30)
			_finish(lower)
			var base := Vector3(.153*s,0,.444+.052*s*side)
			_ankles.append(base+Vector3.UP*.084)
			var shoe := Transform3D(Basis(Vector3.UP,.23*s),base)
			_start()
			_cut([[0,.054,.143,.065],[.019,.063,.149,.063],[.028,.061,.146,.062],
				[.047,.062,.145,.063],[.067,.056,.132,.051],[.079,.054,.106,.034],
				[.113,.052,.082,.011],[.156,.052,.066,.002]],HIDE,.13,32,shoe)
			for i in 4:
				var p := Vector3(0,.084+i*.008,.138-i*.014)
				_cord(shoe*(p-Vector3.RIGHT*.027),shoe*(p+Vector3.RIGHT*.027),.0025,HIDE.lightened(.025))
			_finish(self)

	func _limb(part: Node3D, a: Vector3, b: Vector3, length_m: float) -> void:
		var y := a.direction_to(b)
		var axes := Basis(Quaternion(Vector3.DOWN,y))*Basis(Vector3.LEFT,Vector3.DOWN,Vector3.BACK)
		axes.y *= a.distance_to(b)/length_m
		part.transform = Transform3D(axes,a)

	func _joint(a: Vector3, b: Vector3, length_a: float, length_b: float, pole: Vector3) -> Vector3:
		var d := maxf(.001,a.distance_to(b))
		var axis := a.direction_to(b)
		var along := (d*d+length_a*length_a-length_b*length_b)/(2.*d)
		var spread := sqrt(maxf(.0,length_a*length_a-along*along))
		return a+axis*along+pole.slide(axis).normalized()*spread

	func _knees(sit: float) -> void:
		for i in 2:
			var s := float(i*2-1)
			var hip := _hips.position+Vector3(.099*s,-.109,.0)
			var ankle := _ankles[i]
			var knee := _joint(hip,ankle,.418,.416,Vector3(s*(.29-.18*sit),.0,1.))
			_limb(_thigh[i],hip,knee,.418)
			_limb(_shin[i],knee,ankle,.416)

	func seat(t: float, sit: float, reading: float, hug: float, voice: float, still: bool) -> void:
		# Use the same eyelids and speech controls as in the standing shot.
		# Override the seated joint positions in the same frame.
		if still:
			t = .0
		var warmth := .46+.19*reading+.52*hug
		gaze = reading
		sample(t,voice,warmth,Vector3(.27,.861,.144),still)
		var breath := Motion.breath(t,1.77,.53+side*1.26)
		var settle := sin(sit*PI)
		var waist := Vector3.ZERO
		waist.y = 1.019-.366*pow(sit,1.36)
		waist.z = .451-.446*sit
		_hips.position = waist
		_knees(sit)
		var lean := .058+.272*settle+.121*reading-.034*hug
		var roll := side*(.015+.092*reading+.176*hug)
		var turn := -side*(.04+.154*reading+.051*hug)
		_chest.position = waist+Vector3(.002*sin(t),.0025*breath,.0021*breath)
		_chest.rotation = Vector3(lean+.006*breath,turn,roll)
		_head.position = _chest.transform*Vector3(.0,.633,.015)
		# An exchange of looks over the photograph before both face the
		# photographer. Their hands remain on the same physical print.
		var meet := smoothstep(.01,.24,hug)-smoothstep(.42,.73,hug)
		if still:
			meet = 0.
		var read := reading*(1.-.66*meet)
		var yaw := -side*(.048+.582*reading+.486*meet)+.014*sin(1.05*t)
		var pitch := .041+.554*read+.19*settle+.012*sin(1.93*t)
		var tilt := side*(.021+.102*hug+.039*reading)+.018*cos(1.58*t)
		var shape := Vector3(.845,.945,.932) if side>0. else Vector3(.864,.933,.919)
		var head_turn := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,tilt)
		_head.basis = head_turn*Basis(Vector3.UP,PI)*Basis.from_scale(shape)
		var look := (smoothstep(.0,.1,hug)-smoothstep(.33,.55,hug)) if not still else 0.
		var glance := Vector2(side*(reading*1.19+1.61*look),-2.53*read+.18*look)
		_face.set_shader_parameter(&"glance",glance+Motion.fixation(t,side*1.1)*.63)
		_hold_apple(waist,sit,hug,reading)
		var rest := Vector3(-.263*side,.834,.541)
		var knee_rest := Vector3(-.169*side,.669,.257)
		var at := rest.lerp(knee_rest,sit)+Vector3(-.028*side,.15,.173)*settle
		var arm_down := Basis(Vector3.FORWARD,Vector3.LEFT,Vector3.UP)
		var fingers_forward := Basis(Vector3.UP,PI+.194*side)*Basis(Vector3.RIGHT,-.167)
		_idle = Transform3D(arm_down.slerp(fingers_forward,sit),at)

	func _hold_apple(waist: Vector3, sit: float, hug: float, reading: float) -> void:
		var pose := Basis(Vector3.UP,PI-side*(.526+.166*hug))
		pose = pose*Basis(Vector3.RIGHT,.16+.103*hug)*Basis(Vector3.BACK,.164*side)
		var at := Vector3(.227*side,1.165,.759).lerp(Vector3(.193*side,.751,.365),sit)
		at += Vector3(.033*side,.169,.203)*sin(PI*sit)
		at += Vector3(-.044*side,.136,.047)*hug+Vector3(.004*side,.012,.0)*reading
		at.y += (_chest.position.y-waist.y)*.65
		var wrist := at-pose*apple_hand.center(_radius)
		apple_hand.transform = Transform3D(pose,wrist)
		apple_hand.grasp(_radius,.93)
		apple.position = at
		apple.rotation = Vector3(.08,-.425*side,.169*side)
		_reach(0 if side<0. else 1,wrist)

	# Inside hand. The right thumb passes over the paper, the four fingers
	# stay on the back of the print. Solve the thumb in print coordinates.
	func draw_card(card: Transform3D, progress: float, corner := .0) -> void:
		var paper := transform.affine_inverse()*card
		var grip := smoothstep(.0,.29,progress)
		var edge := Vector3(.075,.017+.024*corner,.0)
		var frame := Basis(Vector3(-.6,-.8,0.),Vector3.FORWARD,Vector3(.8,-.6,0.))
		frame = Basis(Vector3.BACK,-.244*corner)*frame
		var offset := edge+Vector3(.073-.003*corner,-.067-.006*corner,-.024)
		var grasp := paper*Transform3D(frame,offset)
		var at := _idle.interpolate_with(grasp,grip)
		at.origin += Vector3(-.026,.022,.087)*sin(grip*PI)
		var wrist := _right.wrist
		wrist.transform = at.scaled_local(Vector3.ONE*1.16)
		_right.pose(Vector4(.027,.025,.039,.043),.0,.26)
		var parent := frame
		var p := offset+frame*(Hand.BASE[4]*.00116)
		var joints := [Vector3(.038,-.014,.006),Vector3(.014,-.001,.015),Vector3(-.008,.007,.01)]
		for i in 3:
			var direction := p.direction_to(edge+joints[i])
			var aim := Basis.looking_at(direction,Vector3.BACK)
			var target := (parent.inverse()*aim).get_rotation_quaternion()
			var previous := wrist.get_bone_pose_rotation(13+i)
			wrist.set_bone_pose_rotation(13+i,previous.slerp(target,grip))
			p += direction*Hand.LENGTH[4][i]*.00116
			parent = aim
		var start := _chest.transform*Vector3(-SHOULDER.x,SHOULDER.y,.0)
		var elbow := _joint(start,wrist.position,.329,.298,Vector3(-.44,-1.,.32))
		_limb(_arms[0],start,elbow,.329)
		_limb(_arms[1],elbow,wrist.position,.298)

	func embrace(chest: Transform3D, hug: float) -> void:
		var target := transform.affine_inverse()*chest
		var back := Vector3(.278,1.146,-.182)
		var seat := Transform3D(Basis(Vector3.UP,PI-.153)*Basis(Vector3.RIGHT,-.246),
				target*Vector3(.156,.492,.043))
		var wrist := _idle.interpolate_with(seat,hug)
		var around := smoothstep(.0,.54,hug)
		var over := smoothstep(.48,1.,hug)
		wrist.origin = _idle.origin.lerp(back,around).lerp(seat.origin,over)
		wrist.origin += Vector3(.0,.063,.0)*sin(PI*over)
		_right.wrist.transform = wrist.scaled_local(Vector3(-1.16,1.16,1.16))
		_right.pose(Vector4(.176,.177,.212,.211),.21,.43)
		var start := _chest.transform*SHOULDER
		var pole := Vector3(-.176,-1.,-.24).lerp(Vector3(-.16,.22,-1.),around)
		var elbow := _joint(start,wrist.origin,.329,.298,pole)
		_limb(_arms[2],start,elbow,.329)
		_limb(_arms[3],elbow,wrist.origin,.298)
