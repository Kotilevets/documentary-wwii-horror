class_name HandRig
extends RefCounted
## A palm and five continuous, skinned digits. The wrist points along -Z,
## the backs of the fingers face +Y. Profiles and rest offsets are in mm.
## The arms share meshes and bind poses. Contact fields are per wrist.

const BASE := [Vector3(-24, 0, -68), Vector3(-8, 1, -72), Vector3(8, 0, -69),
		Vector3(23, -2, -62), Vector3(-19, -4, -26)]
const LENGTH := [Vector3(34, 22, 17), Vector3(37, 24, 18), Vector3(35, 22, 17),
		Vector3(28, 17, 15), Vector3(32, 24, 20)]
const WIDTH := [8.4, 8.6, 8.0, 7.0, 10.1]
const DIGITS := ["Index", "Middle", "Ring", "Little", "Thumb"]
const WET_SLEEVE := preload("res://src/rendering/shaders/wet_sleeve.gdshader")
const Wear := preload("res://src/rendering/road_wear.gd")

const FLESH := preload("res://src/player/hand_skin87.gdshader")
const Maps91 := preload("res://src/rendering/hand_maps91.gd")
const RECEIVER := preload("res://src/player/hand_contact88.gdshader")
const SIDES := 40
const PALM108 := 56
static var _shared_skin: ArrayMesh
static var _shared_wool: ArrayMesh

const Cuff := preload("res://src/player/cuff105.gd")
const Support := preload("res://src/player/support107.gd")
var effort105 := .0
var _opposition106 := .0
var _tendons106 := Vector4.ZERO
var wrist: Skeleton3D
var sleeve: MeshInstance3D
var skin: MeshInstance3D
var _player: Player
var _dry: Material
var _wet: ShaderMaterial
var _shape := Vector4.ZERO
var _space := Transform3D.IDENTITY
var _pads := PackedVector4Array()
var _hinges92 := PackedVector4Array()
var _receivers: Array[MeshInstance3D] = []
var _bread107 := PackedVector4Array()
var _bread_size107 := .0
var _other107 := Transform3D.IDENTITY
var _layers107 := Vector2.ZERO
var _partner109: WeakRef
var _peer109 := Transform3D.IDENTITY
var _pressure109 := .0
var _body109 := Vector4.ZERO
var _body_frame109 := Transform3D.IDENTITY


## Static vignette. Place the returned node at the centre of the base of
## the cup. No Player, signals, processing, animation or world interactions.
static func beside_cup(radius := 0.045) -> Node3D:
	var root := Node3D.new()
	root.name = "RestingHand"
	var hand := HandRig.new()
	hand.mount(root)
	# The palm lies against the side of the enamel. Turn the thumb up
	# near the lip and close the four fingers around the far side.
	hand.wrist.position = Vector3(radius + 0.032, 0.042, 0.050)
	hand.wrist.rotation_degrees = Vector3(0.0, 16.0, -88.0)
	hand.pose(Vector4(0.36, 0.41, 0.38, 0.28), 0.0, 0.04)
	# The thumb opposes the other fingers on the near wall. Aim each
	# segment in cup space, preserving its actual bone length.
	var parent := hand.wrist.basis
	var last: Vector3 = hand.wrist.transform * (BASE[4] * 0.001)
	var arcs := [Vector3(0.043, 0.071, 0.046), Vector3(0.022, 0.076, 0.055),
			Vector3(0.002, 0.070, 0.053)]
	for i in 3:
		var direction := last.direction_to(arcs[i])
		var aim := Basis.looking_at(direction, Vector3.UP)
		hand.wrist.set_bone_pose_rotation(13 + i, (parent.inverse() * aim).get_rotation_quaternion())
		parent = aim
		last += direction * LENGTH[4][i] * 0.001
	hand.aim_sleeve(hand.wrist.position + Vector3(0.15, 0.028, 0.34))
	hand.touch_axis(hand.wrist.transform.affine_inverse()*Vector3.ZERO,
			hand.wrist.basis.inverse()*Vector3.UP,radius,.81)
	hand._sample_pads()
	root.rotation.y = deg_to_rad(20.0)
	# Here the table, hand and light share one world. Only first-person
	# meshes must not cast a shadow across the scene in front of the camera.
	hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hand.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return root


func mount(root: Node3D, other: HandRig = null) -> void:
	wrist = Skeleton3D.new()
	wrist.name = "Wrist"
	root.add_child(wrist)
	var binds := Skin.new() if other == null else other.skin.skin
	wrist.add_bone("Palm")
	if other == null:
		binds.add_bind(0, Transform3D.IDENTITY)
	for digit in 5:
		var origin := Vector3.ZERO
		for i in 3:
			var id := wrist.get_bone_count()
			wrist.add_bone("%s%d" % [DIGITS[digit], i])
			var offset: Vector3 = BASE[digit] if i == 0 else Vector3.FORWARD * LENGTH[digit][i - 1]
			offset *= 0.001
			origin += offset
			wrist.set_bone_parent(id, 0 if i == 0 else id - 1)
			wrist.set_bone_rest(id, Transform3D(Basis.IDENTITY, offset))
			wrist.reset_bone_pose(id)
			if other == null:
				binds.add_bind(id, Transform3D(Basis.IDENTITY, -origin))
	if not _shared_skin:
		_shared_skin = _hand_mesh()
		_shared_wool = _sleeve_mesh()
	skin = _part(wrist, _shared_skin)
	tint_skin(Color("be8d73"),.13,.37)
	skin.name = "Hand"
	skin.skeleton = ^".."
	skin.skin = binds
	wrist.skeleton_updated.connect(_sample_pads)
	wrist.tree_exiting.connect(_release109)
	skin.custom_aabb = AABB(Vector3(-0.13, -0.13, -0.18), Vector3(0.23, 0.20, 0.25))
	sleeve = _part(root, _shared_wool)
	sleeve.name = "Sleeve"
	var ancestor: Node = root
	while ancestor != null and not ancestor is Player:
		ancestor = ancestor.get_parent()
	_player = ancestor as Player
	_sample_pads()


