extends "res://src/rendering/lida_home.gd"
## Same sill, dresser, four workshop props and working surface, decades later.
## The clock animates weather only. The reader controls the lamp separately.

const Weather := preload("res://src/rendering/return_weather.gd")
const STANDARD := Vector3(.672,.760,.006)
const OAK := Color(.205,.111,.056,.29)
const CAST := Color(.066,.077,.055,.51)
const AUTUMN := """
shader_type canvas_item;
uniform float time;
uniform float warmth;
void fragment(){
	vec3 c=texture(TEXTURE,UV).rgb;
	vec2 d=(UV-.5)*vec2(1.23,1.);
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+time,vec2(.06711056,.00583715))))-.5;
	float l=dot(c,vec3(.23,.66,.11));
	c=mix(vec3(l),c,.763+.17*warmth);
	c=(c-.4)*1.047+.4+vec3(.015,.021,.029);
	c*=mix(vec3(.907,.997,1.067),vec3(1.055,1.012,.929),warmth*.72+.24*l);
	COLOR=vec4(c*(1.-.355*dot(d,d))+.009*grain,1.);
}
"""
const SILK := """
shader_type spatial;
render_mode cull_disabled;
uniform float power;
void fragment(){
	float pleat=.5+.5*cos(UV.x*301.593);
	float fibre=fract(52.982*fract(dot(floor(UV*vec2(1124.,252.)),vec2(.06711,.00583))));
	float rim=1.-smoothstep(.0,.075,min(UV.y,1.-UV.y));
	float weave=.833+.166*pleat+.115*fibre;
	ALBEDO=mix(vec3(.527,.327,.137),vec3(.201,.089,.031),rim)*weave;
	ROUGHNESS=.82;
	EMISSION=vec3(2.44,1.21,.294)*power*weave*(1.-rim*.83)*(.88+.21*sin(UV.y*3.14));
}
"""
const KNIT := """
shader_type spatial;
render_mode cull_disabled;
void fragment(){
	vec2 p=UV*vec2(6.,13.);
	float line=abs(fract(p.x+p.y*.19)-.5);
	float yarn=sin(UV.y*946.+1.97*cos(UV.x*492.));
	float checkers=sin(3.14159*p.y)*sin(3.14159*p.x);
	float selvedge=min(UV.x,1.-UV.x);
	float edge=min(selvedge,UV.y*2.);
	float motif=abs(fract(p.y)-.5)+abs((selvedge-.107)*6.);
	float trim=max(1.-smoothstep(.044,.094,abs(motif-.329)),1.-smoothstep(.007,.017,abs(edge-.032)));
	vec3 wool=mix(vec3(.179,.033,.036),vec3(.302,.094,.069),.5+.47*checkers);
	wool=mix(wool,vec3(.61,.391,.196),trim*.93);
	ALBEDO=wool*(.955+.097*yarn+.059*line);
	ROUGHNESS=.956;
}
"""
const AIR := """
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float hour;
uniform float power;
varying float glint;
void vertex(){
	// All particles are sampled analytically so skipping a line is deterministic.
	vec3 center=MODEL_MATRIX[3].xyz;
	float seed=dot(center,vec3(31.3,96.9,17.4));
	center.x+=.028*sin(hour*.61+seed);
	center.y+=.043*sin(hour*.33+seed*3.1);
	center.z+=.033*cos(hour*.4+seed);
	float r=length((center-vec3(.446,1.041,.16))*vec3(1.12,1.67,1.46));
	glint=power*(1.-smoothstep(.08,.72,r))*(.36+.19*sin(seed));
	vec4 point=VIEW_MATRIX*vec4(center,1.);
	point.xy+=VERTEX.xy*length(MODEL_MATRIX[0].xyz);
	POSITION=PROJECTION_MATRIX*point;
}
void fragment(){
	ALBEDO=vec3(2.46,1.59,.841);
	ALPHA=glint*(1.-smoothstep(.06,.49,length(UV-.5)));
}
"""

var _weather := Weather.new()
var _shade := ShaderMaterial.new()
var _air := ShaderMaterial.new()
var _pool := SpotLight3D.new()
var _bounce := OmniLight3D.new()


