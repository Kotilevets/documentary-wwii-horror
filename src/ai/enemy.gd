class_name Enemy
extends CharacterBody3D
## Occupier / auxiliary policeman (docs/GAMEPLAY_AND_SHADERS.md, 2; CLAUDE.md, 3).
## PATROL -> SUSPICIOUS -> SEARCH / ALERT. Sight: cone + line of sight.
## Hearing: Stealth.noise_emitted. Feeds the player's panic while the player
## is in the cone or close by. Visual distortion is done in shaders; this
## script only feeds them feet_origin / grotesque.

signal player_caught(enemy: Enemy)
signal state_changed(state: State)
## Reaches listeners only after the hearing radius and occlusion tests.
signal sound_located(point: Vector3, muffled: bool)
## The scripted route given by script_goto() has been walked to the end.
signal scripted_finished

enum State { PATROL, SUSPICIOUS, SEARCH, ALERT }
## OFFICER: field cap, no helmet, no mask (Act III, the GFP investigator).
enum Kind { SOLDIER, FELDGENDARM, POLIZEI, OFFICER }

const Attention := preload("res://src/ai/patrol_attention.gd")
const Pair := preload("res://src/ai/patrol_pair.gd")
const SUSPICIOUS_AT := 0.35
## Where the boy was lost: an obvious hiding place this close is looked into.
const REDIRECT_RADIUS := 3.5
## Resting pitch of the chest torch (degrees, down).
const TORCH_PITCH := -22.0
## Darkness (Stealth.player_light, docs/ARCHITECTURE.md "Свет и тень"): with
## no light at all the boy is seen only within DARK_SIGHT of view_distance
## (never nearer than CLOSE_SIGHT) and suspicion grows at DARK_RATE of the
## usual rate. An enemy already chasing him keeps at least ALERT_LIGHT.
const DARK_SIGHT := 0.3
const CLOSE_SIGHT := 3.0
const DARK_RATE := 0.3
const ALERT_LIGHT := 0.6
## What of the boy an enemy can see: his head and both shoulders, a
## teenager's - SHOULDER_DROP below the eyes, SHOULDER_HALF to each side
## across the line of sight (docs/ARCHITECTURE.md, "Враги"). One clear line
## is enough: a post on the line to his head, narrower than 0.3 m x its share
## of the way from the enemy, hides the head, not the boy (each shoulder line
## passes it 0.15 m x that share off).
const SHOULDER_DROP := 0.22
const SHOULDER_HALF := 0.15
## Off his round to go and look (docs/ARCHITECTURE.md, "Идёт посмотреть и
## бросил искать"): he turns on his heel at HEEL_TURN (per second; walking he
## turns at 6) and stops short to listen LISTEN_MIN..LISTEN_MAX s - his own
## uneven run of lengths (_listen_rng, seeded from his name: every run plays
## alike), always shorter than a stop on his round (wait_at_point, 2 s).
const LISTEN_MIN := 0.5
const LISTEN_MAX := 1.0
const HEEL_TURN := 12.0
## After a chase in the village one nearby patrolman can cover the
## direction where the boy was last seen. Neither man repeats the call
## during the search, even if the pursuer briefly regains sight of him.
const CALL_RANGE := 12.0
const CALL_COOLDOWN := 12.0
const WATCH_MIN := 1.65
const WATCH_MAX := 2.4

@export var kind: Kind = Kind.SOLDIER
## Red armband (stencil 1). Set per character according to the historical brief.
@export var has_armband: bool = false
## Optional patrol skin. The regular uniform is always available as fallback.
@export var chthonic_form := true
## Only assigned guards carry the prop. No effect on the generic actor.
@export var carries_rifle := false
## Optional authored identity, independent of the current route or save.
@export var portrait_id: StringName = &""
## Node whose Marker3D children are the patrol points, in order.
@export var patrol_route: Node3D
@export var walk_speed: float = 1.3
@export var chase_speed: float = 3.4
@export var view_distance: float = 16.0
@export var view_angle_deg: float = 80.0
@export var eye_height: float = 1.6
@export var hearing: float = 1.0
@export var wait_at_point: float = 2.0
@export var catch_distance: float = 1.1
@export var gravity: float = 9.8
## Chest torch (a SpotLight3D built in code). Neutral white light only:
## the colour rule allows no coloured light in the world.
@export var has_torch: bool = false
@export var torch_on: bool = false:
	set(value):
		torch_on = value
		if torch != null:
			torch.visible = value and has_torch

var state: State = State.PATROL
var suspicion: float = 0.0
## What had raised his suspicion when he left his round, and how far the boy
## was then (-1: no boy) - for the run log after a capture (docs/ARCHITECTURE.md,
## "Метки в журнале запуска"): seen, heard, noise, dog, searchlight, scent,
## trail, searched, alarm; "-" while he has not left it.
var noticed_how := "-"
var noticed_dist := -1.0
## What last raised his suspicion (the same words).
var _cause := "-"
var last_known: Vector3
## Per-enemy distortion multiplier (1 = monster, 0 = ordinary person).
var grotesque: float = 1.0

