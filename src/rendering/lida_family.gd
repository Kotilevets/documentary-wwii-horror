extends Node3D
## Lida and her grandson share the same moving support. Each hand is
## solved in the frame of the little wooden base, even after a camera cut.
const LIDA := Vector3(-.34,.0,-.409)
const BOY := Vector3(.30,.0,-.345)
const Shop := preload("res://src/rendering/lida_repair.gd")
var _lida := Relative.new()
var _boy := Relative.new()


func build(quality: int) -> void:
	_lida.name = "Lida"
	_boy.name = "Grandson"
	add_child(_lida)
	add_child(_boy)
	_lida.position = LIDA
	_boy.position = BOY
	_lida.prepare(quality,true)
	_boy.prepare(quality,false)
	sample(.0,to_global(Vector3(-.012,.76,.165)),.0,.0,.0,.0,.0,true)


func lida_eyes() -> Vector3:
	return _lida.eyes()


func boy_eyes() -> Vector3:
	return _boy.eyes()


## Replace the arm beside the boy with the close-up rig for repair work.
func work_hand(active: bool) -> void:
	_lida._upper[1].visible = not active
	_lida._lower[1].visible = not active
	_lida._hands[1].wrist.visible = not active


func sample(t: float, toy: Vector3, give: float, lida: float, boy: float, look: float, smile: float, still: bool) -> void:
	if still:
		t = .0
	var share := clampf(give,.0,1.)
	var exchange := clampf(look,.0,1.)
	var level := clampf(smile,.0,1.)
	_lida.seat(t,share,exchange,lida,still)
	_boy.seat(t,share,exchange,boy,still)
	_boy.drape(t,still)
	_lida.drape(t,still)
	var gaze := toy+Vector3.UP*.096
	# Both reference points are computed from this frame's neck poses.
	# There is no frame of lag when the two people look up together.
	_lida.attend(t,gaze,_boy.reference(),exchange,level,lida)
	_boy.attend(t,gaze,_lida.reference(),exchange,level,boy)
	var support := Shop.support106(share,still)
	var progress := (Shop.elapsed106(share)-Shop.TOUCH)/Shop.OVERLAP
	var grip := Shop.Transfer.pressures(progress)
	var roll := Basis(Vector3.BACK,-support.w)
	_lida.offer(_lida.to_local(toy),share,roll,grip.x,support.x,still)
	_boy.receive(_boy.to_local(toy),share,roll,grip.y,support.y,still)
	# The near hand takes the toy from Lida first. Only after she
	# withdraws does the boy bring his second hand under the base.
	if share < .866:
		Relative.Hand.pair109(_lida._hands[1],_boy._hands[1])
	else:
		Relative.Hand.pair109(_boy._hands[0],_boy._hands[1])


