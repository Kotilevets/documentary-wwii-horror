extends Node3D
const Hair := preload("res://src/rendering/hair84.gd")
## Table is at Y=0, the boy sits on the +Z side. Deterministic poses,
## including the grip on the folding sheet, for instant jumps and replay.
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Motion := preload("res://src/rendering/motion83.gd")
const Costume := preload("res://src/rendering/costume83.gd")
const Portrait := preload("res://src/rendering/portrait.gd")
const Map := preload("res://src/rendering/dugout_map.gd")
const FERRY := Map.CROSSING
const BOAT := Vector3(-0.056,0.0017,-0.044)
const WRIST := Vector3(-0.115,0.067,-0.111)
const AXIS := Vector3(-0.365,0.839,-0.404)
const Wrist108 := preload("res://src/rendering/cast_support108.gd")
const SKIN87 := Color(.324,.255,.209)
var _writer87 := preload("res://src/rendering/cast_hand87.gd").new()
var _reader87 := preload("res://src/rendering/cast_hand87.gd").new()
const FACE := """
shader_type spatial;
render_mode sss_mode_skin;
#include "res://src/rendering/shaders/portrait_detail.gdshaderinc"
uniform float jaw;
uniform float blink;
uniform float surprise;
uniform vec2 glance;
varying vec3 rest;
varying float gap;
#include "res://src/rendering/shaders/contact103.gdshaderinc"
varying float cover103;
void vertex(){
	rest=VERTEX;
	stage_lid100(VERTEX,UV,UV2,blink,glance,0.);
	vec3 blinkPose100=VERTEX;
	float brow=smoothstep(0.019,0.040,VERTEX.y)*(1.0-smoothstep(0.045,0.065,VERTEX.y));
	VERTEX.y+=brow*surprise*0.004*smoothstep(0.050,0.08,-VERTEX.z);
	float x=VERTEX.x/0.0327;
	gap=VERTEX.y+0.042+0.0011*x+0.00506*x*x;
	float lower=(1.0-smoothstep(-0.002,0.001,gap))*(1.0-smoothstep(0.023,0.061,abs(VERTEX.x)));
	float j=max(lower, 1.0-smoothstep(-0.098,-0.057,VERTEX.y))*smoothstep(0.012,0.10,-VERTEX.z);
	VERTEX.y-=jaw*0.010*j;
	VERTEX.z+=jaw*j*0.002;
	if(COLOR.b<.16){
		VERTEX=blinkPose100+dental_pose89(blinkPose100*1000.,COLOR.b,jaw,excursion90,NORMAL);
	}else{
		speaking_pose(VERTEX,NORMAL,blinkPose100*1000.,jaw,blink,glance);
	}
	cover103=COLOR.b>.20 && COLOR.b<.32 ? neck_contact103(VERTEX,collar_frame97,open_collar97) : 0.;
}
void fragment(){
	EMISSION=vec3(0.);
	vec3 p=rest*1000.0;
	float intensity=COLOR.r-COLOR.g;
	float freckles=fract(sin(dot(floor(1.2*p),vec3(21.31,31.96,88.27)))*412.17);
	float skin=0.352+intensity*0.30+freckles*0.032;
	float whisker=1.0-smoothstep(0.17,1.05,abs(gap/0.0028));
	float front=smoothstep(59.0,92.0,-p.z);
	float laugh=1.0-smoothstep(0.9,2.85,abs(abs(p.x)-30.0+(p.y+31.0)*0.51));
	float crease=exp(-0.0018*(p.y+35.0)*(p.y+35.0))*laugh;
	float wrinkles=sin(0.78*p.y-0.0009*p.x*p.x+0.23*cos(p.x*0.14));
	float high=smoothstep(48.0,56.0,p.y)*(1.0-smoothstep(60.0,77.0,p.y));
	skin-=front*(crease*0.035+0.073*high*smoothstep(0.38,1.0,wrinkles));
	skin*=1.0-0.96*front*whisker*(1.0-smoothstep(24.0,31.7,abs(p.x)))*smoothstep(0.0,0.21,jaw);
	skin-=0.021*exp(-0.007*(p.y-13.0)*(p.y-13.0))*exp(-0.003*(abs(p.x)-42.0)*(abs(p.x)-42.0));
	vec3 tone=vec3(1.0,0.865,0.71)*skin;
	ROUGHNESS=0.72;
	if(COLOR.b>0.66){
		vec2 uv=UV*1000.0-glance;
		float iris=length(uv);
		float ball=0.59-0.17*smoothstep(10.0,17.0,iris);
		ball=mix(0.025+0.102*smoothstep(2.3,3.8,iris)*(1.0-smoothstep(4.7,6.2,iris)),ball,smoothstep(6.3,6.85,iris));
		float glint=1.0-smoothstep(0.3,1.48,distance(uv,vec2(2.2,1.42)));
		tone=vec3(ball);
		EMISSION=vec3(glint*0.59);
		ROUGHNESS=0.25;
	}else if(COLOR.b>0.406){
		float grey=(1.0-smoothstep(18.0,65.0,abs(p.y)))*smoothstep(72.0,90.0,abs(p.x));
		tone=vec3(0.027+freckles*0.035+grey*0.095);
	}
	vec3 anchor87=rest*1000.;
	vec2 sight87=(VIEW * (mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))).xy;
	tone=portrait_tone(tone,rest*1000.,UV*1000.,COLOR.b,gap*1000.,jaw,blink,glance,EMISSION,sight87);
	if(COLOR.b>.65) EMISSION=corneal90(UV*1000.,glance,blink,COLOR.b,mat3(MODEL_MATRIX),mat3(INV_VIEW_MATRIX)*VIEW);
	float finish87=ROUGHNESS;
	float shine87=.19;
	surface87(anchor87.xy,smoothstep(47.,87.,-anchor87.z),COLOR.b,VERTEX,VIEW,NORMAL,finish87,shine87);
	head_finish91(anchor87,COLOR.b,step(.49,UV.x),vec3(-1.),VERTEX,tone,NORMAL,finish87,shine87);
	vec3 transport89=face_transport89(anchor87.xy,COLOR.b,smoothstep(47.,87.,-anchor87.z),complexion87.x,footprint89(VERTEX));
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(1.,.217,.093,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
	vec2 incoming102=face_light102(anchor87.xy,COLOR.b,smoothstep(47.,87.,-anchor87.z),
		complexion87.x,footprint89(VERTEX),blink,finish87,shine87);
	AO=incoming102.x*visibility103(cover103,VERTEX);
	AO_LIGHT_AFFECT=.32+.27*smoothstep(.0,.32,cover103);
	BACKLIGHT=vec3(.112,.029,.016)*incoming102.y;
	ROUGHNESS=finish87;
	SPECULAR=shine87;
	ALBEDO=max(tone,vec3(0.005));
}
"""
var _head := Node3D.new()
var _body := Node3D.new()
var _coat_rig102 := Skeleton3D.new()
var _writing := Node3D.new()
var _folding := Node3D.new()
var _face := ShaderMaterial.new()
var _upper: Array[Node3D] = []
var _lower: Array[Node3D] = []
var _materials := {}


