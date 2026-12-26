extends LevelBase
## Act I vertical slice: night village. The opening "Invasion" in the izba,
## then the escape to the forest edge. Shared logic and debug arguments are
## in LevelBase; Act I adds:
##   --skip-intro                         start after the invasion (door broken in)
##   --intro-scale=<0.05..1>              shorten the opening's timings

@onready var invasion: InvasionSequence = $Invasion
@onready var gunfire: GunfireAmbience = $Gunfire
@onready var hatch: HideSpot = $IzbaA/CellarHatch
@onready var _clock: WallClock = $IzbaClock

@onready var _room: CSGBox3D = $IzbaA/Inner
@onready var _west: CSGBox3D = $IzbaA/WindowW
@onready var fire := preload("res://src/rendering/village_fire.gd").new()

@onready var street := preload("res://src/scenes/act1_village/street.gd").new()

var saw_column := false
var saw_fire := false
var _fire_watch := 0.0
var saw_return := false
var _watch_time := 0.0
var _opening := 0.0
var _clock_range := 0.0


func _start_story(full: bool) -> void:
	if _clock.player != null:
		_clock_range = _clock.player.unit_size
	preload("res://src/ai/village_trail.gd").new().attach(self)
	# The kicked-in leaf hides the threshold from the cellar. Frame the
	# soldier's second stop past the leaf, without tracking or forcing a turn.
	if invasion.look_back_point != null:
		hatch.view_point.look_at(invasion.look_back_point.global_position + Vector3(0, 0.68, -0.22))
	preload("res://src/rendering/forest_crowns.gd").attach($Forest)
	preload("res://src/rendering/yard.gd").village(self)
	preload("res://src/rendering/window_shade.gd").attach(self)
	preload("res://src/rendering/patrol_brush.gd").attach(self)
	preload("res://src/audio/patrol_boards.gd").attach(self)
	preload("res://src/props/looking_glass.gd").hang(self)
	fire.attach(self)
	preload("res://src/rendering/izba_alarm.gd").new().attach(self, fire)
	preload("res://src/audio/village_alarm.gd").new().attach(self)
	preload("res://src/scenes/act1_village/bryansk.gd").new().attach(self, full and not again)
	# The village uses materials set directly in the scene, unlike the road.
	for node in find_children("*", "CSGPrimitive3D", true, false):
		var primitive := node as CSGPrimitive3D
		var original := primitive.material as StandardMaterial3D
		var replacement := Surfaces.with_maps(original)
		if replacement != original:
			primitive.material = replacement
	var far_ground := $FarGround as MeshInstance3D
	var ground := far_ground.get_active_material(0) as StandardMaterial3D
	var mapped_ground := Surfaces.with_maps(ground)
	if mapped_ground != ground:
		far_ground.set_surface_override_material(0, mapped_ground)
	street.attach(self)
	preload("res://src/scenes/act1_village/before_places.gd").new().attach(self)
	if full:
		# Frame the lid below the centre of the first shot, even at 60° FOV.
		# Only the initial pose changes. No tracking or forced turn at the flare.
		player.look_towards($IzbaA/CellarHatch.global_position + Vector3.UP * 0.7)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--intro-scale="):
				var k := clampf(arg.get_slice("=", 1).to_float(), 0.05, 1.0)
				invasion.prologue_time *= k
				invasion.warning_time *= k
				invasion.search_time *= k
				invasion.linger_time *= k
				invasion.look_back_time *= k
				invasion.sniff_every *= k
				invasion.again_time *= k
		invasion.beat_changed.connect(_on_invasion_beat)
		invasion.start(again)
		if again:
			# Caught in the opening: from the flare, the black lifting as at a
			# checkpoint (docs/ARCHITECTURE.md, "Сцена «Вторжение»", 8).
			fade_from_black()
			if not Player.is_scripted_run():
				GameState.log_line("act1 again from the flare")
	else:
		invasion.skip()
		gunfire.active = true


## Two distant bursts herald the invasion. The continuing gunfire that
## affects panic only starts once the squad has gone.
func _on_invasion_beat(b: InvasionSequence.Beat) -> void:
	if b == InvasionSequence.Beat.ESCAPE:
		gunfire.active = true
		# Completing the patrol during the capture fade must never turn a
		# failed attempt into a successful checkpoint.
		if not _ending:
			_persist_run()


func _story_state() -> Dictionary:
	if invasion == null:
		return {}
	return {"beat": InvasionSequence.Beat.keys()[invasion.beat], "saw_return": saw_return,
			"saw_fire": saw_fire, "saw_column": saw_column}


func _apply_story_state(state: Dictionary) -> void:
	saw_column = state.get("saw_column", false) == true
	saw_fire = state.get("saw_fire", false) == true
	saw_return = state.get("saw_return", false) == true


