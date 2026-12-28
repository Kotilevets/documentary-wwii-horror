extends Node3D
const Hair := preload("res://src/rendering/hair84.gd")
const Motion := preload("res://src/rendering/motion83.gd")
## A runner carrying the wet bundle between his hands. Both sleeves are
## solved against the same pose that drives the parcel, including its tilt.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Costume := preload("res://src/rendering/costume83.gd")
const Support106 := preload("res://src/rendering/transfer106.gd")
const TABLE := Vector3(-.287,.001,-.102)
const BOY := Vector3(-.026,.438,.808)
const CAPTAIN := Vector3(.214,.527,-.582)
const SKIN := Color(.373,.237,.169,.12)
const WOOL := Color(.156,.164,.128,.26)
const HEM := Color(.075,.078,.064,.26)
const SCARF := Color(.297,.274,.227,.31)
const HAT := Color(.054,.059,.055,.27)
const BELT := Color(.057,.029,.017,.61)
const HAIR := Color(.045,.021,.009,.78)
const BRASS := Color(.286,.197,.095,.89)
const DEW := Color(.62,.646,.689,.98)
const Fabric86 := preload("res://src/rendering/stage_fabric86.gd")
const BELTED86 := [Vector4(.064,.17,.127,0),Vector4(.02,.173,.131,0),
		Vector4(-.023,.177,.137,0),Vector4(-.067,.187,.141,-.004),
		Vector4(-.11,.195,.145,-.006),Vector4(-.154,.199,.14,-.006)]
const SEATED86 := [Vector4(.164,.19,.155,.001),Vector4(.108,.197,.166,.002),
		Vector4(.051,.201,.17,.001),Vector4(-.005,.2,.165,.0),
		Vector4(-.062,.19,.15,.0),Vector4(-.118,.182,.136,.0)]
