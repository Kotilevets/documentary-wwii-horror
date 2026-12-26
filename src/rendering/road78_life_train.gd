extends Node3D
## A fictional freight train outside the station fence. Local +X is forward.
## Wheels and rods use distance travelled. No physics, shadow casters or AI.

const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const STACK := Vector3(3.39, 4.24, 0.)
const STEEL := Color(.124,.119,.107,.48)
const INK := Color(.024,.022,.019,.46)
const SOOT := Color(.012,.011,.009,.68)
const CAB := Color(.052,.061,.052,.72)
const RUST := Color(.121,.043,.021,.58)
const DRIVERS := [-1.95, -.43, 1.09, 2.61]
const R := .71
const PITCH := 10.8
const SPEED := 8.35
var length_m := .0
var until_centre := .0
var _first := .0
var _period := .0
var _wheels: Array[Node3D] = []
var _rods: Array[Node3D] = []
var _links: Array[Node3D] = []
var _shop := Joinery.new()


func build(leg: int, rng: RandomNumberGenerator) -> void:
	rotation.y = PI if leg == 5 else .0
	_first = rng.randf_range(17.5, 21.5)
	_period = rng.randf_range(116., 139.)
	_shop.prepare(GameState.graphics_quality())
	_shop.begin()
	_engine()
	_tender()
	_shop.end(self, "Boiler")
	_drivers()
	var cars := rng.randi_range(7, 10)
	length_m = 12.3 + PITCH * cars
	var stock: Array[Mesh] = []
	for i in cars:
		var style := i if i < 3 else rng.randi_range(0, 2)
		var car := MeshInstance3D.new()
		if style == stock.size():
			_shop.begin()
			_wagon(style)
			stock.append(_shop.surface.commit())
		car.mesh = stock[style]
		car.position.x = -12.3 - PITCH * (i+.5)
		add_child(car)
	for part in get_children():
		if part is MeshInstance3D:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shop = null


func pose(clock: float, eye: Vector3) -> void:
	# Wrap beyond the horizon even when looking obliquely down the tracks.
	until_centre = 40. - fposmod(clock - _first + 40., _period)
	var travel := -SPEED * until_centre
	visible = travel > -260. and travel < 260. + length_m
	if not visible:
		return
	position = Vector3(0., 0., -76.) + basis.x * travel
	var close := position.distance_squared_to(eye) < 120. * 120.
	for i in _rods.size():
		# Cranks on opposite sides of the driving axle are a quarter turn apart.
		var phase := -travel / R + i * PI * .5
		_rods[i].visible = close
		_rods[i].position = Vector3(cos(phase), sin(phase), .0) * .279
		var crank := Vector3(DRIVERS[2], R, (2.*i-1.)*1.222) + _rods[i].position
		var reach := Vector2(2.866, 0.)
		reach.y = R - crank.y
		reach.x = sqrt(reach.x*reach.x - reach.y*reach.y)
		_links[i].visible = close
		_links[i].position = crank
		_links[i].rotation.z = reach.angle()
		for j in DRIVERS.size():
			var wheel := _wheels[i * DRIVERS.size() + j]
			wheel.visible = close
			wheel.rotation.z = phase


