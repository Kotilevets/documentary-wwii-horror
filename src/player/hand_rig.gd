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
const SIDES := 32
static var _shared_skin: ArrayMesh
static var _shared_wool: ArrayMesh

var wrist: Skeleton3D
var sleeve: MeshInstance3D
var skin: MeshInstance3D
var _player: Player
var _dry: Material
var _wet: ShaderMaterial
var _shape := Vector4.ZERO
var _space := Transform3D.IDENTITY
var _pads := PackedVector4Array()
var _receivers: Array[MeshInstance3D] = []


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
		_send_contact()


## Capsule ends in posed wrist space. Capture AFTER all overrides, including
## scenes which set the bone quaternions directly instead of using pose().
func _sample_pads() -> void:
	_pads.resize(15)
	for d in 5:
		var bone := 2+3*d
		var a := wrist.get_bone_global_pose(bone).origin*1000.
		var b := wrist.get_bone_global_pose(bone+1)
		var end: Vector3 = b.origin*1000.-b.basis.z*(LENGTH[d].z*.69)-b.basis.y*.91
		var mid := b.origin*1000.
		var r: float = WIDTH[d]
		_pads[d*3] = Vector4(a.x,a.y,a.z,r*.94)
		_pads[d*3+1] = Vector4(mid.x,mid.y,mid.z,r*.80)
		_pads[d*3+2] = Vector4(end.x,end.y,end.z,r*.73)
	skin.material_override.set_shader_parameter(&"pads88",_pads)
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


func _send_contact() -> void:
	skin.material_override.set_shader_parameter(&"contact88",_shape)
	if _shape.w>0.:
		skin.material_override.set_shader_parameter(&"frame88",_space)


## Zero axes describe a plane (normal Y) or an elliptical shaft (axis X).
## All inputs are in wrist space in metres. Mirroring and camera scaling
## belong to the parent transform, outside the local distance calculation.
func touch_surface(point: Vector3, normal: Vector3, amount: float, two_sided := false) -> void:
	var y := normal.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z)<.95 else Vector3.RIGHT).normalized()
	touch_oval(point,Vector3.DOWN*.0003 if two_sided else Vector3.ZERO,amount,Basis(x,y,x.cross(y)))


func touch_axis(point: Vector3, axis: Vector3, radius: float, amount: float) -> void:
	var x := axis.normalized()
	var z := x.cross(Vector3.UP if absf(x.y)<.95 else Vector3.BACK).normalized()
	touch_oval(point,Vector3(.0,radius,radius),amount,Basis(x,z.cross(x),z))


func touch_oval(center: Vector3, radii: Vector3, amount: float, axes := Basis.IDENTITY) -> void:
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
	sleeve.basis = Basis.looking_at(wrist.position - elbow, Vector3.UP)


func bandage() -> MeshInstance3D:
	var rings := [
		Vector3(-58, 34, 30), Vector3(-58, 45, 43), Vector3(-55, 45, 43),
		Vector3(-48, 40, 37), Vector3(-48, 42, 39), Vector3(-44, 41, 38),
		Vector3(-35, 38, 35), Vector3(-35, 40, 37), Vector3(-31, 39, 36),
		Vector3(-23, 37, 34), Vector3(-23, 39, 36), Vector3(-18, 38, 35),
		Vector3(-13, 36, 34), Vector3(-13, 30, 26)
	]
	var surface := _surface(0.94)
	for i in rings.size():
		var r: Vector3 = rings[i]
		for j in 28:
			var theta := TAU * j / 28.0
			var z := -r.x + sin(theta + float(i) * 0.4) * 2.4
			_vertex(surface, Vector3(r.y * cos(theta), r.z * sin(theta), z), 0.55 if i % 3 == 0 else 0.76)
	_strip(surface, 0, rings.size(), 28)
	surface.generate_normals()
	return _part(sleeve, surface.commit())


## MCP, PIP and DIP joints curl in sequence. The little finger rotates
## into the palm. The thumb opposes the other fingers across the palm.
func pose(curl: Vector4, thumb: float, spread: float) -> void:
	if _shape.w>0.:
		_shape.w = .0
		_send_contact()
	if is_instance_valid(_player):
		set_wetness(_player.sleeve_wetness)
	for digit in 4:
		var f := clampf(curl[digit], 0.0, 1.0)
		var joint := 1 + 3 * digit
		var fan := (1.5 - digit) * (5.0 * spread * (1.0 - f) - 1.7 * f)
		_rotate(joint, -2.0 - 57.0 * f, fan, -digit * 4.0 * f)
		_rotate(joint + 1, -4.0 - 82.0 * smoothstep(0.02, 1.0, f), 0.0, 0.0)
		_rotate(joint + 2, -3.0 - 48.0 * smoothstep(0.11, 1.0, f), 0.0, 0.0)
	_rotate(13, -7.0 - 38.0 * thumb, 54.0 - 27.0 * thumb, 53.0 + 19.0 * thumb)
	_rotate(14, -17.0 - 34.0 * thumb, -12.0 - 17.0 * thumb, 0.0)
	_rotate(15, -7.0 - 28.0 * thumb, 0.0, 0.0)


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
		var previous := -.23
		for i in 3:
			var segment: float = LENGTH[digit][i]*.001
			var dx := .0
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
			var follow := smoothstep(.032*digit+.049*i,1.,reach)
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
		Vector3(51, 35, 15), Vector3(57, 34, 14), Vector3(62, 33, 14),
		Vector3(66, 32, 13), Vector3(69, 31, 12), Vector3(73, 29, 10),
		Vector3(76, 24, 7), Vector3(78, 13, 4), Vector3(79, 0.1, 0.1)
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
	for r: Vector3 in palm:
		for j in 56:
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
				# Dorsal venous arch, blending out near the base of each finger.
				var path := x-.176*r.x-2.18*sin(.117*r.x+1.)+6.
				y += .39*exp(-path*path/3.3)*smoothstep(4.,15.,r.x)*(1.-smoothstep(44.,61.,r.x))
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
			_vertex(surface, Vector3(x, y, z), value)
	_strip(surface, 0, palm.size(), 56)
	_close(surface,(palm.size()-1)*56,56)
	var first := palm.size() * 56
	for digit in 5:
		first = _finger(surface, first, digit)
	surface.generate_normals()
	return surface.commit()


