extends Node3D
## Fictional composite landscapes for the second act. All four sites share
## the same twelve crossings. Keep solid cover on their verges so patrols,
## paired walkers and children can take either direction through a crossing.
const Lots := preload("res://src/rendering/road78_ground_props.gd")
const Nature := preload("res://src/rendering/road78_ground_nature.gd")
const Yard := preload("res://src/rendering/yard.gd")
const Study := preload("res://src/rendering/study_props.gd")
const HALF := PI*.5
# Block the bases, not projecting eaves, overhead wires or loose branches.
const BASES := {
	"burnt_school": Vector3(14.41,2.4,7.21), "stable": Vector3(13.46,3.01,5.91),
	"shell": Vector3(7.84,1.08,5.43), "kiln": Vector3(2.12,1.61,1.54),
	"snag": Vector3(1.47,1.77,1.37), "fallen": Vector3(13.37,.91,1.66),
	"windbreak": Vector3(4.41,1.73,2.91), "hearth": Vector3(1.91,.54,1.91),
	"hut": Vector3(4.21,2.26,4.91), "dugout": Vector3(7.21,1.96,6.17),
	"concourse": Vector3(15.67,3.47,5.52), "water_tower": Vector3(4.61,7.5,4.6),
	"semaph": Vector3(.84,7.41,.84), "booth": Vector3(3.57,2.61,3.16),
	"granary": Vector3(7.37,3.77,5.41), "siding": Vector3(13.16,.94,3.91),
	"skiff": Vector3(4.46,.56,1.73), "well": Vector3(2.01,1.24,1.61),
}
var _lots := Lots.new()
var _nature := Nature.new()
var _rng := RandomNumberGenerator.new()
var _terrain := StaticBody3D.new()
var _cover := StaticBody3D.new()
var _reserved: Array[Rect2] = []
var _north := -86.


func build(zone: String, leg: int, seed_value: int) -> void:
	_rng.seed = seed_value
	_lots.setup(true)
	_nature.terrain(self,zone,true,seed_value+leg*461)
	_north = -70. if zone=="rail" else -86.
	_terrain.name = "Ground"
	_cover.name = "Cover"
	for body in [_terrain,_cover]:
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
	_contact(_terrain,Vector3(0,-.5,0),Vector3(218,1,182))
	for z in [_north-.25,86.25]:
		_contact(_terrain,Vector3(0,2,z),Vector3(214,6,.5))
	for x in [-104.25,104.25]:
		_contact(_terrain,Vector3(x,2,0),Vector3(.5,6,179))
	match zone:
		"ash": _ash()
		"rail": _rail()
		"marsh": _marsh()
		"haven": _haven()
	_verges(zone)
	_trees(zone)
	_nature.scatter()
	_reserved.clear()


