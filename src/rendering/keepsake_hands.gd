extends Node3D
## The print lies in local XY with its back facing +Z. Pose both wrists
## in this frame so the graphite stays on the line even as the card moves.
const METRES_PER_PIXEL := .0002
const CENTRE := Vector2(600,400)
const PIN := Vector3(.028,.002,.00118)
const AXIS := Vector3(.742,-.845,1.)
const WOOL := """
shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX * 1000.; }
void fragment() {
	float a = atan(at.y,at.x+.00001);
	float z = at.z;
	float cuff = 1.-smoothstep(44.,48.,z);
	float yarn = sin(93.*a+1.15*sin(4.8*z))*.046+.063*sin(78.*a);
	vec3 plum = mix(vec3(.244,.061,.084),vec3(.149,.036,.055),cuff);
	float piping = 1.-smoothstep(.83,1.47,abs(z-38.3-1.2*sin(a)));
	plum = mix(plum,vec3(.362,.111,.125),piping);
	ALBEDO = plum*(.707+1.31*COLOR.r+yarn);
	ROUGHNESS = .91;
}
"""
var _grip := WritingGrip.new()
var _last := Vector3.ZERO
var _tilt := Vector2.ZERO
var _clock := -1.


func build(quality: int) -> void:
	_grip.rich = quality>0
	add_child(_grip)
	hide()


func sample(point: Vector3, appear: float, time: float, still: bool) -> void:
	visible = appear>0.
	if not visible:
		_clock = -1.
		return
	var xy := (Vector2(point.x,point.y)-CENTRE)*METRES_PER_PIXEL
	var tip := Vector3(xy.x,-xy.y,.006*clampf(point.z,0.,1.))
	# Stop the paper first. The writing hand comes in over the near edge.
	var seat := smoothstep(.05,.78,appear)
	var reach := smoothstep(.16,1.,appear)
	var q := 1.-reach
	_grip.left.position = PIN+Vector3(-.138,-.131,.047)*(1.-seat)
	var palm := _grip._pin.wrist
	_grip._pin.touch_surface(palm.transform.affine_inverse()*Vector3.ZERO,
			palm.basis.inverse()*Vector3.BACK,seat)
	tip += Vector3(.236*q,-.194*q,.054*q+.017*sin(q*PI))
	# The fingers take up the short changes of direction as the heel
	# of the hand follows the line. All rotation is about the graphite.
	var dt := time-_clock
	if still or _clock<0. or dt<=0. or dt>.24:
		_tilt = Vector2.ZERO
	else:
		var speed := Vector2(tip.x-_last.x,tip.y-_last.y)/dt
		_tilt = _tilt.lerp(speed.limit_length(.26),1.-exp(-dt*13.))
	_last = tip
	_clock = time
	var turn := -.95*tip.x-.34*tip.y-.19*_tilt.y
	var roll := .036+.023*_tilt.x
	var hold := Basis(Vector3.BACK,turn)*Basis(Vector3.UP,roll)
	_grip.right.transform = Transform3D(hold,tip)
	var elbow := Vector3(.302,-.358,.114)
	_grip._write.aim_sleeve(_grip.right.transform.affine_inverse()*elbow)


func tip_position() -> Vector3:
	return _grip.right.transform*_grip.pencil.position


class WritingGrip extends "res://src/rendering/reply_pencil.gd":
	var rich := true

	func _ready() -> void:
		super()
		pencil.basis = Basis.looking_at(-AXIS,Vector3.UP)
		# The older writer tilts the shaft further out of the picture.
		_write.wrist.position = Vector3(.10457,-.05795,.04478)
		_place(_write,[
			[Vector3(21.49,4.38,52.93),Vector3(12.30,2.22,33.06),Vector3(11.68,-6.96,18.76)],
			[Vector3(30.99,14.11,29.98),Vector3(21.34,-.71,13.75),Vector3(21.58,-18.15,9.32)],
			[Vector3(41.98,13.01,20.16),Vector3(37.86,-4.31,7.22),Vector3(42.73,-20.57,6.29)],
			[Vector3(60.70,14.07,16.80),Vector3(58.69,.84,6.31),Vector3(64.31,-13.07,5.97)],
			[Vector3(42.48,-54.63,41.61),Vector3(21.99,-44.18,34.78),Vector3(9.81,-29.52,28.72)]
		])
		_pin.aim_sleeve(Vector3(.297,-.382,.117))
		var wool := _paint(WOOL)
		for hand in [_pin,_write]:
			hand.tint_skin(Color("b98768"),.8,.12)
			hand.sleeve.material_override = wool
			if rich:
				hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				hand.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	func _paint(code: String) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = code
		return m

	func _profile(radial: Vector2, face: int, f: float) -> PackedVector3Array:
		# The same hexagonal cedar pencil, less worn than the camp stub.
		var points := super(radial,face,f)
		for i in range(6,points.size()):
			points[i].z += 25.
		return points
