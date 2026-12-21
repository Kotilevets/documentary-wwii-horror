extends "res://src/rendering/tape_deck.gd"
## The take-up spindle stays with the clutch when the empty reel is removed.
## Geometry in mm, hand contacts in deck-local metres.
const MOTOR := Vector2(135,33)
const TABLE := Vector3(316,18,4.85)
const FELT := Color(.049,.028,.017,.64)
const NICKEL := Color(.314,.299,.244,.48)
const ALLOY := Color(.185,.146,.098,.49)
const ENAMEL := Color(.168,.227,.214,.77)
const BAKELITE := Color(.58,.493,.322,.74)
const CORD := 1.25
const GROOVE := 88.94
const LARGE := 22.
const SMALL := 9.
var _clutch := Node3D.new()
var _motor := Node3D.new()
var _belt := ImmediateMesh.new()
var _gum := StandardMaterial3D.new()
var _contact := Vector3.ZERO
var _tension := -1.


func build(quality: int) -> void:
	super(quality)
	_tray()
	_bench.begin()
	_wear()
	_bench.end(self,"DrivePlate")
	_pulley(_clutch,CENTRE,LARGE)
	_pulley(_motor,MOTOR,SMALL)
	_gum.albedo_color = Color("372720")
	_gum.roughness = .57
	_gum.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rubber := MeshInstance3D.new()
	rubber.mesh = _belt
	rubber.name = "Belt"
	add_child(rubber)
	repair(.0,.0)


func repair(lift: float, belt: float) -> void:
	var t := clampf(lift,.0,1.)
	var b := clampf(belt,.0,1.)
	var reel := _spools[1]
	# Clear the pin vertically before rolling the wrist. The reel settles
	# flat only after its whole rim has passed the edge of the cabinet.
	var carry := smoothstep(.15,.74,t)
	var rise := smoothstep(.0,.33,t)
	var fall := smoothstep(.58,1.,t)
	var arc := sin(PI*carry)
	reel.position = Vector3(lerpf(CENTRE.x,TABLE.x,carry),
			lerpf(CENTRE.y,TABLE.y,carry)-14.*arc,
			lerpf(lerpf(TOP,153.,rise)+10.*arc,TABLE.z,fall))*.001
	reel.rotation.x = -.133*arc
	_clutch.rotation.z = reel.rotation.z
	_motor.rotation.z = reel.rotation.z*LARGE/SMALL
	_packs[1].visible = _last.x>=.999 and t<=.001
	if _tension!=b:
		_tension = b
		_route(b)


func reel_grip() -> Vector3:
	return _spools[1].transform*Vector3(.014,-.0681,.0069)


func belt_grip() -> Vector3:
	return _contact


