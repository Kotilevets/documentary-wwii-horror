extends Node3D
const Transfer := preload("res://src/rendering/transfer106.gd")
const Hair := preload("res://src/rendering/hair84.gd")
## Child at the threshold. The body turns about the hips while both
## boots stay planted. Local +Z looks into the room.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Motion := preload("res://src/rendering/motion83.gd")
const Costume := preload("res://src/rendering/costume83.gd")
const FACE := """
shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/portrait_detail.gdshaderinc"
#include "res://src/rendering/shaders/juvenile100.gdshaderinc"
uniform float growth100 = .72;
uniform float blink;
uniform float speech;
uniform float smile;
uniform vec2 look;
varying vec3 rest;
varying float seam;
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex(){
	rest=VERTEX*1000.;
	stage_lid100(VERTEX,UV,UV2,blink,look,0.);
	vec3 blinkPose100=VERTEX*1000.;
	float x=abs(blinkPose100.x);
	float y=blinkPose100.y;
	float u=blinkPose100.x/32.7;
	seam=y+42.+1.1*u+1.96*u*u;
	float front=smoothstep(36.,82.,-blinkPose100.z);
	float lip=front*(1.-smoothstep(23.,48.,x))*exp(-pow(.066*abs(seam),2.));
	float jaw=max(front*(1.-smoothstep(-81.,-56.,y)),lip*(1.-smoothstep(-1.,.9,seam)));
	VERTEX=juvenile100(blinkPose100,growth100);
	vec3 arch89=VERTEX;
	VERTEX.y+=.00165*front*smile*exp(-pow(.058*abs(y-44.),2.));
	VERTEX.y-=.0097*speech*jaw;
	VERTEX.x*=1.-lip*.06*speech;
	VERTEX.z+=.0018*speech*jaw;
	family_features(VERTEX,NORMAL,blinkPose100,1.);
	if(COLOR.b<.16){
		VERTEX=arch89+dental_pose89(blinkPose100,COLOR.b,speech,excursion90,NORMAL);
	}else{
		speaking_pose(VERTEX,NORMAL,blinkPose100,speech,blink,look);
	}
	cover103=COLOR.b>.20 && COLOR.b<.32 ? neck_contact103(VERTEX,collar_frame97,open_collar97) : 0.;
}
void fragment(){
	EMISSION=vec3(0.);
	float front=smoothstep(35.,79.,-rest.z);
	float x=abs(rest.x);
	float freckles=fract(52.982*fract(dot(floor(rest*1.05),vec3(.06711,.00583,.12615))));
	float red=front*exp(-pow(abs(rest.y+8.)*.04,2.))*(.34+.62*smoothstep(22.,43.,x));
	vec3 c=vec3(.562,.381,.265)*(.975+.52*(COLOR.r-COLOR.g)+.051*freckles);
	c*=mix(vec3(1.),vec3(1.12,.682,.68),red);
	c*=1.-.24*red*smoothstep(.964,.99,freckles);
	float mouth=front*(1.-smoothstep(20.,32.,x));
	c*=mix(vec3(1.),vec3(.83,.51,.56),mouth*(1.-smoothstep(1.5,5.,abs(seam))));
	float open=mouth*(1.-smoothstep(.63,1.60,abs(seam)));
	c=mix(c,vec3(.064,.018,.008),open*(.46+.54*smoothstep(.0,.19,speech)));
	ROUGHNESS=.68;
	if(COLOR.b>.65){
		vec2 eye=vec2(1.,1.46)*UV*1000.-look;
		float r=length(eye);
		vec3 iris=mix(vec3(.009),vec3(.128,.095,.053),smoothstep(3.,4.,r)*(1.-smoothstep(5.6,6.8,r)));
		c=mix(iris,vec3(.682,.617,.548),smoothstep(6.6,7.34,r));
		float glint=1.-smoothstep(.45,1.53,length(eye-vec2(2.18,1.4)));
		glint+=.36*(1.-smoothstep(.16,.74,length(eye+vec2(2.47,1.71))));
		EMISSION=vec3(.93*glint);
		ROUGHNESS=.24;
	}else if(COLOR.b>.39){
		c=vec3(.137,.075,.031)*(.47+freckles);
	}
	vec3 anchor87=rest;
	vec2 sight87=(VIEW * (mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
	c=portrait_tone(c,rest,UV*1000.,COLOR.b,seam,speech,blink,look,EMISSION,sight87);
	if(COLOR.b>.65) EMISSION=corneal90(UV*1000.,look,blink,COLOR.b,mat3(MODEL_MATRIX),mat3(INV_VIEW_MATRIX)*VIEW);
	float finish87=ROUGHNESS;
	float shine87=.19;
	surface87(anchor87.xy,smoothstep(47.,87.,-anchor87.z),COLOR.b,VERTEX,VIEW,NORMAL,finish87,shine87);
	head_finish91(anchor87,COLOR.b,step(.49,UV.x),vec3(-1.),VERTEX,c,NORMAL,finish87,shine87);
	vec3 transport89=face_transport89(anchor87.xy,COLOR.b,smoothstep(47.,87.,-anchor87.z),complexion87.x,footprint89(VERTEX));
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(1.,.217,.093,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
	vec2 incoming102=face_light102(anchor87.xy,COLOR.b,smoothstep(47.,87.,-anchor87.z),
		complexion87.x,footprint89(VERTEX),blink,finish87,shine87);
	AO=incoming102.x*visibility103(cover103,VERTEX);
	AO_LIGHT_AFFECT=.32+.27*smoothstep(.0,.32,cover103);
	BACKLIGHT=vec3(.112,.029,.016)*incoming102.y;
	ROUGHNESS=finish87;
	SPECULAR=shine87;
	ALBEDO=max(vec3(.005),c);
}"""
const Fabric86 := preload("res://src/rendering/stage_fabric86.gd")
const BOY_CUT := [Vector4(.118,.124,.101,0),Vector4(.061,.143,.11,0),
		Vector4(.004,.157,.122,.002),Vector4(-.052,.164,.134,.004),
		Vector4(-.109,.168,.143,.006),Vector4(-.166,.176,.149,.007)]
