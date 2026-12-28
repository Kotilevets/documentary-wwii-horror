extends Node3D
const Hair := preload("res://src/rendering/hair84.gd")
## A seated fisherman. The free hand follows the son's float. His other
## hand, hazel rod and line share an origin, even while the reed flexes.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Motion := preload("res://src/rendering/motion83.gd")
const Costume := preload("res://src/rendering/costume83.gd")
const SEAT := Vector3(-1.46,.19,.74)
const SON := Vector3(0,1.26,1.37)
const QUILL := Vector3(.46,0,-3.95)
const POLE := Vector3(-1.61,.821,.188)
const FLOAT_POS := Vector3(-2.70,.0,-4.74)
const SKIN := Color(.392,.274,.196,.12)
const LINEN := Color(.716,.657,.52,.26)
const CUFF := Color(.533,.491,.404,.26)
const TROUSERS := Color(.089,.079,.059,.33)
const TWINE := Color(.38,.29,.17,.51)
const LEATHER := Color(.058,.038,.027,.64)
const BARK := Color(.137,.082,.051,.68)
const HAIR := Color(.043,.024,.016,.84)
const BRASS := Color(.37,.27,.119,.96)
const CLOTH := """
shader_type spatial;
render_mode cull_disabled, sss_mode_skin;
#include "res://src/rendering/shaders/scatter89.gdshaderinc"
#include "res://src/rendering/shaders/costume83.gdshaderinc"
#include "res://src/rendering/shaders/stage_shoulder102.gdshaderinc"
#include "res://src/rendering/shaders/stage_contact103.gdshaderinc"
varying float weave_cover103;
#include "res://src/rendering/shaders/forearm91.gdshaderinc"
#include "res://src/rendering/shaders/wrist106.gdshaderinc"
instance uniform vec3 tissue106;
varying vec3 rest;
void vertex() { rest = VERTEX;
	bridge106=wrist106(VERTEX,mat3(MODELVIEW_MATRIX));
	clavicle102(VERTEX,NORMAL);
	weave_cover103=stage_contact103(VERTEX,NORMAL);
}
float fleck(vec3 p){
	return fract(sin(dot(floor(p),vec3(31.8,21.5,51.34)))*14451.178)-.5;
}
void fragment(){
	vec3 p=rest*1000.;
	float zone=COLOR.a;
	bool fore106=UV2.y<-.5 && abs(zone-.12)<.004;
	if(fore106)p=vec3(UV.x,UV2.x,UV.y);
	float g=fleck(p*.69);
	float value=1.+g*.065;
	float rough=.76;
	if(zone>.92){
		METALLIC=.63;
		rough=.36;
	}else if(zone>.76){
		value+=.12*cos(p.y*.65+p.z*.61+sin(.1*p.x))+.27*g;
	}else if(zone>.58){
		float band=sin(p.x*.64+sin(.25*p.z)+cos(.04*p.y)+p.z*.34);
		value+=.34*g+.078*band+.13*sin(.27*p.x+.11*p.z+.06*p.y);
	}else if(zone>.44){
		float a=atan(p.x,p.z);
		float ring=(length(p.xz)*1.36+p.y*1.4);
		value+=.33*g+.134*sin(ring)+.17*sin(a*105.+.89*cos(ring));
	}else if(zone>.19){
		float warp=sin(2.8*p.x+p.z*1.3+sin(.09*p.y));
		float weft=sin(3.62*p.y-.51*p.z);
		value+=(.138*g+.052*warp*weft)*thread_visibility(p)+.025*sin(p.x*.058+.031*p.z);
	}else{
		value+=.048*g;
	}
	ALBEDO=costume_panel(COLOR.rgb*value,p,UV2,VERTEX,NORMAL);
	SSS_STRENGTH=.0;
	SSS_TRANSMITTANCE_COLOR=vec4(.0);
	SSS_TRANSMITTANCE_DEPTH=.015;
	SPECULAR=.5;
	if(fore106){
		// Keep the fine relief, but don't tile wrist pigment up the arm.
		// Match the hand's base tint and skin response at the overlap.
		NORMAL=wrist_normal106(NORMAL,bridge106);
		vec3 plain106=ALBEDO*.94;
		forearm91(p,VERTEX,NORMAL,ALBEDO,rough);
		ALBEDO=mix(plain106,ALBEDO,.57);
		float wrist106=smoothstep(192.,280.,p.y);
		rough=mix(rough,.623,wrist106);
		SPECULAR=.31;
		vec3 scatter106=hand_transport89(.0,.0,.0,footprint89(VERTEX));
		SSS_STRENGTH=scatter106.x;
		SSS_TRANSMITTANCE_COLOR=vec4(1.,.217,.093,scatter106.y);
		SSS_TRANSMITTANCE_DEPTH=scatter106.z;
		vessels106(p,VERTEX,NORMAL,ALBEDO,rough,tissue106);
	}else if(abs(zone-.12)<.004 && p.y>482.) ALBEDO=collar_skin96(ALBEDO,atan(p.x,-21.-p.z),687.-p.y,.51);
	ROUGHNESS=rough;
	AO=visibility103(weave_cover103,VERTEX);
	AO_LIGHT_AFFECT=.63;
}
"""
const FACE := """
shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/portrait_detail.gdshaderinc"
uniform float jaw;
uniform float blink;
uniform float smile;
uniform vec2 glance;
varying vec3 rest;
varying float gap;
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex(){
	rest=VERTEX;
	stage_lid100(VERTEX,UV,UV2,blink,glance,.067*max(0.,smile));
	vec3 blinkPose100=VERTEX;
	// The live collar already draws the bottom ring onto the shirt.
	// Keep the tissue under the jaw when he leans towards his son.
	float throat=1.-smoothstep(-.154,-.094,blinkPose100.y);
	VERTEX.xz*=1.-.047*throat;
	VERTEX.y+=.004*throat;
	float x=abs(blinkPose100.x), y=blinkPose100.y;
	float front=smoothstep(.05,.087,-blinkPose100.z);
	float u=blinkPose100.x/.0327;
	gap=y+.042+.0011*u+.00226*u*u;
	float lip=exp(-pow(abs(gap)*56.,2.))*(1.-smoothstep(.031,.055,x))*front;
	// Keep the father's resting mouth shape. The shared motion now
	// draws both corners, the cheek and the lower lid in one pass.
	VERTEX.y+=lip*.0009*smoothstep(.002,.035,x);
	VERTEX.x-=lip*blinkPose100.x*.09*jaw;
	VERTEX.y+=.0031*front*smoothstep(.033,.041,y)*(1.-smoothstep(.046,.068,y))*(jaw+smile*.36);
	float below=(1.-smoothstep(-.0016,.00091,gap))*(1.-smoothstep(.017,.04,x));
	float chin=1.-smoothstep(-.103,-.058,y);
	float j=max(chin,below)*smoothstep(.014,.085,-blinkPose100.z);
	VERTEX.y-=jaw*j*.0106;
	VERTEX.z+=jaw*j*.0024;
	if(COLOR.b<.16){
		VERTEX=blinkPose100+dental_pose89(blinkPose100*1000.,COLOR.b,jaw,excursion90,NORMAL);
	}else{
		speaking_pose(VERTEX,NORMAL,blinkPose100*1000.,jaw,blink,glance);
	}
	cover103=COLOR.b>.20 && COLOR.b<.32 ? neck_contact103(VERTEX,collar_frame97,open_collar97) : 0.;
}
void fragment(){
	EMISSION=vec3(0.);
	vec3 p=rest*1000.;
	float sun=COLOR.r-COLOR.g;
	float grain=fract(sin(dot(floor(p*1.16),vec3(23.52,41.41,73.09)))*45336.31);
	vec3 tone=vec3(.469,.34,.26)*(.96+sun*.66+.053*grain);
	float x=abs(p.x);
	float front=smoothstep(53.,84.,-p.z);
	float mouth=1.-smoothstep(24.1,31.1,x);
	float opening=(1.-smoothstep(.00067,.00195,abs(gap)))*mouth*front;
	float lip=(1.-smoothstep(.002,.007,abs(gap)))*front*mouth;
	float stubble=(1.-smoothstep(-61.,-23.,p.y))*(.19+.33*grain);
	tone*=1.-front*stubble*(1.-lip);
	tone*=mix(vec3(1.),vec3(.79,.565,.55),lip);
	tone=mix(tone,vec3(.032,.014,.009),opening*smoothstep(.0,.14,jaw));
	ROUGHNESS=.67;
	if(COLOR.b>.653){
		vec2 q=UV*1000.-glance;
		float r=length(q);
		float iris=.011+.13*smoothstep(2.8,3.4,r)*(1.-smoothstep(4.8,6.2,r));
		tone=mix(vec3(iris,iris*.84,iris*.59),vec3(.58,.526,.46),smoothstep(6.,6.68,r));
		float dew=1.-smoothstep(.3,1.27,length(q-vec2(1.82,1.51)));
		EMISSION=vec3(.54*dew);
		ROUGHNESS=.30;
	}else if(COLOR.b>.39){
		tone=vec3(.042,.027,.019)*(.47+grain);
	}
	vec3 anchor87=rest*1000.;
	vec2 sight87=(VIEW * (mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
	tone=portrait_tone(tone,rest*1000.,UV*1000.,COLOR.b,gap*1000.,jaw,blink,glance,EMISSION,sight87);
	if(COLOR.b>.65) EMISSION=corneal90(UV*1000.,glance,blink,COLOR.b,mat3(MODEL_MATRIX),mat3(INV_VIEW_MATRIX)*VIEW);
	float finish87=ROUGHNESS;
	float shine87=.19;
	surface87(anchor87.xy,smoothstep(47.,87.,-anchor87.z),COLOR.b,VERTEX,VIEW,NORMAL,finish87,shine87);
	head_finish91(anchor87,COLOR.b,step(.49,UV.x),vec3(-1.),VERTEX,tone,NORMAL,finish87,shine87);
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
	ALBEDO=max(vec3(.004),tone);
}
"""
var _skin := ShaderMaterial.new()
var _thread := ShaderMaterial.new()
var _head := Node3D.new()
var _chest := Node3D.new()
var _pole := Node3D.new()
var _bobber := Node3D.new()
var _hand := Node3D.new()
var _point87 := preload("res://src/rendering/cast_hand87.gd").new()
var _rod87 := preload("res://src/rendering/cast_hand87.gd").new()
var _line := Node3D.new()
var _upper: Array[Node3D] = []
var _lower: Array[Node3D] = []
var _pole_tip: Vector3
var _st := SurfaceTool.new()
var _first := 0
var _fine := true


