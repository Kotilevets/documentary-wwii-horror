extends Node3D
## A boy listening from above. The stove, cauldron and men's stories are
## from V. A. Korzanov's account of Semtsy. The men and room are imagined.
const TIMBER := preload("res://assets/materials/wood.tres")
const LOG := preload("res://assets/materials/log.tres")
const CLAY := preload("res://assets/materials/stove.tres")
const CHAR := preload("res://assets/materials/charred.tres")
const Motion := preload("res://src/rendering/motion83.gd")
var _eye := Camera3D.new()
var _hearth := OmniLight3D.new()
var _men: Array[Neighbor] = []
var _flame := ShaderMaterial.new()
var _steam := ShaderMaterial.new()
var _iron := StandardMaterial3D.new()
var _coal := StandardMaterial3D.new()


func build() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("372c24")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b4a596")
	env.ambient_light_energy = .32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(world)
	add_child(_eye)
	_eye.current = true
	_eye.fov = 34.
	_eye.near = .06
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_near_enabled = true
	lens.dof_blur_near_distance = 1.24
	lens.dof_blur_near_transition = .55
	lens.dof_blur_amount = .13
	_eye.attributes = lens
	_iron.albedo_color = Color("38312d")
	_iron.metallic = .55
	_iron.roughness = .49
	_coal.albedo_color = Color("24170f")
	_room()
	_stove()
	_seat(0,Vector3(-.84,0,-.18),1.16)
	_seat(1,Vector3(.93,0,.03),-1.65)
	_seat(2,Vector3(.26,0,1.08),-2.66)
	add_child(_hearth)
	_hearth.light_color = Color("ff9c54")
	_hearth.omni_range = 3.65
	_hearth.shadow_enabled = true
	_hearth.light_size = .078
	_hearth.position = Vector3(.055,.672,-.145)
	var winter := OmniLight3D.new()
	add_child(winter)
	winter.position = Vector3(-1.28,1.64,-1.02)
	winter.light_color = Color("a1d1ff")
	winter.light_energy = 1.56
	winter.shadow_enabled = true
	winter.light_size = .26
	winter.omni_range = 3.7
	pose(0.)


func pose(seconds: float) -> void:
	var t := seconds
	_eye.position = Vector3(-.26+.098*sin(.18*t),2.35+.008*sin(1.65*t),2.74-.09*sin(.21*t))
	_eye.look_at(Vector3(-.015+.025*cos(.47*t),.96,-.065))
	_hearth.light_energy = 1.69+.07*sin(16.*t)+.086*sin(8.7*t)+.136*cos(4.79*t)
	_flame.set_shader_parameter("t",t)
	_steam.set_shader_parameter("t",t)
	for m in _men:
		m.listen(t)


