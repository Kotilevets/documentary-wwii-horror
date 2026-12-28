extends "res://src/rendering/ferry_shore.gd"
## A second clearing using the riverside's local terrain and foliage brushes.
const River := preload("res://src/rendering/ferry_world.gd")
const Family := preload("res://src/rendering/camp_family.gd")
const Stations := preload("res://src/rendering/camp_stations.gd")
const Props := preload("res://src/rendering/study_props.gd")
const BEDS := [Vector3(2.07,0.,4.22),Vector3(-2.87,0.,4.11)]
const FAMILY := Vector3(0,0,-5.15)
var camera := Camera3D.new()
var family: Family
var stations: Stations
var _grade: ShaderMaterial
var _cloth: ShaderMaterial


func assemble(screen: SubViewportContainer, still: bool, quality: int) -> void:
	family = Family.new()
	stations = Stations.new()
	_rng.seed = 53187
	_still = still
	_rich = quality>0
	_wind = _material(WIND)
	_smoke = _material(PUFF)
	_grade = _material(River.FILM)
	_grade.set_shader_parameter("interest",1. if GameState.flag("strong_items") else .65)
	screen.material = _grade
	camera.near = .036
	camera.far = 110.
	add_child(camera)
	camera.current = true
	_light()
	_ground()
	_trees()
	_meadow()
	_thicket()
	_shelter()
	_laundry()
	_haze()
	family.position = FAMILY
	add_child(family)
	add_child(stations)


func live(t: float, line: int, speech: float) -> void:
	sample(t)
	_cloth.set_shader_parameter("wind_time",0. if _still else t)
	_grade.set_shader_parameter("clock",0. if _still else floorf(t*24.))
	family.sample(t,line,speech,_still)
	stations.sample(t,line,speech,_still)


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = _material(River.HAZE)
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8dce2")
	env.ambient_light_energy = .69
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.04
	env.tonemap_white = 3.2
	env.fog_enabled = true
	env.fog_light_color = Color("ded6c9")
	env.fog_light_energy = .82
	env.fog_sun_scatter = .11
	env.fog_density = .013
	env.fog_sky_affect = .18
	env.fog_height = .63
	env.fog_height_density = .006
	if _rich and RenderingServer.get_current_rendering_method()=="forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = .38
		env.ssao_intensity = 1.65
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffe6bf")
	sun.light_energy = 2.45
	sun.shadow_enabled = _rich
	sun.shadow_bias = .019
	sun.shadow_normal_bias = .53
	sun.directional_shadow_split_1 = .18
	sun.directional_shadow_blend_splits = _rich
	sun.light_angular_distance = .68 if _rich else 0.
	sun.directional_shadow_max_distance = 23
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.8
	add_child(sun)
	sun.look_at(Vector3(.56,-.44,1.))


func _trail(x: float, z: float) -> float:
	var lane := absf(x+.19*sin(z*1.25))+.7*maxf(0.,-z-4.9)
	var fork := absf(z-1.6-.15*x+.38*cos(x*1.27))+maxf(0.,-x)
	var left := absf(z-.53-.29*x-.38*sin(x*1.34))+maxf(0.,x)
	var right := absf(z+1.02*x-.67)*.71+maxf(0.,-x)
	return minf(minf(lane,fork),minf(left,right))


func _land(x: float,z: float) -> float:
	var rim := smoothstep(6.7,16.,Vector2(x*.85,z).length())
	return (.88+.29*sin(.95*x)+.43*sin(z*.94+x*.7))*rim+.008*sin(x*5.)*cos(z*2.7)


func _ground() -> void:
	var mat := _material(EARTH)
	mat.set_shader_parameter("soil",SOIL)
	mat.set_shader_parameter("grit",GRIT)
	_begin(mat)
	var grid := PackedFloat32Array([-95,-50,-32,-25,-21,-18,-16])
	for i in range(-75,76):
		grid.append(i*.2)
	grid.append_array(PackedFloat32Array([16,18,21,25,32,50,95]))
	var n := grid.size()
	var id := 0
	for z in grid:
		for x in grid:
			_st.set_uv(Vector2(x,z))
			var worn := 1.-smoothstep(.38,1.23,_trail(x,z))
			var damp := .67+.14*cos(z*1.77+x)+.13*sin(x*3.1)
			_st.set_color(Color(worn,damp,0.))
			var slope := Vector3(_land(x-.1,z)-_land(x+.1,z),.2,_land(x,z-.1)-_land(x,z+.1))
			_st.set_normal(slope.normalized())
			_st.add_vertex(Vector3(x,_land(x,z),z))
			if id>=n and id%n:
				for index in [id-n-1,id-n,id,id,id-1,id-n-1]:
					_st.add_index(index)
			id += 1
	_place("Footpaths")


