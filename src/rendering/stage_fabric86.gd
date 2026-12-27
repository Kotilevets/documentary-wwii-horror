extends RefCounted
## Local position-based cloth for an actor with an authored pose. A pinned
## row at the waist/neck, five free rows. Units are metres and seconds.
## Each instance owns its history. The high resolution shell interpolates
## displacements rather than positions, keeping the darts and woven trim.
const ROWS := 6
const AROUND := 12
const ACROSS := 5
const MAX_DT := 1. / 60.
var point := PackedVector3Array()
var rest := PackedVector3Array()
var velocity := PackedVector3Array()
var shift := PackedVector3Array()
var weights := PackedFloat32Array()
var _from := PackedInt32Array()
var _to := PackedInt32Array()
var _strength := PackedFloat32Array()
var _length := PackedFloat32Array()
var _clock := -INF
var _last := Transform3D.IDENTITY
var _speed := Vector3.ZERO
var _spin := Vector3.ZERO
var _started := false
var _closed := true
var _width := AROUND
var _limit := .05
var _thickness := .016
var contacts := 0
var self_contacts := 0
var _capsules := PackedVector4Array()


func _link(a: int, b: int, stiffness: float) -> void:
	_from.append(a)
	_to.append(b)
	_strength.append(stiffness)


func _init(closed := true) -> void:
	_closed = closed
	_width = AROUND if closed else ACROSS
	_thickness = .016 if closed else .006
	var count := ROWS*_width
	for data: PackedVector3Array in [point,rest,velocity,shift]:
		data.resize(count)
	weights.resize(count)
	for j in ROWS:
		for i in _width:
			var a := j*_width+i
			weights[a] = sqrt(float(j)/(ROWS-1))
			if j>0:
				_link(a,a-_width,.94)
			if j>1:
				_link(a,a-2*_width,.16)
			if closed or i+1<_width:
				var b := j*_width+(i+1)%_width
				_link(a,b,.87)
				if j>0:
					_link(a,b-_width,.42)
					_link(b,a-_width,.42)
			if closed or i+2<_width:
				_link(a,j*_width+(i+2)%_width,.19)
	_length.resize(_from.size())


# Profiles go from pin to hem and contain height, half width, half depth,
# centre Z. A second profile supplies the change in cut on standing up.
func tube(rows: Array, centre_x := .0, stand: Array = [], lift := .0,
		legs := Vector2.ZERO, sway := Vector2.ZERO) -> void:
	for j in ROWS:
		var row: Vector4 = rows[j]
		if not stand.is_empty():
			row = row.lerp(stand[j],lift)
		var loose := float(j)/(ROWS-1.)
		for i in _width:
			var a := TAU*float(i)/_width
			var side := sin(a)
			var leg := lerpf(legs.x,legs.y,smoothstep(-.68,.68,side))*loose
			var x := centre_x+row.y*side+sway.x*(1.-loose)
			var y := row.x+sway.y*(1.-loose)+.116*absf(leg)
			rest[j*_width+i] = Vector3(x,y,row.w+row.z*cos(a)+.84*leg)


# The two columns at the sides are not sewn together.
func strip(left: Vector3, right: Vector3, a: Vector3, b: Vector3, bow := Vector3.ZERO) -> void:
	for j in ROWS:
		var v := float(j)/(ROWS-1)
		for i in _width:
			var u := float(i)/(_width-1)
			rest[j*_width+i] = left.lerp(right,u).lerp(a.lerp(b,u),v)+bow*(4.*u*(1.-u))


func clear_contacts() -> void:
	_capsules.clear()


func capsule(a: Vector3, b: Vector3, r: float) -> void:
	var v := b-a
	_capsules.append(Vector4(a.x,a.y,a.z,r))
	_capsules.append(Vector4(v.x,v.y,v.z,1./maxf(1.e-9,v.length_squared())))


func _material() -> void:
	for k in _from.size():
		_length[k] = rest[_from[k]].distance_to(rest[_to[k]])


func _sew() -> void:
	for k in _from.size():
		var a := _from[k]
		var b := _to[k]
		var u := weights[a]
		var v := weights[b]
		if u+v<=.0:
			continue
		var d := point[b]-point[a]
		var span := maxf(.00001,d.length())
		var move := d*((1.-_length[k]/span)*_strength[k]/(u+v))
		point[a] += u*move
		point[b] -= v*move


