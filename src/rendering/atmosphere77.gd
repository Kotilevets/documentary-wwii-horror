extends Node3D
## Time is supplied by the chapter so distant motion also stops for dialogue.
## The two low passes use a fixed course over the meadow, never tracking
## the boy. Their timing and silhouettes are invented for this episode.

const SHADE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
float ellipse(vec2 p,vec2 span){
	return length(p/span)-1.;
}
void fragment(){
	vec2 p=(UV-.5)*vec2(27.,20.);
	p.x=abs(p.x);
	float body=ellipse(p,vec2(.91,7.67))*.91;
	float wing=max(p.x-10.12,abs(p.y+1.26-.073*p.x)-2.04+.117*p.x);
	float tail=max(p.x-3.54,abs(p.y-5.51)-1.21+.182*p.x);
	float engines=ellipse(p-vec2(2.84,-1.93),vec2(.83,2.4))*.83;
	float edge=min(min(body,wing),min(tail,engines));
	ALBEDO=vec3(.012,.009,.008);
	ALPHA=.60*(1.-smoothstep(-.86,.94,edge));
}"""
const PLUME := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float time_s;
uniform float dusk;
uniform float seed;
uniform float density;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 right=normalize(vec3(INV_VIEW_MATRIX[0].x,.001,INV_VIEW_MATRIX[0].z));
	vec3 up=vec3(.43+.052*sin(.23*time_s+seed),1.,-.14+.057*cos(.19*time_s+seed));
	p+=(up-vec3(.0,1.,.0))*p.y;
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(right,0.),vec4(up,0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),vec4(p,1.));
}
void fragment(){
	float y=1.-UV.y;
	float x=2.*UV.x-1.;
	float drift=.072*sin(4.66*y-.236*time_s+seed);
	vec2 uv=vec2(.34*x+seed,.84*y-.034*time_s);
	float wave=texture(cloud,uv).r;
	float detail=texture(cloud,2.51*uv+vec2(.053*seed,.037*time_s)).r;
	float fringe=texture(cloud,5.23*uv-vec2(.02*time_s,.03*seed)).r;
	float offset=.17*(wave-.5)+.095*(detail-.5)+drift;
	float width=.122+.58*y+.17*wave;
	float d=abs(x+offset)+.51*(.5-wave)+.25*(.5-detail)+.144*(.5-fringe);
	float vapor=(1.-smoothstep(width*.19,width,d))*smoothstep(.0,.13,y);
	vapor*=(1.-smoothstep(.376,.993,y))*(.36+.84*wave*detail);
	vec3 soot=mix(vec3(.026,.025,.023),vec3(.163,.151,.137),y*wave+.39*detail);
	ALBEDO=soot*(1.-.78*dusk)+vec3(.107,.036,.012)*(1.-smoothstep(.09,.26,y))*dusk;
	ALPHA=clamp(vapor*density,0.,.93);
}"""

var _flock: Array[Node3D] = []
var _centres: Array[Vector3] = []
var _phases: Array[float] = []
var _planes: Array[Node3D] = []
var _shadows: Array[Node3D] = []
var _smoke: Array[ShaderMaterial] = []
var _builder: SurfaceTool
var _moving := true
static var _noise: Texture2D


func build(leg: int, seed_value: int) -> void:
	_moving = not GameState.flag("reduce_motion")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	if leg<3:
		if _moving:
			_build_birds(rng)
	elif leg==3:
		_build_flight()
	elif leg in [8,9]:
		_build_smoke(leg==9,rng)


func pose(clock: float, camera_at: Vector3, raid: float) -> void:
	for i in _flock.size():
		var bird := _flock[i]
		var home := _centres[i]
		bird.visible = home.distance_squared_to(camera_at)<10404.
		if not bird.visible:
			continue
		var phase := _phases[i]
		var radius := 16.4+3.1*sin(phase)
		var omega := .395+.057*cos(phase)
		var a := omega*clock+phase
		var bank := -.257-.119*sin(1.37*a)
		var angle := .167*cos(2.*a)+.071*sin(a)
		var circle := Basis(Vector3.UP,a)
		var drift := Vector3(radius*cos(a),1.08*sin(2.*a)+.71*cos(a),-radius*sin(a))
		var tilt := circle*Basis(Vector3.RIGHT,angle)*Basis(Vector3.BACK,bank)
		bird.transform = Transform3D(tilt.scaled(Vector3.ONE*1.17),home+drift)
		# A brief flutter followed by a longer glide through the bend.
		var strength := smoothstep(.074,.593,sin(clock*1.847+phase))
		var stroke := .115+.031*sin(a*4.)+.592*strength*sin(clock*27.3+phase)
		(bird.get_child(0) as Node3D).rotation.z = -stroke
		(bird.get_child(1) as Node3D).rotation.z = stroke
	for i in _planes.size():
		_pass(i,raid)
	if _moving:
		for mat in _smoke:
			mat.set_shader_parameter("time_s",clock)