func _ready() -> void:
	for part: Node3D in [_body,_head,_writing,_folding]:
		add_child(part)
	_head.name = "Commander"
	_body.name = "QuiltedCoat"
	_writing.name = "Pencil"
	_folding.name = "MapHand"
	_portrait()
	_coat()
	_hands()
	pose(0.0,0.0,false)


func mouth() -> Vector3:
	return _head.to_global(Vector3(0,-0.042,-0.114))


func tip() -> Vector3:
	return _writing.global_position


# Negative values are wool. Its grain uses object space, so it follows
# even the elbow and the cap when he bends over the map.
func _material(value: float) -> Material:
	if _materials.has(value):
		return _materials[value]
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.82
	var shade := absf(value)
	mat.albedo_color = Color(shade,shade,shade)
	if value<0:
		var cloth := Surfaces.material("canvas")
		if cloth:
			mat = cloth.duplicate()
			mat.uv1_world_triplanar = false
			mat.uv1_scale = Vector3.ONE*3.2
			mat.normal_scale = 0.31
			mat.albedo_color = Color(shade,shade,shade)
	elif value==0.61:
		mat.albedo_color = Color(0.604,0.541,0.489)
	elif value==0.79:
		mat.metallic = 0.69
		mat.roughness = 0.37
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[value] = mat
	return mat


