class_name Dog
extends Enemy
## German shepherd with a handler (CLAUDE.md, 3: "лай овчарок").
## Follows the handler; hears better than people and smells the player,
## also inside a hiding spot (less through a cellar than through hay).
## When it finds the player it barks: the bark scares the player and calls
## every soldier in range to the spot, and a soldier who reaches an occupied
## hiding spot pulls the player out. A dog that reaches a visible player bites
## (caught), like a soldier.
## The dog also picks up the player's trail (Stealth.scent_trail): it follows
## it from older steps to newer ones, sniffing; it whines, and barks
## trail_first_bark s after picking it up (docs/ARCHITECTURE.md, "Нюхает и
## скулит"), then barks now and then, and the handler follows the barking.
## The trail goes cold after Stealth.SCENT_LIFETIME.

@export var handler: Enemy
@export var smell_radius: float = 4.5
@export var bark_interval: float = 1.3
@export var alarm_radius: float = 25.0
@export var heel_distance: float = 1.6
## How close to a trail point the nose has to pass.
@export var trail_pickup_radius: float = 1.6
## A drop of blood (Wound) is picked up from this far: a bleeding boy is
## tracked from well off his path (docs/ARCHITECTURE.md, "Рана и бинт").
@export var blood_pickup_radius: float = 10.0
## Seconds between barks while following a trail.
@export var trail_bark_interval: float = 4.0
## Seconds from picking up a trail to its first bark: a sniff at once, a
## whine WHINE_LEAD before the bark (docs/ARCHITECTURE.md, "Нюхает и
## скулит"). Never less than WHINE_LEAD + SNIFF_LEN (first_bark_delay), or the
## whine would run into the sniff.
@export var trail_first_bark: float = 1.3
## Seconds between sniffs while the nose is on a trail.
@export var trail_sniff_every: float = 1.0

var barks: int = 0
var _bark_cooldown := 0.0
var _scent_spot: HideSpot = null
## Number of the trail point being followed; < 0 when not tracking.
var trail_seq: int = -1
## The last point of the last trail followed to its end: it and anything
## older are not picked up again (else at the end of a trail the dog would
## pick its last point up every other frame, barking, till it went cold).
var _trail_end_seq := -1
## Where the point being followed lies.
var _trail_pos := Vector3.ZERO
## Two points of a trail farther apart than this: the scent breaks there.
## (Blood outlives the steps between drops, so the next live point after an
## old drop may be a step of a walk much later and far off.)
const MAX_TRAIL_GAP := 3.0
var _trail_bark := 0.0
## The whine starts this long before the first bark of a trail (the whine is
## 0.5 s: it ends 0.1 s before the bark).
const WHINE_LEAD := 0.6
## A sniff runs this long (placeholder 0.62 s, up to 0.67 s at the lowest
## pitch Sfx gives it; raise it for a longer recording): one that would run
## into a whine or a bark is left out.
const SNIFF_LEN := 0.7
## No sniff sooner than this after a bark starts (the bark is 0.5 s, up to
## 0.54 s).
const SNIFF_AFTER_BARK := 0.6
## Where the sounds come from: the nose near the ground (the sniff behind the
## corner is at 0.45 too), the throat (the bark is at 0.6).
const NOSE := 0.45
const THROAT := 0.6
## Seconds to the first bark of the trail just picked up; < 0 - none due.
var _first_bark_in := -1.0
## Seconds to the next sniff on the trail.
var _sniff_in := 0.0

## Sweep close to the last genuine step while the ordinary search runs.
## No extra time on the route and no access to the boy's current position.
const CAST_SECONDS := 2.8
const SWEEP := 0.53
var cast_left := 0.0
var expression := preload("res://src/ai/shepherd_attention.gd").new()
var team := preload("res://src/ai/shepherd_team.gd").new()
@onready var _road := get_parent().get_node_or_null("Road") as CSGBox3D


func casting() -> bool:
	return cast_left > 0.0 and state == State.SEARCH and _cause == "trail" and trail_seq < 0 \
			and not passive and not hold_position and not has_script_route() and not _caught \
			and _first_bark_in < 0.0 and _bark_cooldown <= bark_interval - SNIFF_AFTER_BARK


func cast_yaw() -> float:
	var t := 1.0 - cast_left / CAST_SECONDS
	return SWEEP * sin(TAU * (1.55 * t - 0.03))


