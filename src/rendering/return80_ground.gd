extends "res://src/rendering/approach79_ground.gd"
## Four walks after liberation. The last two visits share the same street,
## brook and bathhouse. Civilian work replaces patrols along the old lanes.
const Bank := preload("res://src/rendering/return80_ground_nature.gd")
const Workshop := preload("res://src/rendering/return80_ground_props.gd")
const BurntYard := preload("res://src/rendering/homecoming_yard.gd")
const Mark := preload("res://src/rendering/homecoming_mark.gd")
const BY_BATH := [Vector3(-32,0,21),Vector3(21,0,-65.3),Vector3(21,0,-5.3)]
const PERCHES := {
	"verge":[Vector3(-22,0,-64.8),Vector3(82,0,55.8)],
	"ash":[Vector3(30,0,55.8)], "bridge":BY_BATH, "class":BY_BATH,
}
const ROADS := [-78.,-26.,26.,78.]
var bird := false


func build(zone: String, leg: int, seed_value: int) -> void:
	var local_seed := seed_value+461*mini(leg,2)
	_rng.seed = local_seed
	_lots = Workshop.new()
	_lots.setup(true)
	_nature = Bank.new()
	_nature.terrain(self,zone,true,local_seed)
	_terrain.name = "Ground"
	_cover.name = "Cover"
	for body in [_terrain,_cover]:
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
	_contact(_terrain,Vector3(0,-.5,0),Vector3(218,1,182))
	for z in [-86.25,86.25]:
		_contact(_terrain,Vector3(0,2,z),Vector3(214,6,.5))
	for x in [-104.25,104.25]:
		_contact(_terrain,Vector3(x,2,0),Vector3(.5,6,179))
	for p: Vector3 in PERCHES[zone]:
		_solid(p,Vector3(.18,2.45,.18))
		_reserved.append(Rect2(Vector2(p.x,p.z)-Vector2.ONE*1.9,Vector2.ONE*3.8))
	var growth := "ash"
	match zone:
		"verge":
			_verge()
			growth = "haven"
		"ash": _burnt_street()
		"bridge","class":
			_brook()
			_bathhouse(zone=="class")
			growth = "marsh"
	_verges(growth)
	_trees(growth)
	_nature.scatter()
	_reserved.clear()


func _yard(key: String, fallback: String, x: float, z: float, turn := .0) -> void:
	var p := Vector3(x,0,z)
	if Yard.place(self,key,p,turn):
		_reserve(p,Yard.SIZES[key],turn)
	else:
		_lot(fallback,x,z,turn)


func _apple(x: float, z: float) -> void:
	_stand(3,x,z,.88)
	var fruit := _lots.put(self,"windfall",Vector3(x,0,z))
	fruit.material_override = null
	fruit.visibility_range_end = 24.
	fruit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reserved.append(Rect2(x-2.,z-2.,4.,4.))


func _verge() -> void:
	# Two ruts run out from the tree line. Beyond the cooking place,
	# the first broken fences and a fire-blackened shell appear.
	_lot("fallen",-90,-67,.19,1.08)
	_lot("snag",-84,-66)
	_lot("fallen",-88,-71,-.41,.7)
	_nature.pool(-25,-67.8,11.,1.12,.019)
	_trees_in_row(-36,-68,2,6,-3.22,-1.69)
	_trees_in_row(-18,-72,0,5,4.2,-.37)
	_lot("notch",-32,-66.8,.24)
	_lot("hearth",32,-66)
	_lot("waiting_seat",32,-68,.08)
	Study.place(self,"bowl",Vector3(31.3,.018,-64.7),.29)
	_lot("hut",87,-68,-.06)
	_lot("logs",94,-68,.14)
	_cart(-86,-6,.62)
	_lot("broken_cart",-91,-9,-.35)
	_yard("well","well",-32,-6,.29)
	Study.place(self,"can",Vector3(-30.8,.013,-5.27),-.13)
	_lot("waiting_seat",32,-6,.29)
	_trees_in_row(36,-8,2,4,4.,-.49)
	_lot("snag",85,-6,-.13,1.24)
	_lot("coals",89,-7)
	_lot("shell",-88,68,-.02)
	_lot("kiln",-87,67,-.08)
	_yard("fence","fence",-33,66,-.28)
	_lot("fence",-39,65.12,-.11)
	_lot("hay",33,67)
	_lot("rack",39,68,PI)
	_cart(85,66,.31)
	_lot("shell",92,72)
	for x: float in [-52.,0.,52.]:
		_bank(x,-33.,Vector3(17.,3.6+1.52*cos(x),24.))
		_lot("fallen",x+13.,-36.,HALF+.12)
		_lot("windbreak",x-12.,-21.,.73)
		_bank(x-5.,25.,Vector3(18.,2.8+.77*sin(x),25.))
		_lot("shell",x+7.,42.,-.13)
		_lot("coals",x+5.,43.)
		_lot("snag",x+11.,17.,.12)
	_lot("dugout",-89,-41,-.09)
	_lot("fence",-87,22.,.07)