func _part(parent: Node3D, mesh: Mesh, p: Vector3, grey: float) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = _material(grey)
	item.position = p
	parent.add_child(item)
	return item


func _oval(parent: Node3D, p: Vector3, radius: Vector3, shade: float) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 20
	sphere.rings = 10
	sphere.height = 2
	sphere.radius = 1
	var m := _part(parent,sphere,p,shade)
	m.scale = radius
	return m


func _pin(parent: Node3D, a: Vector3, b: Vector3, radius: float, grey: float, end := -1.0, segments := 10) -> MeshInstance3D:
	var rod := CylinderMesh.new()
	rod.radial_segments = segments
	rod.rings = 1
	rod.height = a.distance_to(b)
	rod.top_radius = end if end>=0 else radius
	rod.bottom_radius = radius
	var m := _part(parent,rod,(a+b)*0.5,grey)
	m.basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	return m


# Rounded, joined cross-sections. In the figures' profiles, rows give
# height, width radius, forward radius and offset in the direction of view.
func _loft(parent: Node3D, profile: Array, tone: float, wrinkle := 0.0, steps := 40) -> MeshInstance3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	if tone<0. and (parent==_body or parent in _upper or parent in _lower):
		var fine := GameState.graphics_quality()>0
		if Costume.sew(s,0,profile,Color.WHITE,wrinkle,steps,Transform3D.IDENTITY,fine,true)>0:
			s.generate_normals()
			var panel := _part(parent,s.commit(),Vector3.ZERO,tone)
			var canvas := panel.material_override.duplicate() as StandardMaterial3D
			canvas.vertex_color_use_as_albedo = true
			panel.material_override = canvas
			return panel
	for row in profile.size():
		var r: Array = profile[row]
		for i in steps:
			var a := TAU*i/steps
			var fold := wrinkle*(0.004*cos(a*13.0+row*0.63)+0.001*sin(a*43.0+row*1.11))
			s.add_vertex(Vector3(sin(a)*(r[1]+fold),r[0]+wrinkle*0.002*sin(4*a+row*0.5),
					r[3]+cos(a)*(r[2]+fold)))
			if row>0:
				var u := int((row-1)*steps+i)
				var v := int((row-1)*steps+(i+1)%steps)
				for j: int in [u,u+steps,v,v,u+steps,v+steps]:
					s.add_index(j)
	s.generate_normals()
	return _part(parent,s.commit(),Vector3.ZERO,tone)


