extends "res://src/rendering/camp_clearing.gd"
## Same ground, pine trunks and footpaths. The roof has fallen into a hollow
## behind the threshold. Only the low courses of the walls still hold soil.
const LOAM := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying float height;
void vertex() {height=VERTEX.y;}
void fragment() {
	float clod=texture(soil,UV*.63).r;
	float grit_value=texture(grit,UV*1.27).r;
	float age=texture(soil,UV*.095+vec2(.13*grit_value)).r;
	float lane=smoothstep(.15,.83,COLOR.r+2.6*(clod-.079));
	float bank=smoothstep(5.1,6.6,UV.y)*(1.-smoothstep(8.9,10.5,UV.y))*(1.-smoothstep(3.,4.7,abs(UV.x)));
	vec3 dry=vec3(.195,.133,.079)*(.44+grit_value*2.7);
	vec3 moss=mix(vec3(.045,.054,.021),vec3(.136,.161,.044),smoothstep(.043,.13,age));
	vec3 base=mix(moss,dry,clamp(lane+bank*.26,0.,1.));
	base*=clamp(.19+clod*8.,.31,1.56)*(.52+.56*COLOR.g);
	ALBEDO=base*mix(1.,.28,bank*(1.-smoothstep(-.36,.1,height)));
	ROUGHNESS=.96;
}
"""
const FIELD := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float wind_time;
varying float vigor;
void vertex() {
	vec3 root=MODEL_MATRIX[3].xyz;
	float bend=UV.x*UV.x;
	float wave=sin(root.z*1.41+root.x*.94-1.82*wind_time);
	float gust=.63*wave+.19*sin(root.x*3.47+wind_time*3.39)+.18*sin(root.z*4.84+wind_time*2.65);
	vec3 shift=vec3(.062*gust,-.004*gust*gust,.019*wave);
	VERTEX+=bend*(shift*mat3(MODEL_MATRIX));
	vigor=.93+.16*sin(.77*root.x+1.6*root.z)+.115*cos(3.21*root.x+2.1*root.z);
}
void fragment() {
	vec3 c=COLOR.rgb;
	if(UV.y<.5) c*=vec3(.69,1.17,.42);
	ALBEDO=c*vigor;
	BACKLIGHT=c*.53;
	EMISSION=c*.119;
	ROUGHNESS=.92;
}
"""
const WEATHER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool masonry;
varying vec3 pos;
varying float slope;
void vertex() {
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	slope=(MODEL_NORMAL_MATRIX*NORMAL).y;
}
void fragment() {
	vec2 xz=pos.xz+pos.y*vec2(.61,.85);
	float lichens=texture(grit,xz*.87).r;
	float rough=texture(grit,xz*5.1).r;
	float broad=texture(bark,xz*.45).r;
	float cover=clamp(slope*.3+.13+lichens*1.22+broad*1.41+rough*.94,0.,1.);
	float green=smoothstep(.695,.88,cover);
	vec3 base;
	float cut=COLOR.g;
	if(masonry) {
		base=vec3(.155,.146,.119)*(.52+lichens*1.62+rough*.81)*(.48+COLOR.r*4.);
	} else {
		float stem=texture(bark,UV*vec2(1.2,.89)).r;
		float grain=texture(wood,UV*vec2(1.72,.47)).r;
		float r=length(UV);
		float ring=sin(63.*r+2.7*rough+sin(25.*r));
		float crack=abs(sin(atan(UV.x,UV.y+.00001)*4.+rough*.41));
		float sawn=.74+.22*ring-.38*step(crack,.11)*smoothstep(.25,.97,r);
		float tone=mix(.17+stem*6.,sawn+rough*.89,step(.9,cut));
		tone=mix(tone,.26+3.3*grain,step(.36,cut)*step(cut,.65));
		base=mix(vec3(.138,.083,.05),vec3(.211,.163,.098),cut)*tone*COLOR.r;
	}
	vec3 lichen=mix(vec3(.049,.065,.016),vec3(.192,.219,.067),smoothstep(.115,.298,rough));
	base=mix(base,lichen,green*.92);
	ALBEDO=base*(.72+.28*smoothstep(-.19,.73,pos.y));
	ROUGHNESS=.94;
}
"""
const STONE := preload("res://assets/textures/pbr/stone/albedo.png")
const PLANK := preload("res://assets/textures/pbr/planks/albedo.png")


func assemble(screen: SubViewportContainer, still: bool, quality: int) -> void:
	_rng.seed = 53187
	_still = still
	_rich = quality>0
	_wind = _material(FIELD)
	# sample() also sets the time of the ferry smoke material, never placed here.
	_smoke = _material(PUFF)
	_grade = _material(River.FILM)
	screen.material = _grade
	camera.near = .022
	camera.far = 110.
	add_child(camera)
	camera.current = true
	_light()
	_ground()
	var ground := _material(LOAM)
	ground.set_shader_parameter("soil",SOIL)
	ground.set_shader_parameter("grit",GRIT)
	$Footpaths.material_override = ground
	_trees()
	var wood := $Pines.mesh.surface_get_material(0) as ShaderMaterial
	wood.shader.code = TIMBER.replace("COLOR.rgb * clamp","COLOR.rgb * vec3(1.,.77,.57) * clamp")
	_thicket()
	_rng.seed = 60011
	_shelter()
	_foundations()
	_meadow()
	sample(0.)


func live(t: float, _line: int, _speech: float) -> void:
	# The inherited camp has no residents or washing here.
	sample(t)


func _trail(x: float,z: float) -> float:
	var lane := absf(x+.19*sin(z*1.25))+.49*maxf(0.,-z-6.64)
	return minf(super(x,z)+.41,lane*1.43+.23+.115*sin(3.1*z))


func _land(x: float,z: float) -> float:
	var ground := super(x,z)
	if z<5.04 or z>10.9 or absf(x)>4.95:
		return ground
	var flank := smoothstep(.83,1.68,absf(x))*(1.-smoothstep(3.26,4.91,absf(x)))
	var apron := smoothstep(5.71,7.23,z)*(1.-smoothstep(8.48,10.9,z))
	var throat := (1.-smoothstep(.81,1.19,absf(x)))*smoothstep(5.06,6.94,z)
	var pit := (1.-smoothstep(1.23,2.96,absf(x)))*smoothstep(6.54,7.69,z)
	var back := smoothstep(8.15,9.73,z)*(1.-smoothstep(9.73,10.88,z))
	ground += flank*apron*(.56+.156*cos(5.13*x+z)+.11*sin(z*4.61))
	ground += back*(1.-smoothstep(2.42,4.9,absf(x)))*.32
	ground -= maxf(throat,pit)*.626*(1.-smoothstep(7.46,9.27,z))
	return ground


func _weather(stone: bool) -> ShaderMaterial:
	var mat := _material(WEATHER)
	mat.set_shader_parameter("masonry",stone)
	mat.set_shader_parameter("grit",STONE)
	mat.set_shader_parameter("wood",PLANK)
	mat.set_shader_parameter("bark",BARK)
	return mat


func _wood_vertex(p: Vector3,n: Vector3,uv: Vector2,fade: float,cut: float) -> void:
	_st.set_uv(uv)
	_st.set_color(Color(fade,cut,0.))
	_st.set_normal(n)
	_st.add_vertex(p)


# The torn end is one irregular ring shared between the bark and the end
# grain. Split stumps expose longer fibres. Flattened logs form the treads.
func _log(a: Vector3,b: Vector3,r: float,torn := false,plank := false) -> void:
	var axis := a.direction_to(b)
	var out := axis.cross(Vector3.UP).normalized() if absf(axis.y)<.9 else Vector3.RIGHT.slide(axis).normalized()
	var along := a.distance_to(b)*.69
	var n := 16 if plank else 14
	var side := .46 if plank else .0
	var fade := _r(.64,.99)
	var phase := _r(0.,TAU)
	var ring := PackedVector3Array()
	var normals := PackedVector3Array()
	var ends := PackedVector3Array()
	var cuts := PackedVector2Array()
	for i in n:
		var theta := TAU*i/n
		var point := Vector2(cos(theta),sin(theta))
		if plank:
			point /= maxf(absf(point.x),absf(point.y))*.93+.07
		var radial := out*point.x+axis.cross(out)*point.y
		var distance := r*(.96+.037*sin(5.*theta+phase)+.045*cos(3.*theta))
		ring.append(radial*distance*Vector3(1.,.34,1.) if plank else radial*distance)
		normals.append(radial.normalized())
		cuts.append(point)
		var rot := (_r(-1.43,1.83) if torn else _r(-.17,.17))*r
		ends.append(b+axis*rot+ring[i]*.95)
	for i in n:
		var j := (i+1)%n
		var u := float(i)/n+phase
		var v := float(i+1)/n+phase
		var p := a+ring[i]
		var q := a+ring[j]
		_wood_vertex(p,normals[i],Vector2(u,along),fade,side)
		_wood_vertex(ends[i],normals[i],Vector2(u,0.),fade,side)
		_wood_vertex(ends[j],normals[j],Vector2(v,0.),fade,side)
		_wood_vertex(ends[j],normals[j],Vector2(v,0.),fade,side)
		_wood_vertex(q,normals[j],Vector2(v,along),fade,side)
		_wood_vertex(p,normals[i],Vector2(u,along),fade,side)
		_wood_vertex(a,-axis,Vector2.ZERO,fade,1.)
		_wood_vertex(p,-axis,cuts[i],fade,1.)
		_wood_vertex(q,-axis,cuts[j],fade,1.)
		_wood_vertex(b,axis,Vector2.ZERO,fade,1.)
		_wood_vertex(ends[j],axis,cuts[j],fade,1.)
		_wood_vertex(ends[i],axis,cuts[i],fade,1.)


func _shelter() -> void:
	_begin(_weather(false))
	for side: int in [-1,1]:
		var sill := Vector3(side*.99,-.076,6.18)
		var rear := Vector3(side*3.93,-.083,6.56)
		for j in 4:
			var rise := Vector3.UP*(.108+.186*j)
			var start := sill+rise+Vector3(.028*j,0.,.01*j)
			var end := rear+rise
			if j==3:
				end = start.lerp(end,.53 if side==1 else .79)
			_log(start,end,.108,j>=2)
		# Inner retaining wall. The two sides have subsided unevenly.
		for j in 5:
			var p := Vector3(side*.947,-.475+.193*j,6.34)
			var q := Vector3(side*(1.12+.05*j),p.y-.068*j,8.52+.09*j)
			_log(p,q,.107,j==4)
		var stub := Vector3(side*1.17,-.135,5.193)
		_log(stub,stub+Vector3(side*.122,.589+.247*side,.167),.09,true)
		var upright := Vector3(side*.987,-.229,6.025)
		_log(upright,upright+Vector3(side*.123,1.346+.165*side,.076),.114,true)
		_log(stub+Vector3.UP*.129,upright+Vector3.UP*.163,.093)
		for j in 4:
			var abscissa := side*(.816+.275*j)
			var base := Vector3(abscissa,_land(abscissa,8.87)-.076,8.87)
			var tip := Vector3(abscissa+_r(-.61,.3),_r(-.14,.36)+.18*j,6.93+_r(-.25,.25))
			_log(base,tip,.123,true)
	# A broken lintel bridges part of the gap. A strip of daylight remains
	# between the lowest end and the buried flight of steps.
	_log(Vector3(1.63,1.04,6.251),Vector3(-.72,.173,6.615),.132,true)
	_log(Vector3(-2.01,.636,6.44),Vector3(.49,-.284,7.143),.127,true)
	_log(Vector3(-.711,-.387,7.378),Vector3(.928,.529,7.641),.155,true)
	_log(Vector3(-.891,.432,6.737),Vector3(.82,-.41,7.959),.089,true)
	_log(Vector3(.751,.648,6.539),Vector3(-.272,-.254,7.451),.064,true)
	_log(Vector3(-1.89,.062,5.58),Vector3(-1.12,.982,6.09),.052,true)
	for j in 8:
		var z := 5.082+.217*j
		var level := _land(0.,z)+.018
		var skew := -.018 if j%3==0 else .014
		var low := Vector3(-.832,level-skew,z-.026)
		var high := Vector3(.832,level+skew,z+.026)
		if j==2 or j==5:
			_log(low,low.lerp(high,.36),.104,true,true)
			_log(high,high.lerp(low,.472),.106,true,true)
		else:
			_log(low,high,.103,false,true)
		if j!=2 and j!=5:
			for twig in 3:
				var at := low.lerp(high,_r(.061,.883))+Vector3.UP*.036
				var along := _dir(_r(-.45,.45))*_r(.074,.194)
				_log(at,at+along,_r(.003,.009))
	_place("BuriedThreshold")


func _foundations() -> void:
	var stone := _weather(true)
	_begin(stone)
	# The hearth sits where the kitchen chimney used to stand. The side
	# facing the lane retains the empty firebox and lintel.
	for row in 7:
		var y := .086+row*.175
		for i in 4:
			if row>=5 and i>=8-row:
				continue
			var x := -6.524+.293*i
			var depth := .29 if row%2==0 else .24
			for side: int in [-1,1]:
				var p := Vector3(x+_r(-.031,.02),y-.009*i,-.78+side*.428)
				_slab(p,Vector3(_r(.273,.3),.17,depth),_r(.096,.231),_r(-.073,.089))
		if row<6:
			_slab(Vector3(-6.51,y,-.78),Vector3(.269,.181,.613),_r(.072,.128))
		if row in [0,4]:
			_slab(Vector3(-5.614,y,-.78),Vector3(.328,.155,.719),.115,-.047)
	_slab(Vector3(-6.084,.055,-.78),Vector3(1.22,.13,.85),.003)
	for corner: int in [-1,1]:
		for i in 8:
			if i in [3,5]:
				continue
			var front := Vector3(4.95,-.023,-4.8)
			var offset := Vector3(.415*i-1.42,.042,corner*1.12).rotated(Vector3.UP,-.46)
			_slab(front+offset,Vector3(.397,_r(.124,.294),.296),_r(.128,.267),_r(-.22,.23))
	for i in 20:
		var near := Vector3(-6.,0.,-.78) if i<9 else Vector3(4.95,0.,-4.8)
		var pos := near+_dir(i*2.39)*_r(.9,1.87)
		_slab(pos,Vector3(.29,.176,.21)*_r(.57,1.01),_r(.06,.19),_r(-.73,.73))
	_place("OldHearth")
	var debris := []
	for i in (545 if _rich else 327):
		var x := _r(-8.,8.)
		var z := _r(-6.6,7.7)
		var size := _r(.023,.126)
		if i<151:
			x = _r(.93,3.98)*(-1. if i%2 else 1.)
			z = _r(5.1,7.)
			size = _r(.067,.214)
		if _at_bed(x,z) or (absf(x)<.88 and z>4.9):
			continue
		if _trail(x,z)<.71:
			size *= .32
		var rot := Basis(Vector3.UP,_r(0.,TAU))
		var pose := rot.scaled(Vector3(size,size*_r(.57,1.05),size*_r(.77,1.64)))
		debris.append(Transform3D(pose,Vector3(x,_land(x,z)-size*.067,z)))
	var rocks := _group("Fieldstone",_stone(),debris,_rich)
	rocks.material_override = stone


func _blade_vertex(p: Vector3,n: Vector3,col: Color,sw: float) -> void:
	_st.set_uv(Vector2(sw,1.))
	_st.set_color(col)
	_st.set_normal(n)
	_st.add_vertex(p)


# Three triangles share one arched blade. The midrib trembles less than
# the tip. Stalks and flowers use the same bend weight at their joint.
func _blade(a: Vector3,b: Vector3,c: Vector3,tint: Color,sway: Vector3) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.y<0.:
		n = -n
	n = (n+Vector3.UP*.52).normalized()
	_blade_vertex(a,n,tint,sway.x)
	_blade_vertex(b,n,tint,sway.y)
	_blade_vertex(c,n,tint,sway.z)


func _hay(kind: int) -> ArrayMesh:
	_begin(_wind)
	var straw := kind==1
	for i in (15 if _rich else 11):
		var face := _dir(i*2.39+_r(-.31,.31))
		var start := face*_r(.019,.169)
		var lean := _r(.041,.212)
		var h := _r(.132,.421)+(.123 if straw else .0)
		var side := face.cross(Vector3.UP)*_r(.004,.011)
		var bend := start+Vector3.UP*h*.61+face*lean*.21
		var point := start+Vector3.UP*h+face*lean
		var tint := Color(.077,.134,.023).lerp(Color(.251,.281,.054),_r(0.,1.))
		if straw and i%3==0:
			tint = Color(.368,.283,.094)
		_blade(start-side,start+side,bend+side,tint*.39,Vector3(0.,0.,.39))
		_blade(start-side,bend+side,bend-side,tint*.52,Vector3(0.,.39,.39))
		_blade(bend-side,bend+side,point,tint,Vector3(.39,.39,.79))
		if straw and i%5==1:
			var head := point+Vector3.UP*.104+face*.034
			var ear := point.lerp(head,.66)
			var husk := Color(.463,.337,.096)
			_blade(point,ear-side,head,husk,Vector3.ONE*.79)
			_blade(point,head,ear+side,husk*.68,Vector3.ONE*.79)
	return _st.commit()


func _fronds() -> ArrayMesh:
	_begin(_wind)
	for j in 7:
		var dir := _dir(2.4*j)
		var side := dir.cross(Vector3.UP)
		var base := Vector3.ZERO
		var tint := Color(.082,.154,.023).lerp(Color(.156,.292,.044),j/7.)
		for i in 8:
			var t := float(i+1)/8.
			var tip := dir*(.12+.053*j)*t+Vector3.UP*(.33+.068*sin(j))*(1.9*t-1.09*t*t)
			var sway := Vector3(t-.125,t-.125,t)*.59
			_blade(base-side*.004,base+side*.004,tip,tint,sway)
			for k: int in [-1,1]:
				var pinna := base.lerp(tip,.46)+side*k*(.041+.071*sin(t*PI))*(1.-t*.79)
				pinna += Vector3.UP*.015+dir*.043
				_blade(base.lerp(tip,.17),tip,pinna,tint*(.62+.54*t),Vector3.ONE*t*.59)
			base = tip
	return _st.commit()


func _bouquet(kind: int) -> ArrayMesh:
	_begin(_wind)
	var petal: Color = [Color(.93,.897,.81),Color(.96,.54,.037),Color(.142,.286,.88)][kind]
	var petals: int = [11,5,7][kind]
	for i in 3:
		var dir := _dir(i*2.4)
		var base := dir*.046
		var side := dir.cross(Vector3.UP)
		var stem := base+dir*_r(.058,.132)+Vector3.UP*_r(.371,.542)
		var stalk := Color(.078,.181,.039)
		var sway := Vector3(0.,0.,.82)
		for v: Vector3 in [dir,side]:
			_blade(base-v*.0026,base+v*.0026,stem,stalk,sway)
			_blade(base-v*.0026,stem-v*.0016,stem+v*.0016,stalk,Vector3(0.,.82,.82))
		for j in 4:
			var f := .19+j*.158
			var base_leaf := base.lerp(stem,f)
			var tip := base_leaf+_dir(j*2.38+i)*.078+Vector3.UP*.041
			_blade(base_leaf,base_leaf.lerp(tip,.61)-side*.021,tip,stalk,Vector3.ONE*f*.82)
			_blade(base_leaf,tip,base_leaf.lerp(tip,.54)+side*.023,stalk*1.22,Vector3.ONE*f*.82)
		var axis := (Vector3.UP+dir*.62+Vector3.FORWARD*.32).normalized()
		var radial := axis.cross(side).normalized()
		var weight := Vector3.ONE*.82
		var radius := _r(.023,.037)
		for j in petals:
			var outward := radial.rotated(axis,TAU*j/petals)
			var next := radial.rotated(axis,TAU*(j+1)/petals)
			var width := axis.cross(outward)*radius*(.37 if petals<10 else .23)
			var end := stem+outward*radius+axis*_r(.002,.012)
			var shoulder := stem.lerp(end,.69)
			_blade(stem,shoulder-width,end,petal,weight)
			_blade(stem,end,shoulder+width,petal*.85,weight)
			_blade(stem+outward*.009,stem+axis*.008,stem+next*.009,Color(.9,.394,.021),weight)
	return _st.commit()


func _meadow() -> void:
	var grass := [[],[]]
	var ferns := []
	var flowers := [[],[],[]]
	for i in (5410 if _rich else 2340):
		var x := _r(-11.,11.)
		var z := _r(-9.8,11.)
		var pos := Vector3(x,_land(x,z)-.023,z)
		var turn := Basis(Vector3.UP,_r(0.,TAU))
		var trail := _trail(x,z)
		var fringe := smoothstep(.28,1.12,trail)
		var tuft := .63+.19*cos(x*3.86+z)+.21*sin(z*1.91-.81*x)
		var size := _r(.61,1.35)*(.11+fringe*tuft*1.56)
		if _at_bed(x,z):
			size *= .32
		if absf(x)<.88 and z>4.91 and z<6.85:
			continue
		if trail<.39 and _r(0.,1.)<.47:
			continue
		var kind := 0 if .42+sin(x*1.94)+cos(z*2.22)>.0 else 1
		var width := 1.21+smoothstep(6.,9.,pos.length())*.63
		grass[kind].append(Transform3D(turn.scaled(Vector3(width,size,width)),pos))
		if i%13==0 and fringe>.88 and size>.68:
			ferns.append(Transform3D(turn.scaled(Vector3.ONE*size*.86),pos))
	for i in 2:
		_group("WildRye" if i else "Fescue",_hay(i),grass[i])
	for side: int in [-1,1]:
		for i in 22:
			var x := side*_r(.79,2.1)
			var z := _r(5.34,6.34)
			var base := Vector3(x,_land(x,z)-.017,z)
			ferns.append(Transform3D(Basis(Vector3.UP,i).scaled(Vector3.ONE*_r(.32,.94)),base))
	_group("Bracken",_fronds(),ferns)
	# Plant in small drifts, with separate colonies along the old path.
	for i in (105 if _rich else 54):
		var center := Vector3(_r(-6.8,6.8),0.,_r(-6.6,6.2))
		if i<24:
			center = Vector3(_r(.69,1.19)*(-1. if i%2 else 1.),0.,_r(-5.6,5.1))
		for j in _rng.randi_range(2,5):
			var at := center+_dir(j*2.31+i)*_r(.044,.54)
			if _at_bed(at.x,at.z) or _trail(at.x,at.z)<.64 or (absf(at.x)<.91 and at.z>4.95):
				continue
			at.y = _land(at.x,at.z)-.019
			var turn := Basis(Vector3.UP,_r(0.,TAU)).scaled(Vector3.ONE*_r(.68,1.4))
			flowers[i%3].append(Transform3D(turn,at))
	for i in 3:
		_group(["Daisies","Buttercups","Cornflowers"][i],_bouquet(i),flowers[i])
