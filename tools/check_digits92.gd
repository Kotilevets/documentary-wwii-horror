extends Node3D
## Geometric tests on the skinned hand and staged relative blend shapes.
const PlayerHand := preload("res://src/player/hand_rig.gd")
const CastHand := preload("res://src/rendering/cast_hand87.gd")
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


func _scan(a: Array, pts: PackedVector3Array, n: int, player: bool, tag: String) -> void:
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var zones: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var count := 0
	var nails := 0
	var reverse := 0
	var digits := 0
	var non_finite := false
	var minimum := INF
	var total := 0
	var center := Vector3.ZERO
	var i := 0
	while i<pts.size():
		if zones[i].y<.5:
			i+=1
			continue
		var point := Vector3.ZERO
		for j in n:
			point += pts[i+j]
		point/=n
		var digit := roundi(zones[i].y)-1
		var t := zones[i].x
		if player:
			var lengths: Vector3 = PlayerHand.LENGTH[digit]
			t = minf(1.,uv[i].y/lengths.x)+clampf((uv[i].y-lengths.x)/lengths.y,.0,1.)+maxf(.0,(uv[i].y-lengths.x-lengths.y)/lengths.z)*1.36
		if t>2.42 and t<3.12:
			nails += 1
		if i>0 and zones[i-1].y!=zones[i].y:
			count += 1
		elif t>.15 and t<3.1:
			var axis := center.direction_to(point)
			for j in n:
				var p := pts[i+j]
				var delta := p-pts[i-n+j]
				non_finite = non_finite or not p.is_finite()
				var rate := delta.dot(axis)/maxf(.0000001,point.distance_to(center))
				total+=1
				minimum=minf(rate,minimum)
				if rate<-.001:
					reverse+=1
					digits |= 1<<digit
		center=point
		i+=n
	if reverse:
		print(tag," samples ",total," min ",minimum," reversed ",reverse," affected digits ",digits)
	check(count==5 and not non_finite and nails>=25,tag+" complete")
	check(total>2000 and reverse==0 and minimum>.0,tag+" forward progression along each phalanx")


func _player() -> void:
	var h := PlayerHand.new()
	h.mount(self)
	var a := h.skin.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var zones: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	_scan(a,pos,PlayerHand.SIDES,true,"rest")
	for bend: float in [.55,1.]:
		h.pose(Vector4.ONE*bend,bend,.2)
		h._sample_pads()
		var skin: Array[Transform3D] = []
		for i in 16:
			skin.append(h.wrist.get_bone_global_pose(i)*h.skin.skin.get_bind_pose(i))
		var posed := pos.duplicate()
		for i in pos.size():
			var digit := roundi(zones[i].y)-1
			if digit<0:
				continue
			var p := Vector3.ZERO
			for j in 2:
				var k := 4*i+j
				p+=(skin[bones[k]]*pos[i])*weights[k]
			if zones[i].x>.0:
				var lengths: Vector3 = PlayerHand.LENGTH[digit]
				var pip := uv[i].y<lengths.x+.5*lengths.y
				var h92 := h._hinges92[2*digit+int(not pip)]
				var d := (uv[i].y-lengths.x-(.0 if pip else lengths.y))/(6.7 if pip else 4.5)
				var fall := maxf(.0,1.-d*d)
				p += Vector3(h92.x,h92.y,h92.z)*(.001*fall*fall*zones[i].x*h92.w)
			posed[i]=p
		_scan(a,posed,PlayerHand.SIDES,true,"player %.2f"%bend)


func _cast(fine: bool, which: String) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var h := CastHand.new()
	if which in ["open","bundle","breakfast"]:
		h.call(which,1.)
	elif which in ["linen","dishes"]:
		h.dishes(1.,which=="linen")
	else:
		h.call(which)
	h.place(holder,Color(.42,.28,.19),fine)
	var m := h.mesh.mesh as ArrayMesh
	var a := m.surface_get_arrays(0)
	var shapes := m.surface_get_blend_shape_arrays(0)
	for release: float in [.0,.5,1.]:
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX].duplicate()
		for c in shapes:
			var delta: PackedVector3Array = c[Mesh.ARRAY_VERTEX]
			for i in points.size():
				points[i]+=delta[i]*release
		_scan(a,points,32 if fine else 20,false,"%s/%s/%.1f"%[which,fine,release])
	holder.free()


func _run() -> void:
	guard.begin("Digits92")
	_player()
	for fine in [true,false]:
		for pose in ["open","point","page","pole","write","map_grip","handset","bundle","linen","dishes","breakfast"]:
			_cast(fine,pose)
	guard.end("Digits92")
	guard.finish(passes,failures)
