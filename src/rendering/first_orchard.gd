extends Node3D
## The low bough is modelled in metres in the same frame as the moving hands.
## Its crown bears the bird at y=1.14. The camera can move around the perch.
var _tree: Apple
var _garden: Garden
var _still := false


func build(quality: int, still: bool) -> void:
	_still = still
	_garden = Garden.new()
	add_child(_garden)
	_garden.plant(quality)
	_tree = Apple.new()
	add_child(_tree)
	_tree.position = Vector3(.907,0,-.251)
	_tree.build(quality)
	sample(.0)


func sample(t: float) -> void:
	var clock := .0 if _still else t
	_garden._wind.set_shader_parameter("wind_time",clock)
	_tree.sample(clock,_still)


class Apple extends "res://src/rendering/orchard_tree.gd":
	# Raise the leading tips over Lida, keeping the light gap under the crown.
	func _clearance(p: Vector3) -> Vector3:
		p = super(p)
		if p.z>-.85 and p.x<-.33:
			p.y = maxf(p.y,1.932+.095*cos(5.1*p.z))
		return p


	func _near_branch() -> void:
		_rng.seed = 65028
		_perch()
		var hook := Vector3(-.211,1.349,-.029)-position
		var bud := Vector3(-.339,1.269,-.072)-position
		var side := Vector3(.423,1.352,-.05)-position
		var low := Vector3(.183,1.109,.061)-position
		_wood([Vector3(-.423,1.092,-.041)-position,Vector3(-.382,1.193,-.065)-position,
				bud,Vector3(-.29,1.308,-.06)-position,hook],[.019,.015,.011,.007,.003],10)
		_wood([Vector3(.34,1.071,-.06)-position,Vector3(.478,1.244,-.137)-position,
				Vector3(.491,1.346,-.11)-position,side],[.021,.014,.009,.004],10)
		_wood([Vector3(.31,1.07,-.044)-position,Vector3(.25,1.101,.043)-position,low],
				[.009,.006,.003],8)
		# Two apples with explicit blush orientation. The very short stems
		# leave room for the hand approaching from behind the branch.
		_ripe(fruit,hook,Vector3(-.197,1.255,-.018)-position,.046,-.15,-1.92)
		_ripe(second,side,Vector3(.406,1.24,-.046)-position,.051,.23,-.88)
		_leaf(hook,Vector3(.63,-.43,.57),.085,.76)
		_leaf(hook,Vector3(-.9,.13,.41),.112,-.84)
		_leaf(hook,Vector3(.35,.52,-.65),.103,.62)
		_leaf(low,Vector3(-.81,.32,.27),.091,-.72)
		_leaf(low,Vector3(.56,.61,.41),.102,.97)
		_leaf(low,Vector3(-.33,-.77,.68),.086,.81)
		_leaf(low,Vector3(.881,-.26,.31),.092,.64)
		_fan(bud,Vector3.LEFT,.112,9)
		_fan(side,Vector3.RIGHT,.095,9)
		_fan(Vector3(.492,1.341,-.112)-position,Vector3.RIGHT,.123,7)
		var fork := Vector3(-.79,1.152,-.116)-position
		var elbow := Vector3(-.989,1.42,-.34)-position
		var tip := Vector3(-1.152,1.568,-.312)-position
		_wood([fork,elbow,tip],[.041,.023,.007],11)
		_pome(tip,tip+Vector3(.006,-.108,.033),.044,.18)
		_fan(tip,Vector3.UP,.14,13)
		_fan(elbow,Vector3.LEFT,.158,11)
		for j in 6:
			var start := elbow.lerp(tip,j*.2)
			var end := start+Vector3(_r(-.31,-.08),_r(-.15,.29),_r(-.13,.14))
			_wood([start,end],[.006,.002],6)
			_fan(end,Vector3.LEFT,.134,8)
			if j%2==0:
				_pome(end,end+Vector3(.023,-.087,.011),.04,.12)
		# Young neighbours have much sparser wood and no low horizontal limb.
		for point: Vector3 in [Vector3(-2.87,0,-2.61),Vector3(3.21,0,-3.93),
				Vector3(-1.31,0,-6.67),Vector3(5.96,0,-1.29),Vector3(-5.84,0,-4.47)]:
			_sapling(point-position)


	func _ripe(item: Node3D, hook: Vector3, center: Vector3, radius: float, lean: float, yaw: float) -> void:
		var rot := Basis(Vector3.BACK,lean)*Basis(Vector3.UP,yaw)
		var pose := Transform3D(rot.scaled(Vector3.ONE*radius),center)
		var stem := pose*Vector3(.068,1.39,.022)
		_wood([hook,hook.lerp(stem,.5)+Vector3(.003,.0,.004),stem],[.0034,.0022,.0018],8)
		_stem(pose,true)
		var shell := MeshInstance3D.new()
		shell.mesh = _apple_mesh(48 if _rich else 26,32 if _rich else 15)
		item.add_child(shell)
		add_child(item)
		item.transform = pose
		var blossom := center-rot.y*radius*.73
		for j in 5:
			var s := _dir(1.257*j)*.009
			_wood([blossom,blossom+s*.6-rot.y*.008,blossom+s-rot.y*.011],
					[.0029,.0017,.00022],5)


	func _fan(at: Vector3, axis: Vector3, length: float, count: int) -> void:
		for i in count:
			var ray := _dir(i*2.4+at.x*8.)+axis*.49
			ray.y += _r(-.89,.83)
			_leaf(at,ray,length*_r(.74,1.09))


	# Use the same grain and tangents as the older tree, but broaden the
	# upper face where the little walnut foot comes to rest.
	func _perch() -> void:
		var path := [Vector3(.86,1.016,-.217),Vector3(.668,1.086,-.194),
				Vector3(.511,1.107,-.121),Vector3(.307,1.067,-.047),
				Vector3(.162,1.062,-.017),Vector3(.091,1.065,-.003),
				Vector3(.059,1.068,0),Vector3(-.059,1.068,0),
				Vector3(-.115,1.061,-.008),Vector3(-.237,1.053,-.031),
				Vector3(-.424,1.096,-.041),Vector3(-.568,1.103,-.057),
				Vector3(-.79,1.152,-.116),Vector3(-1.078,1.266,-.15),
				Vector3(-1.295,1.253,-.093),Vector3(-1.52,1.195,.021)]
		var radius := [.145,.113,.091,.077,.075,.074,.072,.072,.071,.066,.059,.054,.047,.033,.02,.004]
		var count := 48 if _rich else 24
		var arc := .0
		for i in path.size():
			var p: Vector3 = path[i]
			var u: Vector3 = path[maxi(0,i-1)].direction_to(path[mini(i+1,path.size()-1)])
			if i:
				arc += p.distance_to(path[i-1])
			if i in [6,7]:
				u = Vector3.LEFT
			var start := Vector3.UP.slide(u).normalized()
			for j in range(count+1):
				var az := TAU*j/count
				var n := start.rotated(u,az)
				var ridge := .047*sin(az*5.+arc*4.38)+.031*sin(az*3.-arc*3.1)+.018*cos(az*13.+arc*1.1)
				var r: float = radius[i]*(1.+ridge)
				var offset := r*n
				if i in [6,7] and n.y>.55:
					offset.y = lerpf(offset.y,minf(.072,.083*n.y),smoothstep(.55,.75,n.y))
				_bark.set_color(Color(.94+ridge,.24+.19*cos(11.*arc),.0))
				_bark.set_uv(Vector2(float(j)/count,arc*2.08))
				_bark.set_normal(n)
				_bark.set_tangent(Plane(u.cross(n),1.))
				_bark.add_vertex(p-position+offset)
				var k := _vertex
				_vertex += 1
				if i and j:
					for at in [k-count-2,k-1,k,k,k-count-1,k-count-2]:
						_bark.add_index(at)
		_fan(path.back()-position,Vector3.LEFT,.148,12)


	func _sapling(foot: Vector3) -> void:
		var head := foot+Vector3(_r(-.18,.18),_r(1.21,1.72),_r(-.23,.23))
		var knee := foot.lerp(head,.51)+Vector3(-.09,.0,.053)
		_wood([foot-Vector3.UP*.14,knee,head,head+Vector3.UP*.52],[.16,.093,.083,.012],10)
		for j in 9:
			var side := _dir(j*2.4+foot.z)
			var reach := _r(.96,1.44)*(1.-.076*j)
			var tip := head+side*reach+Vector3.UP*(.33+j*.198)
			var bend := head.lerp(tip,.52)+Vector3.UP*_r(.11,.33)
			_wood([head,bend,tip],[.059,.028,.005],7)
			for k in (8 if _rich else 5):
				var twig := bend.lerp(tip,k/7.)
				var end := twig+_dir(j+2.4*k)*_r(.2,.52)+Vector3.UP*_r(-.23,.38)
				_wood([twig,end],[.007,.002],4)
				_fan(end,side,.225,11 if _rich else 7)
				_fan(twig,side,.203,7)
				if k in [1,5]:
					_pome(end,end+Vector3(.023,-.124,-.031),.051,-.23)


