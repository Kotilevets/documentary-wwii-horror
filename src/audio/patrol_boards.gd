extends Node
## One loose board under several boots still gives only once. The normal
## knock, dust over the cellar and AI hearing stay with Gait and Player.
## Rows match Hamlet._room, numbered from the door towards the far wall.
const PITCH := {3: 1.06, 5: 0.96, 8: 1.09, 11: 0.91, 14: 1.02, 17: 0.97}
const WIDTH := 0.23
const GAP := 0.96
const RECOVERY := 2.8
var _floor: BoardFloor
var _time := 0.0
var _quiet_until := 0.0
var _ready_at: Dictionary[int, float] = {}


static func attach(level: LevelBase) -> void:
	if level.has_node("PatrolBoards"):
		return
	var planks = new()
	planks.name = "PatrolBoards"
	planks._floor = level.get_node("IzbaBoards")
	level.add_child(planks)
	for child in level.get_children():
		var man := child as Enemy
		if man and man.gait and man.gait.body == Gait.Body.HUMAN:
			man.gait.board_response = planks.press.bind(man)


func _physics_process(delta: float) -> void:
	_time += delta


func press(at: Vector3, loud: float, man: Enemy) -> void:
	if _time < _quiet_until or not man.is_visible_in_tree() or not can_process() \
			or Sfx.world_volume <= 0.001 or Perception.is_suppressed():
		return
	var foot := man.gait.boot_contact(at)
	if not _floor.contains(foot):
		return
	var local := _floor.to_local(foot)
	var row := floori((local.z + _floor.size.z * 0.5) / WIDTH)
	if not PITCH.has(row):
		return
	# Five rows stop at the hatch. The two pieces can flex independently.
	var left := -_floor.size.x * 0.5
	var right := -left
	var key := row
	if row >= 5 and row < 10:
		if local.x < -1.08:
			right = -1.08
		elif local.x > -0.12:
			left = -0.12
			key += 20
		else:
			return
	var edge := minf(local.x - left, right - local.x)
	if edge < 0.12 or _time < _ready_at.get(key, 0.0):
		return
	# Close to the nails the board barely moves. Weight in the open
	# span brings out a fuller sound with a slightly lower pitch.
	var flex := smoothstep(0.12, 0.45 * (right - left), edge)
	var gain := lerpf(0.36, 0.84, flex) * lerpf(0.77, 1.0, loud)
	local.y = 0.012
	var source := Sfx.play_at("floor_creak", _floor.to_global(local), gain, self)
	if source:
		source.pitch_scale = lerpf(1.0, source.pitch_scale, 0.33) * float(PITCH[row]) * (1.03 - 0.06 * flex)
		_quiet_until = _time + GAP
		_ready_at[key] = _time + RECOVERY
