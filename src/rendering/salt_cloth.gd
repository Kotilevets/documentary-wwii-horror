extends Node3D
## A small cloth brought along to hold salt. The piece at the office is the
## same one, unfolded on the near side of the table. No forged document.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const ON_TABLE := Vector3(.885,.786,9.555)
const ON_DESK := Vector3(80.036,.792,-60.206)
const LINEN := Color(.63,.565,.439,.72)
const HEM := Color(.25,.113,.057,.67)
var item := Interactable.new()
var desk := Node3D.new()


func attach(root: Node3D) -> void:
	name = "SaltCloth"
	root.add_child(self)
	var cloth := Joinery.new()
	cloth.prepare(GameState.graphics_quality())
	item.name = "Handkerchief"
	item.position = ON_TABLE
	item.tint_albedo = false
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = Vector3(.244,.133,.224)
	hit.position.y = .061
	item.add_child(hit)
	cloth.begin()
	for i in 4:
		var b := Basis(Vector3.UP, .19 - i*.027)
		var center := Vector3(i*.002,.007+i*.009,i*.002)
		cloth.box(center,Vector3(.188,.011,.158),LINEN,b)
		cloth.box(center + b * Vector3(-.068,.0056,0),Vector3(.014,.002,.159),HEM,b)
	for j in 4:
		cloth.tube(Vector3(.058+j*.007,.042,-.032),Vector3(.058+j*.007,.041,.046),.004,LINEN)
	cloth.egg(Vector3(.081,.046,.054),Vector3(.023,.018,.026),LINEN)
	cloth.end(item, "FoldedLinen")
	# Use a standard finish on the pickup so ColorMask writes stencil 2.
	var weave := StandardMaterial3D.new()
	weave.vertex_color_use_as_albedo = true
	weave.cull_mode = BaseMaterial3D.CULL_DISABLED
	weave.roughness = .93
	(item.get_node("FoldedLinen") as MeshInstance3D).material_override = weave
	add_child(item)
	desk.name = "OfficeCloth"
	add_child(desk)
	desk.position = ON_DESK
	desk.rotation.y = -.12
	cloth.begin()
	for i in 16:
		var z := (i - 7.5)*.014
		var at := Vector3(.007*sin(i*.88),.005+sin(i*.67)*.003,z)
		cloth.box(at,Vector3(.174,.009,.015),LINEN)
		cloth.box(at+Vector3(-.065,.005,0.),Vector3(.013,.002,.015),HEM)
		cloth.box(at+Vector3(-.046,.005,0.),Vector3(.003,.002,.015),HEM)
	cloth.egg(Vector3(.067,.017,.084),Vector3(.022,.018,.027),LINEN)
	cloth.end(desk,"OpenLinen")
	desk.hide()


func set_carried(carried: bool) -> void:
	item.visible = not carried
	item.collision_layer = 0 if carried else Interactable.INTERACT_LAYER
	desk.visible = carried
