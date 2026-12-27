extends RefCounted
## Materials local to this landscape. The paths drift within the open lanes.
## Ground darkening follows the actual placement and rotation of each prop.
const Crown := preload("res://src/rendering/canopy82.gd")
const Treeline := preload("res://src/rendering/treeline.gd")
const SOIL := """
shader_type spatial;
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D track : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plants : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float worn;
uniform float width;
uniform sampler2D contacts : repeat_disable, filter_linear_mipmap;
uniform bool river;
varying vec2 p;
void vertex() { p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment() {
	vec2 bend=vec2(.72,.67)*sin(p.yx*vec2(.168,.126)+vec2(2.,-.3))
		+.27*sin(p.yx*.395)+.09*(texture(plants,p*.24).rg-.5);
	vec2 lane=abs(mod(p+bend+vec2(.0,30.),vec2(52.,60.))-vec2(26.,30.));
	float field=texture(plants,p*.026).r;
	float fine=texture(plants,p*.21).r;
	float q=texture(dirt,p*.167).r;
	float stone=texture(track,p*.32).r;
	float bed=texture(track,p*.021).r;
	float coast=river?smoothstep(61.,69.,max(abs(min(p.y,0.)),p.x-18.)):.0;
	float y=lane.x<lane.y?p.y:p.x;
	float x=min(lane.x,lane.y);
	float d=x+2.38*(field-.5)+1.4*(bed-.5)+.27*sin(y*.55);
	float road=1.-smoothstep(width-.49,width+.62,d+.46*(q-.43)+.19*(stone-.5));
	float rut=(1.-smoothstep(.037,.193,abs(x-.817+.073*sin(.617*y)+.45*(bed-.5)+.16*(q-.43))))
		*(.52+.48*smoothstep(.17,.56,field+.67*(stone-.5)))*smoothstep(.97,1.98,width);
	float edge=smoothstep(.1,.86,road)*(1.-smoothstep(.74,1.,road));
	float details=.74+1.46*(q-.33)+.88*(bed-.42)+.74*(fine-.49);
	vec3 moss=mix(vec3(.077,.105,.034),vec3(.267,.255,.101),clamp(field*1.25+.94*(fine-.49),.0,1.));
	vec3 verge=mix(moss,vec3(.107,.082,.051),.66*worn+.31*stone);
	vec3 earth=mix(verge,vec3(.187,.117,.069)*(.48+stone*1.13),road);
	earth*=1.-edge*.41-.22*(1.-smoothstep(.12,.52,x))*smoothstep(.41,.6,field);
	float grit=texture(dirt,p*1.93).g;
	earth*=.68+.72*grit;
	earth=mix(earth,vec3(.43,.34,.223),coast);
	float ao=texture(contacts,p/vec2(224.,188.)+.5).r;
	ALBEDO=earth*clamp(details,.26,1.55)*(1.-.52*rut*road)*(1.-.66*ao);
	NORMAL_MAP=texture(detail,p*.19).rgb;
	NORMAL_MAP_DEPTH=.56;
	SPECULAR=.13+.33*rut;
	ROUGHNESS=.96-.29*road*rut;
}
"""
const WATER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float current;
uniform float dusk;
varying vec2 p;
void vertex() { p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment() {
	float t=TIME*current;
	vec2 uv=p*vec2(.117,.513);
	float x=texture(ripples,uv+vec2(.041*t,.068*t)).r;
	float y=texture(ripples,vec2(p.y,p.x)*vec2(.33,.096)+vec2(-.084*t,.013*t)).g;
	vec3 n=normalize(vec3(.34*(x-.5),1.,.51*(y-.5)));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	float f=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),3.);
	vec3 pool=mix(vec3(.046,.089,.073),vec3(.127,.224,.247),.09+.91*f);
	float r=texture(ripples,p*vec2(.32,1.83)-vec2(.026,.096)*t).r;
	float rim=smoothstep(.47,.64,(x+y+r)*.333);
	float flicker=.86+.28*sin(p.x*7.+p.y*11.+t*1.7);
	pool*=.12+.66*x+.41*y+.21*r*flicker;
	ALBEDO=pool*(1.-dusk*.56);
	EMISSION=(pool*.2+rim*vec3(.28,.29,.26)*flicker)*(1.-dusk*.51);
	ROUGHNESS=.18+.173*x;
	SPECULAR=.71;
}
"""
const WIND := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float wind;
uniform float age;
uniform float leaves;
""" + Crown.SAMPLE + """
uniform sampler2D mass : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 tint;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	local=VERTEX;
	float a=dot(p.xz,vec2(.295,.534));
	float t=TIME*wind;
	float gust=sin(t*1.76+a)+.43*sin(t*3.86+a*4.12);
	float wt=leaves>0.?smoothstep(2.,11.,VERTEX.y):smoothstep(.0,.71,VERTEX.y);
	VERTEX.x+=gust*wt*.114;
	VERTEX.z+=.044*wt*cos(t*2.83+a);
	tint=COLOR.rgb*(.86+.25*cos(a*7.9));
}
void fragment(){
	if (!FRONT_FACING) NORMAL=-NORMAL;
	vec3 shade=mix(tint,tint*vec3(1.05,.812,.84),age)*crown(UV);
	float m=texture(mass,local.xy*vec2(.97,.57)+local.z*.447).g;
	float fine=texture(mass,local.xy*vec2(2.03,1.27)+local.z*1.043).r;
	shade*=clamp(.13+.97*m+.75*fine,.32,1.39);
	shade*=.56+.52*smoothstep(.0,leaves>.5?6.2:.26,local.y);
	ALBEDO=shade;
	EMISSION=.095*shade;
	BACKLIGHT=shade*.68;
	ROUGHNESS=.93;
}
"""
var rng := RandomNumberGenerator.new()
var parent: Node3D
var war := false
var woods := false
var river := false
var sparse := false
var width := 1.8
var water: ShaderMaterial
var foliage: ShaderMaterial
var grass: ShaderMaterial
var _tool: SurfaceTool
var _groups := {}
var _contact_map := Image.create_empty(448,376,false,Image.FORMAT_R8)
var _soil: ShaderMaterial
static var _trees: Array[Mesh] = []
static var _tufts: Array[Mesh] = []


