extends Node3D
## Local coordinates, +Z towards the forest. The chassis and both carriers
## are stateless paths. Only gait and the secondary motions integrate dt.
const Seven := preload("res://src/rendering/north_lorry.gd")
const Driver := preload("res://src/rendering/depot_driver.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const Grip := preload("res://src/rendering/depot_grip.gd")
const Post := preload("res://src/rendering/depot_signal.gd")
const Cases := Post.Cases
const Operator := Post.Operator
const Sender := preload("res://src/rendering/mill_operator.gd")
const Vapour := preload("res://src/rendering/garrison_vapour.gd")
const PARK := Vector3(-4.4,0,-0.43)
const BENCH := Vector3(0.56,0,1.10)
const HEIGHT := Post.POST.y
const AXIS := PI/2.0
const STOP := 8.7
const LIFT := 14.0
const REVEAL := 26.25
const END := 50.50
var truck := Seven.new()
var driver := Driver.new(0)
var operator := Sender.new(1)
var men: Array[Runner] = [Runner.new(0),operator]
var grips: Array[Grip] = []
var crate: Node3D
var rig: Cases.Radio.Rig
var contacts := Vector2.ZERO
var gate := 0.0
var lid := 0.0
var _trail := Vapour.new(Vapour.Kind.EXHAUST)
var _last := -1.0


func _ready() -> void:
	truck.name = "Seven"
	add_child(truck)
	truck.rotation.y = AXIS
	driver.name = "Driver"
	truck.add_child(driver)
	truck.add_child(_trail)
	_trail.position = Vector3(-0.55,0.44,2.73)
	Cases.Studies.contact(truck,"ChassisShade",Vector3.ZERO,Vector2(2.42,6.12))
	var stand := Node3D.new()
	stand.name = "Trestle"
	stand.position = BENCH
	add_child(stand)
	var wood := Post.FoldTable.new()
	wood._place(stand,"FoldingTrestle",Vector3.ZERO,35,wood.make)
	stand.get_node("FoldingTrestle").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Cases.Studies.contact(stand,"FootShade",Vector3.ZERO,Vector2(1.38,0.64))
	for i in 2:
		men[i].name = "Porter" if i==0 else "Signalman"
		add_child(men[i])
		if i==0:
			# The porter shares his uniform with a man on duty at the gate.
			preload("res://src/rendering/patrol_roster.gd").finish94(men[i]._head.material_override, "mill_porter")
		grips.append(Grip.new(men[i]))
	crate = Cases.new().make(self,false)
	crate.name = "Case27"
	rig = Cases.Radio.rig(crate)
	operator.connect_set(crate)
	sample(0,0)


func focus() -> Vector3:
	return Cases.dial(crate)


func mouth() -> Vector3:
	return operator._head.to_global(Sender.LIPS)


func silence() -> void:
	for man in men:
		man.gait.silence()
	driver.gait.silence()


func sample(t: float, dt: float) -> void:
	t = clampf(t,0.0,END)
	if is_equal_approx(t,_last):
		return
	var jump := _last<0.0 or t<_last or t-_last>0.25 or dt<=0.0
	if jump:
		silence()
		driver.gait.rest()
		Operator.Arms.clear(driver)
		for man in men:
			man.gait.rest()
			Operator.Arms.clear(man)
	_last = t
	dt = clampf(dt,0.0001,0.10)
	_vehicle(t,dt)
	_load(t-LIFT)
	lid = smoothstep(24.86,REVEAL,t)
	Cases.open(crate,lid)
	for i in 2:
		if i==1 and t>=26.50:
			_radio(t-14.0,dt,jump)
		else:
			_porter(i,t,dt,jump)
	if jump and t<40.0:
		operator.stow()
	if t<26.50:
		rig.extend_rod(0)
		rig.tune(0,0)
		rig.wear(operator._head.global_transform,0.0)


func _vehicle(t: float, dt: float) -> void:
	# Approach at steady speed, then brake over the final 2.35 s.
	var v := (24.0-PARK.x)/(STOP-1.175)
	var brake := clampf((STOP-t)/2.35,0,1)
	var left := v*(maxf(0.0,STOP-2.35-t)+1.175*brake*brake)
	truck.position = PARK + Vector3.RIGHT*left
	truck.travelled = 24.0-truck.position.x
	truck.speed = v*brake
	truck.pose(truck.travelled,truck.speed)
	var lights := 1.0-smoothstep(STOP+0.17,STOP+0.67,t)
	truck._bulbs.emission_energy_multiplier = 1.12*lights
	truck._bulbs.albedo_color = Color(0.08,0.08,0.08).lerp(Color.WHITE,lights)
	driver.pose(t-STOP,dt,-1)
	_trail.visible = t<STOP+0.48 and GameState.graphics_quality()>0
	if _trail.visible:
		_trail.pose(t,truck.speed)
	gate = smoothstep(11.30,12.96,t)
	truck.open_gate(gate)


# Unload parallel to the back of the vehicle. Clear the tailboard and
# rotate the long axis in the lane before stepping around the trestle.
func _load(age: float) -> void:
	var deck := 1.102+Cases.HEIGHT*0.5
	var bed := truck.body.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,deck,2.52))
	if age<=1.06:
		crate.global_transform = bed
		return
	var slide := Runner._distance(age,1.06,3.16)
	var across := Runner._distance(age,3.09,5.48)
	var side_step := Runner._distance(age,5.24,7.15)
	var turn := smoothstep(3.21,5.46,age)
	var lift := Operator._window(age,1.06,1.62,1.86,2.43)
	var height := lerpf(deck,1.129,smoothstep(2.2,3.26,age))
	height = lerpf(height,HEIGHT,smoothstep(7.16,7.72,age))
	var walk := Operator._window(age,3.02,3.66,6.74,7.15)
	var centre := to_local(bed.origin)
	centre.x = lerpf(centre.x,-0.72,slide)
	centre.x = lerpf(centre.x,BENCH.x,across)
	centre.z = lerpf(centre.z,BENCH.z,side_step)
	centre.y = height+0.036*lift+0.009*walk*sin(9.26*age)
	crate.position = centre
	crate.rotation = Vector3(0,AXIS*(1.0-turn),0.013*walk*sin(4.63*age))


