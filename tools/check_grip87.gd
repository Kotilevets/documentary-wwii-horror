extends Node3D
## Contact geometry is evaluated in millimetres, independent of the camera.
const Hand := preload("res://src/player/hand_rig.gd")
const Gesture := preload("res://src/player/reach_gesture.gd")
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


func _topology(h: Hand) -> void:
	var a := h.skin.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var zones: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var nails := PackedInt32Array([0,0,0,0,0])
	var valid := true
	for i in pos.size():
		var total := 0.
		for j in 4:
			total += weights[4*i+j]
		valid = valid and absf(1.-total)<.001 and pos[i].is_finite()
		var digit := roundi(zones[i].y)-1
		if digit>=0 and zones[i].x>.71 and uv[i].y>Hand.LENGTH[digit].x+Hand.LENGTH[digit].y+4.:
			nails[digit]+=1
	check(valid,"normalised skinning")
	check(pos.size()>6000 and Array(nails).min()>26,"five nail beds in rest coordinates")
	check(h.wrist.get_bone_count()==16 and h.skin.skin.get_bind_count()==16,"original skeleton")
	var twin := Hand.new()
	twin.mount(self,h)
	check(twin.skin.mesh==h.skin.mesh and twin.skin.material_override!=h.skin.material_override,"shared mesh, independent skin")
	h.set_wetness(.71)
	check(is_equal_approx(h.skin.material_override.get_shader_parameter("damp"),.71),"wet hands")
	h.set_wetness(.0)


func _wrap(h: Hand, radius: float, y: float, z: float) -> void:
	h.pose(Vector4(.54,.65,.58,.63),.64,.16)
	var center := Vector3(.0,-y,-z)
	h.clasp(center*.001,Vector2.ONE*radius*.001,1.,.0,false)
	for digit in 4:
		var min_dist := INF
		var bones := true
		for i in 3:
			var id := 1+digit*3+i
			var segment := h.wrist.get_bone_global_pose(id)
			var start := segment.origin*1000.
			var end: Vector3 = start-segment.basis.z*Hand.LENGTH[digit][i]
			bones = bones and segment.basis.is_finite()
			if i<2:
				bones = bones and end.distance_to(h.wrist.get_bone_global_pose(id+1).origin*1000.)<.003
			var closest := Geometry2D.get_closest_point_to_segment(Vector2(center.z,center.y),
					Vector2(start.z,start.y),Vector2(end.z,end.y))
			min_dist = minf(min_dist,closest.distance_to(Vector2(center.z,center.y))-radius)
		check(bones and min_dist>.72*Hand.WIDTH[digit] and min_dist<1.1*Hand.WIDTH[digit],
				"handle %.1f, digit %d, clearance %.2f" % [radius,digit,min_dist])


func _pencil(write) -> void:
	var h: Hand = write._write
	var base: Transform3D = write.pencil.transform.affine_inverse()*h.wrist.transform
	for digit in [0,1,4]:
		var distal := base*h.wrist.get_bone_global_pose(3+digit*3)
		var gap := INF
		for i in 41:
			var u := i/40.
			var p: Vector3 = distal.origin*1000.-distal.basis.z*Hand.LENGTH[digit].z*u
			var r: float = Hand.WIDTH[digit]*(.822-.749*smoothstep(.71,1.,u))
			gap = minf(gap,Vector2(p.x,p.y).length()-3.95-r)
		check(absf(gap)<.46,"pencil contact %d, gap %.2f" % [digit,gap])


func _bandage() -> void:
	var arm := Gesture.new()
	add_child(arm)
	arm.set_process(false)
	arm._right = Hand.new()
	arm._right.mount(arm)
	arm._build_left()
	for fit in [.78,1.]:
		arm._wrap(.84,fit)
		var w := arm._right.wrist
		var point := arm._mirror.transform*arm._left.sleeve.transform*Vector3(.0,.038,.033)
		var tip := w.transform*w.get_bone_global_pose(3)*Vector3(.0,-.0067,-.013)
		check(tip.distance_to(point)<.00001,"left bandage contact at FOV scale %.2f" % fit)
	arm.free()


func _run() -> void:
	guard.begin("Grip87")
	var h := Hand.new()
	h.mount(self)
	_topology(h)
	_bandage()
	_wrap(h,13.4,29.5,60.5)
	_wrap(h,12.,25.,66.)
	_wrap(h,28.5,45.3,75.)
	var pen := preload("res://src/rendering/reply_pencil.gd").new()
	add_child(pen)
	_pencil(pen)
	var album := preload("res://src/rendering/keepsake_hands.gd").new()
	add_child(album)
	album.build(1)
	_pencil(album._grip)
	var tape := preload("res://src/rendering/tape_hands.gd").new()
	add_child(tape)
	tape.build(2)
	for pinch in [.0,.5,1.]:
		var target := Vector3(.033,.087,.013)
		tape.sample(target,1.,pinch)
		check(tape.tip_position().distance_to(target)<.00001,"recorder contact %.1f" % pinch)
	for i in 12:
		await get_tree().process_frame
	guard.end("Grip87")
	guard.finish(passes,failures)
