extends Node3D
## A small breakfast on a folded towel. Both parts of the loaf are cut
## from a single profile. The torn faces agree until the boy pulls them apart.
const Hand := preload("res://src/player/hand_rig.gd")
const Props := preload("res://src/rendering/study_props.gd")
const DISH := Vector3(-.11,.004,.19)
const SLICE := Vector3(.14,.004,.23)
const GIFT := Vector3(.1,.001,-.05)
const DEEP := .028
const LINEN := """
shader_type spatial;
varying vec2 cloth;
void vertex() { cloth=VERTEX.xz; }
void fragment() {
	vec2 dist=vec2(.274,.166)-abs(cloth);
	float h=min(dist.x,dist.y);
	float hem=1.-smoothstep(.004,.006,h);
	float seam=(1.-smoothstep(.00035,.00068,abs(h-.004)))*step(.1,sin((cloth.x+cloth.y)*1440.));
	float stripe=1.-smoothstep(.0012,.0016,abs(dist.x-.021));
	stripe+=1.-smoothstep(.0004,.0008,abs(abs(dist.x-.021)-.004));
	vec2 thread=sin(cloth*5170.);
	float weave=.039*thread.x*thread.y+.016*thread.y;
	float decay=.023*sin(cloth.x*72.+cloth.y*12.)+.018*cos(cloth.y*169.);
	ALBEDO=vec3(.39+.07*hem-.17*seam-.25*stripe+weave+decay);
	ROUGHNESS=.94;
}
"""
const VAPOUR := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
uniform float time;
void fragment(){
	float x=UV.x-.5+.13*sin(8.*UV.y+time)+.055*cos(UV.y*14.-time*1.6);
	float tail=sin(3.141593*UV.y);
	ALPHA=.094*tail*tail*exp(-x*x*54.);
	ALBEDO=vec3(.91,.90,.86);
}"""
const RYE := """
shader_type spatial;
varying vec3 grain;
void vertex(){grain=VERTEX;}
float hash(vec3 p){
	p=fract(p*.1031);
	p+=dot(p,p.zyx+31.32);
	return fract((p.x+p.y)*p.z);
}
void fragment(){
	float pores=0.;
	for(int i=0;i<2;++i){
		vec3 p=grain*(i==0?vec3(152.,206.,181.):vec3(319.,481.,388.));
		vec3 cell=floor(p);
		float a=hash(cell);
		vec3 c=vec3(hash(cell+1.),hash(cell+7.),hash(cell+5.))*.45+.275;
		float dist=distance(fract(p),c);
		float r=a*a*.23+.065;
		pores+=smoothstep(.34,.99,a)*(.76*(1.-smoothstep(r*.65,r,dist))-.2*(1.-smoothstep(r,r+.1,dist)));
	}
	float crackle=hash(floor(grain*1280.));
	ALBEDO=COLOR.rgb*(.81+.38*crackle-clamp(pores,-.24,.75));
	ROUGHNESS=.90;
}
"""
var _rng := RandomNumberGenerator.new()
var _gift := Node3D.new()
var _mine := Node3D.new()
var _right := Hand.new()
var _left := Hand.new()
var _arms := Node3D.new()
var _mirror := Node3D.new()
var _steam := Node3D.new()
var _fog := ShaderMaterial.new()
var _crumbs := Node3D.new()


func build(quality: int) -> void:
	_rng.seed = 1524
	for n: Node3D in [_gift,_mine,_arms,_crumbs]:
		add_child(n)
	_arms.add_child(_mirror)
	_mirror.scale.x = -1.
	_right.mount(_arms)
	_left.mount(_mirror,_right)
	for h: Hand in [_left,_right]:
		h.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		h.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_towel()
	_breakfast(quality)
	_bread(quality)
	sample(0.,0.,false)


func bowl() -> Vector3:
	return to_global(DISH+Vector3.UP*.054)


func bread() -> Vector3:
	return _gift.to_global(Vector3.UP*.016)


func _mesh(parent: Node3D, form: Mesh, p: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.mesh = form
	part.material_override = mat
	part.position = p
	return part


func _shader(code: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	return mat


func _material(value: float, rough := .85, metal := 0.) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(value,value,value)
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _index(s: SurfaceTool, start: int, width: int, reverse := false) -> void:
	var a := start+width if reverse else start+1
	var b := start+1 if reverse else start+width
	for i: int in [start,a,b,a,start+width+1,b]:
		s.add_index(i)


func _towel() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in 43:
		for x in 69:
			var u := x/68.-.5
			var v := z/42.-.5
			var fold := smoothstep(.29,.50,maxf(absf(u),absf(v)))
			var y := .003+.0023*fold*sin(u*25.+v)*sin(v*34.)+.002*fold
			s.add_vertex(Vector3(.548*u+.002*sin(v*18.),y,.332*v+.002*cos(u*21.)))
			if z>0 and x>0:
				_index(s,(z-1)*69+x-1,69)
	s.generate_normals()
	var towel := _mesh(self,s.commit(),Vector3(0,0,.222),_shader(LINEN))
	towel.rotation.y = .042
	Props.contact(self,"Towel",Vector3(0,0,.222),Vector2(.65,.404),.042)


# Lathe the enamel and the metal lip separately to keep the rolled edge dark.
func _turn(parent: Node3D, path: Array, mat: Material) -> MeshInstance3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in path.size():
		var p: Vector2 = path[j]
		for i in 81:
			var phi := TAU*i/80.
			s.add_vertex(Vector3(p.x*cos(phi),p.y,p.x*sin(phi)))
			if j>0 and i>0:
				_index(s,(j-1)*81+i-1,81)
	s.generate_normals()
	return _mesh(parent,s.commit(),Vector3.ZERO,mat)


func _specks(parent: Node3D, count: int, tone: float) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	var shape := SphereMesh.new()
	shape.radius = 1.
	shape.height = 2.
	shape.rings = 3
	shape.radial_segments = 6
	batch.mesh = shape
	batch.instance_count = count
	var scatter := MultiMeshInstance3D.new()
	parent.add_child(scatter)
	scatter.multimesh = batch
	var mat := _material(tone,.74)
	mat.vertex_color_use_as_albedo = true
	scatter.material_override = mat
	scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in count:
		var v := _rng.randf_range(.34,1.)
		batch.set_instance_color(i,Color(v,v,v))
	return batch


func _breakfast(quality: int) -> void:
	var dish := Node3D.new()
	add_child(dish)
	dish.position = DISH
	Props.contact(dish,"Tin",Vector3.ZERO,Vector2(.165,.165))
	var enamel := _material(.83,.27)
	_turn(dish,[Vector2(.045,0),Vector2(.052,.002),Vector2(.057,.005),Vector2(.067,.016),
			Vector2(.079,.036),Vector2(.093,.059),Vector2(.093,.062),Vector2(.09,.062),
			Vector2(.076,.036),Vector2(.052,.006),Vector2(.001,.006)],enamel)
	var line := _material(.105,.32,.2)
	_turn(dish,[Vector2(.092,.059),Vector2(.095,.06),Vector2(.096,.062),Vector2(.095,.064),
			Vector2(.092,.065),Vector2(.09,.063),Vector2(.09,.060)],line)
	_turn(dish,[Vector2(.0895,.052),Vector2(.091,.054)],line)
	_turn(dish,[Vector2(.085,.046),Vector2(.081,.048),Vector2(.039,.054),Vector2(.0001,.055)],_material(.49))
	var oats := _specks(dish,950 if quality>0 else 470,.91)
	for i in oats.instance_count:
		var r := .080*sqrt(_rng.randf())
		var a := TAU*_rng.randf()
		var y := .055-.007*pow(r/.08,1.9)+.0018*sin(a*7.+r*125.)+_rng.randf_range(-.001,.002)
		var basis := Basis(Vector3.UP,a*37.)*Basis(Vector3.RIGHT,cos(a*5.)*.46)
		var grain := Vector3(.0026,.00195,.0044)*_rng.randf_range(.75,1.21)
		oats.set_instance_transform(i,Transform3D(basis.scaled_local(grain),Vector3(cos(a)*r,y,sin(a)*r)))
	_spoon(dish)
	dish.add_child(_steam)
	_fog = _shader(VAPOUR)
	for i in 7:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(.093,.151)
		var w := _mesh(_steam,sheet,Vector3.ZERO,_fog)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _spoon(dish: Node3D) -> void:
	var tool := Node3D.new()
	dish.add_child(tool)
	tool.position = Vector3(-.022,.052,.026)
	tool.rotation = Vector3(-.26,-.77,0)
	var metal := _material(.74,.37,.53)
	var scoop := _turn(tool,[Vector2(.0001,-.01),Vector2(.013,-.007),Vector2(.02,.001),
			Vector2(.019,.002),Vector2(.012,-.005),Vector2(.0001,-.008)],metal)
	scoop.scale.z = 1.53
	var grip := _turn(tool,[Vector2(.005,.023),Vector2(.004,.048),Vector2(.006,.116),
			Vector2(.009,.141),Vector2(.008,.151),Vector2(.004,.156),Vector2(.0001,.157)],metal)
	grip.rotation.x = PI*.5
	grip.scale.z = .29

func _bread(quality: int) -> void:
	var crumb := _shader(RYE)
	var count := 88 if quality>0 else 52
	for side: int in [-1,1]:
		var parent := _gift if side<0 else _mine
		Props.contact(parent,"Bread",Vector3.ZERO,Vector2(.186,.084))
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Rows rise along the torn face, run over the crumb and round
		# down the crust. Negative depth uses the same seam in reverse.
		for j in 35:
			for i in count+1:
				var u := i*2./count-1.
				var x := u*.077
				var span := .058*pow(maxf(0.,1.-pow(absf(u),3.7)),.38)
				var taper := smoothstep(0.,.03,span)
				var seam := taper*(.0035*sin(u*8.)+.002*cos(u*21.)+.0013*cos(u*58.)+.008*u)
				var across := clampf((j-7.)/22.,0.,1.)
				var end := side*span*(.99+.055*cos(7.*u)+.025*sin(23.*u))
				var z := lerpf(seam,end,across)
				var y := .028+.0017*cos(z*46.+u*2.)+.0016*sin(x*91.)+.001*cos(u*19.+z*85.)
				var edge := maxf(absf(u),across)
				var tone := lerpf(.61,.158,smoothstep(.86,.965,edge))
				if j<7:
					y *= j/7.
					z += taper*(.0013*sin(j*4.+u*29.)+.00064*cos(u*78.-j))
					tone *= .76
				elif j>29:
					var f := (j-29.)/5.
					y *= 1.-f
					z -= side*.004*f*f
					tone += .032*cos(x*357.+j)
				elif j==29:
					y -= .002
				if j!=0 and j!=34:
					y += _rng.randf_range(-.0012,.0012)
				tone *= _rng.randf_range(.66,1.19)
				s.set_color(Color(tone,tone*.94,tone*.84))
				s.add_vertex(Vector3(x,y,z-side*DEEP))
				if j>0 and i>0:
					_index(s,(j-1)*(count+1)+i-1,count+1,side<0)
		s.generate_normals()
		_mesh(parent,s.commit(),Vector3.ZERO,crumb)
	var bits := _specks(self,32,.59)
	var torn := _specks(_crumbs,29,.68)
	for batch: MultiMesh in [bits,torn]:
		for i in batch.instance_count:
			var a := _rng.randf()*TAU
			var r := _rng.randf_range(.091,.123)
			var p := SLICE+Vector3(r*cos(a),.0014,r*.81*sin(a))
			if batch==torn:
				p = SLICE+Vector3(_rng.randf_range(-.069,.069),.0012,_rng.randf_range(-.037,.001))
			var size := Vector3(.0019,.0013,.0027)*_rng.randf_range(.3,1.24)
			batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,a).scaled_local(size),p))


# Pose the fingers before placing the arm. Follow the end of the middle
# finger, keeping it on the bread while the other hand holds the near half.
func _reach(hand: Hand, target: Vector3, yaw: float, grip: float, pitch: float) -> void:
	hand.pose(Vector4(.205,.16,.195,.267)*grip,.18*grip,.21)
	var wrist := hand.wrist
	wrist.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var tip := wrist.get_bone_global_pose(6)*Vector3(0,0,-.017)
	wrist.position = target-wrist.basis*tip
	hand.touch_surface(tip,wrist.basis.inverse()*Vector3.UP,grip)
	hand.aim_sleeve(wrist.position+Vector3(.107,.025,.365))


func sample(t: float, share: float, still: bool) -> void:
	var u := clampf(share,0.,1.)
	if still:
		u = 1. if u>=.5 else 0.
	var pull := smoothstep(.29,.50,u)
	var offer := smoothstep(.45,.81,u)
	var turn := smoothstep(.31,.60,u)
	var lifted := sin(pull*PI)
	_mine.position = SLICE+Vector3(-.004*pull,0,DEEP+.009*pull)
	_mine.rotation.y = -.054*pull
	_gift.position = (SLICE+Vector3(.01*pull,.011*lifted,-DEEP-.047*pull)).lerp(GIFT,offer)
	_gift.rotation = Vector3(.11*lifted,.19*turn-.29*offer,.054*lifted)
	_crumbs.visible = u>.37
	_arms.visible = not still and u>0. and u<1.
	if _arms.visible:
		var enter := Hand.lag108(u,0.,.246,.005)
		var out := Hand.lag108(u,.815,1.,.005)
		var hold := smoothstep(.025,.278,u)*(1.-smoothstep(.42,.69,u))
		var pinch := smoothstep(.065,.259,u)*(1.-smoothstep(.818,.935,u))
		var contact := _gift.transform*Vector3(.017,.0324,-.002)
		var path := contact.lerp(Vector3(.295,-.055,.758),1.-enter+out)
		path.y += .16*sin(PI*(enter-out))
		_reach(_right,path,.6-.31*offer,pinch,-.33+.14*offer)
		var left := _mine.transform*Vector3(-.037,.0324,.012)
		left = Vector3(-left.x,left.y,left.z).lerp(Vector3(.122,-.05,.664),1.-hold)
		left.y += .137*sin(PI*hold)
		_reach(_left,left,.47,hold,-.30)
	_steam.visible = not still
	if not still:
		_fog.set_shader_parameter("time",t*1.72)
		for i in _steam.get_child_count():
			var w := _steam.get_child(i) as MeshInstance3D
			var f := fposmod(t*.57+i*.144,1.)
			w.position = Vector3(.042*sin(1.7*i)+.013*sin(f*4.+i),.111+.155*f,.037*cos(i*2.7))
			w.scale = Vector3(.62+.84*f,.84+.37*f,1.)
			w.transparency = 1.-sin(PI*f)