const WET := """
shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/costume83.gdshaderinc"
#include "res://src/rendering/shaders/stage_shoulder102.gdshaderinc"
#include "res://src/rendering/shaders/stage_contact103.gdshaderinc"
varying float weave_cover103;
#include "res://src/rendering/shaders/forearm91.gdshaderinc"
#include "res://src/rendering/shaders/stage_fabric86.gdshaderinc"
varying vec3 local;
instance uniform float coat86;
instance uniform vec3 tissue106;
uniform vec4 index109=vec4(.0);
uniform vec4 thumb109=vec4(.0);
uniform vec3 leg86[4];
void vertex(){
	local=VERTEX;
	clavicle102(VERTEX,NORMAL);
	bool seated86=coat86>1.5;
	float pin86=seated86?.164:.064;
	if(coat86>.5 && VERTEX.y<pin86){
		float v86=(pin86-VERTEX.y)/(seated86?.282:.218);
		vec3 delta86=skirt86(atan(VERTEX.x,VERTEX.z),v86);
		if(seated86){
			float lap86=smoothstep(-.088,.052,VERTEX.z)*v86;
			VERTEX+=lap86*vec3(VERTEX.x*.31,.252,.12*v86);
		}
		VERTEX+=delta86;
		VERTEX+=contact86(VERTEX,leg86[0],leg86[1],.112);
		VERTEX+=contact86(VERTEX,leg86[2],leg86[3],.112);
	}
	if(coat86==1. && COLOR.a>.30 && COLOR.a<.32 && VERTEX.y>.32 && VERTEX.y<.458 && VERTEX.x>.039 && VERTEX.z>.105){
		float v86=clamp((.458-VERTEX.y)/.112,.0,1.);
		VERTEX+=scarf86(vec2(.5+(VERTEX.x-.06-.042*v86)/.053,v86),false);
	}
	weave_cover103=stage_contact103(VERTEX,NORMAL);
	if(tissue106.z<-.5 && index109.w>.0 && VERTEX.y>.19 && COLOR.a>.20 && COLOR.a<.48){
		vec4 tip=distance(index109.xyz,VERTEX)-index109.w<distance(thumb109.xyz,VERTEX)-thumb109.w?index109:thumb109;
		vec3 rel=VERTEX-tip.xyz;
		float radius=length(rel);
		vec3 away=rel/max(radius,.00001);
		float gap=radius-tip.w;
		float press=smoothstep(.04,.68,-dot(NORMAL,away));
		VERTEX+=away*press*.52*clamp(.001-gap,.0,.006);
		weave_cover103=max(weave_cover103,.91*press*(1.-smoothstep(.0,.018,gap)));
	}
}
void fragment(){
	NORMAL=cloth_normal86(VERTEX,NORMAL,.41*step(.5,coat86));
	vec3 p=local*1000.;
	float salt=fract(52.982*fract(dot(floor(p),vec3(.06711,.00583,.12615))))-.5;
	vec3 c=COLOR.rgb;
	float zone=COLOR.a;
	if(zone>.94){
		ROUGHNESS=.08;
		EMISSION=vec3(.065);
		c*=.31+.68*pow(1.-max(dot(NORMAL,VIEW),0.),1.5);
	}else if(zone>.86){
		METALLIC=.76; ROUGHNESS=.34; c*=1.+salt*.4;
	}else if(zone>.70){
		ROUGHNESS=.61; c*=1.+.16*sin(p.x*1.5+p.z+p.y*.41)+salt*.44;
	}else if(zone>.48){
		ROUGHNESS=.43; c*=1.+salt*.45+.16*cos(p.y*.33+p.z*.09);
	}else if(zone>.20){
		float weave=sin(p.x*2.6+p.z*.51)*sin(p.y*2.92+p.z);
		float rain=sin(.037*p.x+.4*sin(.11*p.z))+cos(.061*p.z+.021*p.y)+.28*cos(.107*p.x+.025*p.y);
		float wet=smoothstep(-.62,.46,rain+.29*salt);
		c*=(1.+(.086*weave+.25*salt)*thread_visibility(p))*(1.-.54*wet);
		ROUGHNESS=.91-.27*wet;
		SPECULAR=.24;
	}else{
		c*=.98+salt*.087;
		ROUGHNESS=.56;
	}
	ALBEDO=costume_panel(c,p,UV2,VERTEX,NORMAL);
	if(abs(zone-.12)<.004 && p.y>443.) ALBEDO=collar_skin96(ALBEDO,atan(p.x,p.z-14.),605.-p.y,.18);
	if(UV2.y<-.5 && abs(zone-.12)<.004) {
		float wet_skin91=.56;
		forearm91(p,VERTEX,NORMAL,ALBEDO,wet_skin91);
		vessels106(p-vec3(.0,30.,.0),VERTEX,NORMAL,ALBEDO,wet_skin91,tissue106);
		ROUGHNESS=wet_skin91;
	}
	AO=visibility103(weave_cover103,VERTEX);
	AO_LIGHT_AFFECT=.63;
}"""
const FACE := """
shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/portrait_detail.gdshaderinc"
uniform float jaw;
uniform float blink;
uniform vec2 glance;
varying vec3 q;
varying float lip;
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
uniform vec4 pad109=vec4(.0);
varying float brush109;
void vertex(){
	q=VERTEX*1000.;
	stage_lid100(VERTEX,UV,UV2,blink,glance,.066);
	vec3 blinkPose100=VERTEX*1000.;
	float front=smoothstep(52.,89.,-blinkPose100.z);
	float x=abs(blinkPose100.x);
	float u=blinkPose100.x/32.7;
	lip=blinkPose100.y+42.+1.1*u+2.26*u*u;
	float curve=(1.-smoothstep(19.,44.,x))*front;
	float j=max((1.-smoothstep(-1.8,.9,lip))*curve,(1.-smoothstep(-99.,-52.,blinkPose100.y))*front);
	VERTEX.y-=j*jaw*.012;
	VERTEX.z+=j*jaw*.002;
	VERTEX.x*=1.-.072*(1.-smoothstep(-85.,-17.,blinkPose100.y));
	VERTEX.y+=.004*front*(1.-smoothstep(8.,47.,x))*smoothstep(32.,49.,blinkPose100.y)*(1.-smoothstep(50.,66.,blinkPose100.y));
	if(COLOR.b<.16){
		VERTEX=vec3(VERTEX.x,blinkPose100.yz*.001)+dental_pose89(blinkPose100,COLOR.b,jaw,excursion90,NORMAL);
	}else{
		speaking_pose(VERTEX,NORMAL,blinkPose100,jaw,blink,glance);
	}
	cover103=COLOR.b>.20 && COLOR.b<.32 ? neck_contact103(VERTEX,collar_frame97,open_collar97) : 0.;
	brush109=.0;
	if(pad109.w>.0 && COLOR.b>.2 && COLOR.b<.58){
		vec3 rel=VERTEX-pad109.xyz;
		float radius=length(rel);
		vec3 away=rel/max(radius,.00001);
		float gap=radius-pad109.w;
		float whisker=step(.51,COLOR.b);
		float compression=1.-smoothstep(-.0038,.001,gap);
		float force=mix(.39,.73,whisker);
		// The hair bends away first. The softer cheek yields beneath
		// it and follows the finger slightly in the stroke direction.
		VERTEX+=away*force*clamp(.00012-gap,.0,.0048);
		VERTEX.x+=(.00049+.00049*whisker)*compression;
		NORMAL=normalize(mix(NORMAL,-away,.24*compression));
		brush109=(1.-smoothstep(.0,.015,gap))*(.41+.59*compression);
	}
}
void fragment(){
	EMISSION=vec3(0.);
	float x=abs(q.x);
	float grain=fract(52.982*fract(dot(floor(q*1.7),vec3(.06711,.00583,.12615))));
	float front=smoothstep(47.,89.,-q.z);
	float cheek=front*exp(-.00119*dot(vec2(x-45.,q.y+7.),vec2(x-45.,q.y+7.)));
	float tired=front*exp(-dot(vec2((x-35.)*.055,(q.y-12.)*.123),vec2((x-35.)*.055,(q.y-12.)*.123)));
	float mouth=front*(1.-smoothstep(21.,33.,x));
	float wet=front*exp(-.082*abs(x-53.+3.*sin(q.y*.14)));
	vec3 c=vec3(.366,.235,.168)*(.948+.62*(COLOR.r-COLOR.g)+.097*grain);
	c*=vec3(1.07,.71,.65)*cheek+vec3(1.-cheek);
	c*=1.-tired*.38-.072*wet;
	c*=mix(vec3(1.),vec3(.81,.506,.53),mouth*(1.-smoothstep(1.3,6.7,abs(lip))));
	c=mix(c,vec3(.034,.009,.004),mouth*(1.-smoothstep(.8,1.7,abs(lip)))*smoothstep(.0,.15,jaw));
	ROUGHNESS=.73-.27*wet;
	SPECULAR=.27;
	if(COLOR.b>.65){
		vec2 eye=UV*1000.-glance;
		float r=length(eye);
		vec3 iris=mix(vec3(.011),vec3(.111,.14,.125),smoothstep(2.8,3.4,r)*(1.-smoothstep(4.9,6.,r)));
		c=mix(iris,vec3(.53,.49,.442),smoothstep(5.9,6.54,r));
		ROUGHNESS=.23;
		EMISSION=vec3(.6*(1.-smoothstep(.31,1.43,length(eye-vec2(1.84,1.8)))));
	}else if(COLOR.b>.39){
		c=vec3(.045,.024,.015)*(.5+grain);
	}
	vec3 anchor87=q;
	vec2 sight87=(VIEW * (mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
	c=portrait_tone(c,q,UV*1000.,COLOR.b,lip,jaw,blink,glance,EMISSION,sight87);
	if(COLOR.b>.65) EMISSION=corneal90(UV*1000.,glance,blink,COLOR.b,mat3(MODEL_MATRIX),mat3(INV_VIEW_MATRIX)*VIEW);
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
	AO=incoming102.x*visibility103(cover103,VERTEX)*(1.-.72*brush109);
	c*=vec3(1.)-vec3(.39,.47,.49)*brush109;
	shine87*=1.-.44*brush109;
	AO_LIGHT_AFFECT=.32+.27*smoothstep(.0,.32,cover103);
	BACKLIGHT=vec3(.112,.029,.016)*incoming102.y;
	ROUGHNESS=finish87;
	SPECULAR=shine87;
	ALBEDO=max(vec3(.006),c);
}"""
var _head := Node3D.new()
var _body := Node3D.new()
var _sleeves: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _boots: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _hands: Array[Node3D] = []
const Grasp87 := preload("res://src/rendering/cast_hand87.gd")
var _fingers87: Array[Grasp87] = [null,null]
var _load := Transform3D.IDENTITY
var _skin := ShaderMaterial.new()
var _thread := ShaderMaterial.new()
var _coat86 := Fabric86.new()
var _tie86 := Fabric86.new(false)
var _st := SurfaceTool.new()
var _first := 0
var _fine := true