func _portrait() -> void:
	var carving := Portrait.Carving.new()
	var mesh := carving.build(Shape.SECTIONS.Head,4,false,true)
	var face := _part(_head,mesh,Vector3.ZERO,0.61)
	_face.shader = Shader.new()
	_face.shader.code = FACE
	Portrait.bind_skin(_face, Portrait.Cast.NEIGHBOUR, "commander")
	Portrait.Cornea.track(_head,_face)
	_face.set_shader_parameter(Portrait.Acting.TRAVEL,7.8)
	face.material_override = _face
	Hair.new().stage(_head,Hair.Style.CROPPED,Color(.111,.089,.073),GameState.graphics_quality()>0)
	# Soft ushanka, turned-up cheek guards, seam and small stamped star.
	var cap := Node3D.new()
	_head.add_child(cap)
	cap.rotation = Vector3(0.065,0.046,-0.04)
	_loft(cap,[[0.059,0.095,0.109,0.006],[0.063,0.108,0.123,0.006],[0.104,0.112,0.129,0.008],
			[0.148,0.116,0.12,0.009],[0.162,0.092,0.095,0.006],[0.165,0.047,0.049,0],[0.163,0.001,0.001,0]],-0.44,0.78)
	_loft(cap,[[0.059,0.098,0.112,0.007],[0.065,0.115,0.133,0.008],[0.104,0.121,0.135,0.005],
			[0.129,0.126,0.135,0.005],[0.135,0.115,0.127,0.006],[0.134,0.109,0.119,0.003]],-0.33,1.36,80)
	for side: float in [-1,1]:
		_oval(cap,Vector3(side*0.111,0.102,0.005),Vector3(0.014,0.054,0.072),-0.39).rotation.x=0.15
		_pin(cap,Vector3(0.112*side,0.149,-0.01),Vector3(0.0,0.172,-0.04),0.004,-0.255)
	for i in 5:
		var a := TAU*i/5.0
		var p := Vector3(0,0.099,-0.133)
		_pin(cap,p,p+Vector3(sin(a),cos(a),0)*0.020,0.008,0.79,0.0003,5)
	_oval(cap,Vector3(0,0.099,-0.136),Vector3(0.007,0.007,0.002),0.56)


func _flap(parent: Node3D, p: Vector3, extent: Vector3, shade: float) -> MeshInstance3D:
	var piece := BoxMesh.new()
	piece.size = extent
	return _part(parent,piece,p,shade)


# The padded jacket uses the original triplanar canvas material. Build
# weights once for both the canvas and the continuous sling. The raised
# collar, buttons and separate neck mesh stay on the fixed chest.
func _skin_coat102(panel: MeshInstance3D) -> void:
	_coat_rig102.name = &"QuiltedSupport102"
	for bone: String in ["Chest","ShoulderL","ShoulderR"]:
		_coat_rig102.add_bone(bone)
	_body.add_child(_coat_rig102)
	_bind_quilt104(panel,panel.mesh.surface_get_arrays(0),false)
	_body.set_meta(&"_canvas103",true)
	Costume.Body.bind_jacket(_body,panel)


func _bind_quilt104(panel: MeshInstance3D, data: Array, sling: bool) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(points.size()*4)
	weights.resize(points.size()*4)
	for i in points.size():
		var p := points[i]
		var w := .73*smoothstep(.071,.213,absf(p.x))*smoothstep(.174,.306,p.y)
		w *= 1.-smoothstep(.343,.387,p.y)
		# The front strap crosses x=-.128 at y=.298, turning toward
		# the left sleeve. Keep its stitching close to the padding.
		var strap_x := -.128-.71*(p.y-.298)
		var strap := 1.-smoothstep(.019,.061,absf(p.x-strap_x))
		w *= 1.-.94*strap*smoothstep(.018,.092,p.z)
		# Local contact under the sewn strap and raised collar. These
		# weights travel with the cloth through both respiratory shapes.
		var collar := 1.-smoothstep(.095,.153,Vector2(p.x,p.z-.011).length())
		var contact := .24*collar*smoothstep(.31,.38,p.y)
		contact += .17*strap*smoothstep(.036,.103,p.z)*smoothstep(.201,.262,p.y)
		if not sling:
			tones[i] = tones[i].darkened(contact)
		bones[4*i+1] = 1 if p.x<0. else 2
		weights[4*i] = 1.-w
		weights[4*i+1] = w
	data[Mesh.ARRAY_COLOR] = tones
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	Costume.Body.Air.cut_command(panel,data)
	panel.skeleton = panel.get_path_to(_coat_rig102)
	panel.extra_cull_margin = .045


func _shoulder102(rest: Vector3, wrist: Vector3, reach: float) -> Vector3:
	var start := Costume.Body.socket(_body.transform,rest,wrist,reach,1.,_body)
	var delta := _body.transform.affine_inverse()*start-rest
	_coat_rig102.set_bone_pose_position(1 if rest.x<0. else 2,delta)
	return start


