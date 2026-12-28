extends "res://src/rendering/courier_boy.gd"
## Mother and daughter share a torso frame. The bench stays in the clearing
## when the mother lifts the girl and leaves with her.
const JACKET := Color(.161,.126,.094,.23)
const SEAM := Color(.082,.059,.045,.28)
const SHAWL := Color(.503,.396,.269,.56)
const RIBBON := Color(.183,.114,.078,.56)
const BINDING := Color(.51,.395,.271,.32)
const RUG := Color(.272,.189,.132,.685)
const SKIRT := Color(.094,.079,.064,.27)
const GLOVE := Color(.218,.157,.108,.21)
const TIMBER := Color(.196,.126,.074,.97)
const FRINGE := Color(.57,.463,.329,.29)
const SITTING86 := [Vector4(.588,.155,.162,.088),Vector4(.517,.18,.24,.115),
		Vector4(.452,.18,.232,.145),Vector4(.341,.18,.141,.278),
		Vector4(.222,.182,.139,.28),Vector4(.18,.182,.138,.275)]
const UPRIGHT86 := [Vector4(.986,.17,.128,.25),Vector4(.832,.202,.168,.25),
		Vector4(.617,.208,.164,.25),Vector4(.426,.214,.166,.25),
		Vector4(.252,.222,.166,.25),Vector4(.202,.222,.163,.25)]
const QUILT86 := [Vector4(.667,.154,.137,-.033),Vector4(.618,.172,.16,.004),
		Vector4(.569,.19,.226,.048),Vector4(.52,.213,.276,.073),
		Vector4(.471,.219,.222,.045),Vector4(.422,.191,.139,-.022)]
const WEAVE := """
shader_type spatial;
render_mode cull_disabled, sss_mode_skin;
#ifdef REFUGE_HANDS91
#include "res://src/rendering/shaders/stage_hands91.gdshaderinc"
#endif
#include "res://src/rendering/shaders/scatter89.gdshaderinc"
#include "res://src/rendering/shaders/costume83.gdshaderinc"
#include "res://src/rendering/shaders/stage_shoulder102.gdshaderinc"
#include "res://src/rendering/shaders/stage_contact103.gdshaderinc"
#include "res://src/rendering/shaders/stage_fabric86.gdshaderinc"
varying vec3 p;
varying float weave_cover103;
// Keep the weave in rest space and shade the surface after each garment moves.
/* panel uniforms */
void vertex(){
	p=VERTEX*1000.;
#ifdef REFUGE_HANDS91
	if(abs(COLOR.a-.12)<.004)stage_palm106(VERTEX,NORMAL,UV,UV2);
#endif
	/* panel deformation */
	weave_cover103=stage_contact103(VERTEX,NORMAL);
}
void fragment(){
	// The roadside mother and child share this surface with their clothes.
	// Their digit IDs in UV2.y must never turn into stitched panel normals.
	float skin89=1.-step(.004,abs(COLOR.a-.12));
	NORMAL=cloth_normal86(VERTEX,NORMAL,.43*(1.-skin89));
	float seed=fract(52.982*fract(dot(floor(p),vec3(.06711,.00583,.12615))))-.5;
	float thread=sin(p.x*2.01+p.z*.55+.62*cos(p.y*1.64))*sin(p.y*1.32);
	float rim=pow(1.-max(0.,dot(VIEW,NORMAL)),2.);
	vec3 c=COLOR.rgb*(1.+(seed*.19+thread*.084)*thread_visibility(p));
	ROUGHNESS=.88;
	if(COLOR.a>.94){
		float knot=p.z+sin(p.x*.022)*2.+sin(p.y*.07)*3.;
		float ring=length(vec2(knot,p.y-411.));
		c*=.79+.14*cos(ring*.91)+.13*cos(ring*.28)+.08*sin(4.5*ring);
	}else if(COLOR.a>.79){
		c*=.84+.17*cos(p.y*.73+p.x*1.36+p.z*.89);
		ROUGHNESS=.58;
	}else if(COLOR.a>.62){
		vec2 uv=vec2(p.x+p.y*.47+.23*p.z,p.y-.47*p.x+p.z*.51);
		vec2 gap=abs(fract(uv*.014+.5)-.5);
		vec2 light=1.-smoothstep(vec2(.055),vec2(.078),gap);
		vec2 dark=1.-smoothstep(vec2(.008),vec2(.026),abs(gap-.14));
		c*=1.+.32*(light.x+light.y)-.27*(dark.x+dark.y);
	}else if(COLOR.a>.5){
		// Little woven rosettes on the kerchief.
		vec2 v=fract(vec2(p.x+p.z*.67,p.y-p.z*.57)*.041)-.5;
		float petals=cos(5.*atan(v.y,v.x));
		c*=1.-.36*(1.-smoothstep(.1,.15,length(v)+.043*petals));
	}else{ c*=1.+.29*rim; }
	vec3 transport89=hand_transport89(.0,.0,.15,skin89*footprint89(VERTEX));
	if (skin89>.5) {
		ALBEDO=COLOR.rgb*(1.+seed*.057);
		ROUGHNESS=.69;
		SPECULAR=.24;
#ifdef REFUGE_HANDS91
		if(abs(UV2.y)>.5) {
			vec3 tint91=COLOR.rgb;
			float finish91=.69;
			float nail91=stage_hand91(UV,UV2,VERTEX,NORMAL,tint91,finish91);
			ALBEDO=tint91;
			ROUGHNESS=finish91;
			transport89=hand_transport89(smoothstep(1.89,2.77,UV2.x),nail91,.15,footprint89(VERTEX));
		}
#endif
	} else {
		ALBEDO=costume_panel(c,p,UV2,VERTEX,NORMAL);
	}
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(1.,.217,.093,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
	AO=visibility103(weave_cover103,VERTEX);
	AO_LIGHT_AFFECT=.63;
}"""
# Separate from the roadside costume. The wrap and holding mitten are
# both authored in torso coordinates. Sample their shared curved seat
# before the travelling parent tilts, even when animation is reduced.
const WOOL109 := """
uniform float carry109;
uniform float spoon109;
varying float felt109;
float knit109(inout vec3 at, float tag) {
	float cover=.0;
	bool grip=abs(tag-.21)<.004;
	bool quilt=abs(tag-.685)<.004 || abs(tag-.29)<.004;
	if((quilt || grip) && at.x>.06 && at.z>.241){
		vec3 u=at-vec3(.183,.731,.356);
		float thumb=length((u.xy-vec2(.01,.038))/vec2(.047,.021));
		float span=length(u.xy/vec2(.084,.045));
		float mark=1.-smoothstep(.69,1.22,min(span,thumb));
		// Follow the crosswise fold. Fall away over the rounded edge
		// of the blanket instead of casting a shadow through it.
		float side=(at.x-.105)-.49*(at.y-.731);
		float edge=.354-2.95*side*side;
		float gap=at.z-edge;
		float press=mark*(.42+.58*carry109);
		if(grip){
			float inside=1.-smoothstep(.0,.026,gap);
			at.z+=inside*mark*clamp(-gap,-.003,.022);
			at.z-=press*(.0018+.0025*inside);
			at.y+=.00135*press*sign(u.y);
			cover=.31*press*inside;
		} else {
			float front=smoothstep(.238,.311,at.z);
			at.z-=.0061*press*front;
			cover=.42*press*front;
		}
	}
	// The child's spoon hand is built around the local shaft. Leave
	// the wood and the cuff fixed. Tighten only the knitted shell.
	if(abs(tag-.31)<.004 && at.z>.085 && at.z<.164 && abs(at.x)<.06){
		vec2 ray=at.xy;
		float radius=length(ray);
		float load=spoon109*smoothstep(.008,.025,radius);
		float bend=smoothstep(.098,.123,at.z)*(1.-smoothstep(.125,.154,at.z));
		at.xy-=ray*.085*bend*load;
		at.z+=.0018*load*bend;
		cover=.24*load*(1.-smoothstep(.0,.012,abs(at.z-.14)));
	}
	return cover;
}
"""