var _route_idx := 0
var _wait := 0.0
## The navigation path being walked and the first point on it not yet passed
## (_next_path_point).
var _path := PackedVector3Array()
var _path_i := 0
var _search_time := 0.0
## Heading the search looks around (towards where the boy was lost).
var _search_yaw := 0.0
var _attention: Attention
## An optional ground observation supplied by the village, never a target.
var read_ground: Callable
## Local to the handler, assigned only by his dog on a shared round.
var dog_team: RefCounted
var pair: Pair
var _greet_left := 0.0
var studying := Vector3.INF
var _chase_sighting := Vector3.INF
var _call_cooldown := 0.0
var _watch_left := 0.0
var _watch_length := WATCH_MAX
var _watch_yaw := 0.0
var _caught := false
var _visuals: Array[GeometryInstance3D] = []
# Keep the original bounds when an alternate skin covers the uniform.
var _covered: Array[GeometryInstance3D] = []
## Hiding spot a dog pointed at; checked on arrival.
var _target_spot: HideSpot = null
## That spot when he is going round to it: the dog led him to the far side
## of a wall (_check_target_spot). Checked once more there, then given up.
var _rounding_spot: HideSpot = null
## Seconds left of the stop to listen (_on_went_to_look); 0 when walking.
## The turn on his heel is heard on the first frame of it (_listen), not when
## his state changes: a hiding place being checked holds him till it is done.
var _listen_left := 0.0
var _pivot_due := false
var _listen_rng := RandomNumberGenerator.new()
## How much of the distortion the height stretch may take here (1 - all of
## it): under a ceiling the figure stops at it (docs/ARCHITECTURE.md, "Под
## потолком фигура в него упирается"). The shader (instance uniform
## stretch_cap) and drawn_point() take the same value.
var stretch_cap := 1.0
var _cap_set := false
var _speech_timer := randf_range(6.0, 20.0)
## Story control / sentries: while true and no scripted route, the enemy
## stands at its post (where it was placed) in PATROL and returns there
## after a search.
@export var hold_position := false
## A sentry at his post (Act II: the barricade on the road): neither the
## tower's alarm nor a dog's bark takes him off it - only what he sees and
## hears himself (docs/ARCHITECTURE.md, Act II, 3). Not hold_position: in
## Act I a soldier holds still through the search, and a bark must call him.
@export var posted := false
var _post: Transform3D
var _script_route: Array[Vector3] = []
var torch: SpotLight3D
## The torch beam on the boy he holds, a metre off, throws light back up at
## him: a faint white glow from below on his own face (_light_from_captive).
var captive_spill: OmniLight3D = null
const SPILL_ENERGY := 0.9
## Walk: limbs swing, footfalls are heard (src/ai/gait.gd).
var gait: Gait
## A figure in a staged scene (the interrogation): no AI, no hearing; only
## the visual parameters are fed every frame.
@export var passive := false
## A house search (the invasion): obvious hiding places (HideSpot.search_check)
## are checked when passed, even while walking a scripted route.
@export var searches_hiding_spots := false:
	set(value):
		if value and not searches_hiding_spots:
			_forget_checked()
		searches_hiding_spots = value
## Obvious hiding place being checked now, seconds left; places already
## checked (or walked to) in this search.
var _inspecting: HideSpot = null
var _inspect_left := 0.0
## Walking up to the place before the check starts (gives up after a while
## if the way is blocked).
var _approaching := false
var _approach_left := 0.0
var _checked: Array[HideSpot] = []
var _tried: Array[HideSpot] = []

@onready var visual: Node3D = $Visual
@onready var nav_agent: NavigationAgent3D = get_node_or_null("NavAgent")


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 1 << 2
	collision_mask = 1 | Stealth.SEE_THROUGH_LAYER
	last_known = global_position
	_post = global_transform
	_listen_rng.seed = hash(String(name))
	Stealth.noise_emitted.connect(_on_noise)
	_apply_kind()
	if has_torch:
		_build_torch()
	gait = Gait.new()
	gait.name = "Gait"
	add_child(gait)
	if _gait_body() == Gait.Body.HUMAN:
		_attention = Attention.new()
		preload("res://src/rendering/figure_mesh.gd").fit(visual, kind, carries_rifle and not passive)
	gait.setup(self, visual, _gait_body(), walk_speed, chase_speed)
	if carries_rifle and not passive and gait.body == Gait.Body.HUMAN and gait._patrol != null:
		gait.equip()
	for n in visual.find_children("*", "GeometryInstance3D", true, false):
		_visuals.append(n as GeometryInstance3D)
	_update_visual_params()
	if chthonic_form and not passive and gait.body == Gait.Body.HUMAN:
		var costume := preload("res://src/rendering/chthonic.gd").new()
		costume.name = "Chthonic"
		add_child(costume)


func _exit_tree() -> void:
	if pair:
		pair.release()


func _gait_body() -> Gait.Body:
	return Gait.Body.HUMAN


func _apply_kind() -> void:
	visual.get_node("Helmet").visible = kind != Kind.POLIZEI and kind != Kind.OFFICER
	visual.get_node("Cap").visible = kind == Kind.POLIZEI or kind == Kind.OFFICER
	visual.get_node("PlasterMask").visible = kind == Kind.POLIZEI
	visual.get_node("Gorget").visible = kind == Kind.FELDGENDARM
	visual.get_node("Armband").visible = has_armband


func _build_torch() -> void:
	torch = SpotLight3D.new()
	torch.name = "Torch"
	# On the chest, slightly to the right, beam forward and down.
	torch.position = Vector3(0.09, 1.3, -0.2)
	torch.rotation_degrees.x = TORCH_PITCH
	torch.light_color = Color(1, 1, 1)
	torch.light_energy = 5.0
	torch.spot_range = 14.0
	torch.spot_angle = 24.0
	torch.spot_angle_attenuation = 1.6
	torch.shadow_enabled = true
	visual.add_child(torch)
	var lens := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.07, 0.05, 0.02)
	lens.mesh = box
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.95, 0.95, 0.95)
	lens.material_override = m
	torch.add_child(lens)
	torch.visible = torch_on


