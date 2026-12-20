extends Node3D
## The receiver moves with Lid/Set. The aerial socket stays in the box,
## so neither the hinge nor carrying the set changes a hand's local grip.
const SOCKET := Vector3(-0.26,0.047,0.11)
const STEM := 0.273
const SECTIONS := 8
const RACK := Vector3(0.317,-0.045,0.060)
const JACK := Vector3(0.317,-0.124,0.059)
const KNOB := Vector3(0.126,0.033,0.03)
const SEGMENTS := 10
var mast := Node3D.new()
var tubes: Array[Node3D] = []
var headset := Node3D.new()
var band := Node3D.new()
var cups: Array[Node3D] = [Node3D.new(),Node3D.new()]
var wheel := Node3D.new()
var needle := Node3D.new()
var indicator := Node3D.new()
var _bulb := StandardMaterial3D.new()
var _flex := MultiMesh.new()
var _resting := false


func build(box: Node3D, dial: Vector3) -> void:
	mast.name = "Aerial"
	box.get_node("RadioLining").add_child(mast)
	mast.position = SOCKET
	for i in SECTIONS:
		var tube := Node3D.new()
		tube.name = "Stage%d" % i
		mast.add_child(tube)
		tubes.append(tube)
	extend_rod(0)
	wheel.name = "Tuning"
	wheel.position = KNOB
	add_child(wheel)
	needle.name = "Needle"
	needle.position = dial+Vector3.BACK*0.004
	add_child(needle)
	indicator.name = "Pilot"
	indicator.position = dial+Vector3(0,-0.051,0.0065)
	add_child(indicator)
	_bulb.albedo_color = Color(0.82,0.78,0.65)
	_bulb.emission_enabled = true
	_bulb.emission = Color(1.0,0.84,0.62)
	tune(0,0)
	headset.name = "Headphones"
	add_child(headset)
	band.name = "Band"
	headset.add_child(band)
	for i in 2:
		cups[i].name = "Right" if i else "Left"
		headset.add_child(cups[i])
	_wire()
	wear(Transform3D.IDENTITY,0)


func extend_rod(amount: float) -> void:
	var turn := smoothstep(0,0.18,amount)
	mast.rotation.z = -PI*0.5*(1.0-turn)
	# The hand lifts the knurled collar on stage 3. Each sleeve keeps
	# a few centimetres of overlap with the next, even at full extension.
	var pull := clampf((amount-0.18)/0.82,0,1)
	for i in SECTIONS:
		var stroke := 0.58*mini(i,3)/3.0+0.23*maxi(0,i-3)
		tubes[i].position.y = pull*stroke


func grip() -> Vector3:
	return tubes[3].to_global(Vector3.UP*STEM)


func grip_axis() -> Vector3:
	return mast.global_basis.y.normalized()


func tune(amount: float, signal_level: float) -> void:
	var turn := clampf(amount,0,1)
	wheel.rotation.z = -3.76*turn
	needle.rotation.z = -1.94*turn
	_bulb.emission_energy_multiplier = clampf(signal_level,0,1)*1.12


func knob() -> Vector3:
	return wheel.to_global(Vector3.BACK*0.040)


func wear(head_pose: Transform3D, amount: float) -> void:
	var t := clampf(amount,0,1)
	if t==0.0 and _resting:
		return
	_resting = t==0.0
	var head := Transform3D.IDENTITY
	if t>0.0:
		head = global_transform.affine_inverse()*head_pose
	# Free the hook with one hand, open the band in front of the face,
	# then lower it onto the crown. The head can turn during reception.
	var reach := smoothstep(0,0.25,t)
	var lift := smoothstep(0.25,0.88,t)
	var fit := smoothstep(0.20,0.56,t)
	var clear := smoothstep(0.32,0.70,t)*(1.0-smoothstep(0.74,1.0,t))
	var p := RACK+Vector3(-0.14,0.055,0.12)*reach
	p.y += 0.020*sin(PI*reach)
	p = p.lerp(head*Vector3(0,0.003,-0.004),lift)
	p.y += 0.149*clear
	p.z -= 0.088*sin(PI*lift)
	headset.transform = Transform3D(Basis.IDENTITY.slerp(head.basis.orthonormalized(),lift),p)
	var span := 0.055+0.066*fit+0.029*clear
	band.scale = Vector3(1+0.67*fit+0.32*clear,1-0.045*fit,1)
	for i in 2:
		var side := 2.0*i-1.0
		cups[i].position.x = side*span
		cups[i].rotation.y = side*PI*0.5*fit
	var split := headset.transform*Vector3(0,lerpf(-0.074,-0.165,fit),lerpf(0.008,-0.149,fit))
	# Let the Y junction hang clear of the collar even when the head
	# bends forward to tune. Keep it in front of the panel on the lift.
	split += Vector3(0,0.023,-0.078)*lift
	split.z = maxf(split.z,0.068+0.029*reach)
	for i in 2:
		var plug := headset.transform*(cups[i].transform*Vector3(0,-0.036,0.008))
		_curve(i,plug,split,Vector3(0,-0.009-0.041*fit,0.007-0.046*lift))
	_curve(2,split,JACK,Vector3(0.04,-0.135,0.028)*reach)


func ear(right: bool) -> Vector3:
	var side := 1.0 if right else -1.0
	var cup := cups[int(right)]
	return cup.to_global(Vector3(0.027*side*absf(cup.basis.z.z),0,0.025))


func _wire() -> void:
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.055,0.051,0.047)
	var lead := CylinderMesh.new()
	lead.top_radius = 0.0034
	lead.bottom_radius = 0.0034
	lead.height = 1.0
	lead.radial_segments = 6
	lead.rings = 0
	lead.material = rubber
	_flex.transform_format = MultiMesh.TRANSFORM_3D
	_flex.mesh = lead
	_flex.instance_count = 3*SEGMENTS
	var wire := MultiMeshInstance3D.new()
	wire.name = "Lead"
	wire.multimesh = _flex
	wire.visibility_range_end = 17
	wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wire)


func _curve(index: int, a: Vector3, b: Vector3, sag: Vector3) -> void:
	var prev := a
	for i in SEGMENTS:
		var t := float(i+1)/SEGMENTS
		var point := a.lerp(b,t)+4*t*(1.0-t)*sag
		var axis := point-prev
		var frame := Basis.IDENTITY
		if axis.length_squared()>0.00000001:
			frame = Basis(Quaternion(Vector3.UP,axis.normalized()))
		frame.y *= axis.length()+0.001
		_flex.set_instance_transform(index*SEGMENTS+i,Transform3D(frame,(point+prev)*0.5))
		prev = point
