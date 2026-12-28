extends RefCounted
## Local grip frames. Each target has a different palm cross-section and
## five centre lines from the knuckles to the pads. Measurements in mm,
## converted once on creation. A second pose contains relaxed tendons.
const SKIN := preload("res://src/rendering/shaders/cast_hand87.gdshader")
const Maps91 := preload("res://src/rendering/hand_maps91.gd")
const Portrait91 := preload("res://src/rendering/portrait.gd")
const HAND := &"Hand87"
const Props := preload("res://src/rendering/study_props.gd")
enum Support { AIR, CLOTH, BOWL, LINEN, PHONE, ROD, PAPER, PENCIL, MAP, CRUST }
var _support := Support.AIR
var _pads: Array[Pad] = []
var _decals: Array[Decal] = []
var _bearing := Vector2.ZERO


# The tip and proxy are in the same frame as the moving object. The
# closest point of a round handle depends on which side of it we touch.
class Pad:
	var center: Vector3
	var normal: Vector3
	var axis := Vector3.ZERO
	var radius := .0
	var weight := .0

	func cylinder(line: Vector3, direction: Vector3, diameter: float, tip: Vector3) -> void:
		axis = direction.normalized()
		radius = diameter*.5
		normal = (tip-line).slide(axis).normalized()
		center = tip.slide(normal)+normal*(line.dot(normal)+radius)

	func distance(p: Vector3) -> float:
		if radius>0.:
			return (p-center+radius*normal).slide(axis).length()-radius
		return (p-center).dot(normal)


var base := Vector3.ZERO
var back := Vector3.UP
var width := 1.
var fingers := []
var mesh: MeshInstance3D
var tips := PackedVector3Array()
var free_tips := PackedVector3Array()
var release := .0
# Effective opening of each digit, including the independent thumb.
var openings93 := PackedFloat32Array([0.,0.,0.,0.,0.])
var loads93 := PackedFloat32Array([1.,1.,1.,1.,1.])
var _knuckles := Vector3.ZERO
var _n := 0
var _s: SurfaceTool
var _fine := true
var _cast91 := Portrait91.Cast.NEIGHBOUR
var _curves107 := PackedVector4Array()
var _origin107 := Vector3.ZERO
const Motion108 := preload("res://src/rendering/cast_support108.gd")
const Touch := preload("res://src/rendering/cast_touch109.gd")
var contact108 := Motion108.new()


func digit(a: Vector3, b: Vector3, c: Vector3, d: Vector3, radius: float, nail: Vector3,
		relax := Vector3.ZERO) -> void:
	fingers.append([a*.001,b*.001,c*.001,d*.001,radius*.001,nail.normalized(),relax*.001])
	tips.append(d*.001)
	free_tips.append((d+relax)*.001)


# Index-to-little-finger axis in the moving grip frame.
func width105() -> Vector3:
	if fingers.size()<4 or (is_instance_valid(mesh) and (not mesh.visible or (mesh.is_inside_tree() and not mesh.is_visible_in_tree()))):
		return Vector3.ZERO
	var index: Vector3 = fingers[0][0]
	return index.direction_to(fingers[3][0])


func place(parent: Node3D, skin: Color, fine := true) -> void:
	_fine = fine
	_curves107.resize(5)
	for i in fingers.size():
		_pads.append(_contact(i))
	var body := ArrayMesh.new()
	var rest := _surface(0.)
	var shapes: Array[Array] = []
	# One channel for the four fingers, one for the opposed thumb.
	# Two independent relative targets keep the nail orientation intact.
	for part in [1,2]:
		body.add_blend_shape("Uncurl" if part==1 else "Thumb")
		var pose := _surface(float(part))
		for k in pose.size():
			if k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
				var delta: PackedVector3Array = pose[k]
				var ref: PackedVector3Array = rest[k]
				for j in ref.size():
					delta[j] -= ref[j]
				pose[k] = delta
			else:
				pose[k] = null
		shapes.append(pose)
	body.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	# Store exact per-vertex deltas for a small timing correction on each
	# digit. RGBA16F keeps both extra attributes to 16 bytes per vertex.
	var disp := PackedByteArray()
	var turn := PackedByteArray()
	var chart: PackedVector2Array = rest[Mesh.ARRAY_TEX_UV2]
	disp.resize(chart.size()*8)
	turn.resize(chart.size()*8)
	for i in chart.size():
		if chart[i].y<.5:
			continue
		var part := 1 if chart[i].y>4.5 else 0
		var v: Vector3 = shapes[part][Mesh.ARRAY_VERTEX][i]*1000.
		var n: Vector3 = shapes[part][Mesh.ARRAY_NORMAL][i]
		for k in 3:
			disp.encode_half(8*i+2*k,v[k])
			turn.encode_half(8*i+2*k,n[k])
	rest[Mesh.ARRAY_CUSTOM1] = disp
	rest[Mesh.ARRAY_CUSTOM2] = turn
	var format := Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	format |= Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	format |= Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rest,shapes,{},format)
	var mat := ShaderMaterial.new()
	mat.shader = SKIN
	mat.set_shader_parameter(&"bends107",_curves107)
	Maps91.bind(mat)
	_support105(mat)
	mat.set_shader_parameter(&"hand_seed91",float(_cast91))
	mat.set_shader_parameter(&"hand_age91", Portrait91.AGE87[_cast91])
	mat.set_shader_parameter("tint",Vector3(skin.r,skin.g,skin.b))
	mesh = MeshInstance3D.new()
	mesh.name = HAND
	mesh.mesh = body
	mesh.material_override = mat
	parent.add_child(mesh)
	_mount_shadows()
	spread(.0)


# Override the sheet pose at handover. The receiving wrist moves the page
# while the messenger releases the thumb and then the other four digits.
func paper105(page: Transform3D) -> void:
	var mat := mesh.material_override as ShaderMaterial
	mat.set_shader_parameter(&"sheet105",page.affine_inverse())