## How strongly the torch lights `point` (0..1): inside the beam, in range,
## not behind a wall or a closed door.
func torch_light_at(point: Vector3) -> float:
	if torch == null or not torch_on or not is_visible_in_tree():
		return 0.0
	var from := torch.global_position
	var to := point - from
	var dist := to.length()
	if dist > torch.spot_range or dist < 0.01:
		return 0.0
	var axis := -torch.global_transform.basis.z
	var angle := rad_to_deg(axis.angle_to(to / dist))
	if angle > torch.spot_angle:
		return 0.0
	var query := PhysicsRayQueryParameters3D.create(from, point, 1 | IzbaDoor.DOOR_LAYER)
	query.exclude = [get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return 0.0
	return (1.0 - dist / torch.spot_range) * sqrt(1.0 - angle / torch.spot_angle)


## Another enemy (a dog) raises the alarm: come and look at `pos`.
## If `spot` is given, the hiding spot there is searched on arrival. A bark
## about the spot he is already going round to keeps him on his way round.
func alert_to(pos: Vector3, amount: float, spot: HideSpot = null, why := "alarm") -> void:
	if _caught:
		return
	_cause = why
	suspicion = maxf(suspicion, amount)
	if spot != null and spot == _rounding_spot:
		last_known = spot.stand_point()
	else:
		last_known = pos
		if spot != null:
			_target_spot = spot
			_rounding_spot = null
	if state == State.PATROL or state == State.SEARCH:
		_set_state(State.SUSPICIOUS)


## On arrival where the dog pointed: an occupied spot in reach is grabbed -
## from the same room, no wall between (_can_grab), as by ear. Within 2.2 m
## but behind a wall (there is no navmesh behind the stove, and its nearest
## point can be outside the back wall of the izba) he goes round to the
## spot's stand_point and checks again there; if that too ends behind the
## wall (a shut door), he gives the spot up. True while he is going round:
## the caller walks on instead of searching.
func _check_target_spot() -> bool:
	if _target_spot == null:
		return false
	var spot := _target_spot
	if global_position.distance_to(spot.global_position) < 2.2 and spot.occupant != null:
		if _can_grab(spot.global_position):
			_cause = "searched"
			_catch()
		elif _rounding_spot != spot:
			_rounding_spot = spot
			last_known = spot.stand_point()
			return true
	_target_spot = null
	_rounding_spot = null
	return false


## Story control: walk these points in order (only while in PATROL; an
## alarm interrupts the route, it resumes after the search).
func script_goto(points: Array[Vector3]) -> void:
	_script_route = points.duplicate()
	_wait = 0.0


func has_script_route() -> bool:
	return not _script_route.is_empty()


## Untranslated speech while patrolling (silent until recorded).
func _speak(delta: float) -> void:
	_speech_timer -= delta
	if _speech_timer <= 0.0:
		_speech_timer = randf_range(12.0, 25.0)
		if state == State.PATROL and gait.idle.action == &"":
			Sfx.play_at(_voice("speech"), global_position + Vector3.UP * 1.6)


## This enemy's voice slot: German for the occupiers, his own for the local
## policeman (his language is the author's call). All silent until
## recorded (docs/ARCHITECTURE.md, "Голоса: что записать").
func _voice(what: String) -> String:
	return ("polizei_" if kind == Kind.POLIZEI else "de_") + what


## Called once when the enemy becomes alerted: he shouts (a silent slot
## until recorded) and breaks into a run - the alarm heard without words
## (docs/ARCHITECTURE.md, "Заметили"). Only Sfx, never Stealth: no one
## comes running to the sound of it. The dog barks instead (Dog).
func _on_alerted() -> void:
	Sfx.play_at(_voice("shout"), global_position + Vector3.UP * 1.6)
	Sfx.play_at("enemy_break_run", global_position + Vector3.UP * 0.5)


## He leaves his round to go and look (docs/ARCHITECTURE.md, "Идёт
## посмотреть и бросил искать"): a stop to listen, turned on his heel, before
## he walks over (_listen; the turn is heard there). The dog has none (Dog).
func _on_went_to_look() -> void:
	_listen_left = _listen_rng.randf_range(LISTEN_MIN, LISTEN_MAX)
	_pivot_due = true


## He gives the search up and goes back to his round: his coat and kit
## settle. No breath and no voice: the boy's exhale marks a checkpoint, and
## breath is his own body's language. Only Sfx, never Stealth. The dog makes
## no sound of it (Dog).
func _on_gave_up() -> void:
	Sfx.play_at("enemy_settle", global_position + Vector3.UP * 1.0)


## Act III "prozrenie": the monstrous shell falls away from this person.
## Back to calm patrol: after a staged scene (Act III: the boy has been
## released, the one who caught him forgets about him).
func stand_down() -> void:
	if pair:
		pair.release()
	_greet_left = 0.0
	if dog_team:
		dog_team.clear()
	if _attention:
		_attention.clear()
		gait.look_towards(0.0, 0.0)
		gait.relax()
	_caught = false
	_chase_sighting = Vector3.INF
	_call_cooldown = 0.0
	_watch_left = 0.0
	if captive_spill != null:
		captive_spill.queue_free()
		captive_spill = null
	suspicion = 0.0
	_search_time = 0.0
	_listen_left = 0.0
	_pivot_due = false
	_target_spot = null
	_end_inspection()
	_forget_checked()
	_set_state(State.PATROL)


func reveal(duration: float = 2.5) -> void:
	create_tween().tween_property(self, "grotesque", 0.0, duration)


func _physics_process(delta: float) -> void:
	_update_stretch_cap(delta)
	_update_visual_params()
	if _caught:
		_face_captive(delta)
	if _caught or passive:
		gait.relax()
		if pair:
			pair.release()
		if _attention:
			gait.look_towards(0.0, 0.0)
		return
	if _attention:
		_attention.tick(delta)
	_speak(delta)
	var p := Stealth.player as Player
	var sees := p != null and can_see(p)
	# Under cover (Act III, a pass in the pocket) a boy on the street draws
	# no attention; a chase already under way goes on.
	var exposed := Stealth.exposed() or state == State.ALERT
	var noticed := sees and (exposed or Stealth.staring)
	if noticed:
		if pair:
			pair.release()
		var dist := global_position.distance_to(p.global_position)
		var rate := notice_rate(dist, view_distance, sight_distance() if exposed else view_distance)
		if p.is_crouching:
			rate *= 0.45
		rate *= lerpf(DARK_RATE, 1.0, seen_light())
		if not exposed:
			rate *= Stealth.STARING_RATE
		suspicion = minf(suspicion + rate * delta, 1.0)
		_cause = "seen"
		last_known = p.global_position
		if _attention:
			_attention.sight(p.head.global_position)
	elif state == State.PATROL:
		suspicion = maxf(suspicion - 0.12 * delta, 0.0)
	_feed_panic(p, sees, delta)
	if not _inspect(noticed, delta):
		if not studying.is_finite() and (not pair or pair.mode == Pair.Task.PASS):
			_relax_torch(delta)
		_update_state(p, sees, delta)
	if pair:
		pair.update(self, delta)
	if _attention and not _caught:
		_attention.pose(self)
	if gait.brace != Vector4.ZERO and not free_to_brace():
		gait.relax()


func _feed_panic(p: Player, sees: bool, delta: float) -> void:
	if p == null:
		return
	if sees:
		PanicSystem.apply_continuous(0.3 if state != State.ALERT else 0.6, delta)
	elif global_position.distance_to(p.global_position) < 5.0:
		PanicSystem.apply_continuous(0.12, delta)


func _update_state(p: Player, sees: bool, delta: float) -> void:
	_call_cooldown = maxf(0.0, _call_cooldown - delta)
	_greet_left = maxf(0.0, _greet_left - delta)
	if suspicion >= 1.0 and state != State.ALERT:
		_set_state(State.ALERT)
		PanicSystem.spike(0.3)
		_on_alerted()
		# He takes it as "they have seen me" (docs/ARCHITECTURE.md, "Заметили").
		# Here, not in _on_alerted (the dog has its own) nor in _set_state
		# (_catch goes through it: a grab is no alarm to start at).
		if p != null:
			p.startle(global_position + Vector3.UP * 1.1)
	elif suspicion >= SUSPICIOUS_AT and state == State.PATROL:
		_set_state(State.SUSPICIOUS)

	match state:
		State.PATROL:
			if _watch_left > 0.0:
				if _on_round():
					_watch_direction(delta)
					return
				_watch_left = 0.0
			if read_ground.is_valid():
				studying = read_ground.call()
				if studying.is_finite():
					var to := studying - global_position
					rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, 5.0 * delta))
					_aim_torch(studying, delta)
					_apply_gravity_only(delta)
					return
			if dog_team and dog_team.paused():
				_apply_gravity_only(delta)
				return
			if not _script_route.is_empty():
				if _move_towards(_script_route[0], walk_speed, delta):
					_script_route.pop_front()
					if _script_route.is_empty():
						_post = global_transform  # hold where the script left him
						scripted_finished.emit()
			elif hold_position:
				_hold_post(delta)
			else:
				_patrol(delta)
		State.SUSPICIOUS:
			if is_listening():
				_listen(delta)
				return
			var beside := (dog_team != null and bool(dog_team.beside_trail())) or Pair.hold_short(self)
			if beside:
				_apply_gravity_only(delta)
			if beside or _move_towards(last_known, walk_speed, delta):
				if _go_to_obvious_spot():
					return
				if _check_target_spot():
					return
				_begin_search(6.0)
		State.SEARCH:
			_search_time -= delta
			var want := _search_yaw + 0.8 * sin(_search_time * 1.5)
			if _attention and not has_script_route() and not searches_hiding_spots:
				want = _attention.aim(self, 0.0)
			rotation.y = lerp_angle(rotation.y, want, minf(1.0, 4.0 * delta))
			_apply_gravity_only(delta)
			if _search_time <= 0.0:
				suspicion = minf(suspicion, 0.2)
				_set_state(State.PATROL)
				_on_gave_up()
		State.ALERT:
			if sees:
				# last_known can subsequently be overwritten by a dog, a
				# sound or a search of a wardrobe. Keep only the sighting.
				_chase_sighting = p.global_position if _on_round() else Vector3.INF
				_move_towards(p.global_position, chase_speed, delta)
				var d := global_position.distance_to(p.global_position)
				# Grab across a table or a bench when the map lets him no closer.
				var blocked := get_real_velocity().length() < 0.2 and d < catch_distance * 1.6
				if d < catch_distance or blocked:
					_catch()
			elif _move_towards(last_known, chase_speed * 0.8, delta):
				if _chase_sighting.is_finite():
					_recheck_near(_chase_sighting)
					_call_patrol(_chase_sighting)
					_chase_sighting = Vector3.INF
				if _go_to_obvious_spot():
					return
				if _check_target_spot():
					return
				suspicion = 0.8
				_begin_search(8.0)