func _shader(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	return mat


func terrain(owner: Node3D, zone: String, wartime: bool, value: int) -> void:
	parent = owner
	war = wartime
	woods = zone=="woods"
	river = zone=="river"
	sparse = GameState.graphics_quality()==0 or not GameState.flag("scenery")
	rng.seed = value
	width = .95 if woods else (1.27 if river else 1.82)
	var mat := _shader(SOIL)
	_soil = mat
	mat.set_shader_parameter("dirt",preload("res://assets/textures/pbr/ground/albedo.png"))
	mat.set_shader_parameter("track",preload("res://assets/textures/pbr/road/albedo.png"))
	mat.set_shader_parameter("plants",preload("res://assets/textures/procedural/foliage_albedo.png"))
	mat.set_shader_parameter("detail",preload("res://assets/textures/pbr/ground/normal.png"))
	mat.set_shader_parameter("worn",1. if war else .0)
	mat.set_shader_parameter("width",width)
	mat.set_shader_parameter("river",river)
	_plane(Vector3.ZERO,Vector2(374.,338.),mat)
	water = _shader(WATER)
	water.set_shader_parameter("ripples",preload("res://assets/textures/procedural/foliage_albedo.png"))
	water.set_shader_parameter("current",.0 if GameState.flag("reduce_motion") else 1.)
	water.set_shader_parameter("dusk",1. if war else .0)
	foliage = _shader(WIND)
	foliage.set_shader_parameter("leaves",1.)
	foliage.set_shader_parameter("sprig",Crown.texture())
	foliage.set_shader_parameter("mass",preload("res://assets/textures/procedural/foliage_albedo.png"))
	foliage.set_shader_parameter("age",1. if war else .0)
	foliage.set_shader_parameter("wind",.0 if GameState.flag("reduce_motion") else 1.)
	grass = foliage.duplicate() as ShaderMaterial
	grass.set_shader_parameter("leaves",.0)
	if river:
		_plane(Vector3(.0,.039,-92.),Vector2(313.,49.5),water)
		_plane(Vector3(111.,.039,41.),Vector2(49.5,216.5),water)
	# Geometry uses its own seed. Loading the cache must not change pathways.
	var state := rng.state
	if _trees.is_empty():
		rng.seed = 18773
		var horizon := Treeline.new()
		for i in 2:
			var tree := horizon._tree(i)
			var arrays := tree.surface_get_arrays(0)
			var tones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for j in tones.size():
				var v := tones[j].r
				tones[j] = Color(v*2.28,v*3.45,v*2.31)
			arrays[Mesh.ARRAY_COLOR]=tones
			var shape := ArrayMesh.new()
			shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			_trees.append(shape)
		_trees.append(_deciduous(true))
		_trees.append(_deciduous(false))
		for j in 3:
			_tufts.append(_tuft(j))
		_tufts.append(_fern())
	rng.state = state


func _plane(p: Vector3, size: Vector2, mat: Material) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	mesh.material = mat
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.position = p
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)


