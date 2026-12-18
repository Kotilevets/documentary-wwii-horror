extends Node
## Perception Distortion (docs/GAMEPLAY_AND_SHADERS.md, sections 2-4;
## docs/ARCHITECTURE.md, "Искажённое восприятие").
## distortion = IllusionFactor * max(act floor, PanicLevel), forced to 0 while
## a real document is being inspected. The level sets the act's floor and
## IllusionFactor right after reset() (set_act). Also blends B&W <-> sepia
## when the player is in a safe zone. Writes the global shader parameters
## g_distortion and g_sepia.

signal distortion_changed(value: float)
## A document pauses character physics as it opens. Switch their appearance
## synchronously, even when the distortion value was already zero.
signal suppression_changed
## Patrols enter the tree before LevelBase sets the new act's appearance.
## Re-evaluate their silhouettes before the first frame can be drawn.
signal act_changed

## 1.0 = fear draws them as monsters, 0.0 = ordinary people. Set per act by
## the level (the Act III garrison: 0.5) and by the interrogation (1.0 at its
## start, 0 at the "prozrenie").
var illusion_factor: float = 1.0
## However calm the boy is, the enemies are never drawn less distorted than
## this (before IllusionFactor): the act's own fear (Act I 0.55, Act II 0.4).
## Not PanicSystem.floor_level: the heart, the tunnel and the grain follow
## panic alone.
var distortion_floor: float = 0.0
## Smoothed value actually sent to shaders.
var distortion: float = 0.0
var sepia: float = 0.0

@export var distortion_rate: float = 1.6
@export var sepia_rate: float = 0.6

var _suppressions: int = 0
var _safe_zones: int = 0
var _illusion_tween: Tween


func _ready() -> void:
	# Keep blending while the game is paused for document inspection.
	process_mode = Node.PROCESS_MODE_ALWAYS


func push_suppression() -> void:
	_suppressions += 1
	if _suppressions == 1:
		suppression_changed.emit()


func pop_suppression() -> void:
	if _suppressions == 0:
		return
	_suppressions -= 1
	if _suppressions == 0:
		suppression_changed.emit()


func is_suppressed() -> bool:
	return _suppressions > 0


func enter_safe_zone() -> void:
	_safe_zones += 1


func exit_safe_zone() -> void:
	_safe_zones = maxi(_safe_zones - 1, 0)


## Reality breaks in: sepia drops to zero at once instead of fading.
func cut_sepia() -> void:
	sepia = 0.0
	RenderingServer.global_shader_parameter_set("g_sepia", 0.0)


func in_safe_zone() -> bool:
	return _safe_zones > 0


func set_illusion_factor(value: float, duration: float = 0.0) -> void:
	if _illusion_tween != null:
		_illusion_tween.kill()
	if duration <= 0.0:
		illusion_factor = clampf(value, 0.0, 1.0)
		return
	_illusion_tween = create_tween()
	_illusion_tween.tween_property(self, "illusion_factor", clampf(value, 0.0, 1.0), duration)


## The act's look of the enemies (LevelBase, right after reset()): never
## less distorted than `low`, however calm the boy is, and IllusionFactor
## `illusion`. A change of IllusionFactor still under way stops. The
## distortion takes its place at once instead of growing from zero in front
## of him.
func set_act(low: float, illusion: float) -> void:
	set_illusion_factor(illusion)
	distortion_floor = clampf(low, 0.0, 1.0)
	distortion = target_distortion()
	RenderingServer.global_shader_parameter_set("g_distortion", distortion)
	act_changed.emit()


func target_distortion() -> float:
	if is_suppressed():
		return 0.0
	return clampf(illusion_factor * maxf(distortion_floor, PanicSystem.level), 0.0, 1.0)


## Floor 0 and IllusionFactor 1 (the main menu, tests). A reveal started just
## before a restart must not creep into the new act: its tween stops.
func reset() -> void:
	_safe_zones = 0
	if _illusion_tween != null:
		_illusion_tween.kill()
		_illusion_tween = null
	illusion_factor = 1.0
	distortion_floor = 0.0
	distortion = 0.0
	sepia = 0.0
	if is_suppressed():
		_suppressions = 0
		suppression_changed.emit()
	act_changed.emit()


func _process(delta: float) -> void:
	var before := distortion
	distortion = move_toward(distortion, target_distortion(), distortion_rate * delta)
	sepia = move_toward(sepia, 1.0 if in_safe_zone() else 0.0, sepia_rate * delta)
	if not is_equal_approx(before, distortion):
		distortion_changed.emit(distortion)
	RenderingServer.global_shader_parameter_set("g_distortion", distortion)
	RenderingServer.global_shader_parameter_set("g_sepia", sepia)