## A dog, a posted guard or anyone in a scripted sequence never takes part.
func _on_round() -> bool:
	return patrol_route != null and gait.body == Gait.Body.HUMAN and not passive and not _caught \
			and not posted and not hold_position and not has_script_route() and not searches_hiding_spots \
			and not is_inspecting() and is_visible_in_tree() and can_process()


## Seeing someone back at a searched opening is new evidence. Reconsider
## one visible opening on arrival, without querying its occupant. The usual
## approach, delay and torch rules still apply. No new sighting, no repeat.
func _recheck_near(sighting: Vector3) -> void:
	if _checked.is_empty() or not _on_round() or get_parent().scene_file_path != GameState.ACTS[0].scene:
		return
	var closest: HideSpot = null
	var radius := 1.8
	for spot in _checked:
		if not is_instance_valid(spot) or spot.search_check == HideSpot.SearchCheck.NONE:
			continue
		var opening := spot.check_point()
		var distance := opening.distance_to(sighting)
		if distance < radius and global_position.distance_to(spot.stand_point()) < 2.5 and _can_look_at(opening):
			closest = spot
			radius = distance
	if closest != null:
		_checked.erase(closest)
		_tried.erase(closest)


func _call_patrol(sighting: Vector3) -> void:
	if _call_cooldown > 0.0 or get_parent().scene_file_path != GameState.ACTS[0].scene or not Pair.available(self):
		return
	var other: Enemy = null
	var nearest := CALL_RANGE
	for node in get_tree().get_nodes_in_group("enemies"):
		var man := node as Enemy
		if man == null or man == self or man.get_parent() != get_parent() or man.state != State.PATROL \
				or man.suspicion > 0.0 or man._call_cooldown > 0.0 or not Pair.available(man) \
				or man._attention.occupied():
			continue
		var distance := global_position.distance_to(man.global_position)
		if distance < nearest and _can_look_at(man.global_position + Vector3.UP * man.eye_height):
			other = man
			nearest = distance
	if other == null:
		return
	var to := sighting - other.global_position
	other._watch_yaw = atan2(-to.x, -to.z) if Vector2(to.x, to.z).length() > 0.1 else other.rotation.y
	other._watch_length = other._listen_rng.randf_range(WATCH_MIN, WATCH_MAX)
	other.studying = Vector3.INF
	other._watch_left = other._watch_length
	other._attention.cover(other, global_position)
	Pair.new().bind(self, other, Pair.Task.COVER)
	other._call_cooldown = CALL_COOLDOWN
	_call_cooldown = CALL_COOLDOWN
	# Only audible to the player. No Stealth noise, alarm or hiding-spot check.
	Sfx.play_at(_voice("speech"), global_position + Vector3.UP * eye_height)
	Sfx.play_at("enemy_pivot", other.global_position + Vector3.UP * 0.1)


