extends "res://src/rendering/camp_clearing.gd"
## A window over the garden. One metre in the room is also one metre in
## the tabletop close-ups. The working edge of the boards is y = .760.
const Bench := preload("res://src/rendering/camp_photographer.gd").Joinery
const CampPhoto := preload("res://assets/textures/ui/camp_print.png")
const WALNUT := Color(.224,.105,.052,.23)
const PINE := Color(.374,.192,.086,.25)
const DARK := Color(.094,.049,.028,.21)
const LINEN := Color(.732,.601,.399,.68)
const JADE := Color(.077,.224,.183,.73)
const CREAM := Color(.773,.672,.483,.76)
const RUSSET := Color(.542,.103,.057,.75)
const BRASS := Color(.48,.271,.077,.47)
const GREEN := Color(.112,.233,.072,.77)
const FILM := """
shader_type canvas_item;
uniform float time;
void fragment(){
	vec3 c=texture(TEXTURE,UV).rgb;
	vec2 d=(UV-.5)*vec2(1.23,1.);
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+time,vec2(.06711056,.00583715))))-.5;
	float y=dot(c,vec3(.23,.66,.11));
	vec3 warm=(c-.4)*1.084+.4+vec3(.016,.017,.024);
	warm*=mix(vec3(.976,1.012,1.036),vec3(1.055,1.02,.918),y);
	COLOR=vec4(warm*(1.-.382*dot(d,d))+.011*grain,1.);
}"""
const WALL := """
shader_type spatial;
void fragment(){
	vec2 w=UV*vec2(27.,13.);
	float line=.79+.1*cos(6.283*w.x)+.05*cos(12.566*w.x);
	vec2 d=fract(w)-.5;
	vec2 s=vec2(d.x+.137*sin(6.283*d.y),d.y);
	float stem=1.-smoothstep(.006,.015,abs(s.x));
	float leaves=1.-smoothstep(.051,.068,length(vec2(abs(s.x)-.08,abs(s.y)-.09)*vec2(.68,1.4)));
	float petals=length(d*vec2(.7,1.2))-.041*cos(5.*atan(d.y,d.x+.00001));
	float blossom=1.-smoothstep(.078,.097,petals);
	ALBEDO=mix(vec3(.138,.233,.201)*line,vec3(.412,.406,.224),.55*max(stem,max(leaves,blossom)));
	ROUGHNESS=.9;
}"""
const GARDEN := """
shader_type spatial;
render_mode unshaded;
uniform float hour;
float hash(vec2 p){return fract(sin(dot(p,vec2(416.3,217.1)))*879.19);}
void fragment(){
	vec2 p=UV*vec2(1.5,1.0);
	vec3 sky=mix(vec3(1.7,1.78,1.6),vec3(1.13,1.42,1.64),UV.y);
	for(int i=1;i<=5;i++){
		float n=float(i);
		vec2 w=(p+vec2(.009*sin(hour*.92+n),.004*cos(hour+n)))*(7.+n*3.1);
		vec2 tile=floor(w);
		float v=hash(tile);
		float r=length(fract(w)-.5);
		float leaves=(1.-smoothstep(.31,.82,r))*(.44+.56*v);
		leaves*=smoothstep(.055,.65,UV.y+.34*cos(p.x*4.+n*.34)+v*.41);
		vec3 b=mix(vec3(.162,.394,.114),vec3(1.29,1.42,.51),v);
		sky=mix(sky,b,leaves);
	}
	ALBEDO=sky;
}"""
const CLOTH := """
shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec2 xy=UV*vec2(420.,1700.);
	float fibre=.012*cos(xy.x*1.71)+.011*sin(xy.y*1.82)+.046*sin(xy.x*1.1+xy.y);
	float d=min(UV.x,1.-UV.x);
	float hem=max(1.-smoothstep(.009,.013,abs(d-.041)),1.-smoothstep(.004,.009,abs(d-.181)));
	float cross=abs((d-.11)*5.)+abs(fract(UV.y*19.)-.5);
	hem=max(hem,1.-smoothstep(.064,.086,abs(cross-.238)));
	vec3 c=mix(vec3(.695,.566,.389),vec3(.385,.049,.029),hem);
	ALBEDO=c*(.96+fibre);
	ROUGHNESS=.91;
}"""
var _carve := Bench.new()
var _garden: ShaderMaterial
var _focus := CameraAttributesPractical.new()
var _focus_on := false


