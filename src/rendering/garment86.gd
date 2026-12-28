extends "res://src/rendering/cloth85.gd"
## Circumference * rows, duplicated only in the renderer at the UV seam.
## The upper ring is stitched. Stretch, shear and two-hop bending links
## connect the free rows, including the final sector back to the first.
const WIDTH := 16
const ROWS := 7
const HEM := WIDTH*ROWS
const WRAP := WIDTH*4
const CONTACT := .032
const OFFSETS := [-65,-64,-63,-1,0,1,63,64,65]
var rest := PackedVector3Array()
var nodes := PackedVector3Array()
var previous := PackedVector3Array()
var target := PackedVector3Array()
var result := PackedVector3Array()
var weight := PackedFloat32Array()
var _from := PackedInt32Array()
var _to := PackedInt32Array()
var _length := PackedFloat32Array()
var _strength := PackedFloat32Array()
var _buckets := {}
var _chain := PackedInt32Array()
var _hip := PackedVector3Array()
var _knee := PackedVector3Array()
var _foot := PackedVector3Array()
var _elbow := PackedVector3Array()
var _wrist := PackedVector3Array()
var _old := Transform3D.IDENTITY
var _dt := .0
var _time := -INF
var _ground := Plane()
var _profile := Vector4.ZERO
var _close := false
var _tier := 1
var _count := HEM
var _axis := Basis.IDENTITY
var _lap := .0
var _wind := Vector3.ZERO


func _edge(a: int,b: int,stiff: float) -> void:
	if weight[a]+weight[b]==.0:
		return
	_from.append(a)
	_to.append(b)
	_length.append(rest[a].distance_to(rest[b]))
	_strength.append(stiff/(weight[a]+weight[b]))


func _cut(start: int,h: int) -> void:
	for j in h:
		var t := float(j)/(h-1)
		var u := t*t*(3.-2.*t)
		var shawl := start>0
		var rx := lerpf(.158,_profile.y,u)
		var rz := lerpf(.141,_profile.z,u)
		var y := lerpf(.074,_profile.x,t)
		if shawl:
			rx = lerpf(.223,.192,u)
			rz = lerpf(.138,.204,u)
			y = lerpf(.519,.312,t)
		for k in WIDTH:
			var a := TAU*k/WIDTH
			var pleat := sin(7.*a+4.*y)*t*(.005 if shawl else .01)
			rest.append(Vector3(sin(a)*(rx+pleat),y, (.0 if shawl else .013*t)-cos(a)*(rz+pleat)))
			weight.append(smoothstep(.0,.43,t))
	for j in h:
		for k in WIDTH:
			var i := start+j*WIDTH+k
			var next := start+j*WIDTH+(k+1)%WIDTH
			_edge(i,next,.86)
			_edge(i,start+j*WIDTH+(k+2)%WIDTH,.14)
			if j>=1:
				_edge(i,i-WIDTH,.91)
				_edge(next,i-WIDTH,.42)
				_edge(i,next-WIDTH,.42)
			if j>=2:
				_edge(i,i-2*WIDTH,.22)


func tailor(profile: Vector4,quality: int) -> void:
	_profile = profile
	_tier = quality
	_count = HEM + (WRAP if profile.w>.5 else 0)
	_cut(0,ROWS)
	if _count>HEM:
		_cut(HEM,4)
	for a: PackedVector3Array in [_hip,_knee,_foot,_elbow,_wrist]:
		a.resize(2)
	nodes = rest.duplicate()
	target = rest.duplicate()
	previous = rest.duplicate()
	result.resize(HEM+WRAP)
	_chain.resize(_count)


func _links(reverse: bool) -> void:
	var last := _from.size()-1
	for k in _from.size():
		var index := last-k if reverse else k
		var i := _from[index]
		var j := _to[index]
		var edge := nodes[i]-nodes[j]
		var length := edge.length()
		if length<.00001:
			continue
		var d := edge*((_length[index]/length-1.)*_strength[index])
		nodes[i] += d*weight[i]
		nodes[j] -= d*weight[j]