const KNIT := """
shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/costume83.gdshaderinc"
#include "res://src/rendering/shaders/stage_shoulder102.gdshaderinc"
#include "res://src/rendering/shaders/stage_contact103.gdshaderinc"
varying float weave_cover103;
#include "res://src/rendering/shaders/stage_fabric86.gdshaderinc"
varying vec3 p;
instance uniform float jacket86;
uniform vec3 thighs86[4];
instance uniform vec3 fringe85;
instance uniform vec3 coat85;
void vertex(){
	p=VERTEX*1000.;
	clavicle102(VERTEX,NORMAL);
	// The muffler lies forward of the chest. Its stripe and tassels
	// use the identical field so the sewn edges cannot separate.
	if(jacket86>.5 && COLOR.a>.285 && COLOR.a<.47 && VERTEX.x<0. && VERTEX.z>.065){
		float free85=1.-smoothstep(.085,.314,VERTEX.y);
		vec3 tip85=fringe85;
		tip85.z=max(.0,tip85.z-.27*tip85.x);
		tip85.y+=2.4*dot(tip85,tip85);
		float v86=clamp((.323-VERTEX.y)/.237,0.,1.);
		vec2 uv86=vec2((VERTEX.x+.087+.037*v86)/.061,v86);
		VERTEX+=.12*tip85*free85+scarf86(uv86,false)*smoothstep(.0,.13,v86);
		VERTEX+=contact86(VERTEX,vec3(0.,.07,0.),vec3(0.,.32,0.),.132)*free85;
	}else if(jacket86>.5 && VERTEX.y<.118){
		VERTEX+=skirt86(atan(VERTEX.x,VERTEX.z),(.118-VERTEX.y)/.284);
		VERTEX+=.16*coat85*(1.-smoothstep(-.166,.021,VERTEX.y));
		VERTEX+=contact86(VERTEX,thighs86[0],thighs86[1],.079);
		VERTEX+=contact86(VERTEX,thighs86[2],thighs86[3],.079);
	}
	weave_cover103=stage_contact103(VERTEX,NORMAL);
}
void fragment(){
	NORMAL=cloth_normal86(VERTEX,NORMAL,.55*jacket86);
	float fuzz=fract(52.982*fract(dot(floor(p),vec3(.06711,.00583,.12615))))-.5;
	float yarn=sin(p.x*1.84+p.z*.55+.62*cos(p.y*1.64))*sin(p.y*1.32);
	float rim=pow(1.-max(0.,dot(VIEW,NORMAL)),2.);
	float fabric=1.+(.17*fuzz+.063*yarn)*thread_visibility(p);
	if(COLOR.a>.79){
		fabric+=.22*cos(p.x*1.9+p.y*.51+p.z*1.37);
		ROUGHNESS=.61;
	}else{
		fabric+=.38*rim;
		ROUGHNESS=.92;
	}
	ALBEDO=costume_panel(COLOR.rgb*fabric,p,UV2,VERTEX,NORMAL);
	AO=visibility103(weave_cover103,VERTEX);
	AO_LIGHT_AFFECT=.63;
}"""
const CAP := Color(.293,.197,.137,.32)
const KNITTING := Color(.554,.427,.287,.31)
const SCARF := Color(.331,.093,.048,.45)
const COAT := Color(.131,.105,.07,.18)
const LINING := Color(.086,.069,.049,.17)
const HAIR := Color(.104,.052,.021,.91)
const MITTEN := Color(.334,.259,.157,.39)
const BOOT := Color(.059,.046,.039,.53)
var hips: Array[Node3D] = []
var knees: Array[Node3D] = []
var _head := Node3D.new()
var _body := Node3D.new()
var _coat_spring := preload("res://src/rendering/cloth85.gd").new()
var _overcoat: MeshInstance3D
var _coat86 := Fabric86.new()
var _scarf86 := Fabric86.new(false)
var _upper: Array[Node3D] = []
var _lower: Array[Node3D] = []
var _palms: Array[Node3D] = []
var _skin := ShaderMaterial.new()
var _thread := ShaderMaterial.new()
var _st := SurfaceTool.new()
var _fine := true
var _first := 0


