extends Node3D
## The ladle bowl, shaft and stream are in yard space. A diner's bowl and
## spoon move with his hands. All pots share the pressed metal profiles.
const Wagon := preload("res://src/rendering/field_kitchen.gd")
const LENGTH := 0.435
const SPOON := 0.158
const HANDLE := Vector3(-0.158,-0.052,0.038)
const PARTS := 10
var cup: MeshInstance3D
var shaft: MeshInstance3D
var stock: MeshInstance3D
var tins: Array[MeshInstance3D] = []
var meals: Array[MeshInstance3D] = []
var spoons: Array[MeshInstance3D] = []
var flow := MultiMesh.new()


func equip(men: Array) -> void:
	var maker := Press.new()
	cup = maker.make(self, "ServingLadle", maker.ladle_cup)
	shaft = maker.make(self, "BeechGrip", maker.handle)
	stock = maker.make(cup, "LadleSoup", maker.full_ladle, true)
	for i in [1,2]:
		var tin := maker.make(men[i], "RationTin", maker.bowl)
		tins.append(tin)
		meals.append(maker.make(tin, "Stew", maker.stew, true))
		spoons.append(maker.make(men[i], "Spoon", maker.spoon))
	var drops := MultiMeshInstance3D.new()
	drops.name = "Pour"
	var ribbon := CylinderMesh.new()
	ribbon.top_radius = 1.0
	ribbon.bottom_radius = 1.0
	ribbon.radial_segments = 8
	ribbon.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.52,0.52,0.52)
	mat.roughness = 0.16
	ribbon.material = mat
	flow.transform_format = MultiMesh.TRANSFORM_3D
	flow.mesh = ribbon
	flow.instance_count = PARTS
	flow.visible_instance_count = 0
	drops.multimesh = flow
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)


func ladle(centre: Vector3, tilt: float, guide: Vector3, level: float) -> Vector3:
	cup.position = centre
	cup.rotation.z = tilt
	stock.visible = level > 0.02
	stock.position.y = -0.035 * (1.0-level)
	stock.scale.x = 0.71+0.29*level
	stock.scale.z = stock.scale.x
	shaft.position = centre + cup.basis * Vector3(0.073,-0.011,0)
	shaft.basis = Basis(Quaternion(Vector3.UP, shaft.position.direction_to(guide)))
	return shaft.position + shaft.basis.y * LENGTH


# A parcel keeps the horizontal velocity imparted by the rim, then
# accelerates in free fall. The last of the stream clears from the top.
func pour(age: float, end_y: float) -> void:
	if age <= 0.0 or age >= 0.84:
		flow.visible_instance_count = 0
		return
	var lip := cup.position - cup.basis.x * 0.079
	var fall := sqrt(maxf(0.001,lip.y-end_y)/4.905)
	var start := clampf(age-0.64,0,fall)
	var end := minf(age,fall)
	# At the first or last instant a segment can round to a point in yard
	# coordinates. Hide the sub-millimetre tail and build the rest locally.
	if end - start < 0.0001:
		flow.visible_instance_count = 0
		return
	flow.visible_instance_count = PARTS
	var last := Vector3(-0.26*start,-4.905*start*start,0.004*sin(36.0*start))
	for i in PARTS:
		var t := lerpf(start,end,float(i+1)/PARTS)
		var point := Vector3(-0.26*t,-4.905*t*t,0.004*sin(36.0*t))
		var radius := (0.012+0.0025*sin(37.0*(age-t))) * (1.0-1.58*t)
		var axes := Basis(Quaternion(Vector3.UP, last.direction_to(point)))
		axes = axes.scaled_local(Vector3(radius,point.distance_to(last)+0.002,radius))
		flow.set_instance_transform(i,Transform3D(axes, lip+(last+point)*0.5))
		last = point


class Press extends Wagon.Smith:
	func make(root: Node3D, label: String, build: Callable, liquid := false) -> MeshInstance3D:
		_place(root,label,Vector3.ZERO,26.0,build)
		var item := root.get_node(label) as MeshInstance3D
		var steel := item.mesh.surface_get_material(0) as StandardMaterial3D
		steel.roughness = 0.34 if liquid else 0.43
		steel.metallic = 0.0 if liquid else 0.28
		return item


	func ladle_cup() -> void:
		_spin(Vector3.ZERO,[0.001,-0.060,0.045,-0.056,0.071,-0.035,0.081,-0.005,
				0.082,0.002,0.076,0.004,0.073,-0.012,0.057,-0.040,0.001,-0.053],
				[0.18,0.29,0.44,0.69,0.82,0.51,0.25,0.16],Basis.IDENTITY,24)


	func full_ladle() -> void:
		_spin(Vector3.ZERO,[0.075,-0.006,0.03,-0.004,0.001,-0.003],[0.33,0.46],Basis.IDENTITY,24)


	func handle() -> void:
		_spin(Vector3.ZERO,[0.015,-0.006,0.009,0.28,0.013,0.32,0.018,0.326,0.019,0.51,
				0.021,0.519,0.001,0.526],[0.41,0.37,0.55,0.14,0.42,0.21],Basis.IDENTITY,12)


	func bowl() -> void:
		_spin(Vector3.ZERO,[0.001,-0.128,0.09,-0.128,0.104,-0.115,0.109,-0.029,
				0.112,-0.026,0.113,-0.009,0.118,-0.007,0.118,0.001,0.109,0.003,
				0.104,-0.103,0.001,-0.119],[0.11,0.25,0.32,0.61,0.26,0.68,0.47,0.82,0.29,0.14])
		for s: float in [-1,1]:
			var p := Vector3(s*0.108,-0.046,0.035)
			_button(p,0.014,Basis(Vector3.BACK,-s*PI/2))
			_rod(p,p+Vector3(s*0.012,-0.064,0.032),0.007,0.54)
		# Folded wire bail, and separate handle on the left side.
		var a := Vector3(-0.12,-0.110,0.067)
		for j in 14:
			var b := Vector3(-0.12*cos((j+1)*PI/14.0),-0.110,0.067+0.064*sin((j+1)*PI/14.0))
			_rod(a,b,0.006,0.49)
			a = b
		for s: float in [-1,1]:
			_rod(Vector3(-0.097,-0.056,0.038+s*0.067),HANDLE+Vector3(0,0,s*0.067),0.012,0.52)
		_rod(HANDLE-Vector3.BACK*0.071,HANDLE+Vector3.BACK*0.071,0.019,0.62)


	func stew() -> void:
		_spin(Vector3.ZERO,[0.105,0,0.099,0.002,0.001,0],[0.54,0.255],Basis.IDENTITY,24)
		for i in 12:
			var turn := Basis(Vector3.UP,i*2.39)
			_board(turn.x*(0.012+0.006*i),Vector3(0.018,0.006,0.011),0.28+0.11*(i%4),turn)


	func spoon() -> void:
		_rod(Vector3(0,-0.073,0),Vector3(0,0.141,0),0.011,0.76)
		_board(Vector3(0,-0.039,0),Vector3(0.019,0.076,0.007),0.67)
		_spin(Vector3.UP*SPOON,[0.001,-0.012,0.019,-0.008,0.027,0,0.025,0.003,0.001,-0.006],
				[0.31,0.55,0.82,0.56],Basis(Vector3.RIGHT,PI/2.0),16)