static func _knit109() -> String:
	return WEAVE.replace("/* panel uniforms */",WOOL109+"\n/* panel uniforms */").replace(
			"weave_cover103=stage_contact103(VERTEX,NORMAL);","""
	felt109=knit109(VERTEX,COLOR.a);
	weave_cover103=stage_contact103(VERTEX,NORMAL)+felt109;
""").replace("AO_LIGHT_AFFECT=.63;","AO_LIGHT_AFFECT=.63; ALBEDO*=1.-.39*felt109;")


const FACE_ADULT := """
shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/portrait_detail.gdshaderinc"
uniform float blink;
uniform float speech;
uniform float smile;
uniform vec2 look;
varying vec3 q;
varying float seam;
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex(){
	q=VERTEX*1000.;
	stage_lid100(VERTEX,UV,UV2,blink,look,0.);
	vec3 blinkPose100=VERTEX*1000.;
	float x=abs(blinkPose100.x);
	float front=smoothstep(38.,84.,-blinkPose100.z);
	float u=blinkPose100.x/32.7;
	seam=blinkPose100.y+42.+1.1*u+2.69*u*u;
	float mouth=front*(1.-smoothstep(21.,45.,x));
	float lip=mouth*exp(-pow(.071*abs(seam),2.));
	float jaw=max(front*(1.-smoothstep(-87.,-56.,blinkPose100.y)),lip*(1.-smoothstep(-1.,.9,seam)));
	float cheek=front*exp(-pow(.037*abs(blinkPose100.y+4.),2.))*smoothstep(21.,47.,x);
	VERTEX.x*=.931-.183*(1.-smoothstep(-96.,-21.,blinkPose100.y))+.018*cheek;
	VERTEX.z*=.96;
	VERTEX.z+=.006*front*exp(-pow(.038*abs(blinkPose100.y+3.),2.))*(1.-smoothstep(7.,24.,x))-.001*cheek;
	VERTEX.y*=.92+.081*smoothstep(23.,92.,blinkPose100.y);
	VERTEX.y+=.005*front*exp(-pow(.085*abs(blinkPose100.y-43.),2.));
	vec3 arch89=VERTEX;
	VERTEX.y-=.011*speech*jaw;
	VERTEX.x*=1.-lip*.07*speech;
	VERTEX.z+=.0016*speech*jaw;
	family_features(VERTEX,NORMAL,blinkPose100,0.);
	if(COLOR.b<.16){
		VERTEX=arch89+dental_pose89(blinkPose100,COLOR.b,speech,excursion90,NORMAL);
	}else{
		speaking_pose(VERTEX,NORMAL,blinkPose100,speech,blink,look);
	}
	cover103=COLOR.b>.20 && COLOR.b<.32 ? neck_contact103(VERTEX,collar_frame97,open_collar97) : 0.;
}
void fragment(){
	EMISSION=vec3(0.);
	float front=smoothstep(35.,79.,-q.z);
	float x=abs(q.x);
	float grain=fract(52.982*fract(dot(floor(q*1.6),vec3(.06711,.00583,.12615))));
	vec3 c=vec3(.485,.325,.223)*(.966+.44*(COLOR.r-COLOR.g)+.064*grain);
	float tired=front*exp(-dot(vec2((x-34.)*.062,(q.y-12.)*.105),vec2((x-34.)*.062,(q.y-12.)*.105)));
	float cheek=front*exp(-pow(.039*abs(q.y+6.),2.))*(.13+.75*smoothstep(19.,41.,x));
	c*=mix(vec3(1.),vec3(1.1,.72,.72),cheek)*(1.-.25*tired);
	float mouth=front*(1.-smoothstep(22.,32.,x));
	c*=mix(vec3(1.),vec3(.79,.45,.48),mouth*(1.-smoothstep(1.2,5.7,abs(seam))));
	float open=mouth*(1.-smoothstep(.72,1.6,abs(seam)));
	c=mix(c,vec3(.044,.012,.006),open*(.49+.5*smoothstep(.0,.15,speech)));
	ROUGHNESS=.72;
	if(COLOR.b>.65){
		vec2 eye=vec2(1.,1.1)*UV*1000.-look;
		float r=length(eye);
		vec3 iris=mix(vec3(.007),vec3(.125,.081,.045),smoothstep(2.9,3.8,r)*(1.-smoothstep(5.5,6.5,r)));
		c=mix(iris,vec3(.622,.563,.497),smoothstep(6.3,7.04,r));
		EMISSION=vec3(.78*(1.-smoothstep(.53,1.45,length(eye-vec2(2.03,1.7)))));
		ROUGHNESS=.26;
	}else if(COLOR.b>.39){
		c=vec3(.064,.037,.024)*(.47+grain);
	}
	vec3 anchor87=q;
	vec2 sight87=(VIEW * (mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
	c=portrait_tone(c,q,UV*1000.,COLOR.b,seam,speech,blink,look,EMISSION,sight87);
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
const BOWL := Vector3(.035,.726,.505)
const SHOULDER := Vector3(-.225,.958,-.036)
const REST := Vector3(.022,.975,.419)
const WALK_LENGTH := 8.35
const STEPS := 15.
const FACES := Vector3(-.06,0.,.25)
const BOOTS := [Vector3(-.157,.004,.275),Vector3(.001,.004,.221)]
var _upper_sleeve := Node3D.new()
var _forearm := Node3D.new()
var _spoon := Node3D.new()
var _food := Node3D.new()
var _cuff := Node3D.new()
var _little := Node3D.new()
var _eyes := ShaderMaterial.new()
var _hand := Node3D.new()
var _travellers := Node3D.new()
var _wave := Node3D.new()
var _ties86: Array[Fabric86] = [Fabric86.new(false),Fabric86.new(false)]
var _dress86 := Fabric86.new()
var _skirt := Node3D.new()
var _feet: Array[Node3D] = []
var _wool := ShaderMaterial.new()
var _jacket := ShaderMaterial.new()
var _shawl := ShaderMaterial.new()
var _serve_clock := 0.


func build(quality: int) -> void:
	_fine = quality>0
	_thread.shader = Shader.new()
	_thread.shader.code = _knit109().replace("/* panel deformation */","breath103(VERTEX,NORMAL);")
	add_child(_travellers)
	_travellers.add_child(_body)
	_body.add_child(_head)
	_body.add_child(_little)
	for part in [_upper_sleeve,_forearm,_hand,_spoon,_cuff,_wave]:
		_body.add_child(part)
	_wave.hide()
	_spoon.add_child(_food)
	_face_mesh(_head,_skin,FACE_ADULT,0,"lida_mother")
	_face_mesh(_little,_eyes,FACE,3,"lida")
	_eyes.set_shader_parameter(&"growth100",.0)
	_kerchief()
	_bonnet()
	_seat()
	_winter_coat()
	_sister()


func _face_mesh(parent: Node3D, mat: ShaderMaterial, code: String, variant: int, identity: String) -> void:
	mat.shader = Shader.new()
	mat.shader.code = code
	Portrait.bind_skin(mat, Portrait.Cast.MOTHER if variant == 0 else Portrait.Cast.GIRL,identity)
	Portrait.Cornea.track(parent,mat)
	mat.set_shader_parameter(Portrait.Acting.TRAVEL,8.6 if variant==0 else 7.55)
	var head := MeshInstance3D.new()
	head.mesh = Portrait.make(Shape.SECTIONS.Head,variant)
	head.material_override = mat
	parent.add_child(head)


func _kerchief() -> void:
	_begin()
	Hair.new().stage(_head,Hair.Style.SCARF,Color(.064,.037,.023),_fine)
	# Concentric hoops start at the frame of the face and close at the nape.
	var steps := 68 if _fine else 44
	for j in 17:
		var t := j/16.
		var width := .093+.029*sin(PI*pow(t,.61))-.083*pow(t,8.)
		var height := .097+.055*sin(PI*pow(t,.64))-.096*pow(t,8.)
		for i in steps:
			var a := TAU*i/steps
			var upper := cos(a)
			var side := sin(a)
			var gather := pow(t,1.8)*.004+.002
			var fold := gather*(cos(11.*a+2.*t)+.45*sin(23.*a))
			var z := -.124+.026*side*side+.266*t
			var x := (width+fold)*side*(1.-.35*pow(maxf(0.,-upper),2.)*(1.-t))
			var y := (height+fold)*upper-.012-.012*t-.028*t*t
			# Allow room for the crown at the rear without raising the hem.
			y += .054*sin(PI*t)*smoothstep(.2,.94,upper)*smoothstep(.08,.57,t)
			z += .026*pow(t,1.8)*smoothstep(.1,.8,upper)
			var tint := SHAWL
			if j in [0,2]:
				tint = RIBBON
			_st.set_color(tint)
			_st.add_vertex(Vector3(x,y,z))
		if j>0:
			_skin_ring(steps)
		_first += steps
	_oval(Vector3(0,-.055,.128),Vector3(.055,.041,.023),SHAWL)
	_oval(Vector3(.008,-.114,-.116),Vector3(.031,.026,.025),SHAWL)
	for side: float in [-1.,1.]:
		var end := Vector3(.069*side,-.212-.031*side,-.115)
		_curved(Vector3(.008,-.105,-.093),end,Vector3(.003*side,.007,-.011),.019,SHAWL,.018)
		_oval(end,Vector3(.025,.053,.009),SHAWL,Vector3(.08,0,.37*side))
	_end(_head)
	_shawl.shader = Shader.new()
	_shawl.shader.code = WEAVE.replace("/* panel uniforms */","""