func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tone: Color,leaf := false) -> void:
	_tool.set_normal((c-a).cross(b-a).normalized())
	_tool.set_color(tone)
	if leaf:
		for i in [0,1,2,0,2,3]:
			_tool.set_uv([Vector2(.016,.01),Vector2(.983,.01),Vector2(.983,.99),Vector2(.016,.99)][i])
			_tool.add_vertex([a,b,c,d][i])
		_tool.set_uv(Vector2.ZERO)
	else:
		_tool.set_uv(Vector2.ZERO)
		for point in [a,b,c,a,c,d]:
			_tool.add_vertex(point)


func _bough(p: Vector3, q: Vector3, radius: float, taper: float, tint: Color, sides := 7) -> void:
	var axis := (q-p).normalized()
	var along := Vector3.RIGHT if absf(axis.x)<.7 else Vector3.FORWARD
	var b := axis.cross(along).normalized()
	for i in sides:
		var u := b.rotated(axis, i*TAU/sides)
		var v := u.rotated(axis,TAU/sides)
		_face(p+u*radius,p+v*radius,q+v*taper,q+u*taper,tint*rng.randf_range(.85,1.))


func _deciduous(birch: bool) -> ArrayMesh:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark := Color(.54,.51,.46) if birch else Color(.116,.083,.061)
	var end := Vector3(.38,9.7,.1) if birch else Vector3(.18,5.1,.2)
	var girth := .203 if birch else .445
	_bough(Vector3.ZERO,end,girth,.044,bark,10)
	for i in 51:
		var j := rng.randf_range(.02,.84)
		var x := Vector3.RIGHT.rotated(Vector3.UP,TAU*rng.randf())
		var z := x.cross(Vector3.UP)
		var r := lerpf(girth,.044,j)
		var height := rng.randf_range(.015,.056) if birch else rng.randf_range(.033,.26)
		var p := end*j+x*r
		_face(p-z*r*.51,p+z*r*.4,p+z*r*.24+Vector3.UP*height,p-z*r*.34+Vector3.UP*height*.71,bark*.19)
	var count := 17 if birch else 23
	for i in count:
		var f := i/float(count)
		var angle := i*2.404+.11*rng.randf()
		var outward := Vector3.RIGHT.rotated(Vector3.UP,angle)
		var side := outward.cross(Vector3.UP)
		var root := end*(.34+.63*f)
		var reach := 2.39 if birch else 3.96
		var elbow := root+outward*(reach*rng.randf_range(.34,.62)*(1.-.41*f))+Vector3.UP*(.83+f)
		var tip := elbow+outward*(reach*.38*(1.-f))+Vector3.UP*(.71 if birch else 1.82)
		_bough(root,elbow,girth*.21,.031,bark*.61,4)
		_bough(elbow,tip,.049,.015,bark*.31,4)
		for j in 10:
			var centre := tip.lerp(elbow,rng.randf())+side*rng.randf_range(-.71,.76)
			var a := Vector3.UP*rng.randf_range(.32,.81)+outward*rng.randf_range(-.64,.72)
			var b := side.rotated(Vector3.UP,3.8*j)*rng.randf_range(.36,.86)
			var colour := Color(.123,.193,.054)*rng.randf_range(.47,1.22)
			_face(centre-b,centre+a*.84,centre+b*.883,centre-a*1.14,colour,true)
	_tool.index()
	return _tool.commit()


