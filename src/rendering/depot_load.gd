extends Node3D
## The time origin is the stop at the loading bay. Two existing storemen
## leave their rain routine, share one rigid load and resume under cover.
const Transfer := preload("res://src/rendering/transfer106.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const Lorry := preload("res://src/rendering/depot_lorry.gd")
const Driver := preload("res://src/rendering/depot_driver.gd")
const Grip := preload("res://src/rendering/depot_grip.gd")
const Sounds := preload("res://src/rendering/depot_sounds.gd")
const Cases := preload("res://src/rendering/cargo_cases.gd")
const Vapour := preload("res://src/rendering/garrison_vapour.gd")
const Studies := preload("res://src/rendering/study_props.gd")
const PARK := Vector3(19.28,0,-71.85)
const TRAVEL := 2.66
const BEGIN := -6.0
const LIFT := [5.0,19.26]
const FINISH := 29.67
const AXIS := -PI/2
var truck := Lorry.new()
var driver := Driver.new(0)
var cases: Array[Node3D] = []
var grips: Array[Grip] = []
var men: Array[Runner] = []
var sounds := Sounds.new()
var clock := BEGIN
var started := false
var done := false
var gate := 0.0
var contacts := Vector2.ZERO
var _before := BEGIN
var _home: Array[Vector3] = []
var _first: Array[Vector3] = []
var _motor: AudioStreamPlayer3D
var _trail := Vapour.new(Vapour.Kind.EXHAUST)
var _halt := false


func build(pair: Array[Runner], shelter: Array) -> void:
	men = pair
	var shop := Cases.new()
	shop.stand(self)
	truck.name = "Delivery"
	truck.position = PARK + Vector3.RIGHT*TRAVEL
	truck.rotation.y = AXIS
	add_child(truck)
	driver.name = "Driver"
	truck.add_child(driver)
	truck.add_child(_trail)
	_trail.position = Vector3(-0.55,0.44,2.73)
	Studies.contact(truck,"ChassisShade",Vector3.ZERO,Vector2(2.42,6.12))
	add_child(sounds)
	for i in 2:
		cases.append(shop.make(self,i==0))
		grips.append(Grip.new(pair[i]))
		_home.append(shelter[i])
		_first.append(Vector3.ZERO)
	reset()


func silence() -> void:
	if is_instance_valid(_motor):
		_motor.stop()
		_motor.queue_free()
		_motor = null
	sounds.silence()
	driver.gait.silence()
	for man in men:
		man.gait.silence()


func reset() -> void:
	silence()
	clock = BEGIN
	_before = clock
	started = false
	done = false
	_halt = false
	gate = 0.0
	contacts = Vector2.ZERO
	truck.open_gate(0)
	truck.open_door(0)
	_vehicle(0.0,-1)
	for i in 2:
		grips[i].reach(Vector3.ZERO,Vector3.ZERO,0)
		_load(i,clock-LIFT[i])
	hide()


# Called only from the active weather process. An interruption freezes the
# payload, wheel angle and both hands. Never try to catch up missed sounds.
func advance(dt: float, ear: Vector3, alert: float) -> bool:
	show()
	if not started:
		if alert >= 0 or ear.z > -60.5 or ear.z < -81.5 or ear.x < -4.5 or ear.x > 11.0:
			return false
		started = true
		for i in 2:
			_first[i] = men[i].position
	if alert>=0 and not _halt:
		silence()
	_halt = alert>=0
	_before = clock
	if not _halt:
		clock += minf(dt,0.10)
	_vehicle(dt,alert)
	if done:
		return false
	gate = smoothstep(2.16,3.83,clock)
	truck.open_gate(gate)
	for i in 2:
		_load(i,clock-LIFT[i])
	for i in 2:
		_porter(i,dt,alert)
	_foley()
	done = clock >= FINISH
	return true


func _vehicle(dt: float, alert: float) -> void:
	var progress := Runner._distance(clock,-5.74,-0.05)
	truck.position.x = PARK.x+(1.0-progress)*TRAVEL
	var speed := 0.0 if _halt else TRAVEL*(Runner._distance(clock+0.01,-5.74,-0.05)-progress)*100
	truck.pose(-TRAVEL*progress,speed)
	driver.pose(clock,dt,alert)
	var running := started and not _halt and clock<0.44
	_trail.visible = running and GameState.graphics_quality()>0
	if _trail.visible:
		_trail.pose(clock-BEGIN,-speed)
	if running:
		if not is_instance_valid(_motor):
			_motor = Sfx.play_at("lorry_roll",truck.to_global(Vector3(0,0.95,-1.92)),0.85,truck)
		if is_instance_valid(_motor):
			var fade := smoothstep(BEGIN,-5.55,clock)*(1.0-smoothstep(-0.30,0.44,clock))
			_motor.volume_db = -6.0+linear_to_db(maxf(0.0001,fade))
			_motor.pitch_scale = 0.72+0.33*speed
	elif is_instance_valid(_motor):
		_motor.stop()
		_motor.queue_free()
		_motor = null


# First slide the case out over the lip. Only turn the ends across the
# gateway once the trailing carrier clears the rear corner of the lorry.
func _load(index: int, age: float) -> void:
	var crate := cases[index]
	var deck := 1.102+Cases.HEIGHT*(1.5-index)
	var bed := truck.body.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,deck,2.52))
	if age<=1.06:
		crate.global_transform = bed
		return
	var pull := Runner._distance(age,1.06,3.16)
	var across := Runner._distance(age,3.02,7.77)
	var turn := smoothstep(4.46,7.35,age)
	var lift := smoothstep(1.04,1.62,age)*(1.0-smoothstep(1.86,2.43,age))
	var lower := smoothstep(7.85,8.75,age)
	var height := lerpf(deck,1.06,smoothstep(2.2,3.26,age))
	height = lerpf(height,Cases.TOP+Cases.HEIGHT*(0.5+index),lower)
	var p := bed.origin.lerp(Vector3(15.57,0,PARK.z),pull)
	p = p.lerp(Cases.BENCH,across)
	var walk := smoothstep(3.21,3.83,age)*(1.0-smoothstep(7.16,7.72,age))
	var pick := Transfer.sample(age,1.04,.42,3.1,GameState.flag("reduce_motion"))
	# The bed is a hard stop, even before the rail clears it.
	p.y = height+maxf(.0,.036-pick.z)*lift+.013*walk*sin(9.26*age)
	crate.position = p
	crate.rotation = Vector3(0,lerpf(AXIS,0,turn),0.015*walk*sin(4.63*age))


