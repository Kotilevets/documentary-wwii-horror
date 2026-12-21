extends Node3D
## The apple tree occupies the spot of the middle pip. The fruiting spurs
## all end at real stems, including the three low apples by the path.
const BARK := preload("res://assets/textures/pbr/bark/albedo.png")
const RELIEF := preload("res://assets/textures/pbr/bark/normal.png")
const GRAIN := preload("res://assets/textures/procedural/foliage_albedo.png")
const WOOD := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void fragment() {
	float age=texture(grain,UV*.55).r;
	float plate=texture(bark,UV).r;
	float ridges=texture(bark,UV*vec2(2.,1.24)+.1*age).r;
	float tone=clamp(plate*5.45+ridges*1.72,.23,1.58);
	vec3 old=mix(vec3(.096,.056,.031),vec3(.183,.151,.117),age);
	float moss=COLOR.g*smoothstep(.15,.55,age+.6*ridges);
	ALBEDO=mix(old,vec3(.091,.123,.039),moss)*tone*COLOR.r;
	NORMAL_MAP=texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=.85;
	ROUGHNESS=.94;
	SPECULAR=.21;
}"""
const LEAF := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float wind_time;
varying vec3 tint;
void vertex() {
	vec3 p=MODEL_MATRIX[3].xyz;
	float phase=dot(p,vec3(3.21,1.34,.83));
	float gust=sin(phase+2.01*wind_time)+.42*cos(2.41*phase-3.13*wind_time);
	float tip=sin(23.6*phase+5.27*wind_time);
	VERTEX.y+=UV.x*UV.x*(.089*gust+.043*tip+.054*UV.y*tip);
	VERTEX.z+=.048*UV.x*gust;
	float warm=.5+.5*cos(24.2*phase+p.x*11.8);
	float light=.64+.48*smoothstep(1.8,4.2,p.y)+.12*sin(10.3*p.z+phase);
	tint=mix(vec3(.047,.139,.019),vec3(.24,.35,.042),warm*warm)*light;
}
void fragment() {
	if (!FRONT_FACING) NORMAL=-NORMAL;
	float d=abs(UV.y);
	float age=texture(grain,UV*vec2(.31,.11)).r;
	float fine=texture(grain,UV*vec2(2.8,.91)).r;
	float branch=abs(fract(UV.x*7.7-d*(1.12-.33*d)+.5)-.5);
	float detail=1.-smoothstep(.006,.032,fwidth(UV.x));
	float mid=(1.-smoothstep(.017,.062,d))*.54;
	float veins=(1.-smoothstep(.012,.065,branch))*(1.-d)*.41;
	float rim=.09*smoothstep(.91,1.,d);
	vec3 green=tint*(.64+.24*age+.19*fine+.21*UV.x);
	green=mix(green,vec3(.49,.53,.126),detail*(rim+veins+mid));
	ALBEDO=green;
	BACKLIGHT=green*.68;
	EMISSION=green*.112;
	ROUGHNESS=.52;
	SPECULAR=.27;
}"""
const SKIN := """
shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void fragment() {
	// Streaks in the blush run from the stem to the blossom end.
	float a=UV.x*6.2831853;
	float bloom=texture(grain,UV*vec2(3.,1.3)).r;
	float p=UV.x+.004*sin(UV.y*19.+a*7.)+.006*bloom;
	float stripe=texture(grain,vec2(p*4.,UV.y*.23)).r;
	float speck=texture(grain,UV*vec2(11.,6.)).r;
	float shoulder=sin(UV.y*3.14159265);
	float blush=.33+.22*cos(a+.79)+.18*shoulder+.15*(.6-UV.y)
			+.064*sin(a*13.+bloom*3.)+.39*(stripe-.31)+.17*(bloom-.38);
	vec3 yellow=mix(vec3(.35,.38,.034),vec3(.93,.552,.071),smoothstep(.04,.31,blush));
	vec3 ruby=mix(vec3(.81,.106,.017),vec3(.42,.014,.008),smoothstep(.39,.91,blush));
	vec3 skin=mix(yellow,ruby,smoothstep(.23,.52,blush))*(.84+.23*speck+.15*bloom);
	// Pale lenticels; fade them out as a cell shrinks below a few pixels.
	vec2 grid=UV*vec2(78.,37.);
	vec2 cell=floor(grid);
	vec2 rng=fract(sin(vec2(dot(cell,vec2(41.7,99.3)),dot(cell,vec2(71.1,29.3))))*4582.7);
	float dot_size=length(fract(grid)-(.12+.76*rng));
	float pores=(1.-smoothstep(.029,.092,dot_size))*step(.57,rng.x);
	skin=mix(skin,vec3(.93,.737,.393),pores*.68*(1.-smoothstep(.18,.61,fwidth(grid.x))));
	float crown=1.-smoothstep(.08,.31,shoulder+.069*bloom);
	float star=smoothstep(.0,.065+.019*cos(5.*a),UV.y);
	skin=mix(skin,vec3(.245,.148,.029),crown*.77);
	vec3 paint=mix(vec3(.061,.026,.008),skin,star)*COLOR.rgb;
	ALBEDO=paint*(.56+.43*smoothstep(.03,.80,UV.y));
	ROUGHNESS=.23+.15*speck+.32*crown;
	SPECULAR=.53;
	EMISSION=paint*.028;
}"""

