extends Node3D
## A macro view, lit by the level sun. Build only on request, outside the
## playable path so the wood and metal cannot obstruct a patrol or a save.
var lens := Camera3D.new()
var subject := Node3D.new()
var chalk: Node3D
var rings: Array[MeshInstance3D] = []
var kind: int
var clock := 0.
var impulse := 0.
var wave_age := 10.
var steel: StandardMaterial3D
var rust: StandardMaterial3D
var groove: StandardMaterial3D
var pale: StandardMaterial3D
var water: StandardMaterial3D


func _surface(tone: String, texture := "", metal := .0, rough := .83) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tone)
	m.roughness = rough
	m.metallic = metal
	if not texture.is_empty():
		var folder := "res://assets/textures/pbr/"+texture+"/"
		m.albedo_texture = load(folder+"albedo.png")
		m.normal_enabled = true
		m.normal_texture = load(folder+"normal.png")
		m.normal_scale = .76
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE*(3. if texture=="metal" else 1.24)
	return m


func _put(mesh: Mesh, p: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	subject.add_child(m)
	m.position = p
	return m


func _block(p: Vector3, size: Vector3, mat: Material, angle := .0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_put(mesh,p,mat).rotation.y = angle


func _rod(a: Vector3, b: Vector3, r: float, mat: Material, end := -1.) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.height = a.distance_to(b)
	cylinder.bottom_radius = r
	cylinder.top_radius = r if end<0 else end
	cylinder.radial_segments = 48 if r>.055 else 16
	var m := _put(cylinder,(a+b)*.5,mat)
	m.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return m


func _circle(p: Vector3,r: float,thick: float,mat: Material) -> MeshInstance3D:
	var rim := TorusMesh.new()
	rim.inner_radius = r-thick
	rim.outer_radius = r+thick
	rim.rings = 72
	rim.ring_segments = 10
	return _put(rim,p,mat)


func _line(points: Array,h: float,thick: float,mat: Material) -> void:
	var a := Vector3(points[0],h,points[1])
	for i in range(2,points.size(),2):
		var b := Vector3(points[i],h,points[i+1])
		_rod(a,b,thick,mat)
		a = b


func _nail(x: float,z: float) -> void:
	var p := Vector3(x,0,z)
	_rod(p,p+Vector3.UP*.001,.009,rust)
	_rod(p,p+Vector3.UP*.003,.006,steel,.0056)
	_block(p+Vector3.UP*.003,Vector3(.009,.0004,.0009),groove,x*25.)


func _float_and_thread() -> void:
	var red := _surface("a52914" if kind==0 else "703420")
	var linen := _surface("f3cd88" if kind==0 else "997450")
	_line([-.62,-.046,-.31,-.062,-.20,-.072,-.143,-.052,-.112,-.019,-.119,.028,-.159,.054,-.20,.05,-.217,.022,-.198,-.009,-.154,-.014,-.066,.061],.002,.0014,linen)
	var start := Vector3(-.025,.016,.047)
	var dir := Vector3(.948,0,-.318)
	_rod(start-dir*.044,start+dir*.234,.0029,rust)
	_rod(start,start+dir*.064,.004,pale,.018)
	_rod(start+dir*.064,start+dir*.104,.018,red,.017)
	_rod(start+dir*.104,start+dir*.13,.017,pale,.006)
	_rod(start+dir*.16,start+dir*.20,.0043,red)
	_rod(start+dir*.2,start+dir*.22,.0043,pale)
	_circle(start-dir*.044,.005,.0013,steel)
	if kind==1:
		for j in 11:
			_rod(start+dir*(.062+.003*j)+Vector3.UP*.017,start+dir*(.062+.003*j)+Vector3.UP*.017+Vector3.BACK*.006,.00058,rust)
		_line([-.066,.061,-.053,.068,-.093,.063,-.107,.072],.002,.0014,linen)


func _ironwork() -> void:
	# A rectangular foot, worn head and dog spikes of the rail.
	_block(Vector3(0,.006,-.104),Vector3(1.7,.012,.135),rust)
	_block(Vector3(0,.056,-.104),Vector3(1.7,.09,.021),rust)
	_block(Vector3(0,.115,-.104),Vector3(1.7,.033,.06),steel)
	_block(Vector3(0,.132,-.104),Vector3(1.7,.003,.054),_surface("b6b5a9","",.74,.28))
	for x in [-.186,.148]:
		_block(Vector3(x,.008,-.008),Vector3(.113,.016,.052),rust)
		_rod(Vector3(x,0,-.029),Vector3(x,.036,-.029),.012,steel)
		_block(Vector3(x,.038,-.04),Vector3(.037,.017,.048),rust,.058)
	for i in 4:
		_block(Vector3(.023*i-.082,.0004,.035-.008*i),Vector3(.0019,.001,.074-i*.007),groove,.28+.012*i)


func _steamer() -> void:
	var boat := [
		[-.159,-.001,.094,-.001,.052,.04,-.13,.039,-.159,-.001],
		[-.112,-.002,-.112,-.035,.052,-.035,.053,-.002],
		[-.082,-.035,-.083,-.082,-.059,-.082,-.058,-.034],
		[-.025,-.035,-.026,-.081,.002,-.08,.003,-.035],
		[.065,-.004,.065,-.112,.119,-.09,.063,-.073],
		[-.192,.059,-.159,.047,-.12,.062,-.078,.05,-.043,.066,-.004,.046,.038,.062,.07,.049,.115,.058],
		[-.076,-.094,-.105,-.118,-.137,-.111,-.166,-.128,-.217,-.11]]
	for pts in boat:
		_line(pts,.0001,.00255,groove)
		_line(pts,.0011,.001,pale)
	for j in 5:
		_circle(Vector3(-.092+.031*j,.001,-.017),.006,.0014,groove)
	chalk = _rod(Vector3(.156,.009,-.047),Vector3(.183,.009,.056),.009,_surface("f8ecd0"),.008)
	for j in 23:
		_block(Vector3(.145+.032*sin(j*6.9),.001,.022+.041*cos(j*3.9)),Vector3(.003,.001,.001),pale,float(j))


func _bucket() -> void:
	var p := Vector3(-.05,.0,-.012)
	# An open wall is important here. The water is below the rim.
	var shell := CylinderMesh.new()
	shell.top_radius = .164
	shell.bottom_radius = .143
	shell.height = .203
	shell.cap_top = false
	shell.radial_segments = 80
	var tin := _surface("b5b6ad","metal",.43)
	tin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_put(shell,p+Vector3.UP*.101,tin)
	_circle(p+Vector3.UP*.202,.165,.005,steel)
	_circle(p+Vector3.UP*.171,.162,.002,rust)
	water = _surface("213337","",.32,.16)
	_rod(p+Vector3.UP*.14,p+Vector3.UP*.156,.16,water)
	var gleam := _surface("87a9a5","",.56,.14)
	for j in 3:
		rings.append(_circle(p+Vector3(.024,.1564,.003),.116,.0018,gleam))
	for side in [-1,1]:
		var pin := p+Vector3(.174*side,.18,0)
		_rod(pin,pin-Vector3(.016*side,0,0),.013,rust)
		_rod(pin,pin+Vector3(.021*side,.039,-.079),.003,steel)
		_rod(pin+Vector3(.021*side,.039,-.079),p+Vector3(.073*side,.23,-.198),.003,steel)
	_rod(p+Vector3(-.075,.23,-.198),p+Vector3(.075,.23,-.198),.015,rust)


func build(which: int, light: Environment) -> void:
	kind = which
	position.y = 170.
	add_child(subject)
	steel = _surface("aba495","metal",.6,.42)
	rust = _surface("9f5f38","metal",.42)
	groove = _surface("231508")
	pale = _surface("d8be8f")
	var plank := _surface(["efb66e","928371","786358","c28f64","766454"][kind],"plank")
	for i in range(-3,4):
		var w := .322 if kind==3 else .171
		var wood := plank.duplicate() as StandardMaterial3D
		wood.uv1_offset = Vector3(.42*i,0,.29*i)
		_block(Vector3(.017*i,-.026,i*w),Vector3(1.84,.052,w-.004),wood)
		for x in [-.251,.236]:
			_nail(x,i*w+.021)
	match kind:
		0,1: _float_and_thread()
		2: _ironwork()
		3: _steamer()
		4: _bucket()
	subject.rotation.y = [.14,-.16,.17,.06,-.13][kind]
	add_child(lens)
	lens.environment = light
	lens.fov = [36.,36.,46.,39.,43.][kind]
	lens.near = .006
	lens.far = 3.
	lens.position = Vector3(.026,.491,.358) if kind!=4 else Vector3(.09,.836,.354)
	lens.look_at(to_global(Vector3(0,.0,.03 if kind==2 else .104) if kind!=4 else Vector3(0,.15,.159)))
	if kind in [2,4]:
		var fill := OmniLight3D.new()
		fill.position = Vector3(-.34,.52,.23)
		fill.light_color = Color("b0cbd9")
		fill.light_energy = .22
		fill.omni_range = 1.75
		add_child(fill)
	lens.make_current()


func tap() -> void:
	impulse = 1.
	wave_age = .0


func tick(dt: float, answer: int) -> void:
	clock += dt
	wave_age += dt
	impulse *= exp(-dt*12.)
	lens.h_offset = .0025*sin(clock*1.2)+.0016*impulse
	lens.v_offset = .003*cos(clock*1.4)+.003*impulse
	if chalk:
		chalk.position.x = .1695+(.071*smoothstep(.07,1.06,wave_age) if answer==1 else 0.)
	for j in rings.size():
		var t := (wave_age-.085*j)*1.32
		rings[j].visible = t>.0 and t<1.
		rings[j].scale = Vector3.ONE*clampf(t,.01,1.)