func _spool(i: int) -> void:
	if i==0:
		super(i)
		_bench.begin()
		_grazes(Vector2.ZERO,69.,6.57,35,EDGE)
		_bench.end(_spools[0],"RimWear")
		return
	# A bored hub, two flanges and a slot for the leader. Leave the
	# underface clear of the drive while keeping the original tape height.
	var reel := Node3D.new()
	add_child(reel)
	_spools.append(reel)
	reel.position = Vector3(CENTRE.x,CENTRE.y,TOP)*.001
	var n := 96 if _bench.fine else 60
	_bench.begin()
	for z: float in [-4.85,4.]:
		var h := 1.57 if z<.0 else 2.5
		_ring(z,h,66.,73.,BAKELITE,n)
		_ring(z,h,21.,27.,BAKELITE,n)
		for j in 3:
			var a := j*TAU/3.+PI*.5
			if z<.0:
				_box(46.5*cos(a),46.5*sin(a),z+h*.5,44.,15.,h,BAKELITE,a)
			else:
				_spoke(z,a,BAKELITE)
	_ring(-4.85,11.4,6.7,22.6,BAKELITE,n)
	_ring(-4.85,12.2,5.9,6.7,NICKEL,44)
	_ring(6.56,.9,6.75,15.,ENAMEL,64)
	_ring(7.47,.33,6.75,8.1,BRASS,44)
	_ring(6.59,.39,18.4,19.3,LIGHT,64)
	_ring(6.51,.41,71.2,72.,IVORY,n)
	_ring(6.51,.25,66.6,67.2,EDGE,n)
	for j in 3:
		var a := j*TAU/3.+PI*.5
		var dir := Vector2.from_angle(a)
		_disc(dir.x*11.3,dir.y*11.3,7.47,.22,2.31,INK,-1,16)
		_disc(dir.x*11.3,dir.y*11.3,7.7,.19,1.41,STEEL,-1,16)
		_box(dir.x*48.,dir.y*48.,6.59,31.,1.,.43,EDGE,a)
		_box(dir.x*48.-dir.y,dir.y*48.+dir.x,6.59,28.,.57,.29,IVORY,a)
	_box(.0,-24.,6.77,2.35,5.7,.46,INK)
	_box(-5.,51.,6.94,12.,22.,.44,TEAL)
	_box(-5.,51.,7.19,8.,17.5,.32,IVORY)
	_label(reel,"Б",-5.,51.,7.52,7.,TEAL)
	_grazes(Vector2.ZERO,69.,6.56,38,EDGE)
	_bench.end(reel,"EmptyReel")
	var pack := Node3D.new()
	reel.add_child(pack)
	_packs.append(pack)
	_bench.begin()
	_ring(-3.11,6.22,9.,RADII.y,OXIDE,n)
	_bench.end(pack,"TakeUp")


func _tray() -> void:
	# The original bearing boss is beneath the large wheel. Its hollow
	# surround is a stamped steel plate with a rolled edge and an oil port.
	var tray := Node3D.new()
	add_child(tray)
	tray.position = Vector3(CENTRE.x,CENTRE.y,.0)*.001
	_bench.begin()
	var n := 100 if _bench.fine else 60
	_ring(86.96,.26,19.96,71.,ENAMEL,n)
	_ring(87.24,.86,69.4,70.81,NICKEL,n)
	_ring(87.25,.43,66.1,67.14,FITTING,n)
	_ring(87.31,.09,64.8,65.26,STEEL,n)
	_ring(87.28,.3,20.4,26.8,INK,n)
	_ring(87.59,.13,25.,25.7,ALLOY,n)
	for j in 4:
		var a := .38+PI*.5*j
		var p := Vector2.from_angle(a)*60.
		_disc(p.x,p.y,87.28,.37,4.4,FITTING,-1.,32)
		_disc(p.x,p.y,87.66,.22,3.39,SATIN,-1.,32)
		_screw(p.x,p.y,87.94,1.46*a)
	for j in 7:
		var a := 2.44+.17*j
		var p := Vector2.from_angle(a)*46.
		_box(p.x,p.y,87.33,19.,4.7,.18,ALLOY,a)
		_box(p.x,p.y,87.46,18.,3.39,.21,INK,a)
		_box(p.x+sin(a)*1.73,p.y-cos(a)*1.73,87.68,16.,.43,.17,NICKEL,a)
	var d := MOTOR-CENTRE
	_disc(d.x,d.y,87.24,.31,13.,INK,-1.,48)
	_disc(d.x,d.y,87.55,.11,11.46,NICKEL,-1.,48)
	_disc(-8,48,87.3,.51,5.6,ALLOY)
	_disc(-8,48,87.82,.43,4.8,BRASS,4.35)
	_disc(-8,48,88.27,.32,2.6,INK)
	_disc(-8,48,88.59,.13,1.3,STEEL)
	_label(tray,"МАСЛО",-8,39.,87.55,3.6,EDGE)
	_slab(25,37,87.29,32.,14.,.53,1.43,NICKEL,.17)
	_slab(25,37,87.84,30.6,12.7,.17,1.12,FITTING,.06)
	_label(tray,"№  27419",25.,37.,88.18,4.45,IVORY)
	for x: float in [12.3,37.7]:
		_disc(x,37,88.09,.48,1.19,STEEL,.81,14)
	# Direction of rotation stamped into the paint beside the clutch.
	var start := -2.59
	var step := .078
	for i in 10:
		var a := start+step*i
		var p := Vector2.from_angle(a)*34.
		_box(p.x,p.y,87.44,1.04,2.76,.18,EDGE,a)
	var dir := start+step*9.5
	var end := Vector2.from_angle(dir)*34.
	for sign_side: float in [-1.,1.]:
		var a := dir+sign_side*.62
		_box(end.x+2.56*sin(a),end.y-2.56*cos(a),87.45,1.15,5.48,.18,EDGE,a)
	_grazes(Vector2.ZERO,62.,87.32,26,ALLOY)
	_bench.end(tray,"StampedPan")