func build(quality: int) -> void:
	_fine = quality>0
	_skin.shader = Shader.new()
	_skin.shader.code = FACE
	Portrait.bind_skin(_skin, Portrait.Cast.YOUTH, "courier")
	Portrait.Cornea.track(_head,_skin)
	_skin.set_shader_parameter(Portrait.Acting.TRAVEL,9.3)
	_thread.shader = Shader.new()
	_thread.shader.code = WET
	preload("res://src/rendering/hand_maps91.gd").bind(_thread)
	_thread.set_shader_parameter(&"arm_age91",Portrait.AGE87[Portrait.Cast.YOUTH])
	_thread.set_shader_parameter(&"hand_seed91",float(Portrait.Cast.YOUTH))
	add_child(_head)
	add_child(_body)
	_head.name = "Courier"
	_portrait()
	_jacket()
	(_body.get_child(-1) as MeshInstance3D).set_instance_shader_parameter(&"coat86",1.)
	for i in 2:
		for group in [_sleeves,_arms,_thighs,_boots,_feet,_hands]:
			var bone := Node3D.new()
			add_child(bone)
			group.append(bone)
		_limbs(i)
	sample(0.,0.,0.,0.,1.,false)


func face() -> Vector3:
	return _head.to_global(Vector3(0,-.003,-.106))