func _engine() -> void:
	_shop.box(Vector3(0.,1.22,0.),Vector3(10.31,.39,1.41),INK)
	_shop.box(Vector3(.0,1.58,.0),Vector3(10.7,.15,2.68),STEEL)
	_shop.tube(Vector3(-3.1,2.6,0.),Vector3(4.18,2.6,0.),1.035,INK,-1.,32)
	for x: float in [-2.35,-.79,.94,2.67,4.13]:
		_shop.tube(Vector3(x,2.6,0.),Vector3(x+.083,2.6,0.),1.064,STEEL,-1.,32)
	_shop.tube(Vector3(4.21,2.6,0.),Vector3(4.34,2.6,0.),.89,SOOT,.74,32)
	_shop.tube(Vector3(4.34,2.6,0.),Vector3(4.39,2.6,0.),.21,STEEL)
	_shop.box(Vector3(5.26,.98,.0),Vector3(.25,.41,2.83),RUST)
	_shop.box(Vector3(4.13,3.66,.0),Vector3(.42,.216,.36),INK)
	_shop.tube(Vector3(4.1,3.86,.0),Vector3(4.41,3.86,.0),.222,INK)
	_shop.tube(Vector3(4.41,3.86,.0),Vector3(4.439,3.86,.0),.186,STEEL)
	_shop.box(Vector3(4.47,3.86,.0),Vector3(.081,.121,.439),SOOT)
	_shop.tube(Vector3(4.399,2.6,.0),Vector3(4.433,2.6,.0),.097,INK)
	for j in 8:
		var angle := Basis(Vector3.RIGHT,j*PI*.25)
		_shop.box(Vector3(4.361,2.6,.0)+angle.y*.626,Vector3(.096,.223,.038),STEEL,angle)
	_shop.tube(STACK-Vector3.UP*.83,STACK,.298,SOOT,.353)
	_shop.tube(STACK-Vector3.UP*.115,STACK,.402,INK)
	for x: float in [-1.65,.19,1.83]:
		_shop.tube(Vector3(x,3.36,0.),Vector3(x,3.98,0.),.453,INK,.39)
		_shop.egg(Vector3(x,3.98,0.),Vector3(.392,.16,.392),INK)
	_shop.box(Vector3(-3.98,2.24,.0),Vector3(2.58,1.62,2.61),CAB)
	_shop.box(Vector3(-3.98,4.14,.0),Vector3(2.95,.18,2.96),SOOT)
	_shop.box(Vector3(-3.98,4.26,.0),Vector3(2.81,.12,1.98),INK)
	for side: float in [-1.,1.]:
		for x: float in [-5.15,-4.11,-2.82]:
			_shop.box(Vector3(x,3.52,side*1.19),Vector3(.21,1.15,.23),CAB)
		_shop.box(Vector3(-2.83,3.56,side*.52),Vector3(.17,.98,1.19),CAB)
		_shop.box(Vector3(-4.01,3.96,side*1.19),Vector3(2.49,.18,.23),CAB)
		_shop.tube(Vector3(-2.66,2.61,side*1.16),Vector3(3.69,2.61,side*1.16),.056,STEEL)
		_shop.tube(Vector3(-1.55,1.77,side*1.11),Vector3(1.83,1.77,side*1.11),.158,SOOT)
		_shop.tube(Vector3(3.32,.88,side*1.04),Vector3(4.61,.88,side*1.04),.401,INK)
		_shop.tube(Vector3(5.32,.94,side*.86),Vector3(5.66,.94,side*.86),.17,INK,.224)
		for j in 4:
			_shop.box(Vector3(-4.92,.48+.264*j,1.31*side),Vector3(.72,.082,.19),STEEL)
		_shop.box(Vector3(-4.92,.84,side*1.17),Vector3(.79,1.01,.13),INK)
		# A silhouette behind each cab window, just visible over the sill.
		var p := Vector3(-3.571,3.295,side*.831)
		_shop.egg(p-Vector3(.039,.278,0.),Vector3(.17,.34,.231),SOOT)
		_shop.egg(p+Vector3(.043,.112,0.),Vector3(.104,.151,.111),INK)
		_shop.egg(p+Vector3(.064,.242,0.),Vector3(.157,.061,.141),SOOT)
		_shop.tube(p-Vector3(.0,.133,-side*.183),p+Vector3(.321,-.21,side*.162),.071,SOOT)
	_axle(4.11)
	_axle(-3.73)