func _pulley(wheel: Node3D, axis: Vector2, r: float) -> void:
	add_child(wheel)
	wheel.position = Vector3(axis.x,axis.y,.0)*.001
	var hub := r==LARGE
	var n := 72 if hub else 48
	_bench.begin()
	_disc(0,0,87.4,.4,r+.72,ALLOY,r+.91,n)
	_disc(0,0,87.8,2.33,r-CORD,NICKEL,-1,n)
	_disc(0,0,90.14,.43,r+.92,STEEL,r+.64,n)
	_ring(90.59,.19,r-.82,r+.46,SATIN,n)
	_disc(0,0,90.58,.16,r-1.,FITTING,-1.,n)
	if hub:
		_ring(90.76,.38,15.,19.6,FELT,n)
		_ring(90.77,.41,5.6,13.9,NICKEL,n)
		_ring(91.18,.07,6.,8.,BRASS,n)
		for i in 6:
			var p := Vector2.from_angle(TAU*i/6.)*11.
			_disc(p.x,p.y,91.19,.08,1.82,INK,-1.,16)
		_disc(0,0,90.82,12.,5.43,STEEL,-1.,40)
		_disc(0,0,102.82,1.3,5.43,NICKEL,4.9)
		_disc(0,0,104.13,.84,4.77,SATIN,4.13)
		_disc(0,0,104.98,.27,3.,FITTING)
		_box(0,0,105.17,4.2,.71,.31,INK,-.29)
	else:
		_ring(90.76,.21,3.3,6.71,BRASS,48)
		# A countersunk screw clears the underside of the passing spokes.
		_disc(0,0,90.78,.15,3.19,INK,2.93)
		_disc(0,0,90.94,.09,2.49,STEEL,2.19)
		_box(0,0,91.07,3.58,.57,.08,INK,.63)
		_box(-5,0,91.03,2.7,1.45,.11,RED)
	_bench.end(wheel,"Clutch" if hub else "MotorShaft")


func _wear() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 205
	# Small breaks in the enamel, concentrated where the case is handled.
	for i in 44:
		var side := -1. if i%2 else 1.
		var p := Vector2(173.*side,rng.randf_range(-20.,121.))
		var a := rng.randf_range(-.14,.14)
		var w := rng.randf_range(.31,1.52)
		var h := rng.randf_range(1.66,7.56)
		_box(p.x,p.y,85.39,w,h,.13,DEEP,a)
		_box(p.x+.11,p.y+.32,85.51,w*.53,h*.71,.13,NICKEL,a+.08)
	for i in 32:
		var x := rng.randf_range(-160.,160.)
		var length := rng.randf_range(.65,5.8)
		var y := rng.randf_range(-137.8,-134.2)
		_box(x,y,81.89,length,.32,.16,EDGE,rng.randf_range(-.13,.14))
	# Fine chips at the front edge of the varnish, below the handle.
	for j in 26:
		var x := rng.randf_range(-165.,165.)
		var z := rng.randf_range(18.8,22.8)
		var width := rng.randf_range(.82,8.6)
		_box(x,-147.16,z,width,.18,.54,DARK)
		_box(x+.11,-147.31,z+.26,width*.73,.16,.29,CASE.lightened(.13))
	# Worn corners of the carrying handle.
	for side: float in [-1.,1.]:
		for j in 7:
			_box(side*(91.+rng.randf_range(-8.,8.)),-152.71,45.-j*2.83,
					rng.randf_range(2.,6.),.26,.42,ALLOY)