# The share is already on the desk when the commander reaches for it.
# Reset on seeks so the earlier empty-table pose can be revisited.
func crust107(hand: Transform3D, slice: Transform3D, accepted: bool) -> void:
	var mat := mesh.material_override as ShaderMaterial
	mat.set_shader_parameter(&"contact_kind105",9 if accepted else 0)
	if accepted:
		mat.set_shader_parameter(&"driver107",slice.affine_inverse()*hand)


# Moving cloth collision volumes in hand space. Keep the metacarpal
# opening clear at the wrist and stop the moving sleeve behind it.
func clear107(hand: Transform3D, chest: Transform3D, elbow: Vector3,
		wrist: Vector3, radius: float, parcel: Variant = null) -> void:
	var local := hand.affine_inverse()
	var tilt := wrist.direction_to(elbow)
	var upper := local*elbow
	var lower := local*(wrist+tilt*minf(.046,.22*elbow.distance_to(wrist)))
	var collar := local*(chest*Vector3(.0,.323,.012))
	var waist := local*(chest*Vector3(.0,.019,.008))
	var mat := mesh.material_override as ShaderMaterial
	mat.set_shader_parameter(&"hem107",Vector4(upper.x,upper.y,upper.z,radius))
	mat.set_shader_parameter(&"cuff107",Vector4(lower.x,lower.y,lower.z,radius*.73))
	mat.set_shader_parameter(&"torso107",Vector4(collar.x,collar.y,collar.z,.153))
	mat.set_shader_parameter(&"hip107",Vector4(waist.x,waist.y,waist.z,.139))
	if _support==Support.CLOTH and parcel is Transform3D:
		mat.set_shader_parameter(&"driver107",parcel.affine_inverse()*hand)


func _support105(mat: ShaderMaterial) -> void:
	match _support:
		Support.ROD:
			# The two sections straddling zero match the actual rod mesh.
			var u := 1./35.
			mat.set_shader_parameter(&"contact_kind105",1)
			mat.set_shader_parameter(&"start105",Vector4(.031,-.038,.219,.01225))
			mat.set_shader_parameter(&"join105",Vector4(0.,0.,0.,.012))
			mat.set_shader_parameter(&"end105",Vector4(-.974*u,.91*u-.534*u*u,-3.66*u,lerpf(.012,.0031,u)))
		Support.PENCIL:
			var a := Vector3(-.365,.839,-.404)
			mat.set_shader_parameter(&"contact_kind105",2)
			mat.set_shader_parameter(&"start105",Vector4(a.x*.004,a.y*.004,a.z*.004,.00145))
			mat.set_shader_parameter(&"join105",Vector4(a.x*.018,a.y*.018,a.z*.018,.0048))
			mat.set_shader_parameter(&"end105",Vector4(a.x*.176,a.y*.176,a.z*.176,.0048))
		Support.PAPER:
			mat.set_shader_parameter(&"contact_kind105",3)
			mat.set_shader_parameter(&"sheet105",Transform3D(Basis.IDENTITY,Vector3(-.141,-.018,-.079)))
		Support.MAP:
			mat.set_shader_parameter(&"contact_kind105",4)
		Support.CLOTH,Support.BOWL,Support.LINEN,Support.PHONE:
			var kind := 5 if _support==Support.CLOTH else 6 if _support==Support.BOWL else 7 if _support==Support.LINEN else 8
			mat.set_shader_parameter(&"contact_kind105",kind)
			mat.set_shader_parameter(&"driver107",Transform3D(Basis.IDENTITY,_origin107))


func _contact(i: int) -> Pad:
	var pad := Pad.new()
	var row: Array = fingers[i]
	var r: float = row[4]
	var tip := tips[i]
	var tangent: Vector3 = row[2].direction_to(tip)
	pad.normal = row[5].slide(tangent).normalized()
	pad.center = tip-pad.normal*r*.771
	match _support:
		Support.CLOTH:
			pad.weight = .93 if i==4 else .84-.048*i
			if i==4:
				# The authored thumb marker follows the knot itself.
				# Seat the soft face on the upper fold above that knot.
				pad.normal = Vector3.UP
				pad.center = tip.lerp(row[2],.32)
				pad.center.y = .099-_origin107.y
		Support.BOWL:
			pad.weight = .94 if i==4 else .82
			if i==4:
				pad.normal = Vector3.UP
				pad.center = tip.lerp(row[2],.59)
				pad.center.y = .081-.023
		Support.LINEN:
			pad.weight = .46
		Support.ROD:
			var dir := Vector3(.266,-.244,1.) if tip.z<0. else Vector3(.142,-.174,1.)
			pad.cylinder(Vector3.ZERO,dir,.0242,tip)
			pad.weight = .92
		Support.PHONE:
			var y := tip.y-.019
			var p := Vector3(.023-4.089*(y+.003)*(y+.003),y,0.)-Vector3(.064,-.019,.078)
			pad.cylinder(p,Vector3(-8.178*(y+.003),1.,0.),.035,tip)
			pad.weight = .76
		Support.PAPER:
			pad.normal = Vector3.BACK if i==4 else Vector3.FORWARD
			pad.center.z = .079+pad.normal.z*.00034
			pad.weight = .42 if i==4 else .39-.07*i
		Support.PENCIL:
			if i in [0,1,4]:
				pad.cylinder(Vector3.ZERO,Vector3(-.365,.839,-.404),.0096,tip)
				pad.weight = .81 if i==4 else .95
		Support.MAP, Support.CRUST:
			pad.normal = Vector3.UP
			pad.center.y = .0 if _support==Support.MAP else -.046+float(i==1)*.0016
			pad.weight = .87 if _support==Support.MAP else .56
	return pad