const LOW_APPLE := Vector3(.65,1.76,-1.27)
const SECOND_APPLE := Vector3(.427,1.874,-1.164)
var fruit := Node3D.new()
var second := Node3D.new()
var trunk := Vector3(-.057,1.1,.041)
var _rng := RandomNumberGenerator.new()
var _wood_skin := ShaderMaterial.new()
var _bark := SurfaceTool.new()
var _vertex := 0
var _foliage := ShaderMaterial.new()
var _fruit_skin := ShaderMaterial.new()
var _leaves: Array[Transform3D] = []
var _apples: Array[Transform3D] = []
var _rich := true


func build(quality: int) -> void:
	_rng.seed = 604795
	_rich = quality>0
	var wood := _wood_skin
	wood.shader = Shader.new()
	wood.shader.code = WOOD
	wood.set_shader_parameter("bark",BARK)
	wood.set_shader_parameter("relief",RELIEF)
	wood.set_shader_parameter("grain",GRAIN)
	_foliage.shader = Shader.new()
	_foliage.shader.code = LEAF
	_foliage.set_shader_parameter("grain",GRAIN)
	_fruit_skin.shader = Shader.new()
	_fruit_skin.shader.code = SKIN
	_fruit_skin.set_shader_parameter("grain",GRAIN)
	_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bark.set_material(wood)
	_woodwork()
	_near_branch()
	_windfalls()
	var scaffold := MeshInstance3D.new()
	scaffold.name = "Scaffold"
	scaffold.mesh = _bark.commit()
	add_child(scaffold)
	_bark.clear()
	_instances("Crown",_blade(),_leaves)
	_instances("Apples",_apple_mesh(20 if _rich else 13,14 if _rich else 9),_apples)
	_leaves.clear()
	_apples.clear()
	sample(0.,true)


func sample(t: float, still: bool) -> void:
	_foliage.set_shader_parameter("wind_time",0. if still else t)


func _instances(label: String, mesh: Mesh, poses: Array[Transform3D]) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	var field := MultiMeshInstance3D.new()
	field.name = label
	field.multimesh = batch
	add_child(field)


func _r(a: float,b: float) -> float:
	return _rng.randf_range(a,b)


func _dir(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))