func _contact(body: StaticBody3D, p: Vector3, size: Vector3, yaw := .0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var key := body.create_shape_owner(body)
	body.shape_owner_set_transform(key,Transform3D(Basis(Vector3.UP,yaw),p))
	body.shape_owner_add_shape(key,shape)


func _solid(p: Vector3, size: Vector3, yaw := .0) -> void:
	_contact(_cover,p+Vector3.UP*size.y*.5,size,yaw)
	_reserve(p,size,yaw)


func _reserve(p: Vector3, size: Vector3, yaw: float) -> void:
	var span := Vector2(size.x,size.z)
	span = span*absf(cos(yaw))+Vector2(span.y,span.x)*absf(sin(yaw))
	_reserved.append(Rect2(Vector2(p.x,p.z)-span*.5,span).grow(.93))
	_nature.footprint(p,size,yaw)


func _free(p: Vector2, radius: float) -> bool:
	for patch in _reserved:
		if patch.grow(radius).has_point(p):
			return false
	return not _nature.wet(p,1.09)


func _lot(model: String, x: float, z: float, yaw := .0, factor := 1.) -> void:
	var p := Vector3(x,0,z)
	var item := _lots.put(self,model,p,yaw,Vector3.ONE*factor)
	if model in ["causeway","footbridge","rail_section","wires","willows"]:
		return
	var bounds := item.get_aabb()
	var size: Vector3 = BASES.get(model,bounds.size)
	if not BASES.has(model):
		var centre := bounds.get_center()
		p += item.basis*Vector3(centre.x,0,centre.z)
	_solid(p,size*factor,yaw)
	if model=="burnt_school":
		_solid(p+Vector3(0,0,4.61),Vector3(3.27,.52,1.97))
	if model=="kiln":
		_contact(_cover,p+Vector3.UP*3.1*factor,Vector3(.71,3.21,.71)*factor,yaw)
	if model=="concourse":
		for s in [-1,1]:
			for j in 3:
				_solid(p+item.basis*Vector3(s*(1.81+j*2.66),0,4.33),Vector3(.19,2.75,.19))


func _stand(kind: int, x: float, z: float, factor: float) -> void:
	var p := Vector3(x,0,z)
	var d := (.78 if kind==3 else .35)*factor
	_nature.tree(kind,p,factor)
	_solid(p,Vector3(d,4.6*factor,d))


func _bank(x: float, z: float, size: Vector3) -> void:
	var p := Vector3(x,0,z)
	_nature.slope(p,size)
	# Nested contact boxes follow the sine-shaped bank. Keep the low skirt
	# solid so a crouched camera cannot enter the slope at the steeper ends.
	_reserve(p,size,.0)
	for i in 5:
		var h := .50+size.y*.18*i
		if h>=size.y:
			break
		var span := 1.-2.*asin(h/size.y)/PI
		_contact(_cover,p+Vector3.UP*(h*.5),Vector3(size.x*span,h,size.z*span))


func _ash() -> void:
	_lot("burnt_school",-66,-69.8)
	_lot("coals",-66,-69)
	_lot("stable",-17,-69)
	_lot("coals",-17,-69)
	_stand(3,19,-54,1.18)
	_lot("birdhouse",19.6,-53.6,.13)
	_lot("fence",68,-65,.12)
	_lot("fence",84,-50,HALF-.04)
	_lot("snag",86,-66,.47)
	var well := Vector3(-84.,0,-6.)
	if Yard.place(self,"well",well,.43):
		_reserve(well,Yard.SIZES.well,.43)
	else:
		_lot("well",well.x,well.z,.43)
	_lot("kiln",-33,-7)
	_lot("shell",-43,-7,.016)
	_lot("cellar",34,-7,.11)
	_lot("broken_cart",84,7,.13)
	_lot("bath",-87,68,.07)
	_lot("shell",-68,68,.05)
	for j in 3:
		_lot("beds",-36,66.+j*4.62,.043)
	_lot("coals",32,66)
	_lot("snag",34,69)
	_lot("fence",89,55,.07)
	_lot("gatepost",68,65,.03)
	# Between the main streets the former rows of houses are still legible.
	for x in [-92.,-63.,-11.,41.,92.]:
		for z in [-38.,32.]:
			_lot("shell",x,z,.04*sin(x+z))
			_lot("kiln" if x<0 else "snag",x+5.9,z-2.,.13*sin(z),.84)
			_lot("fence",x-3.,z+6.6,.09)
	for x in [-55.,.0,51.]:
		_lot("shell",x,-13.,HALF)
		_lot("snag",x-7.,-17.,-.38)
		_lot("fence",x+9.,-21.,HALF+.12)
		_lot("cellar",x-5.,45.,PI+.16,.87)
		_lot("coals",x+2.,41.,.87)
		_lot("snag",x,11.,.1,.64)


func _rail() -> void:
	# The moving train belongs to the life scene. Nothing grows in its path.
	for i in range(-9,9):
		_lot("rail_section",i*20.+10.,-76.)
	for i in range(-7,7):
		_lot("wires",i*24.,-83.)
	for i in range(-18,18):
		_lot("rail_fence",i*6.+3.,-70.1)
	_lot("semaph",-84,-66,1.15)
	_lot("booth",-33,-66.7)
	_lot("concourse",39,-50.8,PI)
	for x in [35.,43.]:
		_lot("waiting_seat",x,-54.23,PI)
	Study.rest(self,"case",Vector3(43.19,.47,-54.22),.09)
	_lot("water_tower",85,-66.8,-.81)
	for i in 3:
		_lot("siding",38.+i*13.21,-66.7)
	_lot("granary",-88,-9,.056)
	_lot("siding",-64,-7)
	_lot("barrier",-36,-6,.05)
	_lot("booth",33,7,PI)
	_lot("siding",66,-7)
	_lot("booth",-86,67,PI-.47)
	_lot("fence",-90,65.1,.07)
	var cart := Vector3(-34.,0,52.)
	if Yard.place(self,"cart",cart,-.33):
		_reserve(cart,Yard.SIZES.cart,-.33)
	else:
		_lot("broken_cart",cart.x,cart.z,-.33)
	for x in [16.,36.]:
		_bank(x,47.,Vector3(10.,4.46,16.))
	for i in 6:
		_stand(2,84.+i*1.48,66.+4.4*absf(sin(i*1.97)),.93+.37*sin(i*.655))
	_lot("loft",-43,-34.,HALF)
	_lot("granary",6,-34.)
	_lot("granary",44,-24.,HALF)
	_lot("cottage",-58,32.,-.13)
	_lot("fence",-67,38.,.06)
	for x in [-51.,.0,52.]:
		_lot("logs",x,-11.,-.1)
		_lot("logs",x+5.,11.,.07)
		_lot("fence",x+11.,28.,HALF)
		_lot("fence",x+11.,34.,HALF)


func _marsh() -> void:
	# Shallow floodwater runs up to the boards. Heights match the ripples
	# around the hull, the backwater and the two broad pools.
	_nature.pool(38,-72,13,12,.024)
	_nature.pool(88,-50,12,14,.019)
	_nature.pool(-51,-29,19,23,.021)
	_nature.pool(49,27,22,24,.022)
	_nature.pool(-77,-51,9,16,.016)
	_nature.pool(-26,2,11,8,.014)
	_nature.pool(-62,32,14,24,.019)
	_nature.pool(-33,67,2.31,2.68,.016)
	_nature.pool(.0,-28,18,21,.012)
	_nature.pool(88,19,15,12,.015)
	_nature.pool(15,69,14,9,.013)
	_nature.pool(-89,8,7,16,.013)
	for j in 4:
		_lot("causeway",-78,-63.+9.47*j)
		_lot("footbridge",-36.2+j*6.79,.0,HALF)
	_lot("snag",-32,-66,-.48,1.16)
	_lot("skiff",85,-54,.57)
	_lot("mooring",82.72,-52.48,.21)
	_lot("spring_box",-33,67)
	_lot("snag",32,54,.36,.78)
	_lot("snag",68,36,1.21,.85)
	_lot("fallen",39,-42,.21)
	_lot("fallen",-59,-68,-.08)
	_lot("fallen",14,33,-.77)
	_lot("snag",71,-8.)
	for p in [Vector2(-84,-6),Vector2(-85,54),Vector2(-18,8),Vector2(70,-48)]:
		_stand(3,p.x,p.y,.96)
		for j in 5:
			var x: float = p.x+cos(j*1.39)*2.1
			var z: float = p.y+sin(j*1.39)*2.07
			_lot("willows",x,z,j*2.39)
			_nature.brush(Vector3(x,0,z),1.2)
	for i in 89:
		_nature._collect(6,Vector3(30.8+3.41*absf(sin(i)),0,-5.-3.8*absf(cos(i*1.36))),
				Vector3(1.26,1.37+.42*cos(i),1.18),i*2.39)
	for x in [-18.,36.]:
		_bank(x,46.,Vector3(7.56,2.,12.))
		_lot("snag",x,37.,-.41)
	_bank(88.,-11.,Vector3(8.81,1.64,13.))


func _haven() -> void:
	_stand(2,-84,-66,1.31)
	_lot("fallen",-38,-68,.17)
	_lot("snag",-18,-53,.37)
	_lot("fallen",38,-52,-.13,1.17)
	_lot("windbreak",85,-67,-.35)
	_lot("dugout",-87,-9,.13)
	_lot("hearth",-32,-6)
	_lot("windbreak",-35,-11,.14)
	_lot("hut",34,-8,-.25)
	_lot("logs",44,-8,.08)
	_lot("snag",-84,54,.71)
	_lot("cache_lid",-33,67,.4)
	_stand(3,32,54,.87)
	for j in 5:
		_stand(j%2,84.+j*2.81,-7.-5.3*absf(sin(j)),1.12+.14*cos(j))
	_lot("hearth",87,67,.44,.74)
	_lot("logs",67,67,.14)
	Study.place(self,"bowl",Vector3(-33.34,.009,-5.62),.13)
	Study.place(self,"can",Vector3(-34.81,.009,-10.04),-.07)
	for x in [-54.,.0,52.]:
		_bank(x,-30.,Vector3(11.,5.42,33.))
		_bank(x,23.,Vector3(16.,3.12,13.))
		_lot("fallen",x+11.,-36.,HALF+.13)
		_lot("snag",x-9.,-18.,.1)
		_lot("fallen",x,43.,-.34)
		_lot("windbreak",x-12.,31.,.71,.89)
	_lot("dugout",64,17.,-.43)
	_lot("hut",-68,-44.,.18)
	_lot("hut",-63,15.,.11)


func _verges(zone: String) -> void:
	# Try both sides of each 52/60 m link. Leave openings between separate
	# stands of cover, including a way around a patrol without using the road.
	for j in 12:
		var origin := Vector2(-78.+52.*(j%4),-60.+60.*floori(j/4.))
		for step: Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
			if step==Vector2.RIGHT and j%4==3 or step==Vector2.DOWN and j>7:
				continue
			for i in 4:
				var p: Vector2 = origin+step*((i+1)*10.7+_rng.randf_range(-1.6,1.6))
				p += step.orthogonal()*(1. if (i+j)%2 else -1.)*_rng.randf_range(5.41,6.21)
				if not _free(p,3.2):
					continue
				if i%2==0:
					var v := _rng.randf_range(-.11,.11)
					var angle := v-step.angle()
					if zone in ["ash","rail"]:
						_lot("fence",p.x,p.y,angle)
					elif zone=="haven":
						_lot("fallen",p.x,p.y,angle,.51)
					else:
						_lot("snag",p.x,p.y,angle,.75)
				else:
					_stand(2 if i==1 else 0,p.x,p.y,.94)
					_nature.brush(Vector3(p.x,0,p.y),1.79)


func _trees(zone: String) -> void:
	var count: int = {"ash":98,"rail":167,"marsh":331,"haven":803}[zone]
	for i in count*6:
		if count<=0:
			break
		var p := Vector2(_rng.randf_range(-103.,103.),_rng.randf_range(_north+1.5,85.))
		var road := minf(absf(fposmod(p.x,52.)-26.),absf(fposmod(p.y+30.,60.)-30.))
		if road<4.45 or zone=="rail" and p.y< -47. or not _free(p,.28):
			continue
		if zone=="haven" and (p.distance_to(Vector2(78.,60.))<16. or p.distance_to(Vector2(-32.,-6.))<7.):
			continue
		var kind := _rng.randi_range(0,3)
		if zone=="haven" and i%3!=0:
			kind = i%2
		elif zone=="marsh" and i%4!=0:
			kind = 2 if i%3!=0 else 3
		_stand(kind,p.x,p.y,_rng.randf_range(.66,1.33))
		count-=1