func _mount_shadows() -> void:
	if not _fine or _support==Support.AIR:
		return
	for i in _pads.size():
		var pad := _pads[i]
		if pad.weight==0.:
			_decals.append(null)
			continue
		var r: float = fingers[i][4]
		var z: Vector3 = (tips[i]-fingers[i][2]).slide(pad.normal).normalized()
		if z.is_zero_approx():
			z = Vector3.FORWARD.slide(pad.normal).normalized()
		var shadow := Props.contact(mesh,"Pad%d"%i,pad.center,Vector2(3.21,4.14)*r)
		if shadow:
			shadow.basis = Basis(pad.normal.cross(z),pad.normal,z)
			shadow.size.y = .016
			shadow.distance_fade_begin = 1.5
			shadow.distance_fade_length = 1.1
		_decals.append(shadow)


# Index leads the release. Small digits follow without changing either
# endpoint. The two polynomial factors have zero derivative at the ends,
# preserving the authored stops even for reverse playback and seeks.
static func phase93(digit_id: int, amount: float) -> float:
	var u := clampf(amount,.0,1.)
	var offset: float = [.077,.021,-.044,-.086,.0][digit_id]
	var bell := 4.*u*(1.-u)
	return u+offset*bell*bell


func spread(four: float, thumb := -1.) -> void:
	release = clampf(four,.0,1.)
	var opposed := release if thumb<0. else clampf(thumb,0.,1.)
	mesh.set_blend_shape_value(0,release)
	mesh.set_blend_shape_value(1,opposed)
	# Large movements break contact in the first few mm. Short changes
	# in a sustained grip (the rod, pencil or bowl) only soften it.
	var stop := .32 if _support in [Support.PAPER,Support.CLOTH,Support.MAP,Support.CRUST] else .92
	_bearing = Vector2(1.-smoothstep(.0,stop,release),1.-smoothstep(.0,stop,opposed))
	var mat := mesh.material_override as ShaderMaterial
	mat.set_shader_parameter("pressure88",Vector4(_bearing.x,_bearing.y,release,opposed))
	for digit_id in 5:
		var amount := opposed if digit_id==4 else release
		openings93[digit_id] = phase93(digit_id,amount)
		loads93[digit_id] = 1.-smoothstep(.0,stop,openings93[digit_id])
	mat.set_shader_parameter(&"rays108",contact108.sample(openings93))
	mat.set_shader_parameter(&"timing93",Vector4(openings93[0],openings93[1],openings93[2],openings93[3]))
	mat.set_shader_parameter(&"loads93",Vector4(loads93[0],loads93[1],loads93[2],loads93[3]))
	# The outer metacarpals contribute most to cupping. A page is
	# pinched between digits and carries little weight on the palm.
	var flex := .19*loads93[0]+.21*loads93[1]+.29*loads93[2]+.31*loads93[3]
	var drive := Vector3(.35*(1.-opposed)+.65*_bearing.y,.38*(1.-release)+.62*flex,_bearing.x)
	match _support:
		Support.AIR: drive*=Vector3(.24,.27,.0)
		Support.MAP,Support.PAPER: drive*=Vector3(.42,.28,.08)
		Support.PENCIL,Support.CLOTH: drive*=Vector3(.81,.57,.34)
	mat.set_shader_parameter(&"grip106",drive)
	for i in _decals.size():
		var mark := _decals[i]
		if mark:
			var load_at_pad := loads93[i]
			mark.albedo_mix = sqrt(load_at_pad)*(.47+.32*_pads[i].weight)
			mark.visible = load_at_pad>.005


func _surface(part: float) -> Array:
	_s = SurfaceTool.new()
	_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	_s.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_HALF)
	_n = 0
	_palm(int(part))
	for i in fingers.size():
		var loose := part==2. if i==4 else part==1.
		_tube(fingers[i],loose,i)
	_s.generate_normals()
	var data := _s.commit_to_arrays()
	_s = null
	contact108.join_skin(data,part==.0)
	return data


func _ring(n: int) -> void:
	for i in n:
		var a := _n-n+i
		var b := _n-n+(i+1)%n
		for k: int in [a,a+n,b,b,a+n,b+n]:
			_s.add_index(k)


func _cap(n: int, begin: int) -> void:
	var tip := _n-n
	for i in range(1,n-1):
		for k: int in [begin,begin+i,begin+i+1,tip,tip+i+1,tip+i]:
			_s.add_index(k)


