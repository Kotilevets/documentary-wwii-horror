extends RefCounted
## Rest-space sections shared by crowd and close-up stage hands.
## Phase 1 and 2 mark the interphalangeal hinges, 3 the authored end.
## Offsets at the nail and fingertip are fractions of the finger radius.

const PHASE := [.0,.22,.46,.66,.79,.875,.94,1.,1.074,1.18,1.34,1.5,1.68,1.82,
		1.91,1.965,2.,2.08,2.18,2.29,2.37,2.44,2.55,2.71,2.87,2.965,3.,3.055,
		3.115,3.18,3.245,3.303,3.36]
const RADII := [.975,.925,.865,.848,.862,.896,.926,.94,.916,.864,.819,.795,
		.789,.811,.837,.857,.864,.84,.795,.771,.762,.756,.753,.752,.745,.729,
		.72,.694,.643,.554,.431,.265,.042]
# Preserve the hinges and the nail outline when switching to the street mesh.
const LOW := [0,2,4,7,9,11,13,16,18,20,23,26,28,30,32]
const FINE_SIDES := 20
const LOW_SIDES := 8
static var _sections := {}

var phase := PackedFloat32Array()
var frames: Array[Basis] = []
var points := PackedVector3Array()
var radii := PackedFloat32Array()
var _inner := PackedVector3Array()
var _limit := PackedFloat32Array()


# X and Z offsets, nail mask and crease shading. The folds narrow only
# on the inside of the finger. Opposite them the extensor rides over bone.
static func _slice(t: float, size: float, x: float, z: float, thumb: bool, glove: bool) -> Vector4:
	var palm := maxf(-z,.0)
	var back := maxf(z,.0)
	var fold := minf(absf(t-.94),absf(t-1.955))
	var hinge := minf(absf(t-1.),absf(t-2.))
	var joint := 1.-smoothstep(.0,.211,hinge)
	var furrow := 1.-smoothstep(.0,.093,fold)
	var pad := smoothstep(2.07,2.65,t)*(1.-smoothstep(2.91,3.35,t))
	var bulge := .078*(1.-smoothstep(.0,.45,absf(t-1.49)))+.162*pad
	var width := size*x*(1.+(.069+.032*pad)*z*z)
	var depth := size*z*(.96+.054*x*x)
	depth += size*(.079*joint*back*back-(.067+bulge)*palm*palm)
	if not glove:
		depth += size*(.114*furrow*palm*palm-.027*furrow*back)
		width *= 1.-.023*furrow
	if thumb:
		width *= 1.042
		depth -= size*(.043*palm+.029*pad)
	# Roll from nail bed to lateral fold. The distal rim stands slightly
	# proud of the plate before the pulp closes over the tip.
	var nail := .0
	if not glove and z>.0 and t>2.29 and t<3.19:
		var margin := .785 if thumb else .744
		var arc := absf(x)/margin
		var root := 2.343+.123*arc*arc
		var edge := 3.087-.076*arc*arc
		var mask := smoothstep(root-.075,root+.058,t)*(1.-smoothstep(edge-.037,edge+.061,t))
		mask *= 1.-smoothstep(.89,1.19,arc)
		var plate := .708-.184*x*x-.047*pow(t-2.59,2.)
		plate += .029*smoothstep(2.93,3.057,t)
		var fold_lip := smoothstep(.67,.87,arc)*(1.-smoothstep(.87,1.18,arc))
		depth = lerpf(depth,plate-.039*fold_lip,mask)
		nail = float(t>=root and t<=edge and arc<=1.)
	var shadow := furrow*(.075+.126*palm)+.039*joint*back
	return Vector4(width,depth,nail,shadow)


