extends Node3D
## Contact geometry is evaluated in millimetres, independent of the camera.
const Hand := preload("res://src/player/hand_rig.gd")
const Cast := preload("res://src/rendering/cast_hand87.gd")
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


func _angle(w: Skeleton3D, joint: int) -> float:
	var a := w.get_bone_global_pose(joint).basis.z
	var b := w.get_bone_global_pose(joint+1).basis.z
	return rad_to_deg(a.angle_to(b))


func _writer(h: Hand, label: String) -> void:
	var w := h.wrist
	for i in 5:
		var j := 1+i*3
		var proximal := _angle(w,j)
		var distal := _angle(w,j+1)
		check(proximal<96. and distal<60., "%s digit %d flexion %.1f / %.1f" % [label,i,proximal,distal])
		if i<4:
			var a := w.get_bone_global_pose(j).basis.z
			var b := w.get_bone_global_pose(j+1).basis.z
			var c := w.get_bone_global_pose(j+2).basis.z
			var alignment := a.cross(b).normalized().dot(b.cross(c).normalized())
			check(alignment>.97,"%s digit %d hinge alignment %.3f" % [label,i,alignment])
		if i==2 or i==3:
			var point := w.transform*w.get_bone_global_pose(j+2)*Vector3(0.,0.,-Hand.LENGTH[i].z*.001)
			check(point.z>.004 and point.z<.009,"%s digit %d paper support %.2f mm" % [label,i,point.z*1000.])


func _stage() -> void:
	var h := Cast.new()
	h.page()
	h.place(self,Color(.42,.28,.19))
	var a := h.mesh.mesh.surface_get_arrays(0)
	var disp: PackedByteArray = a[Mesh.ARRAY_CUSTOM1]
	var turn: PackedByteArray = a[Mesh.ARRAY_CUSTOM2]
	var chart: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var relaxed := h._surface(1.)
	var rest := h._surface(.0)
	var distance := .0
	var angle := .0
	var active := 0
	for i in chart.size():
		if chart[i].y<.5 or chart[i].y>4.5:
			continue
		var v: Vector3 = (relaxed[Mesh.ARRAY_VERTEX][i]-rest[Mesh.ARRAY_VERTEX][i])*1000.
		var n: Vector3 = relaxed[Mesh.ARRAY_NORMAL][i]-rest[Mesh.ARRAY_NORMAL][i]
		for k in 3:
			distance = maxf(distance,absf(disp.decode_half(8*i+2*k)-v[k]))
			angle = maxf(angle,absf(turn.decode_half(8*i+2*k)-n[k]))
		if v.length()>.1:
			active += 1
	check(active>400 and distance<.05 and angle<.002,"per-vertex phase data %d, error %.4f mm / %.5f" % [active,distance,angle])
	var monotone := true
	var independent := true
	var prev := PackedFloat32Array([0.,0.,0.,0.])
	h.spread(.5,.2)
	var mark := h.openings93.duplicate()
	check(mark[0]-mark[3]>.14,"index leads little finger")
	for i in 65:
		var t := float(i)/64.
		h.spread(t,1.-t)
		for j in 4:
			monotone = monotone and h.openings93[j]>=prev[j] and h.openings93[j]<=1.
			prev[j] = h.openings93[j]
		independent = independent and is_equal_approx(h.openings93[4],1.-t)
	check(monotone and prev==PackedFloat32Array([1.,1.,1.,1.]),"monotone opening and exact end")
	check(independent and h.loads93[4]==1. and h.loads93[0]==.0,"independent thumb contact")
	h.spread(.5,.2)
	check(mark==h.openings93,"deterministic on seek")


func _run() -> void:
	guard.begin("Grips93")
	var pen := preload("res://src/rendering/reply_pencil.gd").new()
	add_child(pen)
	_writer(pen._write,"reply")
	var album := preload("res://src/rendering/keepsake_hands.gd").new()
	add_child(album)
	album.build(1)
	_writer(album._grip._write,"album")
	var tape := preload("res://src/rendering/tape_hands.gd").new()
	add_child(tape)
	tape.build(2)
	for pinch in [.0,.5,1.]:
		tape.sample(Vector3(.033,.087,.013),1.,pinch)
		for i in range(1,4):
			var pip := _angle(tape.hand.wrist,2+3*i-1)
			var dip := _angle(tape.hand.wrist,2+3*i)
			check(pip>75. and pip<95. and dip>34. and dip<48.,"pinch %.1f digit %d flexion %.1f / %.1f" % [pinch,i,pip,dip])
	_stage()
	for i in 12:
		await get_tree().process_frame
	guard.end("Grips93")
	guard.finish(passes,failures)