func build(quality: int) -> void:
	_fine = quality>0
	_skin.shader = Shader.new()
	_skin.shader.code = FACE
	Portrait.bind_skin(_skin, Portrait.Cast.FATHER)
	Portrait.Cornea.track(_head,_skin)
	_skin.set_shader_parameter(Portrait.Acting.TRAVEL,8.3)
	_thread.shader = Shader.new()
	_thread.shader.code = CLOTH
	preload("res://src/rendering/hand_maps91.gd").bind(_thread)
	_thread.set_shader_parameter(&"arm_age91",Portrait.AGE87[Portrait.Cast.FATHER])
	_thread.set_shader_parameter(&"hand_seed91",float(Portrait.Cast.FATHER))
	for n: Node3D in [_head,_chest,_pole,_bobber,_hand,_line]:
		add_child(n)
	_head.name = "Father"
	_hand.name = "PointingHand"
	_pole.name = "Hazel"
	_sit()
	_portrait()
	_shirt()
	_arms()
	_fishing()
	sample(0.,0.,0.,0.,0.,false)


func face() -> Vector3:
	return _head.to_global(Vector3(0,-.006,-.128))


# One surface per moving section, with a material code in vertex alpha.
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
	if parent==_chest and not parent.has_meta(&"_stage_jacket102"):
		Costume.Body.bind_jacket(parent,m)


