extends Node3D
## The perch is the origin. HINGE is the face of the sleeve, PIN the seated cap.
const Atelier := preload("res://src/rendering/camp_photographer.gd")
const HINGE := Vector3(-.009,.110,.037)
const PIN := Vector3(-.009,.110,.038)
const KEY := Vector3(0,.018,.060)
const GOLD := Atelier.GOLD
const BRONZE := Atelier.BRONZE

var _bench := Atelier.Joinery.new()
var _wings: Array[Node3D] = []
var _key := Node3D.new()
var _pin := Node3D.new()


func build(quality: int) -> void:
	_bench.prepare(quality)
	var carving := Node3D.new()
	add_child(carving)
	carving.position.y = .097
	Atelier.make_tit(_bench,carving,_wings)
	_bench.begin()
	_base()
	_sleeve()
	_bench.end(self,"WalnutAndBrass")
	add_child(_key)
	_key.position = KEY
	_bench.begin()
	_bow()
	_bench.end(_key,"WindingKey")
	add_child(_pin)
	_bench.begin()
	_axle()
	_bench.end(_pin,"Axle")
	sample(0,0,0,0)


func sample(repair: float, pin: float, wind: float, flap: float) -> void:
	var sag := 1.-clampf(repair,0.,1.)
	var lift := clampf(flap,0.,1.)
	_wings[0].rotation.x = .083+lift*1.16
	_wings[1].rotation = Vector3(-.083-lift*1.16-.17*sag,0,-.96*sag)
	_pin.visible = pin>0.
	_pin.position = PIN+Vector3.BACK*(.016*(1.-clampf(pin,0.,1.)))
	_key.rotation.z = -TAU*2.*wind


func _base() -> void:
	var up := Vector3.UP
	var front := Vector3.BACK
	_bench.tube(Vector3.ZERO,up*.002,.039,Atelier.FOLD,-1,48)
	_bench.tube(up*.002,up*.006,.041,Atelier.CHERRY,.044,48)
	_bench.tube(up*.006,up*.008,.044,GOLD,.043,48)
	_bench.tube(up*.008,up*.011,.043,Atelier.RUSSET,.040,48)
	_bench.tube(up*.011,up*.025,.040,Atelier.CHERRY,-1,48)
	_bench.tube(up*.025,up*.027,.040,BRONZE,.042,48)
	_bench.tube(up*.027,up*.028,.042,GOLD,-1,48)
	_bench.tube(up*.028,up*.032,.042,Atelier.MAPLE,.037,48)
	_bench.tube(up*.032,up*.0324,.033,Atelier.DARK,-1,48)
	_bench.tube(up*.0324,up*.033,.024,GOLD,-1,40)
	_bench.tube(up*.033,up*.035,.021,BRONZE,.015,36)
	_bench.tube(up*.035,up*.038,.015,GOLD,.010,32)
	_bench.tube(up*.038,up*.051,.010,Atelier.CHERRY,.007,28)
	_bench.tube(up*.051,up*.055,.008,GOLD,.016,28)
	_bench.tube(up*.055,up*.056,.024,BRONZE,-1,32)
	for i in 16:
		var a := i*TAU/16.
		var v := Vector3(cos(a),0,sin(a))
		_bench.egg(v*.028+up*.0326,Vector3(.002,.00065,.001),GOLD,Vector3(0,-a,0),10)
		if i!=4:
			_bench.tube(v*.0399+up*.018,v*.0405+up*.018,.0014,GOLD,.0009,10)
	_bench.tube(KEY-front*.022,KEY-front*.018,.006,BRONZE,.005)
	_bench.tube(KEY-front*.018,KEY-front*.017,.005,GOLD,.004)
	_bench.tube(KEY-front*.017,KEY-front*.016,.003,Atelier.IRON)


func _sleeve() -> void:
	for s: float in [-1,1]:
		var axis := Vector3.BACK*s
		var head := HINGE*Vector3(1,1,s)
		_bench.tube(head-axis*.016,head-axis*.0035,.004,BRONZE)
		_bench.tube(head-axis*.0035,head-axis*.001,.0068,BRONZE,.0062,22)
		_bench.tube(head-axis*.001,head,.0062,GOLD,.0057,22)
		_bench.tube(head,head+axis*.00015,.0021,Atelier.BLACK)
		if s<0.:
			_bench.egg(head,Vector3(.0036,.0036,.0017),GOLD)
		else:
			for i in 8:
				var a := TAU*i/8.
				var p := head+Vector3(cos(a),sin(a),0)*.00455
				_bench.tube(p,p+axis*.00018,.00038,BRONZE,-1,7)


func _axle() -> void:
	_bench.tube(Vector3.FORWARD*.017,Vector3.ZERO,.0016,Atelier.NICKEL)
	_bench.tube(Vector3.FORWARD*.001,Vector3.BACK*.0006,.0035,GOLD,-1,20)
	_bench.tube(Vector3.BACK*.0006,Vector3.BACK*.001,.0035,GOLD,.0031,20)
	_bench.box(Vector3.BACK*.001,Vector3(.0057,.00065,.00018),BRONZE,Basis(Vector3.BACK,.53))


func _bow() -> void:
	_bench.tube(Vector3.FORWARD*.017,Vector3.ZERO,.0025,GOLD)
	_bench.tube(Vector3.FORWARD*.005,Vector3.BACK*.002,.0037,BRONZE,.0032)
	for s: float in [-1,1]:
		var start := Vector3.ZERO
		for i in 21:
			var a := TAU*i/20.
			var p := Vector3((.0076+.006*cos(a))*s,.005*sin(a)*(1.+.22*cos(a)),0)
			if i:
				_bench.tube(start,p,.00138,GOLD,-1,9)
			start = p
	_bench.egg(Vector3.BACK*.002,Vector3(.0026,.0026,.0012),GOLD)
