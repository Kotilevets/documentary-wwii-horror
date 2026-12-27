extends "res://src/rendering/road78_ground.gd"
## Four fictional approaches to the garrison. The streets stay in the same
## places on return visits. Borrow the earlier survey grid, woodworking, and
## cover system so saved positions and either direction of travel stay valid.
const Joiner := preload("res://src/rendering/approach79_ground_props.gd")
const Soil := preload("res://src/rendering/approach79_ground_nature.gd")


func build(zone: String, leg: int, seed_value: int) -> void:
	_rng.seed = seed_value
	_lots = Joiner.new()
	_lots.setup(true)
	_nature = Soil.new()
	_nature.terrain(self,zone,true,seed_value+461*leg)
	_north = -70. if zone=="market" else -86.
	_terrain.name = "Ground"
	_cover.name = "Cover"
	for body in [_terrain,_cover]:
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
	_contact(_terrain,Vector3(0,-.5,0),Vector3(218,1,182))
	# The market fence stops walking but must leave the cabs visible over
	# the top rail. A full-height map boundary here occludes every sight line.
	_contact(_terrain,Vector3(0,2,86.25),Vector3(214,6,.5))
	if zone=="market":
		_contact(_terrain,Vector3(0,.5,_north-.25),Vector3(214,1.,.5))
	else:
		_contact(_terrain,Vector3(0,2,_north-.25),Vector3(214,6,.5))
	for x in [-104.25,104.25]:
		_contact(_terrain,Vector3(x,2,0),Vector3(.5,6,179))
	match zone:
		"camp": _camp()
		"mill": _mill()
		"school": _schoolyard()
		"market": _market()
	var growth: String = {"camp":"haven","market":"rail","school":"ash","mill":"marsh"}[zone]
	_verges(growth)
	_trees(growth)
	_nature.scatter()
	_reserved.clear()


func _cart(x: float, z: float, turn: float) -> void:
	var p := Vector3(x,0,z)
	if Yard.place(self,"cart",p,turn):
		_reserve(p,Yard.SIZES.cart,turn)
	else:
		_lot("broken_cart",x,z,turn)


func _trees_in_row(x: float, z: float, kind: int, count: int, dx: float, dz: float) -> void:
	for i in count:
		_stand(kind,x+dx*i,z+dz*i,.89+.18*sin(i*3.71))


func _camp() -> void:
	# A storm break, the courier's hollow and a small guard shelter.
	_lot("fallen",-89,-66,.07,1.21)
	_lot("fallen",-86,-70,-.47,.82)
	_lot("snag",-84,-66)
	_lot("hollow",-33,-66,-.32)
	_lot("cache_lid",-30.8,-66.)
	_trees_in_row(20,-66,0,4,-.23,-4.41)
	_trees_in_row(32,-66,1,4,.45,-4.42)
	_lot("windbreak",85,-67,-.37)
	_lot("timber_perch",91,-69,-.74)
	# Dry laundry, the low command shelter and the field dressing station.
	_lot("linen_frame",-87,-7,.45)
	_lot("hut",-68,-9,-.22)
	_lot("dugout",-35,-10)
	_lot("logs",-38,-5.43)
	_lot("mast",-41,-9)
	_lot("hearth",32,-6)
	_lot("waiting_seat",32,-8,.03)
	_lot("waiting_seat",34,-6,-HALF)
	Study.place(self,"messkit",Vector3(31.3,.01,-4.69),1.82)
	_lot("canvas_tent",87,-10,-.37)
	_lot("litter",85,-5.4)
	_solid(Vector3(84.32,0,-7.2),Vector3(.14,2.1,.14))
	_lot("linen_frame",94,-13,HALF,.69)
	_trees_in_row(-85,54,1,4,-3.9,.18)
	_trees_in_row(-85,66,0,4,-3.9,-.09)
	_lot("soup_kitchen",-34,66,PI)
	_lot("mess",-34,69.4,.03)
	_lot("logs",-17,65.3)
	_lot("notch",32,54,-.54)
	_cart(86,67,.16)
	_lot("hut",95,68,PI)
	# Ridges screen the light from the far lanes. No forced chokepoints.
	for x in [-53.,0.,52.]:
		_bank(x,-31.,Vector3(21.,4.83,27.))
		_lot("dugout",x+7.,-14.,.15)
		_lot("fallen",x-14.,-34.,HALF+.12)
		_bank(x-5.,32.,Vector3(13.45,3.98,29.))
		_lot("hut",x+8.,31.,-.58)
		_lot("windbreak",x+12.,36.,.58)
		_lot("logs",x+7.,45.,1.02)
	_lot("linen_frame",67,14.,-.12)
	_lot("canvas_tent",53,12.,.11)