func _skin_ring(steps: int) -> void:
	for j in steps:
		var a := _first-steps+j
		var b := _first-steps+(j+1)%steps
		for i: int in [a,a+steps,b,b,a+steps,b+steps]:
			_st.add_index(i)


# Each section is height, half width, half depth, then Z offset.
func _form(rows: Array, color: Color, fold := 0., count := 24, base := Vector3.ZERO, axes := Basis.IDENTITY) -> void:
	if color.a>.19 and color.a<.44:
		var sewn := Costume.sew(_st,_first,rows,color,fold,count,Transform3D(axes,base),_fine,false,-1.)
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


func _sit() -> void:
	var fixed := Node3D.new()
	add_child(fixed)
	fixed.position = SEAT
	fixed.rotation.y = -.49
	_begin()
	_form([[-.17,.244,.219,0],[.02,.201,.197,0],[.22,.187,.191,.002],
		[.39,.181,.193,.012],[.406,.181,.19,.013]],BARK,1.7,64)
	_form([[.401,.178,.187,.013],[.408,.171,.177,.013],[.409,.001,.001,.013]],TWINE,.24,40)
	for n in 32:
		var a := n*TAU/32.
		var root := Vector3(sin(a),0,cos(a))
		_curved(root*.218,root*.182+Vector3(0,.397,.013),-root*.011,
				.013,BARK.darkened(.2+.14*sin(n*1.37)),.009,4)
	_form([[.383,.092,.057,.003],[.396,.152,.118,.004],[.413,.193,.153,.008],
			[.462,.197,.173,.005],[.501,.182,.145,.0],[.553,.157,.126,-.021]],
			TROUSERS,.67,32)
	for side: float in [-1,1]:
		var hip := Vector3(.099*side,.49,.013)
		var knee := Vector3(.196*side,.422,-.384+.025*side)
		var foot := Vector3(.229*side,-.025,-.45-.067*side)
		_first += Costume.Bend.folded(_st,_first,hip,knee,foot,.079,TROUSERS,_fine,true)
		var axes := Basis(Vector3.UP,-.22*side)
		_form([[-.098,.048,.127,-.067],[-.09,.057,.142,-.066],[-.067,.06,.149,-.068],
				[-.039,.058,.145,-.071],[-.029,.053,.127,-.055],[.027,.048,.064,-.007],
				[.073,.055,.073,-.005],[.10,.057,.067,-.003]],LEATHER,.31,23,foot,axes)
		for y: float in [-.014,.001,.017,.033]:
			_rod(foot+axes*Vector3(-.035,y,-.085+y),foot+axes*Vector3(.035,.011+y,-.079+y),.003,TWINE)
	_end(fixed)


