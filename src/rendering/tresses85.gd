extends RefCounted
## Local displacements in metres. The animated head is the moving frame.
## Driven oscillators per fibre, two tethered particles per plait. No
## wall clock, shared state or random impulses on a camera cut.
const TURN := Vector3(.0,.0,-.074)
const MAX_STEP := 1./120.
# Store accelerations, not displacements. Each strand integrates this
# short history with its own response in locks85.gdshaderinc.
const BIN102 := 1./32.
const TAPS102 := [&"loadA102",&"loadB102",&"loadC102",&"loadD102",&"loadE102",&"loadF102"]
var _loads102: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
var _phase102 := .0
var _time := -INF
var _head := Transform3D.IDENTITY
var _velocity := Vector3.ZERO
var _spin := Vector3.ZERO
var _lock_speed := Vector3.ZERO
var locks := Vector3.ZERO
var mid: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var tip: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _mid_speed: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _tip_speed: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var braided := false
var road := false


func _history102(dt: float, acceleration: Vector3) -> void:
	var left := dt/BIN102
	while left>1.e-8:
		var part := minf(left,1.-_phase102)
		_loads102[0] += acceleration*part
		_phase102 += part
		left -= part
		if _phase102>.99999999:
			for i in range(TAPS102.size()-1,0,-1):
				_loads102[i] = _loads102[i-1]
			_loads102[0] = Vector3.ZERO
			_phase102 = .0


func packet102(i: int, axes := Basis.IDENTITY) -> Vector4:
	var p := axes*_loads102[i]
	if i==0 and _phase102>1.e-8:
		p /= _phase102
	return Vector4(p.x,p.y,p.z,_phase102 if i==0 else .0)


func bind102(material: ShaderMaterial, axes := Basis.IDENTITY) -> void:
	for i in TAPS102.size():
		material.set_shader_parameter(TAPS102[i],packet102(i,axes))


func _rest() -> void:
	_loads102.fill(Vector3.ZERO)
	_phase102 = .0
	_velocity = Vector3.ZERO
	_spin = Vector3.ZERO
	_lock_speed = Vector3.ZERO
	locks = Vector3.ZERO
	for i in 2:
		mid[i] = Vector3.ZERO
		tip[i] = Vector3.ZERO
		_mid_speed[i] = Vector3.ZERO
		_tip_speed[i] = Vector3.ZERO


# Closest point on a capsule across the shoulder line. The clearance
# includes the braid radius. Bows share the resolved tip exactly.
static func separate(p: Vector3, shoulder: Vector3, axis: Vector3, radius: float) -> Vector3:
	var d := p-shoulder
	var nearest := shoulder+axis*clampf(d.dot(axis),-.192,.192)
	var radial := p-nearest
	if radial.length_squared()>=radius*radius:
		return p
	return nearest+radius*(radial.normalized() if radial.length_squared()>1.e-10 else Vector3.UP)


func _plait(i: int, step: float, force: Vector3, angular: Vector3,
		shoulder: Vector3, axis: Vector3) -> void:
	var side := 2.*i-1.
	var anchor := Vector3(.091*side,.043,.038)
	var centre := Vector3(.105*side,-.079,-.0505) if road else Vector3(.113*side,-.054,-.008)
	var end := Vector3(.095*side,-.202,-.113) if road else Vector3(.111*side,-.151,-.068)
	var a := centre-anchor
	var b := end-centre
	# Bending stiffness at the base is greater than at the free end.
	var coupling := (tip[i]-mid[i])*48.
	var v := _mid_speed[i]+step*(force*.58-angular.cross(centre)-290.*mid[i]+coupling)
	var w := _tip_speed[i]+step*(force-angular.cross(end)-139.*tip[i]-coupling)
	var next := mid[i]+step*v*exp(-19.*step)
	var last := tip[i]+step*w*exp(-11.2*step)
	# Keep the middle outside the side of the neck even in a sharp turn.
	next.x = side*maxf(next.x*side,-.006)
	next = ((a+next).limit_length(a.length()*1.025)-a).limit_length(.014)
	last = next+(b+last-next).limit_length(b.length()*1.032)-b
	var clear := separate(end+last,shoulder,axis,.073 if road else .089)
	last = (clear-end).limit_length(.023)
	_mid_speed[i] = ((next-mid[i])/step).limit_length(.61)
	_tip_speed[i] = ((last-tip[i])/step).limit_length(.73)
	mid[i] = next
	tip[i] = last


func advance(clock: float, frame: Transform3D, still: bool, breeze: float,
		shoulder := Vector3(0.,-.22,.036), across := Vector3.RIGHT) -> void:
	var dt := clock-_time
	var delta := frame.origin-_head.origin
	if dt==.0 and not still:
		return
	var axes := frame.basis.orthonormalized()
	if axes.determinant()<.0:
		axes.x = -axes.x
	var inv := axes.transposed()
	var rotation := (_head.basis.transposed()*axes).get_rotation_quaternion()
	_time = clock
	_head = Transform3D(axes,frame.origin)
	if still or dt<=.0 or dt>.18 or delta.length_squared()>.32 or absf(rotation.w)<.77:
		_rest()
		return
	var seconds := maxf(dt,.001)
	var travel := delta/seconds
	var spin := Vector3(rotation.x,rotation.y,rotation.z)
	# For these small rotations the imaginary part of the unit quaternion
	# gives a smooth angular velocity even near a stationary head.
	spin = (spin*signf(rotation.w)*2./seconds).limit_length(10.)
	var linear := (inv*((_velocity-travel)/seconds)).limit_length(19.)
	var angular := ((spin-_spin)/seconds).limit_length(145.)
	_velocity = travel
	_spin = spin
	# Rest already includes gravitational sag with the head upright.
	# Restore the missing component when tilting or turning the head.
	var gravity := (inv*Vector3.DOWN-Vector3.DOWN)*9.81
	var gust := sin(clock*1.73+frame.origin.x*.57+frame.origin.z*.28)
	var air := inv*Vector3(1.46+1.23*gust,.28*gust,.43*sin(2.06*clock))*breeze
	var draft := (linear*.37+gravity+air-angular.cross(TURN)*.29).limit_length(10.)
	_history102(dt,draft)
	var force := (linear*.54+gravity*.73+air*.45).limit_length(12.)
	var steps := ceili(dt/MAX_STEP)
	var h := dt/steps
	for k in steps:
		_lock_speed = (_lock_speed+(draft-895.*locks)*h)*exp(-25.*h)
		locks = (locks+_lock_speed*h).limit_length(.0045)
		if braided:
			for i in 2:
				_plait(i,h,force,angular*.46,shoulder,across)