# Broad phase on rows, then vertex against edge. Only topologically
# distant neighbours repel each other. The impulse on a contacted edge
# is shared by its two ends according to the closest point.
func _separate() -> void:
	for row in range(2,ROWS):
		var lo := INF
		var hi := -INF
		var end := row*_width
		for i in _width:
			var y := point[end+i].y
			lo = minf(lo,y)
			hi = maxf(hi,y)
		for r in range(row-1):
			var start := r*_width
			var edges := _width if _closed else _width-1
			for j in edges:
				var a := start+j
				var b := start+(j+1)%_width
				if minf(point[a].y,point[b].y)>hi+_thickness or maxf(point[a].y,point[b].y)<lo-_thickness:
					continue
				var line := point[b]-point[a]
				var inv := 1./maxf(1.e-9,line.length_squared())
				for i in _width:
					var k := end+i
					var rel := point[k]-point[a]
					var t := clampf(rel.dot(line)*inv,.0,1.)
					var n := rel-line*t
					if n.length_squared()>=_thickness*_thickness:
						continue
					var depth := _thickness-n.length()
					n = n.normalized() if n.length_squared()>1.e-10 else (rest[k]-rest[a]).normalized()
					var d := n*depth/(weights[k]+(1.-t)*(1.-t)*weights[a]+t*t*weights[b])
					point[k] += weights[k]*d
					point[a] -= (1.-t)*weights[a]*d
					point[b] -= t*weights[b]*d
					self_contacts += 1


func _contact() -> void:
	for k in range(0,_capsules.size(),2):
		var root := _capsules[k]
		var tip := _capsules[k+1]
		var a := Vector3(root.x,root.y,root.z)
		var b := Vector3(tip.x,tip.y,tip.z)
		var r := root.w
		for i in range(_width,point.size()):
			var v := point[i]-a
			var n := v-b*clampf(v.dot(b)*tip.w,.0,1.)
			if n.length_squared()<r*r:
				point[i] += (n.normalized() if n.length_squared()>1.e-10 else Vector3.BACK)*r-n
				contacts += 1


func _clear() -> void:
	point = rest.duplicate()
	velocity.fill(Vector3.ZERO)
	shift.fill(Vector3.ZERO)
	_started = false
	_speed = Vector3.ZERO
	_spin = Vector3.ZERO


func advance(t: float, xf: Transform3D, still: bool, air := 1., travel := .046) -> void:
	var dt := t-_clock
	if dt==.0 and not still:
		return
	_limit = travel
	contacts = 0
	self_contacts = 0
	if still or dt<=.0 or dt>.18 or _last.origin.distance_squared_to(xf.origin)>.36:
		_clear()
	else:
		var inv := xf.basis.orthonormalized().transposed()
		var speed := (xf.origin-_last.origin)/dt
		var turn := inv*_last.basis.orthonormalized()
		var q := turn.get_rotation_quaternion()
		var spin := Vector3(q.x,q.y,q.z)*(-2./dt)
		var inertia := (inv*(_speed-speed)/dt).limit_length(14.) if _started else Vector3.ZERO
		var angular := ((_spin-spin)/dt).limit_length(32.) if _started else Vector3.ZERO
		_speed = speed
		_spin = spin
		_started = true
		var wind := air*Vector3(.84+.61*sin(2.12*t+xf.origin.z),.04,.48*cos(t*1.27))
		var load := inertia + (inv*(wind-speed)).limit_length(3.) + inv*Vector3.DOWN*9.81
		_material()
		var steps := clampi(ceili(dt/MAX_DT),1,5)
		var h := minf(MAX_DT,dt/steps)
		var base := .5*(rest[0]+rest[_width>>1])
		for step in steps:
			var old := point.duplicate()
			for i in range(_width,point.size()):
				var arm := rest[i]-base
				var direction := arm.cross(Vector3.UP).normalized()
				var draft := load+angular.cross(arm)+direction*.23*direction.dot(load)
				var acc := draft+(rest[i]-point[i])*(106. if _closed else 206.)
				point[i] += h*(exp(-h*7.4)*velocity[i]+h*acc)
			for i in _width:
				point[i] = rest[i]
			for sweep in 2:
				_sew()
				for i in range(_width,point.size()):
					point[i] = rest[i]+(point[i]-rest[i]).limit_length(_limit*weights[i])
				_separate()
				_contact()
			for i in range(_width,point.size()):
				velocity[i] = ((point[i]-old[i])/h).limit_length(1.64)
	# Project even on a cut. A still image may also show a boot in midstep.
	_contact()
	for i in point.size():
		shift[i] = point[i]-rest[i]
	_clock = t
	_last = xf