## A nose swung out in front can pick up the first new step just to one
## side. The probe is independent of mesh, quality and reduced motion.
func _cast_near() -> Dictionary:
	if not casting() or trail_pickup_radius <= 0.0:
		return {}
	var reach := minf(0.7, trail_pickup_radius * 0.45)
	var at := global_position + Vector3.UP * 0.11
	var probe := at - global_basis.z.rotated(Vector3.UP, cast_yaw()) * reach
	var point := Stealth.freshest_scent_near(probe, trail_pickup_radius * 0.78)
	if point.is_empty() or int(point.seq) <= _trail_end_seq or point.get("blood", false) or point.get("into", false):
		return {}
	var end: Vector3 = point.pos
	if end.distance_to(_trail_pos) > MAX_TRAIL_GAP:
		return {}
	var ray := PhysicsRayQueryParameters3D.create(at, end + Vector3.UP * 0.11, 1 | IzbaDoor.DOOR_LAYER)
	ray.exclude = [get_rid()]
	return point if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else {}


func _heard(point: Vector3, muffled: bool) -> void:
	expression.hear(point, muffled)
	if not muffled:
		cast_left = 0.0


func _advance_cast(delta: float) -> void:
	if cast_left <= 0.0:
		return
	if _cause != "trail" or _caught or passive or hold_position or has_script_route() \
			or state not in [State.SUSPICIOUS, State.SEARCH] or global_position.distance_to(_trail_pos) > 0.9:
		cast_left = 0.0
	elif casting():
		cast_left = maxf(0.0, cast_left - delta)


func _ready() -> void:
	super()
	expression.bind(visual)
	sound_located.connect(_heard)
	# A shut door stops a dog: it cannot open one (IzbaDoor opens for men
	# only), so it waits at the leaf until a man opens or kicks it in
	# (docs/ARCHITECTURE.md, "Дверь избы").
	collision_mask |= IzbaDoor.DOOR_LAYER


## The collision sphere in dog.tscn ends 5 cm above its origin. Keep
## the pad and shader on the visible surface without moving that sphere.
func _update_visual_params() -> void:
	var p := global_position
	var offset := 0.05 if is_on_floor() else 0.0
	if _road != null and p.y >= -0.07 and p.y <= 0.02:
		var local := _road.to_local(p)
		if absf(local.x) < _road.size.x * 0.5 and absf(local.z) < _road.size.z * 0.5:
			offset = _road.size.y * 0.5 - local.y
	gait.set_footing(offset)
	super()


func _exit_tree() -> void:
	team.detach()


func stand_down() -> void:
	team.clear()
	super()


func _apply_kind() -> void:
	pass  # the dog has its own model


func _speak(_delta: float) -> void:
	pass


func _on_alerted() -> void:
	bark()


## Off its handler's heel to go and look: no heel to turn on and no stop -
## its nose leads it (docs/ARCHITECTURE.md, "Идёт посмотреть и бросил
## искать"). Its sign is its bark. No sniff here: a sniff means its nose is
## on the ground (behind the corner, on a trail - _trail_sounds); to a sound
## its ears lead it.
func _on_went_to_look() -> void:
	pass


## Back to heel after a search: no sound of its own (its paws trot back).
func _on_gave_up() -> void:
	pass


func _gait_body() -> Gait.Body:
	return Gait.Body.DOG


## A dog smells; it does not look behind stoves or open wardrobes.
func checks_hiding_spots() -> bool:
	return false


func _physics_process(delta: float) -> void:
	_bark_cooldown -= delta
	if not _caught and not passive:
		smell(delta)
		_follow_trail(delta)
		_trail_sounds(delta)
	super(delta)
	if not _caught and not passive and (state == State.ALERT or (state != State.PATROL and suspicion >= 0.7)):
		bark()
	_advance_cast(delta)
	team.advance(self, delta)
	expression.advance(self, delta)


## Scent of the player within smell_radius, reduced by the hiding spot.
func smell(delta: float) -> void:
	var p := Stealth.player as Player
	if p == null:
		return
	var radius := smell_radius
	var spot: HideSpot = p.current_hide_spot if p.is_hidden else null
	if spot != null:
		radius *= 1.0 - spot.scent_blocking
	if global_position.distance_to(p.global_position) < radius:
		suspicion = minf(suspicion + 1.2 * delta, 1.0)
		cast_left = 0.0
		_cause = "scent"
		last_known = p.global_position
		_scent_spot = spot


