extends Node3D
## The origin is the wrist. The palm faces +Y, fingertips point down -Z.
## Mount the fruit separately so it can pass from one palm to the other.
const Hand := preload("res://src/player/hand_rig.gd")
const PALM_UP := Basis(Vector3.LEFT,Vector3.DOWN,Vector3.BACK)
const FAN := Vector4(.152,.054,-.057,-.172)
const GRIP := Vector4(-.02,-.025,-.03,-.05)
const EASE := Vector4(.115,.037,.055,.116)
const PAD := Vector3(.915,.871,.791)
const FREE := [Vector3(.049,.010,-.053),Vector3(.063,.016,-.075),Vector3(.064,.027,-.095)]

var hand := Hand.new()
var _mount := Node3D.new()
var _size := 1.145
var _previous := Vector4(-1.,-1.,-1.,-1.)


func build(left: bool, guest: bool) -> void:
	_size = 1.16 if guest else 1.145
	add_child(_mount)
	_mount.scale.x = -1. if left else 1.
	hand.mount(_mount)
	hand.wrist.basis = PALM_UP.scaled(Vector3.ONE*_size)
	hand.tint_skin(Color("c39370") if guest else Color("c39577"),.81,.06)
	hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if guest:
		hand.sleeve.hide()
	else:
		var wool := hand.sleeve.get_active_material(0).duplicate() as StandardMaterial3D
		wool.albedo_color = Color("667c89")
		hand.sleeve.material_override = wool
		aim(Vector3.BACK*.35)
	grasp(.054,.0)


func center(radius: float) -> Vector3:
	return Vector3(.0,.0152+.855*radius,-.084)


func aim(elbow: Vector3) -> void:
	if not hand.sleeve.visible or elbow.is_zero_approx():
		return
	var back := (_mount.basis*elbow).normalized()
	var up := Vector3.UP if absf(back.y)<.999 else Vector3.FORWARD
	hand.sleeve.basis = Basis.looking_at(-back,up)
	hand.sleeve.scale = Vector3(_size,_size,maxf(1.,elbow.length()/.52))
	# The hand can carry a steady grip while the elbow changes direction.
	hand._fit105()


func grasp(radius: float, curl: float, contact := -1.) -> void:
	var amount := clampf(curl,.0,1.)
	var pressure := amount if contact<.0 else clampf(contact,.0,1.)
	var key := Vector4(radius,amount,pressure,float(contact>=.0))
	if _previous==key:
		return
	_previous = key
	var fruit := center(radius)
	for digit in 4:
		# The ring and little fingers begin the cradle. The last to lock
		# is the opposing thumb, so it also leads when letting go.
		var delay := .036*(3-digit)
		var close := smoothstep(delay,.87+delay,amount) if contact>=.0 else amount
		_wrap(digit,fruit,radius,close)
	_thumb(fruit,radius,smoothstep(.15,1.,amount) if contact>=.0 else amount)
	var core := hand.wrist.transform.affine_inverse()*(fruit+Vector3.UP*(.095*radius))
	preload("res://src/rendering/grip105.gd").fruit(hand,core,.995*radius/_size,pressure)


func _wrap(digit: int, fruit: Vector3, r: float, amount: float) -> void:
	var p: Vector3 = hand.wrist.transform*(Hand.BASE[digit]*.001)
	var parent := PALM_UP
	var reach := Basis(Vector3.UP,-GRIP[digit])
	var fan := Basis(Vector3.UP,-lerpf(FAN[digit],GRIP[digit],amount))
	# The apple is broader at the shoulder. Fit each phalanx to the
	# tangent of a raised sphere cut by this finger's own bending plane.
	var core := fruit+Vector3.UP*(.095*r)
	for j in 3:
		var d := core-p
		var lengthwise := d.dot(-reach.z)
		var sideways := d.dot(reach.x)
		var offset: float = .995*r+Hand.WIDTH[digit]*_size*.001*PAD[j]-.0006
		var section := sqrt(maxf(.0,offset*offset-sideways*sideways))
		var distance := Vector2(lengthwise,d.y).length()
		var pitch := atan2(d.y,lengthwise)-asin(clampf(section/distance,.0,1.))
		# Leave more space at the outer knuckles. The middle joint
		# carries most of the turn, the soft tip settles onto the skin.
		if j==0:
			pitch -= EASE[digit]
		elif j==2:
			pitch += .04
		var closed := reach*Basis(Vector3.RIGHT,pitch)
		p -= closed.z*(Hand.LENGTH[digit][j]*_size*.001)
		var rest := .024+.082*j+.012*digit
		var pose := fan*Basis(Vector3.RIGHT,lerpf(rest,pitch,amount))*PALM_UP
		hand.wrist.set_bone_pose_rotation(1+digit*3+j,(parent.inverse()*pose).get_rotation_quaternion())
		parent = pose


func _thumb(fruit: Vector3, r: float, amount: float) -> void:
	# Oppose the long fingers from the near side. Aim in palm space
	# and advance by the bone's rest length even during the approach.
	var tips := [Vector3(.032+.35*r,.022,-.042),Vector3(r+.005,fruit.y-.017,-.058),
			Vector3(r+.0075,fruit.y+.005,-.074)]
	var parent := PALM_UP
	var p: Vector3 = hand.wrist.transform*(Hand.BASE[4]*.001)
	for j in 3:
		var point: Vector3 = FREE[j].lerp(tips[j],amount)
		var ray := p.direction_to(point)
		var pose := Basis.looking_at(ray,Vector3(.86,-.42,.18).normalized())
		hand.wrist.set_bone_pose_rotation(13+j,(parent.inverse()*pose).get_rotation_quaternion())
		p += ray*(Hand.LENGTH[4][j]*_size*.001)
		parent = pose
