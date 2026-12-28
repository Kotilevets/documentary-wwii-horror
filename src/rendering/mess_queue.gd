extends Node3D
## A small non-combatant detail between the boiler and the shed in Act III.
## One clock drives the hands, food, sound and queue. The street's alarm
## interrupts any part of the serving cycle and returns them to that pose.
const Transfer := preload("res://src/rendering/transfer106.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const Arms := preload("res://src/rendering/mess_arms.gd")
const Utensils := preload("res://src/rendering/mess_tins.gd")
const Street := preload("res://src/rendering/garrison_street.gd")
const COOK := Vector3(12.54,0,-79.98)
const FRONT := Vector3(11.53,0,-79.79)
const NEXT := Vector3(11.56,0,-78.62)
const BREAK := [Vector3(12.49,0,-78.21),Vector3(11.53,0,-78.24)]
const HIDE := [Vector3(12.37,0,-75.21),Vector3(11.48,0,-74.26)]
const GAP := 6.0
const PERIOD := 50.0
const PASS := Vector3(0,1.207,-0.502)
const TALKS := [Vector2(0,0.42),Vector2(2,5.63),Vector2(1,11.06),Vector2(2,12.33),
		Vector2(2,20.14),Vector2(1,21.67),Vector2(1,31.42),Vector2(2,32.81),Vector2(0,43.72)]
const BITES := [[8.0,13.43,17.92,23.14,27.56,33.85,38.85],
		[14.52,17.77,22.17,25.62,29.03,34.80,40.23]]
var men: Array[Runner] = []
var ware := Utensils.new()
var apron := preload("res://src/rendering/cook_apron.gd").new()
var audio := preload("res://src/rendering/mess_sounds.gd").new()
var clock := 0.0
var shelter := Vector2.ZERO
var fill := Vector2.ZERO
var _pot: Vector3
var _before := 0.0
var _alarm := false
var _duck := 0.0
var _shock := 0.0


func build(at: Vector3) -> void:
	_pot = at
	for i in 3:
		var man := Runner.new(i%2)
		man.name = ["Cook","First","Second"][i]
		add_child(man)
		men.append(man)
		if i == 0:
			man.add_child(apron)
			apron.fit(man)
		else:
			var skin := man._head.material_override as ShaderMaterial
			skin.set_shader_parameter(&"grooming", Vector4(23,0.16,0,1) if i == 1 else Vector4(38,0.73,2,0))
			preload("res://src/rendering/patrol_roster.gd").finish94(skin, "queue/"+str(i))
			skin.set_shader_parameter(&"physique", Vector4(-4,1,1,3) if i == 1 else Vector4(4,-2,3,-2))
	add_child(ware)
	ware.equip(men)
	add_child(audio)
	reset()


func silence() -> void:
	audio.silence()
	for man in men:
		man.gait.silence()


func reset() -> void:
	hide()
	silence()
	clock = 0.0
	_alarm = false
	_duck = 0.0
	_shock = 0.0
	fill = Vector2.ZERO
	shelter = Vector2.ZERO
	ware.flow.visible_instance_count = 0
	for i in men.size():
		var man := men[i]
		man.position = [COOK,FRONT,NEXT][i]
		man.rotation.y = [0.54,-1.30,0.0][i]
		man.gait.rest()
		preload("res://src/rendering/performance84.gd").guard_mouth(man._head,-.1,.0)
		Arms.clear(man)


func advance(dt: float, alert: float) -> void:
	show()
	_before = clock
	var stop := alert >= Street.FIRST+0.13 and alert < 16.25
	if stop and not _alarm:
		silence()
	_alarm = stop
	if not stop:
		clock = fposmod(clock+dt, PERIOD)
		if _before > clock:
			_before -= PERIOD
	_duck = smoothstep(0.76,1.23,alert)*(1.0-smoothstep(15.48,16.25,alert))
	_shock = maxf(_window(alert,0.76,0.87,0.98,1.42),_window(alert,5.19,5.34,5.90,6.52))
	for j in 2:
		_diner(j,dt,alert)
	_serve(dt)


static func _window(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))


func _crossed(t: float) -> bool:
	return not _alarm and _before < t and clock >= t