func _tuft(kind: int) -> ArrayMesh:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (15 if kind==2 else 16):
		var x := Vector3.RIGHT.rotated(Vector3.UP,2.4*i)
		var stalk := x*rng.randf_range(.04,.48)
		var side := x.cross(Vector3.UP)*rng.randf_range(.009,.027)
		var scale_y := rng.randf_range(.45,.86) if kind==2 else rng.randf_range(.108,.417)
		var colour := Color(.143,.201,.055)*rng.randf_range(.62,1.34)
		_face(stalk-side,stalk+side,stalk*1.36+Vector3.UP*scale_y,stalk*1.094-side*.68+Vector3.UP*scale_y*.55,colour)
		if kind==1 and i%2==0:
			var bloom := stalk*1.3+Vector3.UP*scale_y
			for j in 4:
				var leaf := x.rotated(Vector3.UP,j*1.57)
				_face(bloom,bloom+leaf*.034+side*.37,bloom+leaf*.052,bloom+leaf*.034-side*.37,Color(.81,.8,.64))
	_tool.index()
	return _tool.commit()

func _collect(kind: int, p: Vector3, factor: Vector3, angle: float) -> void:
	# Several small spatial batches instead of one large always-visible field.
	var key := Vector3i(floori(p.x/52.),kind,floori(p.z/54.))
	if not _groups.has(key):
		_groups[key] = []
	_groups[key].append(Transform3D(Basis(Vector3.UP,angle).scaled(factor),p))


func tree(kind: int, p: Vector3, scale: float, distant := false) -> void:
	var spread := scale*(1.12 if kind<2 else 1.)
	_collect(kind+(10 if distant else 0),p,Vector3(spread,scale,spread),rng.randf()*TAU)


func footprint(origin: Vector3, size: Vector3, rotation: float) -> void:
	# Two pixels per metre. Do this once per visit, including when the same
	# room changes from a warm memory to a boarded-up house.
	var x := Vector2(origin.x,origin.z)*2.+Vector2(224.,188.)
	var radius := Vector2(size.x,size.z)
	var w := radius*absf(cos(rotation))+Vector2(radius.y,radius.x)*absf(sin(rotation))
	var turn := Transform2D(rotation,Vector2.ZERO)
	var start := Vector2i((x-w).floor())-Vector2i(3,3)
	var end := Vector2i((x+w).ceil())+Vector2i(4,4)
	for row in range(maxi(start.y,0),mini(end.y,376)):
		for col in range(maxi(start.x,0),mini(end.x,448)):
			var d := (turn*(Vector2(col+.5,row+.5)-x)).abs()-radius
			var shade := 1.-smoothstep(-.4,2.9,maxf(d.x,d.y))
			if shade>_contact_map.get_pixel(col,row).r:
				_contact_map.set_pixel(col,row,Color(shade,0.,0.))


func _fern() -> ArrayMesh:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 9:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,j*2.39)
		var side := ray.cross(Vector3.UP)
		var scale := .69+.31*sin(j*4.8)
		for i in 7:
			var u := i/7.
			var root := (ray*(.156+.84*u)+Vector3.UP*(.12+.78*sin(u*1.98)))*scale
			var along := (ray+Vector3.UP*cos(u*1.98))*.213*scale
			var green := Color(.116,.187,.055)*(.5+u*.71)
			var spread := side*(.024+.237*sin(u*2.87))*scale
			_face(root-side*.011,root+side*.011,root+along+side*.009,root+along-side*.009,green)
			for s in [-1,1]:
				var tip := root+spread*float(s)+along*.92
				_face(root,root+along*.56,tip,tip-along*.17-Vector3.UP*.021,green)
	_tool.index()
	return _tool.commit()