func tint_skin(tint: Color, maturity := .35, dirt := .12) -> void:
	var custom := ShaderMaterial.new()
	custom.shader = FLESH
	Maps91.bind(custom)
	custom.set_shader_parameter(&"hand_seed91",float(tint.r8*3+tint.g8*5+tint.b8*7)/17.)
	custom.set_shader_parameter(&"complexion",tint)
	custom.set_shader_parameter(&"age",maturity)
	custom.set_shader_parameter(&"soil",dirt)
	skin.material_override = custom
	if not _pads.is_empty():
		custom.set_shader_parameter(&"pads88",_pads)
		custom.set_shader_parameter(&"hinges92",_hinges92)
		custom.set_shader_parameter(&"tension105",_tendons106)
		custom.set_shader_parameter(&"oppose106",_opposition106)
		if not _bread107.is_empty(): custom.set_shader_parameter(&"crust107",_bread107)
		custom.set_shader_parameter(&"wrap107",_other107)
		custom.set_shader_parameter(&"layers107",_layers107)
		if _partner109 and _partner109.get_ref():
			_bind109(_partner109.get_ref() as HandRig,_peer109,_pressure109)
		if _body109.w!=.0:
			custom.set_shader_parameter(&"body109",_body109)
			custom.set_shader_parameter(&"bodyFrame109",_body_frame109)
		_send_contact()


## Capsule ends in posed wrist space. Capture AFTER all overrides, including
## scenes which set the bone quaternions directly instead of using pose().
func _sample_pads() -> void:
	_pads.resize(15)
	_hinges92.resize(10)
	for d in 5:
		var bone := 2+3*d
		var proximal := wrist.get_bone_global_pose(bone-1)
		var middle := wrist.get_bone_global_pose(bone)
		var a := middle.origin*1000.
		var b := wrist.get_bone_global_pose(bone+1)
		var end: Vector3 = b.origin*1000.-b.basis.z*(LENGTH[d].z*.69)-b.basis.y*.91
		var mid := b.origin*1000.
		var r: float = WIDTH[d]
		# A linear blend shrinks the extensor side by cos(bend/2).
		# Measure the real bones, including direct poses from the props.
		for j in 2:
			var before := proximal if j==0 else middle
			var after := middle if j==0 else b
			var bisector := .5*(before.basis.y+after.basis.y)
			var loss := clampf(1.-bisector.length(),.0,.38)
			var axis := bisector.normalized()
			_hinges92[2*d+j] = Vector4(axis.x,axis.y,axis.z,r*loss*(.91 if j==0 else .76))
		_pads[d*3] = Vector4(a.x,a.y,a.z,r*.94)
		_pads[d*3+1] = Vector4(mid.x,mid.y,mid.z,r*.80)
		_pads[d*3+2] = Vector4(end.x,end.y,end.z,r*.73)
	# Also read directly posed grasps (pencil, spoon, latch). Keep the
	# tension from each chain separate at the extensor ridges.
	var tendons := Vector4.ZERO
	for d in 4:
		var middle := Basis(wrist.get_bone_pose_rotation(2+3*d))
		tendons[d]=smoothstep(.06,1.58,acos(clampf(middle.z.z,-1.,1.)))
	effort105=tendons.dot(Vector4(.28,.29,.24,.19))
	_tendons106=tendons
	# Measure the thumb after IK. A straight thumb at the side of the
	# hand must not tense the thenar pad just because a finger curls.
	var tip := _pads[14]
	_opposition106=.55*smoothstep(9.,49.,-tip.y)+.45*smoothstep(-54.,-8.,tip.x)
	skin.material_override.set_shader_parameter(&"oppose106",_opposition106)
	skin.material_override.set_shader_parameter(&"tension105",tendons)
	_fit105()
	skin.material_override.set_shader_parameter(&"pads88",_pads)
	skin.material_override.set_shader_parameter(&"hinges92",_hinges92)
	for receiver in _receivers:
		if is_instance_valid(receiver) and receiver.is_visible_in_tree():
			_project(receiver)


## Contact is local to the moving hand. Only the prop's visible mesh receives
## the shadow, leaving its imported material, texture and UVs untouched.
func shade_prop(prop: Node3D) -> void:
	for receiver: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
		if receiver.material_overlay:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = RECEIVER
		receiver.material_overlay = mat
		_receivers.append(receiver)
		_project(receiver)


func _project(receiver: MeshInstance3D) -> void:
	var mat := receiver.material_overlay as ShaderMaterial
	var frame := wrist.global_transform.affine_inverse()*receiver.global_transform
	mat.set_shader_parameter(&"wrist88",frame)
	mat.set_shader_parameter(&"pads88",_pads)


func _fit105() -> void:
	if sleeve:
		Cuff.fit(sleeve,wrist,maxf(effort105,.74*_shape.w),_shape,_space,_pads)
		var local := sleeve.transform.affine_inverse()*wrist.transform
		local.origin *= 1000.
		skin.material_override.set_shader_parameter(&"cloth107",local)
		skin.material_override.set_shader_parameter(&"seam107",Vector3(
				sleeve.get_blend_shape_value(Cuff.Mode.RADIAL),
				sleeve.get_blend_shape_value(Cuff.Mode.DORSAL),
				sleeve.get_blend_shape_value(Cuff.Mode.GATHER)) if sleeve.visible else Vector3(0,0,-1))


func fit_bread107(holder: Node3D, parts: Array[Node]) -> void:
	_bread107 = Support.bread(holder,parts)
	if _bread107.size()==Support.PLANES:
		skin.material_override.set_shader_parameter(&"crust107",_bread107)


## Correct deep contacts with the whole wrist before compressing skin.
## Follow a continuous outward direction around the other arm. A radial
## normal taken from the closest finger would flip if it crossed the axis.
func clear_wrap107(other: Transform3D, press: float, wind: float, tuck: float, roll: float) -> void:
	_sample_pads()
	var local := other.affine_inverse()*wrist.transform
	local.origin*=1000.
	var a := lerpf(.34,PI*.5,tuck)-.5*roll
	var side := Vector3(-cos(a),sin(a),.0)
	var push := .0
	for c in _pads:
		var p := local*Vector3(c.x,c.y,c.z)
		if p.z+c.w< -30.: continue
		var outer := 34.+6.*smoothstep(42.,68.,p.z)+11.*smoothstep(80.,160.,p.z)
		if wind>.0:
			var u := (p.z-13.)/(.08+.92*wind)
			var layer := smoothstep(-8.,.0,u)*(1.-smoothstep(46.,57.,u))
			outer=maxf(outer,34.+(5.+6.*smoothstep(24.,45.,u))*layer)
		var radius := outer+c.w
		var tangent := p.x*side.y-p.y*side.x
		# Smooth upper bound on the half chord. Ease out once the
		# fingertip takes over and the other fingers are extended.
		var gap := radius-p.dot(side)-.42*tangent*tangent/radius
		push=maxf(push,gap*smoothstep(-30.,7.,p.z+c.w))
	wrist.position+=other.basis*side*(push*.001*smoothstep(.0,.44,press)*(1.-smoothstep(.78,1.,tuck)))