func _put(shape: Mesh, p: Vector3, mat: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = mat
	add_child(item)
	item.position = p
	return item


func _board(p: Vector3, size: Vector3, mat: Material = TIMBER, angle := 0.) -> MeshInstance3D:
	var board := BoxMesh.new()
	board.size = size
	var item := _put(board,p,mat)
	item.rotation.y = angle
	return item


func _round(p: Vector3, r: float, top: float, h: float, mat: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = r
	shape.top_radius = top
	shape.height = h
	shape.radial_segments = 24
	shape.rings = 1
	return _put(shape,p,mat)


func _seat(index: int, p: Vector3, angle: float) -> void:
	var a := Basis(Vector3.UP,angle)
	var span := 1.28 if index!=2 else .72
	_board(p+Vector3.UP*.406,Vector3(span,.071,.335),TIMBER,angle)
	_board(p+Vector3.UP*.337,Vector3(span-.09,.085,.065),TIMBER,angle)
	for s: float in [-1,1]:
		var shift := a*Vector3((span*.5-.119)*s,0,0)
		_board(p+shift+Vector3.UP*.18,Vector3(.075,.38,.28),TIMBER,angle)
		for j: float in [-1,1]:
			_round(p+shift+a*Vector3(0,.443,j*.098),.009,.008,.003,_iron)
	var actor := Neighbor.new()
	add_child(actor)
	actor.position = p
	actor.rotation.y = angle
	actor.dress(index)
	_men.append(actor)


func _room() -> void:
	for i in 23:
		_board(Vector3((i-11)*.19,-.026,0),Vector3(.187,.052,5.5))
	_board(Vector3(0,1.45,-1.51),Vector3(4.7,3.,.1),LOG)
	for j in 17:
		var y := .086+.174*j
		_round(Vector3(0,y,-1.5),.107,.11,4.6,LOG).rotation.z = PI/2.
		for s: float in [-1,1]:
			_round(Vector3(2.07*s,y,.72),.106,.108,5.,LOG).rotation.x = PI/2.
	for x: float in [-1.87,1.8]:
		_board(Vector3(x,1.5,-1.36),Vector3(.17,3.,.133))
	# A cold pane with uneven rime, lit by the snow beyond the window.
	var pane := ShaderMaterial.new()
	pane.shader = Shader.new()
	pane.shader.code = """
shader_type spatial;
render_mode unshaded;
float noise(vec2 p){
	vec2 i=floor(p);
	vec2 u=smoothstep(vec2(0.),vec2(1.),fract(p));
	vec4 k=fract(sin(dot(i,vec2(12.7,78.2))+vec4(0.,12.7,78.2,90.9))*2371.3);
	return mix(mix(k.x,k.y,u.x),mix(k.z,k.w,u.x),u.y);
}
void fragment(){
	vec2 p=UV;
	float m=noise(p*13.)*.55+noise(p*44.)*.24+noise(p*112.)*.14+noise(p*290.)*.10;
	vec2 d=abs(p-.5)*2.;
	float edge=smoothstep(.71,1.13,max(d.x,d.y)+.72*(m-.5));
	vec2 v=p+vec2(.02*m+.08*p.y,0.);
	float trees=.32*noise(v*vec2(17.,1.))+.18*noise(v*vec2(45.,3.));
	ALBEDO=mix(vec3(.26,.55,.78)*(.76+m*.14-trees),vec3(.88,1.,1.12),edge*m);
}"""
	var w := Vector3(-1.07,1.446,-1.36)
	_board(w,Vector3(1.,1.12,.025),pane)
	for i in 3:
		var width := .094 if i!=1 else .043
		_board(w+Vector3((i-1)*.477,0,.06),Vector3(width,1.22,.11))
		_board(w+Vector3(0,(i-1)*.547,.067),Vector3(1.08,width,.103))
	_board(w+Vector3(0,-.598,.103),Vector3(1.24,.058,.24))
	for j in 6:
		var p := Vector3(1.+.118*j,.066,-1.022+.02*sin(j))
		for k in range(5-j):
			var q := p+Vector3(k*.058,k*.107,0)
			_round(q,.063,.064,.48,CHAR).rotation.x = PI/2.
			_round(q+Vector3.BACK*.241,.059,.058,.009,TIMBER).rotation.x = PI/2.
	_board(Vector3(1.58,.81,-1.),Vector3(.043,1.63,.045)).rotation.z = -.16
	_utensils()
	# A little of the loft on this side of the lens.
	var loft := TIMBER.duplicate() as StandardMaterial3D
	loft.albedo_color = Color("695749")
	_board(Vector3(-.05,1.827,2.185),Vector3(2.,.09,.154),loft,.037)
	_board(Vector3(-.76,2.26,1.88),Vector3(.13,1.21,.17),TIMBER).rotation.z = .043


func _utensils() -> void:
	# A ladle and a long-handled wooden scoop on pegs above the firewood.
	var rail := Vector3(1.04,1.73,-1.34)
	_board(rail,Vector3(.827,.087,.07))
	for i in 4:
		var p := rail+Vector3((i-1.5)*.198,0,.074)
		_round(p,.016,.016,.118,TIMBER).rotation.x = 1.45
		if i==1 or i==3:
			continue
		var material: Material = TIMBER if i==2 else _iron
		var h := .465+.049*i
		_board(p-Vector3.UP*(h*.5-.007),Vector3(.031,h,.019),material).rotation.z = .013
		var bowl := SphereMesh.new()
		bowl.radius = .084
		bowl.height = .166
		bowl.radial_segments = 24
		bowl.rings = 12
		var scoop := _put(bowl,p-Vector3(0,h+.047,.014),material)
		scoop.scale = Vector3(.9,1.17,.54)
		scoop.rotation.y = .32-i*.19


func _fire(c: Vector3) -> void:
	# Front and rear tongues of flame between split, blackened logs. Use the
	# memory clock rather than shader TIME so the paused frame stays still.
	_flame.shader = Shader.new()
	_flame.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float t;
varying float seed;
void vertex(){seed=MODEL_MATRIX[3].z*31.;}
void fragment(){
	vec2 p=vec2(UV.x,1.-UV.y);
	float h=p.y;
	float x=p.x*14.+seed;
	float flow=t*6.-h*8.;
	float ripple=sin(x*1.1+flow*.47)+.56*sin(x*2.7-flow*.71)+.24*cos(x*6.7+flow*1.47);
	x+=h*(.56*ripple+.61*cos(1.11*flow+seed));
	float a=sin(x-t*1.8)+.53*cos(2.42*x+flow)+.41*sin(x*3.67-flow*.49);
	float f=.48-h+.167*a+.091*ripple-1.62*pow(abs(p.x-.5),3.);
	vec3 glow=mix(vec3(.49,.026,.002),vec3(3.21,.36,.014),smoothstep(.0,.21,f));
	ALBEDO=mix(glow,vec3(4.,1.72,.34),smoothstep(.17,.48,f));
	ALPHA=smoothstep(-.075,.114,f)*(1.-smoothstep(.89,1.,h));
}"""
	for j in 2:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(.458,.295-.091*j)
		var fire := _put(sheet,c+Vector3(0,.553-.035*j,.21+.149*j),_flame)
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 7:
		var p := c+Vector3((i-3)*.06,.426,.276+.051*sin(i))
		var wood := _round(p,.044,.043,.273,CHAR)
		wood.rotation = Vector3(1.46+.085*sin(i),.124*cos(3.*i),.08*sin(i))


func _simmer(pot: Vector3) -> void:
	_steam.shader = Shader.new()
	_steam.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float t;
void fragment(){
	float y=1.-UV.y;
	float phase=y*8.-t*1.78;
	float x=UV.x-.5+y*(.25*sin(phase)+.096*sin(phase*1.95));
	float puff=sin(phase*2.7+6.*x)+.6*cos(14.*x+phase*1.8);
	ALPHA=.142*exp(-19.*x*x)*(1.-y)*(.56+.22*puff)*smoothstep(.0,.125,y);
	ALBEDO=vec3(.87,.75,.66);
}"""
	var sheet := QuadMesh.new()
	sheet.size = Vector2(.42,.54)
	var vapor := _put(sheet,pot+Vector3.UP*.517,_steam)
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _stove() -> void:
	var c := Vector3(.09,0,-.932)
	_board(c+Vector3(0,.167,.027),Vector3(1.05,.333,.995),CLAY)
	_board(c+Vector3(0,.36,.069),Vector3(1.108,.06,1.08),CLAY)
	_board(c+Vector3(0,.565,-.17),Vector3(.99,.382,.51),CHAR)
	for s: float in [-1,1]:
		_board(c+Vector3(.37*s,.55,.256),Vector3(.266,.335,.415),CLAY)
		_board(c+Vector3(.236*s,.55,.453),Vector3(.027,.334,.036),_iron)
	_board(c+Vector3(0,.803,0),Vector3(1.016,.205,.937),CLAY)
	_board(c+Vector3(0,.699,.457),Vector3(.501,.032,.039),_iron)
	_board(c+Vector3(0,.918,0),Vector3(1.06,.051,.966),CLAY)
	_board(c+Vector3(-.207,1.948,-.287),Vector3(.496,2.01,.359),CLAY)
	_board(c+Vector3(0,.953,.167),Vector3(.877,.025,.507),_iron)
	_fire(c)
	# Blackened cast iron, overlapping lip and carrying bail.
	var pot := c+Vector3(.092,.961,.162)
	_round(pot+Vector3.UP*.093,.132,.206,.194,_iron)
	_round(pot+Vector3.UP*.209,.207,.19,.048,_iron)
	_round(pot+Vector3.UP*.236,.204,.204,.018,_iron)
	_round(pot+Vector3.UP*.245,.187,.186,.005,_coal)
	_simmer(pot)
	var bail := TorusMesh.new()
	bail.inner_radius = .203
	bail.outer_radius = .216
	_put(bail,pot+Vector3.UP*.208,_iron).rotation.x = 1.19
	for s: float in [-1.,1.]:
		_round(pot+Vector3(s*.207,.201,0),.021,.021,.047,_iron).rotation.z = PI/2.


class Neighbor extends "res://src/rendering/courier_actor.gd":
	const COATS := [Color(.295,.154,.086,.26),Color(.076,.127,.148,.26),Color(.084,.077,.068,.26)]
	var who: int
	var stroke109:=Grasp87.Touch.new()

	func dress(index: int) -> void:
		who = index
		build(0)
		(_body.get_child(0) as MeshInstance3D).set_instance_shader_parameter(&"coat86",2.)
		# The waistband stays on the seat when the jacket folds forward.
		_begin()
		_form([[.437,.112,.088,.024],[.466,.163,.128,.035],[.529,.18,.146,.042],
				[.587,.17,.141,.037],[.618,.148,.115,.021]],HEM,.61,42)
		_end(self)
		_thread.shader.code = WET.replace("float wet=smoothstep(-.62,.46,rain+.29*salt);","float wet=.0;").replace("EMISSION=vec3(.065);","EMISSION=vec3(.0);")

	func _portrait() -> void:
		var skull := MeshInstance3D.new()
		skull.mesh = Portrait.make(Shape.SECTIONS.Head,[4,1,2][who],who==0)
		if who==0: stroke109.fit(skull.mesh)
		Portrait.bind_skin(_skin, [Portrait.Cast.NEIGHBOUR, Portrait.Cast.FATHER, Portrait.Cast.SOLDIER][who],
				"gatehouse_neighbor" if who==2 else "")
		Portrait.Cornea.track(_head,_skin)
		skull.material_override = _skin
		_head.add_child(skull)
		_begin()
		var tint := Color(.16,.139,.115,.78) if who==0 else HAIR
		Hair.new().stage(_head,Hair.Style.PART if who==0 else Hair.Style.CAP,tint,_fine)
		if who==0:
			for s: float in [-1,1]:
				_oval(Vector3(.035*s,.033,-.092),Vector3(.033,.009,.009),tint,Vector3(0,-.21*s,.17*s))
		elif who==1:
			_form([[.046,.115,.129,.001],[.069,.117,.136,0],[.124,.131,.15,-.021],
				[.154,.093,.111,-.012],[.165,.002,.003,0]],HAT,.7,48)
			_oval(Vector3(0,.061,-.113),Vector3(.109,.011,.078),HEM,Vector3(-.14,0,0),36)
			_oval(Vector3(0,.163,-.009),Vector3(.013,.007,.013),BELT)
		else:
			_form([[.033,.115,.131,.003],[.066,.118,.14,.012],[.139,.11,.13,0],
				[.166,.084,.093,0],[.173,.005,.006,0]],HEM,.88,40)
			_form([[.036,.123,.142,.004],[.081,.127,.149,.006],[.101,.113,.139,0]],tint,1.,40)
		_end(_head)

	func _jacket() -> void:
		_begin()
		_form([[-.118,.182,.136,0],[-.108,.185,.14,0],[-.067,.19,.148,0],
				[-.027,.196,.16,0],[.012,.202,.17,0],[.05,.201,.17,.001],[.084,.2,.17,.002],
				[.124,.195,.163,.002],
				[.164,.19,.155,.001],[.288,.216,.148,0],[.389,.23,.149,.003],
				[.468,.228,.119,0],[.511,.089,.092,0],[.514,.002,.002,0]],WOOL,1.12,45)
		_oval(Vector3(0,.479,.012),Vector3(.048,.059,.047),SKIN)
		_curved(Vector3(.045,.018,.167),Vector3(.035,.465,.118),Vector3(0,0,.006),.008,HEM,.01,16)
		for j in 5:
			_oval(Vector3(.024,.095+.077*j,.17-j*.006),Vector3(.01,.01,.004),BELT)
		for j in 3:
			_oval(Vector3(0,.472+.018*j,.014),Vector3(.127,.037,.122),SCARF.darkened(j*.11),
					Vector3(.1,0,.085*cos(j*2.)),28)
		_end(_body)

	func _form(rows: Array, color: Color, fold := 0., count := 24, base := Vector3.ZERO, axes := Basis.IDENTITY) -> void:
		if color==DEW:
			return
		super._form(rows,COATS[who] if color==WOOL else color,fold,count,base,axes)

	func _beat(t: float, a: float, b: float, c: float, d: float) -> float:
		return smoothstep(a,b,t)-smoothstep(c,d,t)

	const TOUCH109 := Vector3(.026,-.008,.153)

	func _grip87(i: int) -> Grasp87:
		var shape := Grasp87.new()
		shape.open(float(2*i-1))
		if i==0 and who==0:
			# Brush the cheek with a long, gently flexed index. Fold the
			# other three fingers back towards the palm below the eye.
			shape.fingers[0][1] = Vector3(.032,.0,.111)
			shape.fingers[0][2] = Vector3(.030,-.002,.135)
			shape.fingers[0][3] = TOUCH109
			shape.fingers[0][6] = Vector3(.004,-.043,-.024)
			for j: int in [1,2,3]:
				var root: Vector3=shape.fingers[j][0]
				var size:=1.-.092*(j-1)
				shape.fingers[j][1] = root+size*Vector3(.0,-.018,.037)
				shape.fingers[j][2] = root+size*Vector3(.001,-.043,.044)
				shape.fingers[j][3] = root+size*Vector3(.002,-.059,.033)
				shape.fingers[j][6] = size*Vector3(.001,.007,.031)
			for j in 4:
				shape.tips[j]=shape.fingers[j][3]
				shape.free_tips[j]=shape.fingers[j][3]+shape.fingers[j][6]
		return shape

	func _explain108(t: float) -> float:
		return (.43*_beat(t,1.82,2.48,2.91,3.66)+.71*_beat(t,4.82,5.77,7.95,8.94)
				+.87*_beat(t,15.17,16.31,16.89,17.56)+.39*_beat(t,18.8,19.13,19.29,20.01))

	func listen(t: float) -> void:
		# He tells the story to the man opposite him, then turns to the
		# nearer listener. Their reactions lag his by different amounts.
		var speaker := who==0
		var pause := _beat(t,12.53,13.23,14.03,14.84) if speaker else 0.
		var sweep := _beat(t,4.82,5.77,7.95,8.94)
		var explain := _explain108(t)
		# Two samples of the authored gesture, never of the previous
		# rendered frame. The hand catches up on the held pose.
		var recoil := clampf(.64*(_explain108(t-.054)-explain)+.22*(_explain108(t-.098)-explain),-.096,.096)
		if GameState.flag("reduce_motion"): recoil=.0
		var aside := _beat(t,5.87,6.45,8.81,9.34)+_beat(t,15.54,16.09,17.22,17.79)
		var look_down := _beat(t,9.8+.43*who,10.41+.43*who,11.64,12.4)
		var listen_in := _beat(t,12.66+.26*who,13.98+.27*who,16.68,17.64)
		var beat := t if speaker else t-(.51 if who==1 else 1.11)
		var nod := _beat(beat,2.33,2.56,2.62,3.01)+.79*_beat(beat,7.47,7.62,7.74,8.03)
		nod += .75*_beat(beat,8.04,8.21,8.28,8.64)+_beat(beat,16.63,16.89,16.98,17.35)
		var laugh := _beat(beat,18.82,19.39,20.36,21.49)
		var chuckle := laugh*sin(17.1*beat)*.5
		var jaw := (.37+.184*sin(t*16.1)+.155*sin(t*29.)) if speaker else 0.
		jaw *= 1.-maxf(look_down,pause)
		jaw += (.25+.37*chuckle)*laugh
		var breath := Costume.Body.Air.breathe(_body,t,.39+who*4.,.12+.27*laugh,jaw,false,false)
		# The listeners shift on the bench before leaning in. The speaker
		# starts each sweep at the shoulder before the wrist unrolls.
		var lead_arm := .0
		if speaker:
			lead_arm = _beat(t,4.59,5.5,7.77,8.69)+_beat(t,14.99,15.92,16.79,17.4)
		var settle := _beat(beat,12.41,13.43,16.29,17.43) if not speaker else .0
		_body.position = Vector3(.019*lead_arm-.027*settle,.565+.003*breath+.01*chuckle,.016*settle)
		var lean := .19+.08*who+.01*breath+.017*chuckle
		lean += -.078*explain if speaker else .104*listen_in-.091*laugh
		_body.rotation = Vector3(lean,.048*nod-.095*aside-.072*lead_arm,.012*breath+.037*pause+.042*settle)
		_head.position = _body.transform*Vector3(0,.609,.043)
		var dip := .04+.022*breath+.112*nod+.27*look_down-.069*laugh+.074*chuckle
		var yaw: float = [.243-.652*aside,-.059-.31*laugh,.24-.32*look_down][who]
		dip = lerpf(dip,-.096,pause)
		yaw = lerpf(yaw,-.37,pause)
		_head.basis = Basis(Vector3.UP,yaw+.021*sin(1.82*t+who))*Basis(Vector3.RIGHT,dip)*Basis(Vector3.BACK,.064*listen_in-.051*chuckle)*Basis(Vector3.UP,PI)
		_head.scale = Vector3(.94,.96,.93)
		var blink := 0.
		for cue: float in [2.29,5.85,9.79,12.59,17.1,20.45,21.13]:
			blink = maxf(blink,Motion.Blink.pulse(beat-cue+.014,cue+who*1.41))
		var lead := _beat(t,5.69,5.86,6.15,6.43)-_beat(t,8.69,8.82,9.08,9.34)
		_skin.set_shader_parameter("jaw",jaw)
		Portrait.Acting.react(self,_skin,t,jaw,.92*laugh,.25*listen_in,who*.7,&"jaw")
		Hair.move_locks(_head,t,false,1.)
		preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,_body,Vector3(.0,.462,.015),.061,.061,.072)
		_skin.set_shader_parameter("blink",maxf(blink,.25*laugh))
		var gaze := Vector2(1.51*lead if speaker else .82*look_down,-1.42*look_down+.24*breath)
		_skin.set_shader_parameter("glance",gaze+Motion.fixation(t,who*1.41)*.79)
		for i in 2:
			var s := -1. if i==0 else 1.
			var ankle := Vector3(.218*s,.091,.488+.047*s)
			_feet[i].position = ankle
			_feet[i].rotation.y = .24*s
			_solve(Vector3(.091*s,.532,0),ankle,Vector3(.19*s,.9,1.),.406,.406,_thighs[i],_boots[i],false)
			var shoulder := _body.transform*Vector3(.206*s,.433,0)
			var lift := explain if speaker and i==1 else 0.
			var hand := Vector3(.163*s,.598,.369)+Vector3(.033,.479,.101)*lift
			hand += Vector3(.067,.017,.041)*sin(PI*lift)
			hand += Vector3(-.23,.031,.092)*sweep*smoothstep(5.87,7.56,t)*lift
			if not speaker:
				hand += Vector3(.018*s,.011,-.043)*listen_in
				if who==1 and i==0:
					hand += Vector3(.029,.085,.014)*_beat(t,19.21,19.61,19.74,19.99)
			var wrist := lift*smoothstep(.03,.44,lift)
			_hands[i].rotation = Vector3(.285-.833*wrist,-.31*s-.21*sweep*wrist,.66*s-1.42*wrist)
			if speaker and i==1:
				hand+=Vector3(.019,.112,.049)*recoil
				_hands[i].rotate_object_local(Vector3.RIGHT,-.87*recoil)
				_hands[i].rotate_object_local(Vector3.BACK,-.39*recoil)
			# The near hand follows the moustache as his head turns.
			var brush := smoothstep(13.23,14.03,t)
			if i==0 and pause>0.:
				var normal:=(_head.basis.inverse().transposed()*stroke109.normal_at(brush)).normalized()
				var contact := _head.transform*stroke109.target(brush)
				# Sweep diagonally along the moustache. Roll onto the edge
				# of the index while the curled fingertips clear the chin.
				var direction:=Vector3.UP*cos(.53)-_head.basis.x.normalized()*sin(.53)
				var rise:=direction.slide(normal).normalized()
				var length:=(rise-normal*.49).normalized()
				var lateral:=length.cross(normal).normalized()
				var turn:=Basis(lateral,length.cross(lateral),length)*Basis(Vector3.BACK,2.1)
				_hands[i].basis = _hands[i].basis.slerp(turn,pause)
				var gap:=.0067-.0013*sin(brush*PI)
				hand = hand.lerp(contact+normal*gap-turn*TOUCH109,pause)
				hand += Vector3(-.047,0,.128)*sin(PI*pause)
			# The listener folds his hands on his lap. The second hand
			# settles across the back of the first, thumb by the cuff.
			var fold:=_beat(t,12.41+.48*i,13.55+.58*i,16.51-.26*i,17.55-.18*i) if who==1 else .0
			if fold>.0:
				var seat:=Vector3(-.077,.609,.349)
				var flat:=Basis.from_euler(Vector3(.083,.16,-.071))
				if i==1:
					seat+=flat*Vector3(.133,.072,.020)
					flat*=Basis.from_euler(Vector3(.115,-1.40,.061))
				hand=hand.lerp(seat,fold)+Vector3.UP*(.023+.058*i)*sin(PI*fold)
				_hands[i].basis=_hands[i].basis.slerp(flat,fold)
			_hands[i].position = hand
			var curl:=(.54+.088*breath-.39*lift)*(1.-pause if i==0 else 1.)
			_fingers87[i].spread(lerpf(curl,.23-.13*i,fold))
			_solve(shoulder,hand,Vector3(.65*s,-1.,-.74),.324,.304,_sleeves[i],_arms[i],false)
			if i==0 and speaker:
				stroke109.brush(_fingers87[0],_hands[0].transform,_head.transform,_skin,brush,pause)
		_pair109()
		if who==1:
			Grasp87.Touch.sleeve(_thread,_arms[0].transform,_hands[1].transform,_fingers87[1])
		_hem86(t,GameState.flag("reduce_motion"),true)
