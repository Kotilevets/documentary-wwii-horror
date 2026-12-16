class_name AmbienceBed
extends Node
## A looped sound bed for a whole level, not positional: the wind outside
## (docs/ARCHITECTURE.md, "Звук из укрытия и ветер"). It plays on the World
## bus, so a hiding place muffles it like everything else; inside a house
## (a BoardFloor under the boy) it drops by `indoor_db`. LevelBase adds one
## unless the level says otherwise (the dream is silent).

@export var sound_id: String = "wind"
## Added to the bank's volume_db: a level can be windier than another.
@export var gain_db: float = 0.0
@export var indoor_db: float = -12.0
## dB per second the bed follows him in and out of a house.
@export var fade_rate: float = 10.0

var player: AudioStreamPlayer
# Independent clock, randomness and scene ownership. Nothing here goes
# into the stimulus system and the sounds never follow the camera.
var _random := RandomNumberGenerator.new()
var _event_wait := 0.0
var _remaining_steps := 0
var _next_foot := Vector3.ZERO
var _stride := Vector3.ZERO
var _act := -1


func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.name = "Bed"
	player.stream = Sfx.stream_for(sound_id)
	player.bus = Sfx.WORLD_BUS
	player.volume_db = target_db()
	add_child(player)
	if player.stream != null:
		player.play()
	_act = GameState.act_index(get_parent().scene_file_path)
	_event_wait = _random.randf_range(14.0, 27.0)
	# Keep Movie Maker and automated timing probes deterministic. The
	# exercise in tools/check_score.gd calls the same event functions.
	set_physics_process(_act >= 0 and not Player.is_scripted_run())


func target_db() -> float:
	return Sfx.volume_of(sound_id) + gain_db + (indoor_db if indoors() else 0.0)


## The boy stands (or hides) under a roof: on a board floor.
func indoors() -> bool:
	var p := Stealth.player as Node3D
	return p != null and p.is_inside_tree() \
			and BoardFloor.at(get_tree(), p.global_position + Vector3.UP * 0.05) != null


func _process(delta: float) -> void:
	player.volume_db = move_toward(player.volume_db, target_db(), fade_rate * delta)


func _physics_process(delta: float) -> void:
	_event_wait -= delta
	if _event_wait > 0.0:
		return
	var level := get_parent() as LevelBase
	if not _quiet(level):
		_remaining_steps = 0
		_event_wait = _random.randf_range(5.0, 9.0)
		return
	if _remaining_steps > 0:
		_footfall()
		return
	var boy := level.player
	var boards := BoardFloor.at(get_tree(), boy.global_position + Vector3.UP * 0.05)
	if boards != null:
		var door := level.get_node_or_null("IzbaA/Door") as Node3D
		if door != null and door.global_position.distance_to(boy.global_position) < 8.0 and _random.randf() < 0.5:
			_play("door_creak", door.global_position + Vector3.UP, 0.29)
		else:
			var corner := Vector3(boards.size.x * 0.38, 0.06, boards.size.z * 0.35)
			if _random.randf() < 0.5:
				corner.x = -corner.x
			_play("floor_creak", boards.to_global(corner), 0.31)
		_rest()
		return
	# Side and distance are picked only once per episode. If the
	# listener turns round between two steps the source stays put.
	var side := -1.0 if _random.randf() < 0.5 else 1.0
	var right := boy.global_transform.basis.x
	var direction := right.rotated(Vector3.UP, _random.randf_range(-0.9, 0.9)) * side
	if _random.randf() < 0.46:
		_play("hay_rustle", boy.global_position + direction * _random.randf_range(4.0, 7.5), 0.32)
		_rest()
	else:
		_begin_steps(boy.global_position, direction)
		_footfall()


func _quiet(level: LevelBase) -> bool:
	if level == null or get_tree().paused or not level.echo_allowed() or level._in_forest:
		return false
	var boy := level.player
	if not is_instance_valid(boy) or boy.is_hidden or boy.is_seated or boy.is_input_locked() or boy.busy():
		return false
	if Perception.in_safe_zone() or TraumaEcho.running_in(get_tree()) or PanicSystem.level >= 0.5:
		return false
	if boy.breath != null and (boy.breath.holding or boy.breath.nearest_enemy_distance() < 12.0):
		return false
	if _act == 0:
		var story := level.get_node_or_null("Invasion") as InvasionSequence
		if story == null or story.beat != InvasionSequence.Beat.ESCAPE:
			return false
	if _act == 2 and level.call("guide_stage") != "GARRISON":
		return false
	return not level._pursued()


func _begin_steps(origin: Vector3, direction: Vector3) -> void:
	_remaining_steps = _random.randi_range(2, 3)
	_next_foot = origin + direction * _random.randf_range(11.0, 16.0)
	_stride = direction.rotated(Vector3.UP, _random.randf_range(-0.6, 0.6)) * 0.8


func _footfall() -> void:
	_play("step_boot", _next_foot, 0.36)
	_next_foot += _stride
	_remaining_steps -= 1
	if _remaining_steps > 0:
		_event_wait = _random.randf_range(0.52, 0.78)
	else:
		_rest()


func _play(id: String, at: Vector3, gain: float) -> void:
	Sfx.play_at(id, at, gain, self)


func _rest() -> void:
	_event_wait = _random.randf_range(23.0, 47.0)
