extends Node3D
## Two banks of the Olkha. Coordinates of the bank and of the footpath are
## shared by the land mesh, vegetation and the walker's eye height.
const Forest := preload("res://src/rendering/treeline.gd")
const SOIL := preload("res://assets/textures/procedural/ground_albedo.png")
const GRIT := preload("res://assets/textures/procedural/road_albedo.png")
const BARK := preload("res://assets/textures/pbr/bark/albedo.png")
const EARTH := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
	vec3 dirt = texture(soil, UV*0.33).rgb;
	vec3 fleck = texture(grit, UV*0.55).rgb;
	float patina = texture(soil, UV*0.081 + dirt.rg*0.2).r;
	float lane = smoothstep(0.27,0.82,COLOR.r + (dirt.r-.12)*1.8);
	float dry = COLOR.g;
	float albedo = mix(dirt.r*0.82 + .016, fleck.r*1.22 + .057, lane);
	ALBEDO = vec3(clamp(albedo * (.58 + patina*2.7) * mix(.39,1.,dry),.018,.44));
	ROUGHNESS = mix(.38,.99,dry);
}
"""
const WIND := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float wind_time;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	float bend = UV.x * UV.x;
	VERTEX.x += bend*(0.11*sin(p.z*0.85+p.x*0.7+wind_time*1.42)+0.038*sin(wind_time*3.1+p.y*2.4));
	VERTEX.z += bend*0.055*sin(p.x*0.5+wind_time*1.9);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .97;
	EMISSION = COLOR.rgb * .083;
}
"""
const TIMBER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
void fragment() {
	float ridges = texture(bark,UV).r;
	ALBEDO = COLOR.rgb * clamp(ridges*6.8,.28,2.1);
	ROUGHNESS = .96;
}
"""
const PUFF := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float wind_time;
void vertex() {
	float f = fract(INSTANCE_CUSTOM.x + wind_time * .095);
	float size = .56 + f*3.;
	vec3 origin = MODEL_MATRIX[3].xyz;
	origin += vec3(f*f*4.6+.24*sin(f*9.), f*5.7, -.75*f);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(origin,1.));
	VERTEX.xy *= size;
	COLOR.a = sin(3.14159265*pow(f,.62));
}
void fragment() {
	float r = length(UV-.5);
	ALPHA = COLOR.a * .18 * (1.-smoothstep(.05,.49,r));
	ALBEDO = vec3(.56);
}
"""
var _st: SurfaceTool
var _rng := RandomNumberGenerator.new()
var _wind: ShaderMaterial
var _smoke: ShaderMaterial
var _still := false
var _rich := true


static func _edge(k: float) -> float:
	return 0.30*sin(k*0.67) + 0.15*sin(k*1.41) + 0.075*cos(k*2.7)


static func height_at(x: float, z: float) -> float:
	var d := z if z > -13.0 else -26.0-z
	var k := x if z > -13.0 else x+27.0
	var h := d - _edge(k) * (1.0-smoothstep(0.65,2.7,d))
	var slope := clampf(h/2.8, -1.0, 1.0)
	var relief := 0.36*sin(k*0.34+d*0.5) + 0.52*sin(k*0.22-d*0.21)
	return 0.68*slope + smoothstep(7.5,19,d)*(0.72+relief) + smoothstep(19,46,d)*3.3


static func _track(x: float, z: float) -> float:
	var d := z if z > -13.0 else -26.0-z
	var bridge := absf(x+5.0+sin(d*0.43)*0.46) - 0.84 + maxf(0,2.75-d)
	if z < -13.0:
		var turn := 12.0 + smoothstep(3,14,d) * (1.5+sin(d*0.43)*1.2)
		return minf(bridge,absf(x-turn)-0.58)
	var spur := 3.74+0.5*sin(x*0.88)-2.51*smoothstep(1.0,6.0,x)
	var path := absf(d-spur) - 0.43 + maxf(0,absf(x)-6.3)
	return minf(bridge, minf(path,absf(x-6.0)+maxf(0,d-1.6)-0.36))


func build(still: bool, quality: int) -> void:
	_rng.seed = 4813
	_still = still
	_rich = quality > 0
	_wind = _material(WIND)
	_smoke = _material(PUFF)
	_ground()
	_trees()
	_willow()
	_meadow()
	_homestead()
	sample(0)


