extends "res://src/rendering/approach79_ground_props.gd"
## Permanent scenery for the boy's fictional village. The sole surviving
## brick bathhouse has small, patched windows and a porch over the wash tubs.
const BRICK := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wall : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stain : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 axis;
void vertex() { local=VERTEX; axis=abs(NORMAL); }
void fragment() {
	vec2 uv=vec2(dot(local.xz,axis.zx),local.y);
	uv=mix(uv,local.xz,axis.y);
	float stone=texture(wall,uv*vec2(.73,1.14)).r;
	float streak=texture(stain,uv*vec2(.63,.128)).r;
	float chalk=texture(stain,uv*vec2(.13,.21)).g;
	float fine=texture(stain,uv*3.1).g;
	float ash=.49+.47*smoothstep(.03,.84,local.y+.44*streak);
	float wash=smoothstep(.572,.628,chalk+streak*.32+fine*.116-.064*local.y);
	vec3 clay=mix(vec3(.41,.165,.087),vec3(.482,.412,.311),smoothstep(.42,.55,stone));
	vec3 brick=mix(clay,vec3(.537,.472,.409),wash);
	brick*=clamp(.142+.88*stone+.41*streak+.36*fine,.21,1.13);
	ALBEDO=brick*COLOR.r*ash;
	SPECULAR=.16;
	ROUGHNESS=.88;
}
"""


func brick_surface() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = BRICK
	mat.set_shader_parameter("wall",preload("res://assets/textures/pbr/brick/albedo.png"))
	mat.set_shader_parameter("stain",preload("res://assets/textures/procedural/foliage_albedo.png"))
	return mat


func brickwork() -> void:
	_board(Vector3(0,1.85,0),Vector3(15,3.7,9),.77)
	_board(Vector3(0,.248,0),Vector3(15.27,.496,9.25),.59)
	for j in 3:
		_board(Vector3(0,3.46+.085*j,0),Vector3(15.13+.137*j,.081,9.13+.137*j),.88)
	for s: float in [-1.,1.]:
		for t: float in [-1.,1.]:
			_board(Vector3(7.23*s,1.93,4.23*t),Vector3(.687,3.01,.687),.99)
		for j in 7:
			if j==3 and s>0:
				continue
			# Segmented lintels and two projecting courses survive under the eaves.
			for i in 11:
				var u := float(i-5)
				var high := 2.935-u*u*.005
				_board(Vector3((j-3)*2.+u*.135,high,s*4.532),Vector3(.132,.162,.148),
						.926-.042*cos(u),Basis(Vector3.BACK,-.071*u))
		for j in 35:
			_board(Vector3((j-17)*.421,3.319,4.582*s),Vector3(.173,.21,.205),.87)
		for j in 19:
			_board(Vector3(7.561*s,3.303,(j-9)*.434),Vector3(.19,.194,.176),.92)
		for z in [-2.,.0,2.]:
			_board(Vector3(7.55*s,2.876,z),Vector3(.16,.12,1.52),.92)
		_board(Vector3(s*1.014,1.824,4.537),Vector3(.183,2.726,.152),.84)
		_board(Vector3(s*1.061,2.538,4.581),Vector3(.333,.121,.189),.92)
	_board(Vector3(4.,5.4,-.7),Vector3(.674,3.5,.638),.62)
	for j in 2:
		_board(Vector3(4.,6.93+j*.105,-.7),Vector3(.812,.087,.777),.86)


func bath_eaves() -> void:
	_roof(7.96,4.93,3.72,2.14)
	_board(Vector3(4.,7.158,-.7),Vector3(.411,.018,.397),CHAR)
	for s: float in [-1.,1.]:
		for j in 7:
			if j==3 and s>0:
				continue
			var p := Vector3((j-3)*2.,2.09,4.536*s)
			_window(p,0. if s>0 else PI,true,.024 if j%3 else .29)
			_board(p-Vector3.UP*.715,Vector3(1.21,.074,.29),.294)
			if j in [2,6]:
				_board(p+Vector3(0,.09,.19*s),Vector3(1.12,.154,.047),.129,
						Basis(Vector3.BACK,.39 if j==2 else -.21))
			elif j==1:
				for k in [-.76,.76]:
					_board(p+Vector3(0,0,.082*s),Vector3(.042,1.09,.01),.53,Basis(Vector3.BACK,k))
		for z in [-2.,.0,2.]:
			_window(Vector3(7.541*s,2.09,z),s*PI*.5,true,.024)
		_board(Vector3(s*1.41,1.46,5.67),Vector3(.163,2.92,.17),.162)
		_timber(Vector3(s*1.41,2.12,5.67), Vector3(s*.86,2.83,5.68),.124,.142)
		_board(Vector3(0,.14 if s<0 else .312,5.21 if s<0 else 4.93),
				Vector3(3.21,.25,1.46 if s<0 else .854),.146)
		# A vented timber panel under the gable. Tin straps
		# pin the rain pipe to the corner pilaster.
		for j in 7:
			_board(Vector3(7.707*s,.794+j*.385,4.023),Vector3(.161,.053,.066),.18)
		_timber(Vector3(7.712*s,.521,4.023),Vector3(7.712*s,3.596,4.023),.12,.068)
		_timber(Vector3(7.712*s,.521,4.023),Vector3(7.943*s,.227,4.023),.121,.083)
		_timber(Vector3(7.712*s,3.588,4.023),Vector3(7.712*s,3.652,4.862),.121,.079)
		for j in 26:
			_board(Vector3(7.669*s,3.72+1.005*(1.-absf((j-12.5)/13.)),(j-12.5)*.352),
					Vector3(.079,.08+2.01*(1.-absf((j-12.5)/13.)),.339),.162+.025*sin(j))
		_board(Vector3(7.724*s,4.297,0),Vector3(.057,.61,.812),CHAR)
		for j in 5:
			_board(Vector3(7.758*s,4.066+.114*j,0),Vector3(.111,.073,.801),.165,Basis(Vector3.BACK,.37*s))
		_board(Vector3(.0,3.671,4.918*s),Vector3(15.96,.122,.11),.091)
		_board(Vector3(s*1.417,.563,5.67),Vector3(.243,1.077,.248),.187)
		_board(Vector3(s*1.417,2.719,5.67),Vector3(.289,.138,.258),.234)
		_board(Vector3(s*1.418,1.119,5.67),Vector3(.283,.096,.27),.25)
	_door(Vector3(.0,.4,4.572),1.69,2.2)
	_board(Vector3(.63,1.48,4.714),Vector3(.19,.061,.092),IRON)
	for j in 13:
		_board(Vector3((j-6)*.26,3.021,5.18),Vector3(.253,.133,1.71),.079+.024*cos(j),
				Basis(Vector3.RIGHT,.24))
	_board(Vector3(0,2.739,5.996),Vector3(3.501,.137,.107),.129)
	for j in 2:
		var p := Vector3(2.33+j*1.17,.0,5.14)
		_turned(p,[Vector2(.44,0),Vector2(.523,.61),Vector2(.481,.61),Vector2(.426,.061),Vector2(0,.06)],.154)
		for h in [.161,.498]:
			_turned(p,[Vector2(.448+h*.134,h),Vector2(.454+h*.134,h+.044)],IRON)
		_board(p+Vector3(.12,.619,0),Vector3(.173,.061,1.32),.198,Basis(Vector3.UP,-.31))


func school_bell() -> void:
	# A short length of rail hangs from a wire beside the washhouse.
	for s: float in [-1.,1.]:
		_board(Vector3(.56*s,1.16,0),Vector3(.108,2.32,.11),.116)
		_timber(Vector3(.56*s,1.83,0),Vector3(.22*s,2.23,0),.074,.146)
	_board(Vector3(0,2.23,0),Vector3(1.37,.142,.149),.127)
	_timber(Vector3(0,2.29,.061),Vector3(0,1.875,0),.017,IRON)
	_board(Vector3(0,1.411,0),Vector3(.025,.943,.131),.079)
	_board(Vector3(0,1.411,-.073),Vector3(.151,.943,.022),.041)
	_board(Vector3(0,1.411,.073),Vector3(.069,.943,.028),.158)
	_timber(Vector3(-.571,1.51,.077),Vector3(-.567,1.28,.181),.019,.15)
	_timber(Vector3(-.57,1.29,.173),Vector3(-.45,.82,.162),.038,.106)


func ring_scar() -> void:
	var edges := PackedVector3Array()
	for i in 23:
		var a := TAU*i/22.
		var y := 1.16+.106*sin(a)
		var bark := .203*1.27-.159*y/9.7
		var stem := Vector3(.38*y/9.7,y,.1*y/9.7)
		var ring := Vector3.BACK.rotated(Vector3.UP,-.66+.39*cos(a))
		edges.append(stem+ring*(bark+.002))
		if i>0:
			_timber(edges[i-1],edges[i],.023,.043)


func crossing() -> void:
	# Two longitudinal wheel tracks and a mixture of dark and freshly
	# replaced boards. The collision surface stays flush with the road.
	for j in 11:
		_board(Vector3((j-5)*.913,-.264,0),Vector3(.242,.301,14.05),.068)
	for j in 59:
		var z := (j-29)*.238
		var mended := j in [7,11,12,16,36,37,48,53]
		var tone := .29 if mended else .12+.035*cos(j*2.347)
		_board(Vector3(0,-.046,z),Vector3(9.68+.171*cos(j),.13,.231),tone)
		for x in [-.86,.86]:
			_board(Vector3(x,.026,z),Vector3(.47,.021,.231),tone*.63)
	for s: float in [-1.,1.]:
		var x := 4.75*s
		for j in 8:
			var z := (j-3.5)*2.
			_board(Vector3(x,.048,z),Vector3(.177,2.19,.176),.104)
			if j<7:
				_timber(Vector3(x,.24,z),Vector3(x,.94,z+2.),.083,.095)
			if j%2==1 and s>0:
				_board(Vector3(0,-.437,z),Vector3(9.77,.231,.215),.081)
		for y in [.31,1.02]:
			_board(Vector3(x,y,0),Vector3(.135,.139,14.36),.148)
		_board(Vector3(x*.946,.076,0),Vector3(.237,.18,14.21),.091)


func awning() -> void:
	# Four posts and an open lean-to. Leave room under it to walk from
	# the salvaged desks to the wall with the practice letters.
	for s: float in [-1.,1.]:
		for t: float in [-1.,1.]:
			var h := 2.95-.343*t
			_board(Vector3(s*3.74,h*.5,t*2.32),Vector3(.184,h,.183),.089)
			_timber(Vector3(s*3.74,h-.73,t*2.32),Vector3(s*3.05,h-.08,t*2.32),.135,.121)
		_board(Vector3(0,2.94-.343*s,2.32*s),Vector3(8.06,.165,.19),.122)
	for j in 34:
		var x := (j-16.5)*.246
		_board(Vector3(x,3.088,0),Vector3(.24,.127,5.66),.143+.037*cos(j),Basis(Vector3.RIGHT,.147))
	for j in 10:
		_board(Vector3(.0,.166+j*.197,-2.36),Vector3(7.42,.19,.09),.104+.034*cos(j))
	_board(Vector3(0,1.41,-2.246),Vector3(2.82,1.04,.074),.021)
	_board(Vector3(.0,.866,-2.18),Vector3(2.99,.076,.24),.135)
	for j in 6:
		_board(Vector3(j*.081,.923,-2.143),Vector3(.021,.022,.098),.64,Basis(Vector3.UP,.23*cos(j)))


func _chalk(x: float, sequence: Array) -> void:
	for i in range(2,sequence.size(),2):
		var a := Vector3(x+sequence[i-2],1.13+sequence[i-1],-2.198)
		var b := Vector3(x+sequence[i],1.13+sequence[i+1],-2.198)
		_timber(a,b,.023+.005*cos(i),.652+.059*sin(i*1.72))


func first_sticks() -> void:
	# Nyura's two sticks beside the same strokes joined with a third.
	for x in [-.76,.11]:
		_chalk(x,[0.,.0,.021,.573])
		_chalk(x,[.39,.02,.37,.571])
	_chalk(.11,[.013,.29,.39,.281])


func first_name() -> void:
	# The next time Kolya crosses the water, the chalk spells НЮРА.
	_chalk(-1.11,[0.,.0,.013,.572])
	_chalk(-1.11,[.382,.02,.369,.57])
	_chalk(-1.11,[.017,.29,.391,.281])
	_chalk(-.57,[.021,.001,.012,.559])
	_chalk(-.57,[.012,.263,.173,.278])
	_chalk(-.57,[.328,.574,.211,.493,.182,.34,.189,.111,.276,.021,.418,.012,
			.513,.079,.551,.301,.511,.498,.421,.563,.319,.577])
	_chalk(.159,[0.,.011,-.008,.55,.229,.567,.317,.512,.353,.406,.319,.331,.238,.29,.017,.278])
	_chalk(.652,[0.,.01,.227,.571,.483,.015])
	_chalk(.652,[.105,.203,.391,.211])


func teacher_table() -> void:
	_trestle(1.4,.8,.737)


func exercise_book() -> void:
	var rot := Basis(Vector3.UP,.12)
	_board(Vector3(.0,.008,0),Vector3(.428,.013,.302),.094,rot)
	for i in [-1.,1.]:
		_board(rot.x*(i*.105)+Vector3.UP*.021,Vector3(.202,.013,.279),.58,rot)
		for j in 12:
			_board(rot*Vector3(i*.11,.028,(j-5.5)*.018),Vector3(.157,.002,.0016),.132,rot)
	_board(Vector3(.15,.039,.037),Vector3(.014,.014,.172),.089,Basis(Vector3.UP,.31))


func letters() -> void:
	# Torn, rain-stained strips. Neither of the names is documentary.
	for i in 4:
		var b := Basis(Vector3.UP,.085*cos(i))
		var p := Vector3(.012*cos(i),.003,(i-1.5)*.069)
		_board(p,Vector3(.229,.004,.067),.437+.084*cos(2.17*i),b)
		for j in 9:
			var x := (j-4)*.025
			_board(p+b*Vector3(x,.0,.033),Vector3(.024,.003,.008+.005*sin(j*i)),.47,b)
			_board(p+b*Vector3(x,.0025,.001+.002*sin(i+j*4.2)),Vector3(.023,.002,.003+.002*cos(j)),.054,b)


func plank_pile() -> void:
	for i in 12:
		var p := Vector3(-.2*cos(i),.064+.106*i,.111*cos(2.473*i))
		_board(p,Vector3(4.6-.4*sin(i),.098,.361),.156+.047*cos(i*2.47),Basis(Vector3.UP,.065*sin(i)))
	for i in 3:
		_timber(Vector3(.71-i*.26,.036,.94),Vector3(.64-i*.27,1.39,.19),.173,.224)


func windfall() -> void:
	# Small fruit in the grass under the one remaining apple tree.
	for i in 24:
		var c := Vector3.RIGHT.rotated(Vector3.UP,i*2.397)*(1.12+.66*cos(i*5.36))
		c.y = .043
		var tint := Color(.386,.046,.017) if i%3 else Color(.338,.283,.039)
		for j in 8:
			var a := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/8.)
			var b := Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/8.)
			for k in 5:
				var t := PI*k/5.
				var u := PI*(k+1)/5.
				var p := c+(a*sin(t)+Vector3.UP*cos(t))*.051
				var q := c+(b*sin(t)+Vector3.UP*cos(t))*.051
				var r := c+(b*sin(u)+Vector3.UP*cos(u))*.051
				var d := c+(a*sin(u)+Vector3.UP*cos(u))*.051
				_surface.set_color(tint*clampf(1.06-k*.131,.38,1.))
				for vertex: Vector3 in [p,r,q,p,d,r]:
					_surface.set_normal((vertex-c).normalized())
					_surface.add_vertex(vertex)