static func _close(surface: SurfaceTool, first: int, n: int) -> void:
	for i in range(1,n-1):
		surface.add_index(first)
		surface.add_index(first+i)
		surface.add_index(first+i+1)


## One continuous tube per finger, blended across each hinge rather than
## separate solid phalanges. Ring spacing is tight at the creases and nail.
func _finger(surface: SurfaceTool, first: int, digit: int) -> int:
	var base: Vector3 = BASE[digit]
	var lengths: Vector3 = LENGTH[digit]
	var width: float = WIDTH[digit]
	var id := 1 + 3 * digit
	var mid := lengths.x
	var distal := mid + lengths.y
	var tip := lengths.z
	var rings := [
		Vector2(-10, 0.05), Vector2(-7, 0.9), Vector2(-3, 1.07), Vector2(1, 1.09),
		Vector2(5, 1.02), Vector2(11, 0.94), Vector2(mid - 8, 0.88),
		Vector2(mid - 4, 0.935), Vector2(mid - 2, 0.981), Vector2(mid, 1.01),
		Vector2(mid + 2, 0.988), Vector2(mid + 4, 0.952), Vector2(mid + 7, 0.839),
		Vector2(distal - 5, 0.79), Vector2(distal - 2, 0.83), Vector2(distal, 0.81),
		Vector2(distal + 2, 0.85), Vector2(distal + tip * 0.22, 0.84),
		Vector2(distal + tip * 0.32, 0.856), Vector2(distal + tip * 0.49, 0.852),
		Vector2(distal + tip * 0.65, 0.815), Vector2(distal + tip * 0.76, 0.76),
		Vector2(distal + tip * 0.83, 0.7), Vector2(distal + tip * 0.884, 0.64),
		Vector2(distal + tip * 0.919, 0.56), Vector2(distal + tip * 0.959, 0.44),
		Vector2(distal + tip * 0.99, 0.25), Vector2(distal + tip, 0.06)
	]
	for r: Vector2 in rings:
		var d := r.x
		if d < mid * 0.5:
			_weights(surface, 0, id, smoothstep(-8, 8, d))
		elif d < (mid + distal) * 0.5:
			_weights(surface, id, id + 1, smoothstep(mid - 6, mid + 6, d))
		else:
			_weights(surface, id + 1, id + 2, smoothstep(distal - 5, distal + 5, d))
		for j in SIDES:
			var angle := TAU * j / SIDES
			var x := cos(angle) * width * r.y
			var y := sin(angle) * width * r.y
			var value := 0.56 + 0.04 * sin(angle)
			# The flexion line lies on the palm side. The extensor tendon
			# and the lateral ridges remain full across the same joint.
			var joint := minf(absf(d - mid), absf(d - distal))
			var fold := exp(-pow(joint / 1.35, 2.0))
			var palm := maxf(-sin(angle), 0.0)
			y += 0.46 * fold * palm
			# Volar pads and broad dorsal hinge. Smooth the loss of volume
			# caused by linear skinning when neighbouring bones turn apart.
			y -= .64*palm*exp(-pow((d-mid*.48)/10.,2.))
			y += .76*maxf(sin(angle),.0)*exp(-pow(joint/3.5,2.))
			value -= (0.036 + 0.12 * palm) * fold
			value += 0.029 * maxf(sin(angle), 0.0) * exp(-pow(x / 2.8, 2.0))
			if d >= distal + 2:
				var u := (d - distal) / tip
				y -= 1.65 * u
				# Compress the pulp below the nail, raise the plate and roll
				# its distal edge into the soft tip without a detached shell.
				var a := (u-.527+.015*x/width)/.375
				var b := x/(width*(.595+.037*u))
				var edge := 1.-pow(absf(a),4.)-pow(absf(b),3.)
				if y > 0. and edge>-.64:
					var plate := width*(.816-.249*u*u)-x*x/(2.27*width)
					y = lerpf(y,plate+.16,smoothstep(-.64,.15,edge))
					value += .025
			surface.set_uv(Vector2(x,d))
			surface.set_uv2(Vector2(sin(angle),float(digit+1)))
			_vertex(surface, base + Vector3(x, y, -d), value)
	_strip(surface, first, rings.size(), SIDES)
	_close(surface,first+(rings.size()-1)*SIDES,SIDES)
	return first + rings.size() * SIDES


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
	return surface.commit()