# The palm widens from the sleeve to four metacarpal heads. The ridge
# on the back of each follows its own knuckle. Pad the opposing thumb.
func _palm(part: int) -> void:
	var begin := _n
	var end: Vector3 = (fingers[0][0]+fingers[1][0]+fingers[2][0]+fingers[3][0])*.25
	_knuckles = end
	var ray := base.direction_to(end)
	var normal := back.slide(ray).normalized()
	var side := ray.cross(normal).normalized()
	var outer: Vector3 = fingers[0][0]-fingers[3][0]
	var half := clampf(absf(outer.dot(side))*.5+.010,.035,.049)
	var radial := signf(side.dot(outer))
	var n := 52 if _fine else 30
	var rows := 19 if _fine else 12
	# Measure the shafts in the actual palm plane. A pointing index has
	# less dorsal prominence than the three fingers tucked under it.
	var heads := PackedVector3Array()
	for k in 4:
		var a: Vector3 = fingers[k][0]
		var b: Vector3 = fingers[k][1]
		if part==1: b+=fingers[k][6]*.2
		var bend := maxf(.0,-a.direction_to(b).dot(normal))
		bend = clampf(.13+.64*bend+.29*float(part!=1)*_pads[k].weight,.0,1.)
		heads.append(Vector3((a-end).dot(side),(a-end).dot(ray),bend))
	var opposition := .0 if part==2 else .48+.52*_pads[4].weight
	var breadth := base.distance_to(end)
	for j in rows+1:
		var u := float(j)/rows
		var v := lerpf(-.312,1.147,u)
		var arc := sin(u*PI)
		var late := smoothstep(.878,1.,u)
		var taper := smoothstep(.0,.21,u)
		var w := lerpf(.031*width,half,smoothstep(.19,.77,u))+.002*arc
		var h := width*(.022+.004*arc-.009*smoothstep(.43,1.,u))
		var p := base.lerp(end,v)+normal*(.002*arc)
		for i in n:
			var a := TAU*i/n
			var x := sin(a)
			var z := cos(a)
			var edge := x*radial
			var thumb := smoothstep(-.4,.74,edge)*arc
			var tendon := cos((edge+.23)*PI*3.93)*z*smoothstep(.1,.85,u)
			var pad := .0035*thumb-.0016*arc
			var ridge := .00123*tendon+.001*arc*(1.-edge*edge)
			var y := (z*h+(pad if z<0. else ridge)*z*z*signf(z))*(1.-late*.76)
			var span := (1.-.159*late)*(.31+.69*taper)
			y *= .26+.74*taper
			var curve := (.004*edge-.006*edge*edge)*v
			_s.set_uv(Vector2(edge,z))
			_s.set_uv2(Vector2(u,-1.))
			# Thumb opposition thickens the thenar eminence, closing
			# the fingers draws the opposite side up under the knuckles.
			var cup := maxf(-z,.0)*arc*arc
			var fan := 1.-smoothstep(.0,.54,absf(edge-.52))
			var ball := cup*fan*(1.-smoothstep(.54,.91,u))
			var heel := cup*(1.-fan)*smoothstep(.29,.72,u)
			var squeeze := ball*(.42+.58*float(_support!=Support.AIR))*smoothstep(.17,.37,u)
			var high := (.00183*squeeze if part!=2 else .0)
			high += .00119*heel if part!=1 else .0
			_s.set_color(Color(.0,.32*cup,.38*ball,fan))
			var valley := cup*(.27+.54*heel)
			_s.set_custom(0,Color(.0,.0,.0,valley))
			var q := p+side*(x*w*span)+normal*(y-high)+ray*curve
			# The contracted thenar pad moves obliquely toward the
			# hollow of the palm. Keep its curved boundary recessed.
			var border := edge-.20-3.8*(u-.56)*(u-.56)+.08*opposition
			var stem := smoothstep(.18,.46,u)*(1.-smoothstep(.59,.87,u))
			var belly := stem*exp(-pow((border-.37)/.37,2.))*smoothstep(.0,.63,-z)
			var crease := stem*exp(-pow(border/.115,2.))*maxf(.0,-z)
			q-=normal*((.0016+.0028*opposition)*belly-(.00056+.00042*opposition)*crease)
			q+=(ray*.0021-side*radial*.0026)*belly*opposition
			# Roll the metacarpal heads under the extensor sheet.
			# Soften the intervening hollows as the hand opens.
			if z>.0 and u>.48:
				var crown := .0
				for head in heads:
					var d := (x*w*span-head.x)/.0095
					var along := ((v-1.)*breadth+curve-head.y+.004+.004*head.z)/.014
					crown+=exp(-d*d-along*along)*(.00083+.0035*head.z)
				q+=normal*(crown*smoothstep(.03,.61,z)*smoothstep(.48,.65,u)*(1.-late))
			_s.add_vertex(q)
		if j>0: _ring(n)
		_n += n
	_cap(n,begin)


# Resolve the nearest point of each adjacent digit once per ring.
# XY stores the direction in ring coordinates, Z the width of the
# occluding solid angle. A pointing index leaves the other fingers.
func _neighbour(index: int, p: Vector3, r: float, frame: Basis) -> Vector3:
	if index<0 or index>=4:
		return Vector3.ZERO
	var other: Array = fingers[index]
	var nearest := Vector3.ZERO
	var best := .053*.053
	for k in 3:
		var q := Geometry3D.get_closest_point_to_segment(p,other[k],other[k+1])-p
		if q.length_squared()<best:
			nearest = q
			best = q.length_squared()
	if nearest.is_zero_approx():
		return Vector3.ZERO
	var distance := sqrt(best)
	var gap: float = distance-r-other[4]
	var n := nearest/distance
	return Vector3(n.dot(frame.x),n.dot(frame.z),1.-smoothstep(.0,.018,gap))


# Parameter t stays in the material's phalange chart. The transport
# frame follows a circular fillet with two exact tangent points. Sharing
# at most 47.5% of the middle phalanx keeps neighbouring arcs apart.
class Bend92:
	var corner: Vector3
	var incoming: Vector3
	var outgoing: Vector3
	var normal: Vector3
	var origin: Vector3
	var reach_in: float
	var reach_out: float
	var sweep: float
	var trim: float
	var radius: float

	func _init(a: Vector3, b: Vector3, c: Vector3, width: float, first: bool) -> void:
		corner = b
		reach_in = a.distance_to(b)
		reach_out = b.distance_to(c)
		incoming = a.direction_to(b)
		outgoing = b.direction_to(c)
		sweep = incoming.angle_to(outgoing)
		if sweep<.004 or sweep>PI-.004:
			return
		normal = incoming.cross(outgoing).normalized()
		var tangent := tan(sweep*.5)
		var short := minf(reach_in*(1.72 if first else 1.),reach_out*(1. if first else 1.72))
		trim = clampf(width*tangent*1.35,short*.28,short*.475)
		radius = trim/tangent
		origin = b-incoming*trim+normal.cross(incoming)*radius

	func tangent_at(t: float) -> Vector3:
		if trim==.0:
			return incoming if t<.0 else outgoing
		var distance := t*(reach_in if t<.0 else reach_out)
		return incoming.rotated(normal,sweep*clampf(.5+.5*distance/trim,.0,1.))

	func point(t: float) -> Vector3:
		var s := t*(reach_in if t<.0 else reach_out)
		if trim==.0 or absf(s)>=trim:
			return corner+s*(incoming if t<.0 else outgoing)
		var u := .5+.5*s/trim
		var axis := incoming.rotated(normal,sweep*u)
		return origin-normal.cross(axis)*radius

	# A bent tube would reverse its winding inside a tight hinge. Ease
	# that part of the fold inwards while keeping the outer knuckle full.
	func cushion(at: Vector3, t: float, width: float) -> Vector3:
		if trim==.0 or radius>=1.24*width:
			return Vector3.ZERO
		var s := t*(reach_in if t<.0 else reach_out)
		var amount := 1.-smoothstep(trim*.70,trim+width*.67,absf(s))
		return at.direction_to(origin)*amount


