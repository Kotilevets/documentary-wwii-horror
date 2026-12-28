extends Node3D
## A child's view across the worktop. The joinery batches all static pieces
## in metres. Only the bird, the motes and the camera move with the telling.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const GARDEN := preload("res://src/rendering/lida_home.gd").GARDEN
const OAK := Color(.205,.092,.043,.23)
const EDGE := Color(.353,.185,.092,.24)
const PINE := Color(.716,.461,.224,.24)
const BARK := Color(.101,.043,.014,.24)
const DARK := Color(.035,.025,.018,.61)
const IRON := Color(.19,.178,.166,.48)
const NICKEL := Color(.413,.421,.405,.48)
const SAGE := Color(.091,.161,.124,.24)
const CHALK := Color(.74,.742,.621,.68)
const PAPER := Color(.784,.703,.531,.63)
const INK := Color(.026,.029,.103,.75)
const BLUE := Color(.084,.222,.32,.71)
const DESK := .73
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
# Period woodwork has knots, broad bands of heartwood and dark latewood.
# UV distances come from Joinery in metres, including the cut-out gable.
const FINISH := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
varying vec3 world_p;
void vertex(){
	p=VERTEX*1000.;
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float hash(vec2 q){
	vec3 b=fract(q.xyx*vec3(.1031,.103,.0973));
	b+=dot(b,b.yzx+33.33);
	return fract((b.x+b.y)*b.z);
}
float noise2(vec2 q){
	vec2 id=floor(q), a=fract(q);
	a=a*a*(3.-2.*a);
	return mix(mix(hash(id),hash(id+vec2(1,0)),a.x),
		mix(hash(id+vec2(0,1)),hash(id+vec2(1,1)),a.x),a.y);
}
void fragment(){
	vec3 c=COLOR.rgb;
	float grain=fract(52.982*fract(dot(floor(p*1.83),vec3(.06711,.00583,.12615))))-.5;
	float zone=COLOR.a;
	vec2 q=UV*1000.;
	if(zone<.4){
		float wave=noise2(q*vec2(.007,.02));
		vec2 cell=q/vec2(253.,126.)+vec2(.155,.325);
		vec2 knot=(fract(cell)-.5-.46*(vec2(hash(floor(cell)),hash(floor(cell)+31.3))-.5))*vec2(16.2,15.2);
		float d=length(knot)+wave*.32;
		q.y+=wave*5.2+noise2(q*.039)*.67+7.6*knot.y*exp(-d*.99);
		float coarse=noise2(q*vec2(.008,.127));
		float fibre=noise2(q*vec2(.025,.676));
		float rings=smoothstep(.72,.99,cos(q.y*1.54+coarse*4.5));
		float ring_mask=1.-smoothstep(.72,2.4,fwidth(q.y));
		c*=.625+.48*coarse+.304*fibre+.141*grain-.177*rings*ring_mask;
		c*=1.-.66*(1.-smoothstep(.16,.71,d));
		c*=.76+.362*wave;
		if(abs(world_p.y-.73)<.00015 && world_p.z>-.26){
			vec2 local=world_p.xz-vec2(.087,-.041);
			vec2 dist=abs(mat2(vec2(.9131,-.4078),vec2(.4078,.9131))*local)-vec2(.0925,.088);
			float edge=length(max(dist,vec2(0.)));
			float jar=length(world_p.xz-vec2(-.19,-.142));
			c*=1.-.56*exp(-edge*83.)-.5*exp(-max(0.,jar-.032)*131.);
			c*=.64+.54*noise2(q*.008);
		}
		ROUGHNESS=.52+.19*fibre;
		SPECULAR=.32;
	}else if(zone<.59){
		float patina=.5+.5*sin(p.x*.229+2.*cos(.186*p.y)+.062*p.z);
		c*=.853+.246*patina+.249*grain;
		ROUGHNESS=.26+.148*patina;
		METALLIC=.722;
	}else if(zone<.7){
		c*=.82+.31*grain+.2*noise2(q*.012)+.093*noise2(q*.0016);
		ROUGHNESS=.78;
	}else{
		c*=.951+.14*grain+.058*sin(.68*p.y+.15*p.x+sin(.4*p.z));
		ROUGHNESS=.426;
	}
	// The underside of the overhanging seats and the floor stay in shade.
	c*=mix(.43,1.,smoothstep(.09,.73,world_p.y));
	ALBEDO=c;
}
"""
var _tool := Joinery.new()
var _rng := RandomNumberGenerator.new()
var _camera := Camera3D.new()
var _lens := CameraAttributesPractical.new()
var _outside := ShaderMaterial.new()
var _bird := Node3D.new()
var _head := Node3D.new()
var _grass := Node3D.new()
var _wings: Array[Node3D] = []
var _dust := Node3D.new()


func build() -> void:
	_rng.seed = 193904
	_tool.prepare(1)
	_tool.finish.shader.code = FINISH
	_light()
	_tool.begin()
	_room()
	_blackboard()
	_tool.end(self,"Classroom")
	var table := Node3D.new()
	add_child(table)
	table.position.y = DESK
	_tool.begin()
	_desk(Vector3.ZERO,true)
	_tools()
	_paper()
	_tool.end(table,"Workbench")
	var nest := Node3D.new()
	table.add_child(nest)
	nest.position = Vector3(.087,0,-.041)
	nest.rotation.y = -.42
	_tool.begin()
	_nest_box()
	_tool.end(nest,"NestBox")
	_branch()
	_starling()
	add_child(_dust)
	_tool.begin()
	for i in 74:
		var p := Vector3(_rng.randf_range(-.72,.63),_rng.randf_range(.8,1.37),_rng.randf_range(-1.65,.24))
		_tool.egg(p,Vector3.ONE*_rng.randf_range(.0004,.00145),PAPER,Vector3.ZERO,6)
	_tool.end(_dust,"Pollen")
	pose(0.)


func _light() -> void:
	add_child(_camera)
	_camera.current = true
	_camera.near = .018
	_camera.far = 14.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("fff7db")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d9e3f7")
	env.ambient_light_energy = .338
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.2
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = .124
		env.ssao_intensity = 2.
		env.ssao_detail = .78
		_camera.attributes = _lens
		_lens.dof_blur_far_enabled = true
		_lens.dof_blur_far_transition = 1.65
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.light_energy = 2.35
	sun.light_color = Color("ffe6bc")
	sun.shadow_enabled = true
	sun.shadow_bias = .012
	sun.shadow_normal_bias = .55
	sun.directional_shadow_max_distance = 5.
	sun.shadow_blur = 1.32
	sun.light_angular_distance = .78 if GameState.graphics_quality()>0 else 0.
	sun.look_at(Vector3(1,-.62,-.3))
	for i in 2:
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = Vector3(-.69,1.46,-.87) if i==0 else Vector3(.41,1.53,1.02)
		lamp.light_color = Color("f5fcff") if i==0 else Color("fff0d6")
		lamp.light_energy = 1.1 if i==0 else .7
		lamp.omni_range = 3.15
		lamp.omni_attenuation = 1.28
		lamp.light_specular = .48


func _room() -> void:
	var c := _tool
	for i in 21:
		c.box(Vector3(1.7,-.032,-3.+.212*i),Vector3(5.4,.064,.21),OAK if i%2 else EDGE)
	c.box(Vector3(1.7,1.54,-2.84),Vector3(5.4,3.2,.11),Color(.66,.615,.46,.66))
	c.box(Vector3(1.7,.447,-2.768),Vector3(5.4,.894,.043),SAGE)
	c.box(Vector3(1.7,.899,-2.746),Vector3(5.4,.046,.069),OAK)
	for i in 25:
		c.box(Vector3(-.88+.214*i,.45,-2.744),Vector3(.013,.889,.012),SAGE)
	c.box(Vector3(-.953,.389,-.58),Vector3(.19,.78,5.),SAGE)
	c.box(Vector3(-.953,2.77,-.58),Vector3(.19,1.,5.),PAPER)
	c.box(Vector3(-.892,.788,-.81),Vector3(.488,.047,3.52),PAPER)
	c.box(Vector3(-.68,.765,-.81),Vector3(.047,.031,3.55),EDGE)
	for f: float in [-2.5,-1.69,-.88,-.07,.74]:
		c.box(Vector3(-.938,1.542,f),Vector3(.125,1.54,.073),PAPER)
		for s: float in [-1,1]:
			c.box(Vector3(-.953,1.542,f+s*.043),Vector3(.081,1.54,.029),EDGE)
	for y: float in [.842,1.567,2.25]:
		c.box(Vector3(-.948,y,-.883),Vector3(.142,.069,3.29),PAPER)
	for z: float in [-2.671,1.09]:
		c.box(Vector3(-.953,1.535,z),Vector3(.19,1.56,.54),PAPER)
	_outside.shader = Shader.new()
	_outside.shader.code = GARDEN
	var garden := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(8.,3.6)
	sheet.material = _outside
	garden.mesh = sheet
	garden.position = Vector3(-1.26,1.65,-1.45)
	garden.rotation.y = PI*.5
	garden.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(garden)
	for row in 2:
		for col in 2:
			_desk(Vector3(.29+1.69*col,DESK,-.92-.91*row),false)


func _desk(p: Vector3, close: bool) -> void:
	var c := _tool
	for i in 4:
		c.box(p+Vector3(0,-.016,-.195+i*.13),Vector3(1.27,.032,.129),OAK if i%2 else Color(.242,.113,.048,.22))
	c.box(p+Vector3(0,-.019,.259),Vector3(1.269,.029,.009),EDGE)
	c.box(p+Vector3(0,-.106,-.179),Vector3(1.181,.175,.038),SAGE)
	c.box(p+Vector3(0,-.178,0),Vector3(1.18,.026,.354),BARK)
	for s: float in [-1,1]:
		c.box(p+Vector3(.559*s,-.376,0),Vector3(.046,.699,.334),SAGE)
		c.box(p+Vector3(.559*s,-.695,.149),Vector3(.059,.069,.797),BARK)
		c.box(p+Vector3(.559*s,-.482,.403),Vector3(.048,.426,.094),SAGE)
	c.box(p+Vector3(0,-.296,.392),Vector3(1.247,.039,.249),OAK)
	c.box(p+Vector3(0,-.186,.501),Vector3(1.206,.207,.04),OAK)
	if close:
		# A cut from a slipped blade and the old dark edge of an ink ring.
		c.wire([Vector3(-.154,.0002,.146),Vector3(-.098,.0002,.175),Vector3(-.085,.0002,.176)],.00058,BARK)
		var ring := Vector3(-.269,.00015,-.149)
		for i in 24:
			var a := i*.202
			var b := a+.199
			c.tube(ring+.032*Vector3(cos(a),0,sin(a)),ring+.032*Vector3(cos(b),0,sin(b)),.00061,DARK,.00043,5)
		for i in 295:
			var start := Vector3(_rng.randf_range(-.62,.535),.00013,_rng.randf_range(-.252,.252))
			var span := Vector3(_rng.randf_range(.003,.084),0,_rng.randf_range(-.009,.009))
			c.rail(start,start+span,_rng.randf_range(.00018,.00099),.00021,EDGE if i%3 else BARK)
	else:
		var pos := p+Vector3(_rng.randf_range(-.45,.42),.009,-.038)
		c.box(pos,Vector3(.148,.017,.19),PAPER)
		c.box(pos+UP*.009,Vector3(.155,.003,.195),BLUE)
		c.box(pos+UP*.011-Z*.026,Vector3(.087,.001,.039),PAPER)
		c.tube(p+Vector3(0,0,-.2),p+Vector3(0,.044,-.2),.032,INK,.023)


func _blackboard() -> void:
	var c := _tool
	var ctr := Vector3(1.16,1.412,-2.655)
	c.box(ctr,Vector3(2.35,1.085,.08),Color(.038,.065,.058,.64))
	for s: float in [-1,1]:
		c.box(ctr+X*1.168*s,Vector3(.056,1.159,.103),OAK)
		c.box(ctr+UP*.549*s,Vector3(2.35,.067,.099),EDGE)
	c.box(ctr+Vector3(0,-.555,.049),Vector3(2.412,.041,.148),OAK)
	for i in 3:
		var a := ctr+Vector3(.248+.114*i,-.526,.088)
		c.tube(a,a+X*.069,.009,CHALK)
	var p := ctr+Vector3(-.087,-.252,.045)
	for s: float in [-1,1]:
		c.wire([p-UP*.161,p+X*.121*s-UP*.16,p+X*.121*s+UP*.095],.005,CHALK)
		c.wire([p+X*.154*s+UP*.061,p+UP*.188],.006,CHALK)
	for i in 18:
		var a := TAU*i/18.
		var b := TAU*(i+1)/18.
		c.tube(p+UP*.049+Vector3(cos(a),sin(a),0)*.032,p+UP*.049+Vector3(cos(b),sin(b),0)*.032,.005,CHALK)
	c.tube(p+Vector3(-.026,-.011,0),p+Vector3(.032,-.014,0),.007,CHALK)
	for i in 5:
		var a := p+Vector3(.278,.252-i*.106,0)
		c.tube(a,a+X*.782+UP*.007,.002,Color(.287,.317,.256,.64))


func _nest_box() -> void:
	var c := _tool
	c.box(Vector3(0,.009,0),Vector3(.185,.018,.176),EDGE)
	for s: float in [-1,1]:
		c.box(Vector3(s*.078,.143,0),Vector3(.018,.254,.135),Color(.55,.325,.143,.24))
		c.box(Vector3(s*.044,.144,-.076),Vector3(.088,.255,.018),BARK)
		for y: float in [.03,.136,.245]:
			var p := Vector3(.077*s+_rng.randf_range(-.003,.003),y,.085)
			c.tube(p,p+Z*.002,.0034,IRON,.003,10)
		var slope := Basis(Z,-s*.594)
		c.box(Vector3(.054*s,.294+.007*s,.011),Vector3(.153,.019,.236),EDGE if s<0 else PINE,slope)
		c.box(Vector3(.054*s,.294+.007*s,.131),Vector3(.153,.019,.004),PINE if s<0 else EDGE,slope)
		for z: float in [-.058,.061]:
			var h := Vector3(.054*s,.294+.007*s,z)+slope*Vector3(.027*s,.009,0)
			c.tube(h,h+slope.y*.002,.0034,IRON)
	var hollow := Color(.003,.002,.001,.63)
	c.box(Vector3(0,.183,-.066),Vector3(.135,.142,.003),hollow)
	for s: float in [-1,1]:
		c.box(Vector3(s*.066,.183,0),Vector3(.003,.142,.133),hollow)
	c.box(Vector3(0,.287,0),Vector3(.095,.038,.159),BARK)
	# An actual opening, with a rough inner cut and continuous grain on
	# the surrounding board. The gable, jambs and sill share the same UVs.
	var middle := Vector3(-.005,.201,.085)
	var around: Array[Vector3] = []
	var rim: Array[Vector3] = []
	for corner: Vector2 in [Vector2(.087,.013),Vector2(.087,.26),Vector2(.003,.321),Vector2(-.087,.259),Vector2(-.087,.013),Vector2(.087,.013)]:
		var here := Vector3(corner.x,corner.y,.085)
		if around.size():
			var prev := around.back() as Vector3
			for i in range(1,17):
				around.append(prev.lerp(here,i/16.))
		else:
			around.append(here)
	for point in around:
		rim.append(middle+middle.direction_to(point)*_rng.randf_range(.026,.0272))
	rim[-1] = rim[0]
	for i in around.size()-1:
		var first := c.count
		for point: Vector3 in [around[i],around[i+1],rim[i+1],rim[i]]:
			c.point(point,Z,Vector2(point.y,-point.x),PINE)
		for j: int in [0,2,1,0,3,2]:
			c.surface.add_index(first+j)
		c.face(rim[i],rim[i+1],rim[i+1]-Z*.018,rim[i]-Z*.018,EDGE)
		c.face(around[i+1],around[i],around[i]-Z*.018,around[i+1]-Z*.018,EDGE)
	c.tube(Vector3(-.003,.151,.078),Vector3(.001,.154,.151),.007,EDGE,.006)
	# A faint carpenter's mark where the children centred the bit.
	c.tube(Vector3(-.054,.201,.08514),Vector3(-.031,.201,.08514),.00029,EDGE)
	c.tube(Vector3(.021,.201,.08514),Vector3(.039,.201,.08514),.00032,EDGE)
	c.tube(Vector3(-.005,.227,.08514),Vector3(-.005,.248,.08514),.00032,EDGE)
	var nail := Vector3(.087,.232,.033)
	c.tube(nail,nail+X*.008,.0016,NICKEL)
	c.tube(nail+X*.008,nail+X*.014-UP*.009,.0016,NICKEL)
	c.tube(nail+X*.014-UP*.009,nail+X*.015-UP*.01,.0036,IRON)
	for i in 7:
		var x := _rng.randf_range(-.068,.068)
		c.tube(Vector3(x,.015,.0852),Vector3(x+.001,_rng.randf_range(.021,.065),.0852),.0006,EDGE,.00004,5)


func _tools() -> void:
	var c := _tool
	# Carpenter's hammer, resting on the cheek of the head.
	var hub := Vector3(.309,.014,-.006)
	var grip := Vector3(.652,0,.749).normalized()
	var cross := Vector3(-grip.z,0,grip.x)
	var basis := Basis(grip,UP,cross)
	c.tube(hub-grip*.017,hub+grip*.076,.0105,EDGE,.009)
	c.tube(hub+grip*.076,hub+grip*.208,.009,EDGE,.014)
	c.egg(hub+grip*.208,Vector3(.013,.014,.013),EDGE)
	c.box(hub,Vector3(.034,.028,.074),IRON,basis)
	c.box(hub+cross*.041,Vector3(.03,.028,.02),IRON,basis)
	c.box(hub+cross*.053,Vector3(.028,.026,.004),NICKEL,basis)
	c.box(hub+UP*.014,Vector3(.014,.001,.02),PINE,basis)
	c.box(hub+UP*.015,Vector3(.002,.001,.018),DARK,basis)
	# Tapered cross-peen with a narrow polished edge.
	var a := hub-cross*.036
	var tip := hub-cross*.074
	var u := grip*.017
	var end_width := grip*.003
	var h_side := UP*.0134
	for sign_x: float in [-1,1]:
		var start := a+u*sign_x
		var end := tip+end_width*sign_x
		c.face(start-h_side*sign_x,end-h_side*sign_x,end+h_side*sign_x,start+h_side*sign_x,IRON)
		var dy := h_side*sign_x
		c.face(a-u*sign_x+dy,a+u*sign_x+dy,tip+end_width*sign_x+dy,tip-end_width*sign_x+dy,IRON)
	c.face(tip+end_width-h_side,tip-end_width-h_side,tip-end_width+h_side,tip+end_width+h_side,NICKEL)
	for i in 5:
		var h := Vector3(.183+.022*i,.003,.074+.028*sin(i*4.))
		var v := Vector3(sin(i*1.19+.45),-.034,cos(i*.47)).normalized()
		c.tube(h,h+v*.046,.00146,NICKEL,.00125,8)
		c.tube(h+v*.046,h+v*.051,.00125,IRON,.0001,6)
		c.tube(h,h-v*.0017,.003,IRON,.003,10)
	for i in 21:
		var x := _rng.randf_range(-.094,.181)
		var start := Vector3(x,0,_rng.randf_range(.093,.172))
		if i<8:
			start = Vector3(_rng.randf_range(-.157,-.044),0,_rng.randf_range(-.135,.069))
		_curl(start,_rng.randf_range(.004,.012),_rng.randf_range(0.,TAU),i)
	for i in 187:
		var p := Vector3(_rng.randf_range(-.156,.264),.00065,_rng.randf_range(.097,.205))
		var side := Vector3(_rng.randf_range(-.007,.007),0,_rng.randf_range(-.003,.003))
		c.rail(p,p+side,.0013,.0009,PINE if i%2 else EDGE)


func _curl(p: Vector3, radius: float, angle: float, seed_value: int) -> void:
	var side := Vector3(cos(angle),0,sin(angle))
	var axis := side.cross(UP)
	var q := p
	for i in 31:
		var a := i*.333
		var r := radius*(1.-i*.012)
		var next := p+side*r*sin(a)+UP*(radius-r*cos(a))+axis*a*.0017
		if i:
			var width := axis*radius*.32
			_tool.face(q-width,q+width,next+width,next-width,PINE if seed_value%3 else PAPER)
		q = next


func _paper() -> void:
	var c := _tool
	var page := Vector3(-.32,.007,.019)
	var b := Basis(UP,.236)
	c.box(page-UP*.006,Vector3(.305,.002,.2),SAGE,b)
	for s: float in [-1,1]:
		var p := page+b.x*.075*s
		c.box(p-UP*.002,Vector3(.149,.005,.196),PAPER,b)
		for i in 18:
			c.box(p+b.z*(i*.009-.067)+UP*.00067,Vector3(.147,.00019,.00041),BLUE,b)
		c.box(p+b.x*.054*s+UP*.00074,Vector3(.00052,.00016,.194),Color(.52,.118,.074,.65),b)
	# A pupil's small, imperfect copy of the teacher's chalk drawing.
	var origin := page-b.x*.069+UP*.0011
	var d := b.x*.03
	var v := b.z*.03
	c.wire([origin-d*1.35,origin-v,origin+d*1.31+v*.07],.00061,INK)
	c.wire([origin-d-v*.24,origin-d*.985+v*1.63,origin+d+v*1.67,origin+d*.99-v*.21],.00059,INK)
	c.wire([origin+v*1.63,origin+v*2.56],.00068,INK)
	for i in 20:
		var a := TAU*i/20.
		var e := TAU*(i+1)/20.
		c.tube(origin+v*.31+(d*cos(a)+v*sin(a))*.214,origin+v*.31+(d*cos(e)+v*sin(e))*.214,.00054,INK,.00054,5)
	# A bird with a raised tail on the other page.
	var bird := page+b.x*.047-b.z*.039+UP*.0011
	var vx := b.x*.016
	var vz := b.z*.016
	c.wire([bird-vx,bird-vz*.54-vx*.61,bird-vz*.5-vx*.22,bird,bird+vx*.69,bird+vx*1.43-vz*.46,bird+vx*.85+vz*.48,bird+vz*.92,bird-vx*.48+vz*.77,bird-vx*.69],.00052,INK)
	c.wire([bird-vx*.65,bird-vx*1.17+vz*.12,bird-vx*.72+vz*.27],.00047,INK)
	c.wire([bird-vx*.28+vz*.92,bird-vx*.28+vz*1.46,bird-vx*.51+vz*1.46],.0005,INK)
	c.wire([bird+vx*.18+vz*.92,bird+vx*.18+vz*1.46,bird-vx*.04+vz*1.46],.0005,INK)
	c.egg(bird-vx*.46-vz*.203,Vector3.ONE*.00121,INK,Vector3.ZERO,8)
	var pen := page+b.x*.111-b.z*.061+UP*.0045
	var dir := Vector3(-.43,0,.903)
	c.tube(pen,pen+dir*.127,.0031,BARK,.0045)
	c.tube(pen+dir*.125,pen+dir*.139,.0044,NICKEL,.004)
	c.tube(pen+dir*.139,pen+dir*.157,.0034,IRON,.00012)
	var jar := Vector3(-.19,.0,-.142)
	c.tube(jar,jar+UP*.009,.032,INK,.034,26)
	c.tube(jar+UP*.009,jar+UP*.038,.034,BLUE,.029,26)
	c.tube(jar+UP*.038,jar+UP*.051,.029,INK,.019,26)
	c.tube(jar+UP*.051,jar+UP*.059,.021,BLUE,.021,26)
	c.tube(jar+UP*.059,jar+UP*.0593,.015,DARK,.015,24)
	for i in 9:
		var spot := page+UP*.001+b.x*_rng.randf_range(.075,.106)+b.z*_rng.randf_range(-.067,-.051)
		c.egg(spot,Vector3(.004,.00014,.003)*_rng.randf_range(.27,1.3),INK,Vector3.ZERO,10)


func _branch() -> void:
	var c := _tool
	var origin := Vector3(-1.178,.761,-1.993)
	var boughs := Node3D.new()
	add_child(boughs)
	c.begin()
	for i in 4:
		var root := origin+UP*(.036*i)
		var fork := root+UP*(.283+.092*i)+Z*(.275-.173*i)
		c.tube(root,fork,.015,BARK,.006)
		for j in 3:
			var start := root.lerp(fork,.52+.21*j)
			var end := start+Vector3(.05,.186+.086*sin(i+j),.248*cos(j*2.7+i))
			c.tube(start,end,.005,EDGE,.0022)
			for k in 6:
				var p := start.lerp(end,.13+.166*k)
				var s := -1. if k%2 else 1.
				var tip := p+Vector3(-.018,.032,.051*s)
				c.tube(p,tip,.0017,EDGE,.001)
				var tint := Color(.187,.32,.053,.68) if k%3 else Color(.45,.476,.136,.66)
				c.egg(tip,Vector3(.022,.008,.042),tint,Vector3(s*.43,.24,.14),10)
	c.end(boughs,"SpringOutside")
	(boughs.get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _starling() -> void:
	var c := _tool
	var green := Color(.015,.06,.062,.75)
	var plum := Color(.036,.024,.051,.63)
	var tail := Color(.021,.017,.024,.63)
	var beak := Color(.82,.406,.047,.75)
	add_child(_bird)
	_bird.add_child(_head)
	c.begin()
	for s: float in [-1,1]:
		var foot := Vector3(.015,.002,.016*s)
		c.tube(foot,foot+Vector3(-.017,.041,0),.0025,EDGE,.004)
		for j in 3:
			c.tube(foot,foot+Vector3(.025,0,(j-1)*.008),.0014,EDGE,.0005,6)
		c.tube(foot,foot-X*.012,.0015,EDGE,.0007,6)
	c.egg(Vector3(-.007,.067,0),Vector3(.082,.043,.039),plum,Vector3(0,0,.37))
	c.egg(Vector3(.026,.088,0),Vector3(.049,.041,.039),green)
	for i in 7:
		var p := Vector3(-.096,.056,.005*(i-3))
		c.egg(p,Vector3(.042,.004,.006),tail,Vector3(0,.026*(i-3),-.132))
	c.end(_bird,"Breast")
	c.begin()
	c.egg(Vector3.ZERO,Vector3(.036,.032,.031),green)
	c.tube(X*.023,X*.074-UP*.006,.011,beak,.00032)
	for s: float in [-1,1]:
		c.egg(Vector3(.012,.006,.028*s),Vector3.ONE*.0057,DARK)
		c.egg(Vector3(.014,.007,.033*s),Vector3.ONE*.0014,PAPER)
	c.end(_head,"Crown")
	# A second visit to the sill, this time carrying a stem in the beak.
	_head.add_child(_grass)
	_grass.position = Vector3(.064,-.005,0.)
	c.begin()
	for s: float in [-1,1]:
		var elbow := Vector3(.025,.009,.049*s)
		var tip := Vector3(.045,-.042,.096*s)
		var stem := Color(.21,.27,.052,.74)
		c.tube(Vector3.ZERO,elbow,.0026,stem,.0021,6)
		c.tube(elbow,tip,.0021,stem,.00046,6)
		c.tube(elbow,tip+Vector3(-.027,.033,.012*s),.002,stem,.0003,6)
	c.end(_grass,"Stem")
	for s: float in [-1,1]:
		var wing := Node3D.new()
		_bird.add_child(wing)
		_wings.append(wing)
		wing.position = Vector3(.015,.084,.032*s)
		c.begin()
		c.egg(Vector3(-.037,-.011,0),Vector3(.057,.025,.013),green,Vector3(0,0,.232))
		for j in 8:
			var p := Vector3(-.064,-.023+j*.004,.004*s)
			c.egg(p,Vector3(.047,.0043,.005),plum if j%2 else tail,Vector3(0,0,.063+j*.037),10)
		for j in 14:
			var p := Vector3(-.008-.007*(j%7),-.006-.009*(j/7.)+.004*sin(j),.012*s)
			c.egg(p,Vector3(.0028,.0014,.001),PAPER,Vector3.ZERO,6)
		c.end(wing,"Feathers")


func pose(seconds: float) -> void:
	var t := clampf(seconds,0.,24.)
	if t>20.:
		t = 20.+(t-20.)*(1.-(t-20.)*.125)
	var approach := smoothstep(.0,19.,t)
	var again := smoothstep(16.45,18.51,t)*(1.-smoothstep(20.73,22.,t))
	var watch := smoothstep(3.,7.,t)*(1.-smoothstep(10.,16.,t))+.85*again
	var eye := Vector3(.104-.187*approach,1.041+.015*approach,1.024-.093*approach)
	var aim := Vector3(.005+.035*approach-.109*watch,.873+.019*watch,-.01)
	_camera.fov = 36.-.5*approach
	_camera.position = eye
	_camera.look_at(aim)
	_lens.dof_blur_far_distance = eye.distance_to(aim)+.148+1.26*watch
	_lens.dof_blur_amount = .112
	_outside.set_shader_parameter("hour",t)
	_dust.position = Vector3(.053*sin(.64*t),.021*cos(t*.81),.054*sin(.73*t))
	_dust.rotation.y = .043*sin(t*.4)
	var back := smoothstep(15.,16.,t)
	var land := smoothstep(3.52,4.41,t)+smoothstep(16.8,17.69,t)
	var hop := smoothstep(6.6,6.99,t)-back+smoothstep(18.88,19.23,t)
	var leave := smoothstep(13.45,14.43,t)
	var fly := (1.-land)+leave
	_bird.visible = t>=3.52 and (t<=14.43 or t>=16.8)
	_grass.visible = t>=16.
	_grass.rotation.x = .16*sin(9.*t)+.14*sin(3.6*t)
	# A braking arc above the lower sash and two foot-locked landings.
	var crouch := smoothstep(4.4,4.49,t)-smoothstep(4.49,4.71,t)
	crouch += smoothstep(17.68,17.77,t)-smoothstep(17.77,17.99,t)
	crouch += smoothstep(13.17,13.36,t)-smoothstep(13.36,13.49,t)
	var spring := 4.*hop*(1.-hop)
	_bird.position = Vector3(-.824+.092*hop-.312*fly,.812+.948*fly+.043*spring,-1.305+.157*hop-.122*fly)
	_bird.rotation.y = -.075-.31*hop+PI*(smoothstep(12.83,13.41,t)-back)
	_bird.scale.y = 1.-.109*crouch
	_head.position = Vector3(.045+.008*spring,.119+.002*sin(t*4.)+.005*spring,0)
	_bird.rotation.z = .31*fly*(2.*leave-1.)
	_head.rotation.z = .08-.41*smoothstep(4.95,5.19,t)+.36*smoothstep(6.,6.22,t)-.21*watch+.22*again
	_head.rotation.y = .1*sin(t*3.)-.54*smoothstep(7.43,7.65,t)+.61*smoothstep(9.2,9.45,t)
	_head.rotation.y += .41*smoothstep(18.2,18.38,t)-.61*smoothstep(19.83,20.03,t)
	var flap := (1.-smoothstep(4.19,4.5,t))+smoothstep(13.26,13.6,t)-smoothstep(17.47,17.83,t)
	for i in 2:
		var wing := _wings[i]
		var side := 2.*i-1.
		wing.basis = Basis(X,-side*flap*(.28+1.08*sin(41.*t)))*Basis(UP,side*1.49*flap)
