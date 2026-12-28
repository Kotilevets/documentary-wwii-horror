extends Node3D
## A small, worn canvas satchel. Only one quill, drawn from pocket to palm
## and either put back or passed to the child's two mittens.
const Hand := preload("res://src/player/hand_rig.gd")
const Bag := preload("res://src/inventory/inventory.gd")
const QUILL := preload("res://assets/data/items/feather_float.tres")
const Tackle := preload("res://src/rendering/fishing_tackle.gd")
const LEVEL := -1.49
const HOME := Vector3(.66,.457,-5.21)
const LINEN := Color("92805a")
const SEAM := Color("594a35")
const STRAP := Color("5b3920")
const THREAD := Color("d3c09d")
const RING := Color("bc8f55")
var satchel: Bag
var pocket: Node3D
var quill: MeshInstance3D
var arm: Node3D
var hand := Hand.new()
var _st := SurfaceTool.new()
var _count := 0


func _ready() -> void:
	satchel = Bag.new()
	pocket = Node3D.new()
	quill = MeshInstance3D.new()
	arm = Node3D.new()
	add_child(pocket)
	pocket.position = HOME
	add_child(satchel)
	var item := QUILL.duplicate() as ItemData
	item.mesh = _quill()
	satchel.add_item(item)
	add_child(quill)
	quill.mesh = item.mesh
	add_child(arm)
	hand.mount(arm)
	hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hand.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_canvas()
	hide()


func _bake(shiny: bool) -> ArrayMesh:
	_st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = .37 if shiny else .94
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_st.set_material(m)
	return _st.commit()


func _ring(n: int, steps: int) -> void:
	for i in steps:
		var j := (i+1)%steps
		for k in [i,j,steps+i,j,steps+j,steps+i]:
			_st.add_index(n+k)


func _tube(a: Vector3, b: Vector3, r: float, color: Color, top := -1., steps := 9) -> void:
	var basis := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	var n := _count
	for j in 2:
		var rad := r if j==0 or top<0. else top
		for i in steps:
			var u := TAU*float(i)/steps
			_st.set_color(color.srgb_to_linear())
			_st.add_vertex((a if j==0 else b)+basis*Vector3(rad*cos(u),0.,rad*sin(u)))
			_count += 1
	_ring(n,steps)


# Repeat the pattern from the ferry box, including its seven wraps.
func _quill() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_count = 0
	var dark := Color("402617")
	var white := Tackle.WHITE
	var blue := Tackle.ENAMEL
	for seg: Array in [[-.201,.20,.006,.004,white],[-.090,-.031,.006,.019,dark],
			[-.031,.024,.019,.018,white],[.024,.096,.018,.005,blue],
			[.139,.203,.005,.0044,blue],[.203,.208,.0044,.0002,blue]]:
		_tube(Vector3.UP*seg[0],Vector3.UP*seg[1],seg[2],seg[4],seg[3],22)
	for i in 7:
		var a := -.163+i*.006
		_tube(Vector3.UP*a,Vector3.UP*(a+.0048),.0074,Color("302e27"),.0075,15)
	return _bake(true)


func _shell(p: Vector3, rings: Array, shade: Color) -> void:
	for j in rings.size():
		var row: Array = rings[j]
		for i in 64:
			var a := float(i)*TAU/64.
			var xy := Vector2(cos(a),sin(a))
			var fold := .003*cos(9.*a+j*.4)+.0018*sin(19.*a-.47*j)
			var x: float = signf(xy.x)*pow(absf(xy.x),.55)*(row[1]+fold)
			var z: float = signf(xy.y)*pow(absf(xy.y),.56)*(row[2]+fold)
			var y := float(row[0])+.004*sin(3.*a+.46*j)+.003*cos(6.*a)
			_st.set_color(shade.srgb_to_linear()*(.89+fold*17.))
			_st.add_vertex(p+Vector3(x,y,z))
			_count += 1
		if j>0:
			_ring(_count-128,64)