func parcel() -> Transform3D:
	return global_transform*_load


# Each rigid section has a single indexed mesh. Vertex alpha selects
# the surface finish from wool, leather, hair, brass and water.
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
	if color.a>.2 and color.a<.48:
		var sewn := Costume.sew(_st,_first,rows,color,fold,count,Transform3D(axes,base),_fine)
		if sewn>0:
			_first += sewn
			return
	var steps := count if _fine else maxi(6,int(count*.71))
	for j in rows.size():
		var row: Array = rows[j]
		_st.set_color(row[4] if row.size()>4 and row[4] is Color else color)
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
	# All rings share a normal to the plane of the curve. Separate rods
	# leave visible cracks between the folded edges of the nurse's cap.
	var width := (b-a).cross(bend).normalized()
	if width.length_squared()<.2:
		_rod(a,b,r,tint,tip,8)
		return
	var sides := 12 if maxf(r,tip)>.013 else 6
	_st.set_color(tint)
	for j in segments+1:
		var t := j/float(segments)
		var p := a.lerp(b,t)+bend*4.*t*(1.-t)
		var tangent := (b-a+bend*4.*(1.-2.*t)).normalized()
		var depth := width.cross(tangent)
		for i in sides:
			var angle := TAU*i/sides
			_st.add_vertex(p+(width*sin(angle)+depth*cos(angle))*lerpf(r,tip,t))
		if j>0:
			_skin_ring(sides)
		_first+=sides


func _portrait() -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = Portrait.make(Shape.SECTIONS.Head,3)
	mesh.material_override = _skin
	_head.add_child(mesh)
	_begin()
	Hair.new().stage(_head,Hair.Style.CAP,HAIR,_fine)
	var cap := Basis.from_euler(Vector3(-.037,-.137,.084))
	_form([[.069,.097,.117,.003],[.071,.108,.125,.003],
			[.087,.113,.132,.001],[.106,.135,.151,-.015],[.122,.141,.157,-.011],
			[.133,.119,.136,-.007],[.149,.079,.093,-.001],[.161,.036,.048,0],
			[.163,.001,.001,0]],HAT,.56,68,Vector3.ZERO,cap)
	_form([[.066,.104,.12,.003],[.08,.111,.128,.003],[.086,.113,.13,.003]],BELT,.25,56,Vector3.ZERO,cap)
	_oval(cap*Vector3(0,.064,-.11),Vector3(.106,.008,.081),HAT,Vector3(-.16,-.13,.084),52)
	_oval(cap*Vector3(0,.054,-.132),Vector3(.099,.005,.059),BELT,Vector3(-.16,-.13,.084),48)
	_oval(cap*Vector3(0,.164,0),Vector3(.011,.005,.011),HEM)
	for i in 8:
		var a := TAU*(i+.5)/8.
		var peak := cap*Vector3(.14*sin(a),.122,.157*cos(a)-.011)
		_curved(cap*Vector3.UP*.163,peak,Vector3(0,.009,0),.0014,HEM,.0018)
	for s: float in [-1,1]:
		_oval(cap*Vector3(.103*s,.076,-.041),Vector3(.004,.008,.009),BRASS)
		for i in 4:
			var p := cap*Vector3(s*(.019+i*.016),.052,-.188+.003*i*i)
			_oval(p,Vector3(.0015,.0027,.0017),DEW)
	_end(_head)


