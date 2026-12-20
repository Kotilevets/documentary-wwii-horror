extends "res://src/rendering/morning_room.gd"
## Same room, later in the morning. Clear the left half of the table for
## the visitor. The dark jamb covers the gap between the logs and the door.
const BUNDLE := Vector3(-.287,.001,-.102)
const SHIFT := Vector3(-.159,0,.263)
var _door := Node3D.new()
var _outside: OmniLight3D
var _pool: Decal
var _wet: Array[MeshInstance3D] = []


func _oil_lamp() -> void:
	var start := get_child_count()
	super._oil_lamp()
	for i in range(start,get_child_count()):
		get_child(i).position += SHIFT


func _ambient_patches() -> void:
	Props.contact(self,"LampFoot",LAMP+SHIFT,Vector2(.172,.165))
	Props.contact(self,"CupFoot",cup.position,Vector2(.119,.120))
	Props.contact(self,"Book",Vector3(.53,0,-.177),Vector2(.222,.258),-.24)
	_pool = Props.contact(self,"Water",BUNDLE,Vector2(.345,.25),.12)


func build(screen: SubViewportContainer) -> void:
	super.build(screen)
	coat.hide()
	var frame := Node3D.new()
	add_child(frame)
	frame.position = Vector3(-1.827,-.748,-.704)
	frame.rotation.y = PI*.5
	var sky := _block(frame,Vector3(0,.916,0),Vector3(.842,1.834,.014),.74)
	sky.material_override = _emit(Color("b3c8dd"),.93)
	for x: float in [-.48,.48]:
		_block(frame,Vector3(x,.91,.015),Vector3(.117,1.872,.168),.49,"wood")
	_block(frame,Vector3(0,1.846,.015),Vector3(1.08,.112,.21),.43,"wood")
	frame.add_child(_door)
	_door.position = Vector3(.421,0,.057)
	for i in 6:
		_block(_door,Vector3(-.070-.14*i,.895,0),Vector3(.139,1.789,.069),.42+.04*sin(i*5.),"wood")
	for y: float in [.276,1.566]:
		_block(_door,Vector3(-.407,y,.047),Vector3(.78,.127,.042),.48,"wood")
		_block(_door,Vector3(-.127,y,.073),Vector3(.406,.059,.019),.16)
		for i in 5:
			var pin := _cyl(_door,Vector3(-.075-.141*i,y,.078),.009,.015,.24)
			pin.rotation.x = PI/2.
	_block(_door,Vector3(-.425,.913,.045),Vector3(.106,1.357,.041),.46,"wood").rotation.z = -.45
	_block(_door,Vector3(-.739,.888,.042),Vector3(.108,.183,.021),.21)
	_ring(_door,Vector3(-.739,.865,.088),.054,.008,.24).rotation.x = PI/2.
	_cyl(_door,Vector3(-.739,.92,.066),.017,.084,.21).rotation.x = PI/2.
	_outside = _light(Vector3(-1.14,.706,-.161),.4,1.60,Color("b2d8ff"))
	_light(Vector3(-.483,1.113,.033),.31,1.67,Color("d1e3f8"))
	var liquid := StandardMaterial3D.new()
	liquid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	liquid.albedo_color = Color(.24,.25,.26,.52)
	liquid.roughness = .13
	liquid.metallic = .34
	var bead := SphereMesh.new()
	bead.radius = .0046
	bead.height = .0092
	bead.rings = 5
	bead.radial_segments = 9
	for i in 15:
		var spot := _mesh(self,bead,Vector3.ZERO,.37)
		spot.material_override = liquid
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wet.append(spot)


func daylight(t: float, door: float, given: float, heat: float, still: bool) -> void:
	sample(t,1.,heat,still)
	var open := (1. if door>.98 else 0.) if still else door
	_door.rotation.y = open*.54+.014
	_outside.light_energy = .22+open*.42
	if _pool:
		_pool.albedo_mix = .83*smoothstep(.64,.75,given)
	for i in _wet.size():
		var bead := _wet[i]
		var drop := clampf((given-.29-.14*float(i%4))*6.,0.,1.)
		var span := .45+.72*absf(cos(38.*i))
		bead.visible = drop>0. and (not still or drop>=1.)
		bead.position = BUNDLE+Vector3(-.16+.043*(i%7),.0006+.32*(1.-drop*drop),-.124+.022*sin(8.*i)-.038*(i%3))
		bead.scale = Vector3(1.+drop,.32+1.37*(1.-drop),1.+drop)*span