## Both the mirrored sleeve and the gauze wind in the other arm's frame.
## This stays independent of the primary fingertip contact during tucking.
func guard_wrap107(other: Transform3D, amount: float, winding: float) -> void:
	_other107 = other.affine_inverse()*wrist.transform
	_other107.origin *= 1000.
	_layers107 = Vector2(amount,winding).clamp(Vector2.ZERO,Vector2.ONE) if amount>.0 else Vector2.ZERO
	skin.material_override.set_shader_parameter(&"wrap107",_other107)
	skin.material_override.set_shader_parameter(&"layers107",_layers107)


## Bind AFTER both poses, including direct bone overrides. All distances in
## the shader are local millimetres. Keep the full reflection and scale of
## each partner, even for an adult and child in different scene branches.
static func pair109(a: HandRig, b: HandRig, amount := 1.) -> void:
	if a: a._release109()
	if b: b._release109()
	if not a or not b or a==b or amount<=.0: return
	for h: HandRig in [a,b]:
		if not is_instance_valid(h.wrist) or not h.wrist.is_inside_tree() or not h.wrist.visible \
				or not is_instance_valid(h.skin) or not h.skin.visible: return
		if absf(h.wrist.global_basis.determinant())<.0000001: return
	var frame := b.wrist.global_transform.affine_inverse()*a.wrist.global_transform
	frame.origin*=1000.
	# Include the heel and curled thumb as well as straight fingertips.
	const AREA := AABB(Vector3(-106,-125,-163),Vector3(184,198,219))
	if not (frame*AREA).intersects(AREA): return
	a._sample_pads()
	b._sample_pads()
	var inverse := frame.affine_inverse()
	var first := a._bounds109()
	var second := b._bounds109()
	if not (frame*first).intersects(second.grow(18.)) \
			or not (inverse*second).intersects(first.grow(18.)): return
	a._bind109(b,frame,minf(amount,1.))
	b._bind109(a,inverse,minf(amount,1.))


func _bounds109() -> AABB:
	var region := AABB(Vector3(-40,-24,-81),Vector3(76,44,100))
	for tip in _pads:
		var p := Vector3(tip.x,tip.y,tip.z)
		var half := Vector3.ONE*(tip.w+3.)
		region=region.expand(p-half).expand(p+half)
	return region


func _bind109(other: HandRig, frame: Transform3D, strength: float) -> void:
	_partner109=weakref(other)
	_pressure109=strength
	_peer109=frame
	var mat := skin.material_override as ShaderMaterial
	mat.set_shader_parameter(&"peerPads109",other._pads)
	mat.set_shader_parameter(&"peer109",frame)
	mat.set_shader_parameter(&"pressure109",strength)


func _release109() -> void:
	if not _partner109: return
	var other := _partner109.get_ref() as HandRig
	_partner109=null
	_pressure109=.0
	if is_instance_valid(skin):
		skin.material_override.set_shader_parameter(&"pressure109",.0)
	if other and other._partner109 and other._partner109.get_ref()==self:
		other._release109()


## Independent of held objects. Negative load selects a yielding garment.
## Centre and half-axes in local metres, like touch_oval().
func touch_body109(center: Vector3, radii: Vector3, amount: float, fabric := false,
		axes := Basis.IDENTITY) -> void:
	var load109 := clampf(amount,.0,1.) if radii[radii.min_axis_index()]>.0 else .0
	var r := radii*1000.
	_body109=Vector4(r.x,r.y,r.z,-load109 if fabric else load109)
	if load109>.0:
		_body_frame109=Transform3D(axes,center*1000.).affine_inverse()
		skin.material_override.set_shader_parameter(&"bodyFrame109",_body_frame109)
	skin.material_override.set_shader_parameter(&"body109",_body109)


func _send_contact() -> void:
	_fit105()
	skin.material_override.set_shader_parameter(&"contact88",_shape)
	skin.material_override.set_shader_parameter(&"bread107",_bread_size107)
	if _shape.w>0.:
		skin.material_override.set_shader_parameter(&"frame88",_space)


## Zero axes describe a plane (normal Y) or an elliptical shaft (axis X).
## All inputs are in wrist space in metres. Mirroring and camera scaling
## belong to the parent transform, outside the local distance calculation.
func touch_surface(point: Vector3, normal: Vector3, amount: float, two_sided := false,
		half := Vector2.ZERO, frame := Basis.IDENTITY, thickness := .0003) -> void:
	var y := normal.normalized()
	if two_sided and half.x>.0 and half.y>.0:
		var plane := Basis(frame.x,y,frame.y).orthonormalized()
		touch_oval(point,Vector3(half.x,-maxf(.00001,thickness),half.y),amount,plane)
		return
	var x := y.cross(Vector3.BACK if absf(y.z)<.95 else Vector3.RIGHT).normalized()
	touch_oval(point,Vector3.DOWN*thickness if two_sided else Vector3.ZERO,amount,Basis(x,y,x.cross(y)))


func touch_axis(point: Vector3, axis: Vector3, radius: float, amount: float) -> void:
	var x := axis.normalized()
	var z := x.cross(Vector3.UP if absf(x.y)<.95 else Vector3.BACK).normalized()
	touch_oval(point,Vector3(.0,radius,radius),amount,Basis(x,z.cross(x),z))


func touch_oval(center: Vector3, radii: Vector3, amount: float, axes := Basis.IDENTITY,
		bread_width := .0) -> void:
	_bread_size107 = bread_width*1000. if _bread107.size()==Support.PLANES and amount>.0 else .0
	_space = Transform3D(axes,center*1000.).inverse()
	_shape = Vector4(radii.x*1000.,radii.y*1000.,radii.z*1000.,clampf(amount,.0,1.))
	_send_contact()