func _jacket() -> void:
	_begin()
	_form([[-.154,.199,.14,-.006],[-.134,.2,.147,-.008],[-.017,.176,.136,0.],
			[.058,.169,.126,0],[.111,.179,.136,0],[.186,.177,.118,0],[.245,.169,.124,.002],
			[.332,.194,.146,.004],[.396,.215,.142,.003],[.448,.226,.124,.01],
			[.477,.216,.101,.008],[.516,.092,.081,.006],[.514,.001,.001,0]],WOOL,1.11,59)
	_form([[.064,.17,.137,.005],[.077,.174,.139,.004],[.103,.178,.143,.003],[.113,.18,.14,.003]],BELT,.39,48)
	_form([[.453,.09,.078,0],[.496,.047,.048,.003],[.514,.023,.025,.007]],SKIN,0.,32)
	for s: float in [-1,1]:
		# Box pleats and turned-down flaps sewn to the curved chest.
		var a := Vector3(.048*s,.206,.124)
		var b := Vector3(.143*s,.206,.078)
		var c := Vector3(.054*s,.354,.153)
		var d := Vector3(.157*s,.354,.102)
		_first += Costume.panel(_st,_first,a,b,c,d,WOOL.darkened(.09),Vector2(.012,.008),_fine)
		var m := Vector3(.014*s,0.,-.007)
		var low := (a+b)*.5+Vector3.BACK*.015
		var high := (c+d)*.5+Vector3.BACK*.015
		_first += Costume.panel(_st,_first,low-m,low+m,high-m,high+m,WOOL,Vector2(.001,.008),_fine)
		var flap := Vector3(0,-.042,.005)
		var top := Vector3.BACK*.005
		_first += Costume.panel(_st,_first,c+flap,d+flap,c+top,d+top,WOOL.darkened(.19),
				Vector2(.015,.003),_fine)
		_oval(Vector3(.105*s,.325,.151),Vector3(.008,.008,.003),BRASS)
	var tab := Vector3(.022,0.,0.)
	var hem := Vector3(.013,.109,.143)
	var middle := Vector3(.013,.196,.126)
	var label := Vector3(.013,.414,.148)
	_first += Costume.panel(_st,_first,hem-tab,hem+tab,middle-tab,middle+tab,WOOL.darkened(.17),
			Vector2(.003,.003),_fine)
	_first += Costume.panel(_st,_first,middle-tab,middle+tab,label-tab,label+tab,WOOL.darkened(.17),
			Vector2(.003,.013),_fine)
	for i in 4:
		var p := Vector3(.015,.173+i*.063,[.139,.145,.157,.161][i])
		_oval(p,Vector3(.008,.008,.004),BRASS)
		_rod(p+Vector3(-.002,0,.004),p+Vector3(.002,0,.004),.001,HEM)
	# The narrow strap turns over the shoulder and disappears behind the belt.
	for j in 12:
		var dx := (j-5.5)*.00325
		var a := Vector3(-.164+dx,.483,.018)
		var b := Vector3(-.104+dx,.39,.149)
		var c := Vector3(.129+dx,.042,.103)
		var tint := SCARF if j in [1,10] else BELT
		_curved(a,b,Vector3(-.006,.039,.03),.0029,tint,.0028)
		_curved(b,c,Vector3(0,.005,.045),.0029,tint,.0028,11)
		_curved(a,c*Vector3(1,1,-1),Vector3(0,-.016,-.119),.0028,BELT,.0028)
	_oval(Vector3(.142,.028,.112),Vector3(.033,.022,.007),BRASS,Vector3(0,.34,-.48))
	for i in 5:
		var c := Vector3(.004,.458+i*.013,.028)
		_oval(c,Vector3(.121,.026,.113),SCARF.darkened(.23*float(i%2)),Vector3(.086,.012,.12*sin(i*2.)),30)
	_curved(Vector3(.06,.461,.127),Vector3(.102,.362,.129),Vector3(.016,0,.017),.031,SCARF,.017)
	for i in 26:
		var a := i*.447
		_oval(Vector3(.188*sin(a),.429+.009*cos(i*5.),.135*cos(a)+.007),
				Vector3(.0014,.0025,.0016),DEW)
	_end(_body)


