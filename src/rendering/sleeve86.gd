extends RefCounted
## Quasi-static cloth around one moving elbow or knee. Solve in the actor's
## frame, relative to the hinge. The two hems are pinned to the existing loft.
## Recompute equilibrium from the current pose, including on scrubs and cuts.
const Elbow := preload("res://src/rendering/elbow106.gd")
const ROWS := 9
const SECTORS := 12
const LAST := (ROWS-1)*SECTORS
const SIZE := LAST+SECTORS
const TAU_STEP := TAU/SECTORS
var points := PackedVector3Array()
var _rest := PackedVector3Array()
var _norm := PackedVector3Array()
var _posed := PackedVector3Array()
var _centres := PackedVector3Array()
var _goal := PackedVector3Array()
var _vertical := PackedFloat32Array()
var _hoop := PackedFloat32Array()
var _bias := PackedFloat32Array()
var _bias_back := PackedFloat32Array()
var _start := 0
var _steps := 0
var _normal_offset := 0
var _stride := 0
var _bind := PackedVector3Array()
var _updated := PackedVector3Array()
var _lighting := PackedInt32Array()
var _uv := PackedVector2Array()
var _mesh: ArrayMesh
var _radius := .0
var _bare := false
var _gap := .0
var _desk := -INF
var _chest := Vector3.ZERO
var _axis := Vector3.UP
var _length := .0
var _torso := .0
var _parcel := false
var _inverse := Transform3D.IDENTITY
var _box := Transform3D.IDENTITY
var _last_a := Transform3D.IDENTITY
var _last_b := Transform3D.IDENTITY
var _last_chest := Transform3D.IDENTITY
var _last_prop := Transform3D.IDENTITY
var _arm := Vector2.ZERO
var _solved := false
var contacts := 0
var largest_fold := .0
var _left := PackedInt32Array()
var _right := PackedInt32Array()


func configure(mesh: ArrayMesh, start: int, first: int, steps: int, finish: int, radius: float, bare: bool) -> void:
	_mesh = mesh
	_start = start
	_steps = steps
	_radius = radius
	_bare = bare
	var array := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = array[Mesh.ARRAY_VERTEX]
	var fmt := mesh.surface_get_format(0)
	var n := verts.size()
	# Read the layout from RenderingServer. This path requires unpacked
	# XYZ and a separate octahedral normal+tangent stream.
	var v_stride := RenderingServer.mesh_surface_get_format_vertex_stride(fmt,n)
	_stride = RenderingServer.mesh_surface_get_format_normal_tangent_stride(fmt,n)
	_normal_offset = RenderingServer.mesh_surface_get_format_offset(fmt,n,Mesh.ARRAY_NORMAL)
	assert(v_stride==12 and _stride in [4,8] and _normal_offset>=12*n)
	_normal_offset += _start*_stride
	_bind = verts.slice(_start,_start+7*steps)
	_updated = _bind.duplicate()
	_lighting.resize(_bind.size()*(_stride>>2))
	_uv.resize(steps)
	for i in steps:
		var slot := float(i)*SECTORS/steps
		_uv[i] = Vector2(floorf(slot),slot-floorf(slot))
	for data: PackedVector3Array in [_rest,_norm,_posed,_goal,points]:
		data.resize(SIZE)
	for data: PackedFloat32Array in [_vertical,_hoop,_bias,_bias_back]:
		data.resize(SIZE)
	_centres.resize(ROWS)
	for row in ROWS:
		var origin := _start-first if row==0 else _start+mini(7,row-1)*steps
		var count := first if row==0 else finish if row==8 else steps
		_centres[row] = Vector3.ZERO
		for i in SECTORS:
			var k := row*SECTORS+i
			var q := float(i)*count/SECTORS
			var a := floori(q)
			_rest[k] = verts[origin+a].lerp(verts[origin+(a+1)%count],q-a)
			_centres[row] += _rest[k]/SECTORS
			_right.append(row*SECTORS+(i+1)%SECTORS)
			_left.append(row*SECTORS+(i+SECTORS-1)%SECTORS)
	for k in SIZE:
		_hoop[k] = _rest[k].distance_to(_rest[_right[k]])
		if k<LAST:
			_vertical[k] = _rest[k].distance_to(_rest[k+SECTORS])
			_bias[k] = _rest[k].distance_to(_rest[_right[k]+SECTORS])
			_bias_back[k] = _rest[_right[k]].distance_to(_rest[k+SECTORS])


