extends Node3D
## A child's view across the table. The plane of the bare boards is y=0.
## Both wrists and the slice are animated from the same contact points.
const Hand := preload("res://src/player/hand_rig.gd")
const SIDES := 96
const BREAD := """
shader_type spatial;
uniform sampler2D flour : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	vec2 p = (local.xy + vec2(local.z * .42,local.z * 1.52)) * 4.65;
	float coarse = texture(flour, p*.36).r;
	float fine = texture(flour, p*.56).r;
	float grain = texture(flour, p*2.35).r;
	float pits = smoothstep(.53,.72,fine*.89+grain*.11);
	vec3 crumb = mix(vec3(.084,.036,.018),vec3(.55,.34,.19),
		clamp(.45*coarse+.75*grain,0.,1.))*(1.-.69*pits);
	float score = smoothstep(.59,.68,coarse+.04*grain);
	vec3 baked = mix(vec3(.028,.008,.003),vec3(.235,.064,.016),fine*coarse*2.);
	baked += vec3(.142,.075,.04)*score*grain;
	ALBEDO = mix(crumb,baked,COLOR.r)*COLOR.g;
	ROUGHNESS = .87;
}
"""
const BOARD := """
shader_type spatial;
uniform sampler2D flecks : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 piece;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz; }
void fragment() {
	vec2 p = at.xz;
	float seed = floor((p.y+.5515)/.165);
	float rim = abs(fract((p.y+.5515)/.165)-.5);
	float broad = texture(flecks, p*vec2(.26,1.6)+.343*seed).r;
	vec2 knot = (p-vec2(.243*sin(7.*seed+1.1),-.471+.165*seed))*vec2(.49,1.);
	float whorl = length(knot);
	p.y += .011*broad+.00095*sin(p.x*19.)-.72*knot.y*exp(-whorl*53.);
	float grain = texture(flecks,p*vec2(.38,2.4)+.181*seed).r;
	float fibre = texture(flecks,p*vec2(.35,6.6)).r;
	float sand = texture(flecks,p*.9).r;
	float shade = .74*grain+.46*broad+.52*fibre+.22*sand-.62;
	shade -= .36*exp(-whorl*52.)+.14*smoothstep(.467,.5,rim);
	vec3 wood = mix(vec3(.045,.021,.011),vec3(.396,.236,.13),shade);
	vec2 local = at.xz-piece.xy;
	local = mat2(vec2(cos(piece.z),sin(piece.z)),vec2(-sin(piece.z),cos(piece.z)))*local;
	float edge = length(local/vec2(.109,.063));
	float ao = smoothstep(.7,1.18,edge);
	vec2 heel = (at.xz-vec2(-.284,.029))*mat2(vec2(.58,-.814),vec2(.814,.58));
	ao *= smoothstep(.45,1.18,length(heel/vec2(.109,.124)));
	vec2 tool = (at.xz-vec2(.245,.028))*mat2(vec2(.868,.497),vec2(-.497,.868));
	float d = length(vec2(tool.x, tool.y-clamp(tool.y,-.097,.136)));
	ao *= smoothstep(.004,.029,d);
	ALBEDO = wood*mix(.14,1.,ao);
	ROUGHNESS = .72+.2*grain;
}
"""
var _boards := ShaderMaterial.new()
var _camera := Camera3D.new()
var _slice := Node3D.new()
var _hands: Array[Hand] = []
var _rng := RandomNumberGenerator.new()
var _bread := ShaderMaterial.new()
var _coal := OmniLight3D.new()
var _apron: MeshInstance3D


func build() -> void:
	_rng.seed = 7118
	_room()
	_table()
	preload("res://src/rendering/household82.gd").new().place(self,"FamilyTowel")
	_baking()
	_woman()
	_light()
	_camera.near = .014
	_camera.far = 6.
	_camera.fov = 43.
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		var lens := CameraAttributesPractical.new()
		lens.dof_blur_far_enabled = true
		lens.dof_blur_far_distance = .71
		lens.dof_blur_far_transition = 1.04
		lens.dof_blur_amount = .093
		_camera.attributes = lens
	add_child(_camera)
	_camera.current = true
	pose(0.)


