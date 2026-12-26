extends Node3D
## The lane, a stack of bound sheaves for real cover, and a few hastily
## packed things. The objects belong to the fictional village, not to an
## identified family. Only the low dressing is optional.
const Shop := preload("res://src/rendering/camp_photographer.gd").Joinery
const Studies := preload("res://src/rendering/study_props.gd")
const Yard := preload("res://src/rendering/yard.gd")
const Wear := preload("res://src/rendering/road_wear.gd")
const WOOD := Color(.127,.127,.127,.2)
const BARK := Color(.05,.05,.05,.2)
const CANVAS := Color(.32,.32,.32,.64)
const INK := Color(.042,.042,.042,.62)
const LINEN := Color(.48,.48,.48,.65)
const REED := Color(.178,.178,.178,.62)
const IRON := Color(.066,.066,.066,.47)
var _tools := Shop.new()
var _rng := RandomNumberGenerator.new()
var _things := Node3D.new()


func attach(level: LevelBase) -> void:
	name = "VillageLane"
	level.add_child(self)
	_rng.seed = 259309
	var road := level.get_node("Road") as CSGBox3D
	var material := Wear.make(road.material as StandardMaterial3D, -23.0, 2.2, 19.0)
	Wear.crossing(material, -14.5, 1.8)
	_lane("West", Vector3(-23,.010,-9), Vector2(4.5,65.), material)
	_lane("Crossing", Vector3(12,.013,-14.5), Vector2(3.64,80.), material, true)
	_tools.prepare(GameState.graphics_quality())
	_stack()
	_things.name = "Households"
	add_child(_things)
	# Behind the neighbour's wall, off the player's side of the border.
	for x: float in [-35.0, 34.0]:
		for z: float in [-10.8, -8.13, 1.5, 4.2]:
			Yard.place(_things, "fence", Vector3(x,0,z), PI*.5 + .01*z, false)
	# These two fences also stop movement and sight, including in the low setting.
	for side: int in [-1, 1]:
		Yard.place(self, "fence", Vector3(19.25 + 1.34*side, 0, -17.48), side*.055)
	_belongings()
	# Spill from the burning street on the shaded side of the house.
	# Visual only. This must not change the boy's exposure to a patrol.
	var bounce := OmniLight3D.new()
	bounce.name = "LintelBounce"
	bounce.set_meta(&"visual_bounce", true)
	bounce.position = Vector3(-1.78,1.26,1.97)
	bounce.omni_range = 3.28
	bounce.omni_attenuation = .98
	bounce.light_specular = .06
	bounce.light_energy = .0
	add_child(bounce)
	var invasion := level.get_node("Invasion") as InvasionSequence
	invasion.beat_changed.connect(_light.bind(bounce))
	_sync_light.call_deferred(invasion, bounce)
	GameState.settings_changed.connect(_refresh)
	_refresh()


func _sync_light(invasion: InvasionSequence, glow: OmniLight3D) -> void:
	_light(invasion.beat, glow)


func _light(beat: InvasionSequence.Beat, glow: OmniLight3D) -> void:
	glow.light_energy = .0 if beat == InvasionSequence.Beat.PROLOGUE else .55


func _refresh() -> void:
	_things.visible = GameState.flag("scenery")


## Use the same world-space wheel rut shader as the main village road.
## Jagged edges taper into the soil near the gate and the woods.
func _lane(label: String, origin: Vector3, size: Vector2, mat: Material, across := false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(mat)
	var n := ceili(size.y / .55)
	for i in n+1:
		var ratio := float(i)/n
		var width := size.x * .5 * (.6+.4*smoothstep(.0,.08,minf(ratio,1.-ratio)))
		for j in 2:
			var x := (width + _rng.randf_range(-.21,.2)) * (-1. if j==0 else 1.)
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(x,ratio*size.y))
			surface.add_vertex(Vector3(x,0,(ratio-.5)*size.y))
		if i:
			var a := (i-1)*2
			for offset: int in [0,1,2,1,3,2]:
				surface.add_index(a+offset)
	var path := MeshInstance3D.new()
	path.name = label
	path.mesh = surface.commit()
	path.position = origin
	if across:
		path.rotation.y = PI*.5
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(path)


