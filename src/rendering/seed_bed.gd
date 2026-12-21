extends Node3D
## Soil, pips, splashes and the knotted twig share the planting hands' frame.
## XZ is the ground plane. The lip sits on top of the clearing's terrain.
const DROP := [.33, .4633, .5967]
const LAND := [Vector2(-.026,.007), Vector2(.008,-.021), Vector2(.023,.018)]
const STAKE := Vector3(.14,.06,-.12)
const SOIL := preload("res://assets/textures/procedural/ground_albedo.png")
const PILE := Vector2(-.16,.02)
const SOIL_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 work;
uniform float water;
// Rain only. The tip of each stroke cuts a new reach of the channel,
// leaving the loose earth on its inner side for the palm to bank up.
uniform vec3 repair;
void vertex() {
	// UV2 carries the profiles of the hole and the swept earth.
	VERTEX.y += UV2.x*work.x+UV2.y*work.y;
	VERTEX.y += work.z*.011*(1.-smoothstep(.0,.118,length(UV)));
	if (repair.z>0.) {
		float reach = clamp((UV.y+.185)/.575,0.,1.);
		float cut = smoothstep(reach-.08,reach+.04,repair.x)*smoothstep(0.,.04,repair.x);
		float across = UV.x+.154+.20*UV.y+.014*sin(11.*UV.y);
		float lip = .072+.051*repair.y;
		float bank = (1.-smoothstep(.0,.075,abs(across-lip)))*(1.-smoothstep(.104,.223,abs(UV.y)));
		float ditch = 1.-smoothstep(.008,.064,abs(across));
		VERTEX.y += cut*(bank*(.023+.026*repair.y)-ditch*.033);
	}
}
void fragment() {
	vec3 slope = cross(dFdx(VERTEX),dFdy(VERTEX));
	NORMAL = normalize(slope*sign(dot(slope,NORMAL)));
	float soil = texture(dirt,UV*1.6).r;
	float grit = texture(dirt,UV*5.2+.22).r;
	float vein = texture(dirt,UV*.82+.59).r;
	float r = length(UV*vec2(.96,1.04));
	float rim = smoothstep(.042,.114,r);
	float pocket = (1.-rim)*work.x;
	float value = .022+soil*.62+grit*.44+vein*.29;
	value *= 1.-.39*pocket+.29*work.x*(1.-smoothstep(.0,.02,abs(r-.105)));
	// Porous capillary edge, darkest in the low spots. The centre
	// flashes briefly as it gathers water before the puddle sinks in.
	float q = clamp((water-.38)/.43,0.,1.);
	float front = .148*sqrt(q)-.022+soil*.097+vein*.069+grit*.034;
	float wet = smoothstep(0.,.04,q)*(1.-smoothstep(front-.027,front,r));
	wet = mix(wet,.65+.28*wet,repair.z);
	float stream = smoothstep(.38,.47,water)*(1.-smoothstep(.68,.81,water));
	float ripple = sin(364.*r-125.*water+soil*7.)*.5+.5;
	float glint = stream*(1.-smoothstep(.01,.065,r))*(.15+.85*ripple);
	ALBEDO = vec3(1.,.84,.68)*value*(1.-.67*wet)+vec3(.118*glint);
	ROUGHNESS = mix(.96,.41,wet)-.23*glint;
	SPECULAR = mix(.12,.52,wet);
}"""
var _soil := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _seeds: Array[MeshInstance3D] = []
var _stake := Node3D.new()
var _drops := MultiMeshInstance3D.new()
var _clods := MultiMeshInstance3D.new()


static func stake_at(t: float) -> Transform3D:
	var enter := 1.-smoothstep(.04,.42,t)
	var lift := 1.-smoothstep(.42,.62,t)
	var lean := Basis(Vector3.BACK,-.39*enter)*Basis(Vector3.RIGHT,.15*enter)
	var at := STAKE+Vector3(.67*enter,.108*lift+.04*sin(PI*enter),.32*enter)
	return Transform3D(lean,at)


## A flattened teardrop, axis along Z, narrow end towards -Z.
static func pip_mesh() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 13:
		var a := PI*j/12.
		var r := sin(a)*(.89-.38*cos(a))
		for i in 13:
			var b := TAU*i/12.
			s.set_color(Color("ebb773") if j<2 else Color("4a2716").srgb_to_linear())
			s.add_vertex(Vector3(.004*r*cos(b),.0025*r*sin(b),-.0075*cos(a)))
			if i and j:
				for k in [-14,-1,0,0,-13,-14]:
					s.add_index(j*13+i+k)
	s.generate_normals()
	var shell := StandardMaterial3D.new()
	shell.vertex_color_use_as_albedo = true
	shell.roughness = .27
	shell.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.set_material(shell)
	return s.commit()


func _ready() -> void:
	_rng.seed = 55041
	_earth()
	_litter()
	_marker()
	var pip := pip_mesh()
	for i in 3:
		var seedling := MeshInstance3D.new()
		seedling.mesh = pip
		seedling.name = "Pip%d"%i
		_seeds.append(seedling)
		add_child(seedling)
	_particles(_drops,Color("d4e4e6"),20)
	_particles(_clods,Color("604732"),32)
	sample(0,0,0,0,0,false)


func _surface(p: Vector2) -> float:
	var r := (p*Vector2(.94,1.12)).length()
	var edge := r+.026*sin(p.x*24.)+.024*sin(p.y*18.-p.x*8.)
	var base := .066-.11*smoothstep(.22,.62,edge)
	var grit := sin(173.*p.x)*cos(143.*p.y)+sin(82.*p.y-95.*p.x)
	return base+grit*.0027*smoothstep(.046,.15,r)


func _earth() -> void:
	_soil.shader = Shader.new()
	_soil.shader.code = SOIL_SHADER
	_soil.set_shader_parameter("dirt",SOIL)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(_soil)
	# Finer tessellation where the soil moves.
	for j in 97:
		for i in 97:
			var p := Vector2(i-48,j-48)*.007
			p += p.sign()*(p.abs()-.195*Vector2.ONE).max(Vector2.ZERO)*2.1
			p += Vector2(_rng.randf()-.5,_rng.randf()-.5)*.003
			var noise := _rng.randf_range(-.005,.005)
			var r := p.length()+noise
			var hole := -.034*(1.-smoothstep(.04,.1,r))+.009*(1.-smoothstep(0.,.024,absf(r-.105)))
			var d := ((p-PILE)*Vector2(1.13,.97)).length()
			var mound := (.049+noise)*(1.-smoothstep(.0,.11,d))
			s.set_uv(p)
			s.set_uv2(Vector2(hole,mound))
			s.set_normal(Vector3.UP)
			s.add_vertex(Vector3(p.x,_surface(p),p.y))
			if i and j:
				for k in [-98,-97,0,0,-1,-98]:
					s.add_index(j*97+i+k)
	var patch := MeshInstance3D.new()
	patch.name = "SeedBed"
	patch.mesh = s.commit()
	patch.extra_cull_margin = .1
	add_child(patch)


func _particles(batch: MultiMeshInstance3D, tint: Color, amount: int) -> void:
	var shape := SphereMesh.new()
	shape.radius = 1.
	shape.height = 2.
	shape.radial_segments = 6
	shape.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = .14 if batch==_drops else .95
	shape.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shape
	mm.instance_count = amount
	batch.multimesh = mm
	batch.custom_aabb = AABB(Vector3(-.4,0.,-.25),Vector3(.8,.3,.5))
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)


func _splash(water: float, still: bool) -> void:
	_drops.visible = not still and water>.38 and water<.745
	if not _drops.visible:
		return
	var mm := _drops.multimesh
	for i in mm.instance_count:
		var t := clampf((water-.38-.30*i/mm.instance_count)/.065,0.,1.)
		var d := Vector2.from_angle(2.4*i)*(.052+.04*sin(7.*i))*t
		var h := .074+4.*t*(1.-t)*(.036+.013*cos(4.*i))
		var size := Vector3(.0019,.0028,.0019)*(.001+sin(PI*t))
		mm.set_instance_transform(i,Transform3D(Basis.from_scale(size),Vector3(d.x,h,d.y)))


func _fall(sow: float, cover: float) -> void:
	for i in 3:
		var seedling := _seeds[i]
		var t := (sow-float(DROP[i]))/.042
		seedling.visible = t>=0. and cover<.55
		if not seedling.visible:
			continue
		var f := minf(1.,t)
		var bounce := clampf((t-1.)*3.,0.,1.)
		var d: Vector2 = LAND[i]*(.88*f+.12*bounce)
		var h := lerpf(.174,.0342,f*f)+.018*bounce*(1.-bounce)
		seedling.position = Vector3(d.x,h,d.y)
		seedling.rotation = Vector3(PI*(f-1.),i*1.78-.71+.63*tanh(t),.1*i)


func _sweep(dig: float, cover: float, still: bool) -> void:
	var filling := cover>0.
	var t := cover if filling else dig
	var stroke := smoothstep(.26,.56,t)+smoothstep(.61,.77,t) if filling else (
			smoothstep(.2,.4,t)+smoothstep(.48,.68,t))
	_clods.visible = not still and stroke>0. and stroke<2. and stroke!=1.
	if not _clods.visible:
		return
	var mm := _clods.multimesh
	for i in mm.instance_count:
		var f := clampf(fmod(stroke,1.)*1.48-.45*i/mm.instance_count,0.,1.)
		var w := sin(PI*f)
		var p := PILE*(1.-f if filling else f)+Vector2.from_angle(2.4*i)*(.039+.031*cos(i*7.))
		var h := lerpf(.04,.09,1.-f if filling else f)+(.046+.032*cos(3.*i))*w
		var size := Vector3(.008,.006,.007)*(.001+w)*(.84+.41*cos(i))
		mm.set_instance_transform(i,Transform3D(Basis.from_scale(size),Vector3(p.x,h,p.y)))


func sample(dig: float, sow: float, cover: float, water: float, mark: float, still: bool) -> void:
	var scoop := .53*smoothstep(.2,.33,dig)+.47*smoothstep(.48,.61,dig)
	var pile := .53*smoothstep(.3,.4,dig)+.47*smoothstep(.58,.68,dig)
	var fill := .56*smoothstep(.36,.56,cover)+.44*smoothstep(.67,.77,cover)
	pile *= 1.-.56*smoothstep(.26,.42,cover)-.44*smoothstep(.61,.72,cover)
	_soil.set_shader_parameter("work",Vector3(scoop*(1.-fill),pile,fill))
	_soil.set_shader_parameter("water",water)
	_fall(sow,cover)
	_sweep(dig,cover,still)
	_splash(water,still)
	_stake.visible = mark>0.
	if _stake.visible:
		_stake.transform = stake_at(mark)


func _facet(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	s.set_color(color)
	s.set_normal((c-a).cross(b-a).normalized())
	s.add_vertex(a)
	s.add_vertex(b)
	s.add_vertex(c)


func _finish(s: SurfaceTool, title: String, where: Node3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .91
	mat.metallic_specular = .11
	s.set_material(mat)
	var mesh := MeshInstance3D.new()
	mesh.name = title
	mesh.mesh = s.commit()
	where.add_child(mesh)


func _litter() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 560:
		var p := Vector2.from_angle(2.4*i)*_rng.randf_range(.135,.46)
		if p.distance_to(PILE)<.121 or p.distance_to(Vector2(STAKE.x,STAKE.z))<.03:
			continue
		var base := Vector3(p.x,_surface(p)-.002,p.y)
		var d := Vector3.RIGHT.rotated(Vector3.UP,1.98*i)
		if i%6==0:
			# Thin, folded leaves among blades of grass.
			var blade := i%12==0
			for j in (5 if blade else 1):
				var ray := d.rotated(Vector3.UP,j*.82)
				var side := ray.cross(Vector3.UP)*(.003 if blade else .012)
				var tint := Color("958657") if blade else Color("be9560")
				var tip := base+ray*_rng.randf_range(.024,.068)
				tip.y += _rng.randf_range(.031,.082) if blade else .008
				var crease := base.lerp(tip,.53)+Vector3.UP*.009
				_facet(s,base,crease+side,tip,tint*.78)
				_facet(s,base,tip,crease-side,tint*.48)
		else:
			var r: float = .004+pow(_rng.randf(),5.)*.019
			var apex := base+d*r*.28+Vector3.UP*(r*.69+.002)
			var tint := Color("ac9b84")*_rng.randf_range(.18,.92)
			var a := base+d*r
			for j in range(1,7):
				var b := base+d.rotated(Vector3.UP,-TAU*j/6.)*r*(.73+.27*cos(j*2.9))
				_facet(s,a,b,apex,tint)
				a = b
	_finish(s,"LeavesAndStones",self)


func _twig(s: SurfaceTool, base: Vector3, tip: Vector3, r: float, end: float, tint: Color) -> void:
	var axis := base.direction_to(tip)
	var start := axis.cross(Vector3.FORWARD).normalized()
	for i in 13:
		var a := start.rotated(axis,TAU*i/13.)
		var b := start.rotated(axis,TAU*(i+1)/13.)
		var tone := tint*(.86+.15*cos(i*4.3))
		_facet(s,base+r*a,tip+end*a,tip+end*b,tone)
		_facet(s,base+r*a,tip+end*b,base+r*b,tone)
		_facet(s,tip,tip+end*b,tip+end*a,Color("d9b685"))


func _marker() -> void:
	_stake.name = "Marker"
	add_child(_stake)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood := Color("8b613f")
	var joint := Vector3(.001,.218,0.)
	_twig(s,Vector3(.007,-.065,.003),Vector3(-.004,.012,0.),.001,.013,wood)
	_twig(s,Vector3(-.004,.012,0.),joint,.013,.0115,wood)
	_twig(s,joint,Vector3(.01,.277,.005),.0115,.0085,wood)
	_twig(s,joint,Vector3(-.036,.259,-.009),.007,.004,wood)
	_finish(s,"Hazel",_stake)
	s = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth := Color("42b7b9")
	for i in 3:
		var low := joint-Vector3.UP*(.002+i*.009)
		var high := low+Vector3.UP*.011
		_twig(s,low,high,.0135+i*.0004,.014+i*.0004,cloth*(1.-.13*i))
	_finish(s,"Binding",_stake)
	s = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two tails hanging from a knot. The light edge follows the creases.
	var knot := joint+Vector3(-.012,-.009,.008)
	for j in 2:
		var prev := knot
		var edge := Vector3(.0,.009,.006)
		for i in range(1,14):
			var t := i/13.
			var at := knot+Vector3(-t*(.105-.041*j),-.014*t-.063*t*t*(1.+j),.013*sin(t*8.+j)+.033*t)
			var w := Vector3(-.011*t,.009,.005*cos(t*9.))
			var tint := cloth*(.78+.22*cos(t*7.+j))
			_facet(s,prev-edge,at-w,at+w,tint)
			_facet(s,prev-edge,at+w,prev+edge,tint)
			_facet(s,prev+edge,at+w,at+w*1.14,Color("e9dbc0"))
			_facet(s,prev+edge,at+w*1.14,prev+edge*1.14,Color("e9dbc0"))
			prev = at
			edge = w
	_finish(s,"Ribbon",_stake)
