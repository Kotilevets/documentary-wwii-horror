extends Node
## One first-act trail. It belongs to the level even with scenery disabled.
## This is visual evidence, separate from hearing and from the dog's scent.
signal contact(at: Vector3, side: float, surface: Vector2)
const Ground := preload("res://src/rendering/step_surface.gd")
const Weather := preload("res://src/rendering/village_weather.gd")
const LIMIT := 32
const RECHECK := 0.18
const REST := 10.0
const GLANCE := 1.48
var soil := Ground.new()
var foot := 1.0
var clock := Vector2.ZERO
var _level: LevelBase
var _story: InvasionSequence
var _marks: Array[Vector3] = []
var _when: Array[Vector2] = []
var _seq := 0


class Reader:
	var next := 0.0
	var last := 0
	var until := 0.0
	var point := Vector3.INF


func attach(level: LevelBase) -> void:
	name = "VillageTrail"
	level.add_child(self)
	_level = level
	_story = level.get_node("Invasion")
	soil.bind(level)
	level.player.earth_step.connect(_contact)
	for child in level.get_children():
		if child is Enemy and child.gait.body == Gait.Body.HUMAN:
			child.read_ground = _read.bind(child, Reader.new())


func _physics_process(dt: float) -> void:
	clock.x += dt
	clock.y += dt * Ground.rain_at(clock.x)


func _contact() -> void:
	var boy := _level.player
	var centre := boy.global_position
	if boy.is_hidden or boy.seized or boy.is_seated or absf(centre.y) > 0.16 or Weather.sheltered(centre):
		return
	var side := foot
	foot = -foot
	var at := centre + boy.global_basis.x * side * 0.081 - boy.global_basis.z * 0.065
	var ground := soil.sample(Vector2(at.x, at.z), Ground.water_at(clock.x))
	at.y = ground.x + 0.003
	contact.emit(at, side, ground)
	if ground.y >= 0.5 or _story.beat != InvasionSequence.Beat.ESCAPE or _level._ending:
		return
	if _marks.size() == LIMIT:
		_marks.pop_front()
		_when.pop_front()
	_marks.append(at)
	_when.append(clock)
	_seq += 1


## Only the recorded point is returned. A look cannot create an alarm,
## mark a hiding place for inspection or replace a sighting or a noise.
func _read(man: Enemy, reader: Reader) -> Vector3:
	if _level._ending or _story.beat != InvasionSequence.Beat.ESCAPE or not man._on_round() \
			or man.view_distance < 0.72 or man.view_angle_deg <= 0.0 or man._watch_left > 0.0 \
			or man.suspicion > 0.0 or man._attention.occupied():
		reader.until = 0.0
		return Vector3.INF
	if clock.x < reader.until:
		return reader.point
	if reader.last == _seq or clock.x < reader.next:
		return Vector3.INF
	reader.next = clock.x + RECHECK
	var threshold := cos(deg_to_rad(man.view_angle_deg * 0.5))
	for i in range(_marks.size() - 1, -1, -1):
		var age := clock - _when[i]
		# The ribs must still be legible. In a downpour this leaves just
		# over five seconds, in a lull at most twelve.
		if age.x > 12.0 or age.x / 90.0 + age.y / 24.0 > 0.28:
			break
		var number := _seq - (_marks.size() - 1 - i)
		if number <= reader.last:
			break
		var point := _marks[i] + Vector3.UP * 0.035
		var to := point - man.global_position
		to.y = 0.0
		var dist := to.length()
		if dist < 0.72 or dist > minf(man.view_distance, 3.2) or -man.global_basis.z.dot(to) < threshold * dist:
			continue
		if not man._can_look_at(point):
			continue
		var light := Stealth.light_at(point)
		if light < 0.28 or dist > lerpf(1.0, 3.2, light):
			continue
		reader.last = _seq
		reader.until = clock.x + GLANCE
		reader.next = clock.x + REST
		reader.point = point
		return point
	return Vector3.INF