# Parallel transport keeps the ridges of the bark continuous around bends.
func _wood(path: Array[Vector3], widths: Array, n := 7) -> void:
	var edge := Vector3.RIGHT
	var len := _r(0.,1.)
	var seed := _r(0.,TAU)
	var repeats := maxf(1.,roundf(float(widths[0])*11.))
	for i in path.size():
		var p := path[i]
		var axis := path[maxi(0,i-1)].direction_to(path[mini(i+1,path.size()-1)])
		if absf(edge.dot(axis))>.97:
			edge = Vector3.FORWARD if absf(axis.z)<.88 else Vector3.UP
		edge = edge.slide(axis).normalized()
		var lateral := axis.cross(edge)
		var radius: float = widths[i]
		if i:
			len += path[i-1].distance_to(p)*1.26
		var b := _vertex
		_vertex += n+1
		for j in range(n+1):
			var u := float(j)/n
			var a := u*TAU
			var normal := edge*cos(a)+lateral*sin(a)
			var theta := a*5.+len*.77+seed
			var undulate := .049*sin(theta)+.031*sin(3.*a+seed-len)+.019*cos(9.*a+1.23*len)
			var tint := .87+.12*sin(theta)+.064*cos(a*3.+seed)
			_bark.set_color(Color(tint,1.-smoothstep(.12,1.,p.y),0.))
			_bark.set_uv(Vector2(u*repeats,len))
			_bark.set_normal(normal)
			_bark.set_tangent(Plane(axis.cross(normal),1.))
			_bark.add_vertex(p+normal*(radius*(1.+undulate)))
			if i and j:
				var k := b+j
				for at in [k-n-2,k-1,k,k,k-n-1,k-n-2]:
					_bark.add_index(at)


func _woodwork() -> void:
	_wood([Vector3(0,-.091,0),Vector3(-.024,.08,.008),Vector3(-.051,.25,.013),
			Vector3(-.105,.52,.011),Vector3(-.113,.74,.018),Vector3(-.097,.916,.028),
			trunk,Vector3(.003,1.29,.062),Vector3(.112,1.49,.082),Vector3(.19,1.68,.112),
			Vector3(.265,1.94,.054),Vector3(.231,2.18,-.116),Vector3(.219,2.48,-.205)],
			[.327,.271,.213,.174,.161,.163,.168,.184,.146,.119,.101,.082,.057],26)
	for i in 9:
		var theta := .696*i+_r(-.18,.18)
		var v := _dir(theta)
		var w := _dir(theta+.49)
		var h := _r(.78,1.23)
		var p := v*.39+w*.041
		_wood([v*.063+Vector3(-.047,_r(.32,.54),.02),v*.18+Vector3.UP*.14,p,
				v*.56+w*.11-Vector3.UP*.011,_dir(theta-.122)*h-Vector3.UP*.064],
				[.105,.128,.077,.049,.006],10)
		_wood([p,w*.55-Vector3.UP*.01,w*.74-Vector3.UP*.047],[.048,.032,.006],6)
	# Opposing leaders. Outer laterals have settled under the crop.
	var fork := Vector3(-.012,1.246,.051)
	var l := Vector3(-.619,1.982,.143)
	var m := Vector3(-.399,2.596,.454)
	var r := Vector3(.875,2.185,.14)
	var f := Vector3(.22,2.42,-.19)
	_wood([fork,Vector3(-.239,1.509,.088),Vector3(-.452,1.698,.091),l,
			Vector3(-.546,2.211,.222),m,Vector3(-.541,2.986,.512)],
			[.138,.118,.098,.098,.084,.057,.027],16)
	_wood([Vector3(.163,1.658,.098),Vector3(.418,1.849,.102),Vector3(.707,2.029,.095),r,
			Vector3(1.035,2.452,.262),Vector3(1.16,2.629,.447)],
			[.099,.091,.083,.073,.052,.03],13)
	# Each lateral fans into shorter leafy shoots on both sides.
	_arm(l,Vector3(-1.28,2.137,.195),Vector3(-1.87,2.095,.385),.073)
	_arm(l,Vector3(-.99,2.184,-.509),Vector3(-1.48,2.193,-1.046),.069)
	_arm(l,Vector3(-.65,2.056,.982),Vector3(-.96,2.269,1.49),.066)
	_arm(m,Vector3(-1.02,2.912,.767),Vector3(-1.228,3.151,1.093),.048)
	_arm(m,Vector3(-1.20,2.889,.142),Vector3(-1.666,3.042,.024),.045)
	_arm(m,Vector3(-.477,3.401,.531),Vector3(-.565,3.802,.478),.051)
	_arm(r,Vector3(1.442,2.489,.186),Vector3(1.861,2.377,.327),.06)
	_arm(r,Vector3(1.433,2.203,-.376),Vector3(1.716,2.247,-.711),.067)
	_arm(r,Vector3(1.096,2.65,.45),Vector3(1.234,2.85,1.176),.05)
	_arm(r,Vector3(1.056,2.909,-.038),Vector3(1.238,3.226,.298),.056)
	_arm(f,Vector3(-.512,2.532,-.857),Vector3(-.591,2.39,-1.602),.059)
	_arm(f,Vector3(.29,2.78,-1.095),Vector3(.442,2.585,-1.757),.063)
	_arm(f,Vector3(1.019,2.918,-.745),Vector3(1.193,3.018,-1.089),.06)
	_arm(f,Vector3(.21,3.142,-.461),Vector3(.052,3.743,-.729),.053)
	_arm(f,Vector3(.65,3.045,.172),Vector3(.522,3.534,.594),.055)
	_arm(f,Vector3(-.655,2.949,-.43),Vector3(-1.056,3.32,-.788),.058)
	_arm(m,Vector3(.172,2.785,1.068),Vector3(.105,3.031,1.526),.043)
	_arm(Vector3(.18,1.698,.108),Vector3(.391,2.103,1.048),Vector3(.475,2.158,1.685),.078)

