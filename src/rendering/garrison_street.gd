extends Node3D
## One short exchange beyond the north end of the street, then a shell
## outside the playable area. Never a shot at the player. No gameplay
## noise, threat, flinch, light or changes to the three observation targets.
signal struck

const Glass := preload("res://src/rendering/broken_glass.gd")
const Shutter := preload("res://src/rendering/broken_shutter.gd")
const Roof := preload("res://src/rendering/roof_tiles.gd")
const Pail := preload("res://src/rendering/falling_pail.gd")
const StreetDust := preload("res://src/rendering/impact_dust.gd")
const Sash := preload("res://src/rendering/garrison_panes.gd")
const Plaster := preload("res://src/rendering/facade_plaster.gd")
const Cup := preload("res://src/rendering/tin_cup.gd")
const NORTH := Vector3(3.0, 3.5, -158.0)
const SHELL := Vector3(30.0, 2.8, -94.0)
const WINDOW := Vector3(-5.84, 1.37, -95.0)
const PLINTH := Vector3(-5.42, 0.1, -91.87)
const FIRST := 0.63
const VOLLEY := 2.38
const BLAST := 5.13
# First hardware contacts follow the impulse. The cup takes longer
# than the window catch to rock back onto its base.
const GLASS := BLAST + 0.051
const TIN := BLAST + 0.093
const SPLIT := BLAST + Glass.CRACK
const HINGE := BLAST + Shutter.RELEASE
const PAIL := BLAST + Pail.HIT
const FALL := BLAST + 0.84
const TILES := BLAST + 1.201
const END := BLAST + 2.82
const ALL_CLEAR := 17.0

var dust := StreetDust.new()
var panes := Sash.new()
var plaster := Plaster.new()
var cup := Cup.new()
var glass := Glass.new()
var shutter := Shutter.new()
var roof := Roof.new()
var pail := Pail.new()
var damaged := false
var _settled := false
var running := false
var finished := false
var _level: LevelBase
var _elapsed := 0.0
var _round := 0
var _next_round := VOLLEY
var _spacing := 0.075
var _moving := true
var guards := preload("res://src/ai/garrison_response.gd").new()
var posts := preload("res://src/ai/garrison_posts.gd").new()


func _ready() -> void:
	_level = get_parent() as LevelBase
	guards.bind(_level)
	posts.bind(_level)
	# Resolve sight lines before Enemy advances the patrol and Gait.
	process_physics_priority = -5
	Perception.suppression_changed.connect(_refresh)
	dust.name = "Verge"
	panes.name = "Windows"
	plaster.name = "Plaster"
	cup.name = "Tin"
	glass.name = "BrokenGlass"
	shutter.name = "Shutters"
	roof.name = "Tiles"
	pail.name = "Bucket"
	for detail: Node in [dust, panes, plaster, cup, glass, shutter, roof, pail]:
		add_child(detail)
	GameState.settings_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if Perception.is_suppressed() or GameState.flag("reduce_motion"):
		guards.clear()
	visible = GameState.flag("scenery")
	_moving = visible and not GameState.flag("reduce_motion")
	if not _moving:
		for detail in [dust, panes, plaster, cup]:
			detail.reset()
		if damaged:
			_settle()
	elif damaged and _settled:
		_settle()
	panes.watch(alert_time() if _moving else -1.0)


# The sound and impact still end at END. Keep the same clock running
# during the quiet interval so recovery can be paused with the street.
func alert_time() -> float:
	if running or (finished and _elapsed < ALL_CLEAR):
		return _elapsed
	return -1.0


func _physics_process(dt: float) -> void:
	posts.sample(_level, running or (finished and _elapsed < 10.75), dt)
	if not running:
		return
	if GunfireAmbience.muted or _level.guide_stage() != "GARRISON" or Perception.is_suppressed() \
			or Perception.in_safe_zone() or not _level.echo_allowed():
		guards.clear()
		return
	guards.sample(self)


func _exit_tree() -> void:
	guards.clear()