uniform vec3 flaps85;
""").replace("/* panel deformation */","""
	float end85=smoothstep(.145,.245,-VERTEX.y)*smoothstep(.062,.092,-VERTEX.z);
	vec3 shift85=flaps85;
	shift85.z=min(.001,shift85.z);
	shift85.y+=dot(shift85,shift85)*3.2;
	bool right86=VERTEX.x>.0;
	float v86=clamp((-.109-VERTEX.y)/(right86?.181:.124),0.,1.);
	float x86=mix(.008,right86?.069:-.069,min(1.,1.31*v86));
	vec3 tie86=scarf86(vec2(.5+(VERTEX.x-x86)/.05,v86),right86);
	VERTEX+=(tie86+.10*shift85)*smoothstep(.11,.155,-VERTEX.y)*smoothstep(.062,.092,-VERTEX.z);
	VERTEX+=contact86(VERTEX,vec3(-.09,-.21,-.032),vec3(.09,-.21,-.032),.078)*end85;
""")
	(_head.get_child(-1) as MeshInstance3D).material_override = _shawl


func _bonnet() -> void:
	_begin()
	Hair.new().stage(_little,Hair.Style.BONNET,HAIR,_fine)
	for s: float in [-1.,1.]:
		_oval(Vector3(.086*s,-.002,.01),Vector3(.026,.101,.086),BINDING)
		_curved(Vector3(.098*s,-.043,0),Vector3(.107*s,-.127,-.056),Vector3(.016*s,-.006,0),.012,BINDING,.007)
	_form([[.049,.091,.11,0],[.056,.114,.124,.005],[.081,.11,.123,.007],
			[.119,.1,.108,.009],[.145,.069,.081,.016],[.166,.002,.004,.017]],BINDING,.65,42)
	for i in 3:
		var y := .064+.014*i
		_form([[y,.114,.124,.006],[y+.005,.112,.123,.006]],RIBBON,.09,42)
	for i in 12:
		_oval(Vector3(.023*sin(i*2.4),.168,.014+.023*cos(i*2.4)),Vector3(.018,.024,.02),FRINGE)
	_end(_little)


func _seat() -> void:
	_begin()
	for side: float in [-1.,1.]:
		_rod(Vector3(.847*side,-.036,-.068),Vector3(.839*side,.39,-.075),.115,TIMBER,.093,13)
		_rod(Vector3(.84*side,.317,-.247),Vector3(.84*side,.317,.12),.057,TIMBER,.052)
	for i in 3:
		var z := -.18+i*.11
		var y := .407+.002*sin(i)
		var length := 1.051+.028*cos(i*34.)
		_form([[-length,0,0,0],[-length,.042,.068,0],[length,.04,.071,0],[length,0,0,0]],
				TIMBER.lightened(.019*i),.54,10,Vector3(0,y,z),Basis(Vector3.BACK,PI*.5))
		for side: float in [-1.,1.]:
			_oval(Vector3(.84*side,y+.041,z),Vector3(.009,.003,.009),SEAM)
	_rod(Vector3(-.89,.181,-.119),Vector3(.903,.18,-.119),.038,TIMBER)
	_end(self)
	# The ankles are separate pivots. A foot can stay planted as the
	# other passes it, and each boot still has its original seated pose.
	for i in 2:
		var foot := Node3D.new()
		_feet.append(foot)
		_travellers.add_child(foot)
		foot.position = BOOTS[i]
		foot.rotation.y = .068*(2*i-1)
		_begin()
		_form([[-.004,.051,.127,.053],[.012,.058,.131,.048],[.038,.063,.123,.047],
				[.061,.063,.118,.051],[.093,.061,.085,.029],[.122,.059,.069,.009],
				[.184,.064,.069,.018],[.228,.071,.073,.023],[.248,.064,.065,.022],
				[.28,.054,.058,.02],[.299,.041,.045,.02],[.307,.009,.009,.02]],
				BOOT,.91,26)
		_end(foot)
	_travellers.add_child(_skirt)
	_hem()


func _hem() -> void:
	# The second profile is the standing cut. UV holds the final height
	# and depth of every pleat, including the cloth falling over the knees.
	var seated := [[.18,.182,.138,.275],[.201,.184,.146,.276],[.237,.18,.135,.283],
			[.327,.183,.134,.287],[.398,.174,.179,.223],[.465,.182,.247,.125],
			[.502,.189,.254,.123],[.539,.167,.217,.107],[.588,.155,.162,.088]]
	var up := [[.202,.163],[.222,.172],[.272,.165],[.404,.166],[.515,.164],
			[.644,.164],[.786,.168],[.902,.163],[.986,.128]]
	var count := 72 if _fine else 52
	_begin()
	# Long triangles bridging the top of a boot used to cut across the
	# leather between two clear rows. Sample the cut at shaft height too.
	var steps := 4 if _fine else 3
	for k in 8*steps+1:
		var j := float(k)/steps
		var m := mini(7,floori(j))
		var row := PackedFloat32Array()
		for c in 4:
			row.append(lerpf(seated[m][c],seated[m+1][c],j-m))
		var rise_y := lerpf(up[m][0],up[m+1][0],j-m)
		var rise_z := lerpf(up[m][1],up[m+1][1],j-m)
		_st.set_color(SKIRT)
		for i in count:
			var a := TAU*i/count
			var fold := .0071*sin(a*13.+j*.48)+.0036*cos(a*8.-j*.54)+.0021*sin(31.*a-.37*j)
			var raise := .005*sin(5.*a+j)
			_st.set_uv2(Vector2(float(i)/count,float(8-j)/8.))
			_st.set_uv(Vector2(rise_y+raise,.25+(rise_z+fold)*cos(a)))
			_st.add_vertex(Vector3(-.065+(row[1]+fold)*sin(a),row[0]+raise,row[3]+(row[2]+fold)*cos(a)))
		if j>0:
			_skin_ring(count)
		_first += count
	_end(_skirt)
	var mesh := _skirt.get_child(0) as MeshInstance3D
	mesh.extra_cull_margin = .79
	_wool.shader = Shader.new()
	_wool.shader.code = WEAVE.replace("/* panel uniforms */","""