func build(quality: int) -> void:
	_fine = quality>0
	_skin.shader = Shader.new()
	_skin.shader.code = FACE
	# The boy at the threshold, the whistler and the man under the apple tree.
	Portrait.bind_skin(_skin, Portrait.Cast.BOY, "lida_brother")
	Portrait.Cornea.track(_head,_skin)
	_skin.set_shader_parameter(Portrait.Acting.TRAVEL,7.55)
	_thread.shader = Shader.new()
	_thread.shader.code = KNIT
	_head.name = "Boy"
	add_child(_head)
	add_child(_body)
	_portrait()
	_coat()
	for i in 2:
		for group in [_upper,_lower,_palms]:
			var part := Node3D.new()
			group.append(part)
			add_child(part)
		_arm(i)
	sample(0.,0.,false)


func face() -> Vector3:
	return _head.to_global(Vector3(0,.003,-.097))


func _begin() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_uv2(Vector2.ZERO)
	_first = 0


func _end(parent: Node3D) -> void:
	_st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = _st.commit()
	m.material_override = _thread
	parent.add_child(m)
	if parent==_body and not parent.has_meta(&"_stage_jacket102"):
		Costume.Body.bind_jacket(parent,m)


func _skin_ring(steps: int) -> void:
	for j in steps:
		var a := _first-steps+j
		var b := _first-steps+(j+1)%steps
		for i: int in [a,a+steps,b,b,a+steps,b+steps]:
			_st.add_index(i)


# Each section is height, half width, half depth, then Z offset.
func _form(rows: Array, color: Color, fold := 0., count := 24, base := Vector3.ZERO, axes := Basis.IDENTITY) -> void:
	if color.a>.15 and color.a<.65:
		var sewn := Costume.sew(_st,_first,rows,color,fold,count,Transform3D(axes,base),_fine)
		if sewn>0:
			_first += sewn
			return
	var steps := count if _fine else maxi(6,int(count*.71))
	_st.set_color(color)
	for j in rows.size():
		var row: Array = rows[j]
		for i in steps:
			var a := TAU*i/steps
			var r := fold*(.0037*sin(a*13.+j*.48)+.0019*cos(a*8.-j*.54)+.0011*sin(31.*a-.37*j))
			var p := Vector3((row[1]+r)*sin(a),row[0]+.0026*fold*sin(5.*a+j),row[3]+(row[2]+r)*cos(a))
			_st.add_vertex(base+axes*p)
		if j>0:
			_skin_ring(steps)
		_first += steps