func _our_oven() -> void:
	# Match the close-up right down to the iron and the chosen inscription.
	# Reuse only the stove. The cinematic horizon would cover other plots.
	var hearth := Vector3(33,0,67)
	var angle := 2.67
	var yard := Node3D.new()
	add_child(yard)
	yard.rotation.y = angle
	yard.position = hearth-yard.basis*BurntYard.HEARTH
	var ashes := BurntYard.Ashes.new()
	ashes._place(yard,"BreadOven",BurntYard.HEARTH,94.,ashes._oven)
	var stove := yard.get_child(-1) as MeshInstance3D
	var mortar := ShaderMaterial.new()
	mortar.shader = BurntYard.Ashes.CRUST
	mortar.set_shader_parameter("field",BurntYard.Ashes.Tiles.noise_tile())
	stove.material_override = mortar
	stove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_solid(hearth,Vector3(1.59,1.67,2.1),angle)
	_contact(_cover,hearth+Vector3.UP*3.1,Vector3(.69,3.3,.69),angle)
	Study.rest(yard,"iron",BurntYard.HEARTH+Vector3(-.543,.85,.896),.45)
	Study.rest(yard,"bowl",Vector3(-.138,.003,1.41),-.75)
	var board := Mark.new()
	yard.add_child(board)
	board.build(false)
	board.choose(bird)
	board.draw_to(1.)


func _burnt_street() -> void:
	# The footprint of the school and the old west well can still be
	# recognised. The stove on the southern row faces the house threshold.
	_lot("burnt_school",-66,-70.3)
	_lot("coals",-69,-71)
	_yard("ruin","gatepost",-85,-66,-.39)
	for i in 7:
		_nature.brush(Vector3(-32.-i*.43,0,-66.+.34*cos(i)),1.44+.58*sin(i))
	_lot("gatepost",-33,-67)
	# The pale ring is a scar in the birch. Keep trunk orientation fixed.
	var birch := Vector3(33,0,-66)
	_nature._collect(2,birch,Vector3.ONE*1.27,0.)
	_solid(birch,Vector3(.5,5.,.5))
	_lots.put(self,"ring_scar",birch)
	_lot("snag",86,-66,.42)
	_lot("fence",68,-65,.12)
	_lot("gatepost",84,-54,-.22)
	_yard("fence","fence",85,-52,.68)
	_yard("well","well",-85,-6,.19)
	_lot("kiln",-33,-7,-.15)
	_lot("shell",-42,-7,.06)
	_lot("cellar",34,-7)
	_lot("plank_pile",41,-6)
	_lot("broken_cart",85,-7,-.35)
	_lot("shell",-88,68,.08)
	_yard("ruin","gatepost",-70,66,-.24)
	_lot("beds",-35,67,.12,.87)
	_lot("wattle",-44,65)
	_our_oven()
	_lot("shell",41,68)
	_lot("gatepost",19,66,PI)
	_apple(85,66)
	_yard("bench","waiting_seat",84,67.1,PI-.12)
	Study.place(self,"shoe",Vector3(34.48,.014,65.82),-.73)
	for x: float in [-52.,0.,52.]:
		var tilt := .13*cos(.63*x)
		_lot("shell",x-6,-37,tilt)
		_lot("kiln",x-7,-37,tilt)
		_lot("coals",x+4,-28,-.38)
		_lot("fence",x-8,-22,tilt)
		_lot("shell",x+8,26,-tilt)
		_lot("snag",x-6,29,.72)
		_lot("coals",x-7,37,.06)
		_lot("cellar",x-7,17,PI+tilt)
	_lot("snag",-86,21,-.37)
	_lot("plank_pile",-88,29)
	_lot("shell",89,-28)
	_lot("kiln",90,-28,.17)
	_lot("gatepost",88,23,-.33)