func _canvas() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_count = 0
	_shell(Vector3.ZERO,[[.002,.155,.05],[.019,.175,.064],[.143,.161,.064],[.186,.16,.07],
			[.223,.169,.065],[.229,.171,.067],[.234,.169,.068],[.24,.163,.064],
			[.239,.158,.058],[.229,.156,.057],[.109,.145,.041]],LINEN)
	_shell(Vector3(0,0,.071),[[.033,.129,.006],[.046,.134,.023],[.12,.128,.03],
			[.14,.134,.033],[.153,.14,.026],[.161,.14,.019],[.153,.133,.012]],SEAM)
	_shell(Vector3(0,.01,0),[[.086,.145,.049],[.01,.126,.028],[.008,.001,.001]],SEAM)
	for side: int in [-1,1]:
		var last := Vector3(.142*side,.026,.057)
		for j in 37:
			var u := j/36.
			var end := Vector3(side*(.141+.021*sin(u*PI)),.026+.206*u,.046+.019*sin(u*PI))
			_tube(last,end,.012,STRAP)
			if j%2==0:
				_tube(last+Vector3.BACK*.012,end+Vector3.BACK*.012,.00084,THREAD)
			last = end
		for j in 2:
			var p := Vector3(.14*side,.086+.034*j,.079)
			_tube(p+Vector3.LEFT*.023,p+Vector3.RIGHT*.023,.003,RING)
			var q := Vector3(.14*side+.022*(2*j-1),.086,.079)
			_tube(q,q+Vector3.UP*.034,.003,RING)
	for j in 21:
		var a := Vector3(-.119+.0116*j,.134,.101)
		_tube(a,a+Vector3.RIGHT*.005,.00091,THREAD)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _bake(false)
	pocket.add_child(mesh)


func rest() -> Vector3:
	return HOME+Vector3(0,.219,.009)


func present(rise: float, time: float, still: bool) -> void:
	visible = true
	pocket.visible = true
	arm.visible = rise>0.
	var p := rest().lerp(HOME+Vector3(-.011,.419,.158*rise),rise)
	p.y += .041*sin(rise*PI)
	if not still:
		p += Vector3(.003*sin(1.63*time),.002*sin(1.89*time),.001)*rise
	_pose(p,rise*.14,0.)
	hand.wrist.position += Vector3(.235,.146,.119)*(1.-smoothstep(.0,.23,rise))
	hand.aim_sleeve(hand.wrist.position+Vector3(.18,-.087,.39))


func transfer(target: Vector3, u: float, lower: float, angle: float, pressure: float, roll: Basis) -> void:
	visible = true
	pocket.visible = false
	arm.visible = lower<1.
	var p := target+Vector3(.041,.032,.279)*(1.-u)
	p.y += .049*sin(PI*u)
	_pose(p,angle+.14*(1.-u),lower,pressure,roll)
	hand.aim_sleeve(hand.wrist.position+Vector3(.172,-.115,.394))


func _pose(p: Vector3, turn: float, lower: float, pressure := 1., roll := Basis.IDENTITY) -> void:
	quill.visible = true
	var frame := Basis(Vector3.UP,turn)*roll
	quill.transform = Transform3D(frame*Basis(Vector3.BACK,LEVEL).scaled(Vector3.ONE*.53),p)
	var bend := Vector4(.183,.18,.21,.24)
	for i in 4:
		bend[i] *= 1.-.77*smoothstep(.04*i,.87+.04*i,1.-pressure)
	hand.pose(bend,.21+.23*smoothstep(.17,1.,pressure),.18)
	var wrist := hand.wrist
	wrist.basis = frame*Basis(Vector3.UP,.405)*Basis(Vector3.RIGHT,.076)*Basis(Vector3.BACK,PI-.049)
	wrist.position = p-wrist.basis*Vector3(.0,-.026,-.058)+frame*Vector3(.01,-.001,.002)
	wrist.position += Vector3(.22,-.23,.26)*lower
	hand.touch_axis(wrist.transform.affine_inverse()*p,wrist.basis.inverse()*quill.basis.y,.0096,pressure)