func _trees() -> void:
	var woods := Forest.new()
	var groups := [[],[],[],[],[]]
	for i in (476 if _rich else 320):
		var rad := _r(0,TAU)
		var d := _r(15.,43.)
		var x := cos(rad)*d*1.13
		var z := sin(rad)*d
		var s := _r(.48,1.16)
		var turn := Basis(Vector3.UP,rad+i).scaled(Vector3(s,s*_r(.74,1.23),s))
		groups[i%5].append(Transform3D(turn,Vector3(x,_land(x,z)-.87*s,z)))
	for i in 5:
		_group("Forest%d"%i,woods._tree(i),groups[i])
	var bark := _material(TIMBER)
	bark.set_shader_parameter("bark",BARK)
	_begin(bark)
	for p in [Vector2(-2.2,-5.85),Vector2(-3.9,-4.95),Vector2(1.7,-6.27),Vector2(-4.83,2.52),
			Vector2(-5.3,4.07),Vector2(4.53,5.6),Vector2(6.08,-1.37),Vector2(2.82,-7.95),
			Vector2(-6.3,-4.38),Vector2(-3.45,6.45),Vector2(3.43,7.8)]:
		var root := Vector3(p.x,-.14,p.y)
		var top := root+Vector3(_r(-.6,.6),_r(9.,13.),_r(-.86,.86))
		var radius := _r(.125,.25)
		_bough(root,top,radius,.062,.078,12)
		for j in 17:
			var start := root.lerp(top,_r(.18,.95))
			var side := _dir(j*2.4+root.z)
			var end := start+side*_r(.26,1.61)+Vector3.UP*_r(.08,.75)
			_bough(start,end,.045,.009,.057)
			if j%2==0:
				_bough(end.lerp(start,.32),end+Vector3.UP*.43,.018,.002,.048,4)
		for j in 7:
			_bough(root+Vector3.UP*.51,root+_dir(j*.93)*_r(.42,1.16),radius*.59,.05,.058)
	_place("Pines")


func _at_bed(x: float, z: float) -> bool:
	for p: Vector3 in BEDS:
		if Vector2(x-p.x,z-p.z).length_squared()<.45:
			return true
	return false


func _meadow() -> void:
	var grass := []
	var stones := []
	for i in (3390 if _rich else 1510):
		var x := _r(-11.,11.)
		var z := _r(-9.8,10.)
		var turn := Basis(Vector3.UP,_r(0.,TAU))
		var edge := smoothstep(.5,1.3,_trail(x,z))
		if i%4==0:
			var g := _r(.017,.07)*(.29+edge)
			if not _at_bed(x,z):
				stones.append(Transform3D(turn.scaled(Vector3(g,g*.74,g)),Vector3(x,_land(x,z)-.015,z)))
		if edge<.2 or (absf(x)<1.36 and z< -3.4 and z> -5.8):
			continue
		var s := edge*_r(.34,1.38)
		s *= .6+smoothstep(4.4,8.,Vector2(x,z).length())*.9
		if not _at_bed(x,z):
			grass.append(Transform3D(turn.scaled(Vector3(1.,s,1.)),Vector3(x,_land(x,z)-.034,z)))
	_group("BentGrass",_tuft(false),grass)
	_group("Scree",_stone(),stones)
	_begin()
	for j in (870 if _rich else 350):
		var x := _r(-5.4,5.4)
		var z := _r(-5.5,6.2)
		var p := Vector3(x,_land(x,z)+.011,z)
		var d := _dir(_r(0.,TAU))
		var tip := p+d*_r(.05,.17)+Vector3.UP*_r(.0,.017)
		if _at_bed(x,z):
			continue
		var mid := p.lerp(tip,.43)
		_tri(p,mid+d.cross(Vector3.UP)*.018,tip,.11)
		_tri(p,tip,mid-d.cross(Vector3.UP)*.02,.054)
	_place("FallenLeaves")