func _coat() -> void:
	# Loose belted winter jacket. Raised stitched channels run along the
	# front panels, leaving a heavier cloth placket for the buttons.
	var coat := _loft(_body,[[-0.24,0.231,0.142,-0.008],[-0.071,0.196,0.14,-0.011],[0.012,0.184,0.126,-0.006],
			[0.064,0.18,0.13,-0.004],[0.078,0.197,0.145,0],[0.172,0.203,0.159,0.007],
			[0.255,0.222,0.160,0.002],[0.301,0.23,0.146,-0.007],[0.332,0.232,0.133,-0.009],
			[0.359,0.219,0.118,-0.006],[0.38,0.144,0.095,0],[0.39,0.067,0.058,0.015]],-0.515,0.98,68)
	_skin_coat102(coat)
	_loft(_body,[[.34,.079,.083,.012],[.391,.065,.069,.018],[.429,.058,.061,.021],
			[.454,.054,.059,.022],[.482,.049,.054,.025]],.61)
	_loft(_body,[[0.322,0.101,0.097,0.02],[0.37,0.105,0.101,0.013],[0.415,0.108,0.101,0.008],
			[0.432,0.097,0.099,0.011],[0.437,0.07,0.065,0.016]],-0.296,0.72)
	for i in 3:
		_oval(_body,Vector3(0,0.35+i*0.024,0.019),Vector3(0.111,0.029,0.112),-0.36+0.024*i).rotation.z = (i-1)*0.09
	var buckle := Node3D.new()
	buckle.name = "Buckle104"
	_body.add_child(buckle)
	var belt := MeshInstance3D.new()
	belt.name = "Sling104"
	_body.add_child(belt)
	var leather := StandardMaterial3D.new()
	leather.vertex_color_use_as_albedo = true
	leather.roughness = .69
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	belt.material_override = leather
	var strap_data := preload("res://src/rendering/strap104.gd").cut(buckle)
	_bind_quilt104(belt,strap_data,true)
	_body.set_meta(&"_sling104",belt)
	for end: float in [-1,1]:
		_flap(buckle,Vector3(.021*end,.0,.005),Vector3(.004,.050,.005),.79)
		_flap(buckle,Vector3(.0,end*.023,.005),Vector3(.040,.004,.005),.79)
	_pin(buckle,Vector3(.0,-.021,.009),Vector3(.0,.004,.009),.0019,.79)
	for s: float in [-1,1]:
		var collar := _oval(_body,Vector3(s*0.084,0.336,0.108),Vector3(0.051,0.117,0.032),-0.447)
		collar.rotation = Vector3(-0.357,0.33*s,-0.61*s)
		_pin(_body,Vector3(0.014*s,0.25,0.17),Vector3(0.135*s,0.413,0.093),0.0045,-0.312)
		var pocket := _flap(_body,Vector3(0.114*s,0.161,0.131),Vector3(0.115,0.106,0.019),-0.489)
		pocket.rotation = Vector3(0.095,0.465*s,0.008*s)
		_flap(pocket,Vector3(0,0.033,0.011),Vector3(0.118,0.043,0.007),-0.415)
		_flap(pocket,Vector3(0,-0.02,0.010),Vector3(0.027,0.066,0.003),-0.461)
		_flap(pocket,Vector3(0,0.011,0.015),Vector3(0.117,0.003,0.002),0.218)
		_pin(pocket,Vector3(0,0.025,0.014),Vector3(0,0.025,0.019),0.0075,0.79)
		for edge: float in [-1,1]:
			_flap(pocket,Vector3(0.055*edge,0,0.010),Vector3(0.002,0.106,0.004),-0.388)
	for i in 3:
		_pin(_body,Vector3(0.009,0.117+0.066*i,0.158),Vector3(0.009,0.117+0.066*i,0.173),0.010,0.79)
	for i in 2:
		var upper := Node3D.new()
		var forearm := Node3D.new()
		_upper.append(upper)
		_lower.append(forearm)
		add_child(upper)
		add_child(forearm)
		_loft(upper,[[-0.072,0.014,0.016,0],[-0.058,0.046,0.046,0],[-0.019,0.081,0.075,0],
				[0.045,0.084,0.091,0],[0.12,0.081,0.081,0],[0.23,0.073,0.068,0],
				[0.246,0.076,0.074,0],[0.266,0.067,0.067,0],[0.29,0.074,0.071,0],
				[0.316,0.074,0.071,0],[0.35,0.059,0.061,0],[0.374,0.003,0.003,0]],-0.512,0.75)
		_loft(forearm,[[-0.058,0.024,0.023,0],[-0.041,0.06,0.051,0],[0.0,0.075,0.073,0],
				[0.034,0.073,0.071,0],[0.059,0.063,0.062,0],[0.077,0.071,0.066,0],
				[0.138,0.069,0.067,0],[0.158,0.061,0.061,0],[0.175,0.067,0.065,0],
				[0.233,0.053,0.054,0],[0.245,0.049,0.05,0],[0.249,0.03,0.034,0]],-0.518,0.81)
		_loft(forearm,[[.219,.052,.053,.0],[.226,.056,.056,.0],[.257,.051,.051,.0],
				[.266,.049,.048,.0],[.27,.045,.044,.0],[.27,.036,.031,.0],
				[.265,.032,.027,.0],[.259,.03,.025,.0]],-.372,.0,32)
		_loft(forearm,[[.248,.035,.032,0],[.263,.034,.029,0],[.274,.031,.026,0],
				[.282,.028,.024,0],[.292,.022,.018,0],[.299,.006,.005,0]],.61,.0,28)
		for y: float in [0.226,0.26]:
			_pin(forearm,Vector3(0,y,0),Vector3(0,y+0.003,0),0.056-(y-0.226)*0.172,-0.22, -1,24)