func _lighting() -> void:
	super._lighting()
	_grade.shader.code = AUTUMN
	for node in get_children():
		if node is WorldEnvironment:
			node.environment.ambient_light_color = Color("c2d1dd")
			node.environment.ambient_light_energy = .455
		elif node is DirectionalLight3D:
			node.light_color = Color("c5dcf2")
			node.light_energy = .963
			node.shadow_blur = 3.2
			node.look_at(Vector3(.63,-.82,1.))
		elif node is OmniLight3D:
			node.light_color = Color("d2e6f4")
			node.light_energy = 1.53 if node.position.x<.0 else .533
	add_child(_pool)
	_pool.name = "ReadingLight"
	_pool.position = STANDARD+Vector3(-.052,.357,.028)
	_pool.look_at(Vector3(.163,.76,.225))
	_pool.light_color = Color("ffbf76")
	_pool.spot_angle = 58.
	_pool.spot_angle_attenuation = .82
	_pool.spot_range = 1.91
	_pool.spot_attenuation = .65
	_pool.light_specular = .62
	_pool.shadow_enabled = _rich
	_pool.shadow_bias = .013
	_pool.shadow_blur = 2.
	add_child(_bounce)
	_bounce.name = "AmberLight"
	_bounce.position = STANDARD+Vector3(-.201,.491,.087)
	_bounce.light_color = Color("ffd198")
	_bounce.omni_range = 2.45
	_bounce.omni_attenuation = .97
	_bounce.light_specular = .41
	warmth(.0)


func _house() -> void:
	super._house()
	add_child(_weather)
	_weather.build($Wallpaper,$Orchard,_rich)
	_chair()
	_motes()


func _geranium(origin: Vector3) -> void:
	# The glazed pot is still on the same sill. Only the seed heads remain.
	var c := _carve
	c.tube(origin,origin+Vector3.UP*.167,.092,Color(.283,.102,.056,.74),.127,30)
	c.tube(origin+Vector3.UP*.143,origin+Vector3.UP*.182,.133,WALNUT,.131,30)
	c.tube(origin+Vector3.UP*.181,origin+Vector3.UP*.183,.12,DARK,.12,30)
	for i in 11:
		var a := i*2.4
		var root := origin+Vector3(.058*sin(a),.177,.054*cos(a))
		var elbow := root+Vector3(.064*sin(a),.062+.091*_rng.randf(),.026*cos(a))
		var tip := elbow+Vector3(.044*sin(a+.45),.164*_rng.randf(),.021*cos(a))
		c.tube(root,elbow,.0046,OAK,.0032,6)
		c.tube(elbow,tip,.0032,OAK,.0017,6)
		c.tube(elbow,elbow+Vector3(.056*cos(a),.037,.019),.0023,OAK,.0011,6)
		if i%2==0:
			for j in 4:
				var bud := tip+Vector3(sin(1.87*j),.51,cos(1.87*j))*.016
				c.tube(tip,bud,.0014,OAK,.0012,5)
				c.egg(bud,Vector3(.008,.011,.008),Color(.291,.124,.038,.61),Vector3.ZERO,8)


func _table() -> void:
	var c := _carve
	for i in 5:
		var tint := Color(.302,.176,.097,.25) if i%2 else Color(.27,.151,.078,.26)
		c.box(Vector3(.0,.739,-.068+i*.184),Vector3(1.782,.042,.1836),tint)
	c.box(Vector3(.0,.708,.30),Vector3(1.787,.024,.921),WALNUT)
	for x in [-.79,.79]:
		for z in [-.073,.68]:
			c.tube(Vector3(x,.0,z),Vector3(x,.707,z),.044,DARK,.056)
	_panel("Runner",Vector3(.0,.7605,.644),Vector2(.222,1.78),_material(CLOTH),-PI*.5)
	($Runner as Node3D).rotate_y(PI*.5)
	# A folded letter and an old house key beside the spool.
	var p := Vector3(-.695,.761,.131)
	var axes := Basis(Vector3.UP,-.172)
	c.box(p,Vector3(.218,.002,.134),Color(.646,.557,.392,.75),axes)
	for sign_x: float in [-1,1]:
		c.tube(p+axes*Vector3(sign_x*.106,.0013,-.064),
				p+axes*Vector3(.0,.0013,.018),.00088,Color(.312,.219,.098,.71),-1.,6)
	c.box(p+axes*Vector3(.079,.0016,-.039),Vector3(.038,.0005,.027),JADE,axes)
	var key := p+Vector3(-.035,.006,.064)
	var direction := Vector3(.79,.0,-.61)
	var bit := axes.rotated(Vector3.UP,.841)
	for i in 20:
		var angle := TAU*i/20.
		var next := TAU*(i+1)/20.
		c.tube(key+Vector3(cos(angle),.0,sin(angle))*.014,
				key+Vector3(cos(next),.0,sin(next))*.014,.0021,BRASS,-1.,8)
	c.tube(key+direction*.013,key+direction*.088,.0033,BRASS)
	for n in [.071,.076,.085]:
		c.box(key+direction*n+bit.z*.006,Vector3(.003,.004,.014),BRASS,bit)
	_reading_lamp()