# Low-detail foliage on distant trunks. Follow the individual growing tips
# of the two species, with a skirt of needles or a crown of upright shoots.
class Skyline extends "res://src/rendering/treeline.gd":
	func _frond(p: Vector3, d: Vector3, length: float) -> void:
		super(p,d,length)
		var span := d*length
		var across := d.cross(Vector3.UP)*length
		for i in 4:
			var q := p+span*(.16+.19*i)
			var lateral := across*(.61-.116*i)
			var high := q+Vector3.UP*(.33-.061*i)*length
			var low := q+Vector3.DOWN*length*(.19+.083*i)
			var end := low+span*_rng.randf_range(.27,.49)
			_tri(high,low-lateral,end,_rng.randf_range(.051,.125))
			_tri(high,end,low+lateral,_rng.randf_range(.049,.109))
			_tri(high,low+lateral,low-lateral,.066)


	func _twigs(p: Vector3, d: Vector3, length: float) -> void:
		super(p,d,length)
		var center := p+(d+Vector3.UP*.94)*length*.94
		var size := length*.54+.47
		for i in 10:
			var side := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/10.)
			var tip := center+side*size*_rng.randf_range(.84,1.27)
			var slope := side.cross(Vector3.UP)*size*.47
			var head := center+Vector3.UP*size*_rng.randf_range(.91,1.31)
			var base := center-Vector3.UP*size*.86
			var shade := _rng.randf_range(.09,.24)
			_tri(tip-slope,head,tip+slope,shade)
			_tri(tip-slope,base,tip+slope,shade*.46)