func sample(t: float) -> void:
	var clock := 0.0 if _still else t
	_wind.set_shader_parameter("wind_time",clock)
	_smoke.set_shader_parameter("wind_time",clock)


func _material(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	return mat


func _begin(mat: Material = null) -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not mat:
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.metallic_specular = 0.0
		paint.roughness = 1.0
		mat = paint
	_st.set_material(mat)


func _place(label: String) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _st.commit()
	add_child(part)


func _group(label: String, mesh: Mesh, poses: Array, shadows := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = poses.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
	var field := MultiMeshInstance3D.new()
	field.name = label
	field.multimesh = mm
	if not shadows:
		field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(field)
	return field


func _ground() -> void:
	var mat := _material(EARTH)
	mat.set_shader_parameter("soil",SOIL)
	mat.set_shader_parameter("grit",GRIT)
	_begin(mat)
	var xs := PackedFloat32Array([-158,-105,-78,-60,-49,-41,-34,-29,-26,-23])
	for j in range(-80,113):
		xs.append(j*0.25)
	xs.append_array(PackedFloat32Array([30,34,41,49,60,78,105,158]))
	var ds := PackedFloat32Array([-2.2,-1.0])
	for j in range(-3,19):
		ds.append(j*0.2)
	ds.append_array(PackedFloat32Array([4.1,4.7,5.5,6.5,7.6,9,10.5,12,14,16,19,23,30,39,55,80,126]))
	var n := xs.size()
	var id := 0
	for near in [true,false]:
		for i in ds.size():
			var z := ds[i] if near else -26.0-ds[i]
			for j in n:
				var x := xs[j]
				var h := height_at(x,z)
				var slope := Vector3(height_at(x-0.1,z)-height_at(x+0.1,z),0.2,
						height_at(x,z-0.1)-height_at(x,z+0.1))
				var path := 1.0-smoothstep(-0.2,0.8,_track(x,z))
				_st.set_uv(Vector2(x,z))
				_st.set_color(Color(path,smoothstep(0.03,0.35,h),0.0))
				_st.set_normal(slope.normalized())
				_st.add_vertex(Vector3(x,h,z))
				if i and j:
					var ll := id-n if near else id-1
					var rr := id-1 if near else id-n
					_st.add_index(id-n-1)
					_st.add_index(ll)
					_st.add_index(id)
					_st.add_index(id)
					_st.add_index(rr)
					_st.add_index(id-n-1)
				id += 1
	_place("Shingle")


func _r(a: float,b: float) -> float:
	return _rng.randf_range(a,b)


func _dir(rad: float) -> Vector3:
	return Vector3(cos(rad),0,sin(rad))


func _trees() -> void:
	var woods := Forest.new()
	var groups := [[],[],[],[],[]]
	for near in [true,false]:
		for i in (260 if _rich else 155):
			var x := _r(-68,68)
			var d := _r(11,51)
			if absf(x-4)>15:
				d = _r(2,34)
			if not near and absf(x-13)<5 and d<23:
				continue
			if not near and absf(x-12)<4 and d<32:
				continue
			var z := d if near else -26.0-d
			var p := Vector3(x,height_at(x,z)-0.26,z)
			var s := _r(0.36,1.05) * (0.74+smoothstep(8,40,d)*0.43)
			var basis := Basis(Vector3.UP,_r(0,TAU)).scaled(Vector3(s,s*_r(0.82,1.3),s))
			groups[_rng.randi_range(0,4)].append(Transform3D(basis,p))
	for i in groups.size():
		_group("Forest%d"%i,woods._tree(i),groups[i])


func _vertex(pos: Vector3,n: Vector3,shade: float,uv: Vector2) -> void:
	_st.set_color(Color(shade,shade,shade))
	_st.set_uv(uv)
	_st.set_normal(n)
	_st.add_vertex(pos)


func _tri(a: Vector3,b: Vector3,c: Vector3,shade: float,weights := Vector3.ZERO) -> void:
	var normal := (c-a).cross(b-a).normalized()
	_vertex(a,normal,shade,Vector2(weights.x,0))
	_vertex(b,normal,shade,Vector2(weights.y,0))
	_vertex(c,normal,shade,Vector2(weights.z,0))


func _bough(a: Vector3,b: Vector3,r: float,s: float,shade: float,sides := 7) -> void:
	var axis := a.direction_to(b)
	var out := axis.cross(Vector3.FORWARD if absf(axis.z)<0.92 else Vector3.RIGHT).normalized()
	var y := (a.distance_to(b)+r*0.22)*0.57
	for i in sides:
		var u := float(i)/sides
		var v := float(i+1)/sides
		var p := out.rotated(axis,u*TAU)
		var q := out.rotated(axis,v*TAU)
		var c := a-axis*r*0.18
		var e := b+axis*s*0.18
		_vertex(c+p*r,p,shade,Vector2(u,y))
		_vertex(e+p*s,p,shade,Vector2(u,0))
		_vertex(e+q*s,q,shade,Vector2(v,0))
		_vertex(e+q*s,q,shade,Vector2(v,0))
		_vertex(c+q*r,q,shade,Vector2(v,y))
		_vertex(c+p*r,p,shade,Vector2(u,y))


# The ends of the hanging shoots keep their own weight, separate from
# the stiff branches. Use several profiles, turned individually in the wind.
func _spray() -> ArrayMesh:
	_begin(_wind)
	var prev := Vector3.ZERO
	var lean := _r(0.13,0.42)
	for i in 12:
		var t := float(i+1)/12
		var p := Vector3(lean*(1.0-exp(-t*4.8)), -t, 0.035*sin(8*t))
		var w := t - 1.0/12.0
		var width := Vector3.BACK*(0.012-0.007*t)
		_tri(prev-width,prev+width,p+width,0.043,Vector3(w,w,t))
		_tri(prev-width,p+width,p-width,0.043,Vector3(w,t,t))
		for j in 3:
			var dir := _dir(i*2.39 + j*2.1)
			var side := dir.cross(Vector3.UP)*_r(0.016,0.039)
			var tip := p+dir*_r(0.052,0.18)-Vector3.UP*_r(0.035,0.104)
			var mid := p.lerp(tip,0.41)+Vector3.UP*0.013
			var light := _r(0.049,0.18)
			_tri(p,mid-side,tip,light,Vector3.ONE*t)
			_tri(p,tip,mid+side,light*0.74,Vector3.ONE*t)
		prev = p
	return _st.commit()


func _willow() -> void:
	var timber := _material(TIMBER)
	timber.set_shader_parameter("bark",BARK)
	_begin(timber)
	var base := Vector3(8.2,height_at(8.2,1.5)-0.16,1.5)
	var fork := base+Vector3(-0.49,1.84,-0.41)
	var shoulder := base+Vector3(-0.035,0.94,-0.08)
	_bough(base,shoulder,0.69,0.46,0.091,16)
	_bough(shoulder,fork,0.46,0.49,0.082,14)
	for i in 17:
		var dir := _dir(TAU*i/17)
		var knee := base+dir*_r(0.57,0.84)
		knee.y = height_at(knee.x,knee.z)+0.084
		var root := knee+dir*_r(0.49,1.27)+dir.cross(Vector3.UP)*0.18
		root.y = height_at(root.x,root.z)-0.081
		_bough(shoulder.lerp(base,_r(0.04,0.52)),knee,0.205,0.138,0.073)
		_bough(knee,root,0.147,0.038,0.065)
	var streamers := [[],[],[],[]]
	for i in 11:
		var dir := _dir(2.4*i+0.28)
		var reach := _r(2.1,3.8)
		var joint := fork + dir*reach*0.43 + Vector3.UP*_r(0.63,1.47)
		var end := fork + dir*reach + Vector3.UP*_r(1.75,3.12)
		_bough(fork,joint,0.235,0.14,0.076,9)
		_bough(joint,end,0.146,0.033,0.066)
		for j in 9:
			var p := joint.lerp(end,_r(0.1,0.96))
			var branch := _dir(_r(0,TAU))
			var hip := p + branch*_r(0.36,0.83) + Vector3.UP*_r(0.28,1.33)
			var tip := hip + branch*_r(0.34,0.83) - Vector3.UP*_r(0.12,0.77)
			_bough(p,hip,0.055,0.024,0.071,5)
			_bough(hip,tip,0.029,0.009,0.08,4)
			for k in (9 if _rich else 5):
				var root := hip.lerp(tip,_r(0,1))+_dir(_r(0,TAU))*_r(0,0.13)
				var low := _r(0.75,2.1)
				if root.x<7.4 and root.z>-4.7:
					low = 2.67
				var length := clampf(root.y-low,0.4,_r(1.15,4.73))
				var breadth := _r(0.72,1.37)
				var turn := Basis(Vector3.UP,_r(0,TAU)).scaled(Vector3(breadth,length,breadth))
				streamers[k%4].append(Transform3D(turn,root))
	_place("Willow")
	for i in 4:
		_group("Shoots%d"%i,_spray(),streamers[i],_rich)


func _tuft(reeds: bool) -> ArrayMesh:
	_begin(_wind)
	for i in (27 if reeds else 19):
		var dir := _dir(i*2.41)
		var start := dir*_r(0.02,0.25)
		var lean := _r(0.06,0.28)
		var h := _r(0.42,0.91) if reeds else _r(0.08,0.38)
		var width := _r(0.011,0.023) if reeds else _r(0.006,0.015)
		var side := dir.cross(Vector3.UP)*width
		var bend := start+Vector3.UP*h*0.59+dir*lean*0.31
		var end := start+Vector3.UP*h+dir*lean
		var tint := _r(0.063,0.195)
		_tri(start-side,start+side,bend+side,tint*0.52,Vector3(0,0,0.34))
		_tri(start-side,bend+side,bend-side,tint*0.52,Vector3(0,0.34,0.34))
		_tri(bend-side,bend+side,end,tint,Vector3(0.34,0.34,0.76))
		if reeds and i%7==0:
			var foot := start+Vector3.UP*1.08+dir*0.1
			var top := foot+Vector3.UP*0.158
			for cross_section: Vector3 in [side,dir*width]:
				var stalk := cross_section*.55
				_tri(start-stalk,start+stalk,foot+stalk,0.081,Vector3(0,0,.91))
				_tri(start-stalk,foot+stalk,foot-stalk,0.081,Vector3(0,.91,.91))
				_tri(foot-cross_section,foot+cross_section,top+cross_section,0.031,Vector3(0.91,0.91,1.0))
				_tri(foot-cross_section,top+cross_section,top-cross_section,0.035,Vector3(0.91,1.0,1.0))
	return _st.commit()


func _stone() -> ArrayMesh:
	_begin()
	var tip := Vector3(0.17,0.68,-0.26)
	for i in 9:
		var a := _dir(TAU*i/9.0)
		var b := _dir(TAU*(i+1)/9.0)
		var upper := a*0.73+Vector3.UP*0.49
		var next := b*0.73+Vector3.UP*0.49
		a.y = -0.22
		b.y = -0.22
		_tri(a,upper,next,0.094)
		_tri(a,next,b,0.107)
		_tri(upper,tip,next,0.145)
	return _st.commit()


func _meadow() -> void:
	var grass := []
	var reeds := []
	var stones := []
	for near in [true,false]:
		for i in (3000 if _rich else 1510):
			var x := _r(-25,32)
			var d := _r(-0.61,1.05) if i%4==0 else _r(0.2,13)
			var z := d if near else -26.0-d
			var h := height_at(x,z)
			var foot := Vector3(x,h-0.041,z)
			var turn := Basis(Vector3.UP,_r(0,TAU))
			var scale_x := _r(0.67,1.62)
			var patch := 0.6+0.18*sin(x*1.6)+0.24*cos(x*0.68+d*1.56)
			var scale_y := _r(0.52,1.48)*patch
			if _track(x,z)<_r(-0.09,0.41) or (absf(x+5.0)<1.9 and d<3):
				continue
			if d<0.92 and h<0.18:
				var clear := absf(x-(6.0 if near else 12.0)) < (1.45 if near else 2.4)
				if not clear and patch > 0.41:
					reeds.append(Transform3D(turn.scaled(Vector3(scale_x,scale_y,scale_x)),foot))
			elif h>0.08:
				var s := scale_x*(1.0+smoothstep(3,10,d)*0.71)
				grass.append(Transform3D(turn.scaled(Vector3(s,scale_y*s,s)),foot))
		for i in 720:
			var x := _r(-16,26)
			var d := _r(-0.7,1.9) if i<490 else _r(1.6,6.1)
			var z := d if near else -26.0-d
			var s := _r(0.026,0.15)
			if i%14==0 and _track(x,z)>0.66:
				s *= 2.67
			if _track(x,z)<0.48:
				s *= 0.32
			var turn := Basis(Vector3.UP,_r(0,TAU)).scaled(Vector3(s,_r(0.44,1.25)*s,_r(0.56,1.67)*s))
			stones.append(Transform3D(turn,Vector3(x,height_at(x,z)-s*0.19,z)))
	_group("Meadow",_tuft(false),grass)
	_group("ReedBeds",_tuft(true),reeds,_rich)
	_group("Pebbles",_stone(),stones,_rich)


func _slab(p: Vector3, size: Vector3, shade: float, angle := 0.0) -> void:
	var basis := Basis(Vector3.RIGHT,angle)
	var half := size*0.5
	for i in 3:
		var arm := basis[i]*half[i]
		var across := basis[(i+1)%3]*half[(i+1)%3]
		var up := basis[(i+2)%3]*half[(i+2)%3]
		for side: int in [-1,1]:
			var center := p + arm*side
			_tri(center-across-up*side,center-across+up*side,center+across+up*side,shade)
			_tri(center-across-up*side,center+across+up*side,center+across-up*side,shade)


func _homestead() -> void:
	var p := Vector3(14,height_at(14,-46)-0.25,-46)
	_begin()
	_slab(p+Vector3.UP*1.52,Vector3(7.7,3.04,5.75),0.065)
	for i in 15:
		_slab(p+Vector3(0,0.12+i*0.2,2.88),Vector3(7.93,0.175,0.14),_r(0.074,0.15))
	for side: int in [-1,1]:
		var apex := p+Vector3(3.83*side,5.21,0)
		_tri(apex,p+Vector3(3.83*side,3.0,-2.88),p+Vector3(3.83*side,3.0,2.88),0.095)
		_slab(p+Vector3(0,3.92,1.71*side),Vector3(8.7,0.24,4.35),0.039,0.65*side)
		for j in 35:
			_slab(p+Vector3(j*0.246-4.19,3.98,1.75*side),Vector3(0.226,0.19,4.44),
					_r(0.046,0.094),0.65*side)
	_slab(p+Vector3(0,1.21,3.01),Vector3(1.38,2.5,0.16),0.019)
	for offset: float in [-2.43,2.43]:
		var window := p+Vector3(offset,1.86,3.03)
		_slab(window,Vector3(1.23,1.38,0.08),0.26)
		_slab(window+Vector3.BACK*0.047,Vector3(1.04,1.23,0.075),0.025)
		_slab(window+Vector3.BACK*0.09,Vector3(0.061,1.27,0.047),0.18)
		_slab(window+Vector3.BACK*0.09,Vector3(1.22,0.072,0.046),0.18)
	var chimney := p+Vector3(2.0,6.21,0.62)
	_slab(chimney-Vector3.UP*1.01,Vector3(0.49,2.05,0.54),0.21)
	_slab(chimney,Vector3(0.68,0.22,0.72),0.062)
	for side: int in [-1,1]:
		for i in 9:
			var x := 13.4+side*(2.85+i*1.84)
			var z := -38.0-_r(0,0.13)
			var h := height_at(x,z)
			_slab(Vector3(x,h+0.46,z),Vector3(0.105,1.23,0.104),0.087)
			for y: float in [0.26,0.78]:
				_slab(Vector3(x+0.92*side,h+y,z),Vector3(1.86,0.13,0.061),0.121)
	_place("HouseByTheFerry")
	var puff := QuadMesh.new()
	puff.material = _smoke
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = puff
	mm.instance_count = 15
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,chimney))
		mm.set_instance_custom_data(i,Color(float(i)/mm.instance_count,0,0))
	var smoke := MultiMeshInstance3D.new()
	smoke.name = "Chimney"
	smoke.multimesh = mm
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.extra_cull_margin = 8.0
	add_child(smoke)
