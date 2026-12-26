extends Node3D
## Traversable childhood landscapes, revisited in the occupation.
## The village is composite. These parcels are not a map of Glinnoye.
const Lots := preload("res://src/rendering/hamlet77_props.gd")
const Nature := preload("res://src/rendering/hamlet77_nature.gd")
const Yard := preload("res://src/rendering/yard.gd")
const Study := preload("res://src/rendering/study_props.gd")
const EXTENTS := Vector2(104.,86.)
# Width, height, depth of the physical part of each plot, excluding eaves.
const SIZE := {
	"school": Vector3(14.55,3.8,7.3), "forge": Vector3(7.21,3.,6.1),
	"cottage": Vector3(6.91,3.42,7.62), "granary": Vector3(7.46,4.,5.42),
	"anvil": Vector3(.84,1.,.61), "hay": Vector3(3.21,2.7,3.21),
	"bath": Vector3(5.,2.55,4.73), "rack": Vector3(5.62,3.17,3.55),
	"loft": Vector3(10.,3.53,5.88), "house": Vector3(8.42,3.,5.73),
	"millhouse": Vector3(8.44,4.68,6.83), "dugout": Vector3(7.26,1.97,6.23),
	"hut": Vector3(4.09,2.18,4.94), "skiff": Vector3(4.31,.53,1.69),
	"hives": Vector3(3.6,1.22,1.15), "logs": Vector3(6.72,1.48,2.02),
	"wash": Vector3(5.56,1.81,.16), "fence": Vector3(6.07,1.27,.31),
	"birdhouse": Vector3(.18,4.,.18), "hearth": Vector3(1.73,.65,1.73),
	"fallen": Vector3(13.71,.89,1.61), "stable": Vector3(13.45,3.,5.81), "dairy": Vector3(9.63,3.1,6.92),
}
var _lots := Lots.new()
var _nature := Nature.new()
var _rng := RandomNumberGenerator.new()
var _ground := StaticBody3D.new()
var _trunks := StaticBody3D.new()
var _occupied: Array[Rect2] = []
var _lights: Array[OmniLight3D] = []
var _war := false
var _wheel: MeshInstance3D
var _seconds := .0
var _wheel_angle := .0


func build(zone: String, wartime: bool, seed_value: int) -> void:
	_war = wartime
	_rng.seed = seed_value
	_lots.setup(wartime)
	_nature.terrain(self,zone,wartime,seed_value)
	_ground.name = "Ground"
	_trunks.name = "Trunks"
	for body in [_ground,_trunks]:
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
	_contact(_ground,Vector3(0,-.5,0),Vector3(218,1,182))
	var east := 86.34 if zone=="river" else 104.25
	var north := -67.74 if zone=="river" else -86.25
	for z in [north,86.25]:
		_contact(_ground,Vector3(0,2,z),Vector3(214,6,.5))
	for x in [-104.25,east]:
		_contact(_ground,Vector3(x,2,0),Vector3(.5,6,179))
	match zone:
		"village": _village()
		"river": _river()
		"woods": _woods()
	_trees(zone)
	_nature.scatter()
	set_process(not GameState.flag("reduce_motion") and (_wheel!=null or not _lights.is_empty()))


func _contact(body: StaticBody3D, p: Vector3, size: Vector3, turn := .0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var owner_id := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner_id,Transform3D(Basis(Vector3.UP,turn),p))
	body.shape_owner_add_shape(owner_id,shape)


func _solid(p: Vector3, size: Vector3, yaw := .0) -> void:
	_contact(_trunks,p+Vector3.UP*(size.y*.5),size,yaw)
	_reserve(p,size,yaw)


func _reserve(p: Vector3, size: Vector3, yaw := .0) -> void:
	var span := Vector2(size.x,size.z)
	span = span*absf(cos(yaw))+Vector2(span.y,span.x)*absf(sin(yaw))
	_occupied.append(Rect2(Vector2(p.x,p.z)-span*.5,span).grow(1.2))
	_nature.footprint(p,size,yaw)


func _plot(model: String, x: float, z: float, yaw := .0, factor := 1.) -> MeshInstance3D:
	var base := Vector3(x,0.,z)
	var part := _lots.put(self,model,base,yaw,Vector3.ONE*factor)
	if SIZE.has(model):
		_solid(base,SIZE[model]*factor,yaw)
	return part


