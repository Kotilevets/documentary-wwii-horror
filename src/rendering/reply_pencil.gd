extends Node3D
## Contact point is the origin of the writing hand. All dimensions in the grip
## and the pencil profiles are millimetres, in the flat sheet's local frame.
const Hand := preload("res://src/player/hand_rig.gd")
const SHAFT := Vector3(.535,-.646,.55)
# Joint guides in the sheet plane. Fit a shared flexion plane at the
# knuckle, then two hinges. The ring and little finger rest on the paper.
const GRIP := [
	[Vector3(23.12,-.66,51.65),Vector3(14.08,-1.27,31.60),Vector3(13.55,-9.46,16.72)],
	[Vector3(32.47,9.76,28.17),Vector3(22.49,-3.86,11.11),Vector3(22.42,-21.01,5.66)],
	[Vector3(43.63,10.19,18.77),Vector3(36.04,-6.86,7.12),Vector3(38.33,-23.69,6.37)],
	[Vector3(61.30,10.10,15.78),Vector3(57.04,-3.32,6.25),Vector3(61.41,-17.67,5.99)],
	[Vector3(46.01,-61.31,33.06),Vector3(25.17,-50.30,28.53),Vector3(13.01,-34.66,25.82)]
]
const PRESS := [
	[Vector3(155,-24,14),Vector3(148,-4,10),Vector3(142,11,5)],
	[Vector3(173,-12,15),Vector3(167,12,10),Vector3(164,30,5)],
	[Vector3(195,-14,15),Vector3(192,7,10),Vector3(190,26,6)],
	[Vector3(211,-18,14),Vector3(211,-3,9),Vector3(212,13,5)],
	[Vector3(161,-93,19),Vector3(145,-76,14),Vector3(138,-57,8)]
]
var pencil := Node3D.new()
var left := Node3D.new()
var right := Node3D.new()
var _pin := Hand.new()
var _write := Hand.new()


func _ready() -> void:
	add_child(right)
	add_child(left)
	right.add_child(pencil)
	pencil.name = "GraphitePoint"
	pencil.basis = Basis.looking_at(-SHAFT,Vector3.UP)
	_carve()
	_write.mount(right)
	var mirror := Node3D.new()
	left.add_child(mirror)
	mirror.scale.x = -1.
	_pin.mount(mirror,_write)
	_write.wrist.basis = Basis.looking_at(Vector3(-.659,.752,.02),Vector3.BACK)*Basis(Vector3.BACK,-.43)
	_write.wrist.position = Vector3(.10587,-.06342,.04187)
	_pin.wrist.basis = Basis.looking_at(Vector3(-.352,.936,-.19),Vector3.BACK)*Basis(Vector3.BACK,.06)
	_pin.wrist.position = Vector3(.215,-.109,.034)
	_place(_write,GRIP)
	_place(_pin,PRESS)
	_write.shade_prop(pencil)
	_pin.touch_surface(_pin.wrist.transform.affine_inverse()*Vector3.ZERO,
			_pin.wrist.basis.inverse()*Vector3.BACK,.81)
	_pin.aim_sleeve(Vector3(.369,-.531,.142))
	sample(Vector3.ZERO,0.,true)


func _place(rig: Hand, targets: Array) -> void:
	var wrist := rig.wrist
	for digit in 5:
		var parent := wrist.basis
		var point: Vector3 = wrist.transform*(Hand.BASE[digit]*.001)
		# Transport the width axis with each joint. A bent nail still faces
		# away from the pad, even where a fingertip curls under the palm.
		var side := parent.x
		if rig==_write and digit<4:
			var p: Vector3 = targets[digit][0]*.001
			var q: Vector3 = targets[digit][1]*.001
			side = (q-p).cross(p-point).normalized()
		for i in 3:
			var dir := point.direction_to(targets[digit][i]*.001)
			if digit==4 and i==0:
				side = dir.cross(Vector3.BACK).normalized()
			var bone := Basis.looking_at(dir,side.cross(dir))
			wrist.set_bone_pose_rotation(1+digit*3+i,(parent.inverse()*bone).get_rotation_quaternion())
			point += dir*Hand.LENGTH[digit][i]*.001
			parent = bone
			side = bone.x


	if rig==_write:
		_fit_pencil()


