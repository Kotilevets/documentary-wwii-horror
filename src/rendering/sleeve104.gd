extends RefCounted
## The cap is sewn into the yoke. Only the cloth below it can follow the
## humerus freely. Its last ring stays with the existing elbow solver.
var _mesh: ArrayMesh
var _bind := PackedVector3Array()
var _normal := PackedVector3Array()
var _columns := 0
var _stride := 0
var _offset := 0
var _light := PackedInt32Array()
var _radius := .0
var _length := .0
var _pose := Transform3D.IDENTITY
var _solved := false
var points := PackedVector3Array()
var contacts := 0
var strain := Vector3.ZERO
var shortening := .0


# Swing from the hanging arm. A shortest arc from +Y flips the seam
# for a hanging hand passing directly under the shoulder. Carry the
# sleeve's angular coordinate past the elbow all the way to the cuff.
static func align(upper: Node3D, fore: Node3D, chest: Transform3D) -> void:
	var down := upper.basis.y
	var out := fore.basis.y
	if down.length_squared()<.0001 or out.length_squared()<.0001:
		return
	var body := chest.basis.orthonormalized()
	var hang := body*Basis(Vector3.LEFT,Vector3.DOWN,Vector3.BACK)
	var start := Basis(Quaternion(hang.y,down.normalized()))*hang
	var end := Basis(Quaternion(down.normalized(),out.normalized()))*start
	upper.basis = Basis(start.x,down,start.z)
	fore.basis = Basis(end.x,out,end.z)


# Swivel the elbow on its exact two-link circle if the sleeve would
# enter the rib cage. A tangent step eases into contact, respects the desk
# and never moves the shoulder, held object or wrist.
static func clear_ribs(start: Vector3, elbow: Vector3, wrist: Vector3,
		body: Transform3D, radius: float, desk := -INF) -> Vector3:
	var local := body.affine_inverse()
	var root := local*start
	var center := Vector3(-.061,0.,-.039) if root.y>.8 else Vector3.ZERO
	var side := signf(root.x-center.x)
	var width := absf(root.x-center.x)+.85*radius
	var axis := start.direction_to(wrist)
	var arm := elbow-start
	var radial := arm.slide(axis)
	if radial.length()<.012 or axis.is_zero_approx():
		return elbow
	var point := local*elbow-center
	var limit := width*sqrt(maxf(.0,1.-pow(point.z/(.79*width),2.)))
	if limit<=.0 or point.x*side>=limit:
		return elbow
	var tangent := body.basis.x.dot(axis.cross(radial))*side
	var turn := clampf((limit-point.x*side)*tangent/(tangent*tangent+.00041),-.38,.38)
	# The arc length bounds the largest possible vertical drop. Reduce
	# the allowed swivel continuously as contact with the desk approaches.
	if is_finite(desk):
		var allowance := maxf(.0,elbow.y-desk-radius)/radial.length()
		turn = clampf(turn,-allowance,allowance)
	var adjusted := elbow+radial.rotated(axis,turn)-radial
	return adjusted if side*(body.basis.x.dot(adjusted-elbow))>.0 else elbow


func bind(mesh: ArrayMesh, columns: int, total: int) -> void:
	if total<columns*4 or columns<8 or total%columns!=0:
		return
	var data := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var norm: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var fmt := mesh.surface_get_format(0)
	_stride = RenderingServer.mesh_surface_get_format_normal_tangent_stride(fmt,v.size())
	_offset = RenderingServer.mesh_surface_get_format_offset(fmt,v.size(),Mesh.ARRAY_NORMAL)
	if RenderingServer.mesh_surface_get_format_vertex_stride(fmt,v.size())!=12 or _stride not in [4,8]:
		return
	# Rolled sleeves have their own continuous panel above the skin.
	# Leave space for one untouched ring ahead of the roll or joint.
	while total>columns*4 and v[total-2*columns].y>.18:
		total -= columns
	_length = minf(.178,v[total-columns].y-.005)
	if _length<.05:
		return
	_mesh = mesh
	_columns = columns
	_bind = v.slice(0,total)
	_normal = norm.slice(0,total)
	points = _bind.duplicate()
	_light.resize(total*(_stride>>2))
	for q in _bind:
		_radius = maxf(_radius,Vector2(q.x,q.z).length())