func scatter() -> void:
	_contact_map.generate_mipmaps()
	_soil.set_shader_parameter("contacts",ImageTexture.create_from_image(_contact_map))
	_contact_map = null
	# The solid walking edge sits in front of two more belts of trees.
	for i in (780 if sparse else 1310):
		var side := i%4
		var r := rng.randf_range(3.,57.)
		var p := Vector3(rng.randf_range(-145.,145.),0,(86.+r)*(-1 if side==0 else 1))
		if side>1:
			p=Vector3((104.+r)*(-1 if side==2 else 1),0,rng.randf_range(-121.,121.))
		if river and (p.z< -67.25 and p.z> -116.75 or p.x>86.25 and p.x<135.75):
			continue
		var kind := i%2 if i%5!=0 else 2
		tree(kind,p,rng.randf_range(.68,1.34),true)
	for i in (8900 if sparse else 25300):
		var x := rng.randf_range(-104.,104.)
		var z := rng.randf_range(-86.,86.)
		var road := minf(absf(fposmod(x,52.)-26.),absf(fposmod(z+30.,60.)-30.))
		if road<width-.62 or river and (x>86. or z< -67.):
			continue
		var reach := minf(1.,(road-.13)/2.3)*(.87+sin(x*.48+sin(z))*.34)
		var b := Vector3(x,0,z)
		var scale := Vector3(rng.randf_range(.7,1.4),rng.randf_range(.61,1.68)*reach,1.)
		var kind := 5 if i%11==0 and not war else 4
		_collect(kind,b,scale,i*2.39)
	for i in (315 if sparse else (1640 if woods else 680)):
		var p := Vector3(rng.randf_range(-101.,84. if river else 101.),0,
				rng.randf_range(-65. if river else -84.,84.))
		var road := minf(absf(fposmod(p.x,52.)-26.),absf(fposmod(p.z+30.,60.)-30.))
		if road>3.74 and (woods or road<7.5):
			_collect(7,p,Vector3.ONE*rng.randf_range(.62,1.51),i*2.4)
	if river:
		for i in 1450:
			var p := Vector3(rng.randf_range(-106.,86.),0,rng.randf_range(-68.1,-66.2))
			if i%2==0:
				p=Vector3(rng.randf_range(85.1,87.),0,rng.randf_range(-67.,89.))
			if absf(p.x+15.)<3. or absf(p.z-50.)<3.:
				continue
			_collect(6,p,Vector3(.88,rng.randf_range(.37,1.91),.88),i*2.4)
	for index: Vector3i in _groups:
		var list: Array = _groups[index]
		var kind := index.y%10
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _trees[kind] if kind<4 else _tufts[kind-4]
		mm.instance_count = list.size()
		for j in list.size():
			mm.set_instance_transform(j,list[j])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = foliage if kind<4 else grass
		node.visibility_range_end = 206. if kind<4 else (49. if sparse else 72.)
		node.visibility_range_end_margin = 5.
		if index.y>=4:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	_groups.clear()


func pond(at: Vector3, span: Vector2, height: float) -> void:
	# Away from the main river these are shallow, walkable pools.
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 42:
		var start := TAU*i/42.
		var a := Vector3(cos(start)*span.x,0,sin(start)*span.y)
		var b := Vector3(cos(start+TAU/42.)*span.x,0,sin(start+TAU/42.)*span.y)
		var edge := a*(1.+.077*sin(13.*start))
		var next := b*(1.+.077*sin(13.*(start+TAU/42.)))
		_tool.set_normal(Vector3.UP)
		for p in [Vector3.ZERO,edge,next]:
			_tool.add_vertex(p)
		for j in 6:
			var p := edge.lerp(next,j/6.)*rng.randf_range(.89,1.18)
			_collect(6,p+at,Vector3(1.,.51+rng.randf(),1.),TAU*rng.randf())
	var node := MeshInstance3D.new()
	node.mesh = _tool.commit()
	node.material_override = water
	node.position = at+Vector3.UP*height
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func slope(p: Vector3, size: Vector3) -> void:
	# Ragged, root-covered banks on the sides of the ravine.
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for i in 16:
		var row := PackedVector3Array()
		for j in 9:
			var height := sin(j*PI/8.)*sin(i*PI/15.)*rng.randf_range(.82,1.06)
			row.append(Vector3(j/8.-.5,height-.049,i/15.-.5)*size)
			if i>0 and j>0:
				_face(previous[j-1],previous[j],row[j],row[j-1],Color.WHITE)
		previous = row
	var node := MeshInstance3D.new()
	node.mesh = _tool.commit()
	node.position = p
	var soil := Surfaces.material("ground").duplicate() as StandardMaterial3D
	soil.albedo_color = Color(.462,.429,.299)
	node.material_override = soil
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(node)