# Follow the old path out through a gap in a weathered paling. Reuse the
# field, wildflowers and forest brushes that surrounded this tree as a pip.
class Garden extends "res://src/rendering/old_camp.gd":
	const SKY := """
shader_type sky;
void sky() {
	vec3 d=EYEDIR;
	float horizon=1.-smoothstep(-.046,.34,d.y);
	vec3 haze=mix(vec3(.085,.292,.596),vec3(.894,.834,.712),pow(horizon,1.76));
	float glow=max(0.,dot(d,normalize(vec3(-.69,.13,-1.))));
	COLOR=haze+vec3(1.,.72,.38)*(.32*pow(glow,9.)+.52*pow(glow,134.));
}"""
	const FOREST := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 tint=mix(vec3(.019,.051,.041),vec3(.156,.237,.073),smoothstep(.03,.24,COLOR.r));
	ALBEDO=tint;
	BACKLIGHT=tint*.46;
	ROUGHNESS=.96;
}"""
	const PALE := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
	vec2 uv=vec2(p.x+p.z,p.y);
	float lines=texture(grain,uv*vec2(1.97,.41)).r;
	float paint=smoothstep(.04,.18,lines+.076*COLOR.r);
	vec3 old=mix(vec3(.25,.135,.062),vec3(.61,.627,.454),paint);
	ALBEDO=old*(.54+.73*COLOR.r)*mix(.49,1.,smoothstep(.04,.63,p.y));
	ROUGHNESS=.88;
}"""

	func plant(quality: int) -> void:
		# The scene already owns the photographer's camera.
		camera.free()
		camera = null
		_rich = quality>0
		_rng.seed = 19827
		_wind = _material(FIELD)
		_light()
		_ground()
		var ground := _material(LOAM)
		ground.set_shader_parameter("soil",SOIL)
		ground.set_shader_parameter("grit",GRIT)
		$Footpaths.material_override = ground
		_woods()
		_gate()
		_meadow()
		_border()


	func _light() -> void:
		super()
		for item in get_children():
			if item is WorldEnvironment:
				var env: Environment = item.environment
				env.sky.sky_material = _material(SKY)
				env.ambient_light_color = Color("c9dbeb")
				env.ambient_light_energy = .61
				# Haze starts beyond both sitters. Leave their shadows and
				# the blue enamel untouched even in the widest view.
				env.fog_mode = Environment.FOG_MODE_DEPTH
				env.fog_depth_begin = 3.2
				env.fog_depth_end = 42.
				env.fog_depth_curve = 1.09
				env.fog_light_color = Color("d2dde1")
				env.fog_light_energy = .72
				env.fog_density = .81
				env.fog_height_density = .0
				env.fog_sky_affect = .06
				env.fog_sun_scatter = .13
				env.tonemap_exposure = 1.04
				env.adjustment_enabled = true
				env.adjustment_contrast = 1.068
				env.adjustment_saturation = 1.128
				env.ssao_radius = .093
				env.ssao_intensity = 2.19
				env.ssao_light_affect = .32
			elif item is DirectionalLight3D:
				item.look_at(Vector3(.83,-.59,-.76))
				item.light_color = Color("ffe1ad")
				item.light_energy = 2.36
				item.shadow_normal_bias = .42
				item.directional_shadow_max_distance = 13.
				item.shadow_blur = 1.53
		# A soft edge from the bright field beyond the gate.
		var rim := DirectionalLight3D.new()
		add_child(rim)
		rim.look_at(Vector3(-.41,-.24,.91))
		rim.light_color = Color("ffdb91")
		rim.light_energy = .79
		var bounce := OmniLight3D.new()
		bounce.position = Vector3(.38,1.76,.72)
		bounce.omni_range = 2.18
		bounce.light_color = Color("fff3db")
		bounce.light_energy = .45
		bounce.light_specular = .72
		add_child(bounce)


	func _land(x: float,z: float) -> float:
		var field := smoothstep(6.6,22.,Vector2(x,z).length())
		var swell := .93+.57*sin(.27*x+.69)+.39*cos(.42*z+.19*x)+.24*sin(.91*x-.2*z)
		return swell*field+.019*sin(x*3.1)*sin(z*2.7)*smoothstep(1.32,2.1,absf(z))


	func _trail(x: float,z: float) -> float:
		return absf(x+.23+.38*sin(1.18*z)+.199*z)


	func _woods() -> void:
		var forest := Skyline.new()
		var leaves := _material(FOREST)
		var far := [[],[],[],[],[]]
		for i in (236 if _rich else 134):
			var x := _r(-33.,33.)
			var depth := _r(13.,42.)+maxf(.0,7.-absf(x-3.))*1.41
			var foot := Vector3(x,_land(x,-depth)-.13,-depth)
			var s := _r(.27,.79)*(.61+smoothstep(3.,12.,absf(x))*.56)
			var turn := Basis(Vector3.UP,i*2.4).scaled(Vector3(s,s*_r(.74,1.17),s))
			far[i%5].append(Transform3D(turn,foot))
		for i in 5:
			var line := _group("Forest%d"%i,forest._tree(i),far[i])
			line.material_override = leaves


	func _gate() -> void:
		var coat := _material(PALE)
		coat.set_shader_parameter("grain",PLANK)
		_begin(coat)
		for side: int in [-1,1]:
			var x := .344+side*.61
			var z := -4.64
			for i in 5:
				var foot := Vector3(x+i*1.72*side,.0,z)
				_slab(foot+Vector3.UP*.51,Vector3(.128,1.23,.14),.32)
				_slab(foot+Vector3.UP*1.13,Vector3(.152,.054,.163),.48)
				if i<4:
					for h: float in [.239,.713]:
						_slab(foot+Vector3(.86*side,h,-.052),Vector3(1.73,.076,.05),.37)
				if i==4:
					continue
				for j in 9:
					var v := foot+Vector3((j+1)*.172*side,.0,.013)
					var high := _r(.87,.968)+.059*cos(.63*(j+1))
					var shade := _r(.33,.9)
					_slab(v+Vector3.UP*(.5*high),Vector3(.109,high,.042),shade)
					for face: int in [-1,1]:
						var p := v+Vector3(.0,high,.021*face)
						_tri(p-Vector3.RIGHT*.0545,p+Vector3.UP*.071,p+Vector3.RIGHT*.0545,shade)
						var peak := p+Vector3.UP*.071
						var tip := p+Vector3.RIGHT*(.0545*face)
						var depth := Vector3.FORWARD*(.042*face)
						_tri(tip,tip+depth,peak+depth,shade)
						_tri(tip,peak+depth,peak,shade)
		_place("Paling")


	func _border() -> void:
		for i in 3:
			var flowers := []
			for j in (48 if _rich else 23):
				var x := _r(.77,3.98)*(-1. if j%2 else 1.)
				var z := -3.69+_r(-.56,.63) if j%3 else _r(-2.39,-1.04)
				if _trail(x,z)<.69:
					continue
				var at := Vector3(x,_land(x,z)-.014,z)
				var pose := Basis(Vector3.UP,2.39*j).scaled(Vector3.ONE*_r(.94,1.72))
				flowers.append(Transform3D(pose,at))
			_group("Wildflowers%d"%i,_bouquet(i),flowers)