func _reading_lamp() -> void:
	var c := _carve
	var p := STANDARD
	for profile: Vector4 in [Vector4(.0,.012,.087,.089),Vector4(.012,.018,.089,.081),
			Vector4(.018,.034,.081,.047),Vector4(.034,.051,.041,.028),
			Vector4(.051,.062,.025,.03),Vector4(.062,.211,.024,.014),
			Vector4(.211,.236,.014,.032),Vector4(.237,.261,.031,.023),
			Vector4(.261,.294,.023,.013),Vector4(.294,.486,.009,.009)]:
		var patina := CAST if profile.z>.05 else BRASS
		c.tube(p+Vector3.UP*profile.x,p+Vector3.UP*profile.y,profile.z,patina,profile.w,32)
	c.egg(p+Vector3.UP*.244,Vector3(.035,.037,.035),JADE)
	c.egg(p+Vector3.UP*.503,Vector3(.014,.019,.014),BRASS)
	var crown := p+Vector3.UP*.486
	c.tube(crown-Vector3.UP*.004,crown+Vector3.UP*.006,.019,BRASS,.014,24)
	for i in 3:
		var angle := TAU*i/3.
		c.tube(crown,crown+Vector3(cos(angle),.0,sin(angle))*.082,.0026,BRASS,-1.,8)
	# A pull chain, silk pleats, rolled bindings at the upper and lower rims.
	var chain := p+Vector3(.068,.342,.105)
	c.tube(p+Vector3.UP*.342,chain,.0024,BRASS,-1.,8)
	for i in 18:
		c.egg(chain-Vector3.UP*i*.0055,Vector3.ONE*.0028,BRASS,Vector3.ZERO,8)
	c.egg(chain-Vector3.UP*.115,Vector3(.009,.019,.009),DARK)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shade.shader = Shader.new()
	_shade.shader.code = SILK
	st.set_material(_shade)
	for i in 97:
		var u := i/96.
		var radial := Vector3(cos(u*TAU),.0,sin(u*TAU))
		var next := Vector3(cos((u+1./96.)*TAU),.0,sin((u+1./96.)*TAU))
		for j in 2:
			var high := .486 if j else .338
			var width := .082 if j else .137
			var edge := p+Vector3.UP*high
			st.set_normal((radial+Vector3.UP*.369).normalized())
			st.set_uv(Vector2(u,1.-j))
			st.add_vertex(edge+radial*(width+.0026*(i%2)))
			if i<96:
				c.tube(edge+radial*width,edge+next*width,.0032,BRASS,-1.,6)
		if i:
			for offset: int in [0,1,2,2,1,3]:
				st.add_index((i-1)*2+offset)
	var shade := MeshInstance3D.new()
	shade.mesh = st.commit()
	shade.name = "PleatedShade"
	add_child(shade)
	Props.contact(self,"LampFoot",p,Vector2(.199,.199))