func pose(seconds: float) -> void:
	var t := clampf(seconds,0.,22.)
	# A short push, a hitch, then the last few centimetres. The two
	# hands settle on the crust separately and leave it separately.
	# Friction rises during each push. Move the effort to the hand
	# which stays on the crust for the last part of the slide.
	var first := smoothstep(4.81,5.24,t)*(1.-smoothstep(6.52,6.94,t))
	var last := smoothstep(7.,7.3,t)*(1.-smoothstep(8.47,8.94,t))
	var slide := .72*smoothstep(5.04,6.86,t)+.28*smoothstep(7.13,8.78,t)
	var lean := smoothstep(4.5,12.,t)
	var offer := smoothstep(2.03,6.98,t)-smoothstep(9.13,13.85,t)
	var breath := sin(1.67*t+.35*sin(.84*t))
	_apron.position = Vector3(.007*offer,.16+.004*breath,-.641+.063*offer+.004*breath)
	_slice.position = Vector3(lerpf(.022,.003,slide),.001,lerpf(-.049,.148,slide))
	_slice.rotation.y = lerpf(-.12,.044,slide)
	_boards.set_shader_parameter(&"piece",Vector3(_slice.position.x,_slice.position.z,_slice.rotation.y))
	for i in 2:
		var hand := _hands[i]
		var side := 2.*i-1.
		var reach := Hand.lag108(t-.37*i,2.08,4.58,.0 if GameState.flag("reduce_motion") else .036)
		var back := t-.59*i
		var leave := Hand.lag108(back,9.27,12.7,.0 if GameState.flag("reduce_motion") else .036)
		var free := 1. - reach + leave
		var lift := smoothstep(9.2,9.98,back) - smoothstep(10.3,12.65,back)
		var rest := smoothstep(10.5,14.4,back)
		var urge := smoothstep(10.14,10.68,back)-smoothstep(10.79,11.64,back) if i==1 else 0.
		var release := smoothstep(8.83,9.42,back)-leave
		var stroke := sin(PI*reach)+.65*sin(PI*leave)
		var offset := Vector3(side*(.118+.009*free),.063+.009*free+.049*lift,-.163-.05*free-.248*leave)
		offset.y += .023*stroke+.002*free*breath+.023*urge+.0035*release
		offset.y -= .018*rest
		offset.z += .033*urge-.04*rest*(1.-side)
		offset.x += side*(.031*rest+.012*stroke)
		var contact := _slice.transform*offset
		contact.x *= -side
		hand.wrist.position = contact
		hand.wrist.rotation = Vector3(-.105-.035*free+.084*rest+.17*urge, -PI+.415-.17*free-.075*side*slide+.58*rest, -.05+.16*rest+.116*stroke+.32*urge)
		var bend := .117+.093*free+.093*rest+.017*sin(t*2.+i)*free
		var curl := Vector4(.94,1.,1.15,1.44)*bend+Vector4(.045,.008,-.006,-.031)*(1.-free)
		curl += Vector4(-.052,-.009,.043,.06)*release+Vector4(.039,.07,.109,.118)*stroke
		curl += Vector4(-.061,-.048,.04,.09)*urge
		hand.pose(curl,.085+.15*free+.089*urge,.23-.17*rest+.052*stroke)
		var contact_amount := clampf(1.-smoothstep(.0,.128,free)-.63*release,0.,1.)
		var press := .48+first*(.43-.075*side)+last*(.38+.12*side)
		_settle(hand,contact_amount,press)
		hand.aim_sleeve(Vector3(-.29,.215+.055*slide+.004*breath,-.525+.059*offer))
		hand.sleeve.scale = Vector3(1.16,1.16,1.07)
	Hand.pair109(_hands[0],_hands[1])
	_camera.position = Vector3(.039-.025*lean,.212-.015*lean+.0017*sin(2.15*t),.567-.02*lean)
	_camera.look_at(Vector3(.004,.051,.035+.081*lean))
	_coal.light_energy = .41+.05*sin(5.2*t)+.023*sin(11.13*t)


