extends Node3D
## Lida and her grandson share the same moving support. Each hand is
## solved in the frame of the little wooden base, even after a camera cut.
const LIDA := Vector3(-.34,.0,-.409)
const BOY := Vector3(.30,.0,-.345)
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
	_lida.seat(t,share,exchange)
	_boy.seat(t,share,exchange)
	var gaze := toy+Vector3.UP*.096
	# Both reference points are computed from this frame's neck poses.
	# There is no frame of lag when the two people look up together.
	_lida.attend(t,gaze,_boy.reference(),exchange,level,lida)
	_boy.attend(t,gaze,_lida.reference(),exchange,level,boy)
	_lida.offer(_lida.to_local(toy),share)
	_boy.receive(_boy.to_local(toy),share)


class Relative extends "res://src/rendering/courier_boy.gd":
	const Hand := preload("res://src/player/hand_rig.gd")
	const UPWARD := Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.FORWARD)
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
	const BOOT_LEATHER := Color(.058,.034,.02,.47)
	const CHAIR := Color(.177,.066,.023,.68)
	const BACK := Color(.274,.116,.04,.68)
	const GILT := Color(.592,.326,.081,.95)
	const KNITTED := """
shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/costume83.gdshaderinc"
varying vec3 p;
void vertex(){p=VERTEX*1000.;}
void fragment(){
	float zone=COLOR.a;
	vec3 c=COLOR.rgb;
	float g=fract(52.982*fract(dot(floor(p*1.084),vec3(.06711,.00583,.12615))))-.5;
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.);
	float x=p.x+p.z*.48;
	float y=p.y;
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
	ALBEDO=costume_panel(c,p,UV2,VERTEX,NORMAL);
}
"""
	const FAMILY_FACE := """
shader_type spatial;
#include "res://src/rendering/shaders/portrait_detail.gdshaderinc"
uniform float blink;
uniform float speech;
uniform float smile;
uniform float adult;
uniform vec2 glance;
varying vec3 p;
varying float gap;
float soft(float v){return exp(-v*v);}
void vertex(){
	p=VERTEX*1000.;
	float x=abs(p.x), y=p.y;
	float front=smoothstep(42.,82.,-p.z);
	float u=p.x/32.7;
	gap=y+42.+1.1*u+mix(1.95,2.26,adult)*u*u;
	float lips=front*(1.-smoothstep(22.,44.,x))*soft(gap*.057);
	float chin=front*(1.-smoothstep(-88.,-57.,y));
	float jaw=max(chin,lips*(1.-smoothstep(-1.,1.,gap)));
	float cheek=front*soft(.033*(y+6.))*smoothstep(14.,42.,x);
	float nose=front*soft(.034*(y+7.))*(1.-smoothstep(9.,23.,x));
	float eyelid=1.-smoothstep(4.,22.,abs(y-26.));
	float brow=soft((y-45.)*.087)*front*(1.-smoothstep(33.,71.,x));
	float warm=sqrt(smile);
	VERTEX.x*=.934-mix(.158,.129,adult)*(1.-smoothstep(-96.,-24.,y))+mix(.092,.061,adult)*cheek;
	VERTEX.z*=mix(.923,.966,adult);
	VERTEX.z+=mix(.010,.004,adult)*nose-.004*cheek;
	VERTEX.y*=mix(.773,.936,adult)+mix(.33,.062,adult)*smoothstep(35.,109.,y);
	VERTEX.y-=.0105*(1.-adult)*front*smoothstep(-32.,25.,y)*(1.-smoothstep(58.,88.,y));
	VERTEX.y+=mix(.000612,.000192,adult)*(y-26.)*eyelid*front;
	VERTEX.yz+=vec2(mix(1.4,1.126,adult),.94)*UV2*clamp(blink+.119*warm,.0,1.);
	VERTEX.y+=.0031*cheek*warm+.0038*brow*(.41+.36*smile+speech);
	VERTEX.y-=.0103*speech*jaw;
	VERTEX.z+=.0019*speech*jaw;
	VERTEX.y+=(.0025+.0098*smile)*lips*smoothstep(3.,34.,x);
	VERTEX.x*=1.+lips*(.125*smile-.075*speech);
	family_features(VERTEX,NORMAL,p,1.-adult);
	speaking_pose(VERTEX,NORMAL,UV,UV2,p,speech,blink,glance);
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
	float fold=x-31.+.478*(y+32.)+.006*(y+34.)*(y+34.);
	float shade=(soft(line*.857)+.754*soft((line-7.5)*.81))*soft(x*.018)*.174;
	shade+=fan*.22*soft((temple-9.)*.097);
	shade+=soft((y-12.-.013*(x-39.)*(x-39.))*.639)*soft((x-38.)*.052)*.205;
	shade+=soft(fold*.426)*soft((y+34.)*.041)*(.172+.141*smile);
	skin*=1.-front*shade*adult;
	float mouth=front*(1.-smoothstep(23.,32.,x));
	skin*=mix(vec3(1.),vec3(.868,.492,.503),mouth*soft(.191*gap));
	float opening=mouth*(1.-smoothstep(.63,1.6,abs(gap)));
	skin=mix(skin,vec3(.047,.012,.008),opening*(.411+.57*smoothstep(.0,.158,speech)));
	float tooth=1.-smoothstep(.19,.674,abs(gap-.58));
	skin=mix(skin,vec3(.718,.62,.48),opening*tooth*speech*smile*.76);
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
	skin=portrait_tone(skin,p,UV*1000.,COLOR.b,gap,speech,blink,glance,EMISSION);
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
		Portrait.bind_skin(_skin, Portrait.Cast.ELDER if adult else Portrait.Cast.BOY)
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
			var skin := hand.skin.get_active_material(0).duplicate() as StandardMaterial3D
			skin.albedo_color = Color("c99072") if adult else Color("daa17a")
			hand.skin.material_override = skin
			_hands.append(hand)


	func _profile(y: float) -> Vector3:
		var low: Array = Shape.SECTIONS.Head[0]
		for row: Array in Shape.SECTIONS.Head:
			if row[0] > y:
				var p := Vector3(low[1],low[2],low[3])
				return p.lerp(Vector3(row[1],row[2],row[3]),inverse_lerp(low[0],row[0],y))
			low = row
		return Vector3(.003,.003,.008)

	func _features() -> void:
		var skull := MeshInstance3D.new()
		var profile: Array = Shape.SECTIONS.Head.duplicate(true)
		profile[0] = [-.13,.027,.039,.011]
		profile[1] = [-.114,.044,.056,.008]
		skull.mesh = Portrait.make(profile,0 if _adult else 3)
		skull.material_override = _skin
		_head.add_child(skull)
		_begin()
		var n := 176 if _fine else 88
		var shade := Color(.412,.389,.344,.84) if _adult else Color(.147,.061,.023,.84)
		for j in 17:
			var u := j/16.
			for i in n:
				var a := wrapf(TAU*i/n,-PI,PI)
				var arc := absf(a)
				var temple := exp(-pow(absf(arc-1.144)*8.6,2.))
				var line := .079+.004*cos(a*3.1)+.004*sin(a*13.9)
				line += .01*smoothstep(.04,.77,arc)
				line -= .064*smoothstep(.743,1.314,arc)+.091*smoothstep(1.46,2.69,arc)
				line -= .038*temple
				var y := lerpf(line,.125,u)
				var shape := _profile(y)
				var wave := sin(39.*a+.63*sin(u*8.))
				var loft := .013+.0025*wave+.002*sin(a*69.)+.002*sin(a*27.)
				if not _adult:
					loft += .009+.005*sin(14.*a+u*5.)
				var height := lerpf(-.003,loft,smoothstep(.0,.16,u))
				var r := height*(1.-smoothstep(.59,1.,u))
				var sweep := a+.24*sin(u*PI)*sin(a)+.21*sin(2.31*u)
				var p := Vector3(-(.958*shape.x+r)*sin(sweep),y,shape.z-(.985*shape.y+r)*cos(sweep))
				p.y *= .991 if _adult else (.78+.33*smoothstep(.035,.109,y))
				p.y += height*(.56+.44*u)
				p = p.lerp(Vector3(0,.141 if _adult else .155,.016),smoothstep(.89,1.,u))
				var c := shade*(.981+.17*wave+.106*sin(a*47.)+.156*temple)
				c.a = .84
				_st.set_color(c)
				_st.set_uv(Vector2(a*47.,u))
				_st.add_vertex(p)
			if j:
				_skin_ring(n)
			_first += n
		_end(_head)
		_begin()
		_st.set_uv(Vector2.ZERO)
		if _adult:
			var bun := Vector3(-.011,.092,.121)
			_oval(bun,Vector3(.073,.064,.057),shade,Vector3.ZERO,42)
			for i in 23:
				var a := TAU*i/23.
				var c := shade.lightened(.086+.095*cos(i*4.))
				var turn := Vector3(0,.32,a)
				var offset := Vector3(.052*cos(a),.045*sin(a),.003*cos(a*4.))
				_oval(bun+offset,Vector3(.023,.026,.046),c,turn,20)
			for s: float in [-1,1]:
				_oval(Vector3(s*.096,-.029,-.006),Vector3(.005,.007,.005),GILT)
				_oval(Vector3(s*.096,-.038,-.007),Vector3(.006,.008,.006),MILK)
				for i in 5:
					var root := Vector3(.081*s,.05+.005*i,-.041)
					var tip := Vector3((.086+.002*i)*s,.0-.003*i,-.029-.003*i)
					_lock(root,tip,Vector3(.005*s,.0,-.013),.004,shade.lightened(.063*i),i)
		else:
			for i in 22:
				var u := (i-10.5)/10.5
				var root := Vector3(.074*u,.089+.004*cos(i*4.),-.082+.036*u*u)
				var tip := Vector3(.079*u-.018*cos(1.89*u),.036+.008*cos(i*.94)+.007*u,-.093+.035*u*u)
				var c := shade.lightened(.004*(i%4))
				_lock(root,tip,Vector3(-.007+.005*sin(i),.006,-.013-.002*cos(i)),.012,c,i)
			for s: float in [-1,1]:
				for i in 7:
					var start := Vector3(s*.083,.018,.02+i*.008)
					_lock(start,start+Vector3(-.015*s,-.056,.016),Vector3(.014*s,.0,.001),.012,shade,i)
		_end(_head)

	# All sections of one rolling lock share normals and a continuous
	# hair coordinate along the whole curve, even in the close shots.
	func _lock(a: Vector3, b: Vector3, bend: Vector3, width: float, c: Color, index: int) -> void:
		var n := 14 if _fine else 8
		var steps := 13 if _fine else 8
		_st.set_color(c)
		for i in steps+1:
			var t := float(i)/steps
			var p := a.lerp(b,t)+bend*(4.*t*(1.-t))
			var d := (b-a+4.*bend*(1.-2.*t)).normalized()
			var x := Vector3.BACK.cross(d).normalized()
			var z := x.cross(d)
			var r := width*(1.-.984*pow(t,1.53))
			for j in n:
				var theta := TAU*j/n
				_st.set_uv(Vector2(index*8.46+theta*4.,1.-t))
				_st.add_vertex(p+x*(r*sin(theta))+z*(r*.694*cos(theta)))
			if i:
				_skin_ring(n)
			_first += n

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
		_oval(Vector3(.0,h+k,.03),Vector3(k*2.39,k*1.41,k*1.7),TROUSER)
		if _adult:
			_oval(Vector3(.0,h+.075,.16),Vector3(.187,.109,.266),TROUSER,Vector3.ZERO,36)
			_form([[.216,.143,.091,.341],[.23,.155,.095,.341],[.483,.161,.101,.34],[.535,.15,.082,.332],[.59,.131,.062,.28]],TROUSER,1.,48)
		for s: float in [-1,1]:
			var knee := Vector3(s*k,h+k,z)
			var heel := Vector3(s*k,.072 if _adult else .226,z-.02)
			_rod(Vector3(k*s,h+k,.01),knee,k*1.07,TROUSER,k)
			_oval(knee,Vector3.ONE*k,TROUSER)
			_rod(knee,heel,k*.91,TROUSER,k*.58)
			_oval(heel+Vector3(.0,-.014,.042),Vector3(k*.72,k*.59,k*1.53),BOOT_LEATHER)
			_oval(heel+Vector3(.0,-.047 if _adult else -.036,.043),Vector3(k*.74,.012,k*1.57),BOOT_LEATHER)
		_end(self)

	func _cardigan() -> void:
		_begin()
		_form([[.377,.079,.077,0],[.44,.064,.069,-.003],[.483,.056,.058,.003],[.528,.054,.058,.014],[.563,.051,.054,.017]],SKIN)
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

	func _sailor() -> void:
		_begin()
		_form([[.27,.065,.056,0],[.329,.046,.048,.0],[.39,.043,.045,.014],[.452,.046,.052,.011]],SKIN)
		_form([[-.037,.122,.092,.0],[.04,.119,.099,.003],[.146,.116,.094,.008],[.221,.124,.088,.006],[.281,.138,.078,.0],[.302,.116,.071,.0],[.313,.057,.058,.0]],TEAL,.44,48)
		_form([[.302,.072,.077,.0],[.314,.066,.069,.0],[.323,.053,.054,.0]],TRIM)
		_form([[.313,.067,.07,.0],[.318,.063,.065,.0]],OCHRE)
		var pin := Vector3(.061,.184,.088)
		_oval(pin,Vector3(.034,.034,.006),TRIM,Vector3(.0,.48,.0),26)
		_rod(pin+Vector3(.0,-.015,.009),pin+Vector3(.0,.022,.009),.0014,MILK)
		for i in 10:
			var p := pin+Vector3(.0,.016-i*.0024,.01)
			_rod(p,p+Vector3(-.0021*(1+i),0,.004),.0016,MILK)
			_rod(p,p+Vector3(.00126*(1+i),0,-.004),.0016,OCHRE)
		_oval(pin+Vector3(.0,-.014,.009),Vector3(.021,.005,.003),OCHRE,Vector3(.0,.48,.0))
		_end(_body)

	func _sleeve_pair(upper: Node3D, lower: Node3D) -> void:
		var r := .066 if _adult else .047
		var c := PLUM if _adult else TEAL
		var trim := RIB if _adult else TRIM
		var h := _length
		_begin()
		_form([[-r,.005,.005,0],[-r*.94,.34*r,.34*r,0],[-r*.79,.614*r,.614*r,0],[-r*.56,.829*r,.829*r,0],[-r*.29,.954*r,.954*r,0],[0,r,r,0],[h*.29,r*1.06,r,0],[h*.57,r*.982,r*.94,0],[h*.88,r*.825,r*.86,0],[h,r*.81,r*.81,0]],c,.264,36)
		_oval(Vector3.UP*h,Vector3.ONE*r*.815,c,Vector3.ZERO,24)
		_end(upper)
		h = _fore
		_begin()
		_form([[0,r*.81,r*.81,0],[.039,r*.885,r*.86,0],[h*.69,r*.688,r*.701,0],[h*.81,r*.72,r*.703,0],[h*.87,r*.54,r*.52,0]],c,.48,32)
		_form([[h*.806,r*.698,r*.71,0],[h*.95,r*.598,r*.61,0],[h,r*.531,r*.48,0],[h,.005,.005,0]],trim,.19,32)
		_form([[h*.872,r*.691,r*.69,0],[h*.899,r*.676,r*.673,0]],MAUVE if _adult else OCHRE,.05,30)
		_end(lower)


	func seat(t: float, share: float, exchange: float) -> void:
		var passing := smoothstep(.0,.215,share)*(1.-smoothstep(.735,1.,share))
		var taking := smoothstep(.404,.685,share)*(1.-smoothstep(.79,1.,share))
		var impulse := passing if _adult else taking
		var side := 1. if _adult else -1.
		var breath := Motion.breath(t,1.72) if _adult else Motion.breath(t,2.186,.534)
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
		var azimuth := atan2(v.x,v.z)
		var depression := atan2(-v.y,Vector2(v.x,v.z).length())
		var phase := t*(1.008 if _adult else 1.292)+(.0 if _adult else 1.958)
		var shift := sin(phase*1.721)
		var yaw := clampf(azimuth*(.754+.044*exchange),-1.159,1.159)+.016*shift
		var pitch := depression*.746+.008*sin(phase*2.31)+.056*shared
		var roll := ((.025 if _adult else -.027)+.022*sin(phase))*(1.+exchange)
		var size := Vector3(.884,.927,.912) if _adult else Vector3(.848,.847,.855)
		_head.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)*Basis(Vector3.UP,PI)*Basis.from_scale(size)
		var timer := fposmod(phase+.079*shift+.23*sin(.41*phase),4.163)
		var lid := smoothstep(.904,.973,timer)-smoothstep(1.012,1.142,timer)
		var focus := atan2(sight.x,sight.z)
		var down := atan2(-sight.y,Vector2(sight.x,sight.z).length())
		var glance := Vector2(-8.04*(focus-yaw),-10.87*(down-pitch))
		glance += Motion.fixation(phase,1.31 if _adult else 2.71)*.81
		glance = glance.limit_length(3.28)
		_skin.set_shader_parameter(&"glance",glance)
		_skin.set_shader_parameter(&"blink",lid)
		_skin.set_shader_parameter(&"speech",clampf(speech,0.,1.))
		_skin.set_shader_parameter(&"smile",clampf((.175 if _adult else .105)+.71*level+.134*exchange+.025*shift,.0,1.))

	func _limb(part: Node3D, a: Vector3, b: Vector3, span: float) -> void:
		var axes := Basis(Quaternion(Vector3.DOWN,a.direction_to(b)))*Basis(Vector3.LEFT,Vector3.DOWN,Vector3.BACK)
		axes.y *= a.distance_to(b)/span
		part.transform = Transform3D(axes,a)

	func _reach(i: int, wrist: Vector3, tilt: Basis, bend: Vector4, thumb: float, fan: float) -> void:
		var s := -1. if i==0 else 1.
		var hand := _hands[i]
		var mirror := Vector3(-s,1.,1.)*_hand_size
		hand.wrist.transform = Transform3D(tilt*Basis.from_scale(mirror),wrist)
		hand.pose(bend,thumb,fan)
		var start := _body.transform*Vector3(s*(.174 if _adult else .12),.359 if _adult else .271,.023)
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
		_limb(_upper[i],start,elbow,_length)
		_limb(_lower[i],elbow,wrist,_fore)

	func offer(toy: Vector3, share: float) -> void:
		const RELAX := Vector4(.047,.069,.096,.124)
		var rest := Basis(Vector3.UP,PI+.186)*Basis(Vector3.RIGHT,-.151)
		_reach(0,Vector3(-.223,.802,.29),rest,RELAX,.242,.112)
		var raising := smoothstep(.0,.184,share)
		var under := smoothstep(.18,.242,share)
		var release := smoothstep(.687,.81,share)
		var retreat := smoothstep(.745,.994,share)
		var home := Vector3(.203,.802,.302)
		var hold := toy+Vector3(-.085,-.016,-.024)
		hold.z -= .091*(1.-under)
		hold.x -= .154*release
		hold.y = maxf(.795,hold.y-.057*release)
		var wrist := home.lerp(hold,raising*(1.-retreat))
		wrist.y += .017*sin(PI*raising)
		var open := Basis(Vector3.UP,1.284)*UPWARD
		var angle := Basis(Vector3.UP,PI-.18)*Basis(Vector3.RIGHT,.111)
		# Roll from the back to the palm over the table. The small
		# downward pitch settles the fingertips only after the turn.
		var raised := raising*(1.-retreat)
		var turn := Basis(Vector3.RIGHT,.261*(1.-raised))*angle.slerp(open,raised)
		var curl := RELAX.lerp(Vector4(.026,.041,.046,.09),raised)
		_reach(1,wrist,turn,curl,.227+.102*under*(1.-release),.171)

	func receive(toy: Vector3, share: float) -> void:
		for i in 2:
			var s := -1. if i==0 else 1.
			var taking := smoothstep(.52 if i==0 else .498,.786 if i==0 else .734,share)
			var close := smoothstep(.646,.803,share)
			var home := Vector3(s*.121,.792,.241)
			var hold := toy+Vector3(s*.055,.006,-.055)
			if i==0:
				hold.z -= .059*(1.-smoothstep(.685,.778,share))
			var wrist := home.lerp(hold,taking)
			wrist.y += .026*sin(PI*taking)
			var cradle := Basis(Vector3.BACK,s*1.093)*UPWARD
			var turn := (Basis(Vector3.UP,PI-s*.159)*Basis(Vector3.RIGHT,.117)).slerp(cradle,taking)
			turn = Basis(Vector3.RIGHT,.256*(1.-taking))*turn
			var curl := Vector4(.059,.073,.102,.136).lerp(Vector4(.291,.304,.322,.363),close)
			_reach(i,wrist,turn,curl,.174+.147*close,.128)