## Override just this instance. Sleeves share a mesh and the shelter view
## assigns its own darker wool after mount, before posing the hand.
func set_wetness(amount: float) -> void:
	var palm := skin.material_override as ShaderMaterial
	if palm and palm.shader==FLESH:
		palm.set_shader_parameter(&"damp",clampf(amount,0.,1.))
	if amount <= 0.0:
		if _wet != null and sleeve.material_override == _wet:
			sleeve.material_override = _dry
		return
	if _wet == null:
		_wet = ShaderMaterial.new()
		_wet.shader = WET_SLEEVE
		_wet.set_shader_parameter(&"wash", Wear.noise_tile())
	if sleeve.material_override != _wet:
		_dry = sleeve.material_override
		var wool := sleeve.get_active_material(0) as StandardMaterial3D
		if wool == null:
			return
		_wet.set_shader_parameter(&"tint", wool.albedo_color)
		_wet.set_shader_parameter(&"dry_roughness", wool.roughness)
		_wet.set_shader_parameter(&"dry_specular", wool.metallic_specular)
		sleeve.material_override = _wet
	_wet.set_shader_parameter(&"wetness", minf(amount, 1.0))


func aim_sleeve(elbow: Vector3) -> void:
	sleeve.position = wrist.position
	var back := elbow-wrist.position
	if back.length_squared()<.000001:
		back=wrist.basis.z
	back=back.normalized()
	# Limit an extreme wrist fold at the bottom of the view. Keep the
	# forearm clear of the fingers when the item passes the camera.
	var axis := wrist.basis.z.normalized()
	var angle := axis.angle_to(back)
	if angle>1.17:
		var pole := axis.cross(back)
		if pole.length_squared()<.000001:
			pole=wrist.basis.x
		back=axis.rotated(pole.normalized(),1.17)
	# Transport the wrist frame along the arm without a world-up pole
	# flip. A partial return to vertical keeps the seam from following
	# every small axial rotation of the hand.
	var carry := Basis(Quaternion(axis,back))*wrist.basis.orthonormalized()
	var upright := Vector3.UP.slide(back)
	var roll := carry.y.signed_angle_to(upright.normalized(),back)
	sleeve.basis=Basis(back,.42*sin(roll)*upright.length())*carry
	_fit105()


func bandage() -> MeshInstance3D:
	var rings := [
		Vector3(-58, 34, 30), Vector3(-58, 45, 43), Vector3(-55, 45, 43),
		Vector3(-48, 40, 37), Vector3(-48, 42, 39), Vector3(-44, 41, 38),
		Vector3(-35, 38, 35), Vector3(-35, 40, 37), Vector3(-31, 39, 36),
		Vector3(-23, 37, 34), Vector3(-23, 39, 36), Vector3(-18, 38, 35),
		Vector3(-13, 36, 34), Vector3(-13, 30, 26)
	]
	var surface := _surface(0.94)
	const ROW := 88
	for i in rings.size():
		var r: Vector3 = rings[i]
		for j in ROW:
			var theta := TAU * j / ROW
			var z := -r.x + sin(theta + float(i) * 0.4) * 2.4
			_vertex(surface, Vector3(r.y * cos(theta), r.z * sin(theta), z), 0.55 if i % 3 == 0 else 0.76)
	_strip(surface, 0, rings.size(), ROW)
	surface.generate_normals()
	var part := _part(sleeve,surface.commit())
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://src/player/gauze109.gdshader")
	part.material_override=mat
	return part


## MCP, PIP and DIP joints curl in sequence. The little finger rotates
## into the palm. The thumb opposes the other fingers across the palm.
func pose(curl: Vector4, thumb: float, spread: float) -> void:
	_release109()
	if _body109.w!=.0:
		touch_body109(Vector3.ZERO,Vector3.ZERO,.0)
	if _layers107.x>.0:
		_layers107 = Vector2.ZERO
		skin.material_override.set_shader_parameter(&"layers107",_layers107)
	if _shape.w>0.:
		_bread_size107 = .0
		_shape.w = .0
		_send_contact()
	if is_instance_valid(_player):
		set_wetness(_player.sleeve_wetness)
	var together := minf(thumb,minf(curl.x,.5*(curl.y+curl.z)))
	var fist := smoothstep(.63,.995,together)
	for digit in 4:
		var f := clampf(curl[digit], 0.0, 1.0)
		var joint := 1 + 3 * digit
		# Flexion progressively adducts the digits towards a relaxed arch.
		# The distal joint follows the middle joint rather than moving
		# through the same range at the same time as the knuckle.
		var fan := (1.5-digit)*(5.6*spread*(1.-f)-.86*f)
		# Let the outer pair follow the shared flexor without moving
		# an explicitly extended index or changing the closed grip.
		if digit>=2:
			var adjacent := curl[5-digit]
			f+=.14*(clampf(adjacent,.0,1.)-f)*4.*f*(1.-f)
		var hinge := smoothstep(.015,.976,f)
		var flex := (53.5+2.35*digit)*f
		var middle := 4.+(75.5+2.45*digit)*hinge
		var distal := 2.35+(middle-4.)*(.46+.102*smoothstep(.22,.96,f))
		# Bring the pads back towards the palm at full closure. Keep the
		# broader arc when carrying a handle or extending a single digit.
		var seat := minf(fist,smoothstep(.63,.995,f))
		flex+=(19.-.65*digit)*seat
		middle+=6.*seat
		distal+=10.*seat
		_rotate(joint,-2.-flex,fan,-digit*3.1*f)
		_rotate(joint+1,-middle,0.,0.)
		_rotate(joint+2,-distal,0.,0.)
	# Swing outside the curling index first. Only after the fingers have
	# cleared the thumb does the first ray roll across their outer pads.
	# A lone pinch, an extended index and authored bone overrides stay free.
	var arc := smoothstep(.32,.748,together)
	var close := smoothstep(.67,.994,together)
	var saddle := Vector3(-7.-38.*thumb,54.-27.*thumb,53.+19.*thumb)
	var hinge := Vector3(-17.-34.*thumb,-12.-17.*thumb,-7.-28.*thumb)
	saddle=saddle.lerp(Vector3(-48.6,69.,40.5).lerp(Vector3(-47.,75.6,41.6),close),arc)
	hinge=hinge.lerp(Vector3(-47.,-14.9,-42.4).lerp(Vector3(-57.56,4.89,-40.62),close),arc)
	_rotate(13,saddle.x,saddle.y,saddle.z)
	_rotate(14,hinge.x,hinge.y,.0)
	_rotate(15,hinge.z,.0,.0)


