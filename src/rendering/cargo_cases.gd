extends "res://src/rendering/hamlet.gd"
## Two shallow strapped cases. Centres are measured from the deck or
## trestle. The grips and the targets for both hands share the same rail.
const HEIGHT := 0.294
const RAIL := 0.545
const BENCH := Vector3(15,0,-75.49)
const TOP := 0.704
const Radio := preload("res://src/rendering/radio_case.gd")


func make(root: Node3D, upper: bool) -> Node3D:
	var crate := Node3D.new()
	crate.name = "StripedCase" if upper else "PlainCase"
	root.add_child(crate)
	var label := "BoardedCase" if upper else "RadioChest"
	_place(crate,label,Vector3.ZERO,33,_case.bind(upper))
	crate.get_node(NodePath(label)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if upper:
		_place(crate,"TwoBars",Vector3.ZERO,25,_mark)
	else:
		Radio.new().fit(crate)
	return crate


static func open(crate: Node3D, amount: float) -> void:
	Radio.lift(crate,amount)


static func handle(crate: Node3D) -> Vector3:
	return crate.get_node("Lid").to_global(Radio.CATCH)


static func dial(crate: Node3D) -> Vector3:
	return crate.get_node("Lid/Set").to_global(Radio.DIAL)


func stand(root: Node3D) -> void:
	_place(root,"DepotTrestle",BENCH,38,_stand)
	root.get_node("DepotTrestle").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Studies.contact(root,"RackShade",BENCH,Vector2(1.51,0.78))


func _stand() -> void:
	for i in 4:
		_board(Vector3(0,TOP-0.032,(i-1.5)*0.141),Vector3(1.36,0.064,0.138),0.125+0.013*(i%3))
	for s: float in [-1,1]:
		_board(Vector3(0.52*s,0.59,0),Vector3(0.086,0.101,0.61),TIMBER)
		for edge: float in [-1,1]:
			var frame := Basis(Vector3.RIGHT,-edge*0.15)
			_board(Vector3(0.52*s,0.31,0.209*edge),Vector3(0.088,0.619,0.079),0.092,frame)
			_board(Vector3(0.565*s,0.55,0.181*edge),Vector3(0.018,0.022,0.022),IRON)
	_board(Vector3(0,0.36,0),Vector3(1.12,0.086,0.075),0.116)


func _case(sealed: bool) -> void:
	if sealed:
		_board(Vector3.ZERO,Vector3(0.931,0.26,0.349),0.062)
	for s: float in [-1,1]:
		for i in 3:
			if sealed or s<0:
				_board(Vector3(0,0.136*s,(i-1)*0.118),Vector3(0.94,0.022,0.114),0.164-i*0.019)
			_board(Vector3(0,(i-1)*0.087,0.178*s),Vector3(0.938,0.084,0.015),0.112+0.017*i)
		# Two metal bands, heel plates, pin heads and a folded hasp.
		for e: float in [-1,1]:
			_board(Vector3(0.33*e,0,0.189*s),Vector3(0.041,HEIGHT,0.007),IRON)
			if sealed or s<0:
				_board(Vector3(0.33*e,0.146*s,0),Vector3(0.041,0.003,0.379),IRON)
			_board(Vector3(0.33*e,0.087,0.194*s),Vector3(0.017,0.017,0.005),0.37)
			_board(Vector3(0.443*e,-0.109,0.19*s),Vector3(0.054,0.073,0.008),0.061)
		if sealed or s<0:
			_board(Vector3(0,0.067,0.192*s),Vector3(0.063,0.098,0.014),0.053)
		_board(Vector3(0,0.041,0.204*s),Vector3(0.033,0.029,0.012),EDGE)
		_board(Vector3(0.471*s,0,0),Vector3(0.018,0.259,0.36),0.125)
		for end: float in [-1,1]:
			_board(Vector3(0.485*s,0,0.169*end),Vector3(0.021,0.108,0.043),IRON)
			_board(Vector3(0.52*s,0,0.17*end),Vector3(0.078,0.029,0.031),0.084)
		_board(Vector3(RAIL*s,0,0),Vector3(0.032,0.033,0.36),0.195)


func _mark() -> void:
	for s: float in [-1,1]:
		for x: float in [-0.208,-0.164]:
			_board(Vector3(x,0,0.187*s),Vector3(0.021,0.183,0.003),0.59)
			_board(Vector3(x,0.148,0),Vector3(0.021,0.002,0.354),0.53)
		_board(Vector3(0.167,0,0.187*s),Vector3(0.141,0.073,0.003),0.42)
		for i in 4:
			_board(Vector3(0.122+i*0.028,0,0.19*s),Vector3(0.012,0.04,0.003),0.09)