func _pose(index: int, dt: float, yaw: float, glance: Vector2, bend: float, bite := 0.0) -> void:
	var man := men[index]
	man.rotation.y = rotate_toward(man.rotation.y,yaw,dt*5.7)
	var speech := 0.0
	for cue: Vector2 in TALKS:
		if int(cue.x) == index:
			if _crossed(cue.y):
				audio.cue(&"talk",man._head.global_position,index)
			var age := clock-cue.y
			speech += _window(age,0,0.076,0.82,1.04)*(0.47+0.23*sin(22*age)+0.23*cos(33*age))
	if _alarm:
		speech = 0.0
		bite = 0.0
		glance = glance.lerp(Vector2(0.26*sin(man._blink*2.0),-0.18),_duck)
	man.gait.brace = Vector4(bend,0,0,0)
	man.gait.look_towards(glance.x,glance.y-0.096*speech)
	man.gait._physics_process(dt)
	man._expression(dt,_shock,bend,glance.x)
	preload("res://src/rendering/performance84.gd").guard_mouth(man._head,clock,maxf(speech,bite))
	man.gear.advance(dt,man.gait.cycle_fraction(),minf(1,man.gait.speed/1.36),man.gait.speed,false)


func _serve(dt: float) -> void:
	var cook := men[0]
	var j := 0 if clock < GAP else 1
	var t := clock-j*GAP
	var lift := _window(t,1.05,1.73,4.03,4.84)
	var reach := _window(t,1.59,2.50,3.35,4.33)
	var scoop := _window(t,0.42,1.04,3.27,3.78)
	var tilt := _window(t,2.33,2.72,3.13,3.57)
	var stir := Vector3(0.104*cos(2.62*clock),0,0.066*sin(2.62*clock))
	var dip := _pot + Vector3(0,-0.046,0.145)+stir
	var bowl := ware.tins[j].global_position
	var tip := Vector3(12.104,1.44,-79.92)
	var centre := dip.lerp(tip,reach)
	centre.y += 0.235*lift*(1.0-reach)
	centre.x -= 0.145*sin(reach*PI)
	var turn := 0.54+1.23*reach
	var lean := lerpf(0.13-0.11*lift,0.8,_duck)+0.19*_shock
	_pose(0,dt,turn,Vector2(-0.15+reach*0.52,-0.36+0.25*reach),lean)
	apron.update_pose()
	# Leave the ladle hooked on the boiler rim while the cook ducks.
	var release := smoothstep(0.0,0.82,_duck)
	centre = centre.lerp(_pot+Vector3(0.123,-0.04,0.184),release)
	var guide := Vector3(12.48,1.50,-80.386).lerp(Vector3(12.42,1.54,-80.31),reach)
	guide.y += 0.094*lift*(1.0-reach)
	var grip := ware.ladle(centre,1.15*tilt*(1.0-release),guide,scoop*(1.0-release))
	Arms.reach(cook,true,cook.to_local(grip),cook.basis.transposed()*ware.shaft.basis.y,1.0-_duck,1.,1.,.021)
	Arms.reach(cook,false,Vector3(-0.185,1.264,-0.397),Vector3.UP,0.81*(1.0-_duck))
	ware.pour(t-2.55 if not _alarm else -1.0, bowl.y+ware.meals[j].position.y)
	if _crossed(j*GAP+0.81):
		audio.cue(&"scoop",centre)
	if _crossed(j*GAP+2.55):
		audio.cue(&"pour",bowl)
	if _crossed(j*GAP+3.46):
		audio.cue(&"tin",bowl,j+1)