## Stay on the same waypoint. Face the sighting first, then cover a flank.
func _watch_direction(delta: float) -> void:
	_watch_left = maxf(0.0, _watch_left - delta)
	var want := _attention.covering(self, 0.0)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, HEEL_TURN * delta))
	_apply_gravity_only(delta)


## Arrived where the boy was lost: look around, centred on that place when
## a table or a wall stopped him short of it, else on where he is facing.
func _begin_search(time: float) -> void:
	_search_time = time
	var to := last_known - global_position
	to.y = 0.0
	_search_yaw = atan2(-to.x, -to.z) if to.length() > 0.5 else rotation.y
	if _attention and not has_script_route() and not searches_hiding_spots:
		_attention.begin(self, _search_yaw, time)
	_set_state(State.SEARCH)
	if _attention and not pair:
		Pair.meet(self, true)


## Stopped short off his round (_on_went_to_look): standing, turned on his
## heel towards where it came from, listening. Eyes and ears work as ever;
## the alarm (_update_state) cuts it short.
func _listen(delta: float) -> void:
	if _pivot_due:
		_pivot_due = false
		Sfx.play_at("enemy_pivot", global_position + Vector3.UP * 0.1)
	_listen_left -= delta
	_apply_gravity_only(delta)
	var to := last_known - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, HEEL_TURN * delta))


## Standing to listen off his round (_listen).
func is_listening() -> bool:
	return state == State.SUSPICIOUS and _listen_left > 0.0


## A real sighting, a sound, a script or a partner's signal always wins.
func free_to_brace() -> bool:
	return state == State.PATROL and not passive and not _caught and suspicion == 0.0 \
			and _attention != null and not _attention.occupied() and not is_listening() \
			and not is_inspecting() and not has_script_route() and not studying.is_finite() \
			and _watch_left <= 0.0 and pair == null and gait.hand_pose.w == 0.0 \
			and is_visible_in_tree() and can_process()


func _patrol(delta: float) -> void:
	if patrol_route == null or patrol_route.get_child_count() == 0:
		_apply_gravity_only(delta)
		return
	if _wait > 0.0:
		_wait -= delta
		_apply_gravity_only(delta)
		return
	var point := patrol_route.get_child(_route_idx) as Node3D
	var pace := gait.pace if gait.pace < 1.0 and free_to_brace() else 1.0
	if _move_towards(point.global_position, walk_speed * pace, delta):
		_route_idx = (_route_idx + 1) % patrol_route.get_child_count()
		_wait = wait_at_point
		if _attention:
			Pair.meet(self, false)


## Returns true when the target (or the closest reachable point) is reached.
## Uses the NavigationAgent3D when a navigation map is baked, otherwise
## walks straight.
func _hold_post(delta: float) -> void:
	var to := _post.origin - global_position
	to.y = 0.0
	if to.length() > 0.5:
		_move_towards(_post.origin, walk_speed, delta)
		return
	_apply_gravity_only(delta)
	rotation.y = lerp_angle(rotation.y, _post.basis.get_euler().y, 3.0 * delta)


func _move_towards(target: Vector3, speed: float, delta: float) -> bool:
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.35:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity_only(delta)
		return true
	var step_target := target
	if _nav_ready():
		if nav_agent.target_position.distance_to(target) > 0.3:
			nav_agent.target_position = target
		var final := nav_agent.get_final_position()
		if Vector2(final.x - global_position.x, final.z - global_position.z).length() < 0.4 \
				and nav_agent.is_target_reachable() == false:
			_apply_gravity_only(delta)
			return true  # as close as the map allows
		step_target = _next_path_point()
	var step := step_target - global_position
	step.y = 0.0
	if step.length() < 0.01:
		step = to
	var dir := step.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= gravity * delta
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 6.0 * delta)
	move_and_slide()
	return false


## Next point of the navigation path, judged on the ground. The navmesh lies
## 0.2-0.4 m above the feet (cell height 0.1, no detail mesh), while the agent
## measures its progress in 3D against path_desired_distance: a point raised
## 0.4 m is never reached, and the enemy paces on the spot (the Act II village
## policeman at P1). Here a point counts as passed once he stands within that
## distance of it on the ground, and progress only goes forward along a path.
func _next_path_point() -> Vector3:
	var next := nav_agent.get_next_path_position()  # also refreshes the path
	var path := nav_agent.get_current_navigation_path()
	if path.is_empty():
		return next
	if path != _path:
		_path = path
		_path_i = 0
	_path_i = clampi(maxi(_path_i, nav_agent.get_current_navigation_path_index()), 0, path.size() - 1)
	while _path_i < path.size() - 1 and Vector2(path[_path_i].x - global_position.x,
			path[_path_i].z - global_position.z).length() < nav_agent.path_desired_distance:
		_path_i += 1
	return path[_path_i]