## A transverse handle in wrist space. Each joint takes the tangent
## to its own section of the inflated object. The thumb bends around
## the opposite edge. All five chains retain their rest lengths.
func clasp(center: Vector3, cross_section: Vector2, amount: float, half_length := .0,
		opposition := true) -> void:
	touch_oval(center,Vector3(half_length,cross_section.x,cross_section.y),amount)
	if amount<=.0:
		return
	var reach := clampf(amount,.0,1.)
	for digit in (5 if opposition else 4):
		var thumb := digit==4
		var point: Vector3 = BASE[digit]*.001
		var side := -1. if thumb else 1.
		var parent := Basis.IDENTITY
		var previous := -.025 if thumb else -.23
		for i in 3:
			var segment: float = LENGTH[digit][i]*.001
			# A small lateral displacement avoids four parallel cylinders.
			# Axial length remains exact even on a short little finger.
			var dx: float = [.00036,-.00015,-.00049,-.00089][digit if not thumb else 0]
			dx *= [1.,.71,.42][i]
			if thumb:
				dx = [-.008,.005,.012][i]
			var off := absf(point.x+.5*dx-center.x)
			var radius := Vector2(cross_section.y,cross_section.x)
			if half_length>0.:
				# The shoulders of the loaf narrow towards the two ends.
				radius *= sqrt(maxf(.18,1.-pow(off/half_length,2.)))
			var pulp: float = WIDTH[digit]*[.994,.922,.858][i]*.001
			var axes := radius+Vector2.ONE*pulp
			var d := point-center
			var ray := Vector2(side*d.z,d.y)/axes
			var tangent := ray.angle()-asin(1./maxf(1.,ray.length()))
			var dir := Vector2.from_angle(tangent)*axes
			var a := dir.angle()
			if a<previous-PI:
				a += TAU
			# Limit the interphalangeal joints even on a narrow haft.
			a = clampf(a,previous,previous+[1.83,1.8,1.16][i])
			var extent := sqrt(maxf(.0,segment*segment-dx*dx))
			var target := Vector3(dx,-sin(a)*extent,-side*cos(a)*extent)
			var up := Vector3(.0,cos(a),-side*sin(a))
			if thumb:
				up = up.rotated(target.normalized(),.49)
			var basis := Basis.looking_at(target.normalized(),up)
			var joint := 1+digit*3+i
			var local := (parent.inverse()*basis).get_rotation_quaternion()
			# Ulnar fingers wrap first. Thumb opposition follows the
			# index. All five are locked at the same final contact.
			var delay := .132 if thumb else .028*(3-digit)
			var follow := smoothstep(delay+.044*i,.94+.015*i+.025*float(thumb),reach)
			wrist.set_bone_pose_rotation(joint,wrist.get_bone_pose_rotation(joint).slerp(local,follow))
			parent = basis
			previous = a
			point += target


func _rotate(id: int, x: float, y: float, z: float) -> void:
	wrist.set_bone_pose_rotation(id, Quaternion.from_euler(Vector3(x, y, z) * (PI / 180.0)))