func _shelter() -> void:
	var mat := _material(TIMBER)
	mat.set_shader_parameter("bark",BARK)
	_begin(mat)
	for side: int in [-1,1]:
		var a := Vector3(side*.99,-.08,6.18)
		var b := Vector3(side*3.93,-.13,6.56)
		for j in 9:
			var rise := Vector3.UP*(.125+.21*j)
			_bough(a+rise,b+rise,.119,.13,_r(.069,.129),12)
		for z in [6.02,4.84]:
			var foot := Vector3(side*(.99 if z>5 else 1.24),-.16,z)
			_bough(foot,foot+Vector3.UP*2.52,.092,.084,.093,10)
		for i in 12:
			var start := Vector3(side*(1.15+.23*i),-.14,6.61)
			_bough(start+Vector3.UP*2.09,start+Vector3(0,1.76,9.86),.14,.125,.076)
		for i in 18:
			var start := Vector3(-3.9+.142*(i%6),.028+.127*floorf(i/6.),-5.3)
			_bough(start,start+Vector3(.1,.04,-1.27),.083,.076,_r(.085,.18))
	for z in [6.02,4.84]:
		_bough(Vector3(-1.51,2.14,z),Vector3(1.51,2.14,z),.139,.11,.088,12)
	_bough(Vector3(2.12,1.68,6.26),Vector3(2.12,1.68,5.87),.026,.018,.04,7)
	_bough(Vector3(2.12,1.68,5.91),Vector3(2.12,1.59,5.91),.007,.007,.04,6)
	_place("LogWalls")
	_begin(Surfaces.material("planks"))
	for i in 8:
		_slab(Vector3(-.84+i*.24,1.,6.24),Vector3(.237,2.04,.086),.1)
	for y in [.29,1.71]:
		_slab(Vector3(0,y,6.16),Vector3(1.9,.125,.084),.12)
	for i in 10:
		_slab(Vector3(0,.014,6.24-.262*i),Vector3(_r(1.67,1.79),.051,.247),.27)
	for i in 12:
		_slab(Vector3(0,2.241,4.79+i*.222),Vector3(2.84,.041,.219),.13)
	_place("Threshold")
	_begin(Surfaces.material("ground"))
	_slab(Vector3(0,2.21,8.74),Vector3(8.15,.42,4.85),.08)
	_place("Sod")
	_begin()
	_slab(Vector3(.61,.99,6.094),Vector3(.064,.229,.087),.16)
	_slab(Vector3(.65,.97,6.018),Vector3(.165,.042,.05),.074)
	_place("Latch")
	if Props.place(self,"lantern",Vector3(-1.02,1.246,5.08),.44):
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(-.92,1.41,5.19)
		lamp.light_energy = 1.12
		lamp.light_color = Color("ffdba1")
		lamp.omni_range = 1.92
		add_child(lamp)
	# The second lamp hangs above the planting place, clear of the steps.
	if Props.place(self,"lantern",Vector3(2.12,1.19,5.91),.44):
		var marker := OmniLight3D.new()
		marker.position = Vector3(2.12,1.42,5.86)
		marker.light_color = Color("ffc885")
		marker.light_energy = 1.41
		marker.omni_range = 2.34
		add_child(marker)
	Props.rest(self,"can",Vector3(1.39,.01,5.29),-.62)
	Props.rest(self,"case",Vector3(-1.63,.02,5.19),.19)
	Props.rest(self,"flask",Vector3(-1.63,.184,5.19),.19)


func _cord(a: Vector3,b: Vector3,sag: float) -> void:
	var point := a
	for i in range(1,21):
		var t := i*.05
		var other := a.lerp(b,t)-Vector3.UP*(sag*4.*t*(1.-t))
		_bough(point,other,.009,.009,.035,4)
		point = other


func _laundry() -> void:
	var a := Vector3(-4.84,2.1,2.52)
	var b := Vector3(-3.45,2.06,6.45)
	_begin()
	_cord(a,b,.24)
	_cord(Vector3(6.,3.55,2.1),Vector3(1.71,4.15,-6.27),.59)
	_cord(Vector3(1.71,4.15,-6.27),Vector3(-3.9,3.54,-4.95),.39)
	_bough(Vector3(-1.,1.61,5.08),Vector3(-1.,2.3,5.08),.011,.011,.04,5)
	_place("Lines")
	_cloth = _material("""
shader_type spatial;
render_mode cull_disabled;
uniform float wind_time;
void vertex() {
	float t=VERTEX.z*4. + wind_time*2.;
	VERTEX.x += UV.y*UV.y*(.032*sin(t)+.09*sin(t*.4));
}
void fragment() {
	vec2 hem = min(UV,vec2(1.)-UV);
	float seam = smoothstep(.007,.013,min(hem.x,hem.y));
	float stripe = step(.06,hem.y)*step(hem.y,.079);
	ALBEDO=COLOR.rgb*(.85+.15*seam-.25*stripe);
	ROUGHNESS=.96;
}""")
	_begin(_cloth)
	for j in 5:
		var len_y := _r(.57,1.12)
		var width := _r(.32,.54)
		var tone := _r(.26,.65)
		for i in 25:
			var u := i/24.
			var t := (.44+j*.78+(u-.5)*width)/a.distance_to(b)
			var pin := a.lerp(b,t)-Vector3.UP*(.24*4.*t*(1.-t))
			for h in 2:
				var p := pin+Vector3(.031*sin(u*22.+h),-h*len_y+.009*cos(u*18.),h*.058)
				_vertex(p,Vector3(1.,.04,cos(u*22.)).normalized(),tone,Vector2(u,h))
			if i:
				var idx := j*50+2*i
				for key in [-2,-1,0,0,-1,1]:
					_st.add_index(idx+key)
	_place("DryingLinen")