# Non-adjacent cloth nodes have a thickness. A 2D spatial hash performs
# broad phase, then true 3D distance and the inverse masses settle a fold.
# Exclude sewn neighbours, including the seam across sector 15 / 0.
func separate() -> int:
	var contacts := 0
	_buckets.clear()
	for i in _count:
		var p := nodes[i]
		var key := floori(p.x/CONTACT)+64*floori(p.z/CONTACT)
		for jump: int in OFFSETS:
			var j: int = _buckets.get(key+jump,-1)
			while j>=0:
				var across := absi(i%WIDTH-j%WIDTH)
				if (across>1 and across<WIDTH-1) or (i>>4)-(j>>4)>1 or (i>=HEM and j<HEM):
					var d := p-nodes[j]
					var n := d.length_squared()
					if n<CONTACT*CONTACT and weight[i]+weight[j]>.0:
						var normal := d.normalized() if n>1.e-10 else rest[j].direction_to(rest[i])
						var push := normal*((CONTACT-sqrt(n))/(weight[i]+weight[j]))
						nodes[j] -= push*weight[j]
						p += push*weight[i]
						contacts += 1
				j = _chain[j]
		nodes[i] = p
		_chain[i] = _buckets.get(key,-1)
		_buckets[key] = i
	return contacts


static func _clear(p: Vector3, a: Vector3, b: Vector3, radius: float, out: Vector3) -> Vector3:
	var ab := b-a
	var q := a+ab*clampf((p-a).dot(ab)/maxf(.00001,ab.length_squared()),.0,1.)
	var d := p-q
	if d.length_squared()>=radius*radius:
		return p
	# At large joint speeds a segment can cross the cloth in one step.
	# Restore the outside rather than trapping a knee on the wrong side.
	var axis := d.normalized()
	if axis.dot(out)<.06 and not out.is_zero_approx():
		var lateral := out.slide(ab.normalized())
		if lateral.length_squared()>.015:
			axis = lateral.normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	return q+axis*radius


func _contacts() -> void:
	for i in range(WIDTH,_count):
		if weight[i]==.0:
			continue
		var p := nodes[i]
		var guide := target[i]
		var skirt := i<HEM
		if p.y>-.19:
			for side in 2:
				p = _clear(p,_elbow[side],_wrist[side],.065,Vector3.ZERO)
		if skirt:
			var out := _axis*Vector3(rest[i].x,.0,rest[i].z).normalized()
			for side in 2:
				p = _clear(p,_hip[side],_knee[side],.104,out)
				p = _clear(p,_knee[side],_foot[side],.094,out)
			# Uniforms can lean, kneel or sit on the ground.
			var distance := _ground.distance_to(p)
			if distance<.0:
				p -= distance*_ground.normal
				# A shin resting on the ground leaves no room underneath.
				# Slide the hem sideways around its horizontal section.
				for side in 2:
					var q := Geometry3D.get_closest_point_to_segment(p,_knee[side],_foot[side])
					var delta := p-q
					if delta.length_squared()<.094*.094:
						var h := delta.dot(_ground.normal)
						var tangent := delta.slide(_ground.normal)
						var away := tangent if tangent.length_squared()>.00001 else out.slide(_ground.normal)
						p += away.normalized()*sqrt(maxf(.0,.094*.094-h*h))-tangent
		else:
			p = _clear(p,Vector3(-.081,p.y,.0),Vector3(.081,p.y,.0),.146,guide.normalized())
		nodes[i] = p


func _step(dt: float, damp: float, force: Vector3, near: bool) -> void:
	for i in _count:
		if weight[i]==.0:
			nodes[i] = target[i]
			previous[i] = target[i]
			continue
		var delta := (nodes[i]-previous[i])*damp
		var bias := target[i]-nodes[i]
		var stiffness := 92. if i<HEM else 286.
		var motion := delta+(force*weight[i]+stiffness*bias)*(dt*dt)
		previous[i] = nodes[i]
		nodes[i] += motion.limit_length(.043)
	_links(false)
	if near:
		_links(true)
	_contacts()