func _rod(a: Vector3, b: Vector3, r: float, c: Color, top := -1., count := 9) -> void:
	var high := top if top>=0. else r
	var d := a.distance_to(b)
	var axes := Basis(Quaternion(Vector3.UP,(b-a)/d))
	_form([[0,r,r,0],[d,high,high,0]],c,0.,count,a,axes)


func _oval(p: Vector3, size: Vector3, c: Color, turn := Vector3.ZERO, steps := 14) -> void:
	var rows := []
	var count := maxi(5,steps/2)
	for i in count+1:
		var a := PI*i/count
		var s := maxf(.003,sin(a))
		rows.append([-size.y*cos(a),size.x*s,size.z*s,0.])
	_form(rows,c,0.,steps,p,Basis.from_euler(turn))


func _curved(a: Vector3, b: Vector3, bend: Vector3, r: float, tint: Color, tip: float, segments := 7) -> void:
	var prev := a
	for j in range(1,segments+1):
		var t := j/float(segments)
		var p := a.lerp(b,t)+bend*4.*t*(1.-t)
		_rod(prev,p,lerpf(r,tip,t-1./segments),tint,lerpf(r,tip,t),6)
		prev = p


func _portrait() -> void:
	var face_mesh := MeshInstance3D.new()
	face_mesh.mesh = Portrait.make(Shape.SECTIONS.Head,3)
	face_mesh.material_override = _skin
	_head.add_child(face_mesh)
	_begin()
	Hair.new().stage(_head,Hair.Style.BONNET,HAIR,_fine)
	var tilt := Basis.from_euler(Vector3(.035,-.03,-.117))
	_form([[.054,.099,.111,0],[.065,.106,.117,0],[.093,.104,.122,.005],
			[.116,.091,.111,.008],[.14,.069,.092,.017],[.158,.043,.066,.025],
			[.171,.005,.017,.031]],CAP,.69,63,Vector3.ZERO,tilt)
	_form([[.046,.093,.108,0],[.049,.105,.115,0],[.056,.108,.12,0],
			[.087,.105,.121,0],[.091,.098,.115,0]],KNITTING,.29,58,Vector3.ZERO,tilt)
	for h: float in [.058,.081]:
		_form([[h,.11,.122,0],[h+.003,.109,.123,0]],SCARF,.21,57,Vector3.ZERO,tilt)
	for j in 68:
		var a := TAU*j/68.
		var p := tilt*Vector3(.106*sin(a),.06,.119*cos(a))
		var q := tilt*Vector3(.105*sin(a),.079,.12*cos(a))
		_rod(p,q,.0029,KNITTING.darkened(.081))
	for j in 19:
		var a := 2.39996*j
		var p := Vector3(.074*sin(a),.135,.082*cos(a)+.012)
		_curved(tilt*p,tilt*Vector3(0,.169,.024),tilt*Vector3(.01*sin(a),.008,.022*cos(a)),
				.0029,CAP.darkened(.084),.002)
	_oval(tilt*Vector3(0,.169,.032),Vector3(.026,.016,.027),CAP)
	_end(_head)