func _hands() -> void:
	var r := _writing
	_writer87.write()
	_writer87.place(r,SKIN87,GameState.graphics_quality()>0)
	_pin(r,Vector3.ZERO,AXIS*0.004,0.00042,0.074,0.0015,8)
	_pin(r,AXIS*0.004,AXIS*0.018,0.00145,0.84,0.0048,6)
	_pin(r,AXIS*0.018,AXIS*0.174,0.0048,0.308,-1,6)
	_pin(r,AXIS*0.162,AXIS*0.165,0.00491,0.77,-1,6)
	_pin(r,AXIS*0.174,AXIS*0.176,0.0048,0.17,-1,6)
	_reader87.map_grip()
	_reader87.place(_folding,SKIN87,GameState.graphics_quality()>0)


func _window(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))


func _wrist105(index: int, pencil: bool):
	var holder := _writing if index==0 else _folding
	var hand105 := _writer87 if index==0 else _reader87
	var axis := hand105.width105()
	if axis.is_zero_approx():
		axis = Vector3.RIGHT
	var grip105 := Costume.Bend.Fore.Grip.new(.28,holder.basis*axis,holder.basis.z,.33 if index==0 else .24)
	if pencil and index==0:
		grip105.rod(_writing.position,_writing.transform*(AXIS*.176),.006)
	return grip105