# A rest-length projection. The endpoints of an edge need not move by
# equal amounts when one belongs to a pinned row.
func _edge(i: int, j: int, length: float, stiffness: float) -> void:
	var d := points[j]-points[i]
	var size := d.length()
	if size<.0001:
		return
	var shift := d*((1.-length/size)*stiffness)
	if i>=SECTORS:
		points[i] += shift
	if j<LAST:
		points[j] -= shift


func _contacts(body: Transform3D, pivot: Vector3, shoulder: Vector3, desk: float, parcel: Variant) -> void:
	_desk = desk-pivot.y
	_torso = .0
	if body!=Transform3D.IDENTITY:
		_axis = body.basis.y.normalized()
		var top := body.origin+_axis*(_axis.dot(shoulder-body.origin)-.041)
		_chest = top-pivot
		_length = _radius*5.2
		_torso = minf(shoulder.distance_to(top)*.76,2.12*_radius)
	_parcel = parcel!=null
	if _parcel:
		_box = parcel
		_box.origin -= pivot
		_inverse = _box.affine_inverse()


# Closest point on the tabletop, moving jacket and parcel. The wrist
# and buttons outside the simulated strip keep their authored transforms.
func _outside(p: Vector3) -> Vector3:
	if _torso>.0:
		var d := p-_chest
		d -= _axis*clampf(d.dot(_axis),-_length,.0)
		if d.length_squared()<_torso*_torso:
			p += d.normalized()*(_torso-d.length())
			contacts += 1
	if _parcel:
		var q := _inverse*p-Vector3(0.,.062,.0)
		var gap := Vector3(.098,.066,.070)-q.abs()
		if gap.x>.0 and gap.y>.0 and gap.z>.0:
			var index := gap.min_axis_index()
			q[index] += gap[index]*(-1. if q[index]<.0 else 1.)
			p = _box*(q+Vector3(0.,.062,.0))
			contacts += 1
	if p.y<_desk:
		p.y = _desk
		contacts += 1
	return p


func _fit(k: int, p: Vector3) -> Vector3:
	# Keep the cloth outside the limb and inside the available tailoring
	# allowance. This radial envelope also prevents neighbouring strips
	# passing through the centre of the joint at very acute angles.
	var normal := _norm[k]
	var excess := (p-_posed[k]).dot(normal)
	var shift := clampf(excess,-_gap,.174*_radius)
	p += normal*(shift-excess)
	return p if _bare else _outside(p)