func _portrait() -> void:
	var features := MeshInstance3D.new()
	features.mesh = Portrait.make(Shape.SECTIONS.Head,0)
	features.material_override = _skin
	_head.add_child(features)
	_begin()
	Hair.new().stage(_head,Hair.Style.STRAW,HAIR,_fine)
	# Sun hat with a bent brim, ribbon, and plaited edge.
	var hat := Basis.from_euler(Vector3(.055,-.08,-.049))
	var straw := Color(.41,.308,.16,.52)
	_form([[.078,.098,.113,.006],[.071,.17,.178,.007],[.063,.212,.224,.006],
			[.068,.214,.225,.006],[.076,.17,.177,.007],[.082,.121,.136,.008],
			[.089,.118,.132,.008],[.152,.105,.117,.012],[.16,.092,.112,.012],
			[.165,.076,.097,.011],[.154,.059,.086,.011],[.151,.001,.001,0]],straw,.63,84,Vector3.ZERO,hat)
	_form([[.085,.121,.137,.008],[.089,.121,.135,.008],[.11,.117,.13,.009],
			[.116,.115,.129,.009]],Color(.067,.046,.025,.23),.36,70,Vector3.ZERO,hat)
	var p := hat*Vector3(0,.066,.231)
	for i in range(1,85):
		var a := TAU*i/84.
		var q := hat*Vector3(.214*sin(a),.066+.002*sin(5*a),.006+.225*cos(a))
		_rod(p,q,.0033,TWINE)
		p = q
	_end(_head)


