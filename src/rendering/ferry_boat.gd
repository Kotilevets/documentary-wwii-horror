extends Node3D
## A clinker-built skiff. All parts move in boat space so the grain, rope
## and oar pivots follow the parent's roll without sliding across the wood.
const LOCK := Vector3(0.766,0.535,-0.11)
const PITCH := [0.0,0.17,0.35,0.52,0.69,0.85,1.0]
const WIDTH := [0.08,0.48,0.78,0.91,0.97,1.0,1.0]
var _oars: Array[Node3D] = []


# Both the bridge and the hull use the same metre-scale timber grain.
# The longitudinal axis follows individual boards even on sloping spans.
class Timber:
	const Wear := preload("res://src/rendering/road_wear.gd")
	const GRAIN := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D field : repeat_enable, filter_linear_mipmap_anisotropic;
varying float height;
void vertex(){
	height = (MODEL_MATRIX * vec4(VERTEX,1.)).y;
}
void fragment(){
	vec3 broad = texture(field, UV*vec2(.036,.054)).rgb - 0.5;
	vec2 line = vec2(UV.x, UV.y + broad.r*.018 + broad.g*.005);
	float thread = texture(field, line*vec2(.064,1.26)).g;
	float longline = texture(field, line*vec2(.021,.414)).b;
	float stripe = .70 + thread*.40 + longline*.23;
	float rough = texture(field, UV*.51).r;
	float old = stripe + broad.r*.18 + .19*(rough-.5);
	float wet = smoothstep(.015,.165+rough*.025,height);
	float seam = smoothstep(.0,.11,min(UV2.y,1.-UV2.y));
	vec3 grain = COLOR.rgb * (.53 + .47*wet) * old * (.78+.22*seam);
	ALBEDO = grain;
	// A light cloth tied to the far post must read against the fog.
	EMISSION = vec3(.85)*smoothstep(.59,.75,COLOR.r);
	ROUGHNESS = .47+.38*wet+.08*broad.b;
}
"""
	var st := SurfaceTool.new()
	var offset := 0.0
	var mat: ShaderMaterial


	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		mat = ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = GRAIN
		mat.set_shader_parameter(&"field",Wear.noise_tile())


	func mount(parent: Node3D, title: String) -> void:
		var obj := MeshInstance3D.new()
		obj.name = title
		obj.mesh = st.commit()
		obj.material_override = mat
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		parent.add_child(obj)
		st.clear()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)


	func _corner(p: Vector3, u: float, v: float, edge: float) -> void:
		st.set_uv(Vector2(u,v+offset))
		st.set_uv2(Vector2(0,edge))
		st.add_vertex(p)


	func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: float, blue := false) -> void:
		var cap := a==d
		var normal := ((c-a) if cap else (d-a)).cross(b-a).normalized()
		if normal.is_zero_approx():
			return
		st.set_normal(normal)
		st.set_color(Color(0.42,1.17,1.14)*tone if blue else Color(tone,tone,tone))
		var l := b.distance_to(a)
		var w := c.distance_to(b) if cap else d.distance_to(a)
		_corner(a,0,0,0)
		_corner(b,l,0,0)
		_corner(c,l,w,1)
		if not cap:
			_corner(a,0,0,0)
			_corner(c,l,w,1)
			_corner(d,0,w,1)
		offset = fposmod(offset+0.127,9.0)


	func beam(a: Vector3, b: Vector3, width: float, depth: float, tone: float,
			up := Vector3.UP, blue := false) -> void:
		var axis := a.direction_to(b)
		var side := axis.cross(up)
		if side.length_squared()<0.0001:
			side = axis.cross(Vector3.BACK)
		side = side.normalized()
		var v := side.cross(axis)*depth*0.5
		var h := side*width*0.5
		face(a+h+v,b+h+v,b-h+v,a-h+v,tone,blue)
		face(a-h-v,b-h-v,b+h-v,a+h-v,tone*0.77,blue)
		face(a+h-v,b+h-v,b+h+v,a+h+v,tone*0.84,blue)
		face(a-h+v,b-h+v,b-h-v,a-h-v,tone*0.87,blue)
		face(a+h-v,a+h+v,a-h+v,a-h-v,tone*0.65,blue)
		face(b-h-v,b-h+v,b+h+v,b+h-v,tone*0.71,blue)


	func rod(a: Vector3, b: Vector3, r: float, tone: float, steps := 8, end := -1.0,
			blue := false, closed := true) -> void:
		var axis := a.direction_to(b)
		if axis.is_zero_approx():
			return
		var v := axis.cross(Vector3.UP if absf(axis.y)<0.88 else Vector3.BACK).normalized()
		var u := axis.cross(v)
		var r2 := r if end<0.0 else end
		var prev := v
		for i in range(1,steps+1):
			var angle := TAU*i/steps
			var n := cos(angle)*v+sin(angle)*u
			face(a+prev*r,b+prev*r2,b+n*r2,a+n*r,tone,blue)
			if closed:
				face(b,b+n*r2,b+prev*r2,b,tone*0.74,blue)
				face(a,a+prev*r,a+n*r,a,tone*0.71,blue)
			prev = n


	func cord(p: Vector3, size: Vector2, width: float, tone: float, height := 0.0, n := 22) -> void:
		var prev := p+Vector3.RIGHT*size.x
		for i in range(1,n+1):
			var a := TAU*i/n
			var curr := p+Vector3(cos(a)*size.x,height*i/n,sin(a)*size.y)
			var lap := prev.direction_to(curr)*width*0.29
			rod(prev-lap,curr+lap,width,tone,5,-1,false,false)
			prev = curr


func build(quality: int) -> void:
	var m := Timber.new()
	_hull(m,quality)
	_fit(m,quality)
	m.mount(self,"Oak")
	for side: float in [-1,1]:
		var swivel := Node3D.new()
		swivel.name = "Port" if side<0 else "Starboard"
		add_child(swivel)
		swivel.position = Vector3(LOCK.x*side,LOCK.y,LOCK.z)
		_oar(m,side,quality)
		m.mount(swivel,"Sweep")
		_oars.append(swivel)
	sample(0,0,0,false)


func sample(_t: float, phase: float, effort: float, still: bool) -> void:
	var u := clampf(effort,0,1) if not still else 0.0
	var angle := lerpf(0.43,-0.48*cos(TAU*phase),u)
	var dip := lerpf(0.145,0.23+0.17*sin(TAU*phase),u)
	var feather := lerpf(1.34,1.34*(1.-smoothstep(-0.2,0.17,sin(TAU*phase))),u)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		_oars[i].basis = Basis(Vector3.UP,-side*angle)*Basis(Vector3.BACK,-side*dip)*Basis(Vector3.RIGHT,side*feather)


func _oar(m: Timber, side: float, quality: int) -> void:
	var v := Vector3.RIGHT*side
	m.rod(-v*0.695,-v*0.515,0.019,0.30,12,0.022)
	m.rod(-v*0.706,-v*0.687,0.023,0.17,12,0.022)
	m.rod(-v*0.515,v*1.48,0.032,0.245,12,0.021)
	m.rod(-v*0.497,-v*0.39,0.033,0.28,12,-1,true)
	m.rod(-v*0.365,-v*0.342,0.033,0.28,12,-1,true)
	m.rod(-v*0.099,v*0.11,0.036,0.061,12)
	m.rod(-v*0.10,-v*0.076,0.046,0.105,12)
	if quality>0:
		for i in 11:
			var at := v*(0.012*i-0.058)
			m.rod(at,at+v*0.009,0.038,0.139,12)
	# Feathered return. The thin blade broadens gradually from the loom.
	var last := v*1.39
	var old := Vector3.UP*0.022
	for j: Vector2 in [Vector2(1.55,0.066),Vector2(1.86,0.096),Vector2(1.95,0.086)]:
		var pt := v*j.x
		var h := Vector3.UP*j.y
		var q := Vector3.BACK*0.009
		for a: float in [-1,1]:
			m.face(last-old+q*a,pt-h+q*a,pt+h+q*a,last+old+q*a,0.26,j.x>1.8)
			m.face(last-old*a+q,pt-h*a+q,pt-h*a-q,last-old*a-q,0.113)
		last = pt
		old = h
	m.beam(v*1.95-old,v*1.95+old,0.012,0.021,0.076)
	m.rod(v*1.43,v*1.80,0.023,0.187,8,0.011)


func _edge(z: float, i: int, side: float) -> Vector3:
	var t := z/2.0
	var w := 0.746*(1.0-t*t*(0.987 if z<0 else 0.69))
	var bottom := -0.219+0.23*pow(absf(t),4)
	var top := 0.460+0.209*t*t
	return Vector3(side*w*WIDTH[i],lerpf(bottom,top,PITCH[i]),z)


func _hull(m: Timber, quality: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 611
	var intervals := 30 if quality>0 else 20
	for step in intervals:
		var z := lerpf(-2.0,1.84,float(step)/intervals)
		var end := lerpf(-2.0,1.84,float(step+1)/intervals)
		for s: float in [-1,1]:
			for i in 6:
				var p := _edge(z,i,s)
				var q := _edge(end,i,s)
				var a := _edge(z,i+1,s)
				var b := _edge(end,i+1,s)
				var grey := [0.082,0.11,0.136,0.205,0.167,0.254]
				m.face(p,q,b,a,grey[i]+rng.randf_range(-0.011,0.011))
				if i>=2:
					m.beam(a,b,0.016,0.009,0.072)
			var rail := _edge(z,6,s)
			var next := _edge(end,6,s)
			m.beam(rail,next,0.055,0.039,0.29)
			m.beam(rail-Vector3.UP*0.052,next-Vector3.UP*0.052,0.012,0.029,0.14,Vector3.UP,true)
			if step%3==1:
				var a := _edge(z,2,s)
				var c := rail-Vector3.RIGHT*s*0.026
				m.beam(a,_edge(z,4,s)-Vector3.RIGHT*s*0.028,0.052,0.037,0.115)
				m.beam(_edge(z,4,s)-Vector3.RIGHT*s*0.028,c,0.052,0.037,0.195)
				m.rod(rail,rail+Vector3.UP*0.023,0.008,0.059)
		m.face(_edge(z,0,-1),_edge(end,0,-1),_edge(end,0,1),_edge(z,0,1),0.081)
		var a := _edge(z,3,-1)
		var b := _edge(end,3,-1)
		var c := _edge(end,3,1)
		var d := _edge(z,3,1)
		m.face(a,b,c,d,0.087)
		# Narrow sole boards above the bilge, individually caulked.
		for strip in 7:
			var u := float(strip)/7.0
			var v := u+0.138
			var rise := Vector3.UP*0.012
			var bright := 0.179+sin(4.4*strip)*0.041
			m.face(a.lerp(d,u)+rise,b.lerp(c,u)+rise,b.lerp(c,v)+rise,a.lerp(d,v)+rise,bright)
	for z: float in [-2,1.84]:
		for i in 6:
			m.face(_edge(z,i,-1),_edge(z,i,1),_edge(z,i+1,1),_edge(z,i+1,-1),0.182)
	m.rod(Vector3(0,0.02,-1.98),Vector3(0,0.749,-2.018),0.043,0.144,9)
	m.rod(Vector3(0,0.656,-2.014),Vector3(0,0.718,-2.016),0.047,0.056,10)


func _fit(m: Timber, quality: int) -> void:
	for z: float in [-0.98,0.47,1.36]:
		var w := _edge(z,5,1).x-0.018
		for side: float in [-1,1]:
			var p := Vector3(0,0.342,z+side*0.071)
			m.beam(p-Vector3.RIGHT*w,p+Vector3.RIGHT*w,0.139,0.043,0.225+0.035*side)
			for s: float in [-1,1]:
				var at := p+Vector3.RIGHT*(w-0.048)*s
				m.rod(at,at+Vector3.UP*0.025,0.008,0.049)
		m.beam(Vector3(-w,0.289,z),Vector3(w,0.289,z),0.095,0.057,0.107)
	for s: float in [-1,1]:
		var p := Vector3(LOCK.x*s,LOCK.y,LOCK.z)
		m.rod(p-Vector3.UP*0.11,p-Vector3.UP*0.04,0.021,0.093)
		m.rod(p-Vector3.UP*0.069,p-Vector3.UP*0.051,0.043,0.055)
		for sign_z: float in [-1,1]:
			var latch := p+Vector3.BACK*sign_z*0.051
			m.rod(latch-Vector3.UP*0.05,latch+Vector3.UP*0.048,0.011,0.062)
			m.rod(latch-Vector3.UP*0.055,p-Vector3.UP*0.041,0.013,0.054)
	# A length of hemp and a little wooden reel left on the forward thwart.
	for i in (6 if quality>0 else 3):
		m.cord(Vector3(-0.255,0.376+0.015*(i%2),-0.98),Vector2(0.103+0.012*floorf(i/2.0),0.056+0.011*floorf(i/2.0)),0.009,0.301)
	var reel := Vector3(0.224,0.368,-0.995)
	for v: float in [0.0,0.065]:
		var base := reel+Vector3.UP*v
		m.rod(base,base+Vector3.UP*0.009,0.049,0.225,16)
	m.rod(reel,reel+Vector3.UP*0.074,0.034,0.389,14)
	m.rod(reel+Vector3.UP*0.073,reel+Vector3.UP*0.076,0.009,0.037)
	if quality>0:
		for i in 7:
			m.cord(reel+Vector3.UP*(0.012+0.007*i),Vector2(0.034,0.034),0.0039,0.391,0.007,14)
	for i in 3:
		m.cord(Vector3(0,0.621+0.027*i,-2.0),Vector2(0.062,0.068),0.017,0.265)