# Extra rows either side of both joint creases, the cuticle and the
# free edge. Rest, four-finger release and opposing thumb use the same
# samples so no material coordinates change as the hand opens.
const RAIL92 := [
	.0,.13,.26,.4,.55,.69,.79,.87,.925,.966,
	1.,1.034,1.072,1.135,1.224,1.33,1.46,1.61,1.735,1.83,1.913,1.96,
	2.,2.04,2.087,2.156,2.24,2.314,2.363,2.397,2.431,2.484,2.55,2.64,2.74,2.84,2.93,2.976
]
const FAST92 := [
	.0,.24,.46,.66,.82,.931,1.,1.063,1.18,1.36,1.57,1.785,1.923,
	2.,2.084,2.21,2.352,2.411,2.53,2.71,2.89
]


# The angle bisectors are transported from the nail back to the base,
# keeping a continuous back and a fleshy pad even on a tight grip.
func _tube(row: Array, loose: bool, digit_id: int) -> void:
	var pad := _pads[digit_id]
	var a: Vector3 = row[0]
	var b: Vector3 = row[1]
	var c: Vector3 = row[2]
	var d: Vector3 = row[3]
	var r: float = row[4]
	var opening: Vector3 = row[6] if loose else Vector3.ZERO
	if _support==Support.CLOTH and digit_id==4:
		# Lift the entire phalanx off the binding first. A per-vertex
		# projection alone would crush the thumb up to its centre line.
		var lift := pad.center.y+r*.692-d.y
		b.y += lift*(.67 if loose else .89)
		c.y += lift*(.45 if loose else 1.)
		if not loose: d.y += lift
	# Free digits curl around the palm, opposed digits turn away from
	# the object. Preserve both authored endpoints and metacarpal roots.
	var prox: float = [.225,.201,.19,.172,.31][digit_id]
	var middle: float = [.614,.581,.566,.54,.694][digit_id]
	b += opening*prox
	c += opening*middle
	d += opening
	var rail := PackedVector3Array()
	var along := PackedFloat32Array()
	# The cut end of each finger remains inside the palm in either pose.
	var socket := a.lerp(base.lerp(_knuckles,.62),.56)
	if digit_id==4:
		socket = base.lerp(_knuckles,.38)
	for k in 4:
		rail.append(socket.lerp(a,float(k)*.25))
		along.append(-.76+.19*k)
	# Tight prop poses can put consecutive joints almost on top of
	# one another. Keep the two authored contacts fixed and redistribute
	# only the interior span until it can carry a rounded volar fold.
	var pip := Bend92.new(a,b,c,r,true)
	var dip := Bend92.new(b,c,d,r,false)
	for step in 9:
		var bent_p := pip.trim>.0 and pip.radius<.94*r
		var bent_d := dip.trim>.0 and dip.radius<.87*r
		if not bent_p and not bent_d:
			break
		b = b.lerp(a.lerp(d,.42),.19 if bent_p else .04)
		c = c.lerp(a.lerp(d,.73),.19 if bent_d else .04)
		pip = Bend92.new(a,b,c,r,true)
		dip = Bend92.new(b,c,d,r,false)
	# Record both transported rotations for the material. The independent
	# thumb pose leaves the pose of the other four fingers intact.
	var bends := _curves107[digit_id]
	var hinge_angles := Vector2(smoothstep(.04,1.66,pip.sweep),smoothstep(.04,1.36,dip.sweep))
	if loose:
		bends.z = hinge_angles.x
		bends.w = hinge_angles.y
	else:
		bends.x = hinge_angles.x
		bends.y = hinge_angles.y
	_curves107[digit_id] = bends
	for t: float in (RAIL92 if _fine else FAST92):
		# The reconstructed joint point can drift by a few nanometres
		# between the morphs. Keep every socket bit-identical.
		rail.append(a if t==.0 else (pip.point(t-1.) if t<1.5 else dip.point(t-2.)))
		along.append(t)
	var ray := c.direction_to(d)
	var steps := 9 if _fine else 6
	for j in steps+1:
		var u := float(j)/steps
		rail.append(d+ray*(r*.76*sin(PI*.5*u)))
		along.append(3.+.36*u)
	contact108.record(digit_id,loose,rail,along,r)
	var up: Vector3 = row[5].slide(ray).normalized()
	if up.length_squared()<.2:
		up = ray.cross(Vector3.UP if absf(ray.y)<.8 else Vector3.RIGHT).normalized()
	var axes: Array[Basis] = []
	for j in range(rail.size()-1,-1,-1):
		var next := rail[maxi(0,j-1)].direction_to(rail[mini(rail.size()-1,j+1)])
		if along[j]>=0.:
			next = pip.tangent_at(along[j]-1.) if along[j]<1.5 else dip.tangent_at(along[j]-2.)
		up = Basis(Quaternion(ray,next))*up
		ray = next
		axes.push_front(Basis(ray.cross(up),ray,up))
	var n := 32 if _fine else 20
	var begin := _n
	for j in rail.size():
		var t := along[j]
		var axis := axes[j]
		var first := t<1.5
		var hinge := t-1. if first else t-2.
		var bend := pip if first else dip
		var inside := bend.cushion(rail[j],hinge,r)
		var bump := 1.-smoothstep(.0,.244,absf(hinge))
		var flexion := hinge_angles.x if first else hinge_angles.y
		var flare := (1.-smoothstep(.036,.278,absf(hinge)))*(.57+.43*flexion)
		var crest := (1.-smoothstep(.0,.225,absf(hinge+.046)))*flexion
		var webbing := 1.-smoothstep(.0,.234,absf(t))
		var size := r*(1.008-.084*t+.081*bump+.022*sin(PI*t))
		size *= .46+.54*smoothstep(-.76,-.28,t)
		size *= 1.+.118*(1.-smoothstep(-.13,.53,t))
		var cap := maxf(.036,cos(PI*.5*maxf(0.,t-3.)/.36))
		size *= cap
		var left := _neighbour(digit_id-1,rail[j],size,axis) if digit_id!=4 else Vector3.ZERO
		var right := _neighbour(digit_id+1,rail[j],size,axis)
		var pulp := smoothstep(2.28,2.83,t)*(1.-smoothstep(3.,3.35,t))
		var shaft := pow(sin(PI*clampf(t,.0,2.)),2.)
		for i in n:
			var angle := TAU*i/n
			var x := sin(angle)
			var z := cos(angle)
			var back92 := maxf(z,.0)
			var palm92 := maxf(-z,.0)
			var crease := hinge+.043*x*x+.016*sin(7.*x+1.6*t)
			var fold := exp(-pow(crease/.039,2.))
			var ridges := exp(-pow((absf(crease)-.073)/.031,2.))
			var lateral := x*(1.+z*z*(.088+.087*pulp))
			var h := z*(.956 if z>0. else 1.074)+z*x*x*.087
			h += bump*(.039+.053*z*z)+.033*back92*exp(-pow(x/.31,2.))*(1.-smoothstep(2.01,2.34,t))
			h += palm92*(.069*fold+.024*ridges-.057*shaft-.038*pulp)
			h -= back92*(.025*fold+.012*ridges)
			# The collateral ligaments flank the head of the phalanx.
			# The volar plate folds inward, while the paired dorsal peaks
			# straddle the extensor tendon on a flexed knuckle.
			var heads := exp(-pow((absf(x)-.54)*4.1,2.))
			var side107 := maxf(left.z if x<.0 else right.z,.0)
			lateral += x*flare*(.059 if first else .043)*(1.-.86*side107)
			h += back92*(.086*crest*(.44+.56*heads)+.061*webbing*heads)
			h += palm92*flexion*(.041*fold-.028*ridges)
			if digit_id==4:
				# The first metacarpal broadens toward the saddle.
				var saddle := exp(-pow((t-.05)/.46,2.))
				lateral+=x*saddle*(.124 if loose else .208)
				h-=palm92*saddle*(.18 if loose else .31)
			elif t<.58:
				var flex := maxf(.0,-a.direction_to(b).dot(back.normalized()))
				var hood := exp(-pow((t-.016)/.31,2.))*(.23+.77*flex)
				h+=back92*hood*(.074+.092*heads)
				lateral+=x*hood*.076
			# The crown and cuticle follow the visible material boundary.
			# Blend into the lateral folds before the plate reaches the tip.
			if t>2.21 and z>.0:
				var root := 2.394+.127*x*x
				var lip := 3.10-.125*x*x
				var edge := maxf(maxf(root-t,t-lip),absf(x)-.739+.28*(t-2.78)*(t-2.78))
				var plate := 1.-smoothstep(-.045,.13,edge)
				var rim := exp(-pow((edge-.093)/.045,2.))
				var crown := .969-.33*x*x-.038*pow((t-2.76)/.36,2.)
				crown += .019*smoothstep(2.89,3.012,t)
				h = lerpf(h,crown,plate*smoothstep(.15,.55,z))+.028*rim*back92
			_s.set_uv(Vector2(x,z))
			_s.set_uv2(Vector2(t,float(digit_id+1)))
			var offset := size*(axis.x*lateral+axis.z*h)
			if not inside.is_zero_approx():
				var push := offset.dot(inside)
				offset -= inside*maxf(.0,push-maxf(.54*r,bend.radius-.12*r))
			var point := rail[j]+offset
			var delta := Vector3.ZERO
			var shade := Color(.0,.0,.0,float(digit_id==4))
			if not loose and t>1.82 and pad.weight>.0:
				var nail_guard := smoothstep(.34,.84,z)*smoothstep(2.16,2.42,t)*(1.-smoothstep(3.12,3.28,t))
				var zone := smoothstep(1.82,2.63,t)*(1.-nail_guard)
				var gap := pad.distance(point)
				var footprint := zone*(1.-smoothstep(.0003,r*.94,gap))
				var peak := footprint*(1.-smoothstep(-.0003,r*.31,gap))
				var brim := (footprint-peak)*pad.weight
				# Press the cushion towards the bearing surface and
				# flatten it at contact. Displaced flesh fills both sides.
				var press := r*.148*pad.weight
				var travel := clampf(.00004-gap,-press,.0024)*footprint
				# A curved support has a different normal on each side of the
				# pad. Spread the displaced tissue out along the rim, preserving
				# nail stiffness and reducing lateral growth near other digits.
				var radial := pad.normal
				if pad.radius>.0:
					var d107 := (point-pad.center+pad.normal*pad.radius).slide(pad.axis)
					if d107.length_squared()>1.e-10: radial = d107.normalized()
				var bulge := axis.x*(x*r*.139*brim*(1.-.65*side107))
				bulge += axis.y*(r*.055*brim*clampf((t-2.78)*3.1,-1.,1.))
				delta = radial*travel+bulge.slide(radial)
				shade.r = peak*pad.weight
				shade.g = footprint
				shade.b = brim
			_s.set_color(shade)
			var occ_l := smoothstep(.02,.98,x*left.x+z*left.y)*left.z
			var occ_r := smoothstep(.02,.98,x*right.x+z*right.y)*right.z
			var web := 1.-smoothstep(-.31,.43,t)
			var occluded := maxf(web*.84,maxf(occ_l,occ_r))
			_s.set_custom(0,Color(delta.x*1000.,delta.y*1000.,delta.z*1000.,occluded))
			_s.add_vertex(point+delta)
		if j>0: _ring(n)
		_n += n
	_cap(n,begin)