# A narrow opening at the path edge keeps the fruiting spur in view.
func _clearance(p: Vector3) -> Vector3:
	var h := smoothstep(.91,1.31,-p.z)*(1.-smoothstep(.38,.75,absf(p.x-.62)))
	var top := 4.333-.14*p.x*p.x-.165*p.z*p.z
	var lower := 1.611+h*.52
	p.y = clampf(p.y,lower,top)
	return p


func _arm(a: Vector3,joint: Vector3,end: Vector3,radius: float) -> void:
	var turn := a.direction_to(end)
	var lateral := turn.cross(Vector3.UP).normalized()
	var curve := a.lerp(joint,.56)+lateral*_r(-.113,.113)+Vector3.UP*_r(.039,.167)
	var arc := joint.lerp(end,.57)+Vector3.UP*_r(.035,.154)
	_wood([a,curve,joint,arc,end],[radius,radius*.78,radius*.61,radius*.42,.009],9)
	var phase := _r(0.,TAU)
	for i in 8:
		var az := phase+i*2.39996
		var b := curve.lerp(joint,.24+i*.36) if i<2 else (
				joint.lerp(arc,(i-2)*.34) if i<5 else arc.lerp(end,(i-4)/3.))
		var v := _dir(az)
		var aim := v*_r(.284,.512)+turn*.053
		aim.y += _r(-.16,.41)
		if end.y>2.65:
			aim.y += .109
		var c := _clearance(b+aim*.49+Vector3.UP*_r(.032,.16))
		var d := _clearance(b+aim)
		_wood([b,c,d],[.016,.0095,.003],5)
		var count := 7 if _rich else 5
		for j in count:
			var start := c.lerp(d,(j-2.)/(count-3.)) if j>1 else b.lerp(c,.127+j*.396)
			var spread := az+2.4*j
			var to := start+_dir(spread)*_r(.182,.339)+v*.078
			to.y += _r(-.136,.302)
			var bend := start.lerp(to,.53)+_dir(spread+.84)*.072+Vector3.UP*.054
			to = _clearance(to)
			bend = _clearance(bend)
			_wood([start,bend,to],[.005,.003,.00074],4)
			var pairs := 12 if _rich else 9
			for k in pairs:
				var u := (k+.91)/pairs
				var neck := start.lerp(bend,u*2.) if u<.5 else bend.lerp(to,u*2.-1.)
				var shoot := _dir(spread+k*2.39)+v*.33
				shoot.y += _r(-.81,.59)
				_leaf(neck,shoot,_r(.093,.156)*(1. if _rich else 1.24))
		if i<2 and _r(0.,1.)<.47:
			continue
		var hook := c.lerp(d,_r(.56,.99))
		if hook.z<-1.05 and absf(hook.x-.65)<.49 and hook.y<2.31:
			continue
		var pick := hook+v*.035-Vector3.UP*_r(.081,.145)
		_pome(hook,pick,_r(.034,.051),_r(-.28,.28))
		if i==5 or i==3:
			var other := c.lerp(d,.1)
			_pome(other,other-v*.043-Vector3.UP*_r(.094,.151),_r(.035,.045),.23)


