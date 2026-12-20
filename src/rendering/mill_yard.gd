extends Node3D
## A small clearing beyond the north gate. Yard coordinates are local so the
## same board ends, tracks and return trail appear after a checkpoint load.
const Hamlet := preload("res://src/rendering/hamlet.gd")
const Trees := preload("res://src/rendering/treeline.gd")
const Wood := preload("res://src/rendering/woodland.gd")
const Yard := preload("res://src/rendering/yard.gd")
const Wear := preload("res://src/rendering/road_wear.gd")
const Study := preload("res://src/rendering/study_props.gd")
const SOIL := """
shader_type spatial;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
varying vec2 p;
void vertex() {
	p = VERTEX.xz;
	// Bank the road into forested slopes outside the walkable yard.
	float bank = smoothstep(13.0,33.0,abs(p.y));
	VERTEX.y += bank * (3.4 + sin(p.x*0.49+p.y*0.14) + 1.4*cos(p.x*0.17));
}
void fragment() {
	vec3 broad = texture(field,p*0.0071).rgb;
	vec3 grain = texture(field,p*0.037+vec2(0.13,0.44)).rgb;
	vec3 grit = texture(field,p*0.216).rgb;
	float dirt_a = texture(dirt,p*0.36).r;
	float dirt_b = texture(dirt,p.yx*0.22+vec2(0.1,0.38)).r;
	float size_m = length(fwidth(p));
	float aa = min(size_m,0.11);
	float z = p.y - sin(p.x*0.42)*0.07 - (grain.b-0.5)*0.082;
	// The same 1.644 m gauge as the actual lorry. The second track
	// diverges from the first, with intermittent ridges of thrown clay.
	float rut = abs(z) - 0.822;
	float d = min(abs(rut),abs(abs(z+0.29+sin(p.x*0.52)*0.20)-0.722)+0.051);
	d += 0.041*(grit.r-0.5);
	float groove = 1.0-smoothstep(0.054-aa,0.152+aa,d);
	float rim = 1.0-smoothstep(0.0,0.061+aa,abs(d-0.174));
	float road = 1.0-smoothstep(1.37,2.38,abs(z)+broad.r*0.52);
	float foot = (1.0-smoothstep(0.62,1.53,abs(p.x+sin(p.y*0.687)*0.38)+grain.g*0.3))*step(2.0,p.y);
	float mud = mix(dirt_a,dirt_b,0.40*broad.r)*(0.66+0.53*broad.r+0.23*grit.b);
	mud *= (0.58+0.34*road+0.40*foot)*(1.0-0.58*groove+0.25*rim);
	float shoulder = 1.0-smoothstep(0.04,1.4,abs(abs(z)-2.85));
	float sawdust = smoothstep(0.62,0.88,0.39*broad.g+0.29*grain.g+0.32*grit.g);
	mud += shoulder*(0.012+0.21*sawdust);
	float hollow = 0.46*broad.b+0.34*grain.r+0.20*grit.r+0.31*groove;
	// Water collects at the foot of the loading bench, away from the crown.
	hollow += 0.23*(1.0-smoothstep(0.16,1.3,length((p-vec2(1.48,1.73))*vec2(0.56,1.51))));
	float wet = smoothstep(0.685-aa,0.793+aa,hollow)*road;
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	vec2 slope = texture(relief,p*0.36).rg-0.5;
	slope.y += sign(z*rut)*0.16*(4.0*groove*(1.0-groove)-rim);
	slope = mix(slope,(grit.gb-0.5)*0.019,wet);
	vec3 ray = reflect(-eye,normalize(vec3(slope.x,1.0,slope.y)));
	float t = (p.y+2.01)/max(0.001,-ray.z);
	float sky = smoothstep(0.03,0.7,ray.y*t-4.1);
	float eave = smoothstep(8.7,9.2,abs(p.x+t*ray.x-1.0));
	float silver = 0.067 + 0.23*max(sky,eave)*(1.0-abs(eye.y));
	ALBEDO = vec3(mix(mud,silver,wet));
	ROUGHNESS = mix(0.96-0.33*groove,0.24,wet);
	SPECULAR = mix(0.18,0.67,wet);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.0,-slope.y));
}
"""
const TIMBER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void fragment() {
	float tone = COLOR.r;
	float detail = texture(grain,UV*0.68).g;
	if (UV2.y < 0.5) {
		float skin = texture(bark,UV).r;
		tone *= clamp(0.20+skin*7.9,0.32,2.1);
	} else {
		// Local cambium boundary, pith displaced slightly off the axis.
		vec2 q = UV+vec2(0.059,0.043)*sin(UV2.x*9.0);
		float r = length(q);
		float phase = r*mix(14.0,22.0,UV2.x) + 0.21*detail + 0.21*sin(q.x*13.0+UV2.x);
		float rings = smoothstep(0.61,0.97,fract(phase))*(1.0-smoothstep(0.22,0.87,fwidth(phase)));
		tone *= mix(1.0,0.57,rings)*(0.82+0.31*detail);
		tone *= 1.0-0.80*smoothstep(0.885,0.923,length(UV)+detail*0.033);
		tone *= mix(0.56,1.0,smoothstep(0.0,0.113,r));
		// Seasoning splits radiate from the edge and die out in the wood.
		for(int j=0;j<3;j++){
			float k = fract(UV2.x*9.85+float(j)*0.396);
			float a = 6.283185*k+0.023*sin(r*21.0+k*37.0);
			vec2 d = vec2(cos(a),sin(a));
			float side = abs(dot(q,vec2(d.y,-d.x)));
			float span = smoothstep(0.20+0.51*k,0.93,dot(q,d));
			float width = max(fwidth(side),0.0025);
			tone *= 1.0-0.94*span*(1.0-smoothstep(0.0,width+0.017*span,side))*min(1.0,0.034/width);
		}
	}
	ALBEDO = vec3(tone);
	ROUGHNESS = 0.87;
	EMISSION = ALBEDO*0.072;
}
"""


func _ready() -> void:
	_ground()
	_woods()
	var mill := Joiner.new()
	mill._place(self,"MillTimber",Vector3.ZERO,58,mill.stacks)
	mill._place(self,"MillHurdles",Vector3.ZERO,57,mill.rails)
	mill._place(self,"MillChips",Vector3.ZERO,37,mill.litter)
	var logs := get_node("MillTimber") as MeshInstance3D
	logs.material_override = _shader(TIMBER, {&"bark":Wood.BARK,&"grain":Wear.noise_tile()})
	logs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	get_node("MillHurdles").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# These props are beyond the traversable area. Do not give them a
	# collider, even on a load with the alternate scenery enabled.
	Yard.place(self,"cart",Vector3(-10.56,0,-3.15),-0.29,false)
	for x in [-12.9,12.41]:
		for i in 3:
			Yard.place(self,"fence",Vector3(x,0,-5.7-i*2.72),PI/2+0.04*sin(i),false)
	for side in [-1,1]:
		Study.contact(self,"Skids%d"%side,Vector3(side*5.96,0,3.54),Vector2(4.41,1.54))


func _shader(code: String, maps: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	for key in maps:
		mat.set_shader_parameter(key,maps[key])
	return mat


func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(108,96)
	plane.subdivide_width = 92
	plane.subdivide_depth = 78
	plane.material = _shader(SOIL,{
		&"dirt":preload("res://assets/textures/pbr/road/albedo.png"),
		&"relief":preload("res://assets/textures/pbr/road/normal.png"),
		&"field":Wear.noise_tile(),
	})
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = plane
	floor_mesh.name = "SkidRoad"
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)
	var ground := StaticBody3D.new()
	ground.name = "MillGround"
	ground.collision_layer = 1
	ground.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = Vector3(80,0.2,26)
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position.y = -0.10
	ground.add_child(collider)
	add_child(ground)


func _woods() -> void:
	# Continue the trees of Act III, leaving a gap for the sawyer's road.
	var stand := Trees.new()
	if Trees._forms.is_empty():
		for i in Trees.FORMS:
			Trees._forms.append(stand._tree(i))
	stand._root = Node3D.new()
	stand._root.name = "FirWood"
	stand._rng.seed = 82749
	add_child(stand._root)
	for s in [-1,1]:
		stand._strip(Vector2(-32,12.35*s),Vector2(32,12.35*s),Vector2(0,s))
		stand._strip(Vector2(15*s,-11),Vector2(15*s,-4.7),Vector2(s,0))
		stand._strip(Vector2(11*s,4.1),Vector2(11*s,13.2),Vector2(s,0))
		stand._strip(Vector2(32*s,-7),Vector2(32*s,7),Vector2(s,0))
	# Individual pines with flared roots growing down into the duff.
	var feet: Array[Transform3D] = []
	for p: Vector2 in [Vector2(6.31,9.04),Vector2(-6.48,8.57),
			Vector2(7.43,11.44),Vector2(-7.21,11.45),Vector2(-4.33,12.83),
			Vector2(3.21,12.63),Vector2(11.45,-4.57),Vector2(-9.13,-6.47),
			Vector2(9.86,5.83),Vector2(-9.25,4.63)]:
		var turn := Basis(Vector3.UP,p.x*7.31)
		var base := Vector3(p.x,-0.01,p.y)
		var pine := MeshInstance3D.new()
		var i := feet.size()%3
		pine.mesh = Trees._forms[i]
		var radius := pine.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0].x as float
		pine.transform = Transform3D(turn.scaled(Vector3(1.22,0.94,1.22)), base)
		pine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stand._root.add_child(pine)
		var scale_x := 1.22*radius/Wood.RADIUS
		feet.append(Transform3D(turn.scaled(Vector3(scale_x,1,scale_x)),base))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	var mat := ShaderMaterial.new()
	mat.shader = Wood.FINISH
	mat.set_shader_parameter(&"bark", Wood.BARK)
	batch.mesh = Wood.Underwood.new().make(2,mat)
	batch.instance_count = feet.size()
	for i in feet.size():
		batch.set_instance_transform(i,feet[i])
		batch.set_instance_custom_data(i,Color(1.0,feet[i].basis.x.length()*Wood.RADIUS,0))
	var roots := MultiMeshInstance3D.new()
	roots.multimesh = batch
	roots.name = "Buttresses"
	stand._root.add_child(roots)


class Joiner extends Hamlet:
	const SIDES := 16
	var rng := RandomNumberGenerator.new()


	func stacks() -> void:
		rng.seed = 67228
		# Two low triangular decks on the short skids at the lip of the
		# lookout and two longer ones in the trees beyond the player.
		for s in [-1,1]:
			_stack(Vector3(5.96*s,0,3.54),PI*0.5*s,3.65,0.187,3)
			_stack(Vector3(6.91*s,0,6.42),PI*0.5*s,2.38,0.222,6)
		_stack(Vector3(11.45,0,-8.12),0.07,5.51,0.214,4)
		_stack(Vector3(-10.31,0,-9.41),0.17,4.81,0.164,5)
		_stack(Vector3(12.49,0,4.4),-0.98,3.22,0.212,4)
		_stem(Vector3(2.88,0.294,3.25),Basis(Vector3.RIGHT,-PI/2),0.61,0.277)


	func _stack(p: Vector3, yaw: float, length: float, radius: float, rows: int) -> void:
		var rot := Basis(Vector3.UP,yaw)
		for j in rows:
			var width := rows-j
			for i in width:
				var pos := p+rot*Vector3((i*2.0-width+1)*radius,
						0.095+radius*(1+j*1.72),rng.randf_range(-0.087,0.087))
				var r := radius*rng.randf_range(0.985,1.015)
				_stem(pos,rot*Basis(Vector3.BACK,rng.randf()*TAU),
						length+rng.randf_range(-0.21,0.16),r)


	func _v(p: Vector3, n: Vector3, uv: Vector2) -> void:
		_surface.set_normal(n)
		_surface.set_uv(uv)
		_surface.add_vertex(p)


	func _stem(centre: Vector3, axis: Basis, length: float, radius: float) -> void:
		var a := centre-axis.z*(length*0.5)
		var b := centre+axis.z*(length*0.5)
		var seed_value := rng.randf()
		var base := rng.randf_range(0.057,0.097)
		var bark := Color(base,base,base)
		var end := Color.WHITE*rng.randf_range(0.244,0.429)
		end.a = 1.0
		for i in SIDES:
			var u := float(i)/SIDES
			var w := float(i+1)/SIDES
			var v := Vector2.from_angle(TAU*u)
			var q := Vector2.from_angle(TAU*w)
			var r := axis*Vector3(v.x,v.y,0)
			var s := axis*Vector3(q.x,q.y,0)
			var dr := radius*(1.0+0.018*cos(TAU*u*5.0+seed_value*11.0))
			var ds := radius*(1.0+0.018*cos(TAU*w*5.0+seed_value*11.0))
			var ar := a+r*dr
			var az := a+s*ds
			var br := b+r*dr*0.981
			var bz := b+s*ds*0.981
			var t := Vector2(seed_value,0.0)
			var off := Vector2(seed_value,seed_value*2.4)
			var l := length*0.54
			_surface.set_color(bark)
			_surface.set_uv2(t)
			_v(ar,r,off+Vector2(u,0))
			_v(br,r,off+Vector2(u,l))
			_v(az,s,off+Vector2(w,0))
			_v(az,s,off+Vector2(w,0))
			_v(br,r,off+Vector2(u,l))
			_v(bz,s,off+Vector2(w,l))
			_surface.set_color(end)
			_surface.set_uv2(t+Vector2.DOWN)
			_v(a,-axis.z,Vector2.ZERO)
			_v(ar,-axis.z,v)
			_v(az,-axis.z,q)
			_v(b,axis.z,Vector2.ZERO)
			_v(bz,axis.z,q)
			_v(br,axis.z,v)


	func _bar(a: Vector3,b: Vector3,w: float,grey: float) -> void:
		_board((a+b)*0.5,Vector3(w,a.distance_to(b),w),grey,Basis(Quaternion(Vector3.UP,a.direction_to(b))))


	func rails() -> void:
		rng.seed = 20654
		for s in [-1,1]:
			_skids(Vector3(5.96*s,0,3.54),s*PI/2,3.65,1.12)
			_skids(Vector3(6.91*s,0,6.42),s*PI/2,2.38,2.65)
			# Slatted hurdle, below the sight line of a crouched observer.
			var turn := Basis(Vector3.UP,-s*0.08)
			var at := Vector3(2.63*s,0,3.74)
			for i in 3:
				var slat := at+turn*Vector3(s*rng.randf_range(-0.09,0.09),0.12+0.146*i,0.0)
				var lean := turn*Basis(Vector3.BACK,s*0.013*(i-1))
				var span := 2.42+rng.randf_range(-0.1,0.12)
				_board(slat,Vector3(span,0.133,0.038),0.063+0.016*i,lean)
				for k in 6:
					var scratch := lean*Vector3((k-2.5)*0.35,rng.randf_range(-0.046,0.046),0.02)
					_board(slat+scratch,Vector3(rng.randf_range(0.13,0.42),0.003,0.002),0.042,lean)
			for end in [-1,1]:
				var foot := at+turn*Vector3(0.97*end,0.0,0.071)
				_board(foot+Vector3.UP*0.28,Vector3(0.084,0.59,0.089),TIMBER,turn)
				for j in 3:
					_board(foot+turn*Vector3(0,0.12+0.146*j,0.048),Vector3(0.015,0.015,0.008),IRON,turn)
			# Split planks drying under the canopy along the walk back.
			for i in 4:
				var p := Vector3(s*(2.27+i*1.88),0,11.86+sin(2.84*i)*0.29)
				_board(p+Vector3.UP*0.49,Vector3(0.11,1.08,0.13),0.07,turn)
				if i<3:
					var q := Vector3(s*(2.27+(i+1)*1.88),0,11.86+sin(2.84*(i+1))*0.29)
					for h: float in [0.28,0.74]:
						_bar(p+Vector3.UP*h,q+Vector3.UP*h,0.092,0.097)
		_skids(Vector3(11.45,0,-8.12),0.07,5.51,1.71)
		_skids(Vector3(-10.31,0,-9.41),0.17,4.81,1.64)
		_skids(Vector3(12.49,0,4.4),-0.98,3.22,1.69)
		_line_poles()
		_block_tools()


	func _block_tools() -> void:
		# A well-used hewing axe rests edge down in the block. The sprung
		# handle has an oval cross section and a flared knob at the end.
		var eye := Vector3(2.83,0.731,3.245)
		var rot := Basis(Vector3.BACK,-0.23)
		var path := PackedVector2Array([Vector2(0.07,0.0),Vector2(-0.073,0.0),
				Vector2(-0.31,0.015),Vector2(-0.56,-0.033),Vector2(-0.67,-0.024),
				Vector2(-0.76,0.01)])
		var depth := [0.019,0.019,0.015,0.017,0.018,0.026]
		for i in path.size()-1:
			var a := eye+rot*Vector3(path[i].x,path[i].y,0)
			var b := eye+rot*Vector3(path[i+1].x,path[i+1].y,0)
			var r := Basis(Quaternion(Vector3.RIGHT,b.direction_to(a)))
			for j in 10:
				var p := Vector2.from_angle(j*TAU/10.0)
				var q := Vector2.from_angle((j+1)*TAU/10.0)
				var u := r*Vector3(0,p.x,p.y*0.78)
				var v := r*Vector3(0,q.x,q.y*0.78)
				_quad(a+u*depth[i],a+v*depth[i],b+v*depth[i+1],b+u*depth[i+1],0.172)
				if i==path.size()-2:
					_triangle(b,b+u*depth[i+1],b+v*depth[i+1],EDGE)
		_board(eye+rot.y*0.03,Vector3(0.074,0.126,0.061),IRON,rot)
		var left := eye+rot*Vector3(-0.037,-0.032,0)
		var right := eye+rot*Vector3(0.037,-0.032,0)
		var edge := eye+rot*Vector3(0.019,-0.165,0)
		for s in [-1,1]:
			var top : Vector3 = rot.z*(s*0.03)
			var bevel : Vector3 = rot.z*(s*0.005)+rot.y*0.022+edge
			_quad(left+top,right+top,bevel+rot.x*0.079,bevel-rot.x*0.089,0.064)
			_quad(bevel-rot.x*0.089,bevel+rot.x*0.079,edge+rot.x*0.083,edge-rot.x*0.094,0.251)
			var corner := left if s==-1 else right
			var tip := bevel+rot.x*(0.079 if s==1 else -0.089)
			_quad(corner+top,corner-top,tip-top*0.33,tip,IRON)
		for i in 12:
			var turn := Basis(Vector3.UP,rng.randf_range(-0.71,0.86))
			var p := Vector3(2.84+rng.randf_range(-0.11,0.21),0.600,3.24+rng.randf_range(-0.12,0.141))
			_board(p,Vector3(rng.randf_range(0.032,0.115),0.003,0.003),0.106,turn)


	func _skids(p: Vector3,yaw: float,span: float,width: float) -> void:
		var rot := Basis(Vector3.UP,yaw)
		for end in [-1,1]:
			var foot: Vector3 = p+rot.z*(span*0.33*end)
			_board(foot+Vector3.UP*0.046,Vector3(width+0.26,0.097,0.14),0.114,rot)
			for side in [-1,1]:
				_board(foot+rot*Vector3((width*0.5+0.047)*side,0.22,0),
						Vector3(0.081,0.51,0.114),0.069,rot)


	func _line_poles() -> void:
		var last := Vector3.ZERO
		for x: float in [-24.9,-12.1,12.1,23.2]:
			var at := Vector3(x,7.44+0.26*sin(x),-2.61)
			_board(Vector3(x,at.y*0.5,-2.61),Vector3(0.169,at.y,0.169),0.044)
			_board(at-Vector3.UP*0.27,Vector3(0.09,0.13,1.83),0.067)
			for side in [-1,1]:
				var off := Vector3(0,-0.05,side*0.67)
				_bar(at+off-Vector3.UP*0.21,at+off,0.041,IRON)
				for k in 2:
					_board(at+off-Vector3.UP*0.067*k,Vector3(0.138,0.047,0.138),0.344)
				if last==Vector3.ZERO:
					continue
				var prev := last+off
				for i in range(1,17):
					var t := i/16.0
					var next := last.lerp(at,t)+off-Vector3.UP*t*(1.0-t)*(x-last.x)*0.14
					_bar(prev,next,0.012,CHAR)
					prev = next
			last = at


	func litter() -> void:
		rng.seed = 273
		for i in 1040:
			var x := rng.randf_range(-8,8)
			var z := rng.randf_range(2.85,4.57) if i<720 else rng.randf_range(-3.6,-1.7)
			if absf(x)<1.9 and rng.randf()<0.76:
				continue
			var length := rng.randf_range(0.016,0.13)
			var p := Vector3(x,rng.randf_range(0.002,0.009),z)
			var rot := Basis(Vector3.UP,TAU*rng.randf())
			_triangle(p-rot.x*length*0.42,p+rot.z*length*0.27,
					p+rot.x*length*0.5,rng.randf_range(0.135,0.43))
		# Brush along the peep hole and on the forest side of the skids.
		for i in 482:
			var x := rng.randf_range(1.21,9.3)*(1 if i%2==0 else -1)
			var z := rng.randf_range(3.76,4.39) if i<184 else rng.randf_range(8.35,13.2)
			if absf(x)<5.91 and z>4.5 and z<11.38:
				continue
			var root := Vector3(x,0,z)
			for j in 10:
				var blade := Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
				var a := root+blade*0.037
				var d := blade.cross(Vector3.UP)*rng.randf_range(0.007,0.023)
				var b := a+blade*rng.randf_range(0.06,0.18)+Vector3.UP*rng.randf_range(0.05,0.34)
				_triangle(a-d,b,a+d,rng.randf_range(0.057,0.18))