func assemble(screen: SubViewportContainer, still: bool, quality: int) -> void:
	_still = still
	_rich = quality>0
	_focus_on = _rich and RenderingServer.get_current_rendering_method()=="forward_plus"
	_grade = _material(FILM)
	screen.material = _grade
	camera.near = .008
	camera.far = 17.
	add_child(camera)
	camera.current = true
	_rng.seed = 64122
	_carve.prepare(quality)
	_lighting()
	_carve.begin()
	_house()
	_shelf()
	_table()
	_carve.end(self,"Room")
	Props.rest(self,"mug",Vector3(.659,.76,.213),-.38)
	Props.rest(self,"spool",Vector3(-.642,.76,.425),.38)
	Props.rest(self,"bottle",Vector3(1.102,1.034,-1.34),.75)
	_shelf_kettle()
	sample(.0)


func _shelf_kettle() -> void:
	# The kettle has its own validated parts and enamel tones. The full-size
	# study is for a hearth, with its spout along -Z. Face it along the shelf.
	var p := Vector3(.854,.761,-1.329)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if preload("res://src/rendering/kettle_study.gd").append(surface,Vector3.ZERO):
		var enamel := ShaderMaterial.new()
		enamel.shader = Props._finish()
		enamel.set_shader_parameter("bounce",.085)
		surface.set_material(enamel)
		surface.index()
		var pot := MeshInstance3D.new()
		pot.name = "Kettle"
		pot.mesh = surface.commit()
		pot.position = p
		pot.rotation.y = -1.42
		pot.scale = Vector3.ONE*.51
		pot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pot)
	else:
		var c := _carve
		c.begin()
		c.tube(p,p+Vector3.UP*.071,.071,CREAM,.093,24)
		c.tube(p+Vector3.UP*.071,p+Vector3.UP*.121,.093,CREAM,.061,24)
		c.tube(p+Vector3.UP*.121,p+Vector3.UP*.131,.066,JADE,.043,24)
		c.egg(p+Vector3.UP*.138,Vector3(.017,.014,.017),DARK)
		c.tube(p+Vector3(.071,.061,.0),p+Vector3(.172,.139,.0),.032,CREAM,.016)
		for i in 16:
			var a := PI*i/16.
			var b := PI*(i+1)/16.
			c.tube(p+Vector3(.077*cos(a),.101+.093*sin(a),.0),
					p+Vector3(.077*cos(b),.101+.093*sin(b),.0),.006,DARK)
		c.end(self,"StockKettle")
	Props.contact(self,"KettleContact",p,Vector2(.192,.192))


func _lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("d7d1b3")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f6f1e4")
	env.ambient_light_energy = .56
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.031
	env.tonemap_white = 3.2
	var backdrop := WorldEnvironment.new()
	backdrop.environment = env
	add_child(backdrop)
	if _focus_on:
		env.ssao_enabled = true
		env.ssao_radius = .224
		env.ssao_intensity = 2.
		env.ssao_detail = .78
		camera.attributes = _focus
		_focus.dof_blur_far_enabled = true
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.light_energy = 1.94
	sun.light_color = Color("ffe6bf")
	sun.shadow_enabled = _rich
	sun.shadow_bias = .017
	sun.shadow_normal_bias = .7
	sun.directional_shadow_max_distance = 5.
	sun.shadow_blur = 1.62
	sun.light_angular_distance = .89 if _rich else 0.
	sun.look_at(Vector3(.92,-.61,-.37))
	for i in 2:
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = Vector3(-1.04,1.66,-.76) if i==0 else Vector3(.35,1.88,1.29)
		lamp.light_color = Color("f5fcff") if i==0 else Color("fff4db")
		lamp.light_energy = 1.61 if i==0 else .87
		lamp.omni_range = 3.39
		lamp.omni_attenuation = 1.12
		lamp.light_specular = .53