func _prop(id: String,x: float,z: float,yaw := .0) -> void:
	var p := Vector3(x,0,z)
	if Yard.place(self,id,p,yaw):
		_reserve(p,Yard.SIZES[id],yaw)
	elif id=="well":
		# Without the optional models the well is still a landmark and cover.
		_lots.put(self,"well",p,yaw)
		_solid(p,Vector3(1.95,1.25,1.68),yaw)


func _lamp(x: float,z: float, height: float, lantern := true) -> void:
	var p := Vector3(x,height,z)
	if lantern:
		Study.place(self,"lantern",p,.3)
	var light := OmniLight3D.new()
	light.position = p+Vector3.UP*.21
	light.light_color = Color(1.,.679,.31)
	light.light_energy = 1.34 if _war else .89
	light.omni_range = 5.7
	light.distance_fade_enabled = true
	light.distance_fade_begin = 33.
	light.distance_fade_length = 9.
	add_child(light)
	_lights.append(light)


func _process(delta: float) -> void:
	_seconds += delta
	if _wheel:
		_wheel_angle = fposmod(_wheel_angle+delta*.195,TAU)
		_wheel.basis = Basis(Vector3.UP,PI*.5)*Basis(Vector3.BACK,_wheel_angle)
	for i in _lights.size():
		var a := _seconds*7.77+i*5.8
		_lights[i].light_energy = (1.34 if _war else .89)*(.936+.043*cos(a)+.045*sin(.43*a))


func _village() -> void:
	# School courtyard. The stoop and both sections of rail have their own
	# contact shapes. Leave room to step between them, up to the stair.
	_plot("school",-65.,-72.)
	_solid(Vector3(-65.,0,-67.43),Vector3(3.34,.59,2.05))
	for x in [-69.52,-60.46]:
		_solid(Vector3(x,0,-66.21),Vector3(5.31,1.24,.26))
	_plot("birdhouse",-72.,-65.4)
	_prop("bench",-84.,-66.5,-.31)
	_plot("forge",-16.,-69.)
	_plot("anvil",-18.,-64.61)
	_lamp(-17.48,-65.71,.53,false)
	_plot("logs",-33.4,-66.,.25)
	_plot("granary",36.,-70.)
	_prop("cart",33.8,-65.31,-.23)
	_plot("loft",12.,-71.)
	_solid(Vector3(15.8,0,-66.93),Vector3(3.96,1.16,.2))
	for j in 3:
		_plot("fence",85.+6.12*j,-66.)
	_plot("hay",86.1,-53.)
	_plot("hay",92.1,-51.,.0,.77)
	# Well and its two paths. The favourite bench and the wash line are gone
	# second time around. Keep the two house footprints unchanged.
	_prop("well",-72.6,-5.7,.42)
	_prop("bench",-85.,-5.)
	_plot("cottage",-16.3,-9.6)
	_plot("birdhouse",-20.7,-5.64)
	_prop("table",-17.4,-5.05,.05)
	if _war:
		if Study.enabled():
			_lamp(-17.4,-5.05,.78)
		_prop("ruin",-35.7,-8.,.1)
	else:
		_prop("bench",-14.7,-4.88)
		if Study.enabled():
			Study.place(self,"bowl",Vector3(-17.4,.78,-5.05))
		_plot("wash",-34.2,-7.)
	_plot("house",17.,-10.)
	_solid(Vector3(16.48,0,-5.48),Vector3(7.32,1.29,.21))
	_plot("beds",35.,-7.)
	_plot("bath",86.3,-8.7)
	_prop("bench",84.8,-4.92)
	if Study.enabled():
		_lamp(84.61,-4.92,.427)
	# Gardens, sheaf rack, neighbouring house and pasture.
	for j in 3:
		_plot("beds",-67.,68.+j*4.5)
	_plot("fence",-87.4,65.)
	_plot("fence",-93.5,65.)
	_plot("rack",-35.2,68.46,PI)
	_plot("hay",-19.1,67.1)
	_plot("cottage",16.,69.3,PI)
	_plot("wash",35.,66.2)
	_prop("cart",32.,72.,.83)
	for j in 3:
		_plot("fence",84.3+6.11*j,66.)
	_plot("hay",90.,70.)
	# Recesses between the through streets. Preserve secondary paths between
	# fences and yards, so a player can leave the road to lose a patrol.
	for i in 5:
		var x := 52.*(i-2)
		for s in [-1,1]:
			var sx := clampf(x,-92.1,92.1)
			var z := float(s)*28.
			_plot(["dairy","house","cottage","granary","loft"][(i+2+s)%5],sx,z,PI if s<0 else 0.)
			if (i+2+s)%5==0:
				_solid(Vector3(sx+.0-s*3.,0,z+4.94*s),Vector3(3.86,1.28,.21))
			elif (i+2+s)%5==1:
				_solid(Vector3(sx-.52*s,0,z+4.52*s),Vector3(7.32,1.29,.21))
			elif (i+2+s)%5==4:
				_solid(Vector3(sx+3.8*s,0,z+4.05*s),Vector3(3.96,1.16,.21))
			if i in [1,2,3]:
				for side in [-1,1]:
					_plot("fence",sx+14.*side,z+6.*s,PI*.5)
					_plot("fence",sx+14.*side,z+12.1*s,PI*.5)
					_plot("hay" if side*s==1 else "bath",sx+15.2*side,z-9.*s,PI if s<0 else 0.)
				_plot("fence",sx+8.,z-12.*s)
				_plot("fence",sx-8.,z-12.*s)
				_plot("beds" if s==1 else "logs",sx+2.,z+12.*s)
			_prop("cart" if i%2 else "fence",sx,z+7.86*s,.19)
	for j in 9:
		var x := -99.+j*24.
		_lots.put(self,"house" if j%2==0 else "loft",Vector3(x,0,-95.),.11*sin(j*4.))
		_lots.put(self,"cottage" if j%2 else "granary",Vector3(x+7.,0,104.),PI+.16*cos(j*2.7))

