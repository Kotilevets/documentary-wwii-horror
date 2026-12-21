extends Node3D
## A deep velvet nest and a shallow removable sewing tray. All measurements
## are in the closed box's frame, including the marquetry on the lid.
const Atelier := preload("res://src/rendering/camp_photographer.gd")
const Print := preload("res://src/rendering/photo_print.gd")
const NEST := Vector3(-.041,.028,.012)
const PIVOT := Vector3(0,.132,-.118)
const SPOOL := Vector3(.126,.109,-.065)
const BUTTON := Vector3(.126,.095,0)
const GOLD := Atelier.GOLD
const BRONZE := Atelier.BRONZE
const WALNUT := Atelier.CHERRY
const BURL := Atelier.RUSSET
const PEAR := Atelier.MAPLE
const VELVET := Color(.115,.015,.025,.64)
const PIPING := Color(.265,.041,.045,.64)
const STEM := Color(.063,.023,.012,.27)
const LEAF := Color(.077,.141,.032,.24)
const RUSSET := Color(.404,.024,.011,.24)
const PEARL := Color(.78,.727,.583,.83)

var _bench := Atelier.Joinery.new()
var _lid := Node3D.new()
var _clasp := Node3D.new()


func build(quality: int) -> void:
	_bench.prepare(quality)
	_bench.begin()
	_chest()
	_tray()
	_bench.end(self,"SewingChest")
	add_child(_lid)
	_lid.position = PIVOT
	var panel := Node3D.new()
	_lid.add_child(panel)
	panel.position = -PIVOT
	_bench.begin()
	_cover()
	_marquetry()
	_bench.end(panel,"AppleBough")
	var photo := Print.new()
	panel.add_child(photo)
	photo.position = Vector3(0,.177,0)
	photo.rotation.x = PI*.5
	panel.add_child(_clasp)
	_clasp.position = Vector3(0,.15,.124)
	_bench.begin()
	_bench.box(Vector3(0,-.015,0),Vector3(.020,.030,.002),GOLD)
	_bench.tube(Vector3(0,-.030,-.0012),Vector3(0,-.030,.0012),.010,GOLD,-1,24)
	_bench.box(Vector3(0,-.028,.0014),Vector3(.009,.005,.0008),Atelier.IRON)
	_bench.box(Vector3(0,-.028,.003),Vector3(.006,.003,.004),BRONZE)
	_bench.egg(Vector3(0,-.011,.001),Vector3(.003,.003,.001),BRONZE)
	_bench.end(_clasp,"Hasp")
	sample(0)


func sample(open: float) -> void:
	_clasp.rotation.x = -1.32*smoothstep(.0,.13,open)
	_lid.rotation.x = -deg_to_rad(105.)*smoothstep(.105,1.,open)


func _frame(half_x: float, half_z: float, y: float, height: float, width: float, tone: Color) -> void:
	for s: float in [-1,1]:
		_bench.box(Vector3(0,y,s*(half_z-width*.5)),Vector3(half_x*2,height,width),tone)
		_bench.box(Vector3(s*(half_x-width*.5),y,0),Vector3(width,height,2*(half_z-width)),tone)