func _panel(label: String, p: Vector3, dims: Vector2, surface: Material, pitch := .0) -> void:
	var panel := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = dims
	sheet.material = surface
	panel.mesh = sheet
	panel.name = label
	panel.position = p
	panel.rotation.x = pitch
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)


func _house() -> void:
	var c := _carve
	for i in 17:
		c.box(Vector3(.0,-.038,-1.56+i*.216),Vector3(5.,.076,.214),WALNUT if i%2 else PINE)
	_panel("Wallpaper",Vector3(.0,1.41,-1.64),Vector2(5.4,2.88),_material(WALL))
	c.box(Vector3(.0,.364,-1.61),Vector3(5.32,.722,.047),WALNUT)
	c.box(Vector3(.0,.729,-1.574),Vector3(5.32,.062,.093),PINE)
	for i in 36:
		c.box(Vector3((i-18)*.14,.36,-1.58),Vector3(.017,.713,.029),PINE)
	_garden = _material(GARDEN)
	_panel("Orchard",Vector3(-.935,1.528,-1.564),Vector2(1.57,1.422),_garden)
	for x in [-1.72,-.935,-.15]:
		c.box(Vector3(x,1.519,-1.511),Vector3(.063,1.53,.1),CREAM)
	for y in [.826,1.72,2.232]:
		c.box(Vector3(-.935,y,-1.511),Vector3(1.64,.071,.1),CREAM)
	c.box(Vector3(-.931,.816,-1.421),Vector3(1.84,.066,.363),LINEN)
	c.tube(Vector3(-1.87,2.34,-1.38),Vector3(.033,2.34,-1.38),.021,DARK)
	for side: int in [-1,1]:
		var begin := -.935+side*.746
		for j in 17:
			var width := .026
			var x := begin+side*(j-8.)*width
			var z := -1.379+.044*sin(j*2.52)
			var narrow := lerpf(x,begin,.47)
			c.rail(Vector3(x,2.33,z),Vector3(narrow,1.017,z),width*1.43,.052,LINEN)
			c.rail(Vector3(narrow,1.017,z),Vector3(x,.66+.049*cos(j*.72),z+.033),width*1.42,.05,LINEN)
		c.box(Vector3(begin,1.017,-1.317),Vector3(.282,.062,.04),RUSSET)
	_geranium(Vector3(-1.146,.849,-1.355))
	_framed(Vector3(.391,1.65,-1.57))


func _geranium(origin: Vector3) -> void:
	var c := _carve
	c.tube(origin,origin+Vector3.UP*.167,.092,RUSSET,.127,30)
	c.tube(origin+Vector3.UP*.143,origin+Vector3.UP*.182,.133,WALNUT,.131,30)
	for i in 29:
		var a := i*2.4
		var bud := origin+Vector3(.228*sin(a),.18+.236*_rng.randf(),.11*cos(a))
		c.tube(origin+Vector3.UP*.146,bud,.0038,GREEN,.0023,6)
		if i%4==0:
			for j in 7:
				c.egg(bud+Vector3(sin(1.87*j),cos(1.87*j),sin(3.21*j))*.025,Vector3.ONE*.02,RUSSET,Vector3.ZERO,10)
		else:
			c.egg(bud,Vector3(.069,.014,.042),GREEN,Vector3(.72,a,sin(a)*.59),10)


func _framed(p: Vector3) -> void:
	var c := _carve
	c.box(p,Vector3(.494,.365,.039),DARK)
	c.box(p+Vector3.BACK*.022,Vector3(.45,.32,.01),CREAM)
	var print_mat := StandardMaterial3D.new()
	print_mat.albedo_texture = CampPhoto
	print_mat.albedo_color = Color("ffe6c3")
	_panel("Family",p+Vector3.BACK*.029,Vector2(.382,.255),print_mat)


