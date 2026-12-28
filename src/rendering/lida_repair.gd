extends Node3D
## Table coordinates. Reuse the same axle mesh for the loose and seated
## parts. The finger follows the key, rather than a fixed point on a screen.
const Box := preload("res://src/rendering/lida_box.gd")
const Tit := preload("res://src/rendering/clockwork_tit.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const Transfer := preload("res://src/rendering/transfer106.gd")
const TOUCH := 4.18
const OVERLAP := .59
const BASE := Vector3(-.37,.76,.18)
const REST := Vector3(-.012,.76,.165)
const LOST := Vector3(.126,.0965,.069)
const OBJECTS := [Box.SPOOL,Box.BUTTON,LOST]
const PASS := [
	[.0,REST],[.19,REST],[.23,Vector3(-.012,.805,.15)],[.42,Vector3(.044,.894,.114)],
	[.60,Vector3(.132,.902,.074)],[.715,Vector3(.188,.895,.048)],
	[.82,Vector3(.227,.882,.031)],[1.,Vector3(.268,.872,.015)]]
var box := Box.new()
var tit := Tit.new()
var loose: Node3D
var grip := Node3D.new()
var hand := Hand.new()
var _glint := OmniLight3D.new()


func build(quality: int) -> void:
	add_child(box)
	box.position = BASE
	box.build(quality)
	add_child(tit)
	tit.build(quality)
	tit.position = BASE+Box.NEST
	loose = tit._pin.duplicate() as Node3D
	add_child(loose)
	loose.name = "LooseAxle"
	loose.visible = true
	loose.position = BASE+LOST+Vector3.RIGHT*.008
	loose.rotation.y = PI*.5
	add_child(_glint)
	_glint.position = loose.position+Vector3(-.014,.055,.021)
	_glint.light_color = Color("fff3d4")
	_glint.omni_range = .112
	_glint.omni_attenuation = 1.2
	_glint.hide()
	add_child(grip)
	hand.mount(grip)
	hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hand.tint_skin(Color("b78265"),.78,.09)
	var wool := StandardMaterial3D.new()
	wool.albedo_color = Color("8f4354")
	wool.roughness = .96
	hand.sleeve.material_override = wool
	grip.hide()


func pose(open: float, mount: Vector3, repair: float, pin: float, wind: float, flap: float) -> void:
	box.sample(open)
	tit.position = mount
	tit.sample(repair,pin,wind,flap)
	loose.visible = pin<=.0
	grip.hide()
	_glint.hide()


static func elapsed106(u: float) -> float:
	return .56+5.85*Transfer.time_at(u)


static func support106(u: float, quiet: bool) -> Vector4:
	return Transfer.sample(elapsed106(u),TOUCH,OVERLAP,.24,quiet)


static func _tangent(i: int) -> Vector3:
	if i<=0 or i>=PASS.size()-1:
		return Vector3.ZERO
	var p: Vector3 = PASS[i][1]
	var a: Vector3 = (p-PASS[i-1][1])/(PASS[i][0]-PASS[i-1][0])
	var b: Vector3 = (PASS[i+1][1]-p)/(PASS[i+1][0]-PASS[i][0])
	var slope := Vector3.ZERO
	for axis in 3:
		if a[axis]*b[axis]>.0:
			slope[axis] = 2.*a[axis]*b[axis]/(a[axis]+b[axis])
	return slope


static func handover(u: float, drop := INF) -> Vector3:
	if is_inf(drop):
		drop = support106(u,GameState.flag("reduce_motion")).z
	for i in range(1,PASS.size()):
		if u<=PASS[i][0]:
			var a: Vector3 = PASS[i-1][1]
			var b: Vector3 = PASS[i][1]
			var span: float = PASS[i][0]-PASS[i-1][0]
			var w := inverse_lerp(float(PASS[i-1][0]),float(PASS[i][0]),u)
			# The base keeps its velocity through the exchange. A flat
			# tangent on the table prevents undershoot during pickup.
			var v := _tangent(i-1)*(1.-w)-_tangent(i)*w
			return a.lerp(b,smoothstep(.0,1.,w))+span*w*(1.-w)*v-Vector3.UP*drop
	return PASS.back()[1]


static func unpack(u: float) -> Vector3:
	var t := smoothstep(.19,.82,u)
	var lift := smoothstep(.0,.32,u)*(1.-smoothstep(.72,1.,u))
	return (BASE+Box.NEST).lerp(REST,t)+Vector3.UP*.181*lift


func _finger(target: Vector3, towards: Vector3, curl: float, roll := .0) -> void:
	grip.show()
	var wrist := hand.wrist
	wrist.basis = Basis.looking_at(towards,Vector3.UP)*Basis(Vector3.BACK,roll)
	hand.pose(Vector4(curl,.65,.76,.82),.54,.12)
	var at := Transform3D.IDENTITY
	for j in 3:
		at = at*wrist.get_bone_pose(1+j)
	var tip := at*(Vector3.FORWARD*.017)
	wrist.position = -(wrist.basis*tip)
	hand.aim_sleeve(wrist.position-towards.normalized()*.287+Vector3.BACK*.14)
	grip.position = target


func unhook(u: float) -> void:
	if u>=.47:
		return
	var touch := smoothstep(.0,.109,u)*(1.-smoothstep(.22,.47,u))
	var p := box._clasp.to_global(Vector3(0,-.025,.008))
	_finger(p+Vector3(.18,.026,.28)*(1.-touch),Vector3(-.76,.116,-.69),.096)
	hand.touch_axis(hand.wrist.transform.affine_inverse()*(p-grip.position),
			hand.wrist.basis.inverse()*Vector3.RIGHT,.004,touch)


func carry(u: float) -> void:
	if u>.98:
		return
	var touch := smoothstep(.0,.135,u)*(1.-smoothstep(.898,.98,u))
	var target := tit.position+Vector3(-.025,.123,.023)
	var dir := Vector3(-.44,-.84,-.23)
	_finger(target+Vector3(.073,.25,.021)*(1.-touch),dir,.26,-.46)
	var wrist := hand.wrist
	_opposition(wrist,Vector3(-.012,-.009,-.048))
	hand.touch_oval(wrist.transform.affine_inverse()*(target-grip.position+Vector3(-.006,-.009,-.022)),
			Vector3(.024,.022,.023),touch)


func _opposition(wrist: Skeleton3D, anchor: Vector3) -> void:
	var at := wrist.transform*(Hand.BASE[4]*.001)
	var frame := wrist.basis
	for j in 3:
		var goal := anchor+Vector3(.014,.007,.0)*(2-j)
		var heading := at.direction_to(goal)
		var basis := Basis.looking_at(heading,Vector3.UP)
		wrist.set_bone_pose_rotation(13+j,(frame.inverse()*basis).get_rotation_quaternion())
		frame = basis
		at += heading*Hand.LENGTH[4][j]*.001


func show_tray(which: int, t: float) -> void:
	_glint.visible = which==2
	_glint.light_energy = .135+.043*cos(4.44*t)


func support_wing(repair: float, weight: float) -> void:
	loose.position = REST+Vector3(.098,.0037,.057)
	if weight<=0.:
		return
	var wing := tit._wings[1]
	var under := wing.to_global(Vector3(.034,-.025,.009))
	_finger(under+Vector3(.085,-.027,.058)*(1.-weight)+Vector3(.002,-.006,.005),
			Vector3(-.89,-.103,-.544),.036,-.74+.23*repair)
	hand.touch_surface(hand.wrist.transform.affine_inverse()*(under-grip.position),
			hand.wrist.basis.inverse()*Vector3.DOWN,weight)


func press(u: float, pin: float) -> void:
	var start := REST+Vector3(.098,.0037,.057)
	var end := REST+Tit.PIN+Vector3.BACK*.016
	var travel := smoothstep(.12,.58,u)
	var place := start.lerp(end,travel)+Vector3(.0,.026,.042)*sin(travel*PI)
	loose.position = place
	loose.rotation.y = PI*.5*(1.-travel)
	var approach := smoothstep(.0,.12,u)*(1.-smoothstep(.79,1.,u))
	if approach>0.:
		var at := place-Vector3.BACK*pin*.016
		_finger(at+Vector3(.0,.004,.008)+Vector3(.132,.078,.073)*(1.-approach),Vector3(-.822,-.313,-.57),.184)
		_opposition(hand.wrist,Vector3(.0,-.013,-.009))
		hand.touch_axis(hand.wrist.transform.affine_inverse()*(at-grip.position),
				hand.wrist.basis.inverse()*Vector3.BACK,.004,approach)


func crank(wind: float, touch: float) -> void:
	if touch<=.0:
		return
	# A fingertip traces the rounded brass loop. Its pad changes sides on
	# the downstroke to stay clear of the board.
	var theta := -TAU*wind*2.
	var radial := Vector3(cos(theta),sin(theta),.0)
	var contact := REST+Tit.KEY+radial*.009+Vector3(.0,.001,.008)
	_finger(contact+Vector3(.137,.042,.071)*(1.-touch),Vector3(-.87,-.315,-.51),.108,.06-.27*cos(theta))
	hand.touch_axis(hand.wrist.transform.affine_inverse()*(contact-grip.position),
			hand.wrist.basis.inverse()*Vector3.BACK,.003,touch)