func _nav_ready() -> bool:
	if nav_agent == null:
		return false
	var map := nav_agent.get_navigation_map()
	# A map with no navmesh in it answers every query with the world origin:
	# an enemy passing near (0, 0, 0) would take every target as reached.
	return map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0 \
			and not NavigationServer3D.map_get_regions(map).is_empty() \
			and _level_nav_baked()


func _level_nav_baked() -> bool:
	for r in get_tree().get_nodes_in_group("runtime_nav"):
		return (r as RuntimeNavRegion).is_baked
	return true  # level baked in the editor


func _apply_gravity_only(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()


## How fast suspicion grows seeing the boy `dist` metres off, before crouch
## and darkness: 1.8/s close, 0.35/s at `view` (his daylight reach). At night
## his sight ends sooner (`sight`), and so does his certainty: from half of
## it on, the rate eases down to the daylight far-edge one at its edge
## (docs/ARCHITECTURE.md, "Свет и тень", "Край ночного зрения"). By day
## (sight == view) it is the plain daylight rate. Under cover (Act III,
## staring) the caller passes `view` for `sight`.
static func notice_rate(dist: float, view: float, sight: float) -> float:
	var day := lerpf(1.8, 0.35, clampf(dist / view, 0.0, 1.0))
	var edge := clampf(2.0 * dist / sight - 1.0, 0.0, 1.0)
	return lerpf(day, lerpf(1.8, 0.35, clampf(dist / sight, 0.0, 1.0)), edge)


## How lit the boy looks to this enemy (0..1).
func seen_light() -> float:
	var k := Stealth.player_light
	return maxf(k, ALERT_LIGHT) if state == State.ALERT else k


## How far this enemy can see the boy now: less in the dark.
func sight_distance() -> float:
	return maxf(view_distance * lerpf(DARK_SIGHT, 1.0, seen_light()), minf(CLOSE_SIGHT, view_distance))


func can_see(p: Player) -> bool:
	if p.is_hidden:
		return false
	var eye := global_position + Vector3.UP * eye_height
	var target := p.head.global_position
	var to := target - eye
	if to.length() > sight_distance():
		return false
	var forward := -global_transform.basis.z
	if rad_to_deg(forward.angle_to(to.normalized())) > view_angle_deg * 0.5:
		return false
	# World and closed doors block the view - all of him, or he is seen.
	var space := get_world_3d().direct_space_state
	for point in p.sight_points_from(eye):
		var query := PhysicsRayQueryParameters3D.create(eye, point, 1 | IzbaDoor.DOOR_LAYER)
		query.exclude = [get_rid()]
		if space.intersect_ray(query).is_empty():
			return true
	return false


## The points of a boy with his head at `head` that an eye at `eye` looks
## for: the head, then the shoulders across the line between them. When he
## leans out (`lean`, Player.lean_offset) the shoulders go half as far.
static func sight_points(eye: Vector3, head: Vector3, lean := Vector3.ZERO) -> PackedVector3Array:
	var across := Vector3(head.z - eye.z, 0.0, eye.x - head.x)
	if across.length() < 0.001:
		across = Vector3.RIGHT  # straight above or below: any side will do
	across = across.normalized() * SHOULDER_HALF
	var shoulders := head - lean * 0.5 - Vector3.UP * SHOULDER_DROP
	return PackedVector3Array([head, shoulders + across, shoulders - across])


func _on_noise(noise_pos: Vector3, loudness: float, source: Node) -> void:
	if _caught or passive or source == self:
		return
	if source is Player and not Stealth.exposed():
		return
	var dist := global_position.distance_to(noise_pos)
	if loudness <= 0.0 or dist > loudness * Stealth.HEARING_RANGE * hearing:
		return
	# A log wall or a shut door between: heard as if half as loud, a vague
	# sound - nothing to walk over for, and no grabbing through the wall.
	var walled := Stealth.sound_walled(self, eye_height, noise_pos, [get_rid()])
	if walled:
		loudness *= Stealth.WALL_HEARING
	var radius := loudness * Stealth.HEARING_RANGE * hearing
	if radius <= 0.0 or dist > radius:
		return
	if pair and not walled:
		pair.release()
	sound_located.emit(noise_pos, walled)
	suspicion = minf(suspicion + (1.0 - dist / radius) * loudness * 0.9, 1.0)
	# A footfall cannot erase a fresh sighting. Muffled sounds still add
	# suspicion, but never redirect a human already following clear evidence.
	var clear_action := source is Player and Stealth.noise_is_action and state != State.ALERT and not walled
	var confirmed := false
	# A dog can cock an ear without abandoning a definite scent.
	var keep_goal := walled and _cause == "trail"
	if _attention:
		var repeatable := state == State.SEARCH and source is Player and not Stealth.noise_is_action \
				and not is_inspecting() and not searches_hiding_spots and not has_script_route() \
				and _target_spot == null and _rounding_spot == null
		confirmed = _attention.hear(noise_pos, walled, repeatable, clear_action)
		keep_goal = _attention.tracking() or (walled and state != State.PATROL)
	if not keep_goal:
		_cause = "heard" if source is Player else "noise"
		last_known = noise_pos
	# Going round to the spot the boy is heard from: its stand point stays the
	# goal (the nearest navmesh point to the boy is behind the wall).
	if _rounding_spot != null and source is Player and (source as Player).current_hide_spot == _rounding_spot:
		last_known = _rounding_spot.stand_point()
	# A door, a lid, hay heard plainly (no wall between): he comes to look.
	if clear_action or confirmed:
		suspicion = maxf(suspicion, SUSPICIOUS_AT)
		if state == State.PATROL or state == State.SEARCH:
			_set_state(State.SUSPICIOUS)
	if source is Player:
		_forget_checked()  # a new sound: places already checked are suspect again
	if (source is Player and (source as Player).is_hidden and dist < 2.5 and loudness >= 0.3
			and not walled and _can_reach(noise_pos)):
		_catch()


## A boy hidden in a room (a board floor: the izba, the office) is grabbed
## only from inside that room: a sob heard through a window or from the
## threshold is no hand through it - he has to come in.
func _can_reach(pos: Vector3) -> bool:
	var room := Stealth.room_at(pos)
	return room == null or room == Stealth.room_at(global_position)


## A boy hidden at `pos` can be grabbed from where he stands: the same room
## and no wall or shut door between (docs/ARCHITECTURE.md, "Слух сквозь
## стены", "И по лаю овчарки сквозь стену не ловят").
func _can_grab(pos: Vector3) -> bool:
	return _can_reach(pos) and not Stealth.sound_walled(self, eye_height, pos, [get_rid()])


func _catch() -> void:
	if _caught:
		return
	_caught = true
	_light_from_captive()
	_set_state(State.ALERT)
	PanicSystem.spike(1.0)
	player_caught.emit(self)


## Only with the torch on: without it there is no light to throw back.
func _light_from_captive() -> void:
	if torch == null or not torch_on or captive_spill != null:
		return
	captive_spill = OmniLight3D.new()
	captive_spill.name = "CaptiveSpill"
	captive_spill.light_color = Color(1, 1, 1)
	captive_spill.omni_range = 3.8
	captive_spill.omni_attenuation = 1.0
	captive_spill.light_energy = 0.0
	captive_spill.shadow_enabled = false
	captive_spill.position = Vector3(0.0, 1.1, -0.55)  # the boy's chest in the beam
	add_child(captive_spill)
	create_tween().tween_property(captive_spill, "light_energy", SPILL_ENERGY, 0.25)


## Holding the boy he has caught: turned to him, not walking on.
func _face_captive(delta: float) -> void:
	var p := Stealth.player as Node3D
	if p == null or not p.is_inside_tree():
		return
	var to := p.global_position - global_position
	var flat := Vector2(to.x, to.z).length()
	if flat < 0.05 or flat > 4.0:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, 8.0 * delta))