func _shelf() -> void:
	var c := _carve
	c.box(Vector3(1.293,1.02,-1.53),Vector3(1.223,2.04,.082),DARK)
	for x in [.69,1.9]:
		c.box(Vector3(x,1.02,-1.409),Vector3(.082,2.04,.36),WALNUT)
	for y in [.74,1.013,1.34,1.673,2.013]:
		c.box(Vector3(1.29,y,-1.392),Vector3(1.247,.042,.394),PINE)
	for j in 2:
		var x := .997+j*.586
		c.box(Vector3(x,.385,-1.23),Vector3(.571,.71,.044),WALNUT)
		c.box(Vector3(x,.385,-1.2),Vector3(.469,.62,.034),PINE)
		c.egg(Vector3(1.226+j*.126,.56,-1.154),Vector3.ONE*.027,BRASS)
	for j in 7:
		var p := Vector3(1.424,.767+.031*j,-1.302)
		c.tube(p,p+Vector3.UP*.028,.089,CREAM,.115,28)
	for i in 3:
		var p := Vector3(.899+.32*i,1.522,-1.446)
		c.tube(p,p+Vector3.BACK*.036,.137,CREAM,.11,32)
		c.tube(p+Vector3.BACK*.038,p+Vector3.BACK*.04,.078,JADE,.076,32)
		c.tube(p+Vector3.BACK*.04,p+Vector3.BACK*.042,.072,LINEN,.071,32)
	for i in 6:
		var p := Vector3(.832+.166*i,1.694,-1.344)
		c.tube(p,p+Vector3.UP*.158,.058,JADE if i%2 else RUSSET,.066,19)
		c.tube(p+Vector3.UP*.16,p+Vector3.UP*.184,.067,BRASS,.066,19)


func _table() -> void:
	var c := _carve
	for i in 5:
		c.box(Vector3(.0,.739,-.068+i*.184),Vector3(1.782,.042,.1836),PINE if i%2 else Color(.33,.171,.079,.26))
	c.box(Vector3(.0,.708,.30),Vector3(1.787,.024,.921),WALNUT)
	for x in [-.79,.79]:
		for z in [-.073,.68]:
			c.tube(Vector3(x,.0,z),Vector3(x,.707,z),.044,DARK,.056)
	_panel("Runner",Vector3(.0,.7605,.571),Vector2(.261,1.78),_material(CLOTH),-PI*.5)
	var runner := get_node("Runner") as Node3D
	runner.rotate_y(PI*.5)
	var p := Vector3(.601,.763,.514)
	c.tube(p,p+Vector3.UP*.027,.098,JADE,.144,36)
	c.tube(p+Vector3.UP*.027,p+Vector3.UP*.031,.144,CREAM,.142,36)
	for j in 4:
		var loc := p+Vector3(.052*cos(j*2.094),.071,.052*sin(j*2.094))
		if j==3:
			loc = p+Vector3(.0,.144,.0)
		c.egg(loc,Vector3(.046,.044,.046),RUSSET if j!=2 else Color(.46,.521,.083,.76))
		c.tube(loc+Vector3.UP*.036,loc+Vector3(.009,.061,.0),.0029,DARK)
		c.egg(loc+Vector3(.027,.051,.0),Vector3(.021,.0043,.009),GREEN,Vector3(.0,.7,-.313))


func sample(t: float) -> void:
	_grade.set_shader_parameter("time",floorf(t*24.))
	_garden.set_shader_parameter("hour",t)


func frame(eye: Vector3, target: Vector3, angle: float, blur := .09, extra := .098) -> void:
	camera.position = eye
	camera.look_at(target,Vector3.UP)
	camera.fov = angle
	camera.reset_physics_interpolation()
	if _focus_on:
		_focus.dof_blur_far_distance = eye.distance_to(target)+extra
		_focus.dof_blur_far_transition = .244 if extra<.1 else .91
		_focus.dof_blur_amount = blur