func _drivers() -> void:
	for s: float in [-1.,1.]:
		_shop.begin()
		var h := Vector3.BACK * s
		_shop.tube(-h*.16, h*.065, R, STEEL, -1., 24)
		_shop.tube(h*.065, h*.073, R-.065, SOOT, -1., 24)
		for j in 8:
			var angle := Basis(Vector3.BACK, j*PI/8.)
			_shop.box(h*.083,Vector3(1.26,.062,.067),RUST,angle)
		_shop.tube(h*.1,h*.22,.145,INK)
		_shop.box(Vector3(-.4,.0,.0)+h*.144,Vector3(.263,.612,.105),INK)
		var mesh := _shop.surface.commit()
		for x: float in DRIVERS:
			var wheel := MeshInstance3D.new()
			wheel.mesh = mesh
			wheel.position = Vector3(x,R,s*.8)
			add_child(wheel)
			_wheels.append(wheel)
		_shop.begin()
		_shop.box(Vector3(.33,R,s*1.109),Vector3(4.71,.098,.081),STEEL)
		for x: float in DRIVERS:
			_shop.tube(Vector3(x,R,s*.93),Vector3(x,R,s*1.211),.119,STEEL)
		_shop.end(self,"Rod")
		_rods.append(get_child(-1))
		_shop.begin()
		_shop.box(Vector3(1.433,0.,0.),Vector3(2.866,.141,.066),STEEL)
		_shop.tube(-h*.062,h*.062,.131,INK)
		_shop.end(self,"Piston")
		_links.append(get_child(-1))


func _axle(x: float) -> void:
	for s: float in [-1.,1.]:
		_shop.tube(Vector3(x,.48,s*.67),Vector3(x,.48,s*.868),.48,INK,-1.,16)
		_shop.box(Vector3(x,.74,s*.94),Vector3(.39,.51,.24),SOOT)
		_shop.box(Vector3(x,.72,s*1.09),Vector3(1.27,.13,.107),STEEL)


func _tender() -> void:
	_shop.box(Vector3(-8.81,1.08,0.),Vector3(7.22,.36,2.32),STEEL)
	_shop.box(Vector3(-8.86,2.02,0.),Vector3(6.29,1.81,2.68),INK)
	for x: float in [-11.34,-9.81,-7.94,-6.48]:
		_axle(x)
		_shop.egg(Vector3(x,2.84,.0),Vector3(1.41,.39,1.24),SOOT,Vector3.ZERO,8)
		for s: float in [-1.,1.]:
			_shop.box(Vector3(x,2.1,s*1.348),Vector3(.077,1.55,.072),STEEL)


func _wagon(style: int) -> void:
	var paint: Color = [Color(.161,.059,.031,.23),Color(.083,.071,.049,.23),Color(.113,.047,.035,.23)][style]
	_shop.box(Vector3(.0,1.01,.0),Vector3(PITCH,.26,1.81),SOOT)
	_shop.box(Vector3(.0,1.24,.0),Vector3(10.1,.21,2.82),INK)
	for x: float in [-3.26,3.26]:
		_axle(x)
	var height := 1.38 if style == 1 else 2.56
	var y := 1.29 + height*.5
	_shop.box(Vector3(.0,y,.0),Vector3(9.9,height,2.65),paint)
	for s: float in [-1.,1.]:
		for j in 9:
			_shop.box(Vector3(-4.89+j*1.222,y,s*1.358),Vector3(.11,height,.094),INK)
		for gap in (6 if style == 1 else 12):
			_shop.box(Vector3(0.,1.4+gap*.21,s*1.33),Vector3(9.85,.014,.022),SOOT)
		if style == 1:
			_shop.box(Vector3(.0,2.71,1.27*s),Vector3(9.95,.14,.18),INK)
			continue
		for sign_x: float in [-1.,1.]:
			_shop.box(Vector3(5.212*sign_x,1.013,.871*s),Vector3(.414,.196,.19),INK)
		_shop.box(Vector3(.0,y,s*1.413),Vector3(2.31,2.4,.129),paint.darkened(.3))
		_shop.rail(Vector3(-1.11,1.4,s*1.51),Vector3(1.11,3.75,s*1.51),.117,.061,INK)
		_shop.box(Vector3(.0,3.82,s*1.429),Vector3(5.06,.11,.157),STEEL)
		_shop.box(Vector3(2.32,3.3,s*1.351),Vector3(1.13,.6,.093),SOOT)
		_shop.box(Vector3(0.,3.99,s*.712),Vector3(10.13,.202,1.613),INK,Basis(Vector3.RIGHT,.208*s))
		_shop.box(Vector3(4.975*s,y,.0),Vector3(.106,height,2.68),paint)
		_shop.box(Vector3(4.975*s,3.91,.0),Vector3(.107,.282,1.843),paint)