func _leaf(p: Vector3, direction: Vector3, length: float, tilt := -4.) -> void:
	var tip := direction.normalized()
	var roll := _r(-1.28,1.28) if tilt< -3. else tilt
	var side := tip.cross(Vector3.UP).normalized().rotated(tip,roll)
	var face := side.cross(tip)
	var rot := Basis(tip*length,face*length,side*length*_r(.77,1.14))
	_leaves.append(Transform3D(rot,p))


# The blade is folded down its length with a narrow petiole, a lightly
# serrated outer edge and a decurved tip. Local positive X points outward.
func _blade() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_foliage)
	var segments := 9 if _rich else 6
	for i in range(segments+1):
		var u := i/float(segments)
		var wave := sin(PI*u)
		var width := .268*pow(maxf(.0,sin(PI*clampf((u-.086)/.914,.0,1.))),.77)
		width *= 1.17-.37*u+.043*cos(i*PI)
		width = maxf(.012,width) if i<segments else .003
		for j in 3:
			var v := float(j-1)
			var z := width*v
			var h := wave*.113+.24*absf(z)-u*u*.086+.22*z*(1.-2.*u)
			st.set_normal(Vector3(.17*u-.353*cos(PI*u),1.,-.24*v-.22*(1.-u*2.)).normalized())
			st.set_uv(Vector2(u,v))
			st.add_vertex(Vector3(u,h,z+.035*wave))
			if i and j:
				var b := 3*i+j
				for at in [b-4,b-1,b,b,b-3,b-4]:
					st.add_index(at)
	return st.commit()


# A bowed bough from the right fork. Young wood and a folded leaf flank
# the central apple, leaving the view from the path open beneath it.
func _near_branch() -> void:
	var base := Vector3(.69,2.018,.097)
	var elbow := Vector3(.929,2.275,-.698)
	var hook := Vector3(.657,1.989,-1.153)
	var spur := Vector3(.611,1.868,-1.238)
	var left := Vector3(.401,1.998,-1.139)
	var right := Vector3(.894,1.964,-1.156)
	_wood([base,Vector3(.793,2.145,-.223),Vector3(.935,2.23,-.512),elbow,
			Vector3(.902,2.181,-.972),Vector3(.793,2.115,-1.1),hook,spur],
			[.049,.037,.031,.023,.019,.014,.009,.005],10)
	_wood([hook,Vector3(.501,2.063,-1.149),left],[.008,.005,.0027],6)
	_wood([hook,Vector3(.809,2.001,-1.16),right],[.008,.005,.0028],6)
	_pome(spur,LOW_APPLE,.054,-.136,true)
	_pome(left,SECOND_APPLE,.045,.227,true)
	_pome(right,Vector3(.875,1.836,-1.212),.047,-.169)
	for p: Vector3 in [elbow,hook,left,right]:
		for i in 10:
			var v := _dir(2.4*i+p.x*11.)
			v.y = _r(-.31,.84)
			_leaf(p,v,_r(.084,.159))
	_leaf(spur,Vector3(-1.,-.49,-.41),.138,-.83)
	_leaf(spur,Vector3(.91,.18,-.21),.141,.94)
	_leaf(spur,Vector3(.43,-.44,.68),.109,.31)
	_leaf(spur,Vector3(.19,.62,-.43),.093,-1.18)
	_leaf(spur,Vector3(-.69,.13,.42),.134,-.43)
	_leaf(spur,Vector3(-.14,-.27,.68),.108,.21)


