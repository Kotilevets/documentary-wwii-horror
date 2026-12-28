extends RefCounted
## Transport the cuff orientation from the actual grip. The full terminal
## bone turns with the hand. Its proximal rings counter-rotate in bind
## space so the elbow keeps exactly the boundary used by the cloth solve.


class Grip:
	var span: float
	var across: Vector3
	var fingers: Vector3
	var effort: float
	var start := Vector3.ZERO
	var end := Vector3.ZERO
	var radius := .0
	var half := Vector3.ZERO
	var object := Transform3D.IDENTITY
	var inverse := Transform3D.IDENTITY
	var contacts := 0

	func _init(length: float, width_axis: Vector3, direction: Vector3, load_factor: float) -> void:
		span = length
		across = width_axis.normalized()
		fingers = direction.normalized()
		effort = clampf(load_factor,.0,1.)

	func rod(a: Vector3, b: Vector3, size: float) -> void:
		start = a
		end = b
		radius = size

	func box(frame: Transform3D, size: Vector3) -> void:
		object = frame
		inverse = frame.affine_inverse()
		half = size

	func repel(point: Vector3) -> Vector3:
		if radius>.0:
			var ray := end-start
			var centre := start+ray*clampf((point-start).dot(ray)/maxf(.000001,ray.length_squared()),.0,1.)
			var d := point-centre
			if d.length_squared()<radius*radius:
				contacts += 1
				return centre+(d.normalized() if d.length_squared()>1.0e-12 else Vector3.UP)*radius
		elif half.x>.0:
			var local := inverse*point
			var gap := half-local.abs()
			var k := gap.min_axis_index()
			if gap[k]>.0:
				contacts += 1
				local[k] = half[k]*(-1. if local[k]<.0 else 1.)
				return object*local
		return point