func _chair() -> void:
	var chair := Node3D.new()
	chair.name = "EmptyChair"
	chair.position = Vector3(-.50,.0,-.60)
	chair.rotation.y = .297
	add_child(chair)
	var c := Bench.new()
	c.prepare(int(_rich))
	c.begin()
	for x: float in [-.211,.211]:
		for z: float in [-.196,.196]:
			var foot := Vector3(x*1.099,.0,z*1.073)
			var knee := Vector3(x,.418,z)
			c.tube(foot,knee,.016,OAK,.027)
			for y in [.13,.325,.359]:
				c.egg(foot.lerp(knee,y/.418),Vector3(.026,.015,.026),OAK)
		c.tube(Vector3(x,.14,-.207),Vector3(x,.14,.207),.013,OAK)
		var lower := Vector3(x,.398,-.195)
		var top := Vector3(x,1.213,-.271)
		c.tube(lower,top,.025,OAK,.021)
		c.egg(top,Vector3(.029,.033,.029),OAK)
		for y in [.812,1.038,1.172]:
			c.egg(lower.lerp(top,(y-.398)/.815),Vector3(.025,.013,.025),WALNUT)
	c.box(Vector3(.0,.423,.0),Vector3(.476,.051,.45),OAK)
	c.box(Vector3(.0,.456,.0),Vector3(.464,.021,.454),PINE)
	for i in range(-3,4):
		var x := i*.053
		c.tube(Vector3(x,.464,-.201),Vector3(x,1.127,-.263),.011,OAK,.008)
		c.egg(Vector3(x,.929,-.245),Vector3(.016,.047,.016),OAK)
	c.box(Vector3(.0,.806,-.233),Vector3(.43,.047,.037),WALNUT)
	c.box(Vector3(.0,1.146,-.263),Vector3(.43,.084,.043),OAK)
	for i in 22:
		var x := -.21+i*.0191
		var nxt := x+.0191
		c.tube(Vector3(x,1.18+.018*cos(x*14.),-.264),Vector3(nxt,1.18+.018*cos(nxt*14.),-.264),
				.015,WALNUT)
	_shawl(chair,c)
	c.end(chair,"TurnedOak")


func _fold(u: float, v: float) -> Vector3:
	var x := -.27+.333*u-.037*v
	var height := 1.234+.012*cos(15.*x)+.008*sin(u*15.)
	var wave := .024*sin(u*24.2+v*.93)+.009*cos(u*47.-v*.47)
	var length := .508+.174*sin(u*2.94+.34)+.031*sin(11.*u)
	if v<.665:
		var t := v/.665
		return Vector3(x,height-length*(1.-t),-.179+.147*(1.-t)*(1.-t)+wave)
	if v<.815:
		var angle := PI*(v-.665)/.15
		return Vector3(x,height+.051*sin(angle),-.264+.085*cos(angle)+wave)
	return Vector3(x,height-.448*(v-.815)/.185,-.349+wave)


func _shawl(chair: Node3D, c: Bench) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_material(KNIT))
	for row in 49:
		for col in 49:
			var u := col/48.
			var v := row/48.
			var du := _fold(u+.001,v)-_fold(u-.001,v)
			var dv := _fold(u,v+.001)-_fold(u,v-.001)
			st.set_normal(du.cross(dv).normalized())
			st.set_uv(Vector2(u,v))
			var p := _fold(u,v)
			st.add_vertex(p)
			if row and col:
				for k: int in [0,49,1,1,49,50]:
					st.add_index((row-1)*49+col-1+k)
			if row==0:
				var thread := Color(.263,.068,.047,.64) if col%5 else LINEN
				c.tube(p,p+Vector3(.009*sin(col*3.6),-.062-.007*cos(col),.004),.0019,thread,.001,5)
	var shawl := MeshInstance3D.new()
	shawl.name = "WoolShawl"
	shawl.mesh = st.commit()
	chair.add_child(shawl)


func _motes() -> void:
	_air.shader = Shader.new()
	_air.shader.code = AIR
	_air.render_priority = 1
	var flake := QuadMesh.new()
	flake.material = _air
	flake.size = Vector2.ONE
	var poses := []
	for i in (112 if _rich else 49):
		var p := Vector3(_r(-.132,.88),_r(.835,1.48),_r(-.231,.54))
		poses.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*_r(.0021,.0058)),p))
	var dust := _group("InTheLamplight",flake,poses)
	dust.extra_cull_margin = .094


func sample(t: float) -> void:
	var hour := .0 if _still else t
	super.sample(hour)
	_weather.sample(hour)
	_air.set_shader_parameter("hour",hour)


func warmth(light: float) -> void:
	var intensity := smoothstep(.0,1.,light)
	_pool.light_energy = 3.24*intensity
	_bounce.light_energy = .886*intensity
	_grade.set_shader_parameter("warmth",intensity)
	_shade.set_shader_parameter("power",intensity)
	_air.set_shader_parameter("power",intensity)
	_weather.reflect_lamp(intensity)