func _shirt() -> void:
	_begin()
	_form([[-.014,.191,.143,0],[.064,.18,.145,-.004],[.119,.173,.124,0],[.142,.178,.133,0],
			[.168,.187,.131,-.002],[.237,.173,.131,0],[.296,.179,.136,0],[.397,.212,.156,0],
			[.44,.224,.142,0],[.481,.23,.126,.006],[.506,.184,.111,.007],
			[.527,.134,.099,.007],[.541,.066,.059,.009]],
			LINEN,1.04,62)
	_form([[.495,.088,.082,.0],[.521,.051,.053,-.003],[.556,.024,.024,-.008]],SKIN,.0,40)
	_form([[.037,.191,.152,0],[.045,.194,.155,0],[.079,.193,.149,0],
			[.087,.191,.146,0]],Color(.168,.103,.065,.22),.56,42)
	_form([[.493,.096,.104,-.002],[.545,.089,.091,-.009],[.567,.078,.083,-.011],
			[.565,.069,.075,-.009]],CUFF,.38,42)
	for side: float in [-1,1]:
		var a := Vector3(.017*side,.484,-.139)
		var b := Vector3(.079*side,.439+.005*side,-.151)
		var c := Vector3(.007*side,.554,-.108)
		var d := Vector3(.105*side,.531,-.081)
		_first += Costume.panel(_st,_first,a,b,c,d,LINEN,Vector2(-.008,-.013),_fine)
		_rod(a,b,.0018,CUFF)
		_rod(b,d,.0019,CUFF)
		_rod(c,a,.0016,CUFF)
	# The offset placket follows the chest and ends in a turned-under tab.
	_first += Costume.panel(_st,_first,Vector3(.052,.227,-.132),Vector3(.015,.227,-.136),
			Vector3(.048,.48,-.134),Vector3(.011,.48,-.139),LINEN.darkened(.07),Vector2(-.001,-.031),_fine)
	for i in 4:
		var p := Vector3(.032,.435-.057*i,[-.157,-.171,-.168,-.153][i])
		_rod(p+Vector3.BACK*.009,p,.004,LEATHER)
		_oval(p,Vector3(.0067,.0067,.0024),BRASS)
		_rod(p+Vector3(-.002,0,-.002),p+Vector3(.002,0,-.002),.00092,LINEN)
	_end(_chest)


func _arms() -> void:
	for i in 2:
		var upper := Node3D.new()
		var lower := Node3D.new()
		add_child(upper)
		add_child(lower)
		_upper.append(upper)
		_lower.append(lower)
		_begin()
		_form([[-.065,.005,.007,0],[-.05,.053,.051,0],[-.028,.069,.068,0],
				[.013,.082,.084,0],[.08,.077,.079,0],[.14,.071,.077,0],[.19,.079,.081,0],
				[.208,.068,.064,0],[.245,.067,.073,0],[.274,.061,.065,0]],LINEN,1.,30)
		_form([[.198,.071,.071,0],[.208,.085,.084,0],[.219,.088,.089,0],[.23,.085,.085,0],
				[.266,.082,.085,0],[.279,.078,.081,0],[.287,.073,.076,0],
				[.294,.052,.05,0],[.294,.045,.041,0],[.284,.043,.04,0]],CUFF,.53,40)
		_form([[.226,.088,.089,0],[.233,.09,.091,0],[.243,.09,.091,0],
				[.255,.087,.089,0],[.259,.083,.086,0]],LINEN,.27,40)
		_st.set_uv2(Vector2(0,-1))
		_form([[.252,.043,.039,.001],[.281,.049,.048,0],[.314,.045,.046,-.003],
				[.339,.042,.049,-.003],[.358,.028,.034,.002],[.366,.004,.006,.003]],SKIN,.0,26)
		_end(upper)
		_begin()
		_st.set_uv2(Vector2(0,-1))
		_form([[-.043,.011,.014,0],[-.03,.034,.036,-.006],[-.006,.045,.043,-.004],
				[.024,.05,.046,-.003],[.056,.051,.046,.001],[.097,.047,.044,.005],
				[.129,.042,.041,.006],[.178,.037,.034,.005],[.224,.032,.027,.003],
				[.248,.032,.025,.002],[.261,.032,.024,.001],[.272,.0318,.0237,.001],
				[.28,.0316,.0234,0],[.287,.0308,.0225,0],[.295,.028,.019,0],[.302,.022,.015,0]],SKIN,.033,32)
		_end(lower)
	_point87.point()
	_point87.place(_hand,SKIN,_fine)