func _process(dt: float) -> void:
	# Leave the clock alone while looking through a document. Once
	# detained, cancel any remaining cues, even on an early arrest.
	if _level.guide_stage() != "GARRISON" or GunfireAmbience.muted:
		if running or finished:
			if running:
				_finish()
			_elapsed = ALL_CLEAR
			panes.watch(-1.0)
			set_process(false)
		return
	if Perception.is_suppressed() or Perception.in_safe_zone() or not _level.echo_allowed():
		return
	if finished:
		_elapsed = minf(ALL_CLEAR, _elapsed + dt)
		if _moving:
			panes.watch(alert_time())
		if _elapsed >= ALL_CLEAR:
			set_process(false)
		return
	if not running:
		var at := _level.player.global_position
		if at.z > -83.5 or at.z < -101.0 or absf(at.x) > 8.0:
			return
		running = true
	advance(dt)


func _finish() -> void:
	guards.clear()
	# The one-shot is over. Keep the independent post scheduler alive.
	finished = true
	running = false
	# If the scene moves indoors mid-impact, settle the exterior too.
	if _moving:
		_animate(3.0)
	if damaged and not _settled:
		_settle()


func _damage(age: float) -> void:
	glass.sample(age, panes.damage(age >= Glass.CRACK))
	shutter.sample(age)
	roof.sample(age)
	pail.sample(age)


func _settle() -> void:
	_settled = true
	_damage(3.0)
	if plaster.fallen == 0:
		plaster.strike(_strength(PLINTH))
		plaster.advance(3.0)
	if _moving:
		cup.strike(_strength(cup.global_position))
		cup.advance(3.0)


# Rebuild from a single story flag without playing the exchange again.
func restore_damage() -> void:
	damaged = true
	if running:
		_finish()
	finished = true
	_elapsed = ALL_CLEAR
	set_process(false)
	panes.watch(-1.0)
	_settle()


func _animate(dt: float) -> void:
	dust.advance(dt)
	panes.advance(dt)
	plaster.advance(dt)
	cup.advance(dt)


func advance(dt: float) -> void:
	var before := _elapsed
	_elapsed += dt
	if _moving:
		_animate(dt)
		panes.watch(_elapsed)
	if before < FIRST and _elapsed >= FIRST:
		Sfx.play_at("gunshot_far", NORTH, 0.78, self)
		if _moving:
			dust.hit()
	if before < VOLLEY and _elapsed >= VOLLEY:
		# The original bank's burst has seven reports 75 ms apart.
		var sound := Sfx.play_at("gunfire_burst_far", NORTH, 0.68, self)
		if sound != null:
			_spacing = 0.075 / sound.pitch_scale
	while _round < 7 and _elapsed >= _next_round:
		if _moving:
			dust.hit()
		_round += 1
		_next_round = VOLLEY + _round * _spacing
	if before < BLAST and _elapsed >= BLAST:
		_strike()
	if damaged and not _settled:
		_damage(_elapsed - BLAST)
	if before < GLASS and _elapsed >= GLASS:
		Sfx.play_at("pane_rattle", WINDOW, _strength(WINDOW), self)
	if before < TIN and _elapsed >= TIN:
		Sfx.play_at("tin_clink", cup.global_position, _strength(cup.global_position), self)
	if before < SPLIT and _elapsed >= SPLIT:
		Sfx.play_at("glass_break", Vector3(-5.89,1.3,-95.22), 0.96, self)
	if before < HINGE and _elapsed >= HINGE:
		Sfx.play_at("hinge_snap", Vector3(-5.824,0.957,-94.484), 0.92, self)
	if before < PAIL and _elapsed >= PAIL:
		Sfx.play_at("pail_drop", Vector3(-4.966,0.16,-92.26), 0.95, self)
	if before < FALL and _elapsed >= FALL:
		Sfx.play_at("plaster_fall", PLINTH, _strength(PLINTH), self)
	if before < TILES and _elapsed >= TILES:
		Sfx.play_at("tiles_land", Vector3(-4.03,0.10,-97.62), 0.97, self)
	if _elapsed >= END:
		_finish()


func _strength(at: Vector3) -> float:
	return 1.0 - smoothstep(25.0, 57.0, at.distance_to(SHELL))


func _strike() -> void:
	Sfx.play_at("garrison_thump", SHELL, 1.0, self)
	damaged = true
	struck.emit()
	if not _moving:
		_settle()
		return
	panes.strike(_strength(WINDOW))
	plaster.strike(_strength(PLINTH))
	cup.strike(_strength(cup.global_position))
