extends RefCounted
## Resolve only after both arms have found their final positions. The
## shader receives geometry in the target hand's own moving coordinates.
const MARKS := [0,3,6,8]


static func _ball(point: Vector3, radius: float) -> Vector4:
	return Vector4(point.x,point.y,point.z,radius)


static func _bounds(hand, pose: Transform3D) -> AABB:
	var hull:=AABB(pose*hand.base,Vector3.ZERO)
	for ray: Vector4 in hand.contact108.posed:
		hull=hull.expand(pose*Vector3(ray.x,ray.y,ray.z))
	return hull.grow(.037)


static func pair(a, first: Transform3D, b, second: Transform3D) -> void:
	var left: Vector3=first*a.base
	var right: Vector3=second*b.base
	var close:=left.distance_squared_to(right)<.401*.401
	if close: close=_bounds(a,first).intersects(_bounds(b,second))
	_side(a,first.affine_inverse()*second,b,close)
	_side(b,second.affine_inverse()*first,a,close)


static func _side(hand, frame: Transform3D, peer, close: bool) -> void:
	var mat: ShaderMaterial=hand.mesh.material_override
	var center: Vector3=hand.base.lerp(hand._knuckles,.84)
	var end: Vector3=frame*peer._knuckles
	var enabled:=close and center.distance_squared_to(end)<.291*.291
	mat.set_shader_parameter(&"paired109",enabled)
	if not enabled: return
	var axes:=PackedVector4Array()
	for digit in 5:
		for j: int in MARKS:
			var p: Vector4=peer.contact108.posed[digit*9+j]
			axes.append(_ball(frame*Vector3(p.x,p.y,p.z),p.w))
	mat.set_shader_parameter(&"peer109",axes)
	var chord: Vector3=peer._knuckles-peer.base
	var forward:=chord.normalized()
	var dorsal: Vector3=peer.back.slide(forward).normalized()
	var along:=frame.basis*forward
	var up:=frame.basis*dorsal
	var across:=up.cross(along)
	var middle: Vector3=frame*peer.base.lerp(peer._knuckles,.49)
	var local:=Transform3D(Basis(across,up,along),middle)
	mat.set_shader_parameter(&"palm109",local.affine_inverse())
	mat.set_shader_parameter(&"spans109",Vector3(.039,.025,.59*chord.length())*peer.width)
	var cloth: ShaderMaterial=peer.mesh.material_override
	for key in [&"hem107",&"cuff107"]:
		var support: Variant=cloth.get_shader_parameter(key)
		var sleeve:=Vector4.ZERO
		if support is Vector4 and support.w>.0:
			var q:=Vector3(support.x,support.y,support.z)
			if key==&"cuff107":
				# The cuff is a blunt ring. Extend its rounded proxy
				# toward the wrist only on the peer side.
				q=q.lerp(peer.base,.37)
			sleeve=_ball(frame*q,support.w)
		mat.set_shader_parameter(&"elbow109" if key==&"hem107" else &"edge109",sleeve)


# The material is shared. Only the left forearm draw carries a negative
# tissue106.z. Put both potential contact pads in that forearm's frame.
static func sleeve(thread: ShaderMaterial, arm: Transform3D, wrist: Transform3D, hand) -> void:
	var local:=arm.affine_inverse()*wrist
	for i in [8,44]:
		var ray: Vector4=hand.contact108.posed[i]
		var point:=local*Vector3(ray.x,ray.y,ray.z)
		thread.set_shader_parameter(&"index109" if i==8 else &"thumb109",_ball(point,ray.w))


## Sample the portrait once, in bind space. The stroke runs from the
## whisker roots toward the cheek. Use only skin, excluding facial hair
## and the hidden lip lining. The gesture is silent while contact lasts.
var route:=PackedVector3Array()


func fit(mesh: ArrayMesh) -> void:
	var data:=mesh.surface_get_arrays(0)
	var xyz: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var tone: PackedColorArray=data[Mesh.ARRAY_COLOR]
	var patch:=PackedVector3Array()
	for j in xyz.size():
		var p:=xyz[j]
		if p.z>-.046 or absf(p.y+.029)>.021 or p.x<.002 or p.x>.079: continue
		if absf(tone[j].b-.25)>.02: continue
		p.x*=1.-.072*(1.-smoothstep(-.085,-.017,p.y))
		patch.append(p)
	route.clear()
	for k in 17:
		var s:=float(k)/16.
		var q:=Vector3(.016+.043*s,-.026-.007*s,.0)
		var sum:=.0
		for p in patch:
			var d:=Vector2(q.x-p.x,q.y-p.y)/.005
			var weight:=exp(-d.length_squared())
			q.z+=weight*p.z
			sum+=weight
		q.z=q.z/sum if sum>.00001 else -.108+.024*s
		q.z-=.0038*(1.-smoothstep(.028,.039,q.x))
		route.append(q)


func target(u: float) -> Vector3:
	var t:=clampf(u,.0,1.)*16.
	var k:=mini(floori(t),15)
	return route[k].lerp(route[k+1],t-k)


func normal_at(u: float) -> Vector3:
	var tangent:=target(u+.1)-target(u-.1)
	return Vector3.UP.cross(tangent).normalized()


func brush(hand, pose: Transform3D, head: Transform3D, skin: ShaderMaterial, u: float, reach: float) -> void:
	var mat: ShaderMaterial=hand.mesh.material_override
	if reach<.92:
		skin.set_shader_parameter(&"pad109",Vector4.ZERO)
		mat.set_shader_parameter(&"cheek109",Vector4.ZERO)
		return
	var surface:=head*target(u)
	var outward: Vector3=(head.basis.inverse().transposed()*normal_at(u)).normalized()
	var radius:=.041
	var point:=pose.affine_inverse()*(surface-outward*radius)
	mat.set_shader_parameter(&"cheek109",_ball(point,radius))
	var p: Vector4=hand.contact108.posed[8]
	var tip:=head.affine_inverse()*(pose*Vector3(p.x,p.y,p.z))
	skin.set_shader_parameter(&"pad109",_ball(tip,p.w/.94))