func fit(upper: Transform3D, chest: Transform3D, force := Vector3.ZERO) -> void:
	if not _mesh:
		return
	var frame := chest.affine_inverse()*upper
	if _solved and frame==_pose and force==strain:
		return
	_pose = frame
	strain = force
	shortening = clampf(force.length(),.0,1.)
	_solved = true
	var back := frame.basis.inverse()
	var pivot := frame.origin
	# The seated mother carries a child on an offset torso.
	var centre := Vector3(-.061,0.,-.039) if pivot.y>.8 else Vector3.ZERO
	var side := signf(pivot.x-centre.x)
	var width := maxf(.094,absf(pivot.x-centre.x))
	var depth := .73*width
	var axis := frame.basis.y.normalized()
	var lift := smoothstep(-.98,.16,axis.y)
	var forward := absf(axis.z)
	contacts = 0
	for i in _bind.size()-_columns:
		var q := _bind[i]
		var p := frame.basis*q
		# The belly of the biceps draws toward the shoulder as the
		# elbow closes. Leave both insertions and the elbow rim fixed.
		if shortening>.001:
			var u := q.y/_length
			var wave := maxf(.0,1.-pow((u-.674+.096*shortening)/.329,2.))
			var radial := p-axis*p.dot(axis)
			var front := maxf(.0,radial.normalized().dot(force))
			var swell := wave*wave*(.032*shortening+.085*front)
			p += radial*swell-axis*(.026*_length*wave*wave*shortening)
		var cap := 1.-smoothstep(-.38*_radius,.93*_radius,q.y)
		var outside := smoothstep(-.51,.76,side*p.x/_radius)
		# Sink the medial top seam under the jacket. The lateral fibres
		# roll down the shoulder, with a shallower slope as the arm lifts.
		p.x -= side*_radius*cap*(.16+.085*lift+.052*forward)
		p.y -= _radius*cap*(.048+.205*outside)*(1.-.55*lift)
		p.z -= cap*(.085*p.z+.067*_radius*axis.z)
		# Compress the inner folds against an elliptical rib cage. Taper
		# to both the hidden seam allowance and the fixed elbow ring.
		var free := smoothstep(.16*_radius,_radius,q.y)*(1.-smoothstep(.65*_length,_length,q.y))
		if free>.0:
			var d := pivot+p-centre
			var shell := Vector2(d.x/width,d.z/depth)
			var gap := shell.length()
			if gap<1. and gap>.01:
				var contact := Vector2(shell.x/width,shell.y/depth).normalized()
				var push := minf(.34*_radius,(1.-gap)*depth)*free
				p.x += contact.x*push
				p.z += contact.y*push
				contacts += 1
		points[i] = back*p if q.y<_length else q
	_upload()


func _upload() -> void:
	# Use the new meridians and circumferences for specular continuity.
	# Keep the shoulders, cuff and elbow on separate upload ranges.
	var size := points.size()-_columns
	for i in size:
		var j := i%_columns
		var a := i+1 if j+1<_columns else i+1-_columns
		var b := i-1 if j>0 else i-1+_columns
		var before := i-_columns if i>=_columns else i
		var n := (points[a]-points[b]).cross(points[i+_columns]-points[before])
		n = n.normalized() if n.length_squared()>1.0e-15 else _normal[i]
		if n.dot(_normal[i])<.0:
			n = -n
		var key := i*(_stride>>2)
		var oct := n.octahedron_encode()
		_light[key] = roundi(oct.x*65535.)|(roundi(oct.y*65535.)<<16)
		if _stride==8:
			var t := n.cross(Vector3.UP if absf(n.y)<.96 else Vector3.RIGHT)
			oct = t.normalized().octahedron_encode()
			_light[key+1] = roundi(oct.x*65535.)|(roundi(oct.y*.5*65535.)<<16)
	_mesh.surface_update_vertex_region(0,0,points.slice(0,size).to_byte_array())
	_mesh.surface_update_vertex_region(0,_offset,_light.slice(0,size*(_stride>>2)).to_byte_array())