# Every point is authored in the moving object's coordinates. Subtract
# its wrist anchor once, before the skin is generated. The same transform
# also drives the sleeve IK, so turning a load never translates the grip.
func _prop(a: Vector3,b: Vector3,c: Vector3,d: Vector3,r: float,dorsal: Vector3,
		loose: Vector3,wrist: Vector3,side: float) -> void:
	var mirror := Vector3(side,1.,1.)
	_origin107 = wrist*mirror*.001
	digit((a-wrist)*mirror,(b-wrist)*mirror,(c-wrist)*mirror,(d-wrist)*mirror,
			r,dorsal*mirror,loose*mirror)


func bundle(s: float) -> void:
	_cast91 = Portrait91.Cast.YOUTH
	_support = Support.CLOTH
	var wrist := Vector3(117,93,-88)
	back = Vector3(s,.36,.0)
	for i in 4:
		var y := 73.-18.6*i
		_prop(Vector3(124.,y+4.,-10.-3.*i),Vector3(120.,y+3.,22.-4.*i),
				Vector3(116.-.45*i,y-4.,47.-4.*i),Vector3(112.6-.42*i,y-8.,62.-5.*i),
				11.4-.64*i,Vector3(1,.05,.67),Vector3(17.-i,4.-2.*i,5.),wrist,s)
	_prop(Vector3(115.,87.,-50.),Vector3(83.,99.,-35.),Vector3(63.,99.,-13.),Vector3(48.,97.,9.),
			13.8,Vector3(-.2,1.,.04),Vector3(19.,23.,-2.),wrist,s)


