extends Node3D
## Two unarmed storemen in the fenced depot. They use the supply detail's
## rig and boots, but are never enemies, obstacles or observation targets.
const Runner := preload("res://src/rendering/supply_runner.gd")
const Awning := preload("res://src/rendering/depot_awning.gd")
const Unload := preload("res://src/rendering/depot_load.gd")
const FROM := [Vector3(17.80,0,-73.26), Vector3(21.83,0,-74.65)]
const TO := [Vector3(13.78,0,-75.39), Vector3(16.19,0,-75.40)]
const INBOUND := [3.78,3.54]
const OUTBOUND := [5.26,4.87]
var awning := Awning.new()
var delivery := Unload.new()
var receipt := preload("res://src/rendering/depot_receipt.gd").new()
var post := preload("res://src/rendering/depot_signal.gd").new()
var men: Array[Runner] = []
var amount := Vector2.ZERO
var seeking := false
var _wait := Vector2.ZERO
var _level: LevelBase


func build(level: LevelBase) -> void:
	_level = level
	awning.name = "DepotAwning"
	add_child(awning)
	for i in 2:
		var man := Runner.new(i)
		man.name = "Storeman%d" % (i+1)
		add_child(man)
		var skin := man._head.material_override as ShaderMaterial
		skin.set_shader_parameter(&"physique", Vector4(-2,3,4,0) if i == 0 else Vector4(2,-4,-1,4))
		skin.set_shader_parameter(&"grooming", Vector4(39,0.64,-1,0) if i == 0 else Vector4(22,0.23,1,-1))
		preload("res://src/rendering/patrol_roster.gd").finish94(skin, "loaders/"+str(i))
		men.append(man)
	delivery.name = "Unloading"
	add_child(delivery)
	delivery.build(men,TO)
	receipt.name = "Receipt"
	add_child(receipt)
	receipt.build(level,delivery)
	post.name = "SignalPost"
	add_child(post)
	post.build(receipt,delivery)
	reset()


func reset() -> void:
	post.reset()
	receipt.reset()
	delivery.reset()
	amount = Vector2.ZERO
	_wait = Vector2.ZERO
	seeking = false
	for i in men.size():
		var man := men[i]
		man.position = FROM[i]
		man.rotation.y = 1.17 if i == 0 else 0.53
		man.gait.silence()
		man.gait.rest()
		man._expression(0.0,0.0,0.0,0.0)
		man.gear.advance(0.0,0.0,0.0,0.0,true)


func visible_on_duty() -> bool:
	return _level.guide_stage() == "GARRISON" and not _level._ending


func configure(moving: bool) -> void:
	delivery.visible = moving and visible_on_duty()
	receipt.visible = delivery.visible
	post.visible = delivery.visible
	for man in men:
		man.visible = moving and visible_on_duty()
	if not moving:
		reset()


func advance(dt: float, rain: float, alert: float, in_street := true) -> void:
	if not visible_on_duty():
		if men[0].visible or delivery.visible:
			reset()
			for man in men:
				man.hide()
		return
	if in_street:
		receipt.show()
		post.show()
	if in_street and delivery.advance(dt,_level.player.global_position,alert):
		if delivery.done:
			amount = Vector2.ONE
			seeking = true
			_wait = Vector2(2.48,0.85)
		return
	if in_street and delivery.done:
		var busy := receipt.advance(dt,alert)
		if not busy:
			busy = post.advance(dt,alert)
		# The instrument is part of the load. Sample its final transform
		# once, even during the handoff or after the porters have left.
		receipt.observe(_level.player.global_position)
		if busy:
			return
	# Different thresholds keep the men under the canvas during a lull.
	if not seeking and rain >= 0.56:
		seeking = true
		_wait = Vector2(0.51,1.66)
	elif seeking and rain < 0.23:
		seeking = false
		_wait = Vector2(2.48,0.85)
	for i in 2:
		var man := men[i]
		man.show()
		_wait[i] = maxf(0.0,_wait[i]-dt)
		if _wait[i] <= 0.0:
			var duration: float = INBOUND[i] if seeking else OUTBOUND[i]
			amount[i] = move_toward(amount[i],1.0 if seeking else 0.0,dt/duration)
		_pose(i,dt,rain,alert)


func _pose(i: int, dt: float, rain: float, alert: float) -> void:
	var man := men[i]
	var start: Vector3 = FROM[i]
	var end: Vector3 = TO[i]
	var phase := amount[i]
	var d := Runner._distance(phase,0.0,1.0)
	man.position = start.lerp(end,d)
	if i==0:
		# Step round the open end of the workbench on the way to shelter.
		man.position.z += 0.48*smoothstep(0.39,0.79,d)*(1.0-smoothstep(0.84,1.0,d))
	var facing := atan2(start.x-end.x,start.z-end.z)
	# Turn before stepping off. Wait for the trailing heel to clear the
	# canvas post before turning to look back towards the road.
	var rise := smoothstep(0.0,0.13,phase)
	var back := smoothstep(0.87,1.0,phase)
	var goal := lerp_angle(1.17 if i == 0 else 0.53, facing if seeking else facing-PI, rise)
	goal = lerp_angle(goal,2.52 if i == 0 else 2.15,back)
	man.rotation.y = rotate_toward(man.rotation.y,goal,dt*5.45)
	var walk := rise * (1.0-back)
	var shelter := smoothstep(0.83,0.99,phase)
	var flinch := smoothstep(5.15,5.38,alert)*(1.0-smoothstep(5.94,6.54,alert))
	var effort := rain * (1.0-shelter) * (0.18 + 0.19*walk)
	var watch := 0.28*sin(man._blink*1.15)*shelter
	man.gait.brace = Vector4(maxf(effort,0.74*flinch),flinch,0,0)
	man.gait.look_towards(watch,-0.17*walk+0.12*shelter)
	man.gait._physics_process(dt)
	man._expression(dt,maxf(0.25*effort,flinch),effort,watch)
	man.gear.advance(dt,man.gait.cycle_fraction(),minf(1,man.gait.speed/1.36),man.gait.speed,false)
