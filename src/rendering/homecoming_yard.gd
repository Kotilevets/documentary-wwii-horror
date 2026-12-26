extends Node3D
## The clearing is its own little stage. Keep the centre of the path at
## zero and leave the right hand bay empty for the family's possessions.
const Props := preload("res://src/rendering/study_props.gd")
const HEARTH := Vector3(-0.95, 0, 0)


func build() -> void:
	var meadow := September.new()
	meadow.name = "September"
	add_child(meadow)
	meadow.grow()
	Ashes.new().lay_out(self)
	Props.rest(self, "iron", HEARTH + Vector3(-0.543, 0.85, 0.896), 0.45)
	Props.rest(self, "bowl", Vector3(-0.138, 0.003, 1.41), -0.75)


## Use the same mortar, cracks, charcoal and bent ironwork as the Act II
## ruins. Here the camera can look all the way into the cold bread oven.
class Ashes extends "res://src/rendering/ruins.gd":
	const BURNT_WOOD := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D charcoal : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 site;
void vertex(){site=VERTEX;}
void fragment(){
	vec2 p=vec2(site.x+.71*site.z,site.y+.18*site.z);
	float grain=texture(wood,p*vec2(1.38,.74)).r;
	float charred=texture(charcoal,p.yx*vec2(1.9,.53)).r;
	float dust=texture(charcoal,p*2.7).r;
	vec3 carbon=vec3(1.,.92,.84)*clamp(.42+12.*charred+5.*dust,.39,1.8);
	vec3 heart=vec3(1.,.815,.58)*clamp(.33+4.*grain+3.*dust,.36,1.9);
	float dry=smoothstep(.03,.126,COLOR.r+.22*grain);
	ALBEDO=mix(carbon,heart,dry)*COLOR.r*(.62+.38*smoothstep(0.,.31,site.y));
	ROUGHNESS=.96;
}"""


	func lay_out(root: Node3D) -> void:
		var finish := ShaderMaterial.new()
		finish.shader = CRUST
		finish.set_shader_parameter("field", Tiles.noise_tile())
		var wood := ShaderMaterial.new()
		wood.shader = Shader.new()
		wood.shader.code = BURNT_WOOD
		wood.set_shader_parameter("wood", preload("res://assets/textures/pbr/board/albedo.png"))
		wood.set_shader_parameter("charcoal", preload("res://assets/textures/pbr/charred/albedo.png"))
		_place(root, "BreadOven", HEARTH, 52., _oven)
		_place(root, "LowerCourses", Vector3.ZERO, 52., _yard)
		_place(root, "BeyondTheFence", Vector3.ZERO, 65., _street_remains)
		for label in ["BreadOven", "LowerCourses", "BeyondTheFence"]:
			var part := root.get_node(NodePath(label)) as MeshInstance3D
			part.material_override = wood if label == "LowerCourses" else finish
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


	func _oven() -> void:
		_roll.seed = 634491
		_surface.set_uv(Vector2.ZERO)
		var front := Basis.IDENTITY
		_wall(Vector3(0, 0.824, -0.967), Basis(Vector3.UP, PI), 1.49, 1.648, 0.413, 2., 0.1)
		var base := Vector3(0, 0.528, 0.055)
		_stack(base, Vector3(0.671, 4.246, 0.671), front, 2)
		_shoulder(base, front, 2)
		# Projecting stone slab. Its worn top is the prop contact plane.
		_board(Vector3(0, 0.8, 0), Vector3(1.57, 0.1, 2.09), 0.174)
		_wall(Vector3(0, 0.375, 0.947), front, 1.49, 0.75, 0.365, 2., 0.32)
		_wall(Vector3(0, 1.482, 0.654), front, 1.49, 0.308, 0.462, 2., 0.46)
		_board(Vector3(0, 1.66, -0.153), Vector3(1.548, 0.077, 1.714), 0.245)
		for k in 6:
			_brick(Vector3((k - 2.5) * 0.248, 0.062, 0.914),
					Vector3(0.244, 0.121, 0.19), front, 0.091)
		for side: float in [-1., 1.]:
			var face := Basis(Vector3.UP, side * HALF_TURN)
			_wall(Vector3(side * 0.745, 0.375, -0.01), face, 1.914, 0.75, 0.417, 2., 0.04)
			_wall(Vector3(side * 0.745, 1.24, -0.1565), face, 1.621, 0.78, 0.38, 2., 0.14)
			_wall(Vector3(side * 0.586, 1.09, 0.654), front, 0.318, 0.48, 0.453, 2., 0.16)
			_board(Vector3(side * 0.393, 0.966, 0.582), Vector3(0.118, 0.233, 0.208), 0.032)
			for k in 3:
				_brick(Vector3(side * 0.396, 0.887 + 0.077 * k, 0.611),
						Vector3(0.119, 0.074, 0.221), front, 0.062 + k * 0.014)
			_board(Vector3(side * 0.355, 1.064, 0.188), Vector3(0.044, 0.45, 0.703), 0.015)
			_fissure(Vector3(side * 0.562, 1.616, 0.659), front, 0.565, 0.019)
			_fissure(Vector3(side * 0.749, 1.613, 0.26), face, 0.7, 0.016)
			_fissure(Vector3(side * 0.47, 0.748, 0.951), front, 0.648, 0.024)
		# Dark floor and back wall, behind the arch. The soffits are
		# individual tapered voussoirs, with gaps revealing the mortar.
		_board(Vector3(0, 1.084, -0.144), Vector3(0.76, 0.52, 0.055), VOID_GREY)
		_board(Vector3(0, 0.846, 0.24), Vector3(0.67, 0.012, 0.762), 0.018)
		var spring := Vector3(0, 1.08, 0.656)
		for i in 13:
			var a := PI * (i + 0.018) / 13.
			var b := PI * (i + 0.982) / 13.
			var u := Vector3(cos(a), 0.657 * sin(a), 0)
			var v := Vector3(cos(b), 0.657 * sin(b), 0)
			var p := spring + Vector3.BACK * _roll.randf_range(0.052, 0.077)
			var outer := 0.516 if i == 6 else _roll.randf_range(0.46, 0.487)
			var l := p + u * 0.335
			var h := p + u * outer
			var m := p + v * 0.335
			var n := p + v * outer
			var depth := Vector3.FORWARD * 0.86
			_quad(l, m, n, h, _roll.randf_range(0.052, 0.161))
			_quad(l, l + depth, m + depth, m, 0.013)
			_quad(h, n, n + depth, h + depth, 0.06)
			_quad(l, h, h + depth, l + depth, 0.026)
			_quad(m, m + depth, n + depth, n, 0.036)
			_quad(spring + u * 0.334, spring + v * 0.334,
					spring + Vector3(v.x * 0.448, 0.285, 0),
					spring + Vector3(u.x * 0.448, 0.285, 0), 0.041)
		for i in 19:
			_board(Vector3(_roll.randf_range(-0.31, 0.31), 0.857, _roll.randf_range(0.31, 0.614)),
					Vector3(0.068, 0.025, 0.019), _roll.randf_range(0.018, 0.073),
					Basis(Vector3.UP, _roll.randf_range(-1.5, 1.5)))
		# Rusty wrought iron strap with square nail heads.
		_board(Vector3(0, 0.704, 0.956), Vector3(1.53, 0.04, 0.019), 0.037)
		for i in 5:
			_board(Vector3((i - 2) * 0.359, 0.704, 0.976), Vector3.ONE * 0.023, 0.109)
		_vessel(Vector3(-0.657, 0.005, 1.21), 1.35, 0.059)


	func _beam(p: Vector3, length: float, yaw: float, pitch := 0.) -> void:
		var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
		var extent := Vector3(length, 0.164, 0.199)
		_board(p, extent, CHAR * 1.6, turn)
		_fallen(p, turn, extent)


	func _yard() -> void:
		_roll.seed = 84217
		_surface.set_uv(Vector2.ZERO)
		for i in 2:
			_beam(Vector3(-3.06, 0.073 + 0.151 * i, -0.76), 5.85 - i * 0.98, HALF_TURN)
			_beam(Vector3(-1.57, 0.093 + 0.151 * i, -3.27), 3.75 - i * 1.22, -0.016)
			_beam(Vector3(-1.933, 0.079 + 0.15 * i, 2.09), 2.933 - i * 0.72, 0.029)
		_beam(Vector3(-2.39, 0.256, 1.037), 2.427, 1.27, -0.165)
		_beam(Vector3(1.89, 0.073, -3.32), 1.47, 0.038)
		_beam(Vector3(3.52, 0.062, 2.095), 2.228, -0.051)
		_beam(Vector3(5.96, 0.077, 1.997), 1.568, 0.078)
		_broken_rim()
		for i in 91:
			var p := Vector3(_roll.randf_range(-3.035, 2.4), 0.024, _roll.randf_range(-2.98, 2.18))
			if (p.x > 0.307 and p.z > -0.39) or (absf(p.x + 0.95) < 0.9 and absf(p.z) < 1.53):
				continue
			var turn := Basis(Vector3.UP, _roll.randf_range(0, PI))
			if i % 4 == 0:
				_brick(p, Vector3(0.148, 0.079, 0.113), turn, CLAY)
			else:
				_board(p, Vector3(_roll.randf_range(0.087, 0.43), 0.057, 0.061), CHAR, turn)
		# Both hinges survive. The free edge has sunk into the grass.
		for s: float in [-1., 1.]:
			var foot := Vector3(s * 1.224, 0., 5.17)
			_board(foot + Vector3.UP * 0.617, Vector3(0.146, 1.405, 0.162),
					0.087, Basis(Vector3.BACK, s * 0.09))
			for j in 2:
				var p := foot + Vector3(s * 1.374, 0.384 + j * 0.475, 0.05)
				_board(p, Vector3(2.799, 0.104, 0.083), 0.084, Basis(Vector3.BACK, -s * 0.17))
			for i in 14:
				if i % 5 == 3:
					continue
				var h := _roll.randf_range(0.42, 1.194) - i * 0.022
				_board(foot + Vector3(s * (0.21 + i * 0.185), h * 0.5, 0.116),
						Vector3(0.145, h, 0.054), _roll.randf_range(0.043, 0.156),
						Basis(Vector3.BACK, _roll.randf_range(-0.16, 0.11)))
		var frame := Basis(Vector3.UP, -1.334) * Basis(Vector3.BACK, -0.245)
		var origin := Vector3(-1.156, 0.26, 5.28)
		for h: float in [0., 0.686]:
			_board(origin + frame * Vector3(0.605, h, 0), Vector3(1.26, 0.092, 0.062), TIMBER, frame)
			_board(origin + Vector3(0., h, -0.033), Vector3(0.062, 0.07, 0.172), IRON)
		_board(origin + frame * Vector3(0.6, 0.34, 0.024), Vector3(1.308, 0.101, 0.051),
				TIMBER, frame * Basis(Vector3.BACK, 0.506))
		for i in 8:
			if i != 5:
				_board(origin + frame * Vector3(i * 0.152, 0.343, 0.068),
						Vector3(0.123, 0.724 if i % 3 == 2 else 1.147, 0.047), EDGE, frame)


	# The iron tyre holds the upper arc together. What remains of the
	# spokes lies against the sill, close to the left gatepost.
	func _broken_rim() -> void:
		var hub := Vector3(-2.486, 0.324, 2.441)
		var axle := Basis(Vector3.UP, 0.37) * Basis(Vector3.RIGHT, -0.51)
		for j in 28:
			var face := axle * Basis(Vector3.BACK, TAU * j / 28.)
			_board(hub + face.x * 0.069, Vector3(0.031, 0.017, 0.198), 0.056, face)
			_board(hub + face.x * 0.073 + face.z * 0.086, Vector3(0.033, 0.019, 0.027), 0.026, face)
			if j % 2 == 0:
				var intact := j < 15 or j >= 24
				var reach := 0.41 if intact else 0.173
				_board(hub + face.x * reach * 0.5, Vector3(reach, 0.035, 0.041), TIMBER, face)
			if j > 15 and j < 24:
				continue
			_board(hub + face.x * 0.414, Vector3(0.069, 0.096, 0.066), 0.063, face)
			_board(hub + face.x * 0.454, Vector3(0.014, 0.103, 0.075), IRON, face)


	func _street_remains() -> void:
		_roll.seed = 37719
		_surface.set_uv(Vector2.ZERO)
		var sites := [Vector3(-8.17, 0, -4.25), Vector3(7.43, 0, -8.65),
				Vector3(1.84, 0, -17.48), Vector3(-11.52, 0, -18.2), Vector3(15.6, 0, -2.13)]
		for i in sites.size():
			var p: Vector3 = sites[i]
			var turn := Basis(Vector3.UP, (i % 3 - 1) * HALF_TURN)
			_stack(p, Vector3(0.695, 4.246, 0.695), turn, i + 1)
			_shoulder(p, turn, i)
			_stove(p + Vector3.UP * 0.552, Vector3(1.76, 1.11, 1.76), turn, i)
			_firebox(p + turn.z * 0.891, turn, i)
			for j in 3:
				_beam(p + turn * Vector3(0., 0.097, -1.67 + j * 0.373),
						_roll.randf_range(2.07, 4.15), 0.845 * j)


## The road has grown over at the edges. Seed every plant locally so the
## handful of birch leaves near the gate stay put when the story is reread.
class September extends "res://src/rendering/ferry_shore.gd":
	const Tile := preload("res://src/rendering/road_wear.gd")
	const FIELD := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soot : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 site;
void vertex() {site=VERTEX.xz;}
void fragment() {
	vec2 p=site;
	float sand=texture(grit,p*.92).r;
	float clod=texture(soil,p*.46).r;
	float broad=texture(soil,p*.087+vec2(.31*sand)).r;
	float dust=texture(soot,p*.63).r;
	float lane=abs(p.x-.18*sin(.77*p.y));
	lane=1.-smoothstep(.21,.89,lane+1.9*(clod-.079));
	vec3 moss=mix(vec3(.069,.063,.029),vec3(.195,.145,.057),smoothstep(.047,.14,broad));
	vec3 ochre=vec3(.197,.145,.086)*(.48+2.2*sand);
	vec3 ground=mix(moss,ochre,lane);
	vec2 edge=abs(p-vec2(-.42,-.49))-vec2(2.84,2.73);
	float pad=max(edge.x,edge.y)+2.64*clod+2.*sand-0.42;
	float burn=1.-smoothstep(-.85,.29,pad);
	vec3 cinder=mix(vec3(.021,.017,.013),vec3(.139,.134,.119),smoothstep(.038,.19,dust+.29*clod));
	vec2 base=abs(p-vec2(-.95,0.))-vec2(.77,1.02);
	float shade=smoothstep(-.14,.36,max(base.x,base.y));
	vec2 relief=vec2(dFdx(clod),dFdy(clod));
	NORMAL=normalize(NORMAL+vec3(clamp(relief*2.4,vec2(-.21),vec2(.21)),0.));
	ALBEDO=mix(ground,cinder,burn)*clamp(.24+7.86*clod,.37,1.42)*(.37+.63*shade);
	ROUGHNESS=.96;
}"""
	const BIRCH := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 site;