func _mill() -> void:
	# Low millpond and sluices. Use shallow side pools, with a planked
	# surface at the ford. Keep clear of the rotating wheel at (-34,-6.65).
	_nature.pool(-58,-80,62,15,.019)
	_nature.pool(59,-80,55,14,.019)
	_nature.pool(-46,-5,20,7,.027)
	_nature.pool(89,65,21,17,.018)
	_nature.pool(-28,58,14,15,.017)
	_nature.pool(-54,32,14,18,.022)
	_nature.pool(47,40,15,12,.019)
	_nature.pool(-90,-13,10,26,.012)
	_lot("weir",-65,-67,.06)
	_lot("gatepost",-85,-66)
	for x in [-38.,-33.,-19.]:
		_lot("pilings",x,-67.)
	_lot("millhouse",36,-71.)
	_lot("grain_sacks",33,-65.)
	_lot("mooring",70,-66.)
	_lot("skiff",86,-66,.14)
	_trees_in_row(-85,-6,3,6,.35,-4.76)
	_lot("willows",-87,-8)
	_lot("wheelhouse",-34,-11.51)
	_solid(Vector3(-34,0,-6.65),Vector3(5.,4.69,1.53))
	_lot("sluice",-41,-6.65)
	_cart(34,-7.,.68)
	_cart(39,-9.,.22)
	_lot("granary",87,-10,-.2)
	_lot("grain_sacks",85,-5.26,.15)
	_lot("rack",-88,67,PI)
	_lot("hay",-68,67)
	for j in 5:
		_lot("footbridge",-39.54+j*6.77,60.,HALF)
	for x in [-36.,-16.]:
		for z in [55.,65.]:
			_lot("pilings",x,z)
	_bank(36,71,Vector3(9.2,1.86,13.3))
	_lot("skiff",86,66,-.35)
	_lot("mooring",83.6,64.7)
	_lot("skiff",90,70,.15)
	for x in [-51.,0.,51.]:
		_bank(x+4.,-29.,Vector3(15.,3.12,19.))
		_lot("logs",x-7.,-36.,HALF+.02)
		_lot("snag",x-6.,-23.,.28)
	_lot("rack",-63.,17.,.12)
	_lot("granary",6.,27.,.18)
	_lot("rack",53.,11.,-.07)
	_lot("fence",65.,29.,HALF-.07)
	_lot("fallen",44.,21.,-.18)
	_lot("cottage",-89.,41.,.33)