class Relative extends "res://src/rendering/courier_boy.gd":
	const Hand := preload("res://src/player/hand_rig.gd")
	const UPWARD := Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.FORWARD)
	const OFFER := Vector3(-.085,-.016,-.024)
	const SUPPORT := Vector3(.055,.006,-.055)
	const PLUM := Color(.244,.061,.084,.26)
	const RIB := Color(.149,.036,.055,.35)
	const MAUVE := Color(.362,.111,.125,.36)
	const SILK := Color(.762,.593,.405,.48)
	const LINEN := Color(.498,.327,.205,.48)
	const SKIN := Color(.378,.207,.133,.05)
	const TEAL := Color(.044,.211,.255,.53)
	const TRIM := Color(.019,.091,.132,.38)
	const OCHRE := Color(.641,.265,.051,.48)
	const MILK := Color(.84,.715,.486,.46)
	const TROUSER := Color(.044,.073,.093,.48)
	const SKIRT85 := Color(.044,.073,.093,.445)
	const BOOT_LEATHER := Color(.058,.034,.02,.47)
	const CHAIR := Color(.177,.066,.023,.68)
	const BACK := Color(.274,.116,.04,.68)
	const GILT := Color(.592,.326,.081,.95)
	const KNITTED := """
shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/costume83.gdshaderinc"
#include "res://src/rendering/shaders/stage_shoulder102.gdshaderinc"
#include "res://src/rendering/shaders/stage_contact103.gdshaderinc"
varying float weave_cover103;
#include "res://src/rendering/shaders/stage_fabric86.gdshaderinc"
varying vec3 p;
instance uniform vec4 skirt85;
instance uniform vec3 waist86;
void vertex(){
	p=VERTEX*1000.;
	clavicle102(VERTEX,NORMAL);
	if(skirt85.w>.0 && ((COLOR.a>.434 && COLOR.a<.454) || (COLOR.a>.37 && COLOR.a<.39))){
		float loose85=1.-smoothstep(.20*skirt85.w,.50*skirt85.w,VERTEX.y);
		bool seated86=skirt85.w<1.5;
		float v86=seated86?(.629-VERTEX.y)/.413:(.953-VERTEX.y)/.607;
		float center86=seated86?mix(.343,.013,smoothstep(.42,.64,VERTEX.y)):.009;
		VERTEX+=skirt86(atan(VERTEX.x,VERTEX.z-center86),v86)+loose85*.12*skirt85.xyz;
		if(seated86){
			VERTEX+=contact86(VERTEX,vec3(-.081,.072,.334),vec3(-.081,.509,.354),.072);
			VERTEX+=contact86(VERTEX,vec3(.081,.072,.334),vec3(.081,.509,.354),.072);
		}
	}else if(waist86.y>.0 && VERTEX.y<waist86.x){
		float v86=(waist86.x-VERTEX.y)/waist86.y;
		vec3 shift86=skirt86(atan(VERTEX.x,VERTEX.z),v86);
		VERTEX+=vec3(.0,.113,.076)*smoothstep(-.068,.099,VERTEX.z)*v86*v86*waist86.z+shift86;
	}
	weave_cover103=stage_contact103(VERTEX,NORMAL);
}
void fragment(){
	NORMAL=cloth_normal86(VERTEX,NORMAL,.41*step(.01,skirt85.w+waist86.y));
	float zone=COLOR.a;
	vec3 c=COLOR.rgb;
	float g=fract(52.982*fract(dot(floor(p*1.084),vec3(.06711,.00583,.12615))))-.5;
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.);
	float x=p.x+p.z*.48;
	float y=p.y;
	// A stripe follows the knit across the bend, independent of the
	// changing elbow frame. Props and waist panels have no rib contact.
	if(rib_side103.w>.0 && UV2.y>.0) {
		x=UV2.x;
		y=UV2.y;
	}
	float soft=1.-smoothstep(1.6,4.7,fwidth(x)+fwidth(y));
	ROUGHNESS=.79;
	SPECULAR=.245;
	if(zone>.92){
		METALLIC=.64;
		ROUGHNESS=.325;
	}else if(zone>.78){
		float hair=UV.x+.22*sin(UV.y*26.+UV.x*.34);
		c*=1.+.117*sin(4.41*hair)+.08*sin(10.73*hair)+.14*g;
		ROUGHNESS=.48;
		SPECULAR=.37;
	}else if(zone>.61){
		float d=p.z*.29+p.x+sin(.032*y+.61*sin(.04*p.z));
		c*=.97+.19*g+.154*sin(d*.73)+.059*cos(1.679*d);
		ROUGHNESS=.55;
	}else if(zone>.5){
		float u=y+1.6*sin(.047*x+.008*y);
		float broad=abs(fract(u/39.+.5)-.5);
		c=mix(c,vec3(.637,.567,.393),.91*(1.-smoothstep(.06,.099,broad)));
		c*=1.-.311*(1.-smoothstep(.027,.057,abs(broad-.153)));
		c*=1.+.024*sin(y*2.6)*soft+.143*g+.139*edge;
	}else if(zone>.4){
		c*=1.+.06*sin(y*2.4)*cos(x*1.8)*soft+.144*g+.15*edge;
	}else if(zone>.19){
		// Adjacent columns of interlocking stitches. A separate narrow
		// rib runs down the placket, cuffs and hem of the cardigan.
		float needle=x+1.4*sin(y*.133+x*.012)+1.55*sin(x*.172);
		float course=.97*y+3.*sin(x*.071);
		float wale=cos(needle*1.38);
		float yarn=cos(course*1.69+.99*wale);
		float ribs=.113*cos(x*2.27+y*.048)+.053*sin(.592*x);
		float weave=zone>.33?ribs:.116*yarn-.059*wale+.035*sin(needle*3.1+course);
		c*=1.+weave*soft+.248*g*thread_visibility(p)+.33*edge;
		ROUGHNESS=.922;
	}else{
		c*=.982+.069*g;
		ROUGHNESS=.676;
	}
	if(abs(zone-.05)<.004 || abs(zone-.066)<.004){
		float adult96=1.-step(.058,zone);
		vec3 throat96=c*mix(vec3(1.05,1.,1.02),vec3(1.06,.955,1.09),adult96);
		c=collar_skin96(throat96,atan(p.x,p.z-22.),mix(437.,580.,adult96)-p.y,mix(.07,.66,adult96));
		SPECULAR=.165;
	}
	ALBEDO=costume_panel(c,p,UV2,VERTEX,NORMAL);
	AO=visibility103(weave_cover103,VERTEX);
	AO_LIGHT_AFFECT=.63;
}
"""
	const FAMILY_FACE := """
shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/portrait_detail.gdshaderinc"
#include "res://src/rendering/shaders/juvenile100.gdshaderinc"
uniform float blink;
uniform float speech;
uniform float smile;
uniform float adult;
uniform vec2 glance;
varying vec3 p;
varying float gap;
float soft(float v){return exp(-v*v);}
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex(){
	p=VERTEX*1000.;
	stage_lid100(VERTEX,UV,UV2,blink,glance,.071*max(0.,smile));
	vec3 blinkPose100=VERTEX*1000.;
	float x=abs(blinkPose100.x), y=blinkPose100.y;
	float front=smoothstep(42.,82.,-blinkPose100.z);
	float u=blinkPose100.x/32.7;
	gap=y+42.+1.1*u+mix(1.95,2.26,adult)*u*u;
	float lips=front*(1.-smoothstep(22.,44.,x))*soft(gap*.057);
	float chin=front*(1.-smoothstep(-88.,-57.,y));
	float jaw=max(chin,lips*(1.-smoothstep(-1.,1.,gap)));
	float cheek=front*soft(.033*(y+6.))*smoothstep(14.,42.,x);
	float nose=front*soft(.034*(y+7.))*(1.-smoothstep(9.,23.,x));
	float eyelid=1.-smoothstep(4.,22.,abs(y-26.));
	float brow=soft((y-45.)*.087)*front*(1.-smoothstep(33.,71.,x));
	if(adult>.5){
		VERTEX.x*=.934-.129*(1.-smoothstep(-96.,-24.,y))+.019*cheek;
		VERTEX.z*=.966;
		VERTEX.z+=.004*nose-.0014*cheek;
		VERTEX.y*=.936+.062*smoothstep(35.,109.,y);
		VERTEX.y+=.000192*(y-26.)*eyelid*front;
	}else{
		VERTEX=juvenile100(blinkPose100,.42);
	}
	vec3 arch89=VERTEX;
	VERTEX.y+=.0038*brow*(.41+.36*smile+speech);
	VERTEX.y-=.0103*speech*jaw;
	VERTEX.z+=.0019*speech*jaw;
	VERTEX.y+=.00085*lips*smoothstep(3.,34.,x);
	VERTEX.x*=1.-lips*.075*speech;
	family_features(VERTEX,NORMAL,blinkPose100,1.-adult);
	if(COLOR.b<.16){
		VERTEX=arch89+dental_pose89(blinkPose100,COLOR.b,speech,excursion90,NORMAL);
	}else{
		speaking_pose(VERTEX,NORMAL,blinkPose100,speech,blink,glance);
	}
	cover103=COLOR.b>.20 && COLOR.b<.32 ? neck_contact103(VERTEX,collar_frame97,open_collar97) : 0.;
}
float spots(vec2 cell){
	vec2 id=floor(cell);
	float n=fract(52.982*fract(dot(id,vec2(.06711,.00583))));
	vec2 h=.19+.62*fract(vec2(12.23,21.73)*n);
	float freckle=length(fract(cell)-h);
	return (1.-smoothstep(.072,.253,freckle))*smoothstep(.32,.79,n);
}
void fragment(){
	EMISSION=vec3(0.);
	float x=abs(p.x),y=p.y;
	float front=smoothstep(37.,83.,-p.z);
	float grain=fract(52.982*fract(dot(floor(p*1.72),vec3(.06711,.00583,.12615))))-.5;
	float relief=COLOR.r-COLOR.g;
	vec3 tone=mix(vec3(.598,.341,.196),vec3(.548,.302,.211),adult);
	float jaw=1.-smoothstep(-65.,-21.,y);
	vec3 skin=tone*(.969+mix(.55,.65,adult)*relief+.089*grain+.091*jaw);
	float cheek=front*soft((y+6.)*.047)*(.177+.81*smoothstep(16.,44.,x));
	float tired=soft((x-38.)*.043)*soft((y-12.)*.116);
	float freckle=spots((p.xy+vec2(.139*p.z,.0))*.173);
	float across=soft((y+7.)*.063)*front*(1.-smoothstep(52.,72.,x));
	skin*=1.-freckle*across*mix(.697,.089,adult);
	skin*=mix(vec3(1.),vec3(1.092,.718,.682),cheek)*(.997-.177*adult*front*tired);
	float line=y-64.-.97*sin(.11*p.x)-.0018*x*x;
	float temple=x-57.;
	float fan=.0;
	for(int i=-1;i<=1;i++){
		fan+=soft((y-25.-(.216*float(i)-.192)*(temple+4.)+.006*temple*temple)*.94);
	}
	float shade=(soft(line*.857)+.754*soft((line-7.5)*.81))*soft(x*.018)*.174;
	shade+=fan*.22*soft((temple-9.)*.097);
	shade+=soft((y-12.-.013*(x-39.)*(x-39.))*.639)*soft((x-38.)*.052)*.205;
	skin*=1.-front*shade*adult;
	float mouth=front*(1.-smoothstep(23.,32.,x));
	skin*=mix(vec3(1.),vec3(.868,.492,.503),mouth*soft(.191*gap));
	float opening=mouth*(1.-smoothstep(.63,1.6,abs(gap)));
	skin=mix(skin,vec3(.047,.012,.008),opening*(.411+.57*smoothstep(.0,.158,speech)));
	ROUGHNESS=.69;
	SPECULAR=.277;
	if(COLOR.b>.65){
		vec2 q=vec2(1.,mix(1.47,1.16,adult))*UV*1000.-glance;
		float r=length(q);
		vec3 hue=mix(vec3(.09,.195,.162),vec3(.138,.081,.039),adult);
		vec3 iris=mix(vec3(.006,.008,.009),hue,smoothstep(3.21,3.98,r)*(1.-smoothstep(5.41,6.51,r)));
		skin=mix(iris,vec3(.448,.384,.319),smoothstep(6.31,7.079,r))*(.952-.043*q.y);
		float spot=1.-smoothstep(.48,1.49,length(q-vec2(1.98,1.51)));
		spot+=.3*(1.-smoothstep(.18,.654,length(q+vec2(2.46,1.57))));
		EMISSION=vec3(.894,.949,1.)*spot;
		ROUGHNESS=.267;
	}else if(COLOR.b>.39){
		float temple_fade=adult*(1.-smoothstep(.037,.081,-p.z*.001));
		skin=mix(vec3(.123,.057,.024),vec3(.122,.091,.073),adult);
		skin=mix(skin,vec3(.473,.437,.384),temple_fade);
		skin*=.931+.647*grain+.134*cos(p.x*1.73+.461*y);
	}
	vec3 anchor87=p;
	vec2 sight87=(VIEW * (mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
	skin=portrait_tone(skin,p,UV*1000.,COLOR.b,gap,speech,blink,glance,EMISSION,sight87);
	if(COLOR.b>.65) EMISSION=corneal90(UV*1000.,glance,blink,COLOR.b,mat3(MODEL_MATRIX),mat3(INV_VIEW_MATRIX)*VIEW);
	float finish87=ROUGHNESS;
	float shine87=.19;
	surface87(anchor87.xy,smoothstep(47.,87.,-anchor87.z),COLOR.b,VERTEX,VIEW,NORMAL,finish87,shine87);
	head_finish91(anchor87,COLOR.b,step(.49,UV.x),vec3(-1.),VERTEX,skin,NORMAL,finish87,shine87);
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
	ALBEDO=max(vec3(.004),skin);
}
"""
	var _adult := false
	var _hands: Array[Hand] = []
	var _hand_size := .81
	var _length := .215
	var _fore := .186
	var _seat_height := .511
	var _waist := .631
	var _at_table := true
	var _skirt85: MeshInstance3D
	var _lap86 := Fabric86.new()
	var _hem86: ShaderMaterial
	const SEAT86 := [Vector4(.629,.164,.141,.013),Vector4(.546,.172,.254,.16),
			Vector4(.464,.187,.244,.201),Vector4(.381,.159,.101,.34),
			Vector4(.299,.157,.096,.342),Vector4(.216,.149,.094,.343)]
	const STAND86 := [Vector4(.953,.123,.082,0),Vector4(.832,.184,.134,.002),
			Vector4(.71,.194,.141,.008),Vector4(.589,.201,.146,.01),
			Vector4(.467,.209,.152,.01),Vector4(.346,.222,.154,.012)]
	const KNIT86 := [Vector4(.206,.183,.143,.012),Vector4(.15,.17,.13,.005),
			Vector4(.094,.166,.124,.002),Vector4(.038,.17,.123,.001),
			Vector4(-.018,.176,.126,.0),Vector4(-.074,.187,.134,.0)]
	const SHIRT86 := [Vector4(.146,.116,.094,.008),Vector4(.11,.117,.096,.006),
			Vector4(.073,.118,.098,.005),Vector4(.036,.119,.099,.003),
			Vector4(-.001,.12,.096,.001),Vector4(-.037,.122,.092,0)]

	func drape(t: float, still: bool) -> void:
		_coat86.tube(KNIT86 if _adult else SHIRT86)
		if _adult and _at_table:
			for j in range(1,Fabric86.ROWS):
				var drop := float(j)/(Fabric86.ROWS-1)
				for i in Fabric86.AROUND:
					var k := j*Fabric86.AROUND+i
					var front := smoothstep(-.068,.099,_coat86.rest[k].z)
					_coat86.rest[k] += Vector3(.0,.113,.076)*front*drop*drop
		_coat86.clear_contacts()
		_coat86.capsule(Vector3(0,-.048,0),Vector3(0,.122,0),.122 if _adult else .092)
		_coat86.advance(t,_body.global_transform,still,.56,.019)
		_thread.set_shader_parameter(&"shell86",_coat86.shift)
		if not _adult or not _skirt85:
			return
		if not _hem86:
			_hem86 = ShaderMaterial.new()
			_hem86.shader = _thread.shader
			_skirt85.material_override = _hem86
		_lap86.tube(SEAT86 if _at_table else STAND86)
		_lap86.clear_contacts()
		for s: float in [-1.,1.]:
			if _at_table:
				_lap86.capsule(Vector3(s*.081,.072,.334),Vector3(s*.081,.509,.354),.073)
			else:
				_lap86.capsule(Vector3(s*.096,.163,s*.035),Vector3(s*.096,.494,s*.035),.066)
		_lap86.advance(t,Transform3D(global_basis,_body.global_position),still,
				.21 if _at_table else .86,.021 if _at_table else .046)
		_hem86.set_shader_parameter(&"shell86",_lap86.shift)
		var axes := global_basis.orthonormalized().transposed()
		_coat_spring.advance(t,_body.global_position,_head.global_position,still,.22 if _at_table else .87)
		var drift := axes*_coat_spring.hem*(.37 if _at_table else .78)
		_skirt85.set_instance_shader_parameter(&"skirt85",Vector4(drift.x,drift.y,drift.z,1. if _at_table else 1.71))

	func prepare(quality: int, adult: bool, seated := true) -> void:
		_fine = quality>0
		_adult = adult
		_at_table = seated
		if adult:
			_hand_size = 1.058
			_seat_height = .433
			_waist = .637
			_length = .29
			_fore = .253
		_skin.shader = Shader.new()
		_skin.shader.code = FAMILY_FACE
		Portrait.bind_skin(_skin, Portrait.Cast.ELDER if adult else Portrait.Cast.BOY,
				"lida" if adult else "grandson")
		Portrait.Cornea.track(_head,_skin)
		_skin.set_shader_parameter(Portrait.Acting.TRAVEL,8.1)
		_skin.set_shader_parameter(&"adult",float(adult))
		_thread.shader = Shader.new()
		_thread.shader.code = KNITTED
		add_child(_head)
		add_child(_body)
		_head.name = "Portrait"
		_body.name = "Cardigan" if _adult else "StripedShirt"
		_features()
		if _at_table:
			_chair()
			_seated()
		if _adult:
			_cardigan()
		else:
			_sailor()
		for i in 2:
			var upper := Node3D.new()
			var lower := Node3D.new()
			add_child(upper)
			add_child(lower)
			_upper.append(upper)
			_lower.append(lower)
			_sleeve_pair(upper,lower)
			var hand := Hand.new()
			hand.mount(self,null if i==0 else _hands[0])
			hand.sleeve.hide()
			hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			hand.tint_skin(Color("c99072") if adult else Color("daa17a"),.86 if adult else .12,.07)
			_hands.append(hand)



	func _features() -> void:
		var skull := MeshInstance3D.new()
		var profile: Array = Shape.SECTIONS.Head.duplicate(true)
		profile[0] = [-.154,.053,.056,.012]
		profile[1] = [-.114,.044,.056,.008]
		skull.mesh = Portrait.make(profile,0 if _adult else 3)
		skull.material_override = _skin
		_head.add_child(skull)
		var shade := Color(.246,.219,.184) if _adult else Color(.135,.057,.024)
		Hair.new().stage(_head,Hair.Style.SILVER if _adult else Hair.Style.BOY,shade,_fine)
		if _adult:
			_begin()
			for s: float in [-1,1]:
				_oval(Vector3(s*.098,-.029,-.011),Vector3(.005,.007,.005),GILT)
				_oval(Vector3(s*.098,-.038,-.012),Vector3(.006,.008,.006),MILK)
			_end(_head)

	func _chair() -> void:
		_begin()
		var h := _seat_height
		var width := .168 if _adult else .141
		_oval(Vector3(.0,h-.024,.0),Vector3(width+.064,.035,.211),BACK,Vector3.ZERO,40)
		for s: float in [-1,1]:
			for z: float in [-1,1]:
				var foot := Vector3(s*(width+.02),0,z*.165)
				var top := Vector3(s*.83*width,h-.025,z*.131)
				_rod(foot,top,.019,CHAIR,.027,16)
				_oval(foot+Vector3.UP*.021,Vector3(.021,.022,.021),CHAIR)
			_rod(Vector3(s*.925*width,.205,-.149),Vector3(s*.925*width,.205,.149),.015,CHAIR)
			_rod(Vector3(-width,.202,s*.149),Vector3(width,.202,s*.149),.013,CHAIR)
			_rod(Vector3(s*width*.83,h-.034,-.131),Vector3(s*width,h+.42,-.19),.021,CHAIR,.024)
			_rod(Vector3(s*width*.42,h,-.14),Vector3(s*width*.5,h+.401,-.19),.012,CHAIR)
		_curved(Vector3(-width,h+.39,-.192),Vector3(width,h+.39,-.192),Vector3(0,.02,-.018),.039,BACK,.039)
		_end(self)

	func _seated() -> void:
		_begin()
		var h := _seat_height
		var k := .081 if _adult else .058
		var z := .354 if _adult else .267
		_form([[h-.008,k*1.7,k*1.21,.021],[h+.024,k*2.31,k*1.69,.035],
				[h+k,k*2.27,k*1.79,.038],[h+2.32*k,k*2.14,k*1.42,.02]],TROUSER,.28,32)
		if _adult:
			# One draped contour over both knees, returning to the waistband.
			_form([[.216,.149,.094,.343],[.23,.154,.095,.343],[.362,.159,.098,.342],
					[.425,.159,.111,.332],[.442,.17,.163,.279],[.465,.187,.246,.197],
					[.495,.188,.264,.17],[.529,.177,.263,.166],[.563,.167,.243,.153],
					[.582,.164,.219,.136],[.598,.158,.172,.074],[.629,.164,.141,.013]],
					SKIRT85,.84,52)
		for s: float in [-1,1]:
			var knee := Vector3(s*k,h+k,z)
			var heel := Vector3(s*k,.072 if _adult else .226,z-.02)
			if not _adult:
				_form([[.0,.058,.068,.0],[.109,.061,.064,-.003],[.192,.053,.058,-.004],
						[.248,.052,.054,.001],[.271,.052,.053,.001],[.303,.042,.044,.002],
						[.321,.017,.024,.002],[.326,.002,.003,.003]],TROUSER,.56,24,
						Vector3(k*s,h+k,.0),Basis(Vector3.RIGHT,PI*.5))
			var length := heel.distance_to(knee)
			_form([[.0,k*.53,k*.6,0],[length*.23,k*.55,k*.58,-.005],
					[length*.46,k*.65,k*.72,-.008],[length*.68,k*.77,k*.85,-.006],
					[length*.81,k*.77,k*.77,0],[length*.98,k*.79,k*.81,0]],
					TROUSER,.26,24,heel,Basis(Quaternion(Vector3.UP,heel.direction_to(knee))))
			_form([[-k*.82,k*.63,k*1.48,k*.67],[-k*.69,k*.67,k*1.56,k*.69],
					[-k*.59,k*.68,k*1.54,k*.68],[-k*.39,k*.67,k*1.49,k*.65],
					[-k*.19,k*.64,k*1.38,k*.56],[k*.014,k*.57,k*1.097,k*.32],
					[k*.24,k*.56,k*.84,k*.17],[k*.51,k*.59,k*.66,.0]],
					BOOT_LEATHER,0.,28,heel,Basis(Vector3.UP,s*.122))
		_end(self)
		_skirt85 = get_child(-1) as MeshInstance3D

	func _cardigan() -> void:
		_begin()
		_form([[.377,.079,.077,0],[.44,.061,.065,-.003],[.463,.054,.058,.005],
			[.458,.032,.037,.016],[.472,.019,.021,.022]],SKIN,.0,48)
		_form([[-.074,.187,.134,.0],[.0,.172,.123,.0],[.124,.164,.125,.003],[.206,.183,.143,.012],[.269,.189,.148,.014],[.339,.185,.126,.012],[.384,.202,.104,.0],[.406,.185,.097,.0],[.422,.144,.09,.0],[.439,.092,.081,.0],[.444,.063,.067,.0]],PLUM,.65,68)
		_form([[.139,.007,.018,.113],[.221,.048,.045,.12],[.271,.066,.05,.118],[.342,.078,.057,.086],[.396,.084,.063,.046],[.433,.076,.073,.012],[.45,.063,.068,.0],[.46,.062,.066,.0],[.46,.05,.05,.0]],SILK,.23,44)
		for s: float in [-1.,1.]:
			var neck := Vector3(s*.067,.438,.032)
			var chest := Vector3(s*.084,.328,.124)
			_curved(neck,chest,Vector3(s*.019,.0,.014),.018,MAUVE,.014)
			_curved(chest,Vector3(0,.112,.132),Vector3(.004*s,.0,.036),.014,MAUVE,.014)
			var collar := Color(.893,.759,.523,.48)
			_form([[-.061,.001,.001,.0],[-.056,.011,.003,.001],[-.034,.03,.008,.0],[-.004,.037,.009,.0],[.036,.036,.009,-.005],[.061,.024,.006,-.013],[.065,.001,.001,-.017]],collar,.06,26,Vector3(.042*s,.407,.115),Basis.from_euler(Vector3(-.847,.29*s,.248*s)))
		_rod(Vector3(0,-.068,.133),Vector3(0,.122,.132),.017,MAUVE)
		for i in 4:
			_oval(Vector3(.0,-.046+i*.063,.151),Vector3(.010,.010,.004),RIB)
		for i in 3:
			_oval(Vector3(0,.224+.045*i,.164-.013*maxi(0,i-1)),Vector3(.006,.006,.003),LINEN)
		_oval(Vector3(0,.394,.130),Vector3(.019,.016,.006),GILT)
		_oval(Vector3(0,.394,.135),Vector3(.014,.012,.005),Color(.027,.195,.19,.68))
		_end(_body)
		(_body.get_child(-1) as MeshInstance3D).set_instance_shader_parameter(&"waist86",Vector3(.206,.28,float(_at_table)))

	func _sailor() -> void:
		_begin()
		_form([[.27,.065,.056,0],[.329,.034,.036,.0],[.36,.022,.024,.012],
			[.39,.014,.017,.018],[.452,.009,.012,.02]],Color(SKIN,.066),.0,40)
		# The top of the sleeve tucks below the slope of the shoulder,
		# with the narrow neckband sitting above both deltoids.
		_form([[-.037,.122,.092,.0],[.04,.119,.099,.003],[.146,.116,.094,.008],
			[.221,.124,.088,.006],[.267,.138,.081,.003],[.286,.141,.078,.002],
			[.304,.123,.074,.0],[.316,.088,.067,.0],[.324,.056,.055,.0]],TEAL,.44,48)
		_form([[.311,.079,.077,.0],[.323,.068,.069,.0],[.332,.053,.054,.0]],TRIM)
		_form([[.322,.069,.07,.0],[.327,.063,.065,.0]],OCHRE)
		var pin := Vector3(.061,.184,.088)
		_oval(pin,Vector3(.034,.034,.006),TRIM,Vector3(.0,.48,.0),26)
		_rod(pin+Vector3(.0,-.015,.009),pin+Vector3(.0,.022,.009),.0014,MILK)
		for i in 10:
			var p := pin+Vector3(.0,.016-i*.0024,.01)
			_rod(p,p+Vector3(-.0021*(1+i),0,.004),.0016,MILK)
			_rod(p,p+Vector3(.00126*(1+i),0,-.004),.0016,OCHRE)
		_oval(pin+Vector3(.0,-.014,.009),Vector3(.021,.005,.003),OCHRE,Vector3(.0,.48,.0))
		_end(_body)
		(_body.get_child(-1) as MeshInstance3D).set_instance_shader_parameter(&"waist86",Vector3(.146,.183,0))

	func _sleeve_pair(upper: Node3D, lower: Node3D) -> void:
		var r := .066 if _adult else .047
		var c := PLUM if _adult else TEAL
		var trim := RIB if _adult else TRIM
		var h := _length
		_begin()
		_form([[-r,.005,.005,0],[-r*.94,.34*r,.34*r,0],[-r*.79,.614*r,.614*r,0],[-r*.56,.829*r,.829*r,0],[-r*.29,.954*r,.954*r,0],[0,r,r,0],[h*.29,r*1.06,r,0],[h*.57,r*.982,r*.94,0],[h*.88,r*.825,r*.86,0],[h,r*.81,r*.81,0]],c,.264,36)
		_form([[h-r*.21,r*.79,r*.78,.0],[h,r*.821,r*.82,.0],[h+r*.31,r*.744,r*.77,.002],
				[h+r*.69,r*.441,r*.54,.003],[h+r*.79,r*.06,r*.08,.002]],c,0.,28)
		_end(upper)
		h = _fore
		_begin()
		_form([[0,r*.81,r*.81,0],[.039,r*.885,r*.86,0],[h*.69,r*.688,r*.701,0],[h*.81,r*.72,r*.703,0],[h*.87,r*.54,r*.52,0]],c,.48,32)
		# Fold the outer ribbing back into the lining around the palm.
		# The hidden wrist bulge overlaps the rotating hand at full tilt.
		_form([[h*.794,r*.725,r*.712,0],[h*.816,r*.757,r*.738,0],
				[h*.944,r*.608,r*.61,0],[h-.004,r*.583,r*.549,0],
				[h,r*.545,r*.51,0],[h+.001,r*.473,r*.41,0],
				[h-.004,r*.404,r*.339,0],[h-.014,r*.403,r*.327,0]],trim,.19,36)
		_form([[h-.018,r*.357,r*.317,0],[h-.004,r*.414,r*.34,0],
				[h+.004,r*.391,r*.31,0],[h+.012,r*.229,r*.173,0],[h+.014,.002,.002,0]],SKIN,.0,32)
		_form([[h*.872,r*.705,r*.697,0],[h*.899,r*.677,r*.673,0]],MAUVE if _adult else OCHRE,.05,30)
		_end(lower)


	func seat(t: float, share: float, exchange: float, speech := .0, still := false) -> void:
		var passing := smoothstep(.0,.215,share)*(1.-smoothstep(.735,1.,share))
		var taking := smoothstep(.404,.685,share)*(1.-smoothstep(.79,1.,share))
		var impulse := passing if _adult else taking
		var side := 1. if _adult else -1.
		var breath := Costume.Body.Air.breathe(_body,t,1.22 if _adult else .534,.19+.27*impulse,
				speech,not _adult,still,Costume.Body.Air.ADULT if _adult else Costume.Body.Air.CHILD)
		var lean := (.136 if _adult else .148)+.055*impulse+.009*breath-.063*exchange
		var turn := .061+.159*exchange+.037*impulse
		_body.position = Vector3(side*.016*impulse,_waist+.002*breath,.019 if _adult else .012)
		_body.basis = Basis(Vector3.UP,side*turn)*Basis(Vector3.RIGHT,lean)*Basis(Vector3.BACK,-side*impulse*.058)
		_head.position = _body.transform*Vector3(.0,.58 if _adult else .437,.043)

	func reference() -> Vector3:
		return to_global(_head.position+Vector3(.0,.018,.036))

	func eyes() -> Vector3:
		return _head.to_global(Vector3(0,.024 if _adult else .01,-.092))

	func attend(t: float, gaze: Vector3, other: Vector3, exchange: float, level: float, speech: float) -> void:
		# The boy looks up first. Route the eyes and neck independently,
		# keeping the two reference points in the very same frame.
		var shared := exchange*(1.-exchange)
		var head_turn := exchange+(-.34 if _adult else .35)*shared
		var eye_turn := exchange+(-.11 if _adult else .77)*shared
		var v := to_local(gaze.lerp(other,head_turn))-_head.position
		var sight := to_local(gaze.lerp(other,eye_turn))-_head.position
		_skin.set_shader_parameter(&"vergence95",Portrait.Acting.Gaze.vergence(sight.length()))
		var azimuth := atan2(v.x,v.z)
		var depression := atan2(-v.y,Vector2(v.x,v.z).length())
		var phase := t*(1.008 if _adult else 1.292)+(.0 if _adult else 1.958)
		var shift := sin(phase*1.721)
		var yaw := clampf(azimuth*(.754+.044*exchange),-1.159,1.159)+.016*shift
		var pitch := depression*.746+.008*sin(phase*2.31)+.056*shared
		var roll := ((.025 if _adult else -.027)+.022*sin(phase))*(1.+exchange)
		var size := Vector3(.884,.927,.912) if _adult else Vector3(.848,.847,.855)
		_head.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)*Basis(Vector3.UP,PI)*Basis.from_scale(size)
		var lid := Motion.Blink.sample(t,1.24,4.13,.91) if _adult else Motion.Blink.sample(t,.47,3.22,2.38)
		var focus := atan2(sight.x,sight.z)
		var down := atan2(-sight.y,Vector2(sight.x,sight.z).length())
		var glance := Vector2(-8.04*(focus-yaw),-10.87*(down-pitch))
		glance += Motion.fixation(phase,1.31 if _adult else 2.71)*.81
		glance = glance.limit_length(3.28)
		_skin.set_shader_parameter(&"glance",glance)
		_skin.set_shader_parameter(&"blink",lid)
		_skin.set_shader_parameter(&"speech",clampf(speech,0.,1.))
		Portrait.Acting.react(self,_skin,t,speech,.37*level,.12*exchange,1.24 if _adult else .47)
		Hair.move_locks(_head,t)
		preload("res://src/rendering/throat97.gd").bind_pose(_skin,_head,_body,Vector3(.0,.424,.012) if _adult else Vector3(.0,.302,.008),.053 if _adult else .043,.055 if _adult else .047,.083 if _adult else .066)
		Portrait.Acting.Mood.accent(_skin,t,clampf((.175 if _adult else .105)+.71*level+.134*exchange+.025*shift,.0,1.))

	func _limb(part: Node3D, a: Vector3, b: Vector3, span: float) -> void:
		var axes := Basis(Quaternion(Vector3.DOWN,a.direction_to(b)))*Basis(Vector3.LEFT,Vector3.DOWN,Vector3.BACK)
		axes.y *= a.distance_to(b)/span
		part.transform = Transform3D(axes,a)

	func _reach(i: int, wrist: Vector3, tilt: Basis, bend: Vector4, thumb: float, fan: float,
			toy105 := Vector3.INF, load105 := .0, roll106 := Basis.IDENTITY) -> void:
		var s := -1. if i==0 else 1.
		var hand := _hands[i]
		var mirror := Vector3(-s,1.,1.)*_hand_size
		hand.wrist.transform = Transform3D(tilt*Basis.from_scale(mirror),wrist)
		hand.pose(bend,thumb,fan)
		if _at_table and wrist.y<.829:
			hand.touch_surface(hand.wrist.transform.affine_inverse()*Vector3(.0,.761,.0),
					hand.wrist.basis.inverse()*Vector3.UP,.76*(1.-smoothstep(.802,.829,wrist.y)))
		var rest := Vector3(s*.174,.359,.023) if _adult else Vector3(s*.117,.256,.014)
		var start := Costume.Body.socket(_body.transform,rest,wrist,_length+_fore,1.,_body)
		var axis := start.direction_to(wrist)
		var d := maxf(.001,start.distance_to(wrist))
		var along := (d*d+_length*_length-_fore*_fore)/(2.*d)
		var pole := Vector3(.79*s,-1.,-.66).slide(axis).normalized()
		var elbow := start+axis*along+pole*sqrt(maxf(.0,_length*_length-along*along))
		# The elbow can hang off the table, or rest on it as the arm
		# straightens. Lift clear before passing the edge of the boards.
		if _at_table:
			var rim := smoothstep(-.236,-.173,elbow.z+position.z)
			var clearance := lerpf(.802,.815,rim) if _adult else lerpf(.795,.801,rim)
			# A raised wrist clears the near edge even with a dropped elbow.
			var lift := smoothstep(.026,.06,wrist.y-clearance)*(1.-rim)
			elbow.y = lerpf(maxf(elbow.y,clearance),elbow.y,.55*lift)
		elbow = Costume.Bend.Tailor.clear_ribs(start,elbow,wrist,_body.transform,.054 if _adult else .039,
				.761 if _at_table else -INF)
		_limb(_upper[i],start,elbow,_length)
		_limb(_lower[i],elbow,wrist,_fore)
		var contact := -INF
		if _at_table:
			# The runner is 0.761 m high. Let an overhanging sleeve
			# clear the rounded edge as the arm reaches forward.
			contact = lerpf(.641,.762,smoothstep(-.236,-.173,elbow.z+position.z))
		var grip105 := Costume.Bend.Fore.Grip.new(_fore,hand.wrist.basis.x,-hand.wrist.basis.z,.13*bend.x+load105)
		if toy105.is_finite():
			var center105 := toy105+roll106*(Vector3.UP*.034)
			grip105.rod(center105,center105,.044)
		Costume.Bend.follow(_upper[i],_lower[i],_length,.054 if _adult else .039,false,_body,contact,null,grip105)

	func offer(toy: Vector3, share: float, roll: Basis, close: float, weight: float, quiet := false) -> void:
		const RELAX := Vector4(.047,.069,.096,.124)
		var rest := Basis(Vector3.UP,PI+.186)*Basis(Vector3.RIGHT,-.151)
		_reach(0,Vector3(-.223,.802,.29),rest,RELAX,.242,.112)
		var raising := Hand.lag108(share,.0,.184,.0 if quiet else .006)
		var under := smoothstep(.139,.19,share)
		var withdraw := smoothstep(.809,.901,share)
		var retreat := Hand.lag108(share,.859,.994,.0 if quiet else .006)
		var home := Vector3(.203,.802,.302)
		var hold := toy+roll*OFFER
		hold.z -= .091*(1.-under)
		hold.x -= .154*withdraw
		hold.y = maxf(.795,hold.y-.057*withdraw)
		var wrist := home.lerp(hold,raising*(1.-retreat))
		wrist.y += .017*sin(PI*raising)
		var open := Basis(Vector3.UP,1.284)*UPWARD
		var angle := Basis(Vector3.UP,PI-.18)*Basis(Vector3.RIGHT,.111)
		# Roll from the back to the palm over the table. The small
		# downward pitch settles the fingertips only after the turn.
		var raised := raising*(1.-retreat)
		var turn := Basis(Vector3.RIGHT,.261*(1.-raised))*angle.slerp(open,raised)
		var curl := RELAX.lerp(Vector4(.026,.041,.046,.09),raised)
		for i in 4:
			curl[i] *= 1.-.74*raised*smoothstep(.04*i,.87+.04*i,1.-close)
		var base := toy+roll*(Vector3.UP*.034)
		var thumb := .227+.102*under*smoothstep(.17,1.,close)
		_reach(1,wrist,roll*turn,curl,thumb,.171,toy,.46*under*weight,roll)
		if under*close>0.:
			_support(1,base,roll,under*close)

	func _support(i: int, base: Vector3, roll: Basis, amount: float) -> void:
		var hand := _hands[i]
		var center := hand.wrist.transform.affine_inverse()*base
		preload("res://src/rendering/grip105.gd").cradle(hand,center,
				Vector3(.042,.038,.045)/_hand_size,amount,roll)

	func receive(toy: Vector3, share: float, roll: Basis, grip: float, weight: float, quiet := false) -> void:
		var base := toy+roll*(Vector3.UP*.034)
		var brace := smoothstep(.904,.951,share)
		for i in 2:
			var s := -1. if i==0 else 1.
			var taking := Hand.lag108(share,.549,.904,.0 if quiet else .006) if i==0 else Hand.lag108(share,.45,.674,.0 if quiet else .006)
			var close := brace if i==0 else grip
			var home := Vector3(s*.121,.792,.241)
			var hold := toy+roll*(SUPPORT*Vector3(s,1.,1.))
			# The near hand takes the base first. The second hand stays
			# behind the wrist that is still supporting the toy.
			if i==0:
				hold.z -= .12*(1.-smoothstep(.848,.904,share))
			var wrist := home.lerp(hold,taking)
			wrist.y += .026*sin(PI*taking)
			var cradle := Basis(Vector3.BACK,s*1.093)*UPWARD
			var turn := (Basis(Vector3.UP,PI-s*.159)*Basis(Vector3.RIGHT,.117)).slerp(cradle,taking)
			turn = Basis(Vector3.RIGHT,.256*(1.-taking))*turn
			var curl := Vector4(.059,.073,.102,.136)
			var full := Vector4(.291,.304,.322,.363)
			for digit in 4:
				var delay := .04*(3-digit)
				curl[digit] = lerpf(curl[digit],full[digit],smoothstep(delay,.87+delay,close))
			var load106 := weight*(.5*brace if i==0 else 1.-.5*brace)
			_reach(i,wrist,roll*turn,curl,.174+.147*smoothstep(.16,1.,close),.128,toy,.39*load106,roll)
			if close>0.:
				_support(i,base,roll,close)