func _approach(i: int) -> Vector3:
	var t := clock
	if i==0:
		var wait := Vector3(15.12,0,-73.61)
		var stage := Vector3(15.78,0,PARK.z-0.61)
		return _first[i].lerp(wait,Runner._distance(t,-5.42,-2.36)).lerp(stage,Runner._distance(t,0.05,1.54))
	var bend := Vector3(16.13,0,-75.55)
	var point := _first[i].lerp(bend,Runner._distance(t,-5.91,-2.46))
	point = point.lerp(Vector3(16.04,0,-73.58),Runner._distance(t,-2.44,-1.04))
	return point.lerp(Vector3(15.78,0,PARK.z+0.61),Runner._distance(t,-1.03,1.34))


func _porter(i: int, dt: float, alert: float) -> void:
	var man := men[i]
	man.show()
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var amount := 0.0
	var effort_share := 1.
	var side := -1.0 if i==0 else 1.0
	var intro := clock < LIFT[0]
	var index := 0 if clock<16.45 else 1
	var age: float = clock-LIFT[index]
	var facing := AXIS
	var from := man.position
	var goal := man.position
	var focus := 0.0
	if intro:
		goal = _approach(i)
		a = truck.latch(i)
		b = a
		amount = smoothstep(1.49,2.07,clock)*(1.0-smoothstep(2.90,3.14,clock))
		var z := maxf(3.25,PARK.x-a.x+0.40)
		z = lerpf(z,3.085,smoothstep(3.86,4.92,clock))
		goal.x = lerpf(goal.x,PARK.x-z,smoothstep(1.30,2.00,clock))
		facing += side*0.52*smoothstep(4.11,4.96,clock)
		if clock<1.38 and goal.distance_squared_to(from)>0.000001:
			facing = atan2(from.x-goal.x,from.z-goal.z)
		focus = -0.37*smoothstep(2.27,3.66,clock)
	else:
		var crate := cases[index]
		# Follow the first path in reverse without disturbing the case
		# on the bench. Both men turn before starting the return trip.
		var returning := clock>14.27 and clock<19.26
		var carry_t := age
		if returning:
			carry_t = lerpf(8.0,0.0,Runner._distance(clock,14.54,19.12))
		var full := smoothstep(0.12,0.96,age)*(1.0-smoothstep(8.77,9.23,age))
		amount = full
		# Balance the two rails. The lower hand takes more of the load.
		var airborne := smoothstep(.96,1.35,age)*(1.-smoothstep(8.61,8.84,age))
		var bias := clampf(crate.global_basis.x.y*8.,-.15,.15)
		effort_share = airborne*(.85-side*bias)
		var grip_start := lerpf(0.044,-0.13,smoothstep(1.30,1.92,age))
		a = crate.to_global(Vector3(side*Cases.RAIL,0,grip_start))
		b = crate.to_global(Vector3(side*Cases.RAIL,0,0.152))
		# The soles step round the corner of the crate as it slides out.
		var reach := smoothstep(1.42,2.92,carry_t)
		var forward := smoothstep(4.46,7.35,carry_t)
		var turn := lerpf(AXIS,0,forward)
		var angle := lerpf(0.52,PI/2,reach)
		facing = turn+side*angle
		var pivot := crate.position
		if returning:
			pivot = Vector3(PARK.x-2.52,0,PARK.z).lerp(Vector3(15.57,0,PARK.z),Runner._distance(carry_t,1.06,3.16))
			pivot = pivot.lerp(Cases.BENCH,Runner._distance(carry_t,3.02,7.77))
		var local := Vector3(side*lerpf(0.61,0.92+0.034*forward,reach),0,lerpf(0.565-0.134*smoothstep(1.09,1.58,carry_t),0.01,reach))
		goal = pivot+Basis(Vector3.UP,turn)*local
		goal.y = 0.0
		if returning and goal.distance_squared_to(from)>0.000001:
			var round_trip := smoothstep(14.55,15.10,clock)*(1.0-smoothstep(18.47,19.08,clock))
			facing = lerp_angle(facing,atan2(from.x-goal.x,from.z-goal.z),round_trip)
		if index==1:
			var quit := smoothstep(9.24,10.38,age)
			goal = goal.lerp(_home[i],quit)
			facing = lerp_angle(facing,2.52 if i==0 else 2.15,quit)
		focus = -0.29-0.14*smoothstep(7.45,8.58,age)
	contacts[i] = amount
	man.position = goal
	if not _halt:
		man.rotation.y = rotate_toward(man.rotation.y,facing,dt*4.85)
	var blink := smoothstep(5.15,5.34,alert)*(1.0-smoothstep(5.89,6.45,alert))
	# A high load limits how far the knees can give during an impact.
	var recoil := 0.72*blink*(1.0-amount*smoothstep(1.02,1.38,a.y))
	var effort := maxf(recoil,grips[i].bend(a,b,amount))
	man.gait.brace = Vector4(effort,0,0,0)
	man.gait.look_towards(0.11*side*sin(1.7*clock),focus)
	man.gait._physics_process(dt)
	man._expression(dt,blink,maxf(effort,0.37*amount),0)
	man.gear.advance(dt,man.gait.cycle_fraction(),minf(1,man.gait.speed/1.36),man.gait.speed,false)
	grips[i].reach(a,b,amount,effort_share)


func _cue(time: float, key: StringName, p: Vector3) -> void:
	if _before < time and clock>=time:
		sounds.cue(key,p)


func _foley() -> void:
	_cue(-0.46,&"brake",truck.position)
	_cue(0.62,&"latch",truck.handle(true))
	_cue(2.13,&"latch",truck.latch(0))
	_cue(2.23,&"hinge",truck.gate.global_position)
	_cue(3.78,&"gate",truck.gate.global_position)
	_cue(4.55,&"door",truck.handle(false))
	_cue(8.53,&"lighter",driver._head.global_position)
	for i in 2:
		_cue(LIFT[i]+1.11,&"slide",cases[i].position)
		_cue(LIFT[i]+8.72,&"set",cases[i].position)