# Keep the pads of the working fingers on the moving slice. The
# smaller fingers rest beside it. The table remains a lower limit.
func _settle(hand: Hand, amount: float, pressure: float) -> void:
	if amount<=.0:
		return
	var w := hand.wrist
	var frame := w.get_parent_node_3d().transform*w.transform
	var local := _slice.transform.affine_inverse()*frame
	var crust := local.affine_inverse()
	hand.touch_surface(crust*Vector3.UP*.023,crust.basis.y,amount*pressure)
	for i in 4:
		var j := 1+3*i
		var mcp := w.get_bone_global_pose(j)
		var dip := w.get_bone_global_pose(j+2)
		var pad: Vector3 = dip*Vector3(.0,-Hand.WIDTH[i]*.00091,-Hand.LENGTH[i].z*.00072)
		var p := local*pad
		var h := .044 if p.z>.0 else .058
		var section := Vector2(p.x/.103,p.z/h).length()
		var food := 1.-smoothstep(.93,1.08,section)
		var dy := maxf(-p.y,.023*food-p.y)
		if dy<.0:
			dy *= food
		var along := local.basis*(mcp.basis.x.cross(pad-mcp.origin))
		var drift := clampf(dy/maxf(.036,along.y),-.21,.29)
		var angle := drift*clampf(amount,.0,1.)
		var pose := w.get_bone_pose_rotation(j)*Quaternion(Vector3.RIGHT,angle)
		w.set_bone_pose_rotation(j,pose)


func _light() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("201823")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cbd6ed")
	env.ambient_light_energy = .34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.
	world.environment = env
	add_child(world)
	var sun := SpotLight3D.new()
	add_child(sun)
	sun.position = Vector3(-.97,.78,-.31)
	sun.look_at(Vector3(.09,0,.03))
	sun.spot_range = 3.62
	sun.spot_angle = 28.
	sun.spot_angle_attenuation = .89
	sun.light_energy = 2.72
	sun.light_color = Color("ffe6bf")
	sun.light_size = .084
	sun.shadow_enabled = true
	sun.shadow_bias = .015
	sun.shadow_normal_bias = .123
	var bounce := OmniLight3D.new()
	add_child(bounce)
	bounce.position = Vector3(.45,.37,.45)
	bounce.light_color = Color("ffce96")
	bounce.light_energy = .41
	bounce.omni_range = 1.33
	var winter := OmniLight3D.new()
	add_child(winter)
	winter.position = Vector3(-.69,.55,-.77)
	winter.light_color = Color("a4cafe")
	winter.light_energy = .84
	winter.omni_range = 1.56
	add_child(_coal)
	_coal.position = Vector3(.79,.09,-.86)
	_coal.light_color = Color("ff7a31")
	_coal.omni_range = 1.34