func _coat() -> void:
	# Two joint pivots let the same pair of boots leave the bench.
	for s: float in [-1,1]:
		var hip := Node3D.new()
		var knee := Node3D.new()
		hips.append(hip)
		knees.append(knee)
		add_child(hip)
		hip.position = Vector3(.076*s,.603,.026-.031*s)
		hip.add_child(knee)
		knee.position = Vector3(0,-.259,.022)
		var boot := Vector3(0,-.339,-.022)
		_begin()
		_form([[-.005,.038,.097,.042],[.013,.046,.106,.041],[.037,.049,.099,.036],
				[.066,.046,.069,.015],[.103,.049,.051,0],[.173,.058,.062,0],
				[.243,.061,.066,0],[.25,.059,.064,0]],BOOT,.68,24,boot,Basis(Vector3.UP,.11*s))
		_form([[.226,.067,.069,0],[.239,.064,.064,0],[.316,.059,.063,.026],
				[.339,.076,.067,.022],[.363,.065,.063,.021],[.383,.022,.021,.019]],
				LINING,1.26,27,boot)
		_end(knee)
		_begin()
		_form([[-.288,.057,.055,.023],[-.256,.076,.067,.022],[-.188,.064,.071,.018],
				[.012,.083,.087,0]],LINING,1.26,27)
		_end(hip)
	_begin()
	_form([[-.166,.176,.149,.007],[-.156,.174,.149,.007],[-.105,.167,.142,.006],
			[-.033,.162,.13,.004],[.027,.153,.115,0],[.118,.124,.101,0],[.177,.127,.116,0],
			[.248,.135,.113,.002],[.286,.141,.115,.004],[.312,.142,.105,.004],
			[.322,.132,.102,.004],[.335,.125,.095,.006],[.35,.105,.089,.006],
			[.373,.064,.057,0]],COAT,.82,40)
	var edge := Vector3(.021,0,0)
	var lower := Vector3(.034,-.163,.156)
	var middle := Vector3(.034,.083,.11)
	var neck := Vector3(.034,.329,.112)
	_first += Costume.panel(_st,_first,lower-edge,lower+edge,middle-edge,middle+edge,
			COAT.darkened(.16),Vector2(.003,-.002),_fine)
	_first += Costume.panel(_st,_first,middle-edge,middle+edge,neck-edge,neck+edge,
			COAT.darkened(.16),Vector2(.003,.011),_fine)
	for i in 5:
		var p := Vector3(.034,.249-i*.08,[.127,.126,.118,.128,.145][i])
		_oval(p,Vector3(.011,.012,.005),BOOT)
		_rod(p+Vector3(0,-.005,.005),p+Vector3(0,.004,.005),.0015,MITTEN)
	for s: float in [-1.,1.]:
		_rod(Vector3(.078*s,.084,.092),Vector3(.128*s,.014,.072),.008,LINING)
	# A striped muffler, with one end falling free of the jacket.
	var slant := Basis.from_euler(Vector3(.08,.0,-.14))
	var at := Vector3(-.005,.364,.023)
	_form([[-.071,.046,.054,.007],[-.058,.112,.116,.008],[-.044,.123,.123,.009],
			[-.019,.118,.123,.0],[-.006,.124,.119,.001],[.016,.113,.11,.0],
			[.041,.103,.106,.0],[.057,.083,.079,.0],[.058,.065,.062,.0]],
			SCARF,.61,52,at,slant)
	_form([[-.04,.126,.126,.009],[-.031,.126,.124,.008]],KNITTING,.29,52,at,slant)
	_form([[.012,.118,.117,.0],[.018,.116,.115,.0]],KNITTING,.22,52,at,slant)
	var left := Vector3(-.121,.125,.099)
	var right := Vector3(-.062,.113,.122)
	var a := Vector3(-.087,.336,.143)
	var b := Vector3(-.026,.319,.161)
	_first += Costume.panel(_st,_first,left,right,a,b,SCARF,Vector2(.008,.013),_fine)
	var trim := Vector3.BACK*.002
	_first += Costume.panel(_st,_first,left.lerp(a,.09)+trim,right.lerp(b,.09)+trim,
			left.lerp(a,.153)+trim,right.lerp(b,.153)+trim,KNITTING,Vector2(.008,.001),_fine)
	for i in 9:
		var u := i/8.
		var tip := left.lerp(right,u)+Vector3.BACK*.032*u*(1.-u)
		_rod(tip,tip+Vector3(.003*sin(i),-.031-.011*cos(i),-.002),.0035,KNITTING,.0015)
	_end(_body)
	_overcoat = _body.get_child(-1) as MeshInstance3D
	_overcoat.set_instance_shader_parameter(&"jacket86",1.)