func _haze() -> void:
	var mat := _material("""
shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never,shadows_disabled;
void fragment() {
	float skirt=abs(2.*UV.y-1.+.14*sin(UV.x*38.)+.072*sin(UV.x*76.));
	ALBEDO=vec3(.83,.82,.79);
	ALPHA=.11*pow(max(0.,1.-skirt),2.)*smoothstep(.0,.2,min(UV.x,1.-UV.x));
}""")
	for i in 14:
		var band := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = Vector2(26.,_r(1.2,3.4))
		band.mesh = mesh
		band.rotation.y = TAU*i/7.
		band.position = band.basis.z*(9.6 if i<7 else 17.)+Vector3.UP*_r(.31,1.3)
		band.material_override = mat
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(band)


# Near the family, individual sprays hide the triangular silhouettes of
# the far forest. All needles and branches are batched by mesh, not by tree.
func _thicket() -> void:
	var sprays := []
	var shrubs := []
	var bark := _material(TIMBER)
	bark.set_shader_parameter("bark",BARK)
	_begin(bark)
	for i in 58:
		var angle := TAU*(i+_r(-.31,.31))/58.
		var dir := _dir(angle)
		var d := _r(7.8,13.7)
		var trunk := dir*d*Vector3(1.13,0,1.)
		trunk.y = _land(trunk.x,trunk.z)-.2
		var tip := trunk+Vector3(_r(-.7,.7),_r(7.,15.),_r(-.7,.7))
		var radius := _r(.086,.237)
		_bough(trunk,tip,radius,.045,_r(.061,.098),9)
		for j in 12:
			var start := trunk.lerp(tip,_r(.12,.79))
			var side := _dir(j*2.39+angle)
			var twig := start+side*_r(.66,1.66)+Vector3.UP*_r(-.19,.67)
			_bough(start,twig,.032,.006,.064,5)
			if i%4!=0:
				var turn := Basis.looking_at(-side,Vector3.UP)
				var span := _r(.63,1.48)
				sprays.append(Transform3D(turn.scaled(Vector3(span,_r(.53,1.35),span)),twig))
		for j in 4:
			var at := trunk+_dir(j*2.87)*_r(.3,1.56)
			at.y = _land(at.x,at.z)-.05
			shrubs.append(Transform3D(Basis(Vector3.UP,j).scaled(Vector3.ONE*_r(.45,1.27)),at))
	_place("Understory")
	for i in 2:
		_begin(_wind)
		for j in (20 if i else 15):
			var dir := _dir(j*2.4)
			var stem := Vector3(0,0,_r(-.69,.16)) if i==0 else Vector3.ZERO
			var end := stem+dir*_r(.25,.57)
			end.y = _r(-.36,.06) if i==0 else _r(.27,.75)
			var side := dir.cross(Vector3.UP)
			_tri(stem-side*.011,stem+side*.011,end,.032)
			for l in (7 if _rich else 4):
				var t := _r(.08,.98)
				var base := stem.lerp(end,t)
				var edge := base+side*_r(-.21,.21)+Vector3(0,_r(-.15,.084),.16 if i==0 else -.04)
				var rise := Vector3.UP*_r(.014,.036)
				_tri(base,edge,base.lerp(edge,.5)+rise,_r(.025,.115),Vector3(0.,.39,.31))
				_tri(base,base.lerp(edge,.5)-rise,edge,_r(.019,.091),Vector3(0.,.31,.39))
		_group("Shrubs" if i else "Sprays",_st.commit(),shrubs if i else sprays)
