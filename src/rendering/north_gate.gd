extends Node3D
## A second duty for the orderly on the far side of the northern fence.
## He stays on the supply route until the street is quiet again.
const Truck := preload("res://src/rendering/north_lorry.gd")
const Runner := preload("res://src/rendering/supply_runner.gd")
const Barrier := preload("res://src/rendering/north_barrier.gd")
const Papers := preload("res://src/rendering/gate_papers.gd")
const Vapour := preload("res://src/rendering/garrison_vapour.gd")
const FINISH := 35.4
var truck := Truck.new()
var delivery := preload("res://src/rendering/dispatch.gd").new()
var bar := Barrier.new()
var papers := Papers.new()
var sounds := preload("res://src/rendering/north_audio.gd").new()
var exhaust := Vapour.new(Vapour.Kind.EXHAUST)
var clock := 0.0
var started := false
var blocked := false
var _guard: Runner
var _level: LevelBase
var _target: GazeTarget
var _beam: OmniLight3D
var _warned := false


func build(level: LevelBase, guard: Runner) -> void:
	_level = level
	_guard = guard
	_target = level.get_node("Seven")
	_beam = level.get_node("Environment/NorthLights")
	bar.name = "Barrier"
	add_child(bar)
	truck.name = "WagonSeven"
	add_child(truck)
	papers.name = "Inspection"
	add_child(papers)
	papers.build(truck,guard)
	truck.add_child(exhaust)
	exhaust.position = Vector3(-0.55,0.44,2.73)
	Runner.Studies.contact(truck,"SevenShade",Vector3.ZERO,Vector2(2.42,6.12))
	add_child(sounds)
	delivery.name = "CourierDetail"
	add_child(delivery)
	delivery.build(level,truck)
	reset()


func silence() -> void:
	sounds.silence()
	delivery.silence()
	preload("res://src/rendering/performance84.gd").guard_mouth(_guard._head,-.1,.0)


func _clear_sight() -> void:
	_target.active = false
	_target.looking = false
	_target.held = 0


func reset() -> void:
	silence()
	_clear_sight()
	_beam.light_energy = 0
	if started:
		_guard.reset()
	started = false
	clock = 0
	blocked = false
	_warned = false
	bar.reset()
	papers.reset()
	delivery.reset()
	truck.drive(0,false)
	truck.hide()
	hide()


func _observe(ear: Vector3) -> void:
	var plate := truck.nearest_mark(ear)
	if plate and _level.heard_seven and not _target.done:
		_target.global_position = plate.global_position
		_target.active = true
	else:
		_clear_sight()


# Check ahead along the actual curve. The truck waits with the arm raised
# if the boy or the street patrol steps out, without altering their paths.
func _in_lane(p: Vector3) -> bool:
	for ahead: float in [0.0,0.42,0.88]:
		var at := Truck.frame_at(Truck.route(clock+ahead)).affine_inverse()*p
		if absf(at.x)<1.55 and at.z>=-3.54 and at.z<0.7:
			return true
	return false


func _obstructed(ear: Vector3) -> bool:
	if clock<Truck.DEPART or clock>=Truck.ARRIVE:
		return false
	if _in_lane(ear):
		return true
	var patrol := _level.get_node("StreetPatrol") as Enemy
	return patrol.visible and _in_lane(patrol.global_position)


func _sent() -> bool:
	if _level.heard_seven:
		return true
	var post := _level.get_node_or_null("FieldScenery/GarrisonWeather/Depot/SignalPost")
	return post!=null and post.clock>=31.05


func advance(dt: float, ear: Vector3, alert: float, clear: bool) -> bool:
	show()
	if alert>=0:
		_clear_sight()
		silence()
		return false
	if not started:
		if not clear or ear.z > -87.0 or ear.z < -100.45 or absf(ear.x)>7.8 or not _sent():
			return false
		started = true
		truck.show()
	if clock>=FINISH:
		delivery.advance(dt,ear)
		_observe(ear)
		return false
	var old := clock
	blocked = _obstructed(ear)
	if not blocked:
		clock = minf(FINISH,clock+minf(dt,0.10))
	elif not _warned:
		_warned = true
		sounds.horn(truck)
	truck.drive(clock,blocked)
	papers.pose(clock,dt,-1)
	if clock>=18.0:
		bar.pose(clock,dt,-1,_guard)
	_observe(ear)
	sounds.advance(old,clock,truck,_guard._head,bar.arm.global_position,papers.paper.global_position)
	var power := smoothstep(0.0,0.61,clock)*(1.0-smoothstep(34.56,35.04,clock))
	_beam.global_position = truck.to_global(Vector3(0,0.87,-3.87))
	_beam.light_energy = power*0.49
	exhaust.visible = GameState.graphics_quality()>0 and clock<35.04
	if exhaust.visible:
		exhaust.pose(clock,truck.speed)
	return true