func _arm(i: int) -> void:
	var side := -1. if i==0 else 1.
	_begin()
	_form([[-.043,.017,.012,0],[-.034,.041,.039,0],[.001,.051,.049,0],
			[.049,.054,.051,0],[.09,.05,.051,0],[.172,.044,.045,0],
			[.193,.048,.045,0],[.211,.046,.051,0],[.246,.029,.022,0],[.26,.003,.002,0]],COAT,.91,26)
	_end(_upper[i])
	_begin()
	_form([[-.032,.041,.036,0],[0,.047,.051,0],[.078,.043,.052,0],[.093,.051,.044,0],
			[.114,.044,.044,0],[.162,.042,.042,0],[.183,.046,.041,0],[.189,.031,.032,0]],COAT,.89,24)
	_form([[.141,.048,.048,0],[.149,.054,.054,0],[.166,.053,.054,0],[.179,.054,.053,0],
			[.188,.049,.048,0],[.193,.033,.029,0]],LINING,.29,32)
	_end(_lower[i])
	_begin()
	_form([[-.014,.016,.013,.0],[.0,.026,.021,.0],[.034,.033,.021,.0],
			[.058,.032,.018,.002],[.078,.027,.016,.006],
			[.09,.016,.011,.01],[.094,.005,.004,.012]],MITTEN,0.,24,Vector3.ZERO,Basis(Vector3.RIGHT,PI*.5))
	_curved(Vector3(-side*.015,.005,.017),Vector3(-side*.039,.016,.059),
			Vector3(-.009*side,.0,.004),.015,MITTEN,.01)
	_oval(Vector3(-side*.039,.016,.059),Vector3(.009,.009,.011),MITTEN)
	var band := Basis(Vector3.RIGHT,PI/2.)
	_form([[-.013,.027,.023,0],[.007,.029,.024,0],[.027,.033,.022,0]],SCARF,
			.32,22,Vector3.ZERO,band)
	for j in 3:
		var z := .033+.009*j
		_rod(Vector3(-.016,-.018,z),Vector3(.016,-.019,z),.002,KNITTING)
	_end(_palms[i])


func _pose_arm(i: int, reach: float, support := Vector4.ZERO) -> void:
	var side := -1. if i==0 else 1.
	var rest := _body.transform*Vector3(.087*side,.046,.165)
	var aim := Vector3(-.065,.891,.412)
	var wrist := rest.lerp(aim,reach)
	wrist.y += .095*sin(PI*reach)-support.z
	_palms[i].rotation = Vector3(.26-.43*reach,-.56*side-.34*reach,side*(.45-.19*reach)+support.w)
	var toy := wrist+_palms[i].basis*Vector3(.0,.047,.043) if support.y>.0 else Vector3.INF
	fit_sleeve104(i,wrist,Vector3(side*.07,-1,-.72),toy,.18+.26*support.y)


# The whistle, seed walk and gift have different hand targets. Solve
# their sleeves on the same shoulder, including when a pose is revisited.
func fit_sleeve104(i: int, wrist: Vector3, pole: Vector3, item105 := Vector3.INF, effort105 := .18) -> void:
	var side := -1. if i==0 else 1.
	var start := Costume.Body.socket(_body.transform,Vector3(.117*side,.308,.007),wrist,.401,1.,_body)
	var axis := start.direction_to(wrist)
	var span := maxf(.001,wrist.distance_to(start))
	var along := (.211*.211-.19*.19+span*span)/(2.*span)
	var joint := start+axis*along+pole.slide(axis).normalized()*sqrt(maxf(0.,.211*.211-along*along))
	joint = Costume.Bend.Tailor.clear_ribs(start,joint,wrist,_body.transform,.047)
	for pair in [[_upper[i],start,joint,.211],[_lower[i],joint,wrist,.19]]:
		var part: Node3D = pair[0]
		var run: Vector3 = pair[2]-pair[1]
		var frame := Basis(Quaternion(Vector3.UP,run.normalized()))
		frame.y = run/float(pair[3])
		part.transform = Transform3D(frame,pair[1])
	var grip105 := Costume.Bend.Fore.Grip.new(.19,_palms[i].basis.x,_palms[i].basis.z,effort105)
	if item105.is_finite():
		grip105.rod(item105,item105,.028)
	Costume.Bend.follow(_upper[i],_lower[i],.211,.047,false,_body,-INF,null,grip105)
	_palms[i].position = wrist