static func _part(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(part)
	return part


static func _surface(roughness: float) -> SurfaceTool:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = roughness
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface


## Stitch adjacent rings.
static func _strip(surface: SurfaceTool, start: int, count: int, sides: int) -> void:
	for i in count - 1:
		for j in sides:
			var a := start + i * sides + j
			var b := start + i * sides + (j + 1) % sides
			surface.add_index(a)
			surface.add_index(b)
			surface.add_index(a + sides)
			surface.add_index(b)
			surface.add_index(b + sides)
			surface.add_index(a + sides)


static func _weights(surface: SurfaceTool, a: int, b: int, t: float) -> void:
	surface.set_bones(PackedInt32Array([a, b, 0, 0]))
	surface.set_weights(PackedFloat32Array([1.0 - t, t, 0.0, 0.0]))


static func _vertex(surface: SurfaceTool, point: Vector3, value: float) -> void:
	surface.set_color(Color(value, value, value))
	surface.add_vertex(point * 0.001)


## A critically damped unit step sampled against a smooth motion, in seconds.
## Reconstruct the filter from the gesture clock on each seek. The catch at
## the end of the move brings the hand exactly onto its authored support.
static func lag108(t: float, start: float, finish: float, response := .024) -> float:
	if t<=start: return .0
	if t>=finish: return 1.
	var u := (t-start)/(finish-start)
	var now := smoothstep(.0,1.,u)
	if response<=.0: return now
	var tau := minf(response,.15*(finish-start))
	# Integrate the impulse h(s)=s*exp(-s) over short bins. With s
	# in units of tau the result is independent of render frequency.
	var area := .0
	var tail := 1.
	for i in 12:
		var s := float(i+1)*.625
		var remaining := (1.+s)*exp(-s)
		area+=(tail-remaining)*smoothstep(start,finish,t-(s-.3125)*tau)
		tail=remaining
	return lerpf(area/(1.-tail),now,smoothstep(.55,1.,u))


func _hand_mesh() -> ArrayMesh:
	var surface := _surface(0.74)
	# The palm pivots independently of the sleeve. Round off its hidden
	# end inside a 26 mm sphere about the pivot so even a bent wrist fits
	# within the 28 mm cuff. The lining closes the gap behind it.
	var rings := [
		Vector3(-24, 0.1, 0.1), Vector3(-22, 11, 10), Vector3(-17, 18, 15),
		Vector3(-12, 21, 16), Vector3(-6, 23, 16),
		Vector3(3, 25, 16), Vector3(10, 25, 15), Vector3(18, 27, 16),
		Vector3(26, 30, 17), Vector3(33, 32, 17), Vector3(42, 34, 16),
		Vector3(51, 35, 15)
	]
	_weights(surface, 0, 0, 0.0)
	var palm: Array[Vector3] = []
	for j in range(1,rings.size()):
		var low: Vector3 = rings[j-1]
		var high: Vector3 = rings[j]
		var steps := ceili((high.x-low.x)/2.5)
		for k in steps:
			palm.append(low.lerp(high,float(k)/steps))
	palm.append(rings.back())
	var socket_start := 0
	var socket_end := 0
	var rim := PackedVector3Array()
	var palm_ids := PackedInt32Array()
	var first := 0
	for row in palm.size():
		var r := palm[row]
		if r.x==18.: socket_start=row
		if r.x==42.: socket_end=row
		for j in 56:
			if r.x>18. and r.x<42. and j>26 and j<35:
				palm_ids.append(-1)
				continue
			palm_ids.append(first)
			first+=1
			var angle := TAU * j / 56.0
			var x := r.y * cos(angle)
			var y := r.z * signf(sin(angle)) * pow(absf(sin(angle)), 0.64)
			var z := -r.x
			# The heel of the thumb is fuller than the outer edge.
			var pad := exp(-pow((r.x - 31.0) / 18.0, 2.0)) * clampf(-x / 20.0, 0.0, 1.0)
			x -= pad * 5.0
			y -= pad * 4.4
			var value := 0.49
			if y > 0.0:
				var tendon := 0.0
				var knuckles := 0.0
				for digit in 4:
					var knuckle: Vector3 = BASE[digit]
					var axis := knuckle.x * lerpf(0.44, 1.0, clampf(r.x / -knuckle.z, 0.0, 1.0))
					tendon += exp(-pow((x - axis) / 2.9, 2.0))
					knuckles += exp(-pow((x - axis) / 5.3, 2.0) - pow((r.x + knuckle.z + 3.0) / 6.7, 2.0))
				var ridge := tendon * smoothstep(-8.0, 26.0, r.x) * (1.0 - smoothstep(56.0, 73.0, r.x))
				y += 1.04 * ridge + 2.9 * knuckles
				value = 0.57 + 0.055 * ridge - 0.049 * knuckles
			elif r.x > 0.0:
				# The arch between the two pads runs out under the fingers.
				# Curve both transverse folds around the base of the thumb.
				var heel := exp(-pow((x - 16.0) / 11.0, 2.0) - pow((r.x - 27.0) / 19.0, 2.0))
				var hollow := exp(-pow((x - 2.0) / 10.0, 2.0) - pow((r.x - 33.0) / 15.0, 2.0))
				var crease := exp(-pow((r.x - 51.0 - 0.18 * x + 0.006 * x * x) / 3.0, 2.0))
				crease += exp(-pow((x + 3.0 + 0.028 * pow(r.x - 25.0, 2.0)) / 2.4, 2.0))
				crease += exp(-pow((r.x - 9.0 - 0.10 * x) / 2.3, 2.0))
				crease *= clampf(-y / 11.0, 0.0, 1.0)
				y += 2.05 * hollow - 1.84 * heel + 0.64 * crease
				value += 0.03 * heel - 0.045 * hollow - 0.092 * crease
			z += 8.0 * pow(absf(x / 34.0), 2.0) * smoothstep(44.0, 74.0, r.x)
			surface.set_uv(Vector2(x,r.x))
			surface.set_uv2(Vector2(sin(angle),.0))
			if row==palm.size()-1: rim.append(Vector3(x,y,z))
			_vertex(surface, Vector3(x, y, z), value)
	# Reserve the thenar aperture for the thumb. All other rings
	# stay continuous up to the knuckles instead of ending in a cap.
	for row in palm.size()-1:
		for i in PALM108:
			if row>=socket_start and row<socket_end and i>=26 and i<35: continue
			var a := row*PALM108+i
			var b := row*PALM108+(i+1)%PALM108
			_quad108(surface,palm_ids[a],palm_ids[b],palm_ids[a+PALM108],palm_ids[b+PALM108])
	var roots := PackedInt32Array()
	var ends := PackedVector3Array()
	for digit in 5:
		roots.append(first)
		first = _finger(surface, first, digit,ends)
	_web108(surface,roots,ends,rim,first)
	_thumb108(surface,socket_start,socket_end,roots[4],palm_ids)
	surface.generate_normals()
	return surface.commit()


static func _quad108(surface: SurfaceTool, a: int, b: int, c: int, d: int) -> void:
	for index: int in [a,b,c,b,d,c]:
		surface.add_index(index)


static func _thumb108(surface: SurfaceTool, start: int, end: int, root: int,
		palm_ids: PackedInt32Array) -> void:
	# The increasing ring angle goes from the radial side to the nail.
	# The matching aperture travels round the side of the thenar mound.
	var hole := PackedInt32Array()
	for j in range(28,26,-1): hole.append(end*PALM108+j)
	for row in range(end,start,-1): hole.append(row*PALM108+26)
	for j in range(26,35): hole.append(start*PALM108+j)
	for row in range(start,end): hole.append(row*PALM108+35)
	for j in range(35,28,-1): hole.append(end*PALM108+j)
	assert(hole.size()==SIDES)
	for i in SIDES:
		var k := (i+1)%SIDES
		_quad108(surface,palm_ids[hole[i]],palm_ids[hole[k]],root+i,root+k)


static func _web108(surface: SurfaceTool, roots: PackedInt32Array, ends: PackedVector3Array,
		rim: PackedVector3Array, first: int) -> void:
	# Three saddles share the two adjoining finger rings. Dorsal and
	# volar skirts then follow the outside of this four-lobed boundary.
	const S := SIDES/2
	const H := 4
	for d in 3:
		for j in range(-H,H):
			var a := roots[d]+posmod(j,SIDES)
			var b := roots[d]+posmod(j+1,SIDES)
			var c := roots[d+1]+S-j
			_quad108(surface,a,c,b,c-1)
	var contour := PackedInt32Array()
	var where := PackedFloat32Array()
	var offset := PackedInt32Array()
	# Correspondence along the perimeter of the last palm ring. The
	# four narrow troughs between lobes retain their volume under curl.
	for arc in [[3,0,4,.0,4.],[3,4,16,4.,9.],[2,4,16,10.,13.5],[1,4,16,14.5,18.],
			[0,4,16,19.,24.],[0,16,24,24.,32.],[0,24,36,32.,37.],
			[1,24,36,38.,41.5],[2,24,36,42.5,46.],[3,24,36,47.,52.],[3,36,40,52.,56.]]:
		var digit: int = arc[0]
		for j in range(arc[1],arc[2]+1):
			var index := roots[digit]+j
			if j==SIDES or (not contour.is_empty() and contour[-1]==index): continue
			contour.append(index)
			offset.append(digit*SIDES+j)
			where.append(lerpf(arc[3],arc[4],inverse_lerp(arc[1],arc[2],j)))
	var n := contour.size()
	for row in 3:
		var u := .25*(row+1)
		for i in n:
			var j := floori(where[i])
			var back := rim[j].lerp(rim[(j+1)%PALM108],where[i]-j)
			var knuckle := ends[offset[i]]
			var p := back.lerp(knuckle,u)
			var dorsal := clampf(knuckle.y/7.,-1.,1.)
			# Preserve the arch over the metacarpal heads and carry it
			# toward the tendon. The palm side forms a shallow concavity.
			p.y+=sin(PI*u)*dorsal*(2.45 if dorsal>.0 else .7)
			var digit := floori(float(offset[i])/SIDES)
			_weights(surface,0,1+3*digit,.58*u*u)
			surface.set_uv(Vector2(p.x,-p.z))
			surface.set_uv2(Vector2(lerpf(back.y/15.,dorsal,u),.0))
			_vertex(surface,p,.536+.049*dorsal)
			if row==0:
				var k := (i+1)%n
				var a := roots[0]-PALM108
				var start := roundi(where[i])
				var finish := roundi(where[k]) if k>0 else PALM108
				if start!=finish:
					_quad108(surface,a+start,a+finish%PALM108,first+i,first+k)
				else:
					surface.add_index(a+start)
					surface.add_index(first+k)
					surface.add_index(first+i)
	_strip(surface,first,3,n)
	for i in n:
		var k := (i+1)%n
		_quad108(surface,first+2*n+i,first+2*n+k,contour[i],contour[k])


static func _close(surface: SurfaceTool, first: int, n: int) -> void:
	for i in range(1,n-1):
		surface.add_index(first)
		surface.add_index(first+i)
		surface.add_index(first+i+1)


## Interpolate nonuniform anatomical landmarks with limited slopes. A
## stationary local maximum keeps the joint broad without a faceted outline.
static func _slope92(a: Vector2, b: Vector2, c: Vector2) -> float:
	var u := (b.y-a.y)/(b.x-a.x)
	var v := (c.y-b.y)/(c.x-b.x)
	return 2.*u*v/(u+v) if u*v>.0 else .0


static func _rings92(mid: float, distal: float, tip: float) -> Array[Vector2]:
	var keys: Array[Vector2] = [
		Vector2(-10,.06),Vector2(-7,.87),Vector2(-3,1.05),Vector2(1,1.067),
		Vector2(6,.985),Vector2(mid*.48,.913),Vector2(mid-8,.888),
		Vector2(mid-4,.935),Vector2(mid,1.005),Vector2(mid+4,.944),
		Vector2(mid+7,.851),Vector2(distal-6,.795),Vector2(distal-2,.828),
		Vector2(distal,.842),Vector2(distal+tip*.18,.837),Vector2(distal+tip*.39,.859),
		Vector2(distal+tip*.56,.845),Vector2(distal+tip*.74,.78),
		Vector2(distal+tip*.83,.715),Vector2(distal+tip*.90,.633),
		Vector2(distal+tip*.938,.526),Vector2(distal+tip*.965,.412),
		Vector2(distal+tip*.986,.277),Vector2(distal+tip*.996,.153),Vector2(distal+tip,.048)
	]
	var rows: Array[Vector2] = []
	for k in keys.size()-1:
		var a := keys[k]
		var b := keys[k+1]
		var da := _slope92(keys[k-1],a,b) if k else (b.y-a.y)/(b.x-a.x)
		var db := _slope92(a,b,keys[k+2]) if k+2<keys.size() else (b.y-a.y)/(b.x-a.x)
		var near_joint := minf(absf(a.x-mid),absf(a.x-distal))<=4.
		var step_mm := .74 if near_joint or a.x>=distal else 2.6
		# Resolve the MCP weight ramp from the first shared web edge.
		# Two coarse rows here left the first exposed section spanning
		# both sides of the saddle on a flexed hand.
		if a.x==1.: step_mm=.84
		if mid==32. and a.x<24.: step_mm=minf(step_mm,1.05)
		var n := ceili((b.x-a.x)/step_mm)
		for j in n:
			var u := float(j)/n
			var radius := lerpf(a.y,b.y,u*u*(3.-2.*u))
			radius += (b.x-a.x)*u*(1.-u)*(da*(1.-u)-db*u)
			rows.append(Vector2(lerpf(a.x,b.x,u),radius))
	rows.append(keys.back())
	return rows


## Volar tissue spans a longer part of the phalanx. A short symmetric
## weight ramp here would make the inner rows reverse order in a fist.
static func _hinge92(delta: float, span: float, volar: float) -> float:
	var t := clampf(.5+.5*delta/span,.0,1.)
	return lerpf(t*t*(3.-2.*t),t,.84*volar)


func _finger(surface: SurfaceTool, first: int, digit: int, ends: PackedVector3Array) -> int:
	var base: Vector3 = BASE[digit]
	var lengths: Vector3 = LENGTH[digit]
	var width: float = WIDTH[digit]
	var id := 1+3*digit
	var mid := lengths.x
	var distal := mid+lengths.y
	var tip := lengths.z
	var rings := _rings92(mid,distal,tip)
	while rings[0].x<.99: rings.pop_front()
	var radial := .034 if digit==4 else .012*(1.5-digit)
	for r in rings:
		var d := r.x
		var joint := d-mid if d<.5*(mid+distal) else d-distal
		var v := clampf((d-distal)/tip,.0,1.)
		var pulp := exp(-pow((v-.59)/.306,2.))*smoothstep(.0,.42,v)
		var pad := exp(-pow((d-mid*.47)/9.,2.))+.76*exp(-pow((d-mid-lengths.y*.51)/6.,2.))
		var knuckle := exp(-pow(joint/3.62,2.))
		# The paired heads are wider on the proximal side of the hinge.
		# Preserve the longer volar weight ramp under a closed fist.
		var distal_joint := d>mid+.5*lengths.y
		var head := exp(-pow((joint+.93)/(3.04 if distal_joint else 3.91),2.))
		var phalanx := exp(-pow((joint-2.37)/2.29,2.))
		for j in SIDES:
			var angle := TAU*j/SIDES
			var x := cos(angle)
			var z := sin(angle)
			var palm := maxf(-z,.0)
			var back := maxf(z,.0)
			if d<mid*.5:
				_weights(surface,0,id,_hinge92(d,8.+3.*palm,palm))
			elif d<(mid+distal)*.5:
				var spread := lerpf(6.7,minf(lengths.y*.50,1.46*width),palm)
				_weights(surface,id,id+1,_hinge92(d-mid,spread,palm))
			else:
				var spread := lerpf(4.5,minf(lengths.y*.49,1.07*width),palm)
				_weights(surface,id+1,id+2,_hinge92(d-distal,spread,palm))
			# Fat pads are broad towards the palm and slightly offset towards
			# the opposing finger. Keep the two lateral ridges of the joint.
			var lateral := x*(1.+z*z*(.084+.10*pulp))+radial*palm*pulp
			var wall := (1.-palm)*(.033 if distal_joint else .043)
			lateral += wall*x*(1.-z*z)*(head+.45*phalanx)*(1.+radial*x*3.)
			var across := width*r.y*lateral
			if digit!=4:
				across*=.834+.166*smoothstep(1.,13.,d)
			var u := across/width
			var crease := joint+.68*u*u
			var fold := exp(-pow(crease/.91,2.))
			var ripples := exp(-pow((crease-1.61)/.64,2.))+.8*exp(-pow((crease+1.48)/.7,2.))
			var roll := .51*fold+.16*ripples
			var extensor := exp(-pow(across/2.63,2.))*(1.-smoothstep(.04,.31,v))
			var y := z*width*r.y*(.98+.105*x*x)
			y += palm*(roll-.67*pad-.57*pulp)
			y += back*(.72*knuckle+.27*extensor-.38*roll)
			var paired := exp(-pow((absf(u)-.48)/.239,2.))
			y += back*(.29*head*paired+.149*phalanx*extensor)
			y -= .16*palm*pulp*(1.-x*x)
			var value := .56+.04*z-(.036+.12*palm)*fold+.028*back*extensor
			if v>.0:
				y -= width*.181*v
				# The arched plate, inset lateral grooves and raised cuticle
				# are a single surface. The distal lip rolls into the pulp.
				if z>.0 and v<.969:
					var a := (v-.527+.015*u)/.375
					var b := u/(.595+.037*v)
					var edge := 1.-pow(absf(a),4.)-pow(absf(b),3.)
					var crown := width*(.816-.249*v*v-u*u/2.27)
					crown += .145*(1.-absf(u))+.105*u*float(digit-2)
					var blend := smoothstep(-.78,.07,edge)*smoothstep(.0,.56,z)
					blend *= 1.-smoothstep(.905,.969,v)
					var cuticle := exp(-pow((edge+.38)/.3,2.))*(1.-smoothstep(.70,.82,v))
					var lip := .13+.22*smoothstep(.72,.86,v)
					var sulcus := exp(-pow((edge+.085)/.21,2.))
					y = lerpf(y,crown+lip,blend)+(.179*cuticle-.079*sulcus)*back
					value += .024*blend-.018*cuticle
			surface.set_uv(Vector2(across,d))
			surface.set_uv2(Vector2(z,float(digit+1)))
			var point := base+Vector3(across,y,-d)
			if d==1.: ends.append(point)
			_vertex(surface,point,value)
	_strip(surface,first,rings.size(),SIDES)
	_close(surface,first+(rings.size()-1)*SIDES,SIDES)
	return first+rings.size()*SIDES


func _sleeve_mesh() -> ArrayMesh:
	var surface := _surface(0.96)
	# Gathers flatten against a double-turned cuff, with two rows of
	# running stitches. Offset crests keep the folds from reading as rings.
	var rings := [
		Vector3(-535, 68, 61), Vector3(-320, 61, 58), Vector3(-209, 54, 51),
		Vector3(-180, 51, 50), Vector3(-166, 56, 55), Vector3(-148, 48, 45),
		Vector3(-127, 54, 51), Vector3(-113, 48, 45), Vector3(-104, 51, 49),
		Vector3(-87, 43, 41), Vector3(-77, 47, 45), Vector3(-62, 39, 38),
		Vector3(-56, 43, 41), Vector3(-48, 32, 30), Vector3(-46, 35, 32),
		Vector3(-43, 35, 32), Vector3(-41, 33, 30), Vector3(-40, 34, 31),
		Vector3(-39, 33, 30), Vector3(-23, 31, 28), Vector3(-20, 32, 29),
		Vector3(-19, 33, 30), Vector3(-18, 32, 29), Vector3(-15, 32, 29),
		Vector3(-14, 34, 31), Vector3(-10, 33, 30), Vector3(-10, 25, 22),
		Vector3(-22, 24, 21), Vector3(-26, 0.1, 0.1)
	]
	for i in rings.size():
		var r: Vector3 = rings[i]
		for j in 64:
			var angle := TAU * j / 64.0
			var fold := sin(angle * 3.0 + i * 0.58)
			var pleat := sin(angle * 7.0 + i * 0.31) + 0.7 * sin(angle * 11.0 - i * 0.4)
			var shift := 2.3 * pleat + 2.8 * fold if i < 13 else 0.0
			var z := -r.x + (6.0 * fold + 2.0 * pleat if i < 13 else 1.2 * sin(angle))
			var value := 0.23 + 0.032 * pleat + 0.055 * fold if i < 13 else 0.215
			if i in [13, 23, 26]:
				value = 0.105
			if i in [17, 21] and j % 3 != 0:
				value = 0.51
			if j == 11:
				shift += 1.5
				value = 0.39
			if i >= 27:
				shift = 0.0
				value = 0.065
				z = -r.x
			_vertex(surface, Vector3((r.y + shift) * cos(angle), (r.z + shift) * sin(angle), z), value)
	_strip(surface, 0, rings.size(), 64)
	# Dark four-hole cuff button with a raised rim.
	var button := [Vector2(7.5, 27), Vector2(7.5, 31.5), Vector2(7.0, 32.5),
			Vector2(6.0, 32.5), Vector2(5.5, 31.4), Vector2(3.2, 31.4),
			Vector2(1.7, 31.4), Vector2(0.01, 31.4)]
	for i in button.size():
		var r: Vector2 = button[i]
		for j in 24:
			var angle := TAU * j / 24.0
			var shade := 0.42 if i in [2, 3] else 0.145
			if i in [5, 6] and j % 6 == 0:
				shade = 0.025
			_vertex(surface, Vector3(cos(angle) * r.x, r.y, 30.0 + sin(angle) * r.x), shade)
	_strip(surface, rings.size() * 64, button.size(), 24)
	surface.generate_normals()
	return Cuff.build(surface)