func _diner(j: int, dt: float, alert: float) -> void:
	var man := men[j+1]
	var t := clock-j*GAP
	var enter := Runner._distance(clock,4.91,6.12) if j == 1 else 1.0
	var leave := Runner._distance(t,4.12,6.56)
	var home := Runner._distance(clock,45.46,48.91)
	var point := NEXT.lerp(FRONT,enter)
	var progress := leave*(1.0-home) if j == 0 else leave
	var place: Vector3 = BREAK[j]
	point = point.lerp(place,progress)
	if j == 0:
		# The first man passes to his right before the next advances.
		point.x += 0.223*sin(PI*progress)
		point.z -= 0.107*sin(PI*progress)

	var heading := lerp_angle(0.0,-1.30,smoothstep(0.54,1.0,enter))
	var walk := -2.54 if j == 0 else -PI
	heading = lerp_angle(heading,walk,smoothstep(3.75,4.63,t))
	heading = lerp_angle(heading,1.27 if j == 0 else -1.27,smoothstep(6.11,6.85,t))
	if j == 1:
		point = point.lerp(NEXT,home)
		heading = lerp_angle(heading,0.0,smoothstep(44.86,47.42,clock))
	else:
		heading = lerp_angle(heading,0.27,smoothstep(44.86,45.79,clock))
		heading = lerp_angle(heading,-1.30,smoothstep(48.28,49.34,clock))
	var start := 1.44 if j == 0 else 1.06
	var back := 10.06 if j == 0 else 10.72
	var length := point.distance_to(HIDE[j])
	# Use the actual distance to cover. A late alarm can find either
	# man anywhere between the kettle and the corner of the shed.
	var dash := Runner._distance(alert,start,start+length/2.83)
	var return_time := back+length/1.26
	var rush := dash-Runner._distance(alert,back,return_time)
	shelter[j] = rush
	man.position = point.lerp(HIDE[j],rush)
	if j == 0:
		man.position.x += (12.50-point.x)*0.28*sin(PI*rush)
	var away := atan2(point.x-HIDE[j].x,point.z-HIDE[j].z)
	var turn := smoothstep(start-0.27,start+0.07,alert)
	var sheltering := smoothstep(0.83,1.0,rush)
	var retreat := lerp_angle(away,0.87 if j == 0 else -0.75,sheltering)
	retreat = lerp_angle(retreat,away-PI,smoothstep(back-0.54,back+0.09,alert))
	heading = lerp_angle(heading,retreat,turn*(1.0-smoothstep(return_time-0.18,return_time+0.52,alert)))
	var bend := _duck*(0.25+0.53*sheltering)+_shock*0.21
	var spoon := 0.0
	var eat := 0.0
	var used := 0.0
	for bite: float in BITES[j]:
		var age := clock-bite
		spoon += _window(age,-0.32,0.10,1.62,2.13)
		eat += _window(age,0.21,0.87,1.14,1.84)
		used += 0.135*smoothstep(0,0.24,age)
		if _crossed(bite+0.057):
			audio.cue(&"spoon",man.global_position+Vector3.UP*1.25,j+1)
	var glance := Vector2(-0.15 if j == 0 else 0.23,-0.12+0.063*sin(clock*1.29))
	glance = glance.lerp(Vector2(0,-0.39+0.21*eat),spoon)
	_pose(j+1,dt,heading,glance,bend,eat*eat*0.65)
	var handoff := _window(t,1.01,2.08,3.54,4.0)
	var level := smoothstep(2.69,3.34,t)*(1.0-used)*(1.0-smoothstep(43,44.4,clock))
	fill[j] = level
	var bob := man.gait._visual.position.y-man.gait._visual_rest.y
	var carry := Vector3(-0.056,1.122+bob*0.49,-0.326)
	var tin := ware.tins[j]
	tin.position = carry.lerp(PASS,handoff).lerp(Vector3(-0.015,1.303,-0.331),spoon)
	tin.position = tin.position.lerp(Vector3(-0.05,1.15+bob*0.75-0.075*bend,-0.36),_duck)
	var pour := Transfer.sample(t,2.69,.65,.32,GameState.flag("reduce_motion"))
	tin.position.y -= pour.z*(1.-_duck)
	ware.meals[j].visible = level > 0.01
	ware.meals[j].position.y = lerpf(-0.107,-0.018,level)
	Arms.reach(man,false,tin.position+Utensils.HANDLE,Vector3.FORWARD,1.,1.,.36+.64*level,.019)
	_spoon(j,spoon,eat,bob,bend)


func _spoon(j: int, dip: float, eat: float, bob: float, bend: float) -> void:
	var man := men[j+1]
	var spoon := ware.spoons[j]
	var ready := Vector3(0.196,1.077+bob-0.042*bend,-0.329)
	var meal := ware.meals[j]
	var target := ware.tins[j].position + Vector3(0.033,maxf(-0.046,meal.position.y),0)
	var lips := man.to_local(man._head.to_global(Vector3(0,-0.044,-0.118)))
	var tip := target.lerp(lips,eat)
	tip.y += 0.091*sin(PI*eat)
	var axis := Vector3(-0.65,-0.42,-0.58).lerp(Vector3(-0.76,0.23,0.63),eat).normalized()
	var weight := dip*(1.0-_duck)
	axis = Vector3(-0.23,0.93,-0.13).slerp(axis,weight).normalized()
	var grip := ready.lerp(tip-axis*Utensils.SPOON,weight)
	var sideways := axis.cross(Vector3.UP).normalized()
	spoon.basis = Basis(sideways,axis,sideways.cross(axis))
	spoon.position = grip
	Arms.reach(man,true,grip,axis,1.0,1.,1.,.011)