func _river() -> void:
	_plot("millhouse",-89.1,-69.1)
	_wheel = _lots.put(self,"wheel",Vector3(-83.36,2.38,-68.86))
	_solid(Vector3(-83.36,0,-68.86),Vector3(1.56,5.25,5.78))
	# Make the axle parallel to the bank, with the rim dipping into the current.
	_wheel.rotation.y = PI*.5
	# Timber dam and its downstream spillway.
	for i in 6:
		_lots.put(self,"logs",Vector3(-34.,-.93,-68.-i*6.66),PI*.5)
		_lots.put(self,"pier",Vector3(-32.,.37,-70.83-i*8.46))
	_lots.put(self,"pier",Vector3(-32.,.37,-121.4))
	_solid(Vector3(-32.,0,-68.),Vector3(4.12,1.61,3.17))
	for i in 2:
		_lots.put(self,"pier",Vector3(35.,-.09,-69.78-i*8.5))
	_solid(Vector3(35.,0,-67.31),Vector3(3.88,.97,3.45))
	_lots.put(self,"skiff",Vector3(38.1,-.21,-74.26),1.52)
	_lots.put(self,"pier",Vector3(35.,-.09,-114.06))
	_plot("hut",69.52,-68.84)
	_plot("wash",60.8,-65.72)
	# Drying net, camp, clearing and skiff on the shingle.
	for j in 9:
		_stand(2,Vector2(-91.+(j%3)*3.27,-16.+(j/3)*3.47),1.03+.16*sin(j*4.1))
	_plot("rack",-35.63,-8.92)
	_plot("hay",-17.4,-7.91)
	_plot("hay",-13.2,-7.26,.0,.82)
	_plot("hay",35.37,-8.8)
	_prop("cart",32.1,-4.88,.26)
	_plot("skiff",84.12,-7.18,1.41)
	_lots.put(self,"skiff",Vector3(87.76,-.22,-5.61),1.69)
	_plot("granary",-68.,69.,PI)
	_plot("fence",-89.,66.)
	for i in 4:
		for j in 3:
			_plot("hives",-34.-i*5.7,66.5+j*3.86,PI)
	for pos in [Vector2(34.,68.),Vector2(39.,69.),Vector2(35.,73.),Vector2(17.,66.)]:
		_plot("hay",pos.x,pos.y,.0,_rng.randf_range(.85,1.23))
	_lots.put(self,"pier",Vector3(88.8,.0,52.),PI*.5)
	_solid(Vector3(85.81,0,52.),Vector3(2.98,.97,3.89))
	# Vary the density of each bank, with alternative routes through sheaves.
	for i in [0,1,2,3]:
		var x: float = -92. if i==0 else (i-2)*52.
		for s in [-1,1]:
			var z := float(s)*28.
			_plot("fence",x-3.,z)
			_plot("fence",x+3.1,z)
			_plot("hay" if (i+s)%3 else "rack",x,z-5.)
			_plot("hay",x+4.1,z+4.,.1,.71)
			if i !=0:
				_plot("hay" if s==1 else "logs",x-11.7,z-7.)
				_plot("wash" if s==1 else "hut",x+12.,z-6.)
				_plot("hay",x+18.,z+11.,.0,.76)
				_plot("hay",x-17.,z+12.,.0,.72)
	for j in 8:
		_lots.put(self,"cottage",Vector3(-101.+j*23.,0,-120.-2.*sin(j)),.16*cos(j*2.7))