## Picks up the trail, walks it point by point (SUSPICIOUS -> the point ->
## the next one) and barks every trail_bark_interval seconds.
func _follow_trail(delta: float) -> void:
	if state == State.ALERT:
		return
	if trail_seq < 0:
		var pt := Stealth.freshest_scent_near(global_position, trail_pickup_radius)
		if pt.is_empty() or int(pt["seq"]) <= _trail_end_seq:
			pt = Stealth.blood_near(global_position, blood_pickup_radius)
		if (pt.is_empty() or int(pt["seq"]) <= _trail_end_seq) and casting():
			pt = _cast_near()
		if pt.is_empty() or int(pt["seq"]) <= _trail_end_seq:
			return
		# Start from the oldest live point nearby so the trail leads forward.
		cast_left = 0.0
		trail_seq = int(pt["seq"]) - 1
		_trail_pos = pt["pos"]
		# Nose first (docs/ARCHITECTURE.md, "Нюхает и скулит"): a sniff now,
		# a whine, the first bark first_bark_delay() on (_trail_sounds); until
		# 09.12.2026 it barked on this frame. Picked up again before that
		# bark, the bark is not put off and there is no second whine.
		_trail_bark = first_bark_delay() + trail_bark_interval
		if _first_bark_in < 0.0:
			_first_bark_in = first_bark_delay()
			_sniff_in = 0.0
	if state == State.SEARCH or state == State.PATROL \
			or global_position.distance_to(last_known) < 0.6:
		var next := Stealth.scent_after(trail_seq)
		var at: Vector3 = next.get("pos", _trail_pos)
		# Into a hiding place (Stealth.scent_into) the trail never breaks.
		if next.is_empty() or (not next.get("into", false)
				and Vector2(at.x - _trail_pos.x, at.z - _trail_pos.z).length() > MAX_TRAIL_GAP):
			if _cause == "trail" and global_position.distance_to(_trail_pos) <= 0.61 \
					and not hold_position and not has_script_route():
				cast_left = CAST_SECONDS
			_trail_end_seq = trail_seq  # the trail ends, went cold or breaks off
			trail_seq = -1
			return
		trail_seq = int(next["seq"])
		_trail_pos = at
		last_known = at
		suspicion = maxf(suspicion, SUSPICIOUS_AT + 0.1)
		_cause = "trail"
		_set_state(State.SUSPICIOUS)
	_trail_bark -= delta
	if _trail_bark <= 0.0:
		_trail_bark = trail_bark_interval
		_bark_cooldown = 0.0
		bark()


## Seconds from picking up a trail to its first bark: trail_first_bark, but
## room for a whole sniff before the whine.
func first_bark_delay() -> float:
	return maxf(trail_first_bark, WHINE_LEAD + SNIFF_LEN)


## The trail heard before the bark (docs/ARCHITECTURE.md, "Нюхает и
## скулит"): a sniff at once and every trail_sniff_every s while the nose is
## on it, never into a whine or a bark; a whine WHINE_LEAD before the first
## bark, which comes first_bark_delay() after the pickup even if the trail ran
## out sooner (a short trail is still barked). Sounds of the world from the
## dog itself (its children), never Stealth: nobody comes to a sniff or a
## whine, only to the bark.
func _trail_sounds(delta: float) -> void:
	if state == State.ALERT:
		_first_bark_in = -1.0  # it has him: _on_alerted barked, nothing pending
		return
	if trail_seq >= 0:
		_sniff_in -= delta
		var clear := _trail_bark > SNIFF_LEN and (_first_bark_in < 0.0 or _first_bark_in >= WHINE_LEAD + SNIFF_LEN)
		if _sniff_in <= 0.0 and clear and _bark_cooldown <= bark_interval - SNIFF_AFTER_BARK:
			_sniff_in = trail_sniff_every
			expression.sniff()
			Sfx.play_at("dog_sniff", global_position + Vector3.UP * NOSE, 1.0, self)
	if _first_bark_in < 0.0:
		return
	var was := _first_bark_in
	_first_bark_in -= delta
	if was > WHINE_LEAD and _first_bark_in <= WHINE_LEAD:
		Sfx.play_at("dog_whine", global_position + Vector3.UP * THROAT, 1.0, self)
	if _first_bark_in <= 0.0:
		_first_bark_in = -1.0
		_trail_bark = trail_bark_interval
		_bark_cooldown = 0.0
		bark()


func bark() -> void:
	if _bark_cooldown > 0.0:
		return
	_bark_cooldown = bark_interval
	barks += 1
	expression.voice()
	_sniff_in = maxf(_sniff_in, SNIFF_AFTER_BARK)  # no sniff into the bark
	Sfx.play_at("dog_bark", global_position + Vector3.UP * 0.6)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or e is Dog or (e as Enemy).posted:
			continue
		if (e as Enemy).global_position.distance_to(global_position) < alarm_radius:
			(e as Enemy).alert_to(last_known, 0.7, _scent_spot, "dog")
			if e == handler:
				team.heard_bark()
	var p := Stealth.player as Player
	if p != null and p.global_position.distance_to(global_position) < 20.0:
		PanicSystem.spike(0.06)


func _patrol(delta: float) -> void:
	if not is_instance_valid(handler):
		super(delta)
		return
	if team.follow(delta):
		return
	var heel := handler.global_position + handler.global_transform.basis.x * 1.0
	if global_position.distance_to(heel) > heel_distance:
		_move_towards(heel, handler.walk_speed * 1.3, delta)
	else:
		_apply_gravity_only(delta)