func _approach(i: int, t: float) -> Vector3:
	var z := PARK.z+(0.61 if i==0 else -0.61)
	var goal := Vector3(-1.15,0,z)
	if i==0:
		return Vector3(-2.27,0,1.69).lerp(goal,Runner._distance(t,9.23,10.87))
	var start := Vector3(-0.47,0,1.74)
	var turn := Vector3(-0.62,0,0.12)
	return start.lerp(turn,Runner._distance(t,8.05,9.57)).lerp(goal,Runner._distance(t,9.48,10.87))


func _porter(i: int, t: float, dt: float, jump: bool) -> void:
	var man := men[i]
	var side := -1.0 if i==0 else 1.0
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var amount := 0.0
	var facing := AXIS
	var goal := man.position
	var down := 0.0
	var age := t-LIFT
	if age<0:
		goal = _approach(i,t)
		var walk := _approach(i,t+0.09)-_approach(i,t-0.09)
		if walk.length_squared()>0.00001:
			facing = lerp_angle(atan2(-walk.x,-walk.z),AXIS,smoothstep(10.21,10.80,t))
		elif t<9.3:
			facing = atan2(goal.x-truck.position.x,goal.z-PARK.z)
		a = truck.latch(i)
		b = a
		amount = Operator._window(t,10.68,11.22,12.02,12.30)
		var gap := maxf(3.25,to_local(a).x-PARK.x+0.40)
		gap = lerpf(gap,3.085,smoothstep(12.99,13.95,t))
		goal.x = lerpf(goal.x,PARK.x+gap,smoothstep(10.63,11.13,t))
		facing += side*0.52*smoothstep(13.13,13.96,t)
		down = 0.33*smoothstep(11.31,12.70,t)
	else:
		amount = Operator._window(age,0.12,0.96,7.74,8.24)
		var back := lerpf(0.044,-0.13,smoothstep(1.30,1.92,age))
		a = crate.to_global(Vector3(side*Cases.RAIL,0,back))
		b = crate.to_global(Vector3(side*Cases.RAIL,0,0.152))
		var reach := smoothstep(1.42,2.92,age)
		var angle := lerpf(0.52,PI/2,reach)
		facing = crate.rotation.y+side*angle
		var forward := smoothstep(3.21,5.46,age)
		var offset := Vector3(side*lerpf(0.61,0.92+0.034*forward,reach),0,
				lerpf(0.565-0.134*smoothstep(1.09,1.58,age),0.01,reach))
		goal = crate.position+Basis(Vector3.UP,crate.rotation.y)*offset
		goal.y = 0
		down = 0.28+0.14*smoothstep(7.15,7.73,age)
		if i==0:
			var away := Runner._distance(t,22.64,24.07)
			goal = goal.lerp(Vector3(-1.37,0,1.62),away)
			facing = lerp_angle(facing,2.05,Operator._window(t,22.21,22.85,23.89,24.69))
			facing = lerp_angle(facing,-1.31,smoothstep(24.55,25.39,t))
			down *= 1.0-0.83*away
		else:
			var step := Runner._distance(t,22.29,23.11)
			var near := Runner._distance(t,23.11,24.01)
			goal = goal.lerp(BENCH+Vector3(0.85,0,0.491),step)
			goal = goal.lerp(BENCH+Vector3(0.134,0,0.406),near)
			facing = lerp_angle(facing,2.68,Operator._window(t,22.29,22.64,22.93,23.46))
			facing = lerp_angle(facing,0.0,smoothstep(23.41,24.08,t))
			operator._march.backing = age>1.17 and age<5.43
	contacts[i] = amount
	man.position = goal
	if jump:
		man.gait.rest()
	man.rotation.y = facing if jump else rotate_toward(man.rotation.y,facing,dt*4.85)
	var open := Operator._window(t,24.07,24.7,REVEAL,26.49) if i==1 else 0.0
	var effort := maxf(grips[i].bend(a,b,amount),open*lerpf(0.55,0.12,lid))
	man.gait.brace = Vector4(effort,0,0,0)
	man.gait.look_towards(side*0.115*sin(t*1.6),-down)
	man.gait._physics_process(dt)
	man._expression(dt,0,maxf(effort,amount*0.37),0)
	man.gear.advance(dt,man.gait.cycle_fraction(),minf(1,man.gait.speed/1.36),man.gait.speed,false)
	grips[i].reach(a,b,amount)
	if open>0.0:
		operator.contact_error = 0
		operator._reach(false,Cases.handle(crate),-crate.global_basis.x,open)


func _radio(age: float, dt: float, jump: bool) -> void:
	var pull := 0.18*smoothstep(13.5,14.2,age)+0.82*smoothstep(14.2,15.6,age)
	var tuning := Post.Transmission.tune_at(age)
	var signal_level := smoothstep(21.82,22.26,age)*exp(-pow((tuning-0.624)*6.8,2))
	var leave := Runner._distance(age,24.8,25.62)
	var shift := 1.0-smoothstep(12.50,13.32,age)
	var lean := 0.117*Operator._window(age,16.18,16.92,19.96,21.13)
	operator.position = BENCH+Vector3(0.134*shift+lean+0.84*leave,0,0.46-0.054*shift+0.08*sin(PI*leave))
	operator.rotation.y = 0.89*leave
	if jump:
		operator.gait.rest()
	rig.extend_rod(pull)
	rig.tune(tuning,signal_level)
	if age<26.0:
		operator.pose(age,dt,-1,crate,rig)
	else:
		operator.transmit(age+LIFT,dt,crate,rig)