func _limbs(i: int) -> void:
	var side := -1. if i==0 else 1.
	_begin()
	_form([[-.062,.008,.014,0],[-.054,.031,.042,0],[-.044,.053,.058,0],
			[-.026,.071,.074,.002],[.01,.085,.084,.004],[.052,.086,.085,0],
			[.112,.077,.072,.003],[.184,.073,.069,0],
			[.229,.073,.074,0],[.251,.079,.077,-.007],[.277,.071,.07,0],
			[.323,.069,.067,0],[.353,.052,.041,0],[.374,.001,.001,0]],WOOL,1.18,30)
	_curved(Vector3(0,.031,.089),Vector3(0,.316,.068),
			Vector3(.002,.004,.003),.0034,HEM,.0028)
	_end(_sleeves[i])
	_begin()
	_form([[-.049,.014,.008,0],[-.019,.06,.058,.001],[.024,.069,.072,.003],
			[.038,.074,.073,.008],[.066,.065,.068,0],[.085,.073,.067,.003],
			[.143,.062,.061,0],[.201,.057,.058,0],[.24,.062,.054,0],[.264,.047,.051,0],
			[.278,.048,.046,0],[.282,.01,.01,0]],WOOL,1.27,26)
	_form([[.243,.057,.057,0],[.257,.054,.055,0],[.289,.048,.048,0],
			[.295,.034,.03,0]],HEM,.61,28)
	_st.set_uv2(Vector2(0,-1))
	_form([[.264,.034,.027,0],[.292,.032,.024,0],[.301,.029,.022,0],
			[.309,.024,.017,0],[.318,.013,.008,0],[.321,.004,.003,0]],SKIN,.0,26)
	_st.set_uv2(Vector2.ZERO)
	_oval(Vector3(0,.264,.053),Vector3(.008,.008,.004),BRASS)
	for j in 15:
		var a := j*1.33
		var f := j/14.
		var r := .074-.015*f
		_oval(Vector3(r*sin(a),.043+.18*f,r*cos(a)),Vector3(.0015,.002,.0015),DEW)
	_end(_arms[i])
	_begin()
	_form([[-.056,.045,.061,0],[-.011,.094,.099,0],[.074,.104,.101,.006],
			[.197,.087,.087,.005],[.264,.084,.083,0],[.329,.074,.078,0],
			[.364,.082,.076,-.007],[.379,.07,.074,0],[.402,.076,.071,.002],
			[.444,.048,.04,.003],[.469,.01,.01,.003]],HEM,1.04,24)
	_end(_thighs[i])
	_begin()
	# Sew the turned leather top directly to the cloth. A separate
	# cylinder stayed straight as the knee flexed through it.
	_form([[-.059,.011,.013,0],[-.023,.062,.068,0],[.03,.072,.069,0],
			[.064,.069,.079,0],[.119,.071,.072,0,HEM],
			[.124,.076,.078,0],[.134,.076,.078,0],[.138,.073,.074,0],[.194,.07,.068,0],
			[.246,.061,.064,.003],[.306,.048,.064,0],[.349,.055,.063,0],
			[.366,.048,.063,0],[.405,.044,.064,0]],BELT,.61,23)
	_end(_boots[i])
	_begin()
	_form([[-.091,.058,.148,.066],[-.08,.063,.154,.064],[-.073,.063,.154,.064],
			[-.069,.058,.151,.064],[-.047,.062,.149,.063],[-.031,.057,.14,.06],
			[-.022,.052,.118,.043],[.002,.049,.091,.023],
			[.029,.047,.068,.005],[.056,.048,.064,0],[.065,.047,.064,0]],BELT,.18,32)
	_end(_feet[i])
	_fingers87[i] = _grip87(i)
	_fingers87[i].place(_hands[i],SKIN,_fine or GameState.graphics_quality()>0)


func _grip87(i: int) -> Grasp87:
	var shape := Grasp87.new()
	shape.bundle(float(2*i-1))
	return shape


# Two bone solution constrained by the tabletop. Raise any low elbow
# along its feasible circle instead of stretching the upper arm.
func _solve(a: Vector3, b: Vector3, pole: Vector3, n: float, m: float,
		first: Node3D, last: Node3D, arm: bool, load_pose: Variant = null,
		page105: Variant = null, fraction := 1.) -> void:
	# The neighbours reuse the rig away from a table. Only run this
	# correction on arms, including their unconstrained seated gestures.
	if first in _sleeves:
		a = Costume.Body.socket(_body.transform,_body.transform.affine_inverse()*a,b,n+m,1.,_body)
	var axis := a.direction_to(b)
	var span := a.distance_to(b)
	var reach := (n*n-m*m+span*span)/(2.*span)
	var centre := a+axis*reach
	var radius := sqrt(maxf(0.,n*n-reach*reach))
	var normal := pole.slide(axis).normalized()
	var joint := centre+radius*normal
	# A hand target can lie across the midline. Swivel the elbow on
	# its IK circle before pressing the fabric against the jacket.
	if first in _sleeves and radius>.001:
		var side := _body.basis.x.normalized()*(-1. if first==_sleeves[0] else 1.)
		var depth := absf((joint-_body.position).dot(_body.basis.z.normalized()))
		var clearance := .207*(1.-smoothstep(.086,.197,depth))
		var edge := side.slide(axis)
		if depth<.197 and edge.length()>.001 and (joint-_body.position).dot(side)<clearance:
			var outer := edge.normalized()
			var turn := axis.cross(outer)
			var lift := (clearance-(centre-_body.position).dot(side))/(radius*edge.length())
			lift = clampf(lift,-1.,1.)
			if turn.dot(normal)<.0:
				turn = -turn
			joint = centre+radius*(lift*outer+turn*sqrt(1.-lift*lift))
	if arm and joint.y<.084:
		var up := Vector3.UP.slide(axis).normalized()
		var s := clampf((.084-centre.y)/maxf(.00001,radius*up.y),-1.,1.)
		var across := axis.cross(up)
		joint = centre+radius*(s*up+across*signf(normal.dot(across))*sqrt(1.-s*s))
	_bone(first,a,joint,n)
	_bone(last,joint,b,m)
	if first in _sleeves:
		var k105 := 0 if first==_sleeves[0] else 1
		var palm105 := _hands[k105]
		var width105 := _fingers87[k105].width105() if _fingers87[k105] else Vector3.RIGHT
		var grip105 := Costume.Bend.Fore.Grip.new(m,palm105.basis*width105,palm105.basis.z,.22)
		if load_pose!=null:
			var parcel105: Transform3D = load_pose*Transform3D(Basis.IDENTITY,Vector3(.0,.062,.0))
			grip105.box(parcel105,Vector3(.098,.066,.070))
			grip105.effort = (.09+.71*fraction)*(1.-smoothstep(.16,.33,b.distance_to(parcel105.origin)))
		elif page105!=null:
			# The folded sheet is in XY. Its short edge is vertical.
			grip105.box(page105,Vector3(.075,.0525,.003))
			grip105.effort = .09+.05*fraction
		Costume.Bend.follow(first,last,n,.07,false,_body,.003 if load_pose!=null else -INF,load_pose,grip105)
		if _fingers87[k105]:
			_fingers87[k105].clear107(palm105.transform,_body.transform,last.position,b,.066,load_pose)
		# The visible skin strip belongs to the cuff draw after the
		# wool panels are joined. Keep the two wrist loads independent.
		var wrist106 := last.get_child(0) as MeshInstance3D
		var flex106 := .5-.5*first.basis.y.normalized().dot(last.basis.y.normalized())
		wrist106.set_instance_shader_parameter(&"tissue106",Vector3(flex106,grip105.effort,2*k105-1))
	else:
		Costume.Bend.follow(first,last,n,.076)