func _chest() -> void:
	_bench.box(Vector3(0,.012,0),Vector3(.354,.014,.235),WALNUT)
	_frame(.179,.119,.071,.116,.010,WALNUT)
	_frame(.18,.12,.011,.009,.012,BURL)
	_frame(.18,.12,.018,.002,.006,GOLD)
	_frame(.18,.12,.122,.003,.006,PEAR)
	_frame(.18,.12,.129,.004,.012,BURL)
	_frame(.169,.109,.074,.110,.004,VELVET)
	_frame(.169,.109,.129,.003,.004,PIPING)
	_bench.box(Vector3(0,.0225,0),Vector3(.332,.009,.212),VELVET)
	_bench.tube(NEST-Vector3.UP*.001,NEST-Vector3.UP*.0004,.056,PIPING,-1,48)
	_bench.tube(NEST-Vector3.UP*.0004,NEST,.053,Atelier.FOLD,-1,48)
	for s: float in [-1,1]:
		# Feet, front corner guards, the fixed leaves of the hinges.
		for z: float in [-.097,.097]:
			_bench.tube(Vector3(.155*s,0,z),Vector3(.155*s,.006,z),.010,BRONZE,.013)
		_bench.box(Vector3(.171*s,.072,.119),Vector3(.017,.108,.0025),BRONZE)
		_bench.box(Vector3(.179*s,.072,.111),Vector3(.0025,.108,.017),BRONZE)
		for y: float in [.026,.115]:
			_rivet(Vector3(.171*s,y,.1205))
		var pivot := PIVOT+Vector3(.111*s,0,0)
		_bench.box(pivot+Vector3(0,-.012,-.002),Vector3(.038,.021,.003),BRONZE)
		_bench.tube(pivot-Vector3.RIGHT*.023,pivot+Vector3.RIGHT*.023,.0039,BRONZE)
		for d: float in [-1,1]:
			_bench.tube(pivot+Vector3.RIGHT*.009*d,pivot+Vector3.RIGHT*.020*d,.0045,GOLD)
		_bench.box(Vector3(.090*s,.071,.119),Vector3(.120,.074,.002),BURL)
		for y: float in [.037,.105]:
			_bench.box(Vector3(.090*s,y,.1201),Vector3(.115,.0013,.0006),PEAR)
		for x: float in [.033,.147]:
			_bench.box(Vector3(x*s,.071,.1201),Vector3(.0013,.068,.0006),PEAR)
		# Recessed inset and little brass escutcheon.
		_bench.box(Vector3(.090*s,.071,.1201),Vector3(.102,.054,.00065),WALNUT)
		_bench.box(Vector3(.09*s,.071,.1206),Vector3(.019,.019,.0008),PEAR,Basis(Vector3.BACK,PI*.25))
		_bench.box(Vector3(.09*s,.071,.121),Vector3(.015,.015,.0009),STEM,Basis(Vector3.BACK,PI*.25))
		_rivet(Vector3(.09*s,.071,.1216))
	_bench.box(Vector3(0,.112,.121),Vector3(.038,.035,.004),BRONZE)
	for x: float in [-.015,.015]:
		_rivet(Vector3(x,.115,.123))
	_bench.tube(Vector3(0,.104,.123),Vector3(0,.104,.1236),.0025,Atelier.IRON)
	_bench.box(Vector3(0,.101,.1234),Vector3(.0028,.006,.0005),Atelier.IRON)


func _rivet(p: Vector3) -> void:
	_bench.egg(p,Vector3(.0025,.0025,.0011),GOLD,Vector3.ZERO,12)
	_bench.box(p+Vector3.BACK*.001,Vector3(.0036,.00055,.00015),BRONZE,Basis(Vector3.BACK,.54))


func _tray() -> void:
	_bench.box(Vector3(.124,.056,0),Vector3(.082,.074,.209),VELVET)
	_bench.box(Vector3(.08,.063,0),Vector3(.007,.088,.21),WALNUT)
	_bench.box(Vector3(.08,.107,0),Vector3(.007,.003,.21),PEAR)
	for z: float in [-.033,.034]:
		_bench.box(Vector3(.124,.099,z),Vector3(.082,.013,.004),BURL)
		_bench.box(Vector3(.124,.106,z),Vector3(.081,.001,.004),PEAR)
	for x: float in [.085,.163]:
		_bench.tube(Vector3(x,.093,-.104),Vector3(x,.093,.104),.0017,PIPING)
	# Maple reel, small raised ridges of thread and the loose end.
	var axis := Vector3.RIGHT
	var red := Color(.482,.019,.015,.65)
	_bench.tube(SPOOL-axis*.019,SPOOL+axis*.019,.013,red,-1,24)
	for s: float in [-1,1]:
		_bench.tube(SPOOL+axis*.018*s,SPOOL+axis*.0215*s,.016,PEAR,.015,24)
		_bench.tube(SPOOL+axis*.0215*s,SPOOL+axis*.0217*s,.0033,STEM)
	for i in 16:
		var mid := SPOOL+axis*(i-7.5)*.0021
		_bench.tube(mid-axis*.00065,mid+axis*.00065,.0133,Color(.62,.023,.016,.65),.013,22)
	_bench.tube(SPOOL+Vector3(-.012,.013,0),SPOOL+Vector3(.016,.013,.003),.00062,red)
	_bench.tube(SPOOL+Vector3(.016,.013,.003),SPOOL+Vector3(.024,-.015,.02),.00058,red)
	_bench.tube(SPOOL+Vector3(.024,-.015,.02),SPOOL+Vector3(.033,-.0155,.011),.00058,red)
	# Mother-of-pearl button with a raised lip and four countersunk holes.
	var up := Vector3.UP
	_bench.tube(BUTTON-up*.002,BUTTON+up*.001,.014,PEARL,.015,36)
	_bench.tube(BUTTON+up*.001,BUTTON+up*.002,.015,PEARL,.014,36)
	_bench.tube(BUTTON+up*.002,BUTTON+up*.0021,.011,Color(.52,.464,.415,.73),-1,36)
	_bench.tube(BUTTON+up*.0021,BUTTON+up*.0023,.010,PEARL,-1,36)
	for x: float in [-.003,.003]:
		for z: float in [-.003,.003]:
			var p := BUTTON+Vector3(x,.0023,z)
			_bench.tube(p,p+up*.0002,.00162,BRONZE,.00127)
			_bench.tube(p+up*.0002,p+up*.00035,.00127,Atelier.FOLD)