func gift() -> Vector3:
	return _palms[0].to_global(Vector3(.0,.047,.043))


func sample(t: float, speech: float, still: bool, give := -1.) -> void:
	var receiving := t>=2.21
	if still:
		t = 0.
		speech = 0.
	var peek := 1. if still else smoothstep(.0,.71,t)
	var smile := 1. if still else smoothstep(.33,.84,t)
	var reach := float(receiving) if still else smoothstep(1.51,2.63,t)
	var inhale := Costume.Body.Air.breathe(_body,t,1.63,.32,speech,true,still,Costume.Body.Air.CHILD)
	var rock := 0. if still else .011*inhale
	var shift := smoothstep(1.37,1.74,t)-smoothstep(2.04,2.59,t)
	_body.position = Vector3(.012*shift,.607+.004*inhale,-.011*shift)
	_body.rotation = Vector3(.036+.14*peek+.046*reach+rock,.076*reach,.052-.11*peek)
	_head.position = _body.transform*Vector3(.007,.486,.006)
	var nod := sin(PI*smoothstep(.953,1.61,t))
	var pitch := .096+.124*peek-.121*smile+.078*nod+.114*reach
	var yaw := -.051+.087*peek+.018*sin(t*2.1)
	_head.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,-.137+.049*reach+rock)*Basis(Vector3.UP,PI)
	_head.scale = Vector3(.88,.869,.878)
	var blink := Motion.Blink.sample(t,.79,3.85,3.472)
	blink = maxf(blink,Motion.Blink.pulse(t-2.656,2.67))
	_skin.set_shader_parameter("blink",blink)
	_skin.set_shader_parameter("speech",clampf(speech,0.,1.))
	Portrait.Acting.react(self,_skin,t,speech,.39*smile,.05,.79)
	Hair.move_locks(_head,t,still,.84)
	preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,_body,Vector3(.007,.344,.008),.05,.052,.072)
	Portrait.Acting.Mood.accent(_skin,t,smile)
	var look := Vector2(.81-.52*peek,-2.08+1.83*smile-.92*reach-.61*shift)
	_skin.set_shader_parameter("look",look+Motion.fixation(t,.92)*.66)
	_pose_arm(0,reach,Transfer.whistle(give,still))
	_pose_arm(1,0.)
	dress86(t,still)


func dress86(t: float, still: bool) -> void:
	var xf := _body.global_transform if is_inside_tree() else _body.transform
	_coat_spring.advance(t,xf.origin,xf*Vector3(-.06,.32,.151),still,.62)
	var axes := xf.basis.orthonormalized().transposed()
	_overcoat.set_instance_shader_parameter(&"fringe85",axes*(_coat_spring.knot+_coat_spring.middle*.54))
	_overcoat.set_instance_shader_parameter(&"coat85",axes*_coat_spring.middle*.58)
	_coat86.tube(BOY_CUT)
	_coat86.clear_contacts()
	var thighs := PackedVector3Array()
	for i in 2:
		var leg := _body.transform.affine_inverse()*hips[i].transform
		var knee := leg*knees[i].position
		_coat86.capsule(leg.origin,knee,.082)
		thighs.append(leg.origin)
		thighs.append(knee)
	_coat86.advance(t,xf,still,.62,.034)
	_thread.set_shader_parameter(&"shell86",_coat86.shift)
	_thread.set_shader_parameter(&"thighs86",thighs)
	_scarf86.strip(Vector3(-.087,.336,.143),Vector3(-.026,.319,.161),
			Vector3(-.121,.092,.099),Vector3(-.062,.079,.122),Vector3(0.,0.,.006))
	_scarf86.clear_contacts()
	_scarf86.capsule(Vector3(0,.07,0),Vector3(0,.32,0),.136)
	_scarf86.advance(t,xf,still,1.23,.043)
	_thread.set_shader_parameter(&"sash86",_scarf86.shift)