func _set_state(s: State) -> void:
	studying = Vector3.INF
	if s != State.PATROL and state == State.PATROL:
		noticed_how = _cause
		var boy := Stealth.player
		noticed_dist = global_position.distance_to(boy.global_position) if boy != null else -1.0
	if s == State.PATROL and state != State.PATROL and not searches_hiding_spots:
		_forget_checked()
	# Off his round to go and look (docs/ARCHITECTURE.md, "Идёт посмотреть и
	# бросил искать"); not when the alarm is already up (the tower calls with
	# 1.0: ALERT and its run come next frame).
	var went_to_look := s == State.SUSPICIOUS and state == State.PATROL and suspicion < 1.0
	if s != state:
		if pair and s != State.SEARCH:
			pair.release()
		if _attention and s == State.PATROL:
			_attention.clear()
		_chase_sighting = Vector3.INF
		_watch_left = 0.0
		_listen_left = 0.0
		_pivot_due = false
		state = s
		state_changed.emit(s)
	# A bark reaches enemies the story keeps off the scene too
	# (InvasionSequence._set_present hides them and stops their processing).
	if went_to_look and not passive and is_visible_in_tree() and can_process():
		_on_went_to_look()


# --- checking hiding places (HideSpot.search_check) -----------------------------

## Whether hiding places within reach get checked: a house search, or any
## state but a calm patrol.
func is_searching() -> bool:
	return searches_hiding_spots or state != State.PATROL


## Dogs sniff; they do not look behind stoves or open wardrobes.
func checks_hiding_spots() -> bool:
	return true


func is_inspecting() -> bool:
	return _inspecting != null


## Searching: an obvious hiding place within reach is checked: walk up to
## its stand point, face it, the torch on it (and the door open). Returns
## true while this holds the enemy. Seeing the boy in the open ends it: the
## chase comes first.
func _inspect(noticed: bool, delta: float) -> bool:
	if _inspecting != null and (noticed or not is_instance_valid(_inspecting)):
		_end_inspection()
		return false
	if _inspecting == null:
		# Off his round he first stands and listens (_listen): a hiding place
		# within reach is checked after that stop, not instead of it.
		if noticed or not checks_hiding_spots() or not is_searching() or is_listening():
			return false
		_inspecting = _spot_in_reach()
		if _inspecting == null:
			return false
		_approaching = true
		_approach_left = 3.0
	var spot := _inspecting
	if _approaching:
		_approach_left -= delta
		if _move_towards(spot.stand_point(), walk_speed, delta) or _approach_left <= 0.0:
			_approaching = false
			_inspect_left = spot.check_time
			spot.begin_check(self)
		return true
	_inspect_left -= delta
	velocity.x = 0.0
	velocity.z = 0.0
	_apply_gravity_only(delta)
	var point := spot.check_point()
	var to := point - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, 6.0 * delta))
	_aim_torch(spot.global_position + Vector3.UP * 0.3, delta)  # inside, where the boy is
	if spot.search_check == HideSpot.SearchCheck.OPEN and spot.occupant != null \
			and spot.check_time - _inspect_left >= spot.open_delay:
		_end_inspection()
		_cause = "searched"
		_catch()  # the door is open: the boy is standing in front of him
		return true
	if _inspect_left <= 0.0:
		_end_inspection()
	return true


func _end_inspection() -> void:
	if _inspecting != null and is_instance_valid(_inspecting):
		if not _checked.has(_inspecting):
			_checked.append(_inspecting)
		if not _approaching:
			_inspecting.end_check(self)
	_inspecting = null
	_approaching = false


func _forget_checked() -> void:
	_checked.clear()
	_tried.clear()


