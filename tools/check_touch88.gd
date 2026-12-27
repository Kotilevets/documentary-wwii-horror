extends Node3D
## Verify the animated field sent to both materials without a graphics device.
const Hand := preload("res://src/player/hand_rig.gd")
const Reach := preload("res://src/player/reach_gesture.gd")
const TOUCH_SCENES := ["apple_hand","before_home","camp_photographer","courier_hands",
		"evac_pack","float_gift","keepsake_page","letter_messenger","lida_family","lida_repair",
		"morning_breakfast","plant_hands","porridge_bowl","rain_lantern","road_letter"]
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passes += int(ok)
	failures += int(not ok)


func _posed(h: Hand, label: String) -> void:
	var pads: PackedVector4Array = h.skin.material_override.get_shader_parameter(&"pads88")
	var ok := pads.size()==15
	for d in 5:
		var tip := h.wrist.get_bone_global_pose(3*d+3)
		var end: Vector3 = tip*Vector3(.0,-.00091,-Hand.LENGTH[d].z*.00069)
		var point := pads[3*d+2]
		ok = ok and point.is_finite() and point.w>4.
		ok = ok and Vector3(point.x,point.y,point.z).distance_to(end*1000.)<.003
	check(ok,label)


func _cylinder(h: Hand, radius: float, y: float, z: float) -> void:
	var center := Vector3(.0,-y,-z)
	h.clasp(center*.001,Vector2.ONE*radius*.001,1.,.0,false)
	var field: Transform3D = h.skin.material_override.get_shader_parameter(&"frame88")
	check((field*center).length()<.001 and absf(h._shape.y-radius)<.001,
			"cylinder %.1f in local mm" % radius)
	# Skin each point. Count the pads actually within the loaded zone.
	var mesh := h.skin.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = mesh[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = mesh[Mesh.ARRAY_WEIGHTS]
	var vertices: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
	var regions: PackedVector2Array = mesh[Mesh.ARRAY_TEX_UV2]
	var matrix: Array[Transform3D] = []
	for i in 16:
		matrix.append(h.wrist.get_bone_global_pose(i)*h.skin.skin.get_bind_pose(i))
	var loaded := {}
	var depth := .0
	for i in vertices.size():
		if regions[i].x>-.12 or regions[i].y<.5 or regions[i].y>4.5:
			continue
		var v := Vector3.ZERO
		for j in 2:
			var k := 4*i+j
			v += (matrix[bones[k]]*vertices[i])*weights[k]
		v = field*(v*1000.)
		var gap := Vector2(v.y,v.z).length()-radius
		if gap<2.:
			loaded[roundi(regions[i].y)] = true
			depth = maxf(depth,-gap)
	check(loaded.size()==4 and depth>.05,"all four fingers touch, peak overlap %.2f mm" % depth)


func _run() -> void:
	guard.begin("Touch88")
	for scene: String in TOUCH_SCENES:
		var script := load("res://src/rendering/"+scene+".gd") as GDScript
		check(script!=null and script.can_instantiate(),scene+" script")
	var h := Hand.new()
	h.mount(self)
	var mate := Hand.new()
	mate.mount(self,h)
	mate.pose(Vector4(.15,.16,.17,.18),.25,.44)
	h.pose(Vector4.ONE*.62,.58,.13)
	for i in 3:
		await get_tree().process_frame
	_posed(h,"initial curl field")
	_posed(mate,"independent second hand")
	_cylinder(h,13.4,29.5,60.5)
	_cylinder(h,28.5,45.3,75.)
	h.touch_surface(Vector3(.0,-.018,.0),Vector3.UP,.76)
	check(absf((h._space*Vector3(.0,-18.,.0)).y)<.001,"flat contact in mm")
	h.pose(Vector4.ONE*.21,.19,.3)
	check(h._shape.w==.0,"release clears load")
	var pen := preload("res://src/rendering/reply_pencil.gd").new()
	add_child(pen)
	var frame := pen._write.wrist.transform.affine_inverse()*pen.pencil.transform
	var top := pen._write._space*((frame*(Vector3.BACK*.078))*1000.)
	check(Vector2(top.y,top.z).length()<.001 and absf(pen._write._shape.y-3.95)<.001,"pencil axis")
	var tape := preload("res://src/rendering/tape_hands.gd").new()
	add_child(tape)
	tape.build(2)
	tape.sample(Vector3.ZERO,1.,.0)
	check(tape.hand._shape.w>.999,"button pressed")
	tape.sample(Vector3.ZERO,.32,.0)
	check(tape.hand._shape.w==.0,"button released")
	tape.sample(Vector3.ZERO,1.,1.)
	check(tape.hand._shape.w>.999 and tape.hand._shape.y>0.,"pinching tape")
	var actor := Reach.new()
	add_child(actor)
	actor.set_process(false)
	actor._right = h
	actor._build_left()
	actor._wrap(.84,1.)
	check(h._shape.w>.99 and absf(h._shape.y-38.)<.001,"moving gauze contact")
	actor._wrap(.98,1.)
	check(h._shape.w==.0,"gauze release")
	for i in 3:
		await get_tree().process_frame
	_posed(tape.hand,"individual finger overrides")
	_posed(pen._write,"pencil final finger poses")
	var receiver := pen.pencil.get_child(0) as MeshInstance3D
	var mat := receiver.material_overlay as ShaderMaterial
	check(mat!=null and mat.get_shader_parameter(&"pads88")==pen._write._pads,
			"matching contact shadow on pencil")
	guard.end("Touch88")
	guard.finish(passes,failures)