func _bone(piece: Node3D, base: Vector3, tip: Vector3, size: float) -> void:
	var axis := base.direction_to(tip)
	var basis_y := Basis(Quaternion(Vector3.UP,axis))
	basis_y.y *= base.distance_to(tip)/size
	piece.transform = Transform3D(basis_y,base)


func _step(i: int, u: float, base: Vector3, angle: float) -> void:
	var side := -1. if i==0 else 1.
	var hip := base+Basis(Vector3.UP,angle)*Vector3(.102*side,-.031,0)
	var start := Vector3(-1.37+.066*side,-.659,-.87-.094*side)
	var middle := Vector3(-1.081+.124*side,-.659,-.803-.105*side)
	var end := Vector3(-.607+.15*side,-.659,-.735-.066*side)
	var lift := smoothstep(.249*i,.18+.249*i,u)
	var land := smoothstep(.47+.249*i,.685+.249*i,u)
	var p := start.lerp(middle,lift).lerp(end,land)
	p.y = -.659+.073*(sin(PI*lift)+sin(PI*land))
	_feet[i].position = p
	_feet[i].rotation.y = lerpf(1.11,.48+.26*side,land)
	_solve(hip,p,Vector3(1.+.25*side,0,.31),.406,.406,_thighs[i],_boots[i],false)


func _hem86(t: float, still: bool, seated := false) -> void:
	var inv := _body.transform.affine_inverse()
	var legs := PackedVector3Array()
	_coat86.tube(SEATED86 if seated else BELTED86)
	if seated:
		# Lift the front panels over both thighs. Rest lengths follow the
		# seated cut before the constraints and animated legs are solved.
		for j in range(1,Fabric86.ROWS):
			var drop := float(j)/(Fabric86.ROWS-1)
			for i in Fabric86.AROUND:
				var k := j*Fabric86.AROUND+i
				var p := _coat86.rest[k]
				_coat86.rest[k] += Vector3(p.x*.31,.252,.12*drop)*smoothstep(-.088,.052,p.z)*drop
	_coat86.clear_contacts()
	for i in 2:
		var hip := inv*_thighs[i].position
		var knee := inv*_boots[i].position
		_coat86.capsule(hip,knee,.114)
		legs.append(hip)
		legs.append(knee)
	var torso := _body.global_transform if is_inside_tree() else _body.transform
	if not seated:
		var parcel := inv*_load
		_coat86.capsule(parcel*Vector3(-.07,.058,0),parcel*Vector3(.07,.058,0),.094)
		_tie86.strip(Vector3(.036,.458,.131),Vector3(.084,.458,.131),
				Vector3(.083,.351,.142),Vector3(.121,.351,.129),Vector3(0,0,.008))
		_tie86.clear_contacts()
		_tie86.capsule(Vector3(0,.36,0),Vector3(0,.46,0),.156)
		_tie86.advance(t,torso,still,.74,.015)
		_thread.set_shader_parameter(&"sash86",_tie86.shift)
	_coat86.advance(t,torso,still,.32 if seated else .84,.026)
	_thread.set_shader_parameter(&"shell86",_coat86.shift)
	_thread.set_shader_parameter(&"leg86",legs)


