extends "res://src/rendering/hamlet77_nature.gd"
## Share the prologue's trees, ground contacts and moving water. The
## substrate changes from charcoal to ballast, saturated peat and needles.
const OCTOBER := """
shader_type spatial;
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plants : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D contacts : repeat_disable, filter_linear_mipmap;
uniform float width;
uniform vec3 soil;
uniform vec3 track_tint;
uniform float wet;
uniform bool railway;
uniform bool peat;
varying vec2 p;
void vertex() { p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment() {
	vec3 gravel=texture(track,p*.41).rgb;
	vec2 rough=texture(dirt,p*.167).rg;
	vec2 marks=texture(plants,p*.026).rg;
	float grit=texture(dirt,p*1.67).g;
	vec2 fleck=texture(plants,p*.38).rg;
	vec2 wander=vec2(.72,.68)*sin(p.yx*vec2(.168,.126))+.29*sin(p.yx*.395)+.18*(rough-.5);
	vec2 lane=abs(mod(p+wander+vec2(.0,30.),vec2(52.,60.))-vec2(26.,30.));
	float x=min(lane.x,lane.y);
	float d=x+2.3*(marks.x-.21)+.67*(rough.x-.35)+.14*sin(p.x*.41+p.y*.47);
	float path=1.-smoothstep(width-.57,width+.52,d);
	float groove=1.-smoothstep(.049,.24,abs(x-.81+.25*(rough.y-.35)+.116*sin(p.x*.4+p.y*.5)));
	groove*=smoothstep(.14,.32,marks.g+gravel.g*.25)*smoothstep(1.05,1.52,width);
	float shade=texture(contacts,p/vec2(224.,188.)+.5).r;
	vec3 mulch=soil*(.47+marks.g*.96+rough.x*.43);
	float leaves=smoothstep(.16,.33,fleck.g*.74+marks.x*.59+.26*(grit-.5));
	mulch=mix(mulch,mulch*vec3(1.96,1.62,.92),leaves*.63);
	vec3 earth=mix(mulch,track_tint*(.48+gravel.r*1.38),path);
	if(peat){
		float sand=1.-smoothstep(5.,11.,length((p-vec2(78.,60.))*vec2(.62,1.))+marks.g*3.);
		earth=mix(earth,vec3(.317,.244,.154),sand);
	}
	if(railway){
		float bank=1.-smoothstep(1.61,4.33,abs(p.y+76.)+rough.y*.41);
		earth=mix(earth,vec3(.159,.153,.143)*(.27+gravel.r+grit*.61),bank);
	}
	float grain=.84+1.73*(grit-.48)+1.15*(rough.x-.38)+.83*(fleck.x-.21);
	float shingle=texture(track,p*2.7).r;
	grain*=.71+.61*shingle;
	grain*=.89+.31*marks.g+.17*step(.28,fleck.g);
	ALBEDO=earth*clamp(grain,.35,1.67)*(1.-.43*groove)*(1.-.65*shade);
	NORMAL_MAP=texture(detail,p*.19).rgb;
	NORMAL_MAP_DEPTH=.65;
	float damp=clamp(wet*(.72+marks.r-.14*leaves)+.21*groove,.0,1.);
	SPECULAR=.12+.34*damp;
	ROUGHNESS=.96-.51*damp;
}
"""
const AUTUMN := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float wind;
uniform float age;
uniform float leaves;
""" + Crown.SAMPLE + """
uniform sampler2D mass : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 tint;
varying float yellow;
void vertex(){
	vec2 base=MODEL_MATRIX[3].xz;
	local=VERTEX;
	float phase=dot(base,vec2(.295,.534));
	float t=TIME*wind;
	float gust=sin(t*1.76+phase)+.43*sin(t*3.86+phase*4.12);
	float wt=leaves>0.?smoothstep(2.,11.,VERTEX.y):smoothstep(.0,.71,VERTEX.y);
	VERTEX.x+=gust*wt*.114;
	VERTEX.z+=.044*wt*cos(t*2.83+phase);
	tint=COLOR.rgb*(.86+.25*cos(phase*7.9));
	yellow=mix(.17,.95,.5+.5*cos(phase*3.17));
}
void fragment(){
	if (!FRONT_FACING) NORMAL=-NORMAL;
	vec2 uv=local.xy*vec2(.72,.49)+local.z*vec2(.51,-.22);
	float m=texture(mass,uv).g;
	float fine=texture(mass,uv*2.21).r;
	vec3 shade=tint*vec3(1.05,.82,.84)*crown(UV);
	// The separate colour ranges in the crown mesh let the birch and
	// broadleaf foliage thin out while the pines keep their needles.
	if (tint.g>2.42*tint.b) {
		if (leaves>.5 && .65*m+.35*fine < .105) { discard; }
		float fall=age*clamp(yellow+.78*m,.0,1.);
		shade*=mix(vec3(.86,1.,.88),vec3(2.42,1.04,.69),fall);
	}
	shade*=clamp(.27+1.49*m+1.42*fine,.29,1.35);
	shade*=.6+.47*smoothstep(.0,leaves>.5?6.2:.26,local.y);
	ALBEDO=shade;
	EMISSION=.091*shade;
	BACKLIGHT=shade*.68;
	ROUGHNESS=.93;
}
"""
const PALETTE := {
	"ash":[Vector3(.069,.063,.056),Vector3(.137,.103,.071),.24],
	"rail":[Vector3(.117,.109,.069),Vector3(.181,.146,.11),.23],
	"marsh":[Vector3(.069,.078,.043),Vector3(.114,.077,.044),.69],
	"haven":[Vector3(.092,.084,.043),Vector3(.141,.094,.051),.34],
}
var site: String
var pools: Array[Vector4] = []


func terrain(owner: Node3D, zone: String, wartime: bool, value: int) -> void:
	site = zone
	super.terrain(owner,"woods" if zone in ["marsh","haven"] else "village",wartime,value)
	var colors: Array = PALETTE[zone]
	_soil.set_shader_parameter("soil",colors[0])
	_soil.set_shader_parameter("track_tint",colors[1])
	_soil.set_shader_parameter("wet",colors[2])
	_soil.set_shader_parameter("railway",zone=="rail")
	_soil.set_shader_parameter("peat",zone=="marsh")


func _shader(code: String) -> ShaderMaterial:
	return super._shader(OCTOBER if code==SOIL else (AUTUMN if code==WIND else code))


func _plane(p: Vector3, size: Vector2, mat: Material) -> void:
	if site!="rail":
		super._plane(p,size,mat)
		return
	# Excavated ditches on either side leave a crown for the sleepers.
	# Restore the flat walkable ground in front of the station railings.
	var carpet := PlaneMesh.new()
	carpet.size = size
	carpet.subdivide_depth = int(size.y)*2-1
	var arrays := carpet.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var d := points[i].z+76.
		points[i].y = _bank(d)
		normals[i] = Vector3(0,1.,_bank(d-.5)-_bank(d+.5)).normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var ground := MeshInstance3D.new()
	ground.mesh = mesh
	ground.material_override = mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ground)


func _bank(d: float) -> float:
	var r := absf(d)
	return -.246-1.42*smoothstep(1.64,4.31,r)+1.666*smoothstep(4.39,5.97,r)


func pool(x: float, z: float, rx: float, rz: float, height: float) -> void:
	pools.append(Vector4(x,z,1./rx,1./rz))
	pond(Vector3(x,0,z),Vector2(rx,rz),height)


func wet(p: Vector2, margin := 1.) -> bool:
	for basin in pools:
		var v := Vector2((p.x-basin.x)*basin.z,(p.y-basin.y)*basin.w)
		if v.length_squared()<margin*margin:
			return true
	return false


func brush(p: Vector3, size: float) -> void:
	for i in 7:
		var offset := Vector3.RIGHT.rotated(Vector3.UP,i*2.39)*.61
		_collect(7,p+offset,Vector3(size*.73,size*(.85+.22*cos(i)),size*.73),i*2.39)


func _collect(kind: int, p: Vector3, factor: Vector3, angle: float) -> void:
	if site=="rail" and absf(p.z+76.)<7.:
		return
	if kind>=4 and kind<10:
		if site=="rail" and absf(p.x-39.)<7.7 and p.z< -52. and p.z> -55.36:
			return
		if kind==6:
			# Keep reeds off the duckboards and out of the quest circles.
			var road := minf(absf(fposmod(p.x,52.)-26.),absf(fposmod(p.z+30.,60.)-30.))
			if road<3.86:
				return
		elif site=="marsh" and wet(Vector2(p.x,p.z),.96):
			return
		if site=="ash":
			if kind==4 and sin(p.x*.16+p.z*.29)>.13:
				return
			factor.y *= .67
	super._collect(kind,p,factor,angle)


func _litter() -> ArrayMesh:
	# A handful of curled leaves, a twig and gravel. Each patch is shared
	# by all the instances along a lane, with a different scale and yaw.
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 23:
		var x := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var z := x.cross(Vector3.UP)
		var p := x*(.22+.81*sin(7.*i))+Vector3.UP*(.011+.008*cos(i))
		var a := (x+z*.44)*(.071+.029*cos(i*2.41))
		var b := (z-x*.44)*(.032+.013*sin(i*1.93))
		var color := Color(.27,.139,.043) if i%2 else Color(.147,.098,.021)
		if site=="ash":
			color = Color(.043,.036,.034) if i%3 else Color(.142,.116,.082)
		elif site=="rail":
			color = Color(.14,.126,.112)
		var tip := p+a+Vector3.UP*.021
		var mid := p+Vector3.UP*.029
		_face(p-a,p-b,tip,mid,color*.78)
		_face(p-a,mid,tip,p+b,color)
		if i%6==0:
			_bough(p,p+x*.31+Vector3.UP*.011,.016,.009,Color(.062,.039,.028),4)
	_tool.index()
	return _tool.commit()


func scatter() -> void:
	super.scatter()
	var mesh := _litter()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .91
	for x in [-78.,-26.,26.,78.]:
		for z in [-60.,0.,60.]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = 57 if sparse else 139
			var count := 0
			for i in mm.instance_count:
				var p := Vector2(rng.randf_range(-25.,25.),rng.randf_range(-29.,29.))
				var verge := rng.randf_range(1.39,5.82)*(-1 if i%4>1 else 1)
				if i%5!=0:
					if i%2:
						p.x = verge
					else:
						p.y = verge
				p += Vector2(x,z)
				if p.y< -86. or p.y>86. or (site=="rail" and p.y< -69.4) or wet(p,1.03):
					continue
				var sy := rng.randf_range(.65,1.49)
				var pose := Basis(Vector3.UP,i*2.39).scaled(Vector3(sy,1.,sy*.86))
				mm.set_instance_transform(count,Transform3D(pose,Vector3(p.x,0,p.y)))
				count+=1
			mm.visible_instance_count = count
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = mat
			node.visibility_range_end = 26. if sparse else 42.
			node.visibility_range_end_margin = 3.
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)