func _cover() -> void:
	_frame(.179,.119,.157,.044,.010,WALNUT)
	_frame(.18,.12,.135,.004,.012,BURL)
	_frame(.18,.12,.173,.002,.011,GOLD)
	_frame(.18,.12,.178,.005,.011,BURL)
	_bench.box(Vector3(0,.183,0),Vector3(.356,.009,.236),WALNUT)
	_bench.box(Vector3(0,.189,0),Vector3(.343,.004,.223),BURL)
	_frame(.169,.109,.159,.041,.003,VELVET)
	_bench.box(Vector3(0,.179,0),Vector3(.332,.002,.212),VELVET)
	_frame(.148,.087,.178,.002,.002,PIPING)
	_frame(.083,.058,.177,.003,.006,WALNUT)
	_frame(.081,.056,.175,.001,.002,GOLD)
	for s: float in [-1,1]:
		var pivot := PIVOT+Vector3(.111*s,0,0)
		_bench.box(pivot+Vector3(0,.012,-.002),Vector3(.038,.021,.003),GOLD)
		_bench.tube(pivot-Vector3.RIGHT*.009,pivot+Vector3.RIGHT*.009,.0045,GOLD)
		_bench.box(Vector3(.171*s,.157,.119),Vector3(.017,.036,.0025),BRONZE)
		_rivet(Vector3(.171*s,.157,.1205))
		for z: float in [-.046,.046]:
			_bench.box(Vector3(.071*s,.175,z),Vector3(.014,.007,.014),BRONZE,Basis(Vector3.UP,PI*.25))
			_bench.egg(Vector3(.071*s,.1715,z),Vector3(.002,.0008,.002),GOLD)
	_bench.box(Vector3(0,.151,.121),Vector3(.038,.022,.004),BRONZE)
	_bench.tube(Vector3(-.019,.15,.124),Vector3(.019,.15,.124),.0032,GOLD)


# The marquetry drawing is laid out in millimetres on the closed lid.
func _top(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x,height,p.y)*.001


func _twig(points: Array[Vector2], r: float) -> void:
	for i in range(1,points.size()):
		var end := r*(1.-.77*i/(points.size()-1))
		var start := r*(1.-.77*(i-1)/(points.size()-1))
		var p := points[i-1]
		var q := points[i]
		var edge := Vector2(q.y-p.y,p.x-q.x).normalized()
		_bench.face(_top(p-edge*start,191.3),_top(q-edge*end,191.3),_top(q+edge*end,191.3),_top(p+edge*start,191.3),STEM)
		_bench.tube(_top(p,191.45),_top(q,191.45),.00041,PEAR,.00025,7)


