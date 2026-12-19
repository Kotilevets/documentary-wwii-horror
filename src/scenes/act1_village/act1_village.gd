extends LevelBase
## Act I vertical slice: night village. The opening "Invasion" in the izba,
## then the escape to the forest edge. Shared logic and debug arguments are
## in LevelBase; Act I adds:
##   --skip-intro                         start after the invasion (door broken in)
##   --intro-scale=<0.05..1>              shorten the opening's timings

@onready var invasion: InvasionSequence = $Invasion
@onready var gunfire: GunfireAmbience = $Gunfire
@onready var hatch: HideSpot = $IzbaA/CellarHatch

var saw_return := false
var _watch_time := 0.0
var _opening := 0.0


func _start_story(full: bool) -> void:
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


## Distant shots begin once the squad has gone from the izba: further down
## the village and beyond it they are still at it. Not before - the
## prologue is the last quiet evening.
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
	return {"beat": InvasionSequence.Beat.keys()[invasion.beat], "saw_return": saw_return}


func _apply_story_state(state: Dictionary) -> void:
	saw_return = state.get("saw_return", false) == true


## Lean is unused in hiding. Here it brings the eye closer to the boards.
## No body motion, action noise, camera steering or change in enemy sight.
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if player.current_hide_spot != hatch or hatch.is_open:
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