void vertex(){site=VERTEX;}
void fragment() {
	vec2 p=vec2(.77*site.x-.34*site.z,site.y);
	float rough=texture(grain,p*vec2(.074,.21)).r;
	float spot=texture(grain,p*vec2(.018,.056)).g;
	float line=texture(grain,p*vec2(.125,.63)).b;
	float stripe=smoothstep(.71,.88,.36*spot+.64*line);
	float peel=smoothstep(.66,.83,.68*spot+.32*rough);
	float ash=mix(.25,1.,smoothstep(.26,1.83,site.y+rough*.94));
	vec3 bark=vec3(1.,.945,.84)*COLOR.r*(.64+.57*rough);
	ALBEDO=mix(bark,vec3(.036,.024,.021),max(stripe,peel))*ash;
	ROUGHNESS=.88;
}"""
	const AMBER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform bool leaves;
varying vec3 tint;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	float gold=.5+.5*sin(p.z*4.55+p.x*2.36+p.y*.52);
	vec3 dry=leaves ? vec3(2.65,1.05,.19) : vec3(1.46,1.05,.43);
	vec3 green=leaves ? vec3(1.13,1.17,.23) : vec3(.71,.76,.275);
	tint=COLOR.rgb*mix(green,dry,gold)*(.9+.17*sin(3.2*p.x+p.z));
}
void fragment(){
	ALBEDO=tint;
	BACKLIGHT=tint*.49;
	ROUGHNESS=.92;
}"""


	func grow() -> void:
		_rng.seed = 19854
		var ground := PlaneMesh.new()
		ground.size = Vector2(158., 158.)
		var paint := _material(FIELD)
		paint.set_shader_parameter("soil", SOIL)
		paint.set_shader_parameter("grit", GRIT)
		paint.set_shader_parameter("soot", preload("res://assets/textures/pbr/ash/albedo.png"))
		ground.material = paint
		var floor_plane := MeshInstance3D.new()
		floor_plane.mesh = ground
		floor_plane.name = "ScorchedEarth"
		add_child(floor_plane)
		_border()
		_birches()
		_weeds()


	func _border() -> void:
		var forest := Forest.new()
		for variant in 4:
			var trunks := []
			for i in 58:
				var p := _dir(_r(-PI - 0.48, 0.61)) * _r(21., 49.)
				p.y = -0.22
				var s := _r(0.52, 1.29)
				trunks.append(Transform3D(Basis(Vector3.UP, _r(0, TAU)).scaled(Vector3.ONE * s), p))
			_group("Forest%d" % variant, forest._tree(variant), trunks)


	func _birches() -> void:
		var bark := _material(BIRCH)
		bark.set_shader_parameter("grain", Tile.noise_tile())
		_begin(bark)
		var sprigs := []
		for foot: Vector3 in [Vector3(-5.84, 0, 3.17), Vector3(-5.1, 0, 2.92),
				Vector3(-4.27, 0, -6.31), Vector3(-4.92, 0, -6.53),
				Vector3(3.54, 0, -8.57), Vector3(3.98, 0, -8.74),
				Vector3(8.81, 0, 3.89), Vector3(9.23, 0, 4.5),
				Vector3(12.81, 0, -5.88), Vector3(-1.72, 0, -13.1)]:
			var h := _r(6.7, 11.6)
			var stem := _dir(_r(0., TAU)) * _r(0.35, 1.57) + Vector3.UP * h
			var radius := h * _r(0.012, 0.021)
			for k in 6:
				_bough(foot + stem * (k / 6.), foot + stem * ((k + 1.) / 6.),
						radius * (1. - k * 0.162), radius * (0.838 - k * 0.162), 0.51, 10)
			for j in 17:
				var t := 0.24 + j * 0.044
				var start := foot + stem * t
				var axis := _dir(j * 2.39 + h) * _r(1.91, 3.44) * (1.17 - t)
				var elbow := start + axis * 0.55 + Vector3.UP * _r(0.55, 1.1)
				_bough(start, elbow, 0.047 * (1.15 - t), 0.022, 0.19)
				for k in 3:
					var end := elbow + axis.rotated(Vector3.UP, (k - 1) * 0.79) * _r(0.38, 0.67)
					end.y += _r(-0.2, 0.68)
					_bough(elbow, end, 0.018, 0.005, 0.069, 4)
					for n in 4:
						var p := elbow.lerp(end, (n + 1.) * 0.25)
						var turn := Basis(Vector3.UP, _r(0., TAU)) * Basis(Vector3.BACK, _r(0., 1.17))
						sprigs.append(Transform3D(turn.scaled(Vector3.ONE * _r(.44, 1.23)), p))
		_place("BirchWood")
		_wind = _material(AMBER)
		_wind.set_shader_parameter("leaves", true)
		_group("SeptemberLeaves", _spray(), sprigs)


	func _weeds() -> void:
		_wind = _material(AMBER)
		var grass := []
		for i in 3290:
			var x := _r(-12., 14.)
			var z := _r(-12., 8.)
			if absf(x - 0.18 * sin(0.77 * z)) < _r(0.46, 0.86):
				continue
			if x > -3. and x < 7.3 and z < 2.04 and z > -4.11:
				continue
			var s := _r(0.58, 1.36) + 0.23 * sin(2.56 * x + 1.74 * z)
			grass.append(Transform3D(Basis(Vector3.UP, _r(0, TAU)).scaled(Vector3.ONE * s),
					Vector3(x, -0.013, z)))
		_group("DryGrass", _tuft(false), grass)
		# Folded leaves collect along the wheel rut and the gate.
		_begin(_wind)
		for i in 461:
			var x := _r(-4.4, 4.3)
			var z := _r(1.94, 8.84)
			if absf(x) < .36 and i % 4:
				continue
			var p := Vector3(x, 0.004, z)
			var v := _dir(_r(0., TAU))
			var tip := p + v * _r(.059, .113) + Vector3.UP * .016
			var side := v.cross(Vector3.UP) * .027
			var colour := _r(.105, .38)
			_tri(p, p.lerp(tip, .48) - side, tip, colour)
			_tri(p, tip, p.lerp(tip, .48) + side + Vector3.UP * .009, colour * .82)
		_place("LeafLitter")
