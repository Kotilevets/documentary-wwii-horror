extends Node3D
## The prisoners and their gestures are fictional. No one here is a target.
## Both hands track one piece of bread from the fence to the seated child.
const Transfer := preload("res://src/rendering/transfer106.gd")
const Family := preload("res://src/rendering/village_people.gd")
const LANDING := Vector3(-6.19,.08,-112.1)
const LIFT := 1.70
const PASS := 3.45
const Palm := preload("res://src/rendering/palm87.gd")
const CLOTH := """
shader_type spatial;
render_mode cull_disabled;
uniform float edge = 1.;
uniform vec3 crust88=vec3(-1.);
#include "res://src/rendering/shaders/hair84.gdshaderinc"
""" + Family.Head.MOTION + """
void fragment() {
	float nap = fract(52.982 * fract(dot(floor(UV*1170.),vec2(.06711,.00583))))-.5;
	float folds = sin(UV.y*161.+cos(UV.x*38.)*2.);
	float m = COLOR.a < .65 ? silver_portrait(COLOR,UV,VIEW*(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))) : COLOR.r*(.99+.12*nap+.055*folds);
	if(COLOR.a>.881 && COLOR.a<.932) m=strand_pigment(COLOR.rgb,UV,VERTEX,NORMAL).r;
	if(abs(COLOR.a-173./255.)<.0017) m=collar_skin96(vec3(COLOR.r),UV.x/.079,676.-UV.y*1000.,complexion87.x).r;
	float finish91=.96;
	if(abs(palm91.w)>.5) m=silver_hand91(COLOR,complexion87.x,VERTEX,NORMAL,finish91);
	float rim = 1.-abs(dot(NORMAL,VIEW));
	if(crust88.x>=0. && COLOR.a>=.69 && COLOR.a<.88){
		vec3 cover88=vec3(COLOR.gb,max(0.,(COLOR.a-.7)*4.));
		m*=1.-min(.72,dot(cover88,crust88));
	}
	ALBEDO=vec3(m);
	ROUGHNESS=finish91;
	vec3 transport89=street_transport89(COLOR,UV,complexion87.x,footprint89(VERTEX));
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(.38,.38,.38,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
	float coverage102=footprint89(VERTEX);
	vec2 incoming102=vec2(1.,0.);
	SPECULAR=.0;
	if(COLOR.a<.65){
		float gloss87=.96,shine87=.17;
		surface87(UV,1.-smoothstep(.2,.6,COLOR.a),COLOR.g,VERTEX,VIEW,NORMAL,gloss87,shine87);
		street_head91(UV,COLOR,vec3(1.),VERTEX,ALBEDO,NORMAL,gloss87,shine87);
		incoming102=face_light102(UV,COLOR.g,1.-smoothstep(.2,.6,COLOR.a),
			complexion87.x,coverage102,gaze.z,gloss87,shine87);
		ROUGHNESS=gloss87;
		SPECULAR=.72*shine87;
	}
	EMISSION=COLOR.a<.65 ? vec3(0.) : ALBEDO*(.057+.15*rim*rim*rim);
	if(COLOR.a>.881 && COLOR.a<.932){
		vec3 coat97=strand_frame97(UV,VERTEX,NORMAL,TANGENT,BINORMAL);
		ROUGHNESS=coat97.x;
		SPECULAR=coat97.y*.6;
		ANISOTROPY=coat97.z;
		ANISOTROPY_FLOW=vec2(1.,0.);
		EMISSION=vec3(0.);
	}
	AO=incoming102.x*visibility103(cover103,VERTEX);
	AO_LIGHT_AFFECT=.32+.27*smoothstep(.0,.32,cover103);
	BACKLIGHT=vec3(.044)*incoming102.y;
	if(COLOR.a<.65 && COLOR.g>.64) EMISSION+=silver90(corneal90(UV,gaze.xy,gaze.z,COLOR.g,
		mat3(MODEL_MATRIX)*mat3(head_right,head_up,cross(head_right,head_up)),mat3(INV_VIEW_MATRIX)*VIEW));
}
"""
# Character, base in the yard, stature, turn relative to the road.
const PLACES := [
	[Family.Role.KERCHIEF, -6.68,-112.10,.975,.0],
	[Family.Role.CHILD, -6.80,-111.39,.756,.32],
	[Family.Role.GRANDFATHER, -7.09,-114.67,1.,-.16],
	[Family.Role.YOUTH, -7.02,-114.18,.846,.14],
	[Family.Role.MOTHER, -6.65,-108.53,1.02,-.26],
	[Family.Role.YOUTH, -6.17,-104.05,.966,.39],
	[Family.Role.GRANDFATHER, -6.98,-102.81,1.016,.86],
	[Family.Role.LAST, -7.03,-94.5,.95,-.57],
	[Family.Role.CHILD, -6.93,-94.01,.665,.37],
	[Family.Role.YOUTH, -6.42,-90.04,1.01,-.16],
]
const COATS := [.117,.26,.168,.104,.206,.081,.185,.135,.32,.201]
const CAPS := [.742,.076,.137,.203,.423,.172,.165,.457,.12,.068]
static var _cache: Dictionary = {}
var _people: Array[Prisoner] = []
var support106 := Vector3.ZERO
var _piece := MeshInstance3D.new()
var _tier := -1