## Lean is unused in hiding. Here it brings the eye closer to the boards.
## No body motion, action noise, camera steering or change in enemy sight.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if street.advance(delta, saw_column):
		saw_column = true
		_persist_run()
	if not saw_fire:
		_watch_fire(delta)
	var under_lid := player.current_hide_spot == hatch and not hatch.is_open
	_listen_below(delta, under_lid)
	if not under_lid:
		_opening = 0.0
		_watch_time = 0.0
		return
	var watching := not _ending and not player.is_input_locked() and not player.busy() \
			and not player.archive_ui.is_open and Input.is_action_pressed("lean") \
			and not TraumaEcho.showing_in(get_tree())
	_opening = move_toward(_opening, 1.0 if watching else 0.0, delta * 2.0)
	var width := lerpf(hatch.slit_width, 0.44, _opening)
	(player.hide_overlay.material as ShaderMaterial).set_shader_parameter("slit_width", width)
	if saw_return:
		return
	if not watching or invasion.beat != InvasionSequence.Beat.RETURN or not _in_crack(width):
		_watch_time = 0.0
		return
	_watch_time += delta
	if _watch_time >= 0.45:
		saw_return = true
		PanicSystem.spike(0.08)


## After the long wait, the returning boots drown out the familiar tick.
## Only when the soldier actually reaches the boards. Keep the beat, panic
## gain and sound buses intact, including when a chase interrupts his route.
func _listen_below(delta: float, under_lid: bool) -> void:
	if _clock.player == null:
		return
	var reach := _clock_range
	if under_lid and not _ending and invasion.beat == InvasionSequence.Beat.RETURN:
		var distance := invasion.soldier.global_position.distance_to(hatch.global_position)
		reach *= lerpf(0.32, 1.0, smoothstep(1.25, 2.45, distance))
	var current := _clock.player.unit_size
	if current != reach:
		var speed := 2.0 if reach < current else 0.55
		_clock.player.unit_size = move_toward(current, reach, delta * _clock_range * speed)


## Only a sustained look from the room through the actual cut-out counts.
## Neither the redirection of a cutscene nor a view from the road can add it.
func _watch_fire(delta: float) -> void:
	if _ending or player.is_hidden or player.is_input_locked() or player.busy() \
			or player.archive_ui.is_open or TraumaEcho.showing_in(get_tree()) or not _sees_fire():
		_fire_watch = 0.0
		return
	_fire_watch += delta
	if _fire_watch >= 0.65:
		saw_fire = true
		if _resume_checkpoint():
			_persist_run()


func _sees_fire() -> bool:
	if fire.intensity.x < 0.45:
		return false
	var view := player.camera.get_camera_transform()
	var eye := view.origin
	if not AABB(-_room.size * 0.5, _room.size).has_point(_room.to_local(eye)):
		return false
	var points := fire.fire_points()
	for i in points.size():
		var target := points[i]
		if fire.intensity[i] < 0.45 or -view.basis.z.dot(eye.direction_to(target)) < cos(deg_to_rad(13.0)):
			continue
		var plane := _west.global_position.x
		var pane := _west.to_local(eye.lerp(target, (plane - eye.x) / (target.x - eye.x)))
		if absf(pane.y) > _west.size.y * 0.5 or absf(pane.z) > _west.size.z * 0.5:
			continue
		# The wooden horse at the left jamb and the curtains are scenery,
		# without colliders. Exclude the part of the opening they mask.
		var sill := _west.to_local(eye.lerp(target, (plane + 0.36 - eye.x) / (target.x - eye.x)))
		if GameState.flag("scenery") and (absf(sill.z) > 0.36 or (sill.z > 0.15 and sill.y < 0.04)):
			continue
		# Include the lane and IzbaB, which can hide the nearer farmhouse.
		var ray := PhysicsRayQueryParameters3D.create(eye, target, 1 | IzbaDoor.DOOR_LAYER)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return true
	return false


## A projected point must be in the clear part of the central gap, not just
## somewhere on-screen. The shader narrows each gap to at least 70% of its
## nominal width, with 0.015 each for the uneven edge and its feather.
func _in_crack(width: float) -> bool:
	var guard := invasion.soldier
	if not guard.is_visible_in_tree() or not player.hide_overlay.visible:
		return false
	var cam := player.camera
	var frame := cam.get_camera_transform()
	# Intersect the soldier's vertical axis with the plane through the middle
	# of the view. Fixed samples can miss a narrow gap at close range.
	if absf(frame.basis.y.y) < 0.001:
		return false
	var height := frame.basis.y.dot(frame.origin - guard.global_position) / frame.basis.y.y
	var point := guard.global_position + Vector3.UP * clampf(height, 0.18, 1.55)
	if cam.is_position_behind(point):
		return false
	var uv := cam.unproject_position(point) / cam.get_viewport().get_visible_rect().size
	var half_gap := (width * 0.35 - 0.03) / float(hatch.slit_count)
	if uv.x < 0.04 or uv.x > 0.96 or absf(uv.y - 0.5) > half_gap:
		return false
	var ray := PhysicsRayQueryParameters3D.create(frame.origin, point, 1 | IzbaDoor.DOOR_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Caught after the squad has left: the reload skips the opening.
func _resume_checkpoint() -> bool:
	return invasion.beat == InvasionSequence.Beat.ESCAPE


## Caught in the opening, from the flare to the look back in: the reload
## starts it again from the flare, not the prologue (docs/ARCHITECTURE.md,
## "Сцена «Вторжение»", 8). Before the flare there is nobody to catch him.
func _retries_opening() -> bool:
	return invasion.beat != InvasionSequence.Beat.PROLOGUE and invasion.beat != InvasionSequence.Beat.ESCAPE