func solve(frames: Array[Transform3D], upper: Transform3D, lower: Transform3D,
		body: Transform3D, desk: float, parcel: Variant, arm := Vector2.ZERO) -> void:
	var load_pose: Transform3D = Transform3D.IDENTITY if parcel==null else parcel
	if _solved and _arm==arm and _last_a==upper and _last_b==lower and _last_chest==body and _last_prop==load_pose and _parcel==(parcel!=null) and _desk==desk-lower.origin.y:
		return
	_arm = arm
	_last_a = upper
	_last_b = lower
	_last_chest = body
	_last_prop = load_pose
	_solved = true
	contacts = 0
	largest_fold = .0
	_contacts(body,lower.origin,upper.origin,desk,parcel)
	_gap = _radius*(.046 if _bare else .17)
	var axis := upper.basis.y.normalized().cross(lower.basis.y.normalized())
	var flat := axis.length()
	var turn := upper.basis.y.angle_to(lower.basis.y)
	var flex := .5-.5*cos(turn)
	axis = axis.normalized()
	for j in ROWS:
		var centre := frames[j]*_centres[j]
		for i in SECTORS:
			var k := j*SECTORS+i
			_posed[k] = frames[j]*_rest[k]
			_norm[k] = centre.direction_to(_posed[k])
			points[k] = _posed[k]
	# A shortened meridian has spare length. Recover it as alternating
	# buckles across the inner arc. The stretched outside remains smooth.
	for j in range(1,ROWS-1):
		var u := j*.125
		var zone := sin(u*PI)
		var tangent := frames[j].basis.y.normalized()
		var inner := axis.cross(tangent)
		for i in SECTORS:
			var k := SECTORS*j+i
			var material := _vertical[k]+_vertical[k-SECTORS]
			var run := _posed[k+SECTORS].distance_to(_posed[k-SECTORS])
			var slack := .5*sqrt(maxf(.0,material*material-run*run))
			var side := _norm[k].dot(inner)
			var room := smoothstep(-.55,.76,side)*zone*smoothstep(.0,.91,turn)
			var phase := j*2.54+.83*_norm[k].dot(axis)+.31*sin(TAU_STEP*i)
			var fold := room*minf(slack*.56,.16*_radius)*sin(phase)
			if _bare:
				fold = 0.
			var drape := Vector3.DOWN.slide(tangent)*(_radius*zone*.028*flat) if not _bare else Vector3.ZERO
			# On a tight bend, make the inside a bridge between the
			# two anchored rims before their rolling frames intersect.
			var bridge := smoothstep(1.02,2.07,turn)*smoothstep(.38,.97,side)
			var arc := _posed[i].lerp(_posed[LAST+i],u)
			_posed[k] = _posed[k].lerp(arc,bridge)
			if arm.x!=.0:
				var profile := Elbow.relief(u,_norm[k].dot(axis),side,flex,arm.y,arm.x,_bare)
				_posed[k] += _norm[k]*(_radius*profile)
			_goal[k] = _posed[k]+_norm[k]*fold+drape
			points[k] = _fit(k,_goal[k])
			largest_fold = maxf(largest_fold,absf(fold))
	for iteration in 2:
		for k in LAST:
			_edge(k,k+SECTORS,_vertical[k],.17)
			if k>=SECTORS:
				_edge(k,_right[k],_hoop[k],.24)
			var q := _right[k]+SECTORS
			_edge(k,q,_bias[k],.069)
			_edge(_right[k],k+SECTORS,_bias_back[k],.069)
		for k in range(SECTORS,LAST):
			var lap := (points[_right[k]]+points[_left[k]])-(_posed[_right[k]]+_posed[_left[k]])
			var local := _posed[k]+.5*lap
			var bend := points[k].lerp(local,.091).lerp(_goal[k],.42)
			points[k] = _fit(k,bend)
	_upload(frames)


# Displacements include the shoulder/forearm rotations. Undo them locally
# before uploading so the engine applies each skeleton transform just once.
func _upload(frames: Array[Transform3D]) -> void:
	var cursor := 0
	for j in range(1,ROWS-1):
		var inverse := frames[j].affine_inverse()
		for i in _steps:
			var u := _uv[i]
			var k := j*SECTORS+int(u.x)
			var right := _right[k]
			var coarse := points[k].lerp(points[right],u.y)
			var orig := frames[j]*(_rest[k].lerp(_rest[right],u.y))
			var at := frames[j]*_bind[cursor]+coarse-orig
			# Contact must hold between control points too. Recheck the
			# fine surface where it bows out past a control polygon.
			if not _bare:
				at = _outside(at)
			_updated[cursor] = inverse*at
			var along := (points[k+SECTORS]-points[k-SECTORS]).lerp(
					points[right+SECTORS]-points[right-SECTORS],u.y)
			var across := (points[right]-points[_left[k]]).lerp(points[_right[right]]-points[k],u.y)
			var normal := frames[j].basis.transposed()*(across.cross(along))
			if normal.is_zero_approx():
				normal = Vector3(_bind[cursor].x,.0,_bind[cursor].z)
			normal = normal.normalized()
			if normal.dot(Vector3(_bind[cursor].x,.0,_bind[cursor].z))<.0:
				normal = -normal
			var target := cursor*(_stride>>2)
			var oct := normal.octahedron_encode()
			_lighting[target] = roundi(oct.x*65535.)|(roundi(oct.y*65535.)<<16)
			if _stride==8:
				var tangent := normal.cross(Vector3.UP if absf(normal.y)<.96 else Vector3.RIGHT)
				oct = tangent.normalized().octahedron_encode()
				_lighting[target+1] = roundi(oct.x*65535.)|(roundi(oct.y*.5*65535.)<<16)
			cursor += 1
	_mesh.surface_update_vertex_region(0,12*_start,_updated.to_byte_array())
	_mesh.surface_update_vertex_region(0,_normal_offset,_lighting.to_byte_array())