func dishes(s: float, linen: bool) -> void:
	_cast91 = Portrait91.Cast.LIZA if linen else Portrait91.Cast.EGOR
	_support = Support.LINEN if linen else Support.BOWL
	width = .918
	back = Vector3(s,-.27,.0)
	if linen:
		var wrist := Vector3(171,16,-78)
		for i in 4:
			var y := 49.-19.75*i
			_prop(Vector3(173.,y,-9.-i*3.),Vector3(169.-2.*i,y-3.,23.-3.*i),
					Vector3(154.-4.*i,y-4.,45.-4.*i),Vector3(136.-9.*i,maxf(y-8.,-19.),60.-4.*i),
					10.4-.55*i,Vector3(.66,-.13,1.),Vector3(3,0,1),wrist,s)
		var drift := -s*10.
		_prop(Vector3(167,41,-52),Vector3(171+drift*.7,67,-32),
				Vector3(165+drift,91,-12),Vector3(169+drift,113,4),
				12.2,Vector3(1,.11,-.18),Vector3(3,1,1),wrist,s)
	else:
		var wrist := Vector3(134,23,-75)
		for i in 4:
			var y := 54.-16.*i
			var x := 103.-12.*i
			_prop(Vector3(130.-10.*i,y,-5.-3.*i),Vector3(121.-11.*i,y-5.,25.-2.*i),
					Vector3(x+9.,y-6.,44.-2.*i),Vector3(x-9.,y-11.,57.-4.*i),
					10.2-.51*i,Vector3(.59,-.57,.79),Vector3(3.,-1.,1.),wrist,s)
		_prop(Vector3(127,46,-46),Vector3(128,74,-32),Vector3(123,92,-30),Vector3(110,92,-20),
				12.1,Vector3(-.18,1.,.01),Vector3(3.,2.,1.),wrist,s)


func handset() -> void:
	_cast91 = Portrait91.Cast.YOUTH
	_support = Support.PHONE
	var wrist := Vector3(64,-19,78)
	back = Vector3(1.,.17,.09)
	for i in 4:
		var y := 32.-19.5*i
		var x := 23.-(y+3.)*(y+3.)*.004089
		_prop(Vector3(x+36.,y,-2.),Vector3(x+20.,y,-29.),Vector3(x-7.,y,-30.),
				Vector3(x-24.,y,-12.),11.2-.64*i,Vector3(-.93,.0,-.7),Vector3(-1,0,-2),wrist,1.)
	_prop(Vector3(53.,9.,41.),Vector3(33.,22.,32.),Vector3(12.,27.,28.),Vector3(-3.,29.,17.),
			12.4,Vector3(-1.,.0,.48),Vector3(-2,1,3),wrist,1.)


func open(s: float) -> void:
	_cast91 = Portrait91.Cast.YOUTH
	back = Vector3(.21*s,1.,.05)
	for i in 4:
		var x := (i*20.8-31.)*s
		var l := 170.-absf(i-1.)*7.-i*i*1.7
		var arc := i*(1.+.5*i)
		digit(Vector3(x,-.25*i,76.-i),Vector3(x*1.03,-3.6-arc*.52,l-49.),
				Vector3(x*1.09,-10.9-arc*1.15,l-22.),Vector3(x*1.095,-20.-arc*1.76,l),
				11.7-.64*i,Vector3.UP,Vector3(-x*.11,-28.-4.*i,-22.-1.3*i))
	digit(Vector3(-20.*s,-6,32),Vector3(-45.*s,-13,55),
			Vector3(-55.*s,-21,78),Vector3(-52.*s,-34,96),
			13.4,Vector3(-s,.4,0),Vector3(12.*s,-14.,-10.))