func _start() -> void:
	_builder = SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .86
	_builder.set_material(mat)


func _end() -> Mesh:
	_builder.index()
	var mesh := _builder.commit()
	_builder = null
	return mesh


func _panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,light: float) -> void:
	_builder.set_normal((c-a).cross(b-a).normalized())
	_builder.set_color(Color(light*.92,light,light*.98))
	for p in [a,b,c,a,c,d]:
		_builder.add_vertex(p)


func _visual(owner_node: Node3D, model: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = model
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner_node.add_child(part)
	return part


func _build_birds(rng: RandomNumberGenerator) -> void:
	_start()
	_panel(Vector3(0,0,-.157),Vector3(-.052,0,.0),Vector3(0,0,.16),Vector3(.052,0,.0),.034)
	_panel(Vector3(0,.041,-.137),Vector3(0,-.04,-.04),Vector3(0,.0,.133),Vector3(0,.038,.054),.027)
	for side in [-1.,1.]:
		var s := float(side)
		_panel(Vector3(0,0,.051),Vector3(.036*s,.0,.06),Vector3(.081*s,.013,.234),Vector3(.006*s,0,.144),.022)
	var body := _end()
	_start()
	_panel(Vector3(.0,.0,-.074),Vector3(.189,.036,-.072),Vector3(.266,.009,.038),Vector3(.0,0,.087),.033)
	_panel(Vector3(.189,.036,-.072),Vector3(.391,.004,.098),Vector3(.324,-.016,.103),Vector3(.266,.009,.038),.019)
	var wing := _end()
	for j in 12:
		var centre := Vector3(-78.+52.*(j%4),rng.randf_range(7.37,10.07),-60.+60.*floorf(j/4.))
		var phase := rng.randf_range(-PI,PI)
		for k in 3:
			var bird := _visual(self,body)
			_visual(bird,wing).scale.x = -1.
			_visual(bird,wing)
			_flock.append(bird)
			_centres.append(centre+Vector3(k*1.6,.873*k,-.8*k))
			_phases.append(phase+(.342*k if k<2 else 3.08))
			bird.hide()


func _hull(root: Vector3, sections: Array, radius: float) -> void:
	for i in sections.size()-1:
		var p: Vector3 = sections[i]
		var q: Vector3 = sections[i+1]
		for step in 12:
			var a := TAU*step/12.
			var b := a+TAU/12.
			var u := Vector3(cos(a),sin(a),0)*radius
			var v := Vector3(cos(b),sin(b),0)*radius
			var tail := root+Vector3.BACK*p.x
			var nose := root+Vector3.BACK*q.x
			var back := Vector3(p.y,p.z,1.)
			var front := Vector3(q.y,q.z,1.)
			_panel(tail+u*back,tail+v*back,nose+v*front,nose+u*front,.068-.034*sin(a))

func _build_flight() -> void:
	# A twin-engined silhouette with a glazed nose and a single fin.
	# No type or unit is identified in Kolya's fictional scene.
	_start()
	_hull(Vector3.ZERO,[Vector3(7.43,.04,.05),Vector3(6.7,.24,.31),
		Vector3(1.3,.77,.91),Vector3(-3.76,.91,1.08),Vector3(-6.43,.75,.93),
		Vector3(-7.23,.43,.65),Vector3(-7.72,.05,.06)],1.)
	for side in [-1,1]:
		var s := float(side)
		var root := Vector3(2.84*s,-.267,0)
		_hull(root,[Vector3(.58,.14,.12),Vector3(-.66,.88,.79),Vector3(-3.82,1.,1.),
			Vector3(-4.37,.41,.42),Vector3(-4.58,.121,.121)],.69)
		for upper in [-.25,.25]:
			var h := float(upper)
			var a := Vector3(.173*s,h,-3.31)
			var b := Vector3(8.81*s,.41+h*.313,-1.96)
			var c := Vector3(9.92*s,.56+h*.17,.08)
			var d := Vector3(1.04*s,h,.87)
			_panel(a,b,c,d,.072 if h<0 else .03)
			_panel(b,Vector3(10.03*s,.572,-1.28),Vector3(10.09*s,.582,-.58),c,.048)
		_panel(Vector3(.0,-.25,-3.31),Vector3(.0,.25,-3.31),Vector3(8.81*s,.482,-1.96),
			Vector3(8.81*s,.32,-1.96),.045)
		_panel(Vector3(.0,.092,4.23),Vector3(3.43*s,.24,5.06),
			Vector3(3.56*s,.24,6.51),Vector3(.0,.1,6.72),.046)
		_panel(Vector3(.034*s,.0,4.82),Vector3(.034*s,2.38,6.04),
			Vector3(.034*s,2.23,7.27),Vector3(.034*s,0.,7.53),.03)
		# The canopy rises proud of the centre section.
		_panel(Vector3(.78*s,.55,-6.23),Vector3(.63*s,1.27,-5.04),
			Vector3(.61*s,1.27,-3.78),Vector3(.83*s,.47,-2.62),.121)
	var outline := _end()
	var shader := Shader.new()
	shader.code = SHADE
	var shadow := ShaderMaterial.new()
	shadow.shader = shader
	var patch := PlaneMesh.new()
	patch.size = Vector2(27.,20.)
	patch.material = shadow
	var rotor := CylinderMesh.new()
	rotor.height = .024
	rotor.bottom_radius = 1.64
	rotor.top_radius = 1.64
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.07,.07,.07,.134)
	rotor.material = glass
	for j in 2:
		var plane := _visual(self,outline)
		for x in [-2.84,2.84]:
			var disc := _visual(plane,rotor)
			disc.position = Vector3(x,-.267,-4.41)
			disc.rotation.x = PI*.5
		_planes.append(plane)
		_shadows.append(_visual(self,patch))
		plane.hide()
		_shadows[j].hide()