## The nearest unchecked obvious hiding place whose opening is within reach
## and in view (not through a wall or the back of a wardrobe).
func _spot_in_reach() -> HideSpot:
	var best: HideSpot = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("hide_spots"):
		var spot := n as HideSpot
		if spot.search_check == HideSpot.SearchCheck.NONE or _checked.has(spot):
			continue
		var cp := spot.check_point()
		var d := Vector2(cp.x - global_position.x, cp.z - global_position.z).length()
		if d < spot.check_radius and d < best_d and _can_look_at(cp) and not Pair.taken(self, spot):
			best = spot
			best_d = d
	return best


func _can_look_at(point: Vector3) -> bool:
	var eye := global_position + Vector3.UP * 1.2
	var query := PhysicsRayQueryParameters3D.create(eye, point, 1 | IzbaDoor.DOOR_LAYER)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The boy was lost at last_known: if an obvious hiding place is close by,
## walk up to it first (once per place); _inspect does the rest.
func _go_to_obvious_spot() -> bool:
	if not checks_hiding_spots():
		return false
	for n in get_tree().get_nodes_in_group("hide_spots"):
		var spot := n as HideSpot
		if spot.search_check == HideSpot.SearchCheck.NONE or _checked.has(spot) \
				or _tried.has(spot):
			continue
		var cp := spot.check_point()
		if Vector2(cp.x - last_known.x, cp.z - last_known.z).length() < REDIRECT_RADIUS \
				and not Pair.taken(self, spot):
			_tried.append(spot)
			last_known = Vector3(cp.x, global_position.y, cp.z)
			return true
	return false


## Chest torch pitched at the place being checked.
func _aim_torch(point: Vector3, delta: float) -> void:
	if torch == null:
		return
	var to := point - torch.global_position
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), deg_to_rad(-70.0), deg_to_rad(10.0))
	torch.rotation.x = lerp_angle(torch.rotation.x, pitch, minf(1.0, 5.0 * delta))


func _relax_torch(delta: float) -> void:
	if torch != null:
		torch.rotation.x = lerp_angle(torch.rotation.x, deg_to_rad(TORCH_PITCH), minf(1.0, 3.0 * delta))


## Where a point of this body is drawn: the height stretch of the
## distortion (enemy_distort.gdshaderinc, dix_distort_world; the twitch and
## the facets are left out), up to a ceiling over him (stretch_cap). The
## caught boy looks at the face he sees.
func drawn_point(p: Vector3) -> Vector3:
	var d := minf(clampf(Perception.distortion * grotesque, 0.0, 1.0), stretch_cap)
	var rel := p - global_position
	var h := maxf(rel.y, 0.0)
	var head := smoothstep(1.35, 1.6, h)
	rel.y = h * (1.0 + 0.55 * d) + head * (h - 1.35) * 1.1 * d
	return global_position + rel


func _update_visual_params() -> void:
	var feet := global_position + Vector3.UP * gait.footing
	# Keep the equipment out of body height and sight calculations.
	if gait.rifle:
		gait.rifle.distortion(feet, grotesque, stretch_cap)
		gait.kit.distortion(feet, grotesque, stretch_cap)
	for gi in _visuals:
		gi.set_instance_shader_parameter("feet_origin", feet)
		gi.set_instance_shader_parameter("grotesque", grotesque)
		gi.set_instance_shader_parameter("stretch_cap", stretch_cap)


## The ceiling is looked for this far over the feet (m): above any table or
## bench he stands by, up past the tallest figure (the investigator's shell
## at full distortion, 3.98 m).
const CEILING_FROM := 1.0
const CEILING_TO := 4.2
## The top of the figure stays this far under a ceiling (m).
const CEILING_GAP := 0.06
## How fast stretch_cap follows a new ceiling (per second): through the izba
## door (lintel 2.0 m) he stoops and straightens again, never in a jump.
const STRETCH_CAP_RATE := 2.0


## stretch_cap follows ceiling_stretch_cap(): at once the first time (a
## level may start with him indoors), then at STRETCH_CAP_RATE.
func _update_stretch_cap(delta: float) -> void:
	var want := ceiling_stretch_cap()
	stretch_cap = move_toward(stretch_cap, want, STRETCH_CAP_RATE * delta) if _cap_set else want
	_cap_set = true


## How much of the distortion the height stretch may take under what is
## over him: the top of the figure (figure_top) stays CEILING_GAP under a
## ceiling; 1 under the open sky. The stretch grows linearly with the
## distortion (PhantomFigure.drawn_height), so the limit is a share of it.
func ceiling_stretch_cap() -> float:
	if not is_inside_tree():
		return 1.0
	var feet := global_position
	var q := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * CEILING_FROM, feet + Vector3.UP * CEILING_TO, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector3).y > -0.5:
		return 1.0
	var top := figure_top()
	var grow := PhantomFigure.drawn_height(top, 1.0) - top
	if grow <= 0.0:
		return 1.0
	return clampf(((hit["position"] as Vector3).y - feet.y - CEILING_GAP - top) / grow, 0.0, 1.0)


func cover_uniform(on: bool) -> void:
	if gait.rifle:
		gait.rifle.switch_form(on)
		gait.kit.switch_form(on)
	if on:
		# Direct meshes only. In particular, keep the torch and lens intact.
		for part in visual.get_children():
			if part is MeshInstance3D and part.visible:
				_covered.append(part)
				part.hide()
	else:
		for part in _covered:
			if is_instance_valid(part):
				part.show()
		_covered.clear()


## Height of the top of the figure over the feet as it stands now, before
## the distortion: the highest visible part - a helmet, a cap, the crest of
## the investigator's shell (its geometry is among _visuals).
func figure_top() -> float:
	var top := 0.0
	for gi in _visuals:
		if is_instance_valid(gi) and (gi.is_visible_in_tree() or (gi in _covered and visual.is_visible_in_tree())):
			top = maxf(top, (gi.global_transform * gi.get_aabb()).end.y - global_position.y)
	return top