func _sleeve(index: int, shoulder: Vector3, wrist: Vector3) -> void:
	shoulder = _shoulder102(_body.transform.affine_inverse()*shoulder,wrist,.59)
	# Solve the two pivots first, then wrap one sleeve over the joint.
	var side := -1.0 if index==0 else 1.0
	var axis := (wrist-shoulder).normalized()
	var length := wrist.distance_to(shoulder)
	var along := (length*length+0.31*0.31-0.28*0.28)/(2.0*length)
	var height := sqrt(maxf(0,0.31*0.31-along*along))
	# The writing hand rests against the desk. Rotate around the
	# shoulder-wrist axis to clear its surface, preserving both lengths.
	var centre := shoulder + axis*along
	var down := Vector3.DOWN.slide(axis).normalized()
	var outward := axis.cross(down)*side
	var limit := clampf((centre.y-0.078)/maxf(0.0001,-height*down.y),-1.0,1.0)
	var turn := maxf(0.49,acos(limit))
	if index==1 and wrist.x<0.28:
		turn = lerpf(turn,-1.68,smoothstep(0.0,0.20,0.28-wrist.x))

	var elbow := centre + height*(cos(turn)*down + sin(turn)*outward)
	elbow.y = maxf(0.078,elbow.y)
	elbow = Costume.Bend.Tailor.clear_ribs(shoulder,elbow,wrist,_body.transform,.071,.007)
	for pair in [[_upper[index],shoulder,elbow,0.31],[_lower[index],elbow,wrist,0.28]]:
		var bone: Node3D = pair[0]
		var run: Vector3 = pair[2]-pair[1]
		var align := Basis(Quaternion(Vector3.UP,run.normalized()))
		align.y *= run.length()/float(pair[3])
		bone.transform = Transform3D(align,pair[1])
	Costume.Bend.follow(_upper[index],_lower[index],.31,.071,false,_body,.003,null,_wrist105(index,true))
	var fingers := _writer87 if index==0 else _reader87
	var holder := _writing if index==0 else _folding
	fingers.clear107(holder.transform,_body.transform,elbow,wrist,.067)


func _write(t: float) -> void:
	var gate := _window(t,7.04,9.12,12.53,14.07)
	var again := _window(t,23.58,24.82,26.17,27.55)
	var angle := TAU*smoothstep(10.15,11.48,t)
	var radius := Map.PEN_RADIUS*smoothstep(9.48,10.15,t)
	var target := FERRY+Vector3(cos(angle),0,sin(angle))*radius
	var lifting := _window(t,9.13,10.15,11.48,12.19)
	_writer87.spread(.37*(1.-maxf(lifting,again)),.31*(1.-maxf(lifting,again)))
	target.y += 0.017*(1.0-lifting)
	var settle := smoothstep(17.4,19.54,t)
	var rest := Vector3(-0.312,0.106,-0.221).lerp(Vector3(-0.212,0.060,-0.212),settle)
	# He stops writing to check what he heard. Hold the pencil still over
	# the paper, then draw it towards him as the boy describes the boat.
	var question := _window(t,14.7,15.7,16.3,17.34)
	var stop := _window(t,12.68,13.53,18.68,19.47)
	rest += Vector3(-.023,.038,.047)*question
	rest += Vector3(.004*sin(1.43*t),.003*cos(t*2.35),.004*sin(2.56*t))*(1.-stop)
	var point := rest.lerp(target,gate).lerp(BOAT,again)
	point.y += 0.11*(gate*(1.0-gate)+again*(1.0-again))
	var away := 1.0-gate-again
	# The pencil belongs to this transform. Let the moving wrist trail
	# the lift but never offset the tip while tracing either map mark.
	var tail108 := Wrist108.trail(gate,.51,1. if t<12.53 else -1.)
	tail108+=Wrist108.trail(again,.51,1. if t<26.17 else -1.)
	_writing.position = point+Vector3(.06,.018,.041)*tail108
	_writing.rotation = Vector3(0.03+0.11*away, -0.16+0.049*sin(1.37*t)*(1.-stop), 0.12*away-.17*question+.96*tail108)
	_sleeve(0,_body.transform * Vector3(-0.208,0.301,0.016),_writing.transform*WRIST)


func _open(t: float) -> void:
	var turn := smoothstep(4.0,7.2,t)
	var cross := _window(t,2.61,4.0,7.2,8.49)
	_reader87.spread(.46*(1.-cross),1.-cross)
	var rest := Vector3(0.318+0.013*sin(t*1.1),0.002,-0.165)
	var grip := Map.grip(t)
	var reach108 := Wrist108.trail(cross,.36,1. if t<7.2 else -1.)
	_folding.position = rest.lerp(grip,cross+.49*reach108)+Vector3.UP*0.44*cross*(1.0-cross)
	_folding.rotation = Vector3(0.24,-0.15+cross*(0.12-0.41*(1.0-turn)),0.30*sin(PI*turn)+.88*reach108)
	_sleeve(1,_body.transform*Vector3(0.21,0.301,0.015),_folding.transform*Vector3(0.026,0.032,-0.135))


