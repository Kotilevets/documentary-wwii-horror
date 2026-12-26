extends Node
## A single crossing in world time. The boy can miss the whole scene.
## The two groups, armour and sound share a clock and stop with the level.
const B := InvasionSequence.Beat
const People := preload("res://src/rendering/village_people.gd")
const Tracks := preload("res://src/rendering/village_tracks.gd")
const Sound := preload("res://src/audio/village_street.gd")
const LAST := 56.0
const WATCH := 0.65
const COS_VIEW := 0.951057  # Within 18 degrees of the centre.
var people: People
var tracks: Tracks
var sound: Sound
var elapsed := -1.0
var tank_time := 0.0
var _attention := 0.0
var _level: LevelBase
var _story: InvasionSequence


func attach(level: LevelBase) -> void:
	name = "Crossing"
	_level = level
	_story = level.get_node("Invasion")
	level.add_child(self)
	preload("res://src/rendering/village_goods.gd").new().attach(level)
	preload("res://src/rendering/village_buildings.gd").new().attach(level)
	people = People.new()
	people.attach(level)
	tracks = Tracks.new()
	tracks.attach(level)
	sound = Sound.new()
	add_child(sound)
	people.pose_at(0.0)
	tracks.pose_at(0.0)


## Called by the level after its normal capture / end-of-act checks.
func advance(delta: float, remembered: bool) -> bool:
	if _story.beat != B.ESCAPE or _level._ending or (elapsed >= LAST and tank_time >= 31.0):
		return false
	var player := _level.player
	if elapsed < 0:
		# The threshold lies between the shut door and the foot of the step.
		if player.global_position.z > 3.48 or player.is_hidden or player.is_input_locked():
			return false
		elapsed = 0.0
	elapsed = minf(elapsed + delta, LAST)
	if tracks.clear_to_move(player.global_position):
		tank_time = minf(tank_time + delta, 31.0)
	tracks.pose_at(tank_time)
	people.pose_at(elapsed)
	var families := people.witnesses()
	sound.advance(elapsed, tank_time, tracks.motor_position(), people.runners(), families)
	if remembered:
		return false
	if player.is_hidden or player.is_input_locked() or player.busy() or player.archive_ui.is_open \
			or _level.fade.modulate.a > .1 or TraumaEcho.showing_in(get_tree()) or not sees_column(families):
		_attention = 0.0
		return false
	_attention += delta
	return _attention >= WATCH


## Guards do not count. A second unoccluded civilian must be in view.
func sees_column(families: Array[Vector3]) -> bool:
	if families.size() < 2:
		return false
	var cam := _level.player.camera
	var eye := cam.get_camera_transform()
	var count := 0
	for head in families:
		var to := head - eye.origin
		if to.length_squared() > 31.0 * 31.0 or -eye.basis.z.dot(to.normalized()) < COS_VIEW:
			continue
		if not cam.is_position_in_frustum(head):
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye.origin, head, 1 | IzbaDoor.DOOR_LAYER)
		if _level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			count += 1
			if count >= 2:
				return true
	return false