func _pome(branch: Vector3, center: Vector3, r: float, lean: float, feature := false) -> void:
	var rot := Basis(Vector3.BACK,lean)*Basis(Vector3.UP,.23 if center==LOW_APPLE else _r(-PI,PI))
	var pose := Transform3D(rot.scaled(Vector3.ONE*r),center)
	var stem := pose*Vector3(.068,1.39,.022)
	_wood([branch,branch.lerp(stem,.53)+Vector3(.007,.001,-.003),stem],
			[.0034,.0024,.0019],6 if feature else 4)
	if not feature:
		_stem(pose,false)
		_apples.append(pose)
		return
	var apple := fruit if center==LOW_APPLE else second
	apple.name = "LowApple" if apple==fruit else "SecondApple"
	apple.transform = Transform3D(rot,center)
	add_child(apple)
	var skin := MeshInstance3D.new()
	skin.name = "Blush"
	skin.mesh = _apple_mesh(52,36)
	skin.scale = Vector3.ONE*r
	apple.add_child(skin)
	if apple==fruit:
		var glint := OmniLight3D.new()
		glint.name = "FilteredSun"
		glint.position = center+rot*Vector3(.36,.33,-.39)
		glint.omni_range = 1.18
		glint.light_color = Color("fff0cd")
		glint.light_energy = .68
		glint.omni_attenuation = 1.32
		glint.light_specular = 1.2
		add_child(glint)
	# Keep the stem and the dried sepals on the moving fruit. Leave the
	# upper part of the spur and the patch of sunlight on the branch.
	var saved := _bark
	var start := _vertex
	_bark = SurfaceTool.new()
	_vertex = 0
	_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bark.set_material(_wood_skin)
	_stem(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),Vector3.ZERO),true)
	var thorn := Vector3.DOWN*r*.726
	for j in 5:
		var out := _dir(TAU*j/5.)
		_wood([thorn,thorn+out*.005-Vector3.UP*.008,thorn+out*.012-Vector3.UP*.01],
				[.003,.002,.00029],4)
	var stem_mesh := MeshInstance3D.new()
	stem_mesh.name = "Stem"
	stem_mesh.mesh = _bark.commit()
	apple.add_child(stem_mesh)
	_bark = saved
	_vertex = start


func _stem(pose: Transform3D, feature: bool) -> void:
	_wood([pose*Vector3(0,.57,0),pose*Vector3(-.023,1.044,0),pose*Vector3(.068,1.39,.022)],
			[.0028,.00182,.00154],8 if feature else 4)


func _windfalls() -> void:
	for p: Vector2 in [Vector2(-1.24,-.45),Vector2(-1.62,-.77),Vector2(-1.33,-.683),
			Vector2(-.73,-1.28),Vector2(.242,-.83),Vector2(1.16,-.76),Vector2(.826,-.63),
			Vector2(1.63,.127),Vector2(.81,1.097),Vector2(-.259,1.348)]:
		var r := _r(.035,.048)
		var axis := _dir(_r(0.,TAU))
		var rot := Basis(axis,_r(.71,2.44))*Basis(Vector3.UP,_r(0.,TAU))
		var pose := Transform3D(rot.scaled(Vector3.ONE*r),Vector3(p.x,r*.91,p.y))
		_stem(pose,false)
		_apples.append(pose)


# Five lobes at the blossom, broad shoulders and a recessed stem socket.
static func _surface(theta: float, u: float) -> Vector3:
	var s := maxf(.0,sin(u*PI))
	var h := -cos(u*PI)
	var lobe := cos(5.*theta+.47*h)
	var w := .983*pow(s,.83)*(1.+.119*h+.042*lobe*absf(h)+.017*cos(3.*theta+.56))
	var y := .921*h-.248*exp(-s*s*14.)*smoothstep(.0,.68,h)
	y += .156*exp(-s*s*12.)*smoothstep(.0,.7,-h)+.046*lobe*h*h*h*s
	return Vector3(cos(theta)*w,y,sin(theta)*w)


func _apple_mesh(sides: int, stacks: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_fruit_skin)
	for i in range(stacks+1):
		var u := float(i)/stacks
		for j in range(sides+1):
			var t := float(j)/sides
			var theta := t*TAU
			var normal := Vector3.DOWN if i==0 else Vector3.UP
			if i>0 and i<stacks:
				var v := _surface(theta,u+.002)-_surface(theta,u-.002)
				var h := _surface(theta+.007,u)-_surface(theta-.007,u)
				normal = v.cross(h).normalized()
			st.set_uv(Vector2(t,u))
			var light := .82+.18*smoothstep(.03,.61,u)
			st.set_color(Color(light,light,light))
			st.set_normal(normal)
			st.add_vertex(_surface(theta,u))
			if i and j:
				var b := i*(sides+1)+j
				# The top and bottom have one vertex per UV but a single
				# position. Keep one triangle per sector at each pole.
				if i>1:
					for at in [b-sides-2,b-sides-1,b]:
						st.add_index(at)
				if i<stacks:
					for at in [b,b-1,b-sides-2]:
						st.add_index(at)
	return st.commit()