func pose(t: float, speech: float, still: bool) -> void:
	if still:
		t = 10.86
		speech = 0.0
	var fold := _window(t,2.66,4.25,5.0,7.22)
	var crossing := _window(t,6.71,9.10,12.15,14.3)
	var boat := _window(t,22.5,24.55,26.04,27.56)
	var study := _window(t,2.55,3.65,12.45,13.62)+_window(t,21.85,23.25,26.45,27.50)
	var question := _window(t,14.49,15.35,17.68,18.45)
	var surprised := _window(t,13.54,13.96,15.26,16.0)
	var nod := _window(t,27.72,28.07,28.12,28.52)+0.44*_window(t,28.52,28.82,28.87,29.28)
	var listen := _window(t,18.31,18.83,21.25,21.84)
	var inhale := Costume.Body.Air.breathe(_body,t,.67,.22,speech,false,still,Costume.Body.Air.COMMAND,.78*surprised)
	# After looking up from the paper he rebalances before asking again.
	var recoil := _window(t,13.43,13.92,14.01,14.57)
	var lean := 0.055+0.17*study+0.096*boat+0.044*question+.058*listen
	_body.position = Vector3(0.054-0.042*fold-0.032*crossing,0.016+0.004*inhale,-0.682)
	_body.rotation = Vector3(lean+.005*inhale-.037*recoil,-0.37*fold+0.017*sin(0.82*t),0.053*crossing-.032*listen)
	_head.position = _body.transform*Vector3(0,0.533+0.012*surprised,0.035)
	_head.position.z += 0.034*study+0.014*question
	_head.position.y -= 0.036*study+0.011*nod
	var pitch := 0.017+0.66*study-0.075*surprised+0.146*nod+0.011*inhale+.042*listen
	var yaw := -0.034-0.125*fold-0.172*crossing-0.151*boat+0.016*sin(1.93*t)
	var roll := 0.012*sin(1.24*t)-0.074*question-0.046*crossing+.037*listen
	_head.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)*Basis(Vector3.UP,PI)
	_head.scale = Vector3(0.925,0.994,0.967)
	var blink := 0.0
	for cue: float in [1.92,3.05,6.72,9.21,12.91,15.64,18.56,22.19,26.76,28.21,31.37]:
		blink = maxf(blink,Motion.Blink.pulse(t-cue+.012,cue+2.81))
	_face.set_shader_parameter(&"jaw",clampf(speech,0.0,1.0))
	Portrait.Acting.react(self,_face,t,speech,-.06,.38+.32*question,2.81,&"jaw")
	Hair.move_locks(_head,t,still)
	preload("res://src/rendering/throat97.gd").bind_pose(_face,_head,_body,Vector3(.0,.404,.015),.06,.062,.058)
	_face.set_shader_parameter(&"blink",blink)
	Portrait.Acting.Mood.accent(_face,t,surprised+0.33*question,&"surprise")
	# Eyes move to the sheet before the chin drops. The pupil follows
	# the pencil round the same circle the player sees drawn on the map.
	var scan := _window(t,2.32,2.53,12.38,12.59)+_window(t,21.61,21.81,26.31,26.48)
	var pupil := Vector2(fold*1.63-.52*question,-scan*2.48+.16*inhale)
	pupil += Motion.fixation(t,.78)*(.76-.68*scan)
	var trace := TAU*smoothstep(10.15,11.48,t+.056)
	pupil += Vector2(-.61*cos(trace),.51*sin(trace))*_window(t,9.6,10.15,11.48,12.14)
	pupil += Vector2(.59,-.06)*_window(t,19.49,19.57,20.09,20.17)
	_face.set_shader_parameter(&"glance",pupil)
	_write(t)
	_open(t)
	_writer87.Touch.pair(_writer87,_writing.transform,_reader87,_folding.transform)