func _place(rig: Skeleton3D,root: Transform3D,frame: Transform3D,clock: float) -> void:
	var local := root.affine_inverse()
	for side in 2:
		_hip[side] = local*rig.get_bone_pose_position(7+3*side)
		_knee[side] = local*rig.get_bone_pose_position(8+3*side)
		_foot[side] = local*rig.get_bone_pose_position(9+3*side)
		var arm := rig.get_bone_pose(4+2*side)
		_elbow[side] = local*arm.origin
		_wrist[side] = local*(arm*Vector3.DOWN*.352)
	var leg := ((_knee[0]-_hip[0])+(_knee[1]-_hip[1])).normalized()
	if leg.length_squared()<.1:
		leg = Vector3.DOWN
	# The skirt drapes over a seated lap, while the waistband remains
	# sewn to the torso. Avoid a hard crease when a standing figure sits.
	var spin := Quaternion(Vector3.DOWN,leg)
	_axis = Basis(Quaternion.IDENTITY.slerp(spin,.83))
	_lap = smoothstep(-.22,.02,maxf(_knee[0].y,_knee[1].y))
	for j in ROWS:
		var basis := Basis(Quaternion.IDENTITY.slerp(spin,.83*smoothstep(.0,.71,float(j)/(ROWS-1))))
		for i in range(j*WIDTH,(j+1)*WIDTH):
			var r := rest[i]
			target[i] = basis*r
			if _lap>.0 and r.y<.06:
				# One knee can be planted and the other lifted. A single
				# average thigh axis would let one leg slip above the lap.
				var s := sin(TAU*(i%WIDTH)/WIDTH)
				var c := cos(TAU*(i%WIDTH)/WIDTH)
				var u := smoothstep(-.59,.59,s)
				var t := clampf(-r.y/.412,.0,1.)
				var l := _hip[0].lerp(_knee[0],t)
				var h := _hip[1].lerp(_knee[1],t)
				var support := l.lerp(h,u)
				var thigh := (_knee[0]-_hip[0]).lerp(_knee[1]-_hip[1],u)
				var front := Vector3.RIGHT.cross(thigh).normalized()
				var outward := thigh.cross(front).normalized()
				support += front*.171*c+outward*.147*s
				var drape := _lap*smoothstep(-.048,.115,-r.y)
				target[i] = target[i].lerp(support,drape)
	var n := root.basis.transposed()*Vector3.UP
	_ground = Plane(n,.008-root.origin.y).normalized()
	var gust := .79+.6*sin(clock*1.73+frame.origin.x*.57+frame.origin.z*.28)
	_wind = frame.basis.orthonormalized().transposed()*Vector3(gust,-9.81,.4*sin(clock*1.46))


func dress(rig: Skeleton3D,mat: ShaderMaterial,clock: float,quiet: bool) -> void:
	super.dress(rig,mat,clock,quiet)
	if _profile.x>=.0:
		return
	var root := rig.get_bone_pose(0)
	var frame := (rig.global_transform if rig.is_inside_tree() else rig.transform)*root
	var camera := rig.get_viewport().get_camera_3d() if rig.is_inside_tree() else null
	var d2 := camera.global_position.distance_squared_to(frame.origin) if camera else .0
	mat.set_shader_parameter(&"scale86",root.basis.get_scale())
	mat.set_shader_parameter(&"shoulder_l86",rig.get_bone_pose_position(3))
	mat.set_shader_parameter(&"shoulder_r86",rig.get_bone_pose_position(5))
	preload("res://src/rendering/arms105.gd").dress(rig,mat)
	mat.set_shader_parameter(&"hip_l86",rig.get_bone_pose_position(7))
	mat.set_shader_parameter(&"hip_r86",rig.get_bone_pose_position(10))
	mat.set_shader_parameter(&"ankle_l86",rig.get_bone_pose_position(9))
	mat.set_shader_parameter(&"ankle_r86",rig.get_bone_pose_position(12))
	var active := d2<196. and rig.visible
	if active and camera:
		active = rig.is_visible_in_tree() and (d2<4. or not camera.is_position_behind(frame.origin))
	if not active:
		if _close:
			mat.set_shader_parameter(&"rings86",.0)
		_close = false
		return
	var dt := clock-_time
	if dt==.0 and _close and not quiet:
		return
	var near := d2<36. and _tier>0
	var reset := not _close or dt<=.0 or dt>.18 or quiet or frame.origin.distance_squared_to(_old.origin)>.36
	if not near and not reset and dt<.04:
		return
	_place(rig,root,frame,clock)
	if reset:
		for i in _count:
			nodes[i] = target[i]
		_contacts()
		for i in _count:
			previous[i] = nodes[i]
		_dt = .0
	else:
		var steps := clampi(ceili(dt*(55. if near else 34.)),1,6)
		var sub := dt/steps
		# Transport the previous two positions together. The frame moves
		# with the waist, so a sudden stop and yaw leave the fabric behind.
		var shift := frame.affine_inverse()*_old
		var ratio := clampf(sub/_dt,.25,2.) if _dt>0. else .0
		for i in _count:
			var p := shift*nodes[i]
			var motion := (shift.basis*(nodes[i]-previous[i]))*ratio
			nodes[i] = p
			previous[i] = p-motion
		var damp := exp(-9.*sub)
		for j in steps:
			_step(sub,damp,_wind,near)
		if near and separate()>0:
			_contacts()
		_dt = sub
	for i in _count:
		var limit := .043 if i>=HEM else lerpf(.054+minf(.176,absf(rest[i].y)*.51),.037,_lap)
		result[i] = target[i]-rest[i]+(nodes[i]-target[i]).limit_length(limit)
	_time = clock
	_old = frame
	_close = true
	mat.set_shader_parameter(&"rings86",.074-_profile.x)
	mat.set_shader_parameter(&"field86",result)