uniform float rise;
uniform vec2 boots;
uniform vec2 hips;
uniform vec3 edge85;
uniform vec3 ankle_a85=vec3(-.157,.004,.275);
uniform vec3 ankle_b85=vec3(.001,.004,.221);
uniform vec2 toe86;
float clearance85(vec3 at85, vec3 ankle85, vec2 radial85){
	// Contact with the two moving boot shafts. A fixed
	// radial direction keeps a pleat from flipping inside on a long step.
	float y86=at85.y-ankle85.y;
	float roll86=ankle85.x<-.065?toe86.x:toe86.y;
	vec2 offset85=at85.xz-ankle85.xz-vec2(.0,.022+roll86*clamp(y86,.0,.3));
	float span85=1.-smoothstep(.265,.428,y86);
	float along85=dot(offset85,radial85);
	float side85=length(offset85-radial85*along85);
	return max(.0,.09-along85)*span85*(1.-smoothstep(.085,.193,side85));
}
""").replace("/* panel deformation */","""
	float waist=smoothstep(.22,.58,VERTEX.y);
	float side=VERTEX.x+.065;
	float leg=mix(boots.x,boots.y,smoothstep(-.116,.116,side));
	float tuck86=smoothstep(.401,.506,VERTEX.y)*rise;
	VERTEX.yz=mix(VERTEX.yz,UV,rise);
	VERTEX.z+=leg*(1.-waist)*.84;
	VERTEX.x+=side*(.21-.115*waist)*rise+hips.x*waist;
	VERTEX.y+=hips.y*waist+abs(leg)*.116*(1.-waist);
	VERTEX+=skirt86(UV2.x*6.2831853,UV2.y)+.13*(1.-waist)*edge85;
	VERTEX.xz=mix(VERTEX.xz,vec2(-.065+hips.x,.25),.27*tuck86);
	vec2 radial85=normalize(vec2(side,UV.y-.25));
	VERTEX.xz+=radial85*max(clearance85(VERTEX,ankle_a85,radial85),clearance85(VERTEX,ankle_b85,radial85));
""").replace("c,p,UV2,VERTEX","c,p,vec2(.0),VERTEX")
	mesh.material_override = _wool


func _sleeve(a: Vector3, b: Vector3, cuff: bool) -> void:
	var d := a.distance_to(b)
	var axes := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_form([[-.076,.007,.009,0],[-.059,.051,.047,0],[-.015,.074,.074,0],
			[.042,.076,.073,0],[.086,.062,.064,0],[.117,.072,.072,0],
			[d*.61,.067,.069,0],[d-.057,.063,.064,0],[d-.046,.07,.067,0],
			[d-.014,.063,.058,0],[d,.061,.057,0],[d,.012,.012,0]],JACKET,1.19,31,a,axes)
	if cuff:
		_form([[d-.057,.067,.067,0],[d-.052,.077,.075,0],[d-.039,.076,.074,0],
				[d-.008,.072,.069,0],[d,.068,.064,0],[d+.003,.055,.053,0]],
				SEAM,.42,36,a,axes)


func _winter_coat() -> void:
	_begin()
	var base := Vector3(-.061,0,-.039)
	_oval(Vector3(-.062,1.043,.004),Vector3(.139,.065,.12),RIBBON)
	_oval(Vector3(-.062,1.071,.008),Vector3(.117,.064,.101),SHAWL)
	_form([[.422,.191,.139,.017],[.455,.212,.184,.041],[.488,.226,.269,.129],
			[.518,.213,.276,.112],[.554,.196,.259,.104],[.588,.184,.188,.066],
			[.667,.154,.137,.006],[.747,.149,.135,0],[.827,.162,.148,.004],
			[.928,.171,.144,.006],[.992,.186,.117,.008],[1.023,.154,.111,.012],
			[1.059,.067,.053,.012]],JACKET,1.1,56,base)
	_form([[.67,.158,.147,.004],[.711,.159,.146,.004]],SEAM,.72,42,base)
	# Vertical quilting and the folded tab across the back of the waist.
	for i in 9:
		var x := .029*(i-4)
		var edge := sqrt(1.-pow(x/.169,2.))
		_curved(base+Vector3(x,.713,-.135*edge),base+Vector3(x,.988,-.115*edge),
				Vector3(0.,-.01,-.018),.0025,SEAM,.002)
	_curved(base+Vector3(-.13,.69,-.087),base+Vector3(.13,.69,-.087),
			Vector3(0.,-.013,-.065),.016,JACKET,.016)
	for s: float in [-1.,1.]:
		_oval(base+Vector3(s*.088,.681,-.143),Vector3(.013,.013,.005),BOOT)
	# Quilted panels and loops, staggered at the buttonholes.
	for i in 11:
		var a := -.137+i*.028
		_curved(base+Vector3(a,.594,.171-.035*absf(a)*6.),
				base+Vector3(a,.995,.116-.038*absf(a)*6.),
				Vector3(.004,0,-.014),.0033,SEAM,.002)
	for i in 4:
		var p := Vector3(-.103,.943-.089*i,.106-.009*sin(i))
		_oval(p,Vector3(.012,.012,.005),BOOT)
		_rod(p+Vector3(-.005,0,.005),p+Vector3(.005,0,.005),.0017,SHAWL)
	for side: float in [-1.,1.]:
		_oval(Vector3(-.061+.093*side,1.019,.023),Vector3(.061,.043,.12),
				SEAM,Vector3(.32,.21*side,.29*side))
	var left := Vector3(.34,.772,.07)
	var grip := Vector3(.255,.726,.364)
	var seam := Costume.Body.socket(Transform3D.IDENTITY,Vector3(.097,.957,-.028),grip,.61,1.,null,base.x)
	_wrap_sleeve(seam,left,grip)
	# A gathered wrist, a raised row over the knuckles and a separate
	# thumb gusset. The inner edge curves around the rolled blanket.
	var palm:=Basis(Vector3.UP,Vector3.LEFT,Vector3.BACK)
	_form([[-.028,.012,.014,.0],[-.008,.031,.023,-.008],[.014,.035,.025,-.018],
			[.038,.042,.03,-.014],[.062,.043,.032,.0],[.074,.042,.029,.006],
			[.087,.041,.028,.012],[.107,.039,.025,.017],[.127,.034,.023,.017],
			[.141,.025,.017,.013],[.15,.011,.01,.009],[.153,.001,.001,.007]],
			GLOVE,.13,32,grip,palm)
	var thumb:=Vector3(.237,.742,.347)
	var top:=Vector3(.163,.786,.383)
	_form([[-.009,.013,.012,.0],[.012,.025,.021,.0],[.031,.024,.021,.0],
			[.05,.019,.018,.002],[.066,.018,.017,.002],[.085,.016,.015,.0],[.096,.011,.011,-.001],[.101,.001,.001,-.002]],
			GLOVE,.1,24,thumb,Basis(Quaternion(Vector3.UP,thumb.direction_to(top))))
	# Ribbing follows the wrist section, including the hidden edge.
	_form([[.002,.032,.024,-.014],[.005,.036,.027,-.015],[.008,.037,.028,-.016],
			[.011,.036,.027,-.017],[.015,.038,.028,-.017],[.018,.037,.027,-.018]],
			GLOVE.darkened(.24),.036,32,grip,palm)
	_end(_body)
	# The jacket no longer rests across her lap when she stands up.
	_jacket.shader = Shader.new()
	_jacket.shader.code = _knit109().replace("/* panel uniforms */","""