func _leaf(p: Vector2, q: Vector2) -> void:
	var direction := q-p
	var edge := Vector2(-direction.y,direction.x)
	var prev := p
	var extent := Vector2.ZERO
	for i in range(1,10):
		var t := i/9.
		var bend := maxf(0.,sin(PI*t))
		var mid := p+direction*t+edge*(bend*.085)
		var width := edge*(.186*pow(bend,.84)*(1. if i%2 else .90))
		var left := _top(prev+extent,191.6)
		var right := _top(prev-extent,191.6)
		_bench.face(left,_top(mid+width,191.6),_top(mid,192),_top(prev,192),LEAF)
		_bench.face(right,_top(prev,192),_top(mid,192),_top(mid-width,191.6),Color(.169,.234,.046,.24))
		_bench.tube(_top(prev,192),_top(mid,192),.00042,Color(.421,.356,.104,.24),.0003,6)
		prev = mid
		extent = width


func _apple(at: Vector2, r: float, lean: float) -> void:
	var center := _top(at,192.3)
	var before := Vector3.ZERO
	for i in 41:
		var a := -TAU*i/40.
		var depth := cos(a)
		var point := Vector2(sin(a)*(1.+.118*depth),-depth*(1.-.24*pow(absf(depth),17.)))
		var edge := _top(at+point.rotated(lean)*r,191.9)
		if i:
			var p := before.lerp(center,.072)
			var q := edge.lerp(center,.072)
			_bench.face(before,edge,q,p,Color(.676,.32,.067,.24))
			_bench.face(p,q,center,center,RUSSET)
		before = edge
	var size := r*.001
	_bench.egg(center+Vector3(-.43,.006,-.36)*size,Vector3(.143,.018,.255)*size,Color(.827,.255,.068,.24),Vector3(0,-.52,0),16)
	for i in 3:
		_bench.egg(center+Vector3(.27+.144*i,.0,.22+.105*(i%2))*size,Vector3(.035,.015,.04)*size,PEARL,Vector3.ZERO,10)
	_bench.tube(center+Vector3(.0,0,.667)*size,center+Vector3(.14,0,.787)*size,.00085,STEM,.0005,8)


func _marquetry() -> void:
	_frame(.163,.103,.1912,.00055,.003,STEM)
	_frame(.158,.098,.1912,.00055,.0017,Atelier.INLAY)
	_frame(.154,.094,.1912,.00055,.001,STEM)
	for x: float in [-.148,.148]:
		for z: float in [-.088,.088]:
			_bench.box(Vector3(x,.1915,z),Vector3(.014,.0008,.014),PEAR,Basis(Vector3.UP,PI*.25))
			_bench.box(Vector3(x,.192,z),Vector3(.009,.0005,.009),RUSSET,Basis(Vector3.UP,PI*.25))
	_twig([Vector2(-136,54),Vector2(-102,27),Vector2(-67,-10),Vector2(-39,-28),Vector2(-9,-32),Vector2(35,-25),Vector2(72,-30),Vector2(102,-47),Vector2(119,-67)],4.6)
	_twig([Vector2(-102,27),Vector2(-67,22),Vector2(-52,27),Vector2(-41,40)],2.8)
	_twig([Vector2(-65,-10),Vector2(-84,-27),Vector2(-101,-35),Vector2(-113,-46)],2.6)
	_twig([Vector2(-9,-32),Vector2(8,-20),Vector2(11,-4),Vector2(8,9)],2.6)
	_twig([Vector2(70,-30),Vector2(87,-22),Vector2(94,-10),Vector2(94,8)],2.5)
	_leaf(Vector2(-101,26),Vector2(-124,-22))
	_leaf(Vector2(-89,15),Vector2(-87,-11))
	_leaf(Vector2(-72,23),Vector2(-101,62))
	_leaf(Vector2(-55,26),Vector2(-29,4))
	_leaf(Vector2(-83,-26),Vector2(-76,-69))
	_leaf(Vector2(-101,-35),Vector2(-139,-48))
	_leaf(Vector2(-43,-26),Vector2(-35,-73))
	_leaf(Vector2(-6,-31),Vector2(29,-66))
	_leaf(Vector2(9,-15),Vector2(52,2))
	_leaf(Vector2(37,-25),Vector2(65,-65))
	_leaf(Vector2(79,-33),Vector2(84,-69))
	_leaf(Vector2(94,-11),Vector2(136,-29))
	_leaf(Vector2(88,-20),Vector2(61,1))
	_leaf(Vector2(104,-47),Vector2(139,-55))
	_apple(Vector2(-39,52),23,-.27)
	_apple(Vector2(6,23),21,.16)
	_apple(Vector2(96,26),26,-.14)