func attach(level: Node3D) -> void:
	name = "RoadCaptives"
	level.add_child(self)
	var cloth := Shader.new()
	cloth.code = CLOTH
	_tier = GameState.graphics_quality()
	for i in PLACES.size():
		var item: Array = PLACES[i]
		var person := Prisoner.new()
		person.name = ["Woman","Younger","Elder","Companion","Pail","Seated",
				"Leaning","Shawl","Small","Waiting"][i]
		add_child(person)
		var key := mini(1,_tier)*100+i
		if not _cache.has(key):
			_cache[key] = Tailor.new().cut(i, _tier,true)
		person.fit(item[0],cloth,_tier,_cache[key],"column/"+str(i))
		person.extend_rig()
		person.position = Vector3(item[1],0.,item[2])
		person.height = item[3]
		person.basis = Basis(Vector3.UP,-PI*.5+item[4]).scaled(Vector3.ONE*person.height)
		person.reveal(1.)
		_people.append(person)
	_piece.name = "Bread"
	_piece.mesh = Tailor.new().slice()
	var crumb := ShaderMaterial.new()
	crumb.shader = cloth
	_piece.material_override = crumb
	_piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_piece)
	pose(0.,-1.)


func pose(seconds: float, since_landing: float, alarm := 0., speech := 0.) -> void:
	var age := since_landing
	var t := seconds
	if _tier != GameState.graphics_quality():
		_tier = GameState.graphics_quality()
		for p in _people:
			p.shadows(_tier)
	_piece.visible = age >= 0.
	# Anchor the handoff in world space. A restored run goes directly to
	# the shared, seated pose without replaying either the wave or the lift.
	var up := smoothstep(LIFT,2.72,age)
	var offer := smoothstep(2.58,PASS,age)
	var take := smoothstep(PASS+.14,4.96,age)
	var quiet := GameState.flag("reduce_motion")
	var bread := LANDING.lerp(Vector3(-6.34,.677,-111.96),up)
	bread = bread.lerp(Vector3(-6.365,.528,-111.62),offer)
	bread = bread.lerp(Vector3(-6.525,.398,-111.48),take)
	bread.y -= .044*smoothstep(.0,.155,age)*(1.-up)
	if not quiet:
		# Briefly lift the bread clear of the child's knees before lowering
		# it into her hands. All the wrists follow this very same arc.
		bread.y += .051*sin(PI*offer)+.026*sin(PI*take)+take*.004*sin(t*2.35)
		bread.x += .053*sin(PI*offer)-.031*sin(PI*take)
	# The left hand arrives first. Move the crumb and the three grip
	# frames together, before solving the elbows and fingertip contacts.
	var weight := Transfer.sample(age,3.42,.34,.31,quiet)
	bread.y-=weight.z
	_piece.position = bread
	_piece.rotation = Vector3(.135*up+weight.w,-.33*offer+.6*take,-.47*up+.9*offer-.42*take)
	var mother := _people[0]
	var young := _people[1]
	mother.fabric.set_shader_parameter("speech",speech)
	Family.Head.Portrait.Acting.react(self,mother.fabric,t,speech,-.09,.45+.37*alarm,.22)
	var motion := .0 if quiet else t
	mother.reach(t,age,mother.to_local(bread),mother.to_local(young.position),alarm,quiet,speech)
	young.receive(motion,age,young.to_local(bread),alarm)
	var holding := smoothstep(.83,1.66,age)*(1.-smoothstep(3.75,4.16,age))
	var grasp := smoothstep(1.47,1.71,age)*(1.-smoothstep(3.59,3.83,age))
	var loaf := _piece.global_transform
	mother.gesture105(1,t,.28*alarm+.14*(1.-holding),quiet,Palm.Form.REACH)
	mother.contact(0,loaf*Palm.loaf(false,-1.),holding,grasp,t,quiet,false)
	mother.obstacle107(0,loaf,_piece.visible)
	var loads := Vector3(holding*grasp,.0,.0)
	for j in 2:
		# A brief overlap avoids a weightless pause at the handoff.
		var lift := smoothstep(2.84+.22*j,3.36+.19*j,age)
		var pressure := smoothstep(3.24+.17*j,3.58+.18*j,age)
		young.contact(j,loaf*Palm.loaf(true,j*2.-1.),lift,pressure,t,quiet,true)
		young.obstacle107(j,loaf,_piece.visible)
		loads[j+1]=lift*pressure
	# The corner above the child's left hand is the woman's grip.
	# Transmit the bent centres after both independent wrists have moved.
	mother.neighbour109(young)
	young.neighbour109(mother)
	# Pressure prints and the fraction of weight carried are different.
	# Normalise only over closed contacts. No phantom load on approach.
	var right := loads.z*smoothstep(3.55,3.62,age)
	var split := right/maxf(.0001,loads.y+right)
	var left := weight.y*(1.-split)
	support106 = Vector3(weight.x,left,weight.y-left)*minf(1.,loads.x+loads.y+loads.z)
	mother.load105.x=.31*loads.x+.69*support106.x
	young.load105=Vector2(loads.y,loads.z)*.31+Vector2(support106.y,support106.z)*.69
	_piece.material_override.set_shader_parameter(&"crust88",loads)
	var glance := smoothstep(1.98,2.46,age)
	var watch := smoothstep(.18,.76,age)
	var lower := smoothstep(3.22,4.43,age)
	mother.expression(t,alarm,Vector2(-2.12*glance,-1.74*watch+.69*glance),INF,false)
	young.expression(t,alarm,Vector2(1.93*watch-1.74*lower,-1.03*watch+1.96*up-2.56*lower))
	for i in range(2,_people.size()):
		var p := _people[i]
		var look := .0 if quiet else smoothstep(.23,.8,sin(t*.68+i))
		p.wait_in_yard(motion,i,alarm)
		for j in 2:
			if i==4:
				p.load105[j]=.53+.12*alarm
			else:
				p.gesture105(j,t,.12+.17*alarm+.06*sin(motion*1.72+i+j),quiet,Palm.Form.REACH)
		p.expression(t,alarm,Vector2(.77*look-.58,look*.9-1.31))
	for prisoner in _people:
		prisoner.garment.dress(prisoner,prisoner.fabric,t,quiet)


