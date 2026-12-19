extends RefCounted
## Evaluate local movement after the dog's senses and before Gait's bob.
## The rig never turns the collision body or feeds evidence back to AI.
const BARK := 0.47
const SNIFF := 0.67
const LEAD := 0.42
var rig := preload("res://src/rendering/shepherd_pose.gd").new()
var yaw := 0.0
var pitch := 0.0
var nose := 0.0
var ears := Vector2.ZERO
var tail := Vector2.ZERO
var jaw := 0.0
var brace := 0.0
var _time := 0.0
var _sound := Vector3.ZERO
var _listen := 0.0
var _muffled := false
var _sniff := 0.0
var _bark := 0.0


func bind(visual: Node3D) -> void:
	rig.bind(visual)
	rig.tip_sway = 0.0


func reset() -> void:
	_listen = 0.0
	_sniff = 0.0
	_bark = 0.0
	_time = 0.0
	yaw = 0.0
	pitch = 0.0
	nose = 0.0
	brace = 0.0
	jaw = 0.0
	ears = Vector2.ZERO
	tail = Vector2.ZERO
	rig.reset()
	rig.tip_sway = 0.0


func hear(point: Vector3, muffled: bool) -> void:
	if muffled and _listen > 0.0 and not _muffled:
		return
	_sound = point
	_muffled = muffled
	_listen = 0.53 if muffled else 1.06


func sniff() -> void:
	_sniff = SNIFF


func voice() -> void:
	_bark = BARK
	_sniff = 0.0


## A lead belongs only to a bark which is already scheduled. A sudden
## alarm has no warning. Do not shift any bark or sniff to fit the pose.
func _lead(dog: Dog) -> float:
	var due := INF
	if dog._first_bark_in >= 0.0:
		due = dog._first_bark_in
	elif dog.trail_seq >= 0:
		due = dog._trail_bark
	if dog.state == Enemy.State.ALERT or (dog.state != Enemy.State.PATROL and dog.suspicion >= 0.7):
		due = minf(due, dog._bark_cooldown)
	return 1.0 - smoothstep(0.0, LEAD, due)


func _bearing(dog: Dog, point: Vector3) -> float:
	var local := dog.to_local(point)
	return clampf(atan2(-local.x, -local.z), -1.08, 1.08) if local.length_squared() > 0.0025 else 0.0


func advance(dog: Dog, dt: float) -> void:
	if dog._caught or dog.passive:
		reset()
		return
	var quiet := GameState.flag("reduce_motion")
	_time += dt
	var gait := dog.gait
	var moving := smoothstep(0.05, gait.walk_speed, gait.speed)
	var alert := dog.state == Enemy.State.ALERT
	var tracking := dog.trail_seq >= 0 and not alert
	var cast := dog.casting()
	var listen := smoothstep(0.0, 0.28, _listen) if not alert else 0.0
	var prepare := _lead(dog)
	var beat := BARK - _bark
	var cry := smoothstep(0.0, 0.055, beat) * (1.0 - smoothstep(0.14, 0.4, beat))
	var sniffing := smoothstep(0.0, 0.17, _sniff)
	var breath := sin(3.0 * _time) if not quiet else 0.0
	var aim := 0.0
	var lift := 0.023 * breath
	var dip := 0.0
	var pinna := Vector2(0.08, 0.08)
	var height := -0.22 + 0.28 * moving
	var sweep := 0.11 + 0.16 * moving
	if alert:
		aim = _bearing(dog, dog.last_known)
		lift = 0.075
		pinna = Vector2.ONE * 0.8
		height = 0.76
		sweep = 0.055
	elif cast or tracking or sniffing > 0.0:
		dip = 1.0 if cast or tracking else sniffing
		if cast:
			aim = dog.cast_yaw()
		elif tracking:
			aim = 0.31 * _bearing(dog, dog._trail_pos)
		if not quiet:
			aim += 0.096 * sin(_time * 6.15)
			dip *= 0.977 + 0.023 * sin(_time * 12.0)
			dip -= sniffing * 0.047 * pow(sin(_sniff * 15.0), 2)
		pinna = Vector2(0.14, -0.22) if aim > 0.0 else Vector2(-0.22, 0.14)
		height = 0.32 if cast else 0.55
		sweep = 0.4 if cast else 0.29
	elif not quiet:
		aim = 0.08 * sin(_time * 1.77)
		# Staggered brief ear flicks at rest.
		pinna.x -= 0.56 * pow(maxf(0.0, cos(2.07 * _time - 1.9)), 24.0)
		pinna.y -= 0.47 * pow(maxf(0.0, cos(1.47 * _time + 0.7)), 26.0)
	if dog.team.returning > 0.0 and dog.state == Enemy.State.PATROL and is_instance_valid(dog.handler):
		var focus := smoothstep(0.0, 0.62, dog.team.returning - 1.27)
		aim = lerpf(aim, _bearing(dog, dog.handler.global_position), focus)
		lift = lerpf(lift, 0.23, focus)
		pinna = pinna.lerp(Vector2(0.86, 0.61), focus)
		height = lerpf(height, 0.24, focus)
	if listen > 0.0:
		var turn := _bearing(dog, _sound)
		var focus := listen * (0.32 if _muffled else 1.0)
		aim = lerpf(aim, turn, focus)
		lift = lerpf(lift, 0.112, focus)
		dip *= 1.0 - focus
		var forward := Vector2(1.0, -0.36) if turn > 0.0 else Vector2(-0.36, 1.0)
		pinna = pinna.lerp(forward, listen)
		height = lerpf(height, 0.68, focus)
		sweep *= 1.0 - 0.94 * focus
	var raised := maxf(prepare, 1.0 - smoothstep(0.20, BARK, beat))
	dip *= 1.0 - raised
	lift += 0.09 * prepare + 0.31 * cry
	pinna = pinna.lerp(Vector2.ONE * -0.69, maxf(prepare * 0.68, cry))
	var strain := maxf(prepare, 0.8 * cry)
	height = lerpf(height, 0.87, strain)
	var phase := gait.cycle_fraction() * TAU
	var sway := sin(4.6 * _time + 0.35 * sin(_time)) * (1.0 - 0.83 * moving) + moving * sin(phase)
	if quiet:
		sway = 0.0
		aim *= 0.53
		lift *= 0.66
		pinna *= 0.6
	yaw = move_toward(yaw, aim, dt * (2.4 if quiet else 5.2))
	pitch = lerpf(pitch, lift, 1.0 - exp(-18.0 * dt))
	nose = move_toward(nose, dip, dt * (3.1 if quiet else 5.6))
	ears = ears.lerp(pinna, 1.0 - exp(-22.0 * dt))
	tail = tail.lerp(Vector2(sweep * sway * (1.0 - strain), height), 1.0 - exp(-9.0 * dt))
	rig.tip_sway = lerpf(rig.tip_sway, tail.x, 1.0 - exp(-10.0 * dt))
	brace = lerpf(brace, strain, 1.0 - exp(-19.0 * dt))
	jaw = lerpf(jaw, cry, 1.0 - exp(-33.0 * dt))
	rig.pose(yaw, pitch, nose, ears, tail, jaw, brace)
	_listen = maxf(0.0, _listen - dt)
	_sniff = maxf(0.0, _sniff - dt)
	_bark = maxf(0.0, _bark - dt)