# A stream is a slice of the existing draw, never an additional mesh.
class Stream:
	var mesh: ArrayMesh
	var rest := PackedVector3Array()
	var normal := PackedVector3Array()
	var points := PackedVector3Array()
	var light := PackedInt32Array()
	var first := 0
	var columns := 0
	var offset := 0
	var stride := 0

	func bind(target: ArrayMesh, origin: int, n: int, count: int) -> void:
		if n<6 or count<2*n or count%n!=0 or target.get_surface_count()==0:
			return
		var data := target.surface_get_arrays(0)
		if not data[Mesh.ARRAY_VERTEX] is PackedVector3Array or not data[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			return
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var fmt := target.surface_get_format(0)
		var size := vertices.size()
		stride = RenderingServer.mesh_surface_get_format_normal_tangent_stride(fmt,size)
		if origin<0 or origin+count>size or stride not in [4,8] or \
				RenderingServer.mesh_surface_get_format_vertex_stride(fmt,size)!=12:
			return
		offset = RenderingServer.mesh_surface_get_format_offset(fmt,size,Mesh.ARRAY_NORMAL)+origin*stride
		mesh = target
		first = origin
		columns = n
		rest = vertices.slice(origin,origin+count)
		normal = normals.slice(origin,origin+count)
		points = rest.duplicate()
		light.resize(count*(stride>>2))

	func upload(neutral: float, twist: float, first_row: bool) -> void:
		var size := rest.size()
		for i in size:
			var j := i%columns
			var next := i+1 if j+1<columns else i+1-columns
			var prev := i-1 if j>0 else i-1+columns
			var a := i-columns if i>=columns else i
			var b := i+columns if i+columns<size else i
			var n := (points[next]-points[prev]).cross(points[b]-points[a])
			var ref := normal[i].rotated(Vector3.UP,-twist*(1.-smoothstep(.0,neutral,rest[i].y-rest[0].y)))
			if (first_row and i<columns) or n.length_squared()<1.0e-15:
				n = ref
			elif n.dot(ref)<.0:
				n = -n
			n = n.normalized()
			if n.is_zero_approx():
				n = Vector3.FORWARD
			var key := i*(stride>>2)
			var oct := n.octahedron_encode()
			light[key] = roundi(oct.x*65535.)|(roundi(oct.y*65535.)<<16)
			if stride==8:
				var tangent := n.cross(Vector3.UP if absf(n.y)<.96 else Vector3.RIGHT)
				oct = tangent.normalized().octahedron_encode()
				light[key+1] = roundi(oct.x*65535.)|(roundi(oct.y*.5*65535.)<<16)
		mesh.surface_update_vertex_region(0,12*first,points.to_byte_array())
		mesh.surface_update_vertex_region(0,offset,light.to_byte_array())


var fore := Stream.new()
var cuff := Stream.new()
var turn := .0
var contraction := .0
var compression := .0
var bulge := .0
var contacts := 0
var _roll := Basis.IDENTITY
var _turned := Basis.IDENTITY
var _flexor := Vector3.ZERO


func load_arm(upper: Transform3D, lower: Transform3D, grip: Grip) -> Vector3:
	var long_axis := upper.basis.y.normalized()
	var axis := lower.basis.y.normalized()
	var flex := .5*(1.-long_axis.dot(axis))
	var moment := sqrt(maxf(.0,1.-axis.y*axis.y))*grip.effort
	contraction = clampf(.68*flex+.28*moment+.23*grip.effort,.0,1.)
	# Wrist width is an unoriented line for mirrored hands. Its signed
	# double-angle product is continuous across the +/-90 degree cut.
	var neutral := lower.basis.orthonormalized()
	var width := neutral.transposed()*grip.across
	turn = -1.32*atan2(1.29*width.x*width.z,.29+width.x*width.x)
	_roll = Basis(Vector3.UP,turn)
	_turned = neutral*_roll
	# In the twisted wrist frame, the active flexors still face the
	# inside of the elbow. This vector fades at full extension.
	_flexor = _turned.transposed()*(-long_axis).slide(axis)
	return axis.slide(long_axis).normalized()*contraction


func finish(lower: Node3D, upper_length: float, grip: Grip, desk: float, bare: bool) -> void:
	if not fore.mesh:
		return
	lower.basis = Basis(_turned.x,lower.basis.y,_turned.z)
	var frame := lower.transform
	var back := frame.affine_inverse()
	var lean := _turned.transposed()*grip.fingers
	var palm := Basis.IDENTITY
	if bare:
		# Cross-sections at the wrist turn towards the metacarpals.
		# Match the palm's width line, choosing the nearest of its two
		# directions to prevent a half-turn on the mirrored hand.
		var width := (_turned.transposed()*grip.across).slide(lean).normalized()
		if width.x<.0: width = -width
		if not width.is_zero_approx() and not lean.is_zero_approx():
			palm = Basis(width,lean,width.cross(lean)).orthonormalized()
	var rim := fore.rest[0].y-upper_length
	var travel := maxf(.018,.804*grip.span-rim)
	compression = .0
	bulge = .0
	grip.contacts = 0
	for strip: Stream in [fore,cuff]:
		if not strip.mesh:
			continue
		var main := strip==fore
		var offset := upper_length if main else .0
		for i in strip.rest.size():
			var q := strip.rest[i]-Vector3.UP*offset
			var t := q.y/grip.span
			var free := smoothstep(.0,travel,q.y-rim) if main else 1.
			var angle := (free-1.)*turn
			var p := q.rotated(Vector3.UP,angle)
			if main and i<strip.columns:
				strip.points[i] = _roll.transposed()*q+Vector3.UP*offset
				continue
			# The flexor mass shortens on grip, disappearing above
			# the tendons. Roll and flexion recruit different fibres.
			var muscle := maxf(.0,1.-pow((t-.47)/.349,2.))
			var drive := (.071*contraction+.048*grip.effort+.024*absf(turn))
			var gain := drive*muscle*muscle*smoothstep(rim,rim+.047,q.y) if main else .0
			bulge = maxf(bulge,gain)
			if gain>.0:
				# The pronator crosses the forearm obliquely. Shift
				# tissue from the opposite side as the grip turns.
				var fibres := _flexor.rotated(Vector3.UP,(free-.5)*turn)
				var shift := gain*(.43 if bare else .21)*Vector2(q.x,q.z).length()
				p += fibres*shift
			p.x *= 1.+.74*gain
			p.z *= 1.+gain
			if bare and q.y>grip.span-.060:
				var radius := Vector3(p.x,.0,p.z)
				var span := q.y-grip.span
				var bend := smoothstep(-.060,.017,span)
				var wrist := Vector3.UP*grip.span
				var bridge := wrist+Basis.IDENTITY.slerp(palm,bend)*radius
				p = bridge+Vector3.UP.lerp(palm.y,smoothstep(-.024,.011,span))*span
			elif not bare:
				# Retract the edge on the side where the palm bends.
				# Both overlapping trim and sleeve see the same field.
				var edge := smoothstep(.75,.994,t)
				var press := maxf(.0,p.x*lean.x+p.z*lean.z)
				var pinch := minf(press*.42,.072*grip.span)*edge
				compression = maxf(compression,pinch)
				p.y -= pinch
			var at := frame*p
			var outside := grip.repel(at)
			if not bare:
				outside.y = maxf(outside.y,desk)
			if outside!=at:
				# Exact at shallow contact, bounded under extreme reaches.
				var correction := (outside-at).limit_length(.073*grip.span)
				var fraction := smoothstep(rim,rim+.043,q.y) if main else 1.
				p += back.basis*(correction*fraction)
			strip.points[i] = p+Vector3.UP*offset
		strip.upload(travel,turn if main else .0,main)
	contacts = grip.contacts