func _stack() -> void:
	var body := StaticBody3D.new()
	body.name = "Sheaves"
	body.position = Vector3(-11.38,0,-10.)
	body.collision_mask = 0
	add_child(body)
	_tools.begin()
	for j in 4:
		var base := Vector3((j-1.5)*.57,0,_rng.randf_range(-.12,.1))
		var waist := base + Vector3(_rng.randf_range(-.12,.12),.88,.0)
		var head := waist + Vector3(.075,_rng.randf_range(.62,.85),.05)
		_tools.tube(base,waist,.43,REED,.237,12)
		_tools.tube(waist,head,.237,REED,.292,12)
		for s in 63:
			var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*s/63.)
			var end := head + dir*_rng.randf_range(.22,.435) + Vector3.UP*_rng.randf_range(-.12,.15)
			var straw := REED.lightened(_rng.randf_range(-.065,.104))
			_tools.tube(base+dir*_rng.randf_range(.37,.54),waist+dir*.238,.021,straw,.012,4)
			_tools.tube(waist+dir*.238,end,.012,straw,.024,4)
			var stalk := end + dir*_rng.randf_range(.017,.106) + Vector3.UP*_rng.randf_range(.052,.185)
			_tools.tube(end,stalk,.011,straw,.002,4)
			if s%4 == 0:
				_tools.tube(stalk,stalk+dir*.053+Vector3.UP*.064,.015,CANVAS,.002,5)
		_tools.tube(waist-Vector3.UP*.04,waist+Vector3.UP*.04,.268,BARK,.26)
		_tools.tube(waist,waist+Vector3.UP*.015,.27,WOOD,.27)
		var shape := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = .31
		cylinder.height = head.y
		shape.shape = cylinder
		shape.position = (base + head)*.5
		body.add_child(shape)
	_tools.end(body, "TiedRye")
	Studies.contact(body, "Foot", Vector3.ZERO, Vector2(3.3,1.5),.0)


func _belongings() -> void:
	# Leave the door swing, the registration notice and the footsteps clear.
	_tools.begin()
	_bundle(Vector3(-.84,.0,2.88),.34)
	_blanket(Vector3(-1.49,.12,3.04),-.24)
	_notebook(Vector3(-.47,.014,2.41),.62)
	_tipped_pail(Vector3(-1.98,.0,2.63),-.87)
	Studies.rest(_things, "shoe", Vector3(-.36,.0,2.71), -1.1)
	Studies.rest(_things, "mug", Vector3(-1.33,0,2.54), 1.88)
	# A second interrupted load below the cart. Even with the optional
	# models unavailable, the roll, the cord and the bucket remain.
	_bundle(Vector3(10.03,.0,1.55),-.57)
	_blanket(Vector3(10.72,.119,1.77),-.22)
	Studies.rest(_things, "case", Vector3(11.42,.0,1.86), .32)
	Studies.rest(_things, "can", Vector3(12.04,.0,1.94), -.48)
	Studies.rest(_things, "bowl", Vector3(10.84,.0,2.19), .25)
	_tipped_pail(Vector3(12.53,0,1.94),1.08)
	# Beside the post, never on the face of the other document.
	_blanket(Vector3(2.61,.12,-6.32),.14)
	Studies.rest(_things,"shoe",Vector3(2.58,0,-5.87),.47)
	Studies.rest(_things,"case",Vector3(3.43,0,-6.48),.76)
	_notebook(Vector3(18.49,.009,-17.06),-.54)
	_bundle(Vector3(19.04,.0,-16.93),.93)
	_tipped_pail(Vector3(19.83,.0,-16.97),.7)
	_tools.end(_things,"InterruptedPacking")