func _fishing() -> void:
	_rod87.pole()
	_rod87.place(_pole,SKIN,_fine)
	_begin()
	# An unpainted hazel rod. Thin bindings mark the joints of the taper.
	var prev := Vector3(.031,-.038,.219)
	for i in 36:
		var v := i/35.
		var p := Vector3(-.974*v,.91*v-.534*v*v,-3.66*v)
		var r := lerpf(.012,.0031,v)
		_rod(prev,p,r+.00025,Color(.248,.147,.058,.63),r)
		if i in [3,9,14,19,24,28,32,35]:
			var dir := prev.direction_to(p)
			_rod(p-dir*.021,p+dir*.002,r+.0011,LEATHER)
			_rod(p-dir*.016,p-dir*.009,r+.0018,TWINE)
		prev = p
	_pole_tip = prev
	_end(_pole)
	_begin()
	_form([[-.074,.001,.001,0],[-.023,.012,.012,0],[.019,.013,.013,0],[.049,.003,.003,0],
			[.128,.003,.003,0]],Color(.76,.682,.479,.25))
	_rod(Vector3.UP*.091,Vector3.UP*.131,.0036,LEATHER)
	_end(_bobber)
	_begin()
	_curved(Vector3.ZERO,Vector3.UP,Vector3(.012,0,-.006),.00088,Color(.40,.36,.315,.28),.00073,12)
	_end(_line)


func _cast(t: float) -> void:
	_pole.position = POLE+Vector3(.001*sin(t),.004*sin(1.58*t),.003*cos(1.58*t))
	_pole.rotation = Vector3(.005*sin(1.8*t),.003*sin(t),0)
	_bobber.position = FLOAT_POS+Vector3(.023*sin(.89*t),.009*sin(3.43*t),.014*sin(1.71*t))
	_bobber.rotation.z = .078*sin(1.5*t)
	var end := _bobber.transform*Vector3.UP*.098
	var ray := end-_pole.transform*_pole_tip
	var basis_line := Basis(Quaternion(Vector3.UP,ray.normalized()))
	basis_line.y = ray
	_line.transform = Transform3D(basis_line,end-ray)


func _solve(i: int, start: Vector3, wrist: Vector3) -> void:
	# The elbow bends below the shoulder and a little outside the knee.
	start = Costume.Body.socket(_chest.transform,_chest.transform.affine_inverse()*start,wrist,.604,-1.,_chest)
	var length := wrist.distance_to(start)
	var axis := start.direction_to(wrist)
	var out := -1.0 if i==0 else 1.0
	var pole := Vector3(.73*out,-1.,.28)
	var distance := (length*length+.324*.324-.28*.28)/(2.*length)
	var spread := sqrt(maxf(0.,.324*.324-distance*distance))
	var elbow := start+axis*distance+pole.slide(axis).normalized()*spread
	elbow = Costume.Bend.Tailor.clear_ribs(start,elbow,wrist,_chest.transform,.076)
	for pair in [[_upper[i],start,elbow,.324],[_lower[i],elbow,wrist,.28]]:
		var part: Node3D = pair[0]
		var run: Vector3 = pair[2]-pair[1]
		var axes := Basis(Quaternion(Vector3.UP,run.normalized()))
		axes.y *= run.length()/float(pair[3])
		part.transform = Transform3D(axes,pair[1])
	var palm105 := _pole if i==0 else _hand
	var hand105 := _rod87 if i==0 else _point87
	var ray := hand105.base.direction_to(hand105._knuckles)
	var width := ray.cross(hand105.back).normalized()
	var grip105 := Costume.Bend.Fore.Grip.new(.28,palm105.basis*width,palm105.basis*ray,.56 if i==0 else .09)
	if i==0:
		grip105.rod(_pole.transform*Vector3(.031,-.038,.219),_pole.transform*Vector3(-.2,.19,-.75),.013)
	Costume.Bend.follow(_upper[i],_lower[i],.324,.046,true,_chest,-INF,null,grip105)
	hand105.clear107(palm105.transform,_chest.transform,elbow,wrist,.042)
	var panel := _upper[i].get_node_or_null(^"Flexure85/Continuous") as MeshInstance3D
	if panel:
		var axis106 := (_lower[i].basis.y.normalized()+grip105.fingers).normalized()
		var skin_frame := _upper[i].transform*panel.get_parent_node_3d().transform
		for piece: MeshInstance3D in [panel,hand105.mesh]:
			var mount := skin_frame if piece==panel else palm105.transform
			var local := (mount*piece.transform).affine_inverse()
			piece.set_instance_shader_parameter(&"wrist_base106",local*wrist)
			piece.set_instance_shader_parameter(&"wrist_axis106",local.basis*axis106)