func _woods() -> void:
	_plot("logs",-88.,-65.82)
	_plot("logs",-17.,-66.5,.1)
	_plot("fallen",-12.8,-69.,-.18)
	_nature.pond(Vector3(38.,0,-73.),Vector2(7.23,7.36),.063)
	for j in 6:
		_stand(2,Vector2(84.44+j*2.87,-67.+1.2*sin(2.4*j)),1.18+.1*sin(j*4.16))
	_plot("dugout",-89.,-9.)
	_plot("logs",-68.6,-7.56)
	_lamp(-89.5,-4.7,.0)
	for j in 6:
		_nature.pond(Vector3(-34.37+cos(j*1.41)*1.46,0.,-8.51-j*8.13),Vector2(1.82,5.19),.061+j*.003)
	_plot("fallen",38.5,-7.78,.141)
	# A second hollow south of the track. Only the raised shoulders block
	# vision and movement. Low banks and the brush-lined bed are walkable.
	for x in [87.6,98.8]:
		_nature.slope(Vector3(x,0,-23.),Vector3(9.,6.6,36.))
		_solid(Vector3(x,0,-23.),Vector3(5.49,3.8,28.))
	_nature.pond(Vector3(93.2,0,-11.),Vector2(1.71,5.74),.039)
	_plot("hearth",-85.,66.3)
	_prop("bench",-84.69,68.72)
	_lamp(-85.,66.3,.27,false)
	_plot("hut",-34.11,68.,PI)
	_plot("hut",-42.43,69.,PI)
	_prop("bench",-39.42,65.72,PI)
	_stand(3,Vector2(33.91,67.73),2.27)
	_plot("logs",89.,66.23)
	_prop("cart",70.21,65.93,PI-.17)
	for x in [-52.,.0,52.]:
		for z in [-32.,32.]:
			_plot("fallen",x,z,.31 if z>0 else -.28)
			_plot("logs",x-14.,z+13.,-.62)
			_plot("hut" if x!=.0 else "logs",x+7.,z-14.,.4)
			_nature.slope(Vector3(x-9.,0.,z-4.),Vector3(8.,3.3,17.))
			_solid(Vector3(x-9.,0.,z-4.),Vector3(4.6,1.92,12.7))


func _stand(type: int, p: Vector2, factor: float) -> void:
	var base := Vector3(p.x,0,p.y)
	_nature.tree(type,base,factor)
	var radius := (.43 if type==3 else .186)*factor
	_solid(base,Vector3(radius*1.71,4.6*factor,radius*1.71))


func _trees(zone: String) -> void:
	# Bounded sampling in each field. Every trunk stays outside the 7 m
	# corridors, including those near the woodland hiding places.
	var forest := zone=="woods"
	var waterside := zone=="river"
	var want := 806 if forest else (184 if waterside else 118)
	var count := 0
	for i in want*5:
		if count>=want:
			break
		var p := Vector2(_rng.randf_range(-103.,85. if waterside else 103.),
				_rng.randf_range(-66. if waterside else -85.,85.))
		var road := minf(absf(fposmod(p.x,52.)-26.),absf(fposmod(p.y+30.,60.)-30.))
		if road<4.2:
			continue
		if forest and (p.distance_to(Vector2(38.,-73.))<8.2 or
				(p.x>82. and p.y<0. and p.y> -45.) or (p.y<0. and p.y> -55. and absf(p.x+34.)<3.7)):
			continue
		# Leave the diagonal through the meadow open to the sky on both visits.
		if waterside and p.y> -66. and p.y<5. and absf(p.x+p.y*(52./60.)+26.)<10.:
			continue
		if waterside and p.x> -73. and p.x<75. and p.y> -43. and p.y<51. and road>8.:
			continue
		var clean := true
		for patch in _occupied:
			if patch.has_point(p):
				clean = false
				break
		if not clean:
			continue
		var type := _rng.randi_range(0,3)
		if forest and i%3!=0:
			type = i%2
		_stand(type,p,_rng.randf_range(.74,1.34))
		count+=1