func point() -> void:
	_cast91 = Portrait91.Cast.FATHER
	for i in 4:
		var x := i*21.6-33.
		if i==0:
			digit(Vector3(-32,0,-72),Vector3(-34,-1,-114),
					Vector3(-35,-4,-146),Vector3(-35,-9,-177),11.97,Vector3.UP,Vector3(3,-53,28))
		else:
			var roll := (i-1)*3.
			digit(Vector3(x,0,-76),Vector3(x-.6*i,-12.-roll,-116.+i*4.),
					Vector3(x-1.6*i,-37.-roll*.5,-108.+i*5.),Vector3(x-2.1*i,-44.+roll*.4,-85.+i*4.),
					12.3-.85*i,Vector3.DOWN,Vector3(1,-11,-13))
	digit(Vector3(-24,-5,-34),Vector3(-48,-24,-53),Vector3(-51,-35,-77),
			Vector3(-36,-42,-95),14.1,Vector3(-.82,-.7,0),Vector3(8,3,7))


func pole() -> void:
	_cast91 = Portrait91.Cast.FATHER
	_support = Support.ROD
	base = Vector3(.031,.019,.11)
	back = Vector3(.43,1.,.12)
	for i in 4:
		var z := -31.+21.6*i
		# The taper changes direction at the middle of the hand.
		var x := z*(.266 if z<0. else .142)
		var y := -z*(.244 if z<0. else .174)
		digit(Vector3(x-9,y+29,z),Vector3(x-30,y+1,z),
				Vector3(x-16,y-20,z),Vector3(x+7,y-20,z),
				11.9-.53*i,Vector3(0,-1.,-.1),Vector3(-.9,-1.7,0))
	digit(Vector3(26,17,53),Vector3(32,12,16),Vector3(23,16,-16),
			Vector3(4,26,-32),13.1,Vector3(.37,1.,.23),Vector3(1.,2.,2.))


func page() -> void:
	_support = Support.PAPER
	back = Vector3(0.,0.,-1.)
	for i in 4:
		var y := 32.-18.8*i
		var tip := 134.-7.*absf(i-1)-14.*float(i==3)
		digit(Vector3(56,y*.91,51),Vector3(82,y*.99,61),
				Vector3(tip-23.,y+3,66),Vector3(tip,y+2,70.+.44*i),
				10.6-.61*i,Vector3.FORWARD,Vector3(-2,-2,-18.-1.4*i))
	digit(Vector3(32,21,54),Vector3(43,34,83),Vector3(71,37,96),
			Vector3(99,34,90),13.2,Vector3.BACK,Vector3(-20,1,24))


func write() -> void:
	_support = Support.PENCIL
	base = Vector3(-.115,.067,-.111)
	back = Vector3(-.42,1.,.49)
	digit(Vector3(-81,75,-47),Vector3(-35,68,-11),Vector3(-27,45,-11),
			Vector3(-28,32,-13),11.9,Vector3(0,.19,1),Vector3(-3,4,0))
	for i in 3:
		var f := float(i)
		# Let the thumb and index pinch from above while the middle
		# finger supports the pencil from below. Keep all tips fixed.
		digit(Vector3(-88-f*8,63-f*12,-48-f*10),Vector3(-51-f*12,40-f*10,-20-f*12),
				Vector3(-35-f*13,19-f*5,-19-f*12),Vector3(-17-f*18,14-f*2,-19-f*13),
				11.9-f*.9,Vector3(-.28,-.35,1.),Vector3(-2,4,0))
	digit(Vector3(-62,57,-70),Vector3(-31,48,-53),Vector3(-9,40,-34),
			Vector3(-2,30,-24),14.,Vector3(1,.1,.1),Vector3(3,2,-1))


func map_grip() -> void:
	_support = Support.MAP
	base = Vector3(.026,.032,-.147)
	for i in 4:
		var x := 21.*i
		var z := 7.*i+3.*i*i
		digit(Vector3(x,38,-62.),Vector3(x,31,-31-z*.46),
				Vector3(x,12,-13-z*.86),Vector3(x,8,-z),11.7-.6*i,Vector3.UP,Vector3(2,12.+2*i,-5))
	digit(Vector3(4,36,-83),Vector3(-23,28,-57),Vector3(-23,11,-30),
			Vector3(-12,9,-13),13.9,Vector3(-.7,1.,0),Vector3(-6,13,-4))


func breakfast(s: float) -> void:
	_support = Support.CRUST
	for i in 4:
		var x := s*(21.5*i-31.)
		var reach := 167.-7.*absf(i-1.)-5.*i*i+4.*i
		var fan := s*(i-1.6)*3.7
		var radius := 11.7-.63*i
		# The middle finger lies across the thicker patch of crumb.
		var pad := -46.+radius*.82+float(i==1)*1.6
		digit(Vector3(x,-13.-i,76.-2.*i),Vector3(x+fan*.56,-12.-2.*i,reach-43.),
				Vector3(x+fan,-26.,reach-18.),Vector3(x+fan*1.08,pad,reach),
				radius,Vector3.UP,Vector3(-.16*fan,16.-i,-4.))
	digit(Vector3(-26.*s,-15,43),Vector3(-50.*s,-22,71),Vector3(-61.*s,-32,94),
			Vector3(-58.*s,-35,112),13.,Vector3(-.56*s,1.,.05),Vector3(-3.*s,13,1))