# Cache unit sections only. Contact and handedness are instance-specific.
static func sections(fine: bool, thumb: bool, glove: bool, root: bool) -> PackedVector4Array:
	var key := int(fine)+2*int(thumb)+4*int(glove)+8*int(root)
	if _sections.has(key):
		return _sections[key]
	var count := FINE_SIDES if fine else LOW_SIDES
	var data := PackedVector4Array()
	for j in range(-1 if root else 0,PHASE.size()):
		if j>=0 and not fine and j not in LOW: continue
		var t: float = -.27 if j<0 else PHASE[j]
		var r: float = .65 if j<0 else RADII[j]
		for i in count:
			var a := TAU*i/count
			data.append(_slice(t,r,sin(a),cos(a),thumb,glove))
	_sections[key]=data
	return data


func _init(path: PackedVector3Array, radius: float, dorsal: Vector3, fine: bool, root := false) -> void:
	var spans := PackedFloat32Array()
	var axes := PackedVector3Array()
	for k in 3:
		var step := path[k+1]-path[k]
		spans.append(step.length())
		axes.append(step.normalized())
	var angles := Vector2(axes[0].angle_to(axes[1]),axes[1].angle_to(axes[2]))
	var trims := Vector2.ZERO
	for k in 2:
		var space := minf(spans[k],spans[k+1])
		trims[k] = minf(.46*space,maxf(.244*space,radius*1.08*tan(.5*angles[k])))
	for j in range(-1 if root else 0,PHASE.size()):
		if j>=0 and not fine and j not in LOW: continue
		var t: float = -.27 if j<0 else PHASE[j]
		phase.append(t)
		radii.append(radius*(.65 if j<0 else float(RADII[j])))
		var k := clampi(floori(t),0,2)
		var tangent := axes[k]
		var point := path[k].lerp(path[k+1],t-k)
		var inward := Vector3.ZERO
		var limit := INF
		if t>3.:
			# Elliptic cap, preserving the original reach on short fingers.
			var u := (t-3.)/.36
			point = path[3]+tangent*radius*.688*u
		elif t>.5 and t<2.5:
			var h := roundi(t)
			var theta := angles[h-1]
			var trim := trims[h-1]
			var d := (t-h)*spans[k]
			if theta>.001 and absf(d)<trim:
				# Circular fillet, tangent to both straight phalanges. Its
				# centre of curvature is the bound for the palmar surface.
				var a := axes[h-1]
				var b := axes[h].slide(a).normalized()
				var angle := .5*theta*(1.+d/trim)
				var arc_r := trim/tan(.5*theta)
				point = path[h]-a*trim+(a*sin(angle)+b*(1.-cos(angle)))*arc_r
				tangent = a*cos(angle)+b*sin(angle)
				inward = b*cos(angle)-a*sin(angle)
				limit = arc_r*.935
		points.append(point)
		_inner.append(inward)
		_limit.append(limit)
		frames.append(Basis(Vector3.ZERO,tangent,Vector3.ZERO))
	# Keep the dorsal direction fixed at the nail for posed stage hands
	# and at the palm for street grips. Parallel transport avoids flips.
	var j0 := 0 if root else frames.size()-1
	var dir := frames[j0].y
	var normal := dorsal.slide(dir).normalized()
	if normal.length_squared()<.2:
		normal = dir.cross(Vector3.UP if absf(dir.y)<.8 else Vector3.RIGHT).normalized()
	for i in frames.size():
		var j := i if root else j0-i
		var ray := frames[j].y
		normal = Basis(Quaternion(dir,ray))*normal
		dir = ray
		frames[j] = Basis(ray.cross(normal),ray,normal)


func offset(j: int, shape: Vector4, radius: float) -> Vector3:
	var d := (frames[j].x*shape.x+frames[j].z*shape.y)*radius
	if _limit[j]<1.4*radius:
		# Very tight grips compress the inside pad. Never let a section
		# pass the bend centre and turn the skin inside out.
		var pressed := maxf(.0,d.dot(_inner[j])-.74*_limit[j])
		d -= _inner[j]*(pressed*pressed/(pressed+.26*_limit[j]))
	return d