func _brook() -> void:
	# Lower banks and water in the middle. Block walking on water at
	# the two grass edges. Leave a full road width between the rails.
	for x: float in ROADS:
		var p := Vector3(x,0,Bank.BROOK)
		_lots.put(self,"crossing",p)
		_reserve(p,Vector3(9.68,1.,14.1),0.)
		for s: float in [-1.,1.]:
			_solid(p+Vector3.RIGHT*(4.75*s),Vector3(.21,1.15,14.18))
	for x: float in [-104.,-52.,0.,52.,104.]:
		_contact(_terrain,Vector3(x,1.42,Bank.BROOK),Vector3(42.54,4.,12.45))
	# Landmarks where the wash trail meets the stream on the north side.
	_bank(-87,13,Vector3(9.,1.91,11.))
	_lot("willows",-86,17)
	_lot("spring_box",-33,9)
	_lot("pilings",-33.,18.7)
	_lot("willows",32.,17.9)
	_lot("willows",32.,7.1)
	_stand(3,34.,8.7,.76)
	_trees_in_row(35.,17.,3,4,5.1,.11)
	_lot("skiff",86,7,.21)
	_lot("mooring",84,8.52,.1)
	_lot("skiff",67,38,-.16)
	_lot("willows",-67,35.6)
	_lot("mooring",-84,39)
	_lot("mooring",-86,39)
	_cart(-85,66,-.11)
	_lot("shell",-35,68,.01)
	_lot("kiln",-35,68,1.7)
	_yard("well","well",33,67,.14)
	_yard("bench","waiting_seat",32,65,PI)
	_apple(85,66)
	_trees_in_row(91.,70.,2,4,.75,3.8)
	for x: float in [-52.,0.,52.]:
		_lot("shell",x-7.,44.,.06)
		_lot("fence",x,50.,-.03)
		_lot("snag",x+9.,41.,.43)
		_bank(x-4.,12.,Vector3(16.,1.58,9.))


func _bathhouse(lesson: bool) -> void:
	# The last two walks share the same place. Keeping the furniture in
	# both visits means that familiar things still lead to the right yard.
	var pos := Vector3(38,0,-71)
	var bath := _lots.put(self,"brickwork",pos)
	bath.material_override = (_lots as Workshop).brick_surface()
	_lots.put(self,"bath_eaves",pos)
	_solid(pos,Vector3(15.15,3.8,9.16))
	_solid(pos+Vector3(0,0,5.26),Vector3(3.13,.45,1.54))
	_solid(pos+Vector3(2.94,0,5.14),Vector3(2.22,.65,1.02))
	for x: float in [-1.41,1.41]:
		_solid(pos+Vector3(x,0,5.67),Vector3(.18,2.98,.18))
	_lot("school_bell",32,-65.3)
	_lot("woodshed",-88,-68,.07)
	_lot("shell",-65,-69,-.04)
	_lot("logs",-88,-65.4)
	_yard("well","well",-32,-66,.39)
	_cart(-35,-69,-.38)
	_lot("linen_frame",86,-66)
	_lot("order_board",87,-54,PI)
	_lot("wash",92,-67,.25)
	_yard("fence","fence",-85,-6,-.25)
	_lot("wattle",-90,-6.5)
	var lean := Vector3(-35,0,-9)
	_lots.put(self,"awning",lean)
	_lots.put(self,"first_name" if lesson else "first_sticks",lean)
	_reserve(lean,Vector3(8.43,3.5,5.73),0.)
	for s: float in [-1.,1.]:
		for t: float in [-1.,1.]:
			_solid(lean+Vector3(s*3.74,0,t*2.32),Vector3(.19,3.,.19))
		for q: float in [-1.,1.]:
			_lot("bench_desk",lean.x+s*1.43,lean.z+q*1.06,PI+s*.042)
	_solid(lean+Vector3(0,0,-2.36),Vector3(7.46,2.02,.16))
	_yard("table","teacher_table",32,-6)
	_lots.put(self,"exercise_book",Vector3(32,.786,-6))
	Study.place(self,"spool",Vector3(32.42,.789,-6.14),.16)
	_lots.put(self,"letters",Vector3(32.41,.785,-5.885),-.18)
	Study.place(self,"mug",Vector3(31.62,.789,-6.14),-.14)
	_yard("bench","waiting_seat",32,-7,.15)
	_lot("beds",88,-7)
	_lot("beds",88,-11)
	_lot("wattle",88,-14)
	_lot("logs",-41,-22,.31)
	_lot("shell",-54,-33,.09)
	_lot("kiln",-54,-33,-.74)
	_lot("wattle",-58,-38,.06)
	_lot("cellar",4,-32)
	_lot("shell",-7,-32,.04)
	_lot("plank_pile",13,-29)
	_lot("hothouse",51,-35,.16)
	_lot("rack",51,-22,.03)
	_lot("gatepost",62,-18,.32)
	_trees_in_row(68.,-46.,2,6,.14,4.27)