# Rotate the two outer links as a unit about the PIP in pencil space.
# The knuckle and pencil point stay fixed. Distance is to the pencil
# axis minus the painted wood and the local finger pad, all in mm.
func _fit_pencil() -> void:
	var w := _write.wrist
	var base := pencil.transform.affine_inverse()*w.transform
	var frame := base.affine_inverse()
	_write.touch_axis(frame.origin,frame.basis.z,.00395,1.)
	for digit in [0,1,4]:
		var j: int = 1+3*digit
		var proximal := base*w.get_bone_global_pose(j)
		var hinge := base*w.get_bone_global_pose(j+1)
		var tip := base*w.get_bone_global_pose(j+2)
		var rot := Basis.IDENTITY
		var pivot := hinge.origin*1000.
		var reach := (tip.origin-hinge.origin)*1000.
		for step in 5:
			var gap := INF
			var move := Vector3.ZERO
			for i in 12:
				var u := float(i)/11.
				var a: Vector3 = rot*(reach-tip.basis.z*(u*Hand.LENGTH[digit].z))
				var p := pivot+a
				var offset := Vector3(p.x,p.y,.0)
				var pad: float = Hand.WIDTH[digit]*(.822-.749*smoothstep(.71,1.,u))
				var separation := offset.length()-3.95-pad
				if separation<gap:
					gap = separation
					move = a.cross(offset.normalized())
			if absf(gap)<.06 or move.length_squared()<.001:
				break
			var d := clampf(-gap/move.length(),-.12,.12)
			rot = Basis(move.normalized(),d)*rot
		var relative := proximal.basis.inverse()*rot*hinge.basis
		w.set_bone_pose_rotation(j+1,relative.orthonormalized().get_rotation_quaternion())


func sample(tip: Vector3, clock: float, still: bool) -> void:
	# Frequency response of the grip to two writing strokes.
	var yaw := .0
	if not still:
		for rate: float in [2.9,6.7]:
			var r := .036*rate
			var amplitude := .023 if rate<4. else .013
			yaw+=amplitude*sin(clock*rate-2.*atan(r))/(1.+r*r)
	# Roll the whole grip about the lead, never sliding the point across ink.
	right.transform = Transform3D(Basis(Vector3.BACK,yaw-1.13*tip.x-.34*tip.y),tip)
	_write.aim_sleeve(right.transform.affine_inverse()*Vector3(.312,-.388,.164))


func _carve() -> void:
	var body := MeshInstance3D.new()
	pencil.add_child(body)
	body.name = "BlueCedar"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Six lacquered faces with worn corners. Each cut of the knife ends
	# at a different height. The blunt end still shows a dot of graphite.
	for face in 6:
		var a := Vector2.from_angle(face*PI/3.)
		var b := Vector2.from_angle((face+1)*PI/3.)
		var first := _profile(a,face,0.)
		for j in 12:
			var u := float(j+1)/12.
			var last := _profile(a.lerp(b,u),face,u)
			var wood := Color("e6ba80")*(.87+.09*sin(36.*u+face*4.))
			var blue := Color("24669a")*(.9+.11*cos(5.1*face+u*3.))
			var lead := Color("262633")
			var rubbed := blue.lerp(wood,.55 if j==0 or j==11 else .06)
			var colors := [lead,lead,wood,wood.lightened(.12),rubbed,blue,rubbed,Color("c39348"),
					blue,wood.darkened(.22),wood,lead]
			for i in colors.size():
				var p := first[i]
				var q := last[i]
				var r := first[i+1]
				var s := last[i+1]
				var normal := (q-p).cross(r-p).normalized()
				st.set_color(colors[i])
				st.set_normal(normal)
				for v: Vector3 in [p,r,q,q,r,s]:
					st.add_vertex(v*.001)
			first = last
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .62
	st.set_material(mat)
	body.mesh = st.commit()


func _profile(radial: Vector2, face: int, f: float) -> PackedVector3Array:
	var p := Vector3(radial.x,radial.y,0.)
	var theta := (face+f)*PI/3.
	var chip := absf(sin(29.*theta)+.5*sin(37.*theta))
	var cut := 15.4+1.12*cos(theta*6.)+1.37*sin(5.*theta)+.45*chip
	var end := 86.+.68*cos(theta*3.)-.81*chip
	return PackedVector3Array([p*.05,p*.63+Vector3.BACK*1.6,p*1.23+Vector3.BACK*4.2,
			p*3.84+Vector3.BACK*(cut-1.),p*4.13+Vector3.BACK*cut,
			p*4.17+Vector3.BACK*(cut+.41+1.71*chip),p*4.17+Vector3.BACK*(71.-2.4*chip),
			p*4.17+Vector3.BACK*75.,p*4.17+Vector3.BACK*76.5,p*4.13+Vector3.BACK*end,
			p*3.71+Vector3.BACK*(end+.85),p*1.23+Vector3.BACK*86.82,p*.03+Vector3.BACK*86.88])