func _pass(index: int, raid: float) -> void:
	# Along the open diagonal from the ferry to the field. The first is
	# head-on. A second crosses from the left with its far wing raised.
	var first := index==0
	var elapsed := 20.-raid-(6.65 if first else 13.41)
	var alive := raid>0. and absf(elapsed)<6.13
	var plane := _planes[index]
	var shadow := _shadows[index]
	plane.visible = alive
	shadow.visible = alive
	if not alive:
		return
	var course := Vector3(.59,0,-.807) if first else Vector3(-.427,0,-.904)
	var centre := Vector3(24.,17.8,-27.) if first else Vector3(-11.,20.2,-11.)
	var distance := elapsed*(58.7 if first else 54.8)
	var p := centre+course*distance
	p.y += .00061*distance*distance
	var bearing := Basis.looking_at(course,Vector3.UP)
	var bank := .126*cos(elapsed*.69) if first else -.209*sin(elapsed*.82+1.33)
	plane.transform = Transform3D(bearing*Basis(Vector3.RIGHT,.00122*distance)*Basis(Vector3.FORWARD,bank),p)
	# The leg's sun is 43 degrees up, 19 degrees from the Z axis. A soft
	# ground projection remains visible with directional shadows disabled.
	var offset := Vector3(-.3491,0.,-1.014)*p.y
	shadow.transform = Transform3D(bearing,Vector3(p.x,.021,p.z)+offset)


func _build_smoke(night: bool, rng: RandomNumberGenerator) -> void:
	if not _noise:
		var field := FastNoiseLite.new()
		field.seed = 92542
		field.frequency = .032
		field.fractal_octaves = 4
		_noise = ImageTexture.create_from_image(field.get_seamless_image(192,192))
	var shader := Shader.new()
	shader.code = PLUME
	# Bases lie beyond the limits, below the tree line. Nearby columns
	# mingle with one another, leaving stretches of clean horizon.
	var points := [Vector2(-116.,-46.),Vector2(-122.,-24.),Vector2(39.,-129.),
			Vector2(57.,-131.),Vector2(126.,36.),Vector2(-31.,113.),Vector2(-4.,-110.)]
	if night:
		points = [Vector2(-109.,8.),Vector2(-119.,37.),Vector2(94.,-101.),
				Vector2(77.,-104.),Vector2(-52.,-106.),Vector2(31.,107.)]
	for site: Vector2 in points:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("cloud",_noise)
		mat.set_shader_parameter("seed",rng.randf_range(.1,11.4))
		mat.set_shader_parameter("density",rng.randf_range(.98,1.28)*(.93 if night else 1.48))
		mat.set_shader_parameter("dusk",float(night))
		var shape := QuadMesh.new()
		var height := rng.randf_range(42.,82.)
		shape.size = Vector2(rng.randf_range(31.,62.),height)
		shape.material = mat
		var column := _visual(self,shape)
		column.position = Vector3(site.x,height*.5,site.y)
		column.extra_cull_margin = 64.
		_smoke.append(mat)