func _grasp(i: int, pull: float, release: float, fraction: float) -> void:
	var side := -1. if i==0 else 1.
	var wrist := _load*Vector3(.117*side,.093,-.088)
	var rest := Vector3(-.605+.208*side,.086,-.513-.013*side)
	# Withdraw only after both thumbs have released the binding.
	var tail108 := Grasp87.Motion108.trail(pull,fraction)
	wrist = wrist.lerp(rest,pull+.31*tail108)
	wrist += Vector3(.04*side,.078,0)*sin(PI*pull)
	var turn := Basis.from_euler(Vector3(.25,-.26*side,-.51*side))
	_hands[i].transform = Transform3D(_load.basis.slerp(turn,pull+tail108),wrist)
	_fingers87[i].spread(smoothstep(.12,1.,release),smoothstep(.0,.81,release))
	var shoulder := _body.transform*Vector3(.195*side,.433,0)
	_solve(shoulder,wrist,Vector3(.79*side,-1.,-.383),.324,.304,_sleeves[i],_arms[i],true,_load,null,fraction)


func sample(t: float, arrive: float, give: float, speech: float, look: float, still: bool) -> void:
	if still:
		t = 0.
		arrive = 1.
		give = 1.
		speech = 0.
		look = 1.
	var u := clampf(arrive,0.,1.)
	var h := clampf(give,0.,1.)
	var step := sin(TAU*u*2.)*sin(PI*u)
	var breath := Costume.Body.Air.breathe(_body,t,1.08,.62-.37*h,speech,false,still)
	# The rigid tabletop takes both half-loads. Only then open the
	# opposing thumbs and withdraw the two empty hands.
	var fraction := Support106.sample(h*3.4,.72*3.4,.085*3.4,.0,true).x
	var release := 1.-Support106.pressures((h-.72)/.085).x
	var pull := smoothstep(.805,.993,h)
	var set_down := smoothstep(.013,.72,h)
	var bend := smoothstep(.093,.707,h)*(1.-smoothstep(.765,1.,h))
	var base := Vector3(lerpf(-1.37,-.6,u),.142+.003*breath-.023*absf(step)-.034*bend,
			lerpf(-.912,-.732,u)+.022*step+.012*bend)
	var angle := 1.112+.402*(1.-smoothstep(0.,.28,u))-.634*smoothstep(.36,1.,u)+.043*step
	var lean := .108+.628*bend+.008*breath
	_body.position = base
	_body.basis = Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,lean)
	# Ease the hands away only once the bottom is level on the wood.
	var carry := _body.transform*Vector3(0,.118+.006*breath,.393)
	carry.y += .015*step
	var loaded := Basis.from_euler(Vector3(-.096+.038*step,angle*.94,.041*step))
	_load = Transform3D(loaded.slerp(Basis.IDENTITY,set_down),carry.lerp(TABLE,set_down))
	_load.origin.y += .049*sin(PI*set_down)
	var hem := .094*absf(_load.basis.x.y)+.066*absf(_load.basis.z.y)
	_load.origin.y = maxf(_load.origin.y,TABLE.y+hem)
	for i in 2:
		_step(i,u,base,angle)
		_grasp(i,pull,release,fraction)
	_hem86(t,still)
	_head.position = _body.transform*Vector3(0,.605,.043)
	var sight := clampf(look,-1.,1.)*(1.-.93*bend)
	var aim := TABLE.lerp(BOY if sight>=0 else CAPTAIN,absf(sight))-_head.position
	_skin.set_shader_parameter(&"vergence95",Portrait.Acting.Gaze.vergence(aim.length()))
	var yaw := atan2(aim.x,aim.z)
	yaw = angle+clampf(wrapf(yaw-angle,-PI,PI),-1.17,1.17)
	var pitch := .81*atan2(-aim.y,Vector2(aim.x,aim.z).length())
	var talk := clampf(speech,0.,1.)
	_head.basis = Basis(Vector3.UP,yaw+.014*sin(1.34*t))*Basis(Vector3.RIGHT,pitch-.025*step+.013*breath)*Basis(Vector3.BACK,-.058+.035*sin(.94*t))*Basis(Vector3.UP,PI)
	_head.scale = Vector3(.889,.96,.928)
	var blink := .0 if still else Motion.Blink.sample(t,1.31,4.79,4.466)
	_skin.set_shader_parameter("jaw",talk)
	Portrait.Acting.react(self,_skin,t,talk,.0,.36+.17*look,1.31,&"jaw")
	Hair.move_locks(_head,t,still,.84)
	preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,_body,Vector3(.0,.473,.015),.058,.061,.061)
	_skin.set_shader_parameter("blink",blink)
	var gaze := Vector2(-.8*sight,-.9-1.33*(1.-absf(sight))+.23*breath)
	_skin.set_shader_parameter("glance",gaze+Motion.fixation(t,.92)*.81)
	_pair109()


func _pair109() -> void:
	Grasp87.Touch.pair(_fingers87[0],_hands[0].transform,_fingers87[1],_hands[1].transform)
