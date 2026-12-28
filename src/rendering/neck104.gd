extends RefCounted
## Two bounded responses in the collar frame. Angular strain follows the
## pose, soft tissue responds to acceleration of a point below the skull.
## Re-evaluate the last interval when a director corrects a pose at the
## same timestamp (the photographer and the boy walking through the field).

const Resp := preload("res://src/rendering/respiration103.gd")
const MAIN := &"_cervical104"
const SECOND := &"_dependent_cervical104"
const PARTNER := &"_dependent104"


class Sample:
	var clock := -INF
	var phase := .0
	var pivot := Vector3.ZERO
	var axes := Basis.IDENTITY
	var velocity := Vector3.ZERO
	var moving := false
	var request := Vector4.ZERO
	var strain := Vector4.ZERO
	var speed := Vector4.ZERO
	var drift := Vector3.ZERO
	var glide := Vector3.ZERO

	func reset() -> void:
		strain = request
		speed = Vector4.ZERO
		velocity = Vector3.ZERO
		moving = false
		drift = Vector3.ZERO
		glide = Vector3.ZERO


var previous := Sample.new()
var current := Sample.new()
var tendons := Vector4.ZERO
var tissue := Vector4.ZERO
var source_id := 0


func advance(clock: float, phase: float, axes: Basis, skull: Transform3D,
		air: Vector2, young: bool) -> void:
	if clock!=current.clock:
		var swap := previous
		previous = current
		current = swap
	current.clock = clock
	current.phase = phase
	current.axes = axes.orthonormalized()
	current.pivot = skull*Vector3(.0,-.076,.012)
	var pose := current.axes.transposed()*skull.basis.orthonormalized()
	# The upper ribs and lower wall have different delays. Match the
	# thoracic effort on inspiration, release as the lower wall catches up.
	var inhale := clampf(air.x+.22*(air.x-air.y),.0,1.08)
	current.request = Vector4(pose.z.x,-pose.z.y,-pose.x.y,inhale)
	var dt := clock-previous.clock
	var distance := current.pivot-previous.pivot
	if dt<.00005 or dt>.24 or phase!=previous.phase or distance.length_squared()>.16 \
			or current.axes.z.dot(previous.axes.z)<.43 \
			or (current.request-previous.request).length_squared()>1.36:
		current.reset()
	else:
		_step(dt,distance,young)
	var delta := current.strain-current.request
	var angle := Vector3(delta.x,delta.y,delta.z).limit_length(.36)
	tendons = Vector4(angle.x,angle.y,angle.z,clampf(current.strain.w,.0,1.08))
	var local := current.axes.transposed()*current.drift
	tissue = Vector4(local.x,local.y,local.z,clampf(current.speed.w*.32,-.7,.7))


func _step(dt: float, travel: Vector3, young: bool) -> void:
	# Solve x''+2 d x'+(d²+w²)x=(d²+w²)r for a linear ramp in r.
	var d := 18.5 if young else 15.7
	var w := 20. if young else 17.4
	var k := w*w+d*d
	var decay := exp(-d*dt)
	var c := cos(w*dt)*decay
	var s := sin(w*dt)*decay
	var rate := (current.request-previous.request)/dt
	var offset := rate*(2.*d/k)
	var a := previous.strain-previous.request+offset
	var b := (previous.speed-rate+d*a)/w
	current.strain = current.request-offset+c*a+s*b
	current.speed = rate+c*(previous.speed-rate)-s*(w*a+d*b)
	# Track tissue motion in world coordinates. No drag at constant
	# walking speed. The first interval only establishes velocity.
	current.velocity = travel/dt
	current.moving = true
	var load104 := Vector3.ZERO
	if previous.moving:
		load104 = ((previous.velocity-current.velocity)/dt).limit_length(14.)
	var target := load104*((47. if young else 56.)/k)
	var x := previous.drift-target
	var q := (previous.glide+d*x)/w
	current.drift = (target+c*x+s*q).limit_length(.84 if young else 1.14)
	current.glide = (c*previous.glide-s*(w*x+d*q)).limit_length(32.)


static func bind(material: ShaderMaterial, actor: Object, axes: Basis, skull: Transform3D,
		slot := &"_respiratory104", actual := Vector2.INF) -> void:
	var key := SECOND if slot==PARTNER else MAIN
	if not actor or not actor.has_meta(slot) or GameState.flag("reduce_motion"):
		if actor and actor.has_meta(key): actor.remove_meta(key)
		material.set_shader_parameter(&"tendon104",Vector4.ZERO)
		material.set_shader_parameter(&"drift104",Vector4.ZERO)
		return
	var drive: Resp.Drive = actor.get_meta(slot)
	if not actor.has_meta(key):
		actor.set_meta(key,new())
	var motion = actor.get_meta(key)
	# A fresh breathing drive can replace one paused during a cut.
	if motion.source_id!=drive.get_instance_id():
		motion.current.clock = -INF
		motion.previous.clock = -INF
		motion.source_id = drive.get_instance_id()
	motion.advance(drive.clock,drive.phase,axes,skull,drive.air if actual==Vector2.INF else actual,drive.is_child)
	material.set_shader_parameter(&"tendon104",motion.tendons)
	material.set_shader_parameter(&"drift104",motion.tissue)