uniform float rise;
uniform vec3 edge85;
""").replace("/* panel deformation */","""
	clavicle102(VERTEX,NORMAL);
	VERTEX.z-=max(0.,VERTEX.z-.10)*.75*rise*(1.-smoothstep(.525,.66,VERTEX.y));
	if(VERTEX.y<.667){
		VERTEX+=skirt86(atan(VERTEX.x+.061,VERTEX.z+.025),(.667-VERTEX.y)/.245);
		VERTEX+=.14*edge85*(1.-smoothstep(.48,.69,VERTEX.y));
	}
""")
	(_body.get_child(-1) as MeshInstance3D).material_override = _jacket
	Costume.Body.bind_jacket(_body,_body.get_child(-1) as MeshInstance3D)
	_begin()
	_sleeve(Vector3.ZERO,Vector3.UP*.32,false)
	_end(_upper_sleeve)
	_begin()
	_sleeve(Vector3.ZERO,Vector3.UP*.29,true)
	_end(_forearm)
	_begin()
	# Right mitten. The palm turns up to take the weight of the bowl.
	_oval(Vector3(-.009,.003,.04),Vector3(.047,.028,.063),GLOVE,Vector3(-.04,-.19,0))
	_oval(Vector3(.018,-.009,.04),Vector3(.016,.019,.041),GLOVE,Vector3(.18,.33,0))
	_oval(Vector3(-.036,.016,.03),Vector3(.025,.022,.038),GLOVE,Vector3(-.32,-.4,0),24)
	_oval(Vector3(-.05,.029,.048),Vector3(.017,.018,.031),GLOVE,Vector3(-.39,-.32,0),22)
	_oval(Vector3(-.008,.005,.094),Vector3(.044,.024,.034),GLOVE,Vector3(0.,-.2,0.))
	for i in 3:
		_form([[-.003,.045,.03,0],[.002,.045,.03,0]],SEAM,0.,24,
				Vector3(0.,.003,.014+i*.007),Basis(Vector3.RIGHT,PI*.5))
	_end(_hand)


func _sister() -> void:
	_begin()
	# Both feet peek out of the crosswise fold over the knees.
	for i in 2:
		var base := Vector3(-.173,.574+i*.073,.28+i*.023)
		_oval(base,Vector3(.076,.037,.039),BOOT,Vector3(0,.39,-.27))
		_oval(base+Vector3(-.035,.019,.018),Vector3(.033,.045,.034),BOOT)
		_rod(base+Vector3(.015,0,0),base+Vector3(.122,.043,.012),.042,KNITTING,.047)
	_form([[.525,.097,.103,0],[.563,.161,.126,.01],[.621,.184,.132,.006],
			[.672,.189,.135,.014],[.742,.169,.127,.005],[.817,.115,.111,0],
			[.852,.095,.107,-.014],[.891,.053,.065,-.012],[.905,.004,.005,-.011]],
			RUG,.85,48,Vector3(-.286,.155,.223),Basis(Vector3.BACK,-.542))
	_form([[.845,.092,.105,.006],[.898,.119,.117,0],[.936,.117,.111,0],[.97,.06,.078,0]],
			FRINGE,.81,35,Vector3(.161,0,.239))
	for i in 2:
		var x := i*.016
		_curved(Vector3(.257,.85-x,.224),Vector3(-.102,.595-x,.343),
				Vector3(.009,-.036,.086),.013,FRINGE,.012)
	_end(_body)
	_body.set_meta(&"_wrap103",_body.get_child(-1))
	# The cuff emerges from the blanket. The hand and spoon share a rigid grip.
	_begin()
	_form([[0,.033,.033,0],[.047,.034,.035,0],[.078,.028,.028,0],[.086,.033,.032,0],
			[.1,.03,.03,0]],FRINGE,.54,22)
	_end(_cuff)
	_begin()
	_form([[-.018,.024,.021,.0],[.004,.028,.022,.0],[.022,.032,.026,.004],
			[.044,.032,.023,.007],[.062,.027,.02,.004],[.074,.016,.014,-.002],
			[.079,.001,.001,-.004]],KNITTING,.11,24)
	_oval(Vector3(.026,.016,.008),Vector3(.016,.03,.017),KNITTING,Vector3(.02,.45,-.58),22)
	_form([[-.02,.032,.029,0.],[-.008,.034,.031,0.],[.001,.032,.029,0.]],BINDING,.23,18)
	_end(_wave)
	_begin()
	var wood := Color(.244,.128,.063,.97)
	var grip := Vector3(0.,0.,.125)
	_form([[-.036,.003,.004,.0],[-.03,.024,.026,.0],[-.019,.032,.034,.002],
			[.001,.032,.037,.0],[.014,.031,.035,-.002],[.022,.026,.029,-.004],
			[.028,.013,.018,-.003],[.029,.001,.001,-.003]],KNITTING,.105,28,grip)
	_oval(grip+Vector3(.025,.006,.003),Vector3(.017,.023,.021),KNITTING,Vector3(.19,.0,-.34),24)
	_oval(grip+Vector3(.016,.022,-.011),Vector3(.015,.016,.024),KNITTING,Vector3(.29,.54,.0),24)
	_rod(Vector3(0,0,.192),Vector3(0,0,.021),.007,wood,.005,11)
	_oval(Vector3.ZERO,Vector3(.017,.007,.027),wood,Vector3.ZERO,24)
	_oval(Vector3(0,.003,0),Vector3(.014,.005,.024),wood.darkened(.45),Vector3.ZERO,20)
	_end(_spoon)
	_begin()
	_oval(Vector3(0,.009,.001),Vector3(.013,.007,.019),Color(.78,.581,.281,.18))
	_end(_food)


func _link(part: Node3D, a: Vector3, b: Vector3, reach: float, effort := .58) -> void:
	var axes := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	part.transform = Transform3D(axes.scaled_local(Vector3(1,a.distance_to(b)/reach,1)),a)
	if part==_forearm:
		Costume.Bend.follow(_upper_sleeve,_forearm,.32,.067,false,_body,-INF,null,Costume.Bend.Fore.Grip.new(.29,_hand.basis.x,_hand.basis.z,effort))


func _wrap_sleeve(shoulder: Vector3, elbow: Vector3, wrist: Vector3) -> void:
	_first += Costume.Bend.folded(_st,_first,shoulder,elbow,wrist,.067,JACKET,_fine)
	var axis := Basis(Quaternion(Vector3.UP,elbow.direction_to(wrist)))
	_form([[-.059,.063,.063,0],[-.052,.073,.072,0],[-.044,.074,.073,0],
			[-.01,.07,.07,0],[.0,.068,.064,0],[.003,.054,.053,0]],SEAM,.42,32,wrist,axis)


func _support(t: float, grip: float, offset := Transform3D.IDENTITY, effort := .58) -> void:
	var wrist := Vector3(-.394,.944+.006*sin(t*2.71),.193)
	var joint := Vector3(-.442,.818,-.013)
	var turn := offset.basis*Basis(Vector3.UP,1.304)
	var contact := BOWL+offset.origin-_body.position-turn*Vector3(-.008,.031,.087)
	# Pass in front of the blanket instead of through it.
	wrist = wrist.lerp(contact,grip)+Vector3(-.065,.012,.094)*sin(grip*PI)
	var shoulder := Costume.Body.socket(Transform3D.IDENTITY,SHOULDER,wrist,.61,1.,_body,-.061)
	var axis := shoulder.direction_to(wrist)
	var span := shoulder.distance_to(wrist)
	var along := (.32*.32-.29*.29+span*span)/(2.*span)
	var hinge := Vector3(-.56,-1.,-.07).slide(axis).normalized()
	var bend := shoulder+axis*along+hinge*sqrt(maxf(0.,.32*.32-along*along))
	joint = joint.lerp(bend,smoothstep(0.,.42,grip))
	joint = Costume.Bend.Tailor.clear_ribs(shoulder,joint,wrist,Transform3D.IDENTITY,.067)
	_link(_upper_sleeve,shoulder,joint,.32)
	_hand.transform = Transform3D(Basis.IDENTITY.slerp(turn,grip),wrist)
	_link(_forearm,joint,wrist,.29,effort)


func _taste(phase: float, sharing := false) -> void:
	var scoop := smoothstep(.01,.32,phase)
	var lift := smoothstep(.33,.54 if sharing else .73,phase)
	var withdraw := smoothstep(.78,1.,phase)
	var table := BOWL-_body.position+Vector3(.013,.06,.007)
	var lips := _little.transform*Vector3(-.007,-.04,-.109)
	var mouth := lips+Vector3(-.018,.001,.013)
	if sharing:
		mouth = Vector3(.211,.972,.643)
	var tip := REST.lerp(table,scoop).lerp(mouth,lift).lerp(REST,withdraw)
	tip.y += .038*sin(PI*lift)
	tip.z += .073*sin(PI*scoop)+.041*sin(PI*lift)+.03*sin(PI*withdraw)
	var idle := Vector3(-.073,.093,.039).normalized()
	var down := Vector3(.085,-.09,.003).normalized()
	var up := Vector3(.095,.015,-.08).normalized()
	if sharing:
		up = Vector3(.45,.24,.86).normalized()
	var dir := idle.slerp(down,scoop).slerp(up,lift).slerp(idle,withdraw)
	var axes := Basis.looking_at(dir,Vector3.UP)
	_spoon.transform = Transform3D(axes*Basis(Vector3.BACK,-.72*(1.-scoop+withdraw)),tip)
	var grip := _spoon.transform*Vector3(0,0,.125)
	_link(_cuff,Vector3(.069,.808,.327),grip,.1)
	var bite := smoothstep(.305,.36,phase)*(1.-smoothstep(.695,.765,phase))
	if sharing:
		bite = smoothstep(.30,.37,phase)*(1.-smoothstep(.78,.97,phase))
	_thread.set_shader_parameter(&"spoon109",.31+.46*lift*(1.-withdraw)+.21*bite)
	_food.visible = bite>.001
	_food.scale = Vector3.ONE*maxf(.001,bite)


func _blink(t: float, cycle: float) -> float:
	return Motion.Blink.sample(t,cycle*1.73,cycle,cycle*.5-.013)


func _drape(t: float, still: bool, departure := .0, roadside := false,
		legs := Vector2.ZERO, sway := Vector2.ZERO) -> void:
	var head := _head.global_transform if is_inside_tree() else _body.transform*_head.transform
	var torso := _body.global_transform if is_inside_tree() else _body.transform
	var neck := head*Vector3(.0,-.139,-.116)
	_coat_spring.advance(t,torso*Vector3(.0,.54,.0),neck,still,.34+.53*departure)
	_shawl.set_shader_parameter(&"flaps85",head.basis.orthonormalized().transposed()*_coat_spring.knot)
	for i in 2:
		var side := float(2*i-1)
		var knot := Vector3(.008,-.109,-.106)
		var tip := Vector3(.069*side,-.26-.031*side,-.115)
		var span := Vector3.RIGHT*.025
		var tie := _ties86[i]
		tie.strip(knot-span*.71,knot+span*.71,tip-span,tip+span,Vector3(0,0,-.006))
		tie.clear_contacts()
		tie.capsule(Vector3(-.09,-.21,-.032),Vector3(.09,-.21,-.032),.082)
		tie.advance(t,head,still,1.47,.032)
		_shawl.set_shader_parameter(&"sash86" if i==0 else &"end86",tie.shift)
	if roadside:
		return
	_dress86.tube(SITTING86,-.065,UPRIGHT86,departure,legs,sway)
	_dress86.clear_contacts()
	for foot in _feet:
		var base := foot.position-_skirt.position
		_dress86.capsule(base+foot.basis*Vector3(.0,.103,.022),
				base+foot.basis*Vector3(.0,.247,.022),.079)
	_dress86.capsule(Vector3(-.64,.403,.153)-_skirt.position,
			Vector3(.64,.403,.153)-_skirt.position,.045)
	_dress86.advance(t,_skirt.global_transform if is_inside_tree() else _skirt.transform,still,.81)
	_wool.set_shader_parameter(&"shell86",_dress86.shift)
	_coat86.tube(QUILT86,-.061)
	_coat86.clear_contacts()
	_coat86.capsule(Vector3(-.061,.45,-.02),Vector3(-.061,.66,-.035),.134)
	_coat86.advance(t,torso,still,.44,.022)
	_jacket.set_shader_parameter(&"shell86",_coat86.shift)
	var frame := _travellers.global_basis if is_inside_tree() else _travellers.basis
	var edge := frame.orthonormalized().transposed()*_coat_spring.hem
	edge.z = clampf(edge.z,-.022,.03)
	_wool.set_shader_parameter(&"edge85",edge*(.32+.54*departure))
	_jacket.set_shader_parameter(&"edge85",torso.basis.orthonormalized().transposed()*_coat_spring.middle*.54)


func _load109(weight: float) -> void:
	var load109:=clampf(weight,.0,1.)
	_jacket.set_shader_parameter(&"carry109",load109)
	_thread.set_shader_parameter(&"carry109",load109)


func pose(t: float, line: int, voice: float, still: bool, holding := false, phase := 0.) -> void:
	_serve_clock = t
	var mother_talking := line in [1,3,5,6]
	var reply := voice if mother_talking else 0.
	# Each movement has its own lead and release. Syllables open the jaw
	# but never drive the whole head up and down.
	var breath := Costume.Body.Air.breathe(_body,t,.43,.32,reply,false,still,Costume.Body.Air.MOTHER)
	var toward_boy := smoothstep(.14,.46,phase)-smoothstep(.68,.98,phase) if line==2 else 0.
	var eyes_to_boy := smoothstep(.055,.142,phase)-smoothstep(.59,.82,phase) if line==2 else 0.
	var show_spoon := smoothstep(.26,.47,phase)-smoothstep(.81,.98,phase) if line==5 else 0.
	var look_spoon := smoothstep(.2,.27,phase)-smoothstep(.76,.88,phase) if line==5 else 0.
	var nod := smoothstep(.07,.2,phase)-smoothstep(.23,.42,phase) if line in [1,5,6] else 0.
	var fear := smoothstep(.08,.49,phase)-smoothstep(.76,.98,phase) if line==3 else 0.
	var watch := (.135-.135*cos(t*.74))*(1.-maxf(toward_boy,show_spoon)) if not still else 0.
	watch += show_spoon
	var recoil := smoothstep(.08,.27,phase)-smoothstep(.31,.67,phase) if line==3 else .0
	_body.position = Vector3(.002*sin(t*1.63)-.012*toward_boy,.004*breath-.006*nod+.012*recoil,
			.008*show_spoon-.018*recoil)
	_load109(.46+.36*fear+.12*float(holding)+.03*breath)
	_support(t,1. if holding else 0.)
	_head.position = Vector3(-.056,1.172+.001*breath,.013)
	_head.rotation = Vector3(-.067-.228*watch-.091*nod-.069*fear,.01+watch*.403+PI-.403*toward_boy,-.069+.022*breath+.077*toward_boy)
	_skin.set_shader_parameter("blink",_blink(t+1.04,4.1))
	_skin.set_shader_parameter("speech",reply)
	Portrait.Acting.Mood.accent(_skin,t,.312+.17*watch+.11*toward_boy-.284*fear)
	Portrait.Acting.react(self,_skin,t,reply,.19*watch,.23+.49*fear,1.21)
	Hair.move_locks(_head,t,still,.7)
	preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,null,Vector3(-.056,1.023,.011),.057,.059,.072)
	var focus := Vector2(.12-1.17*watch-.85*look_spoon+1.97*eyes_to_boy,.57-1.2*watch-1.18*look_spoon-.92*fear)
	_skin.set_shader_parameter("look",focus+Motion.fixation(t,.51)*.65)
	var child_breath := Costume.Body.Air.breathe(_body,t,2.43,.17,voice if line==7 else .0,true,still,Costume.Body.Air.WRAP)
	var seek := smoothstep(.34,.62,phase)-smoothstep(.83,1.,phase) if line in [2,5] else 0.
	_little.position = Vector3(.185-.008*seek,1.042+.003*child_breath,.254+.006*seek)
	_little.basis = Basis(Vector3.UP,-.135-.26*watch-.235*seek)*Basis(Vector3.RIGHT,-.073+.251*watch-.103*toward_boy)
	_little.basis *= Basis(Vector3.BACK,.119+.036*breath)*Basis(Vector3.UP,PI)
	_little.scale = Vector3(.79,.785,.783)
	_eyes.set_shader_parameter("blink",_blink(t+2.09,3.47))
	_eyes.set_shader_parameter("speech",voice if line==7 else 0.)
	Portrait.Acting.Mood.accent(_eyes,t,.61+.23*watch)
	Portrait.Acting.react(self,_eyes,t,voice if line==7 else .0,.24,.31*fear,.17)
	Hair.move_locks(_little,t,still,.7)
	preload("res://src/rendering/throat97.gd").bind_pose(_eyes,_little,null,Vector3(.185,.92,.242),.045,.047,.061,true,&"_dependent104")
	_eyes.set_shader_parameter("look",Vector2(1.36*watch+1.28*toward_boy,.44-1.31*watch-.86*look_spoon))
	_taste(0.)
	if not _wave.visible:
		_drape(t,still)


func serve(holding: float, taste: float, who: String, voice: float, still: bool, sharing: bool,
		offset := Transform3D.IDENTITY, effort := .58) -> void:
	var grip := smoothstep(0.,1.,holding)
	if grip==0. and who.is_empty():
		return
	_support(0.,grip,offset,effort)
	var phase := 0. if still else taste
	var talking := who in ["mother","mother_sad"]
	var sad := who in ["quiet","mother_sad","boy_sad"]
	var eating := smoothstep(.0,.24,phase)*(1.-smoothstep(.85,1.,phase))
	var attention := 0. if still or talking else (.32+eating*.62)*grip
	var reply := voice if not still and talking else 0.
	_head.rotation = Vector3(.03-.37*attention-.16*float(sad)-reply*.033,.38*attention+PI,-.078-.048*attention)
	_skin.set_shader_parameter("speech",reply)
	Portrait.Acting.Mood.accent(_skin,_serve_clock,.036 if sad else .34+.21*eating)
	Portrait.Acting.react(self,_skin,_serve_clock,reply,.0 if sad else .17,.58 if sad else .15,1.21)
	_skin.set_shader_parameter("look",Vector2(-1.26*attention,.12-2.34*attention-1.42*float(sad)))
	var tilt := eating*(1.-.46*smoothstep(.39,.75,phase))
	_little.position += Vector3(-.009,-.019,.035)*eating
	_little.basis = Basis(Vector3.UP,-.171-.28*tilt)*Basis(Vector3.RIGHT,.076+.34*tilt)
	_little.basis *= Basis(Vector3.BACK,.11-.077*eating)*Basis(Vector3.UP,PI)
	_little.scale = Vector3(.79,.785,.783)
	var sip := 0. if sharing else smoothstep(.62,.718,phase)*(1.-smoothstep(.756,.82,phase))
	var speech := voice if who=="girl" and not still else 0.
	_eyes.set_shader_parameter("speech",maxf(speech,sip*.81))
	Portrait.Acting.Mood.accent(_eyes,_serve_clock,.59-.46*eating)
	Portrait.Acting.react(self,_eyes,_serve_clock,speech,.19-.12*eating,.12)
	_eyes.set_shader_parameter("look",Vector2(.36+1.27*tilt,.23-2.85*tilt))
	if sharing and not still:
		var ask := smoothstep(.31,.53,phase)*(1.-smoothstep(.78,1.,phase))
		_little.basis = _little.basis.orthonormalized().slerp(Basis(Vector3.UP,PI+.28)*Basis(Vector3.RIGHT,.095)*Basis(Vector3.BACK,.08),ask)
		_little.scale = Vector3(.79,.785,.783)
		_eyes.set_shader_parameter("look",Vector2(.36+1.27*tilt,.23-2.85*tilt).lerp(Vector2(.18,.67),ask))
	_taste(phase,sharing)


# Travel in local family space. Parameterise by distance so the escort and
# the camera can use exactly the same acceleration on their own tracks.
static func _path(u: float) -> Vector3:
	return FACES+Vector3(.58*smoothstep(0.,.40,u),0.,WALK_LENGTH*u)


static func trail(depart: float) -> Vector3:
	var t := clampf((depart-2.)/9.,0.,1.)
	const A := .047
	var u := t-.5*A
	if t<A:
		u = t*t/(2.*A)
	elif t>1.-A:
		u = 1.-A-(1.-t)*(1.-t)/(2.*A)
	return _path(u/(1.-A))


# A quarter circle from the straight path to the side of the waiting cart.
# Keep the bench fixed in the clearing as the travellers turn.
static func toward_cart(feet: Vector3) -> Transform3D:
	const START := 5.25
	const RADIUS := 2.10
	var turn := maxf(0.,feet.z-FACES.z-START)/RADIUS
	if turn==0.:
		return Transform3D.IDENTITY
	var facing := Basis(Vector3.UP,-turn)
	var stop := Vector3(feet.x-RADIUS*(1.-cos(turn)),0.,FACES.z+START+RADIUS*sin(turn))
	return Transform3D(facing,stop-facing*feet)


static func _contact(i: int, step: float) -> Vector3:
	if step<=0.:
		return BOOTS[i]
	var side := float(i*2-1)
	return _path(minf(1.,step/STEPS))+Vector3(.087*side,.004,0.)


func _step_foot(i: int, stride: float, still: bool) -> void:
	# A boot stays fixed for half a cycle. Only the free foot swings.
	var offset := 1.5 if i==0 else .5
	var start := floorf((stride-offset)*.5)*2.+offset
	var landing := start+1.
	var phase := smoothstep(maxf(0.,start),minf(STEPS,landing),stride) if landing>0. else 1.
	var ankle := _contact(i,start-.5).lerp(_contact(i,landing+.5),phase)
	var lift := sin(PI*phase)*(1.+.23*cos(PI*phase))
	var tip := .18*lift*cos(PI*phase)
	if not still:
		ankle.y += .093*lift
	_feet[i].position = ankle
	_feet[i].rotation.x = 0. if still else tip


func _carry() -> void:
	# Right forearm takes the weight under the girl's knees, not in front
	# of the blanket. The left arm is already built around her back.
	var wrist := Vector3(-.171,.568,.239)
	var shoulder := Costume.Body.socket(Transform3D.IDENTITY,SHOULDER,wrist,.61,1.,_body,-.061)
	var axis := shoulder.direction_to(wrist)
	var span := shoulder.distance_to(wrist)
	var along := (.32*.32-.29*.29+span*span)/(2.*span)
	var pole := Vector3(-.49,-1.,-.14).slide(axis).normalized()
	var joint := shoulder+axis*along+pole*sqrt(maxf(0.,.32*.32-along*along))
	joint = Costume.Bend.Tailor.clear_ribs(shoulder,joint,wrist,Transform3D.IDENTITY,.067)
	_link(_upper_sleeve,shoulder,joint,.32)
	_hand.transform = Transform3D(Basis(Vector3.UP,.97)*Basis(Vector3.RIGHT,.15),wrist)
	_link(_forearm,joint,wrist,.29)


func _goodbye(t: float, depart: float, still: bool) -> void:
	var lift := smoothstep(1.69,2.38,depart)*(1.-smoothstep(3.97,4.69,depart))
	# Two waves. The hand trails the elbow, the second arc is smaller.
	var wave := clampf((depart-2.24)/1.79,0.,1.)
	var arc := .44*sin(TAU*2.*wave)*(.99-.46*wave) if not still else 0.
	var wrist_turn := arc-.078*cos(TAU*2.*wave)*sin(PI*wave) if not still else 0.
	var elbow := Vector3(.069,.808,.327)+Vector3(-.045,.047,.01)*lift
	var arm := Vector3(-.27,.56+.013*sin(2.92*t),.78).normalized()
	var axis := arm.slerp(Vector3(-.56+arc*.36,.84,.19).normalized(),lift)
	var wrist := elbow+axis*.15
	_link(_cuff,elbow,wrist,.1)
	_wave.transform = Transform3D(Basis(Quaternion(Vector3.UP,axis))*Basis(Vector3.BACK,wrist_turn*lift),wrist)


# Applied after the usual live camp poses. A negative time is the quiet
# conversation at the bench. Only the bench survives the final cut.
func farewell(t: float, who: String, voice: float, still: bool, depart: float, hide_family: bool) -> void:
	_body.visible = not hide_family
	_skirt.visible = not hide_family
	for foot in _feet:
		foot.visible = not hide_family
	if hide_family:
		return
	_spoon.hide()
	_wave.show()
	if still:
		t = 0.
		voice = 0.
	var feet := trail(depart)
	_travellers.transform = toward_cart(feet)
	var stride := STEPS*(feet.z-FACES.z)/WALK_LENGTH
	var u := clampf(stride,0.,STEPS)
	var moving := 0. if still else smoothstep(0.,.55,u)*(1.-smoothstep(STEPS-.55,STEPS,u))
	var sway := .029*cos(PI*u)*moving
	var step_height := (.013+.016*cos(TAU*u))*moving
	var rise := smoothstep(.33,1.79,depart)
	var pitch := smoothstep(.0,.63,depart)*(1.-smoothstep(.77,1.79,depart))
	var breath := .004*Costume.Body.Air.breathe(_body,t,.43,.32+.44*moving,voice if who=="mother" else .0,false,still,Costume.Body.Air.MOTHER)
	var offset := feet-FACES
	for i in 2:
		_step_foot(i,u,still)
	var step_depth := Vector2(_feet[0].position.z-feet.z,_feet[1].position.z-feet.z)
	_skirt.position = offset
	_wool.set_shader_parameter("rise",rise)
	_wool.set_shader_parameter("hips",Vector2(sway,step_height))
	_wool.set_shader_parameter("boots",step_depth*rise)
	_wool.set_shader_parameter(&"ankle_a85",_feet[0].position-offset)
	_wool.set_shader_parameter(&"ankle_b85",_feet[1].position-offset)
	_wool.set_shader_parameter(&"toe86",Vector2(_feet[0].basis.y.z,_feet[1].basis.y.z))
	_jacket.set_shader_parameter("rise",rise)
	# Lean from the pelvis before pushing up. All limbs and both heads
	# share this rotation, so the girl's weight stays on the forearms.
	var pivot := Vector3(-.061,.554,-.019)
	# Counterbalance the child at the hip. The upper body follows each
	# transfer of weight with a shorter, delayed counter-rotation.
	var tilt := .232*pitch+.04*moving+.013*sin(TAU*u-.51)*moving
	var turn := .049*sin(PI*u-.22)*moving
	_body.rotation = Vector3(tilt,turn,-.59*sway)
	_body.position = offset+Vector3(sway,.426*rise+step_height+breath,.28*rise+.068*pitch)
	_body.position += pivot-_body.basis*pivot
	_load109(.47+.39*rise+.1*pitch+.075*moving*cos(TAU*u))
	_carry()
	_goodbye(t,depart,still)
	var glance := .42*smoothstep(2.1,2.82,depart)*(1.-smoothstep(3.7,4.49,depart))
	var smile := smoothstep(1.69,2.48,depart)*(1.-smoothstep(4.21,5.25,depart))
	var line_m := voice if who=="mother" else 0.
	var line_g := voice if who=="girl" else 0.
	# Re-entering this scene through a saved departure must not rely
	# on a seated pose having already placed the kerchief anchor.
	_head.position = Vector3(-.056,1.172+.25*breath,.013)
	var steady := .046*sin(PI*u-.35)*moving
	_head.rotation = Vector3(-.064-.15*glance+.092*rise+.18*pitch-.36*step_height,
			PI+.45*glance-steady,-.072+.019*sin(2.28*t)+.35*sway)
	_drape(t,still,rise,false,step_depth*rise,Vector2(sway,step_height))
	_skin.set_shader_parameter("speech",line_m)
	_skin.set_shader_parameter("blink",_blink(t+1.04,4.1))
	Portrait.Acting.react(self,_skin,t,line_m,.13*smile,.44,1.21)
	Hair.move_locks(_head,t,still,.93)
	preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,null,Vector3(-.056,1.023,.011),.057,.059,.072)
	Portrait.Acting.Mood.accent(_skin,t,.14+.145*smile)
	_skin.set_shader_parameter("look",Vector2(.12-2.3*glance,.37-2.8*glance))
	var trailing := sin(PI*u-.79)*moving
	_little.position = Vector3(.185,1.042+.003*Costume.Body.Air.breathe(_body,t,2.43,.17,line_g,true,still,Costume.Body.Air.WRAP),.254)
	_little.basis = Basis(Vector3.UP,-.14+.085*smile+.037*trailing)*Basis(Vector3.RIGHT,-.074+.15*rise-.10*pitch-.021*trailing)
	_little.basis *= Basis(Vector3.BACK,.099+.031*sin(2.28*t))*Basis(Vector3.UP,PI)
	_little.scale = Vector3(.79,.785,.783)
	_eyes.set_shader_parameter("speech",line_g)
	_eyes.set_shader_parameter("blink",_blink(t+2.09,3.47))
	Portrait.Acting.react(self,_eyes,t,line_g,.37*smile,.27,.12)
	Hair.move_locks(_little,t,still,.93)
	preload("res://src/rendering/throat97.gd").bind_pose(_eyes,_little,null,Vector3(.185,.92,.242),.045,.047,.061,true,&"_dependent104")
	Portrait.Acting.Mood.accent(_eyes,t,.47+.31*smile)
	_eyes.set_shader_parameter("look",Vector2(.67-.36*smile,.28+.44*smile))