func _grazes(center: Vector2, radius: float, z: float, count: int, tone: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 711+count
	for j in count:
		var a := rng.randf_range(.0,TAU)
		var radial := Vector2.from_angle(a)
		var p := center+radial*(radius+rng.randf_range(-1.63,1.56))
		var w := rng.randf_range(.69,5.7)
		_box(p.x,p.y,z,.22,w,.093,tone,a+rng.randf_range(-.26,.26))


func _route(t: float) -> void:
	# The slipped belt remains wrapped around the clutch. Model the free
	# loop like a second pulley; lift it over the motor, pull slightly
	# beyond the groove and let the two runs straighten as it seats.
	var move := smoothstep(.13,.8,t)
	var up := smoothstep(.0,.38,t)*(1.-smoothstep(.72,1.,t))
	var axis := lerpf(-1.106,(MOTOR-CENTRE).angle(),move)
	var stretch := up*(1.-smoothstep(.78,.936,t))
	var distance := lerpf(47.,MOTOR.distance_to(CENTRE),move)+3.4*stretch
	var loop := CENTRE+Vector2.from_angle(axis)*distance
	var small := SMALL+.73*stretch+2.32*smoothstep(.77,.93,t)*(1.-smoothstep(.955,1.,t))
	var wrap := acos((LARGE-small)/distance)
	var height := GROOVE+20.*up
	var path := PackedVector3Array()
	var slack := 1.-smoothstep(.0,.49,t)
	for side in 2:
		var sign_side := -1. if side else 1.
		var normal := Vector2.from_angle(axis-sign_side*wrap)
		var a := CENTRE+normal*LARGE
		var b := loop+normal*small
		for j in 13:
			var q := j/13. if side==0 else 1.-j/13.
			var bulge := sin(PI*q)**2
			var p := a.lerp(b,q)+normal*bulge*slack*(8.6 if side==0 else 6.1)
			var z := lerpf(GROOVE,height,smoothstep(.15,.91,q))
			path.append(Vector3(p.x,p.y,z)*.001)
		var steps := 22 if side==0 else 34
		for j in steps:
			var phi := axis+wrap*(2.*j/steps-1.) if side==0 else (
					axis+wrap+(TAU-2.*wrap)*j/steps)
			var p := (loop if side==0 else CENTRE)+Vector2.from_angle(phi)*(
					small if side==0 else LARGE)
			var v := Vector3(p.x,p.y,height if side==0 else GROOVE)*.001
			if side==0 and j==steps/2:
				_contact = v+Vector3.BACK*CORD*.001
			path.append(v)
	_cord(path)


func _cord(path: PackedVector3Array) -> void:
	# Circular cross-section, with normals shared around each bend. The
	# path loops, so the last ring reuses the first tangent and normal.
	var n := path.size()
	var frames: Array[Basis] = []
	for i in n:
		var tangent := path[(i+n-1)%n].direction_to(path[(i+1)%n])
		var right := tangent.cross(Vector3.BACK).normalized()
		frames.append(Basis(right,right.cross(tangent),tangent))
	# Finish each turn on its starting pair. The repeated vertex between
	# adjacent pairs joins all segments into a single triangle strip.
	var normals := PackedVector3Array()
	var segments := 10 if _bench.fine else 6
	for j in segments+1:
		var a := -TAU*(j%segments)/segments
		normals.append(Vector3(cos(a),sin(a),.0))
	_belt.clear_surfaces()
	_belt.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,_gum)
	for i in n:
		var k := (i+1)%n
		for dir in normals:
			var na := frames[i]*dir
			var nb := frames[k]*dir
			_belt.surface_set_normal(na)
			_belt.surface_add_vertex(path[i]+na*(CORD*.001))
			_belt.surface_set_normal(nb)
			_belt.surface_add_vertex(path[k]+nb*(CORD*.001))
	_belt.surface_end()