func _mat(tint: String, tile := "", repeat := Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.roughness = .87
	if tile != "":
		m.albedo_texture = load("res://assets/textures/pbr/"+tile+"/albedo.png")
		m.normal_enabled = true
		m.normal_texture = load("res://assets/textures/pbr/"+tile+"/normal.png")
		m.normal_scale = .43
		m.uv1_scale = repeat
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _part(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent,mesh,at,material)


func _oval(parent: Node3D, at: Vector3, radius: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 12
	var obj := _part(parent,mesh,at,material)
	obj.scale = radius*2.
	return obj


func _table() -> void:
	var seam := _mat("291b12")
	_box(self,Vector3(0,-.038,-.055),Vector3(1.59,.055,1.),seam)
	_boards.shader = Shader.new()
	_boards.shader.code = BOARD
	for i in 6:
		var board := _box(self,Vector3(0,-.021,-.469+.165*i),Vector3(1.6,.042,.1638),_boards)
		board.rotation.x = _rng.randf_range(-.005,.005)
	# Riveted wooden haft and a thin blade tapering to a rounded point.
	var knife := Node3D.new()
	add_child(knife)
	knife.position = Vector3(.24,.008,.028)
	knife.rotation.y = -.52
	var handle := _mat("6c361b","board")
	_oval(knife,Vector3(0,0,-.056),Vector3(.016,.01,.054),handle)
	var steel := _mat("e5ebf1","stove")
	steel.metallic = .35
	steel.roughness = .31
	for z in [-.081,-.025]:
		_oval(knife,Vector3(0,.009,z),Vector3(.0026,.0015,.0026),steel)
	_box(knife,Vector3(0,0,-.003),Vector3(.025,.013,.011),steel)
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A narrow bevel catches the light along the left edge.
	var edge := [Vector2(-.015,.0),Vector2(-.014,.098),Vector2(-.013,.115),
			Vector2(-.009,.127),Vector2(-.004,.137),Vector2(.004,.146),Vector2(.012,.153)]
	for i in edge.size():
		var p: Vector2 = edge[i]
		var y := -.006*(p.y/.153)
		for j in 3:
			var x := p.x if j==0 else (minf(p.x+.003,.012) if j==1 else .012)
			blade.set_uv(Vector2(x*4.,p.y*4.))
			blade.add_vertex(Vector3(x,y+Vector3(-.001,.0,.001)[j],p.y))
			if i>0 and j<2:
				var a := (i-1)*3+j
				for idx in [a,a+1,a+3,a+3,a+1,a+4]:
					blade.add_index(idx)
	blade.generate_normals()
	blade.generate_tangents()
	_part(knife,blade.commit(),Vector3.ZERO,steel)
	var flake := _mat("c79156")
	var dark := _mat("763f22")
	for i in 74:
		var x := _rng.randfn(-.129,.065)
		var z := _rng.randfn(.072,.048)
		var r := _rng.randf_range(.0005,.00245)
		var bit := _box(self,Vector3(x,r*.54,z),Vector3(r*1.65,r,r*1.2),dark if i%4==0 else flake)
		bit.rotation = Vector3(.33,8.*i,.15)


func _baking() -> void:
	var flour := FastNoiseLite.new()
	flour.frequency = .228
	flour.fractal_octaves = 4
	var texture := flour.get_image(512,512)
	texture.generate_mipmaps()
	_bread.shader = Shader.new()
	_bread.shader.code = BREAD
	var grain := ImageTexture.create_from_image(texture)
	_bread.set_shader_parameter(&"flour",grain)
	_boards.set_shader_parameter(&"flecks",grain)
	var loaf := _part(self,_baked_mesh(false),Vector3(-.231,.044,.055),_bread)
	loaf.rotation.y = 1.045
	add_child(_slice)
	var piece := _part(_slice,_baked_mesh(true),Vector3(0,.023,0),_bread)
	piece.rotation.x = -PI*.5


func _baked_mesh(slice: bool) -> ArrayMesh:
	# Both cuts share a flattened underside, a rounded shoulder and a
	# thin toasted rim. A loaf recedes from the cut face into a dome.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Vector3] = [Vector3(.0001,0,0),Vector3(.89,0,0),
			Vector3(.925,0,.045),Vector3(.963,0,.75),Vector3(.99,0,1)]
	if slice:
		rings.append_array([Vector3(1.01,-.004,1),Vector3(1.,-.019,1),Vector3(.99,-.023,1),
				Vector3(.946,-.023,1),Vector3(.91,-.023,0),Vector3(.0001,-.023,0)])
	else:
		for i in 28:
			var a := .024+1.546*i/27.
			rings.append(Vector3(pow(cos(a),.75),-.181*sin(a),1))
	for i in rings.size():
		var ring := rings[i]
		for j in SIDES:
			var a := TAU*j/SIDES
			var radius := ring.x*(1.+.013*sin(7.*a)+.0045*cos(31.*a)+.007*sin(17.*a+ring.y*212.))
			var x := .103*cos(a)*radius
			var h := sin(a)
			var y := .058*h*radius if h>0 else -.044*pow(-h,.39)*radius
			var z := ring.y+.00085*sin(71.*x+134.*y)
			if not slice and i>4:
				y -= .0425*(1.-radius)
			surface.set_color(Color(ring.z,.89+.1*sin(6.*a+z*85.),0))
			surface.add_vertex(Vector3(x,y,z))
			if i>0:
				var p := (i-1)*SIDES+j
				var q := (i-1)*SIDES+(j+1)%SIDES
				for idx in [p,q,p+SIDES,q,q+SIDES,p+SIDES]:
					surface.add_index(idx)
	surface.generate_normals()
	return surface.commit()


func _woman() -> void:
	var apron := ShaderMaterial.new()
	apron.shader = Shader.new()
	apron.shader.code = """
shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX*vec3(.432,.94,.352); }
void fragment() {
	vec2 lines = vec2(at.x+.004*sin(58.*at.x+at.y*1.7),at.y+.008*sin(at.x*14.));
	vec2 weave = sin(lines*245.);
	float check = smoothstep(.28,.48,weave.x)+smoothstep(.76,.87,weave.y);
	ALBEDO = mix(vec3(.045,.033,.031),vec3(.148,.069,.056),check*.5);
	ALBEDO += vec3(.034,.024,.021)*sin(lines.x*168.);
	ROUGHNESS = .92;
}
"""
	_apron = _oval(self,Vector3(0,.16,-.641),Vector3(.216,.47,.176),apron)
	var thread := _mat("f4d197")
	var cuff := _mat("803127")
	for i in 2:
		var mount := Node3D.new()
		add_child(mount)
		mount.scale.x = 1.-2.*i
		var hand := Hand.new()
		hand.mount(mount,null if i==0 else _hands[0])
		_hands.append(hand)
		hand.wrist.scale = Vector3(1.11,1.05,1.145)
		hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hand.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hand.tint_skin(Color("cd9174"),.35,.094)
		var wool := _mat("e4bfb0")
		wool.vertex_color_use_as_albedo = true
		hand.sleeve.material_override = wool
		for z in [.023,.033,.036]:
			var band := CylinderMesh.new()
			band.top_radius = .032
			band.bottom_radius = .032
			band.height = .004 if z==.023 else .0016
			var hem := _part(hand.sleeve,band,Vector3(0,0,z),cuff if z!=.033 else thread)
			hem.rotation.x = PI*.5
			hem.scale.z = .92


func _room() -> void:
	var logs := _mat("885536","logs",Vector3(2.,2.,1.))
	_box(self,Vector3(0,.23,-1.89),Vector3(5.,2.8,.15),logs)
	var pine := _mat("c19975","wood")
	for x in [-.88,.89]:
		_box(self,Vector3(x,-.26,-1.33),Vector3(1.47,.062,.36),pine)
		_box(self,Vector3(x,-.087,-1.51),Vector3(1.47,.13,.033),pine)
	# Light across the snow seen through the lower panes.
	var glass := _mat("9eb8c6","plaster")
	glass.emission_enabled = true
	glass.emission = Color("9abfe6")
	glass.emission_energy_multiplier = 2.13
	glass.emission_texture = glass.albedo_texture
	_box(self,Vector3(-1.,.51,-1.77),Vector3(.87,1.14,.033),glass)
	var snow := _mat("dee9ff")
	snow.emission_enabled = true
	snow.emission = Color("bfd6eb")
	snow.emission_energy_multiplier = 2.24
	for i in 8:
		_oval(self,Vector3(-1.37+.104*i,-.028,-1.744),Vector3(.108,.047+.028*sin(2.07*i),.012),snow)
	var frame := _mat("a18f77","board")
	for x in [-1.46,-1.15,-.86,-.55]:
		_box(self,Vector3(x,.51,-1.73),Vector3(.042,1.16,.071),frame)
	for y in [-.05,.31,.7]:
		_box(self,Vector3(-1.,y,-1.73),Vector3(.96,.042,.073),frame)
	_box(self,Vector3(-1.,-.09,-1.7),Vector3(1.04,.061,.23),pine)
	var clay := _mat("8f4e32")
	_oval(self,Vector3(-.71,.053,-1.657),Vector3(.082,.131,.078),clay)
	_oval(self,Vector3(-.71,.153,-1.657),Vector3(.049,.082,.046),clay)
	# Whitewashed oven with a heavy projecting hearth and soot-dark arch.
	var lime := _mat("f7e3cb","plaster")
	_box(self,Vector3(.945,.32,-1.45),Vector3(1.19,2.1,.81),lime)
	_box(self,Vector3(.945,-.097,-1.08),Vector3(1.24,.099,.46),lime)
	var soot := _mat("30261e")
	var dark := _mat("170c0a")
	_oval(self,Vector3(.86,.06,-1.045),Vector3(.334,.309,.033),soot)
	_oval(self,Vector3(.86,.053,-1.027),Vector3(.286,.266,.033),dark)
	var hot := _mat("c34d1d")
	hot.emission_enabled = true
	hot.emission = Color("eb5816")
	hot.emission_energy_multiplier = 1.82
	for i in 14:
		_oval(self,Vector3(.66+.026*i,_rng.randf_range(-.044,-.026),-.976),Vector3(.027,.014,.025),hot if i%3==0 else soot)
	_oval(self,Vector3(.612,.027,-.921),Vector3(.104,.086,.092),dark)
	_oval(self,Vector3(.612,.109,-.921),Vector3(.096,.015,.083),soot)
