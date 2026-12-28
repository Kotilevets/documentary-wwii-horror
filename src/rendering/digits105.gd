extends RefCounted
## Each hand has a fast and a slow tendon response. The two sides of the
## palm sample them in opposite order on opening and closing.
const Palm := preload("res://src/rendering/palm87.gd")
const EMPTY := Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
static var hinges := PackedVector3Array()
var time := -INF
var fast := .0
var slow := .0
var flex := .0
var axis := Vector3.ZERO
var swing108 := Vector3.ZERO
var speed108 := Vector3.ZERO
var prior108 := Transform3D.IDENTITY
var stamp108 := -INF
static var _rays108 := {}


# Solve the damped angular response over the actual sample interval. The
# endpoint is a velocity-dependent equilibrium in wrist coordinates.
func lag108(t: float, frame: Transform3D, quiet: bool, load: float) -> Vector3:
	var dt := t-stamp108
	var current := Transform3D(frame.basis.orthonormalized(),frame*Vector3(.0,-.041,.0))
	if quiet or dt<.0 or dt>.18 or load>=.999:
		swing108=Vector3.ZERO
		speed108=Vector3.ZERO
	elif dt==.0:
		return swing108*(1.-load)
	else:
		var inv := current.basis.transposed()
		var v := inv*(current.origin-prior108.origin)/dt
		var rotation := (prior108.basis.transposed()*current.basis).get_rotation_quaternion()
		var spin := rotation.get_axis()*rotation.get_angle()/dt if absf(rotation.w)<.999999 else Vector3.ZERO
		var target := Vector3(-.052*v.z-.016*spin.x,-.012*spin.y,.044*v.x-.015*spin.z).limit_length(.118)
		target*=1.-load
		var decay := 16.
		var frequency := 13.
		var a := swing108-target
		var b := (speed108+a*decay)/frequency
		var c := cos(frequency*dt)
		var s := sin(frequency*dt)
		var envelope := exp(-decay*dt)
		var lag := (a*c+b*s)*envelope
		swing108=(target+lag).limit_length(.132)
		speed108=((b*c-a*s)*frequency*envelope-lag*decay).limit_length(3.)
	stamp108=t
	prior108=current
	return swing108*(1.-load)


# The same pivot and rotation order are applied to the vertex and to
# the phalanx centre lines used to constrain adjacent digits.
static func turn108(q: Vector3, angles: Vector3) -> Vector3:
	var w := smoothstep(-.057,-.028,q.y)
	var origin := Vector3(.0,-.041,.0)
	return origin+Basis(Vector3.BACK,angles.z*w)*(Basis(Vector3.UP,angles.y*w)*
			(Basis(Vector3.RIGHT,angles.x*w)*(q-origin)))


static func rays108(form: int, side: float, child: bool, frame: Transform3D, drive: Vector3,
		angles: Vector3, release := .0) -> PackedVector4Array:
	var key := form*4+int(side>.0)*2+int(child)
	if not _rays108.has(key):
		var curves := []
		for i in 5: curves.append(Palm.curve108(i,side,form,child,true,false))
		_rays108[key]=Palm.anchors108(side,form,child,curves)
	var rest: PackedVector4Array=_rays108[key]
	var out := PackedVector4Array()
	for i in 5:
		var thumb := i==4
		var rank := .41 if thumb else i/3.
		var flexion := lerpf(minf(drive.y/.014,drive.x/.018),maxf(drive.y/.014,drive.x/.018),rank)
		var bend := -.68*flexion*lerpf(.81,1.08,rank)-.32*flexion
		var fan := (-.35 if thumb else (rank-.5)*.117)*side*flexion
		var angle := Vector3(.21,.17,.13) if thumb else Vector3(.37,.54,.29)
		var a := rest[i*4]
		var point := Vector3(a.x,a.y,a.z)
		var spin := .0
		var spread := Basis(Vector3.BACK,fan)
		for j in 4:
			var id := 4*i+j
			var r := rest[id]
			if j>0:
				spin+=bend*angle[j-1]
				var v := r-rest[id-1]
				point+=spread*(Basis(Vector3.RIGHT,spin)*Vector3(v.x,v.y,v.z))
			var final := point
			if release>.0:
				var x := -.24 if thumb else (i-1.5)*.121
				var direction := Vector3(.033*x*side,.004*(.57 if thumb else 1.),.024*(.57 if thumb else 1.))
				var factor := 1.+(1.6-i)*.22*(1.-release)
				final+=direction*release*smoothstep(-.07,2.86,j)*factor
			final=frame*turn108(final,angles)
			out.append(Vector4(final.x,final.y,final.z,r.w))
	return out

static func bind(mat: ShaderMaterial) -> void:
	if hinges.is_empty():
		for form in [Palm.Form.LOOSE,Palm.Form.REACH]:
			for i in 5:
				hinges.append_array(Palm.path(i,1.,form).slice(0,3))
	mat.set_shader_parameter(&"hinges105",hinges)


func solve(t: float, goal: float, frame: Basis, quiet: bool) -> Vector3:
	var dt := t-time
	goal=clampf(goal,-.54,1.)
	if quiet or dt<.0 or dt>.24:
		fast=goal
		slow=goal
		flex=.0
	elif dt>.0:
		# Dorsal excursion trails the angular velocity of the forearm.
		var speed := clampf((frame.y-axis).dot(frame.z)/dt,-5.,5.)
		flex=lerpf(flex,-.021*speed,1.-exp(-14.*dt))
		fast=lerpf(fast,goal,1.-exp(-31.*dt))
		slow=lerpf(slow,goal,1.-exp(-13.*dt))
	else:
		return Vector3(fast*.018,slow*.014,flex*.08)
	axis=frame.y
	time=t
	# Keep the original material control in metres.
	return Vector3(fast*.018,slow*.014,flex*.08)