class Prisoner extends "res://src/rendering/village_people.gd".Walker:
	var hips := Vector3.ZERO
	var spine := Basis.IDENTITY
	var offered109 := PackedVector4Array()

	func neighbour109(other: Prisoner) -> void:
		var relative := global_transform.affine_inverse()*other.global_transform
		var radius := relative.basis.x.length()
		var points := PackedVector4Array()
		for v in other.offered109:
			var q: Vector3=relative*Vector3(v.x,v.y,v.z)
			points.append(Vector4(q.x,q.y,q.z,radius*v.w))
		fabric.set_shader_parameter(&"partner109",points)

	func extend_rig() -> void:
		for key in ["PalmL","PalmR"]:
			piece.skin.add_bind(add_bone(key),Transform3D.IDENTITY)
		piece.custom_aabb = AABB(Vector3(-.92,-.25,-1.14),Vector3(1.84,2.41,2.05))
		piece.visibility_range_end = 52.
		piece.visibility_range_end_margin = 2.

	# Unlike the wrist target, the obstacle must retain inverse actor scale.
	# A hidden prop has zero axes so the shader skips its inverse entirely.
	func obstacle107(j: int, support: Transform3D, enabled: bool) -> void:
		var frame := Transform3D(Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO),Vector3.ZERO)
		if enabled:
			frame=global_transform.affine_inverse()*support
		fabric.set_shader_parameter(&"object_l107" if j==0 else &"object_r107",frame)

	func contact(j: int, target: Transform3D, reach: float, pressure: float,
			time := .0, quiet := true, child := false, paper := false) -> void:
		var current := get_bone_pose(13+j)
		var goal := global_transform.affine_inverse()*target
		goal.basis=goal.basis.orthonormalized()
		var hand := current.interpolate_with(goal,reach)
		# As the hand approaches a shared grip, take the spring out of
		# the pose before contact. Neither bread nor paper may drift.
		var response: Vector3=fingers105[j].lag108(time,hand,quiet,smoothstep(.03,.86,reach))
		if not response.is_zero_approx():
			hand.basis=hand.basis*Basis(Vector3.BACK,response.z)*Basis(Vector3.UP,response.y)*Basis(Vector3.RIGHT,response.x)
		if reach>.0 or not response.is_zero_approx():
			var shoulder := get_bone_pose_position(3+2*j)
			var elbow := get_bone_pose_position(4+2*j)
			var pole := elbow-shoulder.lerp(current.origin,.5)
			_elbow(j,shoulder,hand.origin,pole)
			_joint(13+j,hand.origin,hand.basis)
		load105[j]=pressure*reach
		var open := 1.-load105[j]
		var form := Palm.Form.PAPER if paper else Palm.Form.BREAD
		var rays := Digits.rays108(form,2.*j-1.,child,hand,Vector3.ZERO,Vector3.ZERO,open)
		if j==0: offered109=rays
		fabric.set_shader_parameter(&"rays_l108" if j==0 else &"rays_r108",rays)
		fabric.set_shader_parameter(&"spread_l87" if j==0 else &"spread_r87",hand.basis.x*(.033*open))
		fabric.set_shader_parameter(&"open_l87" if j==0 else &"open_r87",hand.basis*Vector3(.0,.004,.024)*open)

	func _body(root: Vector3, lean: float, twist: float, tilt: float, chin: float, turn: float) -> void:
		hips = root
		spine = Basis.from_euler(Vector3(lean,twist,tilt))
		_joint(0,hips,spine)
		set_bone_pose_scale(0,Vector3(.874,1.,.823))
		_joint(1,hips+spine*Vector3(0.,.672,-.034), Basis.from_euler(Vector3(chin,turn,tilt*.61)))
		_joint(2,hips,spine)

	# The sleeve ends at a .31 upper arm and a .327 forearm. Project
	# the elbow onto the reach line before bending toward the pole.
	func _elbow(j: int,shoulder: Vector3,palm: Vector3,pole: Vector3) -> Vector3:
		var line := shoulder.direction_to(palm)
		var span := maxf(.001,shoulder.distance_to(palm))
		var along := (span*span+.31*.31-.327*.327)/(2.*span)
		var offset := sqrt(maxf(.0004,.31*.31-along*along))
		var elbow := shoulder+line*along+pole.slide(line).normalized()*offset
		_segment(3+j*2,shoulder,elbow,.31)
		_segment(4+j*2,elbow,palm,.327)
		return elbow

	func _arm(j: int, palm: Vector3, raising := .0, open := .0) -> void:
		var s := j*2.-1.
		var shoulder := hips+spine*Vector3(.174*s,.485+.003*breath103.x,.0)
		var target := spine.transposed()*(palm-shoulder)
		shoulder += spine*preload("res://src/rendering/shoulders102.gd").reach(s,target,.637/.62)
		var pole := Vector3(.62*s,-.91,.54).lerp(Vector3(.58*s,-.53,.1),raising)
		var elbow := _elbow(j,shoulder,palm,pole)
		var grip := Basis(Quaternion(Vector3.UP,elbow.direction_to(palm)))
		grip = grip.slerp(Basis(Vector3.FORWARD,-.28*s),raising*.83)
		grip = grip.slerp(Basis.from_euler(Vector3(-1.36,.1*s,-.39*s)),open)
		_joint(13+j,palm,grip)

	func _foot(j: int, at: Vector3, pole: Vector3, toe := .0) -> void:
		var s := j*2.-1.
		_bend(7+3*j,hips+Vector3(s*.088,.0,.0),at,pole,.412)
		_joint(9+3*j,at,Basis.from_euler(Vector3(toe,-.13*s,.0)))

	func _sit(turn: float) -> void:
		for j in 2:
			var s := j*2.-1.
			_foot(j,Vector3(s*.188+turn,.083,-.59+s*.055),Vector3(.33*s,1.,-.27),.35)

	func reach(t: float,age: float,bread: Vector3,side: Vector3,alarm: float,quiet: bool,speech := .0) -> void:
		var down := smoothstep(.08,1.68,age)
		var rise := smoothstep(LIFT,2.76,age)
		var give := smoothstep(2.56,3.54,age)
		var rest := smoothstep(3.64,4.88,age)
		var wave_time := fposmod(t-maxf(age,.0)+.74,7.88)
		var signal_up := smoothstep(.1,.98,wave_time)*(1.-smoothstep(3.14,4.15,wave_time))
		signal_up *= (1.-smoothstep(0.,.89,age))*(1.-alarm)
		var sign := .0 if quiet else sin(wave_time*4.3)*signal_up
		# Hold her breath as she commits to the descent, then let the
		# shoulders relax only after the nearer hand has taken the bread.
		var brace_down := smoothstep(.1,.45,age)-smoothstep(.72,1.31,age)
		var exhale := smoothstep(3.55,3.98,age)-smoothstep(4.21,4.91,age)
		var breath := .006*breathe103(t,.73,.47+.4*alarm,speech,false,quiet,1.-.86*brace_down)
		var shift := smoothstep(.06,.43,age)*(1.-smoothstep(.49,1.27,age))
		var glance := smoothstep(2.02,2.78,age)
		var stoop := smoothstep(.0,.42,age)*(1.-smoothstep(.45,1.55,age))
		var root := Vector3(-.023*signal_up,.842+breath,.022)
		root = root.lerp(Vector3(-.047,.346,.13),down)
		root = root.lerp(Vector3(.04,.417,.108),rise)
		root = root.lerp(Vector3(.077,.338,.117),rest)
		# Weight first onto the planted right foot, then the other knee.
		# Her gaze falls on the bread, then reaches the child before the hand.
		root.x += .061*shift+.027*give*(1.-rest)
		root.y -= .037*alarm*(1.-down)
		# Once her knee is down, pivot around it. The height of the
		# pelvis is constrained by the thigh, including during the offer.
		var knee := Vector3(-.157,.081,-.142)
		var seated := smoothstep(.47,1.,down)
		var across := Vector2(root.x-.088-knee.x,root.z-knee.z)
		var supported := knee.y+sqrt(maxf(.0,.412*.412-across.length_squared()))
		root.y = lerpf(root.y,supported,seated)
		var face := -.068+.17*signal_up-.96*down+.6*rise-.17*rest-.22*alarm
		_body(root,-.151-.948*down+.907*rise-.071*rest+breath-.084*shift-.044*exhale,
			-.15*signal_up-.41*give-.23*rest, .04*signal_up-.12*give-.047*shift,
			face-.47*stoop+.183*(glance-give)-.108*exhale,-.18*signal_up-.71*glance-.21*give)
		for j in 2:
			var s := j*2.-1.
			var ankle := Vector3(.122*s,.081,.075*s)
			var plant := smoothstep(.41,1.21,age) if j==0 else smoothstep(.15,.51,age)
			ankle = ankle.lerp(Vector3(.19*s,.081,.078-.191*s),plant)
			ankle.y += .04*sin(PI*plant)
			if j==0:
				# Lower the near knee onto the soil, heel behind the shin.
				var hip := hips+Vector3(-.088,.0,.0)
				var target := (knee-hip.lerp(ankle,.5)).normalized()
				var pole := Vector3(-.21,.34,-1.).lerp(target,seated)
				_bend(7,hip,ankle,pole,.412)
				_joint(9,ankle,Basis(Vector3.UP,.13))
			else:
				_foot(j,ankle,Vector3(.63*s,.31,-1.0))
		var raised := Vector3(-.353+.109*sign,1.674+.023*sign,-.262)
		var palm := Vector3(-.224,.954,-.192).lerp(raised,signal_up)
		palm = palm.lerp(Vector3(-.17,.816,-.272),smoothstep(.0,.63,age))
		palm = palm.lerp(bread+Vector3(-.058,.014-.028*rise,.014),smoothstep(.55,1.62,age))
		palm = palm.lerp(Vector3(.306,.515,-.238),rest)
		_arm(0,palm,signal_up,smoothstep(.74,1.61,age)*(1.-rest))
		var brace := Vector3(.187,1.053,-.251).lerp(Vector3(.339,.49,-.277),down)
		brace = brace.lerp(bread+Vector3(.056,-.036,.051),rise*(1.-give))
		brace = brace.lerp(side+Vector3(.013,.425,.048),give)
		_arm(1,brace,.0,rise*(1.-give))

	func receive(t: float,age: float,bread: Vector3,alarm: float) -> void:
		var look := smoothstep(1.28,2.44,age)
		var close := smoothstep(3.51,4.68,age)
		var move := smoothstep(2.65,3.46,age)
		var lean := smoothstep(2.27,3.25,age)*(1.-smoothstep(3.64,4.77,age))
		var flinch := smoothstep(.1,.54,age)*(1.-smoothstep(.67,1.58,age))
		var breath := breathe103(t,1.91,.37+.39*alarm,.0,true,GameState.flag("reduce_motion"))
		var start := smoothstep(2.16,2.41,age)-smoothstep(2.56,3.17,age)
		var gather := smoothstep(3.43,3.84,age)-smoothstep(4.18,4.83,age)
		_body(Vector3(-.027*look-.021*lean,.192,-.044*lean+.011*start),-.251+.129*look-.206*close+.012*breath-.105*lean+.048*start,
			.13+.14*move-.054*start,.048-.038*gather,.12+.17*look-.881*close+.021*breath-.28*alarm-.42*flinch-.084*gather,.29+.419*look-.731*close)
		_sit(.018)
		for j in 2:
			var s := j*2.-1.
			var hand := Vector3(s*.124,.461+s*.031,-.403)
			var to := bread+Vector3(.071*s,-.055,.052)
			# The near hand goes first. The second stays back on the knee
			# until the woman actually offers the bread.
			var reach := smoothstep(2.39,3.38,age) if j==0 else smoothstep(2.94,3.57,age)
			var arc := Vector3(.031*s,.054+.018*s,.016)*sin(PI*reach)
			_arm(j,hand.lerp(to,reach)+arc,.0,reach)

	func wait_in_yard(t: float,i: int,alarm: float) -> void:
		var phase := i*1.23
		var slow := sin(t*(.66+.017*i)+phase)
		var sway := breathe103(t,phase,.23+.39*alarm,.0,role in [Family.Role.CHILD,Family.Role.YOUTH],
				GameState.flag("reduce_motion"))
		var paired := i==2 or i==7
		var leans := i==3 or i==8
		var pail := i==4
		var standing := i in [4,6,9]
		var transfer := smoothstep(.28,.92,sin(t*.66+phase))-.5
		var pos := Vector3(.104*transfer if standing else .0,.809 if standing else .188,.0)
		var lean := -.236 if standing else -.388
		var turn := .21*slow-.37 if paired else .194*slow
		var tilt := -.092 if paired else (.149 if leans else .037*sin(phase))
		var duck := smoothstep(.19+.18*sin(phase),1.,alarm)*(.73+.27*cos(phase))
		if standing:
			pos.y -= .043*duck
			tilt += .04*transfer
		_body(pos,lean+.013*sway-.105*duck,turn*.56,tilt,-.354-.134*slow+.019*sway-.29*duck,turn+.23*duck)
		if standing:
			for j in 2:
				var s := j*2.-1.
				_foot(j,Vector3(s*.117,.081,.093*s),Vector3(.19*s,0.,-1.))
		else:
			_sit(.04*slow)
		if pail:
			var at := Vector3(.019+.037*transfer,1.009+.017*sway+.028*duck,-.332+.03*duck)
			_joint(2,at,Basis(Vector3.RIGHT,.063*slow))
			for j in 2:
				var s := j*2.-1.
				var rim := get_bone_pose(2)
				var hand := rim*Vector3(.126*s,.057,.0)
				_arm(j,hand)
				_joint(13+j,hand,rim.basis*Basis(Vector3.UP,PI*.5*s))
		elif paired:
			_arm(0,Vector3(.051,.536,-.239))
			_arm(1,Vector3(.57,.449 if i==2 else .375,.0))
		elif leans:
			_arm(0,Vector3(.093,.464,-.321))
			_arm(1,Vector3(-.069,.393,-.266))
		elif i==5:
			_arm(0,Vector3(-.094,.559+.034*slow,-.364))
			_arm(1,Vector3(.155,.4,-.448))
		else:
			_arm(0,Vector3(.136,1.185+.022*sway,-.196))
			_arm(1,Vector3(-.173,1.075,-.217))

