extends "res://src/rendering/village_buildings.gd".Framing
## These lots, like the earlier outskirts seen from the burning street, are
## fictional. Reuse the school's actual board, stairs and windows so a child
## who remembers it from the lane can identify it again in the fire.

const FINISH := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D boards : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D roof : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D thatch : repeat_enable, filter_linear_mipmap;
uniform float worn;
uniform bool straw;
varying vec3 p;
varying vec3 n;
void vertex() { p=VERTEX; n=abs(NORMAL); }
void fragment() {
	vec2 side=vec2(dot(p.xz,vec2(n.z,n.x)),p.y);
	vec2 uv=mix(side,p.xz,n.y*n.y);
	float grain=texture(boards,uv.yx*vec2(.24,.09)).r;
	float knots=texture(boards,uv*vec2(.31,1.1)).r;
	float ridge=texture(roof,p.xz*.19).r;
	float wash=texture(thatch,uv*.081).r;
	float base=COLOR.r;
	float shade=1.-.37*(1.-smoothstep(.0,.68,p.y+.32*wash));
	shade*=mix(.70+grain*1.22,.42+1.35*ridge,smoothstep(.57,.87,n.y)*step(1.86,p.y));
	shade*=mix(.79,.48+.68*wash,worn)*clamp(.46+knots*1.14,.42,1.51);
	shade*=mix(.57,1.04,smoothstep(.22,.62,wash));
	float drip=texture(thatch,uv*vec2(.47,.077)).g;
	shade*=.61+.81*drip;
	vec3 old=vec3(1.17,.92,.72);
	vec3 tone=mix(old,vec3(1.0,.99,.92),smoothstep(.18,.44,base));
	tone=mix(tone,vec3(.69,.77,.83),1.-smoothstep(.021,.071,base));
	if(straw) {
		tone=vec3(.87,.615,.276);
		shade*=.25+texture(thatch,uv*vec2(4.5,.51)).g;
	}
	ALBEDO=base*shade*tone;
	ROUGHNESS=.81;
	SPECULAR=.19;
	// Grayscale vertices belong to the standard joinery. The hand-painted
	// faces use the two other channels to distinguish paint from glazing.
	if(COLOR.b-COLOR.g>.235 && COLOR.b-COLOR.g<.55) {
		float grout=fract(6.7*p.y);
		float brick=fract(2.9*side.x+.5*mod(floor(6.7*p.y),2.));
		float chipped=smoothstep(.35,.52,drip*.47+wash*.38+knots*.22);
		vec3 clay=mix(vec3(.207,.079,.049),vec3(.133,.118,.098),step(min(grout,brick),.059));
		ALBEDO=mix(clay,vec3(.604,.54,.432),chipped)*clamp(shade,.61,1.26);
	} else if(COLOR.g-COLOR.b>.45) {
		float bare=smoothstep(.56,.94,knots+drip*.37+worn*.15);
		vec3 paint=mix(vec3(.114,.242,.212),vec3(.39,.55,.49),base);
		ALBEDO=mix(paint,vec3(.156,.095,.051),bare)*clamp(shade,.52,1.31);
	} else if(COLOR.b-COLOR.g>.45) {
		float sky=clamp(.37*VIEW.y+.27*wash+.31+COLOR.r,.13,.98);
		ALBEDO=mix(vec3(.016,.022,.021),vec3(.153,.216,.239),sky)*(1.-worn*.46);
		ROUGHNESS=.19;
		SPECULAR=.53;
	} else {
		EMISSION=vec3(1.,.79,.49)*smoothstep(.77,.85,base)*(.19+.15*wash)*(1.-worn);
	}
}
"""
var finish: ShaderMaterial
var wartime := false
var straw: ShaderMaterial


func setup(war: bool) -> void:
	wartime = war
	finish = ShaderMaterial.new()
	finish.shader = Shader.new()
	finish.shader.code = FINISH
	finish.set_shader_parameter("boards",preload("res://assets/textures/pbr/board/albedo.png"))
	finish.set_shader_parameter("roof",preload("res://assets/textures/pbr/roof/albedo.png"))
	finish.set_shader_parameter("thatch",preload("res://assets/textures/procedural/foliage_albedo.png"))
	finish.set_shader_parameter("worn",1. if war else .0)
	straw = finish.duplicate() as ShaderMaterial
	straw.set_shader_parameter("straw",true)


func put(parent: Node3D, model: String, p: Vector3, yaw := 0., size := Vector3.ONE) -> MeshInstance3D:
	# Keep era in the cache key. Several façades are boarded up in September.
	var id := "Lane_" + model + ("_occupied" if wartime else "_early")
	_place(parent, id, p, 165., Callable(self,model))
	var part := parent.get_child(-1) as MeshInstance3D
	part.rotation.y = yaw
	part.scale = size
	part.material_override = straw if model in ["hay","rack"] else finish
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return part


func _panel(mid: Vector3,b: Basis,width: float,height: float,colour: Color) -> void:
	var x := b.x*width*.5
	var y := b.y*height*.5
	_surface.set_color(colour)
	_surface.set_normal(b.z)
	for p in [mid-x-y,mid-x+y,mid+x+y,mid-x-y,mid+x+y,mid+x-y]:
		_surface.add_vertex(p)


func _glass(p: Vector3,b: Basis,w: float,h: float,damaged: bool) -> void:
	_board(p,Vector3(w,h,.031),CHAR,b)
	for k in 3:
		for side in [-1,1]:
			if damaged and side==1 and k==2:
				continue
			var at := p+b*Vector3(w*.25*side,(k-1)*h/3.,.017)
			_panel(at,b,w*.49,h*.324,Color(.044+.123*k+.04*side,.0,.98))


func _school_window(p: Vector3,side: int,bay: int) -> void:
	var sealed := wartime and (bay==0 or (side<0 and bay==2))
	_glass(p,Basis.IDENTITY,1.1,1.684,wartime and bay==1)
	if sealed:
		for j in 7:
			_board(p+Vector3((j-3)*.153,.0,.033),Vector3(.144,1.66,.018),.076+.037*cos(4.5*j))
	if wartime and bay<2:
		_board(p+Vector3(0,-.24,.104),Vector3(1.37,.163,.046),.131,Basis(Vector3.BACK,-.24*side))
	for k in [-1.,1.]:
		_panel(p+Vector3(k*.593,.0,.1),Basis.IDENTITY,.091,1.84,Color(.16,.98,.04))
		_board(p+Vector3(k*.51,-.99,.052),Vector3(.087,.211,.13),.241)
	_board(p+Vector3(0.,-.977,.061),Vector3(1.47,.051,.243),.31)
	_board(p+Vector3(0.,1.066,.061),Vector3(1.56,.032,.205),.238)
	for j in 7:
		_board(p+Vector3((j-3)*.154,.984,.148),Vector3(.071,.064,.043),.412)


func _window(at: Vector3, yaw: float, closed: bool, glass := CHAR) -> void:
	if not closed or at.y<1.24:
		super._window(at,yaw,closed,glass)
		return
	var b := Basis(Vector3.UP,yaw)
	_glass(at+b.z*.015,b,.815,1.04,wartime and glass<.031 and at.x<0.)
	_board(at+b.z*.052,Vector3(.039,1.047,.042),.327,b)
	# Deeper lintels cast a thin shadow on the window trim below.
	for side in [-1.,1.]:
		_board(at+b*Vector3(.0,side*.174,.047),Vector3(.82,.034,.043),.292,b)
		_board(at+b*Vector3(.0,side*.568,.048),Vector3(1.07,.101,.116),.32,b)
		_board(at+b*Vector3(.472*side,0,.053),Vector3(.131,1.197,.115),.398,b)
		_board(at+b*Vector3(0,.655*side,.083),Vector3(1.182,.067,.202),.297,b)
		_board(at+b*Vector3(.442*side,-.738,.075),Vector3(.084,.145,.116),.207,b)
		_panel(at+b*Vector3(.469*side,.0,.112),b,.054,1.02,Color(.196,.92,.01))
		# A split shutter can stay shut while its mate is pinned back.
		var shut: bool = wartime and at.x<0 and side>0. and glass<.039
		var centre := at+b*Vector3((.209 if shut else .755)*side,0,.129 if shut else .027)
		for j in 3:
			var p := centre+b.x*(j-1)*.142
			_board(p,Vector3(.138,1.058,.061),.152-.022*(j%2),b)
			_panel(p+b.z*.031,b,.133,1.045,Color(.076,.94,.13))
		for y in [-.338,.338]:
			_board(centre+b*Vector3(.0,y,.041),Vector3(.446,.069,.056),.114,b)
			_board(centre+b*Vector3(-.129*side,y,.081),Vector3(.178,.032,.017),IRON,b)
	_panel(at+b*Vector3(0.,.572,.108),b,.91,.061,Color(.32,.91,.03))


func _timber(p: Vector3, q: Vector3, width: float, shade: float) -> void:
	var delta := q-p
	var tangent := delta.normalized()
	var axis := Vector3.RIGHT if absf(tangent.x) < .96 else Vector3.FORWARD
	var b := tangent.cross(axis).normalized()
	_board((q+p)*.5,Vector3(width,delta.length(),width),shade,Basis(b,tangent,b.cross(tangent)))


func _turned(p: Vector3, shape: Array, tone: float) -> void:
	var hues := PackedFloat32Array()
	for i in shape.size()-1:
		hues.append(.83+.16*cos(i*2.7))
	_turn_profile(p,PackedVector2Array(shape),hues,1.,tone)


func cottage() -> void:
	_logs(3.21,3.54,2.83,13,.157)
	_gable(3.62,3.95,2.86,1.96,.28)
	for i in [-1,1]:
		var rot := Basis(Vector3.BACK,-i*atan2(1.96,3.62))
		for j in 35:
			_board(Vector3(i*1.81,3.84,(j-17)*.224),Vector3(4.23,.134,.219),
					.061+.009*(j%3),rot)
		for j in 14:
			_board(Vector3(i*(j+.5)*.229,2.81+(14-j)*.061,0),Vector3(.228,(14-j)*.13,7.23),TIMBER)
		for j in 3:
			_window(Vector3(i*3.31,1.43,(j-1)*2.12),i*PI*.5,true,.028 if wartime else .34)
		# Scalloped bargeboards and carved end posts
		for j in 23:
			var base := Vector3(i*1.8,3.785,4.0)+rot.x*(j-11)*.177
			_board(base,Vector3(.105,.103,.071),.445,rot*Basis(Vector3.BACK,.78))
		_board(Vector3(i*3.08,1.47,3.81),Vector3(.13,2.96,.12),.32)
	# Front gable sheathing under the projecting, scalloped verge.
	for side in [-1.,1.]:
		for j in 32:
			var x := (j-15.5)*.216
			var height := 1.94-.547*absf(x)
			_board(Vector3(x,2.823+height*.5,side*3.822),Vector3(.211,height,.077),.146+.027*cos(j*6.92))
		_board(Vector3(.0,2.793,side*3.858),Vector3(6.88,.159,.143),.261)
		for x in [-.368,.368]:
			_board(Vector3(x,3.713,side*3.977),Vector3(.098,.641,.116),.343)
		for y in [3.446,3.991]:
			_board(Vector3(.0,y,side*3.983),Vector3(.846,.096,.166),.325)
	for j in 2:
		var x := -.33+2.06*j
		_window(Vector3(x,1.56,3.66),0.,true,.027 if wartime else .82)
		_board(Vector3(x,2.291,3.72),Vector3(1.316,.072,.237),.418)
		if wartime and j==0:
			_board(Vector3(x,1.65,3.93),Vector3(1.47,.177,.066),.111,Basis(Vector3.BACK,-.24))
	_door(Vector3(-2.024,.23,3.69),1.09,2.13)
	_board(Vector3(-2.024,.107,4.07),Vector3(1.63,.213,.87),.177)
	# Short hood above the entry, no new obstacle at the threshold.
	for side in [-1.,1.]:
		_timber(Vector3(-2.024+side*.564,2.109,3.74),Vector3(-2.024+side*.564,2.478,4.163),.081,.17)
	for j in 8:
		_board(Vector3(-2.024+.241*(j-3.5),2.588,3.99),Vector3(.238,.099,.96),.145-.02*(j%3),Basis(Vector3.RIGHT,.29))
	for s in [-1.,1.]:
		_board(Vector3(3.293*s,.549,0.),Vector3(.148,.191,6.795),.121)
		for j in 19:
			_board(Vector3(3.469*s,2.743,(j-9)*.39),Vector3(.49,.144,.139),.132)
	_panel(Vector3(0,2.802,3.933),Basis.IDENTITY,6.796,.076,Color(.25,.97,.06))
	_chimney(Vector3(.9,0,-1.15),5.31)


func forge() -> void:
	_logs(3.46,2.57,2.67,12,.069)
	_roof(3.8,3.,2.7,1.48)
	_door(Vector3(1.73,.02,2.68),1.46,2.35,true)
	_chimney(Vector3(-1.6,0,1.7),5.31)
	for i in 11:
		_board(Vector3(-1.46,.14+.26*i,2.7),Vector3(1.88-.064*i,.252,.73),.16 if i%2 else .144)
	_board(Vector3(-1.46,.83,3.07),Vector3(.94,.78,.062),CHAR)
	if not wartime:
		for i in 7:
			_board(Vector3(-1.877+.143*i,.52,3.11),Vector3(.14,.08,.07),.82)
	_wheel(Vector3(3.62,.51,.92),.04)


func anvil() -> void:
	_turned(Vector3.ZERO,[Vector2(.35,0),Vector2(.26,.65),Vector2(0,.655)],.084)
	_turned(Vector3.UP*.65,[Vector2(.26,0),Vector2(.26,.05),Vector2(.151,.12),Vector2(.146,.24),
		Vector2(.29,.297),Vector2(.29,.36),Vector2(0,.36)],.045)
	_board(Vector3(.05,.96,0),Vector3(.87,.133,.32),.072)
	_board(Vector3(-.31,1.08,.04),Vector3(.27,.12,.17),IRON)
	_board(Vector3(-.043,1.08,.04),Vector3(.54,.054,.056),EDGE)


func granary() -> void:
	for i in [-1,1]:
		for j in 4:
			_board(Vector3(i*3.4,.23,1.95-1.3*j),Vector3(.56,.46,.56),.21)
	_logs(3.55,2.37,3.59,16,.129)
	_roof(4.,2.73,3.54,1.54)
	_door(Vector3(0,.34,2.54),2.18,2.69)
	_board(Vector3(.0,.22,2.886),Vector3(3.45,.42,.68),.16)
	for j in 4:
		_board(Vector3(-2.23,1.99+.145*j,2.52),Vector3(.85,.07,.07),CHAR)
	for i in 4:
		var base := Vector3(1.6+i*.453,.0,2.81)
		_turned(base,[Vector2(.165,0.),Vector2(.221,.28),Vector2(.17,.53),Vector2(.073,.612),
				Vector2(.112,.664)],.31)


func rack() -> void:
	# High ventilated rack for sheaves. Remove the lower bundles in wartime.
	for x in [-2.7,.0,2.7]:
		for z in [-1.6,1.6]:
			_board(Vector3(x,1.62,z),Vector3(.19,3.24,.19),TIMBER)
		_board(Vector3(x,2.88,0),Vector3(.18,.25,3.62),TIMBER)
	_roof(3.,1.93,3.21,1.22)
	for j in 6:
		for s in [-1,1]:
			_board(Vector3(0,.47+j*.456,1.57*s),Vector3(5.83,.087,.11),.154)
			if not wartime or j>2:
				for i in 9:
					_board(Vector3(-2.29+.57*i,.64+j*.456,1.43*s),Vector3(.55,.335,.47),
							.29+.019*((i*3+j)%7),Basis(Vector3.BACK,.101*cos(83.*i)))


func millhouse() -> void:
	_logs(4.,3.18,4.52,20,.14)
	_roof(4.35,3.66,4.54,2.13)
	_door(Vector3(1.73,.1,3.33),1.7,2.32)
	for i in 2:
		_window(Vector3(-1.77,1.55+i*1.83,3.29),0.,true,.037)
		_window(Vector3(4.11,1.47+i*1.83,1.68),PI*.5,true,.22)
	_board(Vector3(1.67,3.77,3.67),Vector3(.17,.23,2.9),TIMBER)
	_board(Vector3(1.67,3.08,4.99),Vector3(.026,1.47,.025),IRON)
	_turned(Vector3(1.67,1.53,4.99),[Vector2(.29,0.),Vector2(.318,.4),
			Vector2(.165,.72),Vector2(.061,.825)],.275)


func wheel() -> void:
	_board(Vector3.ZERO,Vector3(.331,.311,2.7),.09)
	for j in 24:
		var axis := Basis(Vector3.BACK,j*TAU/24.)
		var p := axis.y*2.68
		for z in [-.67,.67]:
			_board(p+Vector3.BACK*z,Vector3(.77,.294,.13),.125,axis)
			if j%3==0:
				_board(p*.5+Vector3.BACK*z,Vector3(.146,2.69,.13),.151,axis)
		if j%2==0:
			_board(p+axis.y*.21,Vector3(.087,.516,1.473),.185,axis)

func hay() -> void:
	_turned(Vector3.ZERO,[Vector2(1.37,0.),Vector2(1.66,1.),Vector2(1.83,1.56),
			Vector2(1.46,2.),Vector2(.644,3.37),Vector2(.32,3.63),Vector2(0,3.74)],.38)
	_board(Vector3(.0,2.1,0),Vector3(.138,4.2,.14),.12)
	# Uneven fringe and poles weighed over the crown.
	for i in 118:
		var b := Basis(Vector3.UP,i*TAU/118.)
		var t := 1.53+.13*sin(i*3.48)
		_board(b.z*1.632+Vector3.UP*(t-.46),Vector3(.115,1.57,.14),.365+.094*cos(i*8.371),
				b*Basis(Vector3.RIGHT,.221))
		if i%14 == 1:
			_timber(b.z*1.95+Vector3.UP*1.37,b.z*.32+Vector3.UP*3.92,.082,TIMBER)


func fence() -> void:
	for i in 4:
		var x := (i-1.5)*2.
		var tilt := Basis(Vector3.BACK,.056*cos(i*3.85))
		_board(Vector3(x,.66,0),Vector3(.168,1.36,.158),.13,tilt)
	for i in 2:
		_board(Vector3(.0,.37+.603*i,.067),Vector3(6.,.097,.066),.084)
	for i in 29:
		if wartime and i in [3,4,19]:
			continue
		var b := Basis(Vector3.BACK, (.26 if wartime and i==5 else .036)*cos(i*3.1))
		_board(Vector3((i-14)*.196,.663,.13),Vector3(.147,1.21+.11*sin(i*1.3),.054),
				.132+.04*sin(i*88.),b)


func wash() -> void:
	for i in [-1,1]:
		_board(Vector3(i*2.7,.995,0),Vector3(.084,1.99,.084),EDGE)
	for j in 4:
		var a := Vector3((j-2.)*1.35,1.74+.05*(j-2.)*(j-2.),0)
		var b := Vector3((j-1.)*1.35,1.74+.05*(j-1.)*(j-1.),0)
		_timber(a,b,.016,TIMBER)
		if not wartime or j==2:
			_linen((a+b)*.5,1.11,1.24-.31*(j%3),.15,
					Basis(Vector3.BACK,atan2(b.y-a.y,1.35)),.069)
			for k in [a.lerp(b,.15),a.lerp(b,.85)]:
				_board(k,Vector3(.033,.11,.13),.18)


func birdhouse() -> void:
	_board(Vector3(0,2.16,0),Vector3(.14,4.32,.161),TIMBER)
	_board(Vector3(0,4.17,.286),Vector3(.49,.65,.396),.33)
	_board(Vector3(0,4.207,.514),Vector3(.05,.037,.27),.131)
	for i in 2:
		var s := float(i*2-1)
		_board(Vector3(s*.138,4.53,.252),Vector3(.375,.055,.65),.221,Basis(Vector3.BACK,-s*.447+.16))
	for j in 7:
		_board(Vector3(.0,4.32,.496),Vector3(.154,.071,.032),.009,Basis(Vector3.BACK,j*PI/7.))


func hives() -> void:
	for i in 3:
		var p := Vector3(1.37*(i-1),.0,.22*cos(i*3.))
		for s in [-1,1]:
			_board(p+Vector3(.274*s,.18,0),Vector3(.123,.36,.78),TIMBER)
		for j in 6:
			_board(p+Vector3(.0,.38+.115*j,0),Vector3(.77,.111,.76),.287+.032*sin(1.3*j+i))
		_board(p+Vector3(0,.468,.39),Vector3(.417,.075,.012),CHAR)
		_board(p+Vector3(0,.417,.44),Vector3(.514,.043,.15),EDGE)
		for s in [-1,1]:
			_board(p+Vector3(.225*s,1.114,0),Vector3(.55,.093,.94),.064,Basis(Vector3.BACK,-s*.35))


func pier() -> void:
	for i in 29:
		for s in [-1,1]:
			if i%7==0:
				_board(Vector3(1.87*s,.19,.301*(i-14)),Vector3(.225,1.79,.215),TIMBER)
		_board(Vector3(.0,.09,.301*(i-14)),Vector3(3.43+.06*sin(i*1.3),.19,.288),.126+.037*cos(i*2.31))
	for s in [-1,1]:
		_board(Vector3(1.87*s,.81,0),Vector3(.126,.18,8.64),TIMBER)
		_board(Vector3(1.59*s,-.218,0),Vector3(.31,.43,8.82),.076)


func skiff() -> void:
	# Sides follow a sheer line above the two points of the keel.
	for i in 12:
		var a := (i-6.)/6.
		var b := a+1./6.
		var u := Vector3(2.56*a,.18+.34*a*a,.93*(1.-a*a))
		var v := Vector3(2.56*b,.18+.34*b*b,.93*(1.-b*b))
		for k in 4:
			var start := Vector3(u.x,.022,u.z*.72).lerp(u+Vector3.UP*.43,k*.25)
			var end := Vector3(v.x,.022,v.z*.72).lerp(v+Vector3.UP*.43,k*.25)
			var top := Vector3(u.x,.022,u.z*.72).lerp(u+Vector3.UP*.43,(k+1)*.25)
			var tip := Vector3(v.x,.022,v.z*.72).lerp(v+Vector3.UP*.43,(k+1)*.25)
			for s in [-1,1]:
				var side := Vector3(1,1,s)
				_quad(start*side,end*side,tip*side,top*side,.087+.023*k)
				if k==3:
					_timber(tip*side,top*side,.097,.18)
		if i in [2,6,9]:
			_board(Vector3(u.x,.387,0),Vector3(.441,.088,u.z*1.844),.163)
	_board(Vector3.ZERO,Vector3(3.4,.15,.78),.081)
	_timber(Vector3(-2.01,.76,.383),Vector3(1.78,.52,-.37),.089,.227)


func hut() -> void:
	for s in [-1,1]:
		for i in 9:
			var z := (i-4.)*.555
			_timber(Vector3(2.3*s,.0,z),Vector3(-.14*s,3.,z),.131,TIMBER)
		for j in 32:
			var b := Basis(Vector3.BACK,-s*.927)
			_board(Vector3(1.09*s,1.45,(j-15.5)*.151),Vector3(3.88,.189,.147),
					.07+.047*cos(6.7*j),b)
		_board(Vector3(1.23*s,1.34,2.433),Vector3(3.84,.177,.167),EDGE,
				Basis(Vector3.BACK,-s*.913))
	_timber(Vector3(0,2.89,-2.61),Vector3(0,2.89,2.61),.18,.106)
	_timber(Vector3(0,.0,2.06),Vector3(0,2.9,2.06),.11,.151)
	_board(Vector3(.0,.98,-.3),Vector3(2.02,1.96,2.36),.022)
	_board(Vector3(.0,.28,-.38),Vector3(3.37,.55,3.84),.049)
	_vessel(Vector3(1.,.04,2.32),1.53,.22)


func hearth() -> void:
	for j in 17:
		var turn := Basis(Vector3.UP,j*TAU/17.)
		_board(turn.z*.98+Vector3.UP*.063,Vector3(.342,.249,.237),.189+.041*cos(2.8*j),
				turn*Basis(Vector3.RIGHT,.17*sin(1.2*j)))
	for j in 9:
		var b := Basis(Vector3.UP,j*2.28)
		_board(Vector3(0,.092+.018*j,0),Vector3(.91,.132,.134),CHAR,b)
	for j in 3:
		var p := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/3.)*1.51
		_timber(p,Vector3.UP*1.86,.076,EDGE)
	_timber(Vector3.UP*1.84,Vector3.UP*.81,.021,IRON)
	_turned(Vector3.UP*.58,[Vector2(.188,0),Vector2(.314,.16),Vector2(.305,.4),Vector2(.252,.392),
			Vector2(.164,.067)],.048)


func dugout() -> void:
	# A low earth-covered roof. The cut logs form a shallow entry recess.
	_logs(3.48,2.87,1.49,8,.084)
	_roof(3.76,3.25,1.53,.618)
	_door(Vector3(-.45,0,3.12),1.16,1.55,true)
	_window(Vector3(1.63,.851,2.976),0.,true,.03)
	_timber(Vector3(2.55,1.52,-.66),Vector3(2.55,3.4,-.66),.209,IRON)
	for i in 31:
		_board(Vector3((i-15)*.249,1.977,.0),Vector3(.276,.345+.17*cos(i*2.46),3.64),.084)
	for s in [-1,1]:
		for j in 8:
			_board(Vector3(-.45+s*.86,.096+.191*j,3.607),Vector3(.221,.189,1.396),.136)
		_board(Vector3(.0,1.873,2.49*s),Vector3(7.43,.166,2.25),.11,Basis(Vector3.RIGHT,s*.22))


func logs() -> void:
	for i in 5:
		for j in 5-i:
			var y := .205+.341*i
			var z := (j+.5*i-2.)*.412
			_turn_profile(Vector3(-3.45-.21*cos(1.82*i+j),y,z),
					PackedVector2Array([Vector2(0,.0),Vector2(.21,0.),Vector2(.17,6.81+.166*sin(i+j)),
					Vector2(0,6.81+.166*sin(i+j))]),PackedFloat32Array([1.,.44,.879]),1.,.19,
					Basis(Vector3.FORWARD,PI*.5))


func beds() -> void:
	for i in 6:
		_board(Vector3(.0,.006,(i-2.5)*.63),Vector3(8.,.181,.55),.067)
		for j in 15:
			var p := Vector3((j-7)*.528,.121,(i-2.5)*.63)
			for k in 6:
				var rot := Basis(Vector3.UP,(k+j/7.)*TAU/6.)
				_board(p+rot.z*.091,Vector3(.13,.25+.065*sin(i*j+k),.028),
						.16+.065*sin(i+j+k),rot*Basis(Vector3.RIGHT,.52+.29*sin(i+j+k)))

func fallen() -> void:
	_turn_profile(Vector3(-6.48,.46,0),PackedVector2Array([Vector2(0,0),Vector2(.44,0),
			Vector2(.12,12.44),Vector2(.03,12.67)]),PackedFloat32Array([1.,.51,.91]),1.,.124,
			Basis(Vector3.FORWARD,PI*.5))
	for i in 21:
		var s := float(i%2*2-1)
		var base := Vector3(-5.3+.535*i,.446,0.)
		_timber(base,base+Vector3(.229,.29+.82*absf(sin(i)),s*.78),.081,.089)
	for j in 15:
		var turn := Basis(Vector3.RIGHT,j*TAU/15.)
		_timber(Vector3(-6.42,.51,0.),Vector3(-6.98,.21,0.)+turn.y*1.67,.227,.071)


func well() -> void:
	for j in 6:
		_board(Vector3(.0,.121+j*.184,0),Vector3(1.99,.179,1.52),.14)
	for i in [-1,1]:
		_board(Vector3(.81*i,1.41,.0),Vector3(.164,2.82,.151),TIMBER)
		_board(Vector3(.0,2.51,.51*i),Vector3(2.17,.145,1.19),EDGE,Basis(Vector3.RIGHT,i*.436))
	_board(Vector3(0,1.71,0),Vector3(2.04,.23,.23),.13)
	_vessel(Vector3(.22,1.15,.42),1.65,.18)