func sample(t: float, speech: float, attention: float, gesture: float, smile: float, still: bool) -> void:
	if still:
		t = 0.
		speech = 0.
		attention = .78
		gesture = 0.
		smile = .32
	var face_boy := clampf(attention,0.,1.)
	var point := clampf(gesture,0.,1.)
	_point87.spread(.91*(1.-smoothstep(.0,.824,point)),.52*(1.-point))
	_rod87.spread(.16+.11*sin(t*1.72)-.06*point)
	var breath := Costume.Body.Air.breathe(_chest,t,.97,.15+.17*point,speech,false,still,Costume.Body.Air.FISHER)
	var tend := sin(point*PI)
	var turn := -.61-.32*face_boy+.039*tend
	var lean := -.132-.052*point-.009*breath-.019*tend
	_chest.position = SEAT+Vector3(0,.469+.003*breath,0)
	_chest.basis = Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,lean)
	_head.position = _chest.transform*Vector3(0,.687,-.043)
	var target := _head.position.direction_to(QUILL)
	var son := _head.position.direction_to(SON)
	var yaw := lerpf(atan2(-target.x,-target.z),atan2(-son.x,-son.z),face_boy)
	var pitch := lerpf(-.239,-.049,face_boy)-.033*tend+.011*breath
	var roll := -.065*face_boy+.017*sin(2.35*t)
	yaw += .018*sin(1.51*t)+.111*face_boy
	_head.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)
	_head.scale = Vector3(.914,.977,.95)
	var blink := Motion.Blink.sample(t,2.4,3.56,.657)
	_skin.set_shader_parameter(&"jaw",clampf(speech,0.,1.))
	Portrait.Acting.react(self,_skin,t,speech,.33*smile,.13*attention,2.4,&"jaw")
	Hair.move_locks(_head,t,still,1.1)
	preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,_chest,Vector3(.0,.512,-.008),.065,.066,.087,false)
	Portrait.Acting.Mood.accent(_skin,t,clampf(smile,0.,1.))
	_skin.set_shader_parameter(&"blink",blink)
	var sight := Vector2(1.4*face_boy,-1.1+.81*face_boy-.63*point)
	_skin.set_shader_parameter(&"glance",sight+Motion.fixation(t,2.71)*.81)
	_cast(t)
	_solve(0,_chest.transform*Vector3(-.203,.458,0),_pole.transform*Vector3(.031,.019,.11))
	var resting := Vector3(-1.063,.741,.552)
	var raised := Vector3(-1.011,1.054,.391)
	var lag108 := preload("res://src/rendering/cast_support108.gd").trail(point)
	_hand.position = resting.lerp(raised,point+.54*lag108)+Vector3(0,.014*point*sin(2.54*t),.003*breath)
	_hand.position += Vector3(.032,.024,.056)*tend
	var ray := Vector3(-.31,-.36,-1.).normalized().lerp(_hand.position.direction_to(QUILL),point)
	_hand.basis = Basis.looking_at(ray.normalized(),Vector3.UP)*Basis(Vector3.BACK,-.38+.22*point-.16*tend+.74*lag108)*Basis(Vector3.RIGHT,-.91*lag108)
	_solve(1,_chest.transform*Vector3(.203,.458,0),_hand.position)
	_point87.Touch.pair(_point87,_hand.transform,_rod87,_pole.transform)