func _notebook(at: Vector3, yaw: float) -> void:
	var frame := Basis(Vector3.UP,yaw)
	_tools.box(at,Vector3(.32,.011,.217),BARK,frame)
	for side: float in [-1.,1.]:
		var f := frame * Basis(Vector3.BACK,side*.046)
		var p := at + f.x*side*.077 + f.y*.009
		_tools.box(p,Vector3(.153,.009,.204),LINEN,f)
		for i in 12:
			_tools.box(p+f.y*.0048+f.z*(i*.014-.066),Vector3(.134,.00045,.0011),WOOD,f)
		_tools.box(p+f.y*.0048-f.x*.053,Vector3(.001,.00045,.204),INK,f)
	_tools.tube(at+frame*Vector3(-.131,.024,-.081),at+frame*Vector3(.003,.024,-.032),.004,WOOD,.004,6)
	Studies.contact(_things,"PaperShadow",at-Vector3.UP*at.y,Vector2(.44,.3),yaw)


func _blanket(at: Vector3, yaw: float) -> void:
	var f := Basis(Vector3.UP,yaw)
	_tools.tube(at-f.x*.314,at+f.x*.314,.124,INK,.118,20)
	for side: float in [-1.,1.]:
		var cap := at+f.x*side*.314
		for i in 5:
			var r := .105-i*.018
			_tools.tube(cap,cap+f.x*side*.003,r,CANVAS if i%2==0 else INK,r,20)
			cap += f.x*side*.003
		var p := at+f.x*side*.189
		_tools.tube(p,p+f.x*side*.027,.128,WOOD,.128,18)
		_tools.box(p+f.y*.125+f.x*side*.013,Vector3(.032,.014,.042),IRON,f)
	Studies.contact(_things,"RollShadow",Vector3(at.x,0,at.z),Vector2(.97,.37),yaw)


func _bundle(at: Vector3, yaw: float) -> void:
	var f := Basis(Vector3.UP,yaw)
	var core := at+Vector3.UP*.13
	_tools.egg(core,Vector3(.287,.156,.208),CANVAS,Vector3(0,yaw,0),24)
	for i in 16:
		var v := f*Vector3(cos(i*PI/8.)*.216,.0,sin(i*PI/8.)*.153)
		var seam := core+v*.93
		var peak := core+Vector3.UP*.174
		_tools.tube(seam,peak,.058 if i%3 else .07,CANVAS.darkened(.04*(i%4)),.023,8)
		_tools.tube(seam,at+v*.79+Vector3.UP*.021,.055,CANVAS,.035,8)
	var knot := core+Vector3.UP*.186
	for side: float in [-1.,1.]:
		var end := knot+f*Vector3(side*.118,.057,side*.033)
		_tools.tube(knot,end,.029,LINEN,.05,7)
	_tools.egg(knot,Vector3(.066,.047,.061),CANVAS,Vector3.ZERO,12)
	Studies.contact(_things,"BundleShadow",at,Vector2(.76,.6),yaw)


func _tipped_pail(base: Vector3, yaw: float) -> void:
	var f := Basis(Vector3.UP,yaw)
	var rim := base+f.y*.149
	var tail := rim - f.z*.285 - f.y*.035
	_tools.tube(tail,tail+f.z*.019,.114,IRON,.114,20)
	for i in 20:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/20.)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/20.)
		_tools.face(tail+f*a*.114,tail+f*b*.114,rim+f*b*.145,rim+f*a*.145,IRON)
		_tools.tube(rim+f*a*.145,rim+f*b*.145,.008,WOOD,.008,6)
	for i in 12:
		var a := rim+f*Vector3(.149*cos(i*PI/12.),.0,.172*sin(i*PI/12.))
		var b := rim+f*Vector3(.149*cos((i+1)*PI/12.),.0,.172*sin((i+1)*PI/12.))
		_tools.tube(a,b,.005,IRON,.005,6)
	Studies.contact(_things,"PailShadow",base-f.z*.13,Vector2(.48,.58),yaw)