func _market() -> void:
	# A verge separates the market from passing trucks on the highway.
	# This is a market gate, distinct from the garrison pass inspection.
	for j in range(-18,18):
		_lot("rail_fence",j*6.+3.,-70.1)
	for i in range(-7,7):
		_lot("wires",i*24.,-82.)
	_lot("signpost",-85,-66,.34)
	_lot("booth",-33,-66.7)
	_lot("wattle",-38.35,-65.7)
	_lot("shop",36,-50,PI)
	_lot("barrier",86,-65.7)
	_lot("scale_stall",-86,-6.6,.33)
	_lot("weights",-84.5,-5.2,.33)
	_lot("salt_stall",-33,-6.,.08)
	_lot("grain_sacks",-35,-4.91)
	_lot("chapel",35,-10.,-.12)
	var well := Vector3(85.,0,-6.)
	if Yard.place(self,"well",well,.53):
		_reserve(well,Yard.SIZES.well,.53)
	else:
		_lot("well",well.x,well.z,.53)
	_lot("trough",88.,-5.)
	_lot("cowhouse",-89,68,PI)
	_lot("rack",-35,68,PI)
	_lot("hay",-42,68.)
	_cart(34.,68.4,.45)
	for j in 3:
		_lot("wattle",85.+j*6.,65.,.079)
	# Parallel rows of closed counters. Visitors can slip between rows.
	for x in [-54.,0.,52.]:
		for z in [-22.,18.]:
			for i in 3:
				_lot("market_stall" if i!=1 else "salt_stall",x+(i-1)*5.,z,0. if z<0. else PI)
		_lot("loft",x,-37.,HALF)
		_lot("wattle",x+7.82,-37.,HALF+.02)
		_lot("cottage",x-5.,38.,.07)
		_lot("granary",x+6.,42.,.03)
		_lot("fence",x-10.,46.,-.014)
	_lot("forge",89.,31.,HALF)
	_lot("hay",86.,15.)
	_lot("granary",-91.,34.,-HALF)
	_lot("hay",-91.,42.)
	_lot("hay",-96.,42.)


func _schoolyard() -> void:
	_lot("picket_gate",-88,-69.,.19)
	_lot("fence",-96.,-70.,.14)
	_lot("annex",-35,-69.)
	_lot("bench_desk",-33,-65.,.04)
	_lot("school",36,-71.)
	_lot("bench_desk",46.,-66.,.26)
	for x in [68.,86.,94.]:
		_trees_in_row(x,-67,3,3,.12,-5.83)
	_lot("hives",85,-53.,PI)
	_lot("gatepost",-85,-6,.43)
	_lot("wattle",-89.,-7.6,.34)
	_lot("wattle",-95.,-9.73,.34)
	_stand(3,-32,-6.,1.61)
	_lot("waiting_seat",-32.,-5.1,.07)
	_lot("order_board",32.,-5.46,-.25)
	_lot("wattle",36.62,-4.91,-.08)
	_lot("cottage",87.,-9.,-.17)
	_lot("wash",95.,-6.,.08)
	_lot("hothouse",-88.,67.,-.19)
	_lot("beds",-68.,67.)
	_lot("woodshed",-35,67.,PI)
	_lot("kiln",33.,67.,PI)
	_lot("shell",42.,68.)
	_lot("coals",38.,68.)
	for i in 4:
		_lot("beds",88.,66.+4.34*i)
	_lot("wattle",69.,65.)
	# Classroom windows face the yard. A pair of odd desks and a broken
	# bench remain outside, with the old garden to the east.
	for j in range(-3,4):
		_lot("fence",6.*j,-69.)
		_lot("fence",6.*j,25.)
	_lot("annex",-53.,-33.,.08)
	_lot("woodshed",-46.,-22.,HALF)
	_lot("cottage",-88.,-30.,.13)
	_lot("loft",4.,-42.,-.23)
	_lot("bench_desk",9.,-31.,.31)
	_lot("bench_desk",11.,-31.7,.31)
	_lot("wash",11.,-20.,HALF)
	_lot("forge",51.,-28.,-.15)
	_lot("wattle",45.,-19.)
	_lot("hothouse",-49.,41.,-.06)
	_lot("hut",-61.,17.,.09)
	_lot("logs",-61.,25.)
	_lot("rack",3.,36.,HALF)
	_lot("hay",17.,34.)
	_lot("cottage",46.,17.,-.07)
	for i in 3:
		_lot("beds",53.,33.+i*4.4)
	_trees_in_row(64.,20.,3,7,-.31,5.29)