class Tailor extends "res://src/rendering/village_people.gd".Pattern:
	var actor := 0
	var by_fence := false

	func cut(i: int,quality: int,road := false) -> ArrayMesh:
		by_fence=road
		actor = i
		role = PLACES[i][0]
		fine = quality > 0 and i<5
		kerchief = i in [0,4,7]
		petite = role in [Family.Role.CHILD,Family.Role.YOUTH]
		frame_width = .861 if petite else .923 if kerchief else .974
		guard = false
		coat = _tone(COATS[i])
		scarf = _tone(CAPS[i])
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_bind(0)
		_jacket()
		_repairs()
		_bind(1)
		_profile()
		_details()
		if i==4:
			_bind(2)
			_bowl()
		for j in 2:
			var s := j*2.-1.
			_bind(3+j*2)
			Family.Body.arm(self,s,coat,false,false,true,true)
			_bind(13+j)
			_hand(s)
			Family.Body.leg(self,s,coat.darkened(.27),Family.REED,Family.SOLE,.204,petite,true)
		return finish_cut()


	func _repairs() -> void:
		var tint := coat.darkened(.41)
		if kerchief:
			egg(Vector3(.0,.369,-.188),Vector3(.051,.042,.044),scarf.darkened(.24),Vector3(.15,.16,.51),12)
			rail(Vector3(.0,.352,-.176),Vector3(.038,.267,-.202),.046,.028,scarf.darkened(.22))
		for s: float in [-1.,1.]:
			if kerchief:
				var start := Vector3(s*.164,.492,-.083)
				var end := Vector3(.009,.38,-.196)
				tube(start,end,.048,scarf.darkened(.13),.011,9)
				face(start,Vector3(s*.216,.421,-.078),end,end,scarf.darkened(.19))
			var patch := Vector3(.099*s,.223,-.142)
			var axes := Basis(Vector3.UP,-s*.44)
			box(patch,Vector3(.072,.11,.015),tint,axes)
			for k in 6:
				rail(patch+axes*Vector3(-.028,.051-.019*k,-.011),
					patch+axes*Vector3(-.032,.04-.019*k,-.011),.003,.003,coat.lightened(.047))

	func _details() -> void:
		for s: float in [-1.,1.]:
			if kerchief:
				for k in 3:
					var v := Vector3(.009*s,-.128,-.1)
					var w := Vector3((.025+.015*k)*s,-.165-.013*k,-.073)
					rail(v,w,.016,.009,scarf.darkened(.1*k))
			elif role==Family.Role.GRANDFATHER:
				egg(Vector3(.023*s,-.042,-.113),Vector3(.029,.009,.011),_tone(.24),Vector3(.14,-.27*s,-.3*s),9)

	func _hand(s: float) -> void:
		var form := Palm.Form.REACH
		if by_fence and (actor==0 and s<.0 or actor==1):
			form = Palm.Form.BREAD
		elif actor==4:
			form = Palm.Form.CUP
		Palm.build(self,s,Family.SKIN,form,not fine)

	func _bowl() -> void:
		var iron := _tone(.27)
		var lip := _tone(.62)
		tube(Vector3.ZERO,Vector3.UP*.119,.093,iron,.108,23)
		tube(Vector3.UP*.119,Vector3.UP*.123,.102,Family.SOLE,.101,24)
		for k in 24:
			var a := TAU*k/24.
			var b := TAU*(k+1)/24.
			tube(Vector3(.107*cos(a),.123,.107*sin(a)),Vector3(.107*cos(b),.123,.107*sin(b)),.005,lip,.005,7)
		var arc: Array[Vector3] = []
		for k in 15:
			var t := PI*k/14.
			arc.append(Vector3(.113*cos(t),.082-.064*sin(t),-.131*sin(t)))
		wire(arc,.005,lip)

	func slice() -> ArrayMesh:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_clear_hand_chart91()
		# Standalone props must skip the skirt collision pass. Attachment
		# zero would tag every point below 78 mm as a moving hem, making
		# the shader push the crust outwards and flatten its underside.
		attachment=2
		var crust := _tone(.079)
		var rye := _tone(.253)
		var adult := Palm.capsules(Palm.Form.BREAD,-1.,false)
		var left := Palm.capsules(Palm.Form.BREAD,-1.,true)
		var right := Palm.capsules(Palm.Form.BREAD,1.,true)
		# One continuous crust instead of overlapping bread and crumb shells.
		var rows := []
		var tones := []
		var chart := []
		for i in 25:
			var latitude := -PI*.5+PI*i/24.
			var line := PackedVector3Array()
			var tint := PackedColorArray()
			var uv := PackedVector2Array()
			for j in 37:
				var a := TAU*j/36.
				var q := Vector3(sin(a)*cos(latitude),sin(latitude),cos(a)*cos(latitude))
				for k in 3:
					q[k]=signf(q[k])*pow(absf(q[k]),2./3.)
				var p := q*Palm.BREAD_SIZE
				line.append(p)
				var c := crust.lerp(rye,smoothstep(.854,.93,q.y)).darkened(.15*sin(j*7.323+i*5.61))
				c.g=Palm.shade_at(p,adult,.975)
				c.b=Palm.shade_at(p,left,.756)
				c.a=.7+.25*Palm.shade_at(p,right,.756)
				tint.append(c)
				uv.append(Vector2(a*.072,latitude*.04))
			rows.append(line)
			tones.append(tint)
			chart.append(uv)
		Family.Weave.panel(self,rows,tones,chart,true,true)
		for i in 32:
			var u := .037*cos(i*2.39)*(.65+.33*sin(i*.88))
			var v := .055*sin(i*1.72)
			var h := .034*pow(1.-pow(absf(u)/.058,3.)-pow(absf(v)/.087,3.),1./3.)
			var r := .0008+.0012*fposmod(i*1.387,1.)
			egg(Vector3(u,h,v),Vector3(r,.00045,r*1.23),crust.lightened(.043),Vector3.ZERO,6)
		return surface.commit()
