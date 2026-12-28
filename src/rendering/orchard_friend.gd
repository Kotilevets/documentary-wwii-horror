extends Node3D
const Hair := preload("res://src/rendering/hair84.gd")
const Motion := preload("res://src/rendering/motion83.gd")
## The boy at the cart, now roughly the same age as Kolya. Local +Z looks
## towards the camera. The open left hand is shared with the object rig.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Costume := preload("res://src/rendering/costume83.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const FACE := """
shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/portrait_detail.gdshaderinc"
uniform float blink;
uniform float jaw;
uniform float smile;
uniform vec2 glance;
varying vec3 p;
varying float gap;

float bell(float x){return exp(-x*x);}
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex(){
	p=VERTEX*1000.;
	stage_lid100(VERTEX,UV,UV2,blink,glance,.082*max(0.,smile));
	vec3 blinkPose100=VERTEX*1000.;
	float x=abs(blinkPose100.x);
	float front=smoothstep(43.,89.,-blinkPose100.z);
	float u=blinkPose100.x/32.67;
	gap=blinkPose100.y+42.+1.1*u+2.694*u*u;
	float corner=bell(gap*.041)*smoothstep(4.,39.,x)*(1.-smoothstep(31.,63.,x))*front;
	float brow=bell((blinkPose100.y-45.)*.087)*bell((x-29.)*.039)*front;
	float lower=(1.-smoothstep(-2.,1.,gap))*(1.-smoothstep(16.,40.,x));
	float chin=1.-smoothstep(-91.,-60.,blinkPose100.y);
	float drop=jaw*front*max(lower,chin);
	VERTEX.y+=.0011*corner+.0031*brow*(.55*smile+jaw+.27)-.0101*drop;
	VERTEX.x-=.0023*jaw*sign(blinkPose100.x)*corner;
	VERTEX.z+=.0023*drop;
	if(COLOR.b<.16){
		VERTEX=blinkPose100*.001+dental_pose89(blinkPose100,COLOR.b,jaw,excursion90,NORMAL);
	}else{
		speaking_pose(VERTEX,NORMAL,blinkPose100,jaw,blink,glance);
	}
	cover103=COLOR.b>.20 && COLOR.b<.32 ? neck_contact103(VERTEX,collar_frame97,open_collar97) : 0.;
}
void fragment(){
	EMISSION=vec3(0.);
	float x=abs(p.x);
	float y=p.y;
	float speckle=fract(52.982*fract(dot(floor(p*1.7),vec3(.06711,.00583,.12615))))-.5;
	float front=smoothstep(33.,80.,-p.z);
	float pore=speckle*.068;
	float relief=COLOR.r-COLOR.g;
	vec3 c=vec3(.48,.255,.159)*(.968+.692*relief+pore);
	float flush=bell((x-48.)*.041)*bell((y+6.)*.051)+.44*bell(x*.06)*bell((y+10.)*.064);
	c*=1.+front*flush*vec3(.064,-.096,-.07);
	float lip=front*(1.-smoothstep(24.,33.,x));
	float cut=1.-smoothstep(.59,1.56,abs(gap));
	float beard=(1.-smoothstep(-62.,-15.,y))*(1.-lip*bell(gap*.13));
	c=mix(c,vec3(.234,.187,.144)*(.88+speckle*.82),.29*beard);
	c*=mix(vec3(1.),vec3(.89,.524,.546),lip*bell(gap*.18));
	c=mix(c,vec3(.037,.011,.007),lip*cut*(.36+.64*smoothstep(.0,.13,jaw)));

	// Soft folds in the forehead and fine radial lines at the outer canthus.
	float temple=x-58.;
	float fan=.0;
	for(int i=-1;i<=1;i++){
		float slope=float(i)*.265-.23;
		fan+=bell((y-25.4-slope*(temple+3.)+.005*temple*temple)*.967);
	}
	float line=y-66.-1.74*sin(.063*p.x)-.00139*p.x*p.x;
	float crease=bell(line*.83)+.73*bell((line-7.9)*.95)+.47*bell((line+6.6)*1.12);
	float shade=fan*bell((temple-11.)*.091)*(.205+.135*smile);
	shade+=crease*.248*bell(x*.0176);
	float under=y-12.-.013*(x-39.)*(x-39.);
	shade+=bell(under*.565)*bell((x-40.)*.047)*.22;
	shade+=bell((under+4.3)*.614)*bell((x-36.)*.071)*.104;
	shade+=bell((x-39.)*.049)*bell((y-12.)*.108)*.11;
	shade+=bell((x-8.-.14*(y-48.))*.566)*bell((y-47.)*.091)*.154;
	shade+=.132*bell((x-14.+.035*(y+16.))*.26)*bell((y+16.)*.33);
	shade+=.131*bell((y+55.-.003*x*x)*.308)*bell(x*.047);
	c*=1.-front*shade;
	ROUGHNESS=.713;
	SPECULAR=.29;
	if(COLOR.b>.65){
		vec2 q=UV*1000.-glance;
		float r=length(q)*.91;
		float ring=.5+.5*sin(37.*atan(q.y,q.x)+r*.53);
		vec3 iris=mix(vec3(.006,.008,.009),vec3(.082,.152,.172)*(.82+.38*ring),
				smoothstep(2.42,3.06,r)*(1.-smoothstep(4.62,6.,r)));
		c=mix(iris,vec3(.394,.329,.261),smoothstep(5.96,6.42,r))*(.91-.081*q.y);
		float glint=1.-smoothstep(.38,1.28,length(q-vec2(1.75,1.55)));
		glint+=.39*(1.-smoothstep(.17,.61,length(q+vec2(2.5,1.4))));
		EMISSION=vec3(.88,.93,1.)*glint;
		ROUGHNESS=.315;
		SPECULAR=.22;
	}else if(COLOR.b>.39){
		float tuft=sin(1.47*p.x+.77*y+.4*sin(y));
		vec3 brow=vec3(.142,.115,.091)*(.95+.69*speckle+.22*tuft);
		vec3 grey=vec3(.356,.347,.319)*(.89+speckle*.37+.17*tuft);
		c=mix(grey,brow,front);
	}
	vec3 anchor87=p;
	vec2 sight87=(VIEW * (mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
	c=portrait_tone(c,p,UV*1000.,COLOR.b,gap,jaw,blink,glance,EMISSION,sight87);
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
	AO=incoming102.x*visibility103(cover103,VERTEX);
	AO_LIGHT_AFFECT=.32+.27*smoothstep(.0,.32,cover103);
	BACKLIGHT=vec3(.112,.029,.016)*incoming102.y;
	ROUGHNESS=finish87;
	SPECULAR=shine87;
	ALBEDO=max(vec3(.004),c);
}
"""
const CLOTH := """
shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/costume83.gdshaderinc"
#include "res://src/rendering/shaders/stage_shoulder102.gdshaderinc"
#include "res://src/rendering/shaders/stage_contact103.gdshaderinc"
varying float weave_cover103;
varying vec3 p;
void vertex(){p=VERTEX*1000.;
	clavicle102(VERTEX,NORMAL);
	weave_cover103=stage_contact103(VERTEX,NORMAL);
}
float stripe(float v,float width){
	float dx=max(.35,fwidth(v));
	float d=abs(fract(v/43.+.5)-.5)*43.;
	return (1.-smoothstep(width-.46*dx,width+.52*dx,d))*(1.-smoothstep(4.,17.,dx));
}
void fragment(){
	float speckle=fract(52.982*fract(dot(floor(p*1.12),vec3(.06711,.00583,.12615))))-.5;
	float fabric=COLOR.a;
	vec3 c=COLOR.rgb;
	ROUGHNESS=.83;
	SPECULAR=.24;
	if(fabric>.88){
		METALLIC=.7;
		ROUGHNESS=.32;
	}else if(fabric>.69){
		float root=UV.x+.24*sin(UV.y*42.+UV.x*.31);
		float wave=sin(5.*root)+.43*sin(14.*root+cos(26.*UV.y))+.45*sin(2.15*root);
		c*=1.+.23*wave+.19*speckle;
		ROUGHNESS=.53;
		SPECULAR=.44;
	}else if(fabric>.56){
		ROUGHNESS=.46;
		c*=1.+.37*speckle;
	}else if(fabric>.35){
		c*=.98+(.26*speckle+.038*sin(.97*p.y+.15*p.x))*thread_visibility(p);
	}else if(fabric>.19){
		// Narrow cream overcheck on a very faded blue cotton ground.
		float x=p.x+p.z*.47+1.6*sin(.049*p.y+.019*p.x);
		float y=p.y-1.6*cos(.055*p.x+.031*p.z);
		c*=1.-.19*(stripe(x,8.5)+stripe(y,8.5));
		c*=1.-.21*(stripe(x+10.2,1.14)+stripe(y-10.2,1.14));
		c=mix(c,vec3(.431,.405,.306),.31*(stripe(x,.97)+stripe(y,.97)));
		c*=1.+.153*speckle*thread_visibility(p)+.034*cos(.088*p.z+.058*p.y);
	}else{
		c*=1.+.069*speckle;
		ROUGHNESS=.66;
	}
	if(abs(fabric-.09)<.005 && p.y>430.){
		c=collar_skin96(c,atan(p.x,p.z-22.),633.-p.y,.69);
		SPECULAR=.162;
	}
	ALBEDO=costume_panel(c,p,UV2,VERTEX,NORMAL);
	AO=visibility103(weave_cover103,VERTEX);
	AO_LIGHT_AFFECT=.63;
}
"""
const SHIRT := Color(.115,.211,.214,.23)
const SEAM := Color(.078,.128,.139,.24)
const WELT := Color(.176,.247,.233,.22)
const SKIN := Color(.267,.126,.078,.09)
const PANTS := Color(.086,.08,.063,.45)
const HIDE := Color(.074,.042,.024,.59)
const BUTTON := Color(.375,.32,.227,.43)
const BRASS := Color(.357,.201,.066,.95)
const SHOULDER := Vector3(.202,.401,.0)
const WAIST := Vector3(.0,1.019,.0)
var gaze := .0
var _face := ShaderMaterial.new()
var _garment := ShaderMaterial.new()
var _head := Node3D.new()
var _chest := Node3D.new()
var _right := Hand.new()
var _arms: Array[Node3D] = []
var _surface := SurfaceTool.new()
var _total := 0
var _detail := true


func build(quality: int) -> void:
	_detail = quality>0
	_face.shader = Shader.new()
	_face.shader.code = FACE
	Portrait.bind_skin(_face, Portrait.Cast.NEIGHBOUR, "lida_brother")
	Portrait.Cornea.track(_head,_face)
	_face.set_shader_parameter(Portrait.Acting.TRAVEL,7.9)
	_garment.shader = Shader.new()
	_garment.shader.code = CLOTH
	add_child(_head)
	add_child(_chest)
	_head.name = "SilverHair"
	_chest.name = "SummerShirt"
	var skull := MeshInstance3D.new()
	skull.mesh = Portrait.make(Shape.SECTIONS.Head,3)
	skull.material_override = _face
	_head.add_child(skull)
	_hair()
	_clothes()
	_legs()
	_sleeves()
	_right.mount(self)
	_right.sleeve.hide()
	_right.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_right.tint_skin(Color("be8b6a"),.78,.11)
	_right.pose(Vector4(.28,.334,.36,.404),.245,.23)
	sample(.0,.0,.0,Vector3(.28,.84,.12),false)


func eyes() -> Vector3:
	return _head.transform*Vector3(0,.0265,-.099)


func _start() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_uv2(Vector2.ZERO)
	_surface.set_uv(Vector2.ZERO)
	_total = 0


func _finish(parent: Node3D) -> void:
	_surface.generate_normals()
	var item := MeshInstance3D.new()
	item.mesh = _surface.commit()
	item.material_override = _garment
	parent.add_child(item)
	if parent==_chest and not parent.has_meta(&"_stage_jacket102"):
		Costume.Body.bind_jacket(parent,item)


func _join(count: int) -> void:
	for i in count:
		var a := _total-count+i
		var b := _total-count+(i+1)%count
		for idx: int in [a,a+count,b,b,a+count,b+count]:
			_surface.add_index(idx)


# Rings expressed as height, half-width, half-depth and fore/aft offset.
func _cut(rows: Array, cloth: Color, folds := .0, steps := 32, at := Transform3D.IDENTITY) -> void:
	if cloth.a>.19 and cloth.a<.56:
		var sewn := Costume.sew(_surface,_total,rows,cloth,folds,steps,at,_detail)
		if sewn>0:
			_total += sewn
			return
	_surface.set_color(cloth)
	var n := steps if _detail else maxi(7,roundi(.62*steps))
	for j in rows.size():
		var row: Array = rows[j]
		for i in n:
			var a := TAU*i/n
			var wave := folds*(.0038*sin(9.*a+.67*j)+.0023*sin(16.*a-.54*j)+.001*cos(5.*a+.73*j))
			var p := Vector3((row[1]+wave)*sin(a),row[0]+folds*.003*sin(4.*a+j),row[3]+(row[2]+wave)*cos(a))
			_surface.add_vertex(at*p)
		if j>0:
			_join(n)
		_total += n


func _cord(a: Vector3, b: Vector3, r: float, color: Color) -> void:
	var axes := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_cut([[0,r,r,0],[a.distance_to(b),r,r,0]],color,.0,8,Transform3D(axes,a))


func _stud(p: Vector3, radius := .006) -> void:
	_cord(p-Vector3.BACK*.005,p+Vector3.BACK*.002,radius,BUTTON)
	_cord(p+Vector3.BACK*.002,p+Vector3.BACK*.003,radius*.79,BUTTON.darkened(.19))
	for side: float in [-1,1]:
		_cord(p+Vector3(side*.002,0,.003),p+Vector3(0,0,.0037),.00079,SEAM)

func _hair() -> void:
	Hair.new().stage(_head,Hair.Style.GREY,Color(.246,.232,.212),_detail)


# Bilinear cloth panels keep the seams, turned points of the collar and
# patch pocket in a single draw with the rest of the shirt.
func _panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cloth: Color, bow := .0) -> void:
	_surface.set_color(cloth)
	var n := 8 if _detail else 4
	for j in n+1:
		var v := j/float(n)
		for i in n+1:
			var u := i/float(n)
			var at := a.lerp(b,u).lerp(c.lerp(d,u),v)
			at.z += bow*sin(PI*u)
			_surface.add_vertex(at)
			if i>0 and j>0:
				var p := _total-n-2
				for idx: int in [p,p+n+1,p+1,p+1,p+n+1,_total]:
					_surface.add_index(idx)
			_total += 1


func _clothes() -> void:
	_start()
	_cut([[-.011,.169,.145,0],[.017,.174,.147,0],[.037,.18,.148,.002],
		[.064,.193,.153,.008],[.078,.192,.152,.007],[.095,.185,.151,.008],
		[.139,.182,.148,.007],[.168,.181,.144,.007],[.23,.188,.144,.005],
		[.29,.194,.151,0],[.354,.213,.16,-.003],[.398,.224,.153,-.004],
		[.445,.228,.136,-.005],[.471,.212,.12,-.009],[.494,.156,.101,-.008],
		[.512,.086,.084,-.006],[.516,.064,.061,-.006]],SHIRT,.95,70)
	# Collar stand, neck and the glimpse of undershirt inside the open V.
	_cut([[.463,.063,.071,.037],[.491,.053,.057,.032],[.519,.027,.028,.026]],SKIN,.045,34)
	_cut([[.465,.094,.084,.004],[.496,.091,.076,.008],[.516,.077,.051,.003],
		[.526,.058,.042,.003]],SEAM,.39,46)
	# Continue the portrait into the open collar, including its normals.
	_face.set_shader_parameter(&"open_collar97",true)
	var a_neck := Vector3(-.021,.449,.134)
	var b_neck := Vector3(.021,.449,.134)
	_panel(Vector3(-.009,.416,.155),Vector3(.009,.416,.155),
			a_neck,b_neck,Color(.317,.286,.213,.45),.005)
	for side: float in [-1,1]:
		var inner := Vector3(.009*side,.416,.155)
		var point := Vector3(.075*side,.394,.153)
		var corner := Vector3(.122*side,.489,.083)
		var top := Vector3(.048*side,.523,.085)
		if side>0:
			_panel(inner,point,top,corner,WELT,.011)
		else:
			_panel(point,inner,corner,top,WELT,.011)
		_cord(inner,point,.0021,SEAM)
		_cord(inner,top,.0023,SEAM)
		_cord(corner,point,.0021,SEAM)
	# Placket follows the chest, with horn buttons sewn through its fold.
	var depths := [.161,.165,.161,.155,.16,.165,.147]
	var last := Vector3.ZERO
	for i in 7:
		var p := Vector3(.0026*sin(3.*i),.410-i*.065,depths[i])
		if i>0:
			var half := Vector3.RIGHT*.014
			_panel(p-half,p+half,last-half,last+half,SHIRT,.0025)
			_cord(p-half,last-half,.0017,SEAM)
			_cord(p+half,last+half,.0014,WELT)
			_stud(p+Vector3.BACK*.003)
		last = p
	var a := Vector3(.054,.247,.155)
	var b := Vector3(.154,.247,.106)
	var c := Vector3(.049,.37,.166)
	var d := Vector3(.16,.37,.116)
	_panel(a,b,c,d,SHIRT,.009)
	_cord(a,c,.0019,SEAM)
	_cord(b,d,.0019,SEAM)
	_cord(a.lerp(b,.5)+Vector3.BACK*.009,b,.0019,SEAM)
	_cord(a.lerp(b,.5)+Vector3.BACK*.009,a,.0019,SEAM)
	_panel(c-Vector3.UP*.013+Vector3.BACK*.001,d-Vector3.UP*.013+Vector3.BACK*.001,
			c+Vector3.BACK*.001,d+Vector3.BACK*.001,WELT,.01)
	# A slim fountain pen slipped into the breast pocket.
	_cord(Vector3(.073,.321,.137),Vector3(.074,.41,.153),.0064,HIDE)
	_cord(Vector3(.074,.402,.153),Vector3(.074,.408,.153),.007,BRASS)
	_cord(Vector3(.074,.405,.159),Vector3(.074,.35,.166),.00195,BRASS)
	_finish(_chest)


func _legs() -> void:
	_start()
	_cut([[.793,.018,.02,0],[.82,.146,.11,-.019],[.866,.197,.158,-.013],
		[.94,.193,.16,-.009],[1.046,.173,.148,0]],PANTS,.56,36)
	_cut([[1.003,.179,.154,0],[1.009,.181,.156,0],[1.04,.181,.154,0],
		[1.044,.176,.15,0]],HIDE,.18,50)
	for s: float in [-1,1]:
		_cord(Vector3(-.032,1.023+s*.019,.158),Vector3(.032,1.023+s*.019,.158),.0032,BRASS)
		_cord(Vector3(.032*s,1.004,.158),Vector3(.032*s,1.042,.158),.0032,BRASS)
		var ankle := Vector3(s*.142,0,.061*s)
		var length_axis := (Vector3(.096*s,.91,0)-ankle).normalized()
		var leg := Transform3D(Basis(Quaternion(Vector3.UP,length_axis)),ankle)
		_cut([[.069,.068,.066,.015],[.091,.081,.077,.017],[.11,.079,.077,.017],
			[.141,.07,.07,.014],[.18,.076,.073,0],[.24,.069,.077,-.003],
			[.36,.073,.083,-.003],[.44,.077,.083,.012],[.464,.071,.079,.017],
			[.487,.079,.083,.025],[.57,.081,.083,.017],[.71,.091,.104,.014],
			[.835,.099,.113,.0],[.929,.096,.105,.0]],PANTS,.81,32,leg)
		var shoe := Transform3D(Basis(Vector3.UP,.23*s),ankle)
		_cut([[0,.054,.143,.065],[.019,.063,.149,.063],[.028,.061,.146,.062],
			[.047,.062,.145,.063],[.067,.056,.132,.051],[.079,.054,.106,.034],
			[.113,.052,.082,.011],[.156,.052,.066,.002]],HIDE,.13,32,shoe)
		for i in 4:
			var p := Vector3(0,.084+i*.008,.138-i*.014)
			_cord(shoe*(p-Vector3.RIGHT*.027),shoe*(p+Vector3.RIGHT*.027),.0025,HIDE.lightened(.025))
	_finish(self)

func _sleeves() -> void:
	for i in 2:
		var upper := Node3D.new()
		var lower := Node3D.new()
		add_child(upper)
		add_child(lower)
		_arms.append(upper)
		_arms.append(lower)
		_start()
		_cut([[-.065,.016,.018,0],[-.052,.049,.048,0],[-.032,.07,.07,0],
			[.008,.079,.084,0],[.054,.08,.081,.0],[.124,.077,.081,.003],
			[.205,.07,.07,.006],[.242,.068,.071,.003],[.256,.08,.074,.003],
			[.273,.064,.068,0],[.298,.073,.077,.003],[.329,.068,.064,0],
			[.36,.06,.053,0],[.386,.02,.025,.0],[.389,.003,.003,.0]],SHIRT,.51,42)
		_finish(upper)
		_start()
		_cut([[-.052,.024,.021,0],[-.038,.052,.044,0],[-.019,.063,.06,0],
			[.021,.067,.067,0],[.04,.063,.059,0],[.063,.073,.07,0],[.087,.067,.066,0],
			[.111,.068,.067,0],[.185,.06,.056,.003],[.205,.065,.062,.002],
			[.222,.056,.054,.003],[.236,.058,.056,.003],[.252,.049,.048,0],
			[.289,.046,.041,0],[.296,.036,.034,0]],SHIRT,.76,42)
		_cut([[.239,.056,.053,0],[.244,.055,.052,0],[.266,.051,.049,0],
			[.301,.046,.043,0],[.305,.044,.042,0],[.305,.028,.027,0]],WELT,.34,38)
		_cut([[.244,.055,.053,0],[.247,.056,.053,0]],SEAM,.31,38)
		_cut([[.29,.049,.047,0],[.293,.048,.046,0]],SEAM,.28,38)
		_cut([[.268,.038,.033,0],[.293,.036,.032,0],[.31,.029,.022,0],
			[.314,.016,.009,.0]],Color(.231,.113,.067,.09),.03,28)
		_stud(Vector3(.0,.271,.05),.0056)
		_finish(lower)


# The elbow points down and away from the ribs, with the cuff always
# ending at the wrist specified by the hand-off. No independent tween.
func _reach(side: int, wrist: Vector3, across105 := Vector3.RIGHT, direction105 := Vector3.BACK,
		apple105 := Vector3.INF, load106 := .34) -> void:
	var s := -1. if side==0 else 1.
	var start := Costume.Body.socket(_chest.transform,Vector3(s,1.,1.)*SHOULDER,wrist,.627,1.,_chest)
	var axis := start.direction_to(wrist)
	var d := maxf(.001,start.distance_to(wrist))
	var along := (d*d+.329*.329-.298*.298)/(2.*d)
	var spread := sqrt(maxf(.0,.329*.329-along*along))
	var pole := Vector3(.66*s,-1.,-.66)
	var elbow := start+axis*along+pole.slide(axis).normalized()*spread
	elbow = Costume.Bend.Tailor.clear_ribs(start,elbow,wrist,_chest.transform,.068)
	for j in 2:
		var a := start if j==0 else elbow
		var b := elbow if j==0 else wrist
		var y := a.direction_to(b)
		var axes := Basis(Quaternion(Vector3.DOWN,y))*Basis(Vector3.LEFT,Vector3.DOWN,Vector3.BACK)
		axes.y *= a.distance_to(b)/(.329 if j==0 else .298)
		_arms[side*2+j].transform = Transform3D(axes,a)
	var grip105 := Costume.Bend.Fore.Grip.new(.298,across105,direction105,load106 if apple105.is_finite() else .12)
	if apple105.is_finite():
		grip105.rod(apple105,apple105,.039)
	Costume.Bend.follow(_arms[side*2],_arms[side*2+1],.329,.068,false,_chest,-INF,null,grip105)


func sample(t: float, speech: float, smile: float, wrist: Vector3, still: bool, final_pose := true,
		fruit := Vector3.INF, palm_axes := Basis.IDENTITY, load106 := .34) -> void:
	_sample103(t,speech,smile,wrist,still,final_pose,.53,.19,fruit,palm_axes,load106)


func _sample103(t: float, speech: float, smile: float, wrist: Vector3, still: bool,
		final_pose: bool, phase: float, effort: float, fruit := Vector3.INF,
		palm_axes := Basis.IDENTITY, load106 := .34) -> float:
	if still:
		t = .0
	speech = clampf(speech,.0,1.)
	smile = clampf(smile,.0,1.)
	var look := clampf(gaze,.0,1.)
	var breath := Costume.Body.Air.breathe(_chest,t,phase,effort,speech,false,still)
	var reach := smoothstep(.16,.54,wrist.z)
	_chest.position = WAIST+Vector3(.003*sin(t*.71),.0032*breath,.0021*breath)
	_chest.rotation = Vector3(.039+.04*reach+.006*breath,-.019-.082*reach,-.023+.008*sin(.89*t))
	_head.position = _chest.transform*Vector3(0,.633,.017)
	var yaw := .022*sin(1.37*t)+.157*look+.015*smile
	var tilt := .016+.364*look+.026*sin(PI*reach)-.027*smile+.012*breath
	var roll := -.021-.064*smile+.034*sin(1.01*t)
	var direction := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,roll)
	_head.basis = direction*Basis(Vector3.UP,PI)*Basis.from_scale(Vector3(.845,.945,.932))
	var actor := Motion.Gaze.identity(_face)
	var blink := Motion.Blink.sample(t,actor,3.92,2.113+.48*sin(actor))
	var fixation := Motion.fixation(t,.72)*(.96-.72*look)
	_face.set_shader_parameter(&"glance",fixation+Vector2(-1.01,-3.06)*look)
	_face.set_shader_parameter(&"blink",blink)
	Portrait.Acting.Mood.accent(_face,t,smile)
	_face.set_shader_parameter(&"jaw",speech)
	Portrait.Acting.react(self,_face,t,speech,.42*smile,.18*(1.-smile),.57,&"jaw")
	preload("res://src/rendering/throat97.gd").bind_pose(_face,_head,_chest,Vector3(.0,.471,.029),.063,.068,.084)
	if final_pose:
		Hair.move_locks(_head,t,still,.98)
	var rest := Vector3(-.273-.006*sin(1.36*t),.823+.002*breath,.103+.011*sin(1.71*t))
	# Outside of the relaxed right hand faces -X. The thumb is forward.
	var palm := Basis(Vector3.FORWARD,Vector3.LEFT,Vector3.UP)
	_right.wrist.transform = Transform3D(Basis(Vector3.RIGHT,-.21)*palm*Basis.from_scale(Vector3.ONE*1.16),rest)
	_reach(0,rest,_right.wrist.basis.x,-_right.wrist.basis.z)
	if palm_axes!=Basis.IDENTITY:
		_reach(1,wrist,palm_axes.x,-palm_axes.z,fruit,load106)
	else:
		_reach(1,wrist)
	return breath
