extends Node3D
## Wet kerchief and a carved whistle. Each leaf of the cloth has its own
## clock. The two intermediate poses in the mesh are a high control point
## and the final flat shape. The cord and droplets use the same seams.
const CLOTH := """
shader_type spatial;
render_mode cull_disabled;
uniform vec2 extent;
float stripe(float x,float w) {
	float aa=clamp(fwidth(x)*.5,.0001,.0011);
	return 1.-smoothstep(w-aa,w+aa,abs(x));
}
void fragment(){
	vec2 p=UV*extent;
	vec2 a=abs(fract(p/.027+.5)-.5)*.027;
	vec2 b=abs(fract((p+.0055)/.054+.5)-.5)*.054;
	float checks=stripe(a.x,.0028)+stripe(a.y,.0028);
	float ticks=stripe(b.x,.00053)+stripe(b.y,.00053);
	float rim=min((1.-abs(UV.x))*extent.x,(1.-UV.y)*extent.y);
	float border=1.-smoothstep(.0097,.0102,rim);
	float stitches=stripe(rim-.0022,.00045)*step(.14,sin((p.x+p.y)*1500.));
	vec2 wave=sin(p*vec2(6891.,7381.));
	float thread=(wave.x*wave.y+.6*wave.y)*(1.-smoothstep(.00055,.0016,length(fwidth(p))));
	float blot=sin(p.x*80.+sin(p.y*185.))+cos(p.y*88.+p.x*76.)+.6*cos((p.x-p.y)*278.);
	float wet=smoothstep(-1.,1.2,blot);
	vec3 dye=mix(vec3(.375,.343,.293),vec3(.038,.056,.061),min(1.,checks*.61+ticks*.41));
	dye=mix(dye,vec3(.115,.165,.168),border*.67);
	dye+=.23*stitches-.104*stripe(rim-.007,.0008)+.027*thread;
	ALBEDO=max(vec3(.012),dye)*(.93-.44*wet);
	ROUGHNESS=.67-.46*wet;
	SPECULAR=.45+.36*wet;
}"""
const WOOD := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 point;
void vertex(){point=VERTEX*1000.;}
void fragment(){
	vec3 p=point;
	float x=p.x;
	float y=p.y;
	float r=length(vec2(p.z*1.45,y+14.+sin(.12*x)+.12*x));
	float arc=sin(r*3.9+.57*sin(.7*r+.067*x)+.34*sin(.2*x));
	float grain=.9+.115*arc+.042*sin(r*14.+x*.11)+.045*cos(r*.86);
	vec3 hue=vec3(.61,.342,.121);
	if (COLOR.r<.5) {
		hue=vec3(.42,.166,.054);
		float w=(x-8.)/31.;
		float h=y-1.6-w*6.-w*w*2.;
		float k=length(vec2(w,h/12.9));
		float ring=abs(k-.80);
		float feather=abs(fract((h+w*7.+sin(w*3.)*1.8)/4.)-.5);
		float notch=(1.-smoothstep(.055,.17,feather))*smoothstep(-.65,.19,w)*(1.-smoothstep(.6,.76,k));
		hue*=1.-.73*max(notch,1.-smoothstep(.025,.079,ring));
		hue+=vec3(.31,.218,.107)*(1.-smoothstep(.028,.079,abs(k-.874)));
	} else {
		hue*=1.-.41*smoothstep(-.1,.9,(y+1.)/27.);
		hue+=vec3(.106,.084,.059)*(1.-smoothstep(-14.,-4.,y));
	}
	ALBEDO=hue*grain;
	ROUGHNESS=.47-.095*arc;
}"""
const LEAVES := [Vector2(0,1),Vector2(0,-1),Vector2(-1,0),Vector2(1,0)]
const LENGTH := [.149,.145,.144,.103]
const TIMING := [Vector2(.22,.594),Vector2(.34,.698),Vector2(.48,.844),Vector2(.585,.963)]
var bird := Node3D.new()
var _seed := RandomNumberGenerator.new()
var _parts: Array[MeshInstance3D] = []
var _cloth := []
var _bows: Array[MeshInstance3D] = []
var _cord: StandardMaterial3D
var _drop: StandardMaterial3D
var _wood: ShaderMaterial
var _steps := 40


func build(quality: int) -> void:
	_seed.seed = 8425
	_steps = 42 if quality>0 else 26
	_cord = _mat("b39969",.78)
	_drop = _mat("85979c",.09)
	_drop.metallic = .69
	_drop.clearcoat_enabled = true
	_wood = _shader(WOOD)
	_centre()
	for i in 4:
		var m := _shader(CLOTH)
		m.set_shader_parameter("extent",Vector2(.097 if i<2 else .065,.171))
		_cloth.append(m)
		_leaf(i)
	add_child(bird)
	bird.name = "Whistle"
	bird.position = Vector3(0,.034,0)
	bird.rotation = Vector3(-.18,-.13,0)
	_knot()
	_songbird()
	sample(0.,0.,false)


# Keep the same wet weave visible between the four seams after opening.
func _centre() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 23:
		for col in 33:
			var u := col/16.-1.
			var v := row/11.-1.
			var fold := .00083*sin(14.*u+v)*cos(8.*v)
			var y := .0059+fold+.0015*pow(maxf(absf(v),absf(u)),6.)
			s.set_uv(Vector2(u,v)*.8)
			s.add_vertex(Vector3(.094*u,y,.066*v))
			if row>0 and col>0:
				_quad(s,(row-1)*33+col-1,33)
	s.generate_normals()
	var cloth := _shader(CLOTH)
	cloth.set_shader_parameter("extent",Vector2(.094,.066)/.8)
	_mesh(self,s.commit(),Vector3.ZERO,cloth)
	var hem := BoxMesh.new()
	hem.size = Vector3(.188,.004,.132)
	_mesh(self,hem,Vector3.UP*.002,_mat("534e45"))


func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


func _mat(tint: String, rough := .7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.roughness = rough
	return m


func _mesh(parent: Node3D, form: Mesh, p: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.mesh = form
	part.position = p
	if mat:
		part.material_override = mat
	return part


func _quad(s: SurfaceTool, a: int, cols: int) -> void:
	for i: int in [a,a+1,a+cols,a+1,a+cols+1,a+cols]:
		s.add_index(i)


# v increases from the stable bottom hem toward the loose corner.
func _point(i: int, state: int, u: float, v: float) -> Vector3:
	var axis: Vector2 = LEAVES[i]
	var width := .094 if i<2 else .066
	var r := .066 if i<2 else .094
	var rad := r
	var x := u*width
	var y := .004
	var fold := .0027*sin(u*13.+5.*v+i)+.0017*cos(26.*u-7.*v)
	var tip := smoothstep(.48,1.,v)
	match state:
		0:
			var side := smoothstep(0.,.491,v)
			var corner := smoothstep(.318,1.,v)
			rad += (.011+fold)*sin(PI*side)-(.029+r)*corner
			x *= 1.+.13*sin(side*PI)-.744*tip
			y += side*(.091-.0052*i)+.004*sin(PI*v)
			y += (fold+.002*sin(5.*u+i))*side-.012*absf(u)*side
		1:
			rad += .045*v+.012*sin(v*PI)
			x *= 1.-.37*tip
			y += .252*v+.042*sin(PI*v)+fold*v*2.
		2:
			rad += v*(LENGTH[i]-.018*absf(u))
			x *= 1.+.3*v-.47*tip
			x += .004*sin(5.*v+i)*v
			y += v*(.0046+fold+.005*pow(maxf(0.,sin(8.*u+2.*v+i)),5.))
	return Vector3(axis.x*rad+axis.y*x,y,axis.y*rad-axis.x*x)


func _leaf(i: int) -> void:
	var coords: Array[Vector2] = []
	for j in (18 if _steps>26 else 7):
		coords.append(Vector2(_seed.randf_range(-.9,.92),_seed.randf_range(.15,.89)))
	var cloth := []
	var dew := []
	var thread := []
	for state in 3:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in _steps+1:
			for col in _steps+1:
				var uv := Vector2(2.*col/_steps-1.,float(row)/_steps)
				s.set_uv(uv)
				s.add_vertex(_point(i,state,uv.x,uv.y))
				if col>0 and row>0:
					_quad(s,(row-1)*(_steps+1)+col-1,_steps+1)
		s.generate_normals()
		cloth.append(s.commit_to_arrays())
		if i<2:
			s = SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			var path := PackedVector3Array()
			for j in 54:
				var v := .756*j/53.
				var d := .035*sin(8.*v)-.108*v
				var p := _point(i,state,d,v)
				if state==0:
					p.z += (.0025 if i==0 else -.0025)*sin(minf(1.,v*2.)*PI)
					p.y += smoothstep(.28,.59,v)*(.004+.005*i)
				else:
					p.y += .002
					p.x += .019*sin(v*8.)*v
				path.append(p)
			_tube(s,path,.00162)
			s.generate_normals()
			thread.append(s.commit_to_arrays())
		s = SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in coords.size():
			var uv := coords[j]
			var centre := _point(i,state,uv.x,uv.y)
			var r := .00072+(j%4)*.00034
			_bead(s,centre,r,j*35)
		s.generate_normals()
		dew.append(s.commit_to_arrays())
	_blend(cloth,_cloth[i],i)
	_blend(dew,_drop,i)
	if i<2:
		_blend(thread,_cord,i)


func _blend(poses: Array, mat: Material, i: int) -> void:
	var form := ArrayMesh.new()
	form.add_blend_shape("Lift")
	form.add_blend_shape("Rest")
	form.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes: Array[Array] = []
	for state in [1,2]:
		var frame: Array = poses[state]
		for slot in frame.size():
			if slot!=Mesh.ARRAY_VERTEX and slot!=Mesh.ARRAY_NORMAL:
				frame[slot] = null
		shapes.append(frame)
	form.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,poses[0],shapes)
	var part := _mesh(self,form,Vector3.ZERO,mat)
	part.custom_aabb = AABB(Vector3(-.25,0,-.23),Vector3(.46,.28,.46))
	part.set_meta("leaf",i)
	_parts.append(part)


func _bead(s: SurfaceTool, p: Vector3, r: float, start: int) -> void:
	for j in 5:
		var theta := PI*(.02+.96*j/4.)
		for k in 7:
			var phi := -TAU*k/6.
			var d := Vector3(sin(theta)*cos(phi),cos(theta),sin(theta)*sin(phi))
			s.add_vertex(p+r*d)
			if j>0 and k>0:
				_quad(s,start+(j-1)*7+k-1,7)


func _tube(s: SurfaceTool, path: PackedVector3Array, r: float, start := 0) -> void:
	var axis := Vector3.RIGHT
	for j in path.size():
		var tangent := (path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
		if absf(axis.dot(tangent))>.966:
			axis = Vector3.UP if absf(tangent.y)<.98 else Vector3.BACK
		var side := tangent.cross(axis).normalized()
		axis = side.cross(tangent).normalized()
		for k in 9:
			var phi := -TAU*k/8.
			var normal := axis*cos(phi)+side*sin(phi)
			s.add_vertex(path[j]+r*normal)
			if k>0 and j>0:
				_quad(s,start+(j-1)*9+k-1,9)


func _knot() -> void:
	for i in 2:
		var side := 1. if i==0 else -1.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var path := PackedVector3Array()
		for j in 47:
			var f := float(j)/46.
			var x := side*.032*pow(sin(PI*f),1.46)
			var z := .011*sin(f*TAU)+.29*x
			path.append(Vector3(x,.001+.005*sin(f*PI),z))
		_tube(st,path,.00155)
		path.clear()
		for j in 29:
			var f := float(j)/28.
			path.append(Vector3(side*.049*f,-.002*f+.002*sin(f*PI),side*.016*sin(f*4.1)))
		_tube(st,path,.00148,47*9)
		st.generate_normals()
		var loop := _mesh(self,st.commit(),Vector3(-.004,.102,0),_cord)
		_bows.append(loop)


func sample(_t: float, unwrap: float, still: bool) -> void:
	var u := clampf(unwrap,0.,1.)
	if still:
		u = 0. if u<.5 else 1.
	for i in 2:
		var pull := smoothstep(.03+.046*i,.257+.024*i,u)
		var loop := _bows[i]
		loop.visible = pull<.999
		loop.scale = Vector3(1.+.61*pull,1.-.87*pull,1.-.91*pull)
		loop.position.x = -.004+(.067 if i==0 else -.067)*pull
		loop.position.y = .102+.031*sin(PI*pull)
	for part in _parts:
		var i: int = part.get_meta("leaf")
		var range_uv: Vector2 = TIMING[i]
		var f := smoothstep(range_uv.x,range_uv.y,u)
		part.set_blend_shape_value(0,2.*f*(1.-f))
		part.set_blend_shape_value(1,f*f)


# Irregular turning along the flute bore. Each section gives x, height
# of centre, vertical radius and half-width in millimetres.
func _carve(rows: Array, side := 0.) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows.size():
		var row: Array = rows[j]
		var x: float = row[0]
		for k in 29:
			var phi := -TAU*k/28.
			var tool := 1.+.014*sin(phi*7.+x*.073)+.008*cos(phi*13.-x*.092)
			var y: float = row[1]+row[2]*cos(phi)*tool
			var z: float = row[3]*sin(phi)*tool
			if side!=0.:
				z += side*(20.5-.005*(x+2.)*(x+2.))
			st.set_color(Color.WHITE if side==0. else Color.BLACK)
			st.add_vertex(Vector3(x,maxf(-27.,y),z)*.001)
			if k>0 and j>0:
				_quad(st,(j-1)*29+k-1,29)
	st.generate_normals()
	_mesh(bird,st.commit(),Vector3.ZERO,_wood)


func _oval(p: Vector3, half: Vector3, mat: Material) -> MeshInstance3D:
	var form := SphereMesh.new()
	form.radius = 1.
	form.height = 2.
	form.radial_segments = 24
	form.rings = 12
	var oval := _mesh(bird,form,p,mat)
	oval.scale = half
	return oval


func _wire(points: PackedVector3Array, r: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st,points,r)
	st.generate_normals()
	_mesh(bird,st.commit(),Vector3.ZERO,mat)


func _songbird() -> void:
	_carve([[-58,12,.1,.1],[-57,13,7,9],[-54,14,12,13],
			[-49,15,17,16],[-42,15,20,18.4],[-37,14,21,18.5],
			[-32,11,22,18],[-27,6,23,18.3],[-23,2,24,19.5],[-20,-1,24,20.5],
			[-14,-4,24,21.2],[-8,-5,24,21.8],[0,-5,24,22.1],
			[8,-5,23,21.5],[15,-4,22,20.2],[21,-2,19.7,18.7],
			[28,1.6,16.4,16.2],[35,5,13.7,14.1],[42,8.5,10.8,12.6],
			[48,11,8.6,11.4],[55,13,7.1,10.6],[65,15.6,5.9,9.7],
			[68,16,5.3,9.1],[68.1,16,.04,.04]])
	var ink := _mat("35221b",.53)
	var ivory := _mat("ead4a6")
	var black := _mat("181414",.27)
	var teal := _mat("569d9d",.79)
	var terracotta := _mat("ac502f")
	var beak := CylinderMesh.new()
	beak.top_radius = .0007
	beak.bottom_radius = .0084
	beak.height = .016
	beak.radial_segments = 9
	var bill := _mesh(bird,beak,Vector3(-.061,.012,0),_mat("8b4625"))
	bill.rotation.z = PI*.54
	bill.scale.x = .74
	var path := PackedVector3Array()
	for side: float in [-1.,1.]:
		_carve([[-23,-2,.3,.2],[-21,-2,6,2.6],[-17,-2.5,10,4.3],
				[-12,-2,12.3,4.5],[-5,-1.4,13.,4.],[1,-.64,12.85,4.1],
				[8,.82,12.4,4.5],[15,2,11.4,5.3],[23,4,9.,5.9],
				[31,6,6.4,5.7],[39,8,3.7,4.6],[47,11,.8,1.8],[48,11,.1,.1]],side)
		var eye := Vector3(-.043,.018,.0178*side)
		_oval(eye,Vector3(.0053,.0053,.0014),ink)
		_oval(eye+Vector3(0,0,.00084*side),Vector3(.0045,.0045,.0012),ivory)
		_oval(eye+Vector3(-.00034,0,.00153*side),Vector3(.00354,.00352,.0015),black)
		_oval(eye+Vector3(-.0014,.00124,.00296*side),Vector3.ONE*.00068,ivory)
		_oval(eye+Vector3(.003,-.007,-.0005*side),Vector3(.0026,.0017,.0013),terracotta)
		path.clear()
		for j in 22:
			var f := j/21.
			path.append(Vector3(-.054-.012*f,.0119-.0008*f,.0081*(1.-f)*side))
		_wire(path,.00042,ink)
	# Windway at the tail, with a rectangular sound window just ahead.
	_oval(Vector3(.0682,.016,0),Vector3(.00042,.00152,.0059),black)
	var vent := BoxMesh.new()
	vent.size = Vector3(.0065,.0014,.0071)
	_mesh(bird,vent,Vector3(.048,.01952,0),ink).rotation.z = .034
	var edge := BoxMesh.new()
	edge.size = Vector3(.0012,.00084,.0071)
	_mesh(bird,edge,Vector3(.0445,.01968,0),ivory)
	# A faded braid loops round the neck, short mended ends on either side.
	path.clear()
	for i in 67:
		var a := TAU*i/66.
		path.append(Vector3(-.029+.006*cos(a),.009+.0196*cos(a),.0193*sin(a)))
	_wire(path,.0015,teal)
	for side: float in [-1.,1.]:
		path.clear()
		for i in 35:
			var f := float(i)/34.
			path.append(Vector3(-.027+.005*sin(f*5.2),.006-.025*f,.0195*side+.004*side*sin(PI*f)))
		_wire(path,.00109,teal)
		_oval(path[-1],Vector3(.0026,.0031,.0023),teal)
