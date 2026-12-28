extends RefCounted
## Contact projection in wrist space, metres. Each pose starts from the
## authored rotations. Only the local flexion hinges are allowed to move.
const Hand := preload("res://src/player/hand_rig.gd")
const HALF := Vector2(.075,.0525)
const MAX_TURN := Vector3(.38,.31,.16)
const WEIGHT := Vector3(.83,1.,.51)


static func sheet(hand: Hand, paper: Transform3D, amount: float) -> void:
	# Two folds of the letter. Thumb and four fingertips must stay on
	# opposite sides, but the proximal thumb may pass around the edge.
	var centre := paper.translated_local(Vector3(.0,.0,.0007))
	_fit(hand,centre,Vector3.ZERO,amount)
	hand.touch_surface(centre.origin,centre.basis.z,amount,true)


static func cradle(hand: Hand, center: Vector3, radii: Vector3, amount: float, frame := Basis.IDENTITY) -> void:
	# Rotate the contact surface with the toy, preserving the reflection
	# in the second wrist.
	var axes := hand.wrist.basis.orthonormalized().transposed()*frame
	_fit(hand,Transform3D(axes,center),radii,amount)
	hand.touch_oval(center,radii,amount,axes)


static func _fit(hand: Hand, frame: Transform3D, radii: Vector3, amount: float) -> void:
	if amount<=.0: return
	var solver = new()
	solver._local = frame.affine_inverse()
	solver._radii = radii
	solver._page = radii==Vector3.ZERO
	for digit in 5:
		solver._constrain(hand.wrist,digit,amount)


var _local := Transform3D.IDENTITY
var _radii := Vector3.ONE
var _page := false
var _original: Array[Quaternion] = [Quaternion.IDENTITY,Quaternion.IDENTITY,Quaternion.IDENTITY]
var _joint := PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var _axis := PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var _normal := Vector3.ZERO
var _pad := Vector3.ZERO
var _gap := INF
var _last := 0


func _sample(p: Vector3, radius: float, link: int, thumb: bool) -> void:
	var local := _local*p
	var distance := .0
	var n := Vector3.ZERO
	if _page:
		if absf(local.x)>HALF.x or absf(local.y)>HALF.y: return
		var side := 1. if thumb else -1.
		distance = local.z*side-.00217
		n.z = side
	else:
		var q := local/_radii
		var gradient := q/_radii
		var length := gradient.length()
		if length<.00001: return
		n = gradient/length
		var rho := q.length()
		distance = (rho-1.)*rho/length
	if distance-radius<_gap:
		_gap = distance-radius
		_pad = p
		_normal = _local.basis.transposed()*n
		_last = link


func _contact(digit: int, angles: Vector3) -> float:
	_gap = INF
	var p: Vector3 = Hand.BASE[digit]*.001
	var rotation := Basis.IDENTITY
	var r: float = Hand.WIDTH[digit]*.001
	for j in 3:
		rotation = rotation*Basis(_original[j]*Quaternion(Vector3.RIGHT,angles[j]))
		_joint[j] = p
		_axis[j] = rotation.x
		var delta: Vector3 = -rotation.z*(Hand.LENGTH[digit][j]*.001)
		# Include the shafts as well as the volar pads. A bent finger
		# may touch at the middle joint before the nail reaches the toy.
		_sample(p+.47*delta,r*(.90-.065*j),j,digit==4)
		_sample(p+.77*delta,r*(.89-.082*j),j,digit==4)
		_sample(p+delta,r*(.94 if j==0 else .84 if j==1 else .27),j,digit==4)
		p += delta
	return _gap


func _constrain(wrist: Skeleton3D, digit: int, amount: float) -> void:
	var first := 1+3*digit
	for i in 3: _original[i]=wrist.get_bone_pose_rotation(first+i)
	var angles := Vector3.ZERO
	var initial := _contact(digit,angles)
	if initial>.018: return
	var best := angles
	var residual := absf(initial+.0003)
	for iteration in 7:
		if residual<.00010: break
		# Damped projection of the closest pad along the support normal.
		# A correction at a distal pad is shared by all upstream hinges.
		var slope := Vector3.ZERO
		for j in _last+1:
			slope[j]=_axis[j].cross(_pad-_joint[j]).dot(_normal)
		var weighted := slope*WEIGHT
		var correction := weighted*(-(_gap+.0003)/(slope.dot(weighted)+.000009))
		angles = (angles+correction.limit_length(.105)).clamp(-MAX_TURN,MAX_TURN)
		if digit!=4:
			for j in 3:
				var rest := _original[j].get_euler().x
				var limit := 1. if j==2 else 1.51
				angles[j]=clampf(angles[j],-limit-rest,.035-rest)
		var gap := _contact(digit,angles)
		if not is_finite(gap): break
		if absf(gap+.0003)<residual:
			residual=absf(gap+.0003)
			best=angles
	var strength := smoothstep(.0,.83,amount)*(1.-smoothstep(.012,.018,initial))
	for i in 3:
		wrist.set_bone_pose_rotation(first+i,_original[i]*Quaternion(Vector3.RIGHT,best[i]*strength))
