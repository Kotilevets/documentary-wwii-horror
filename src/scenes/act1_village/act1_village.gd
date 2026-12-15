extends LevelBase
## Act I vertical slice: night village. The opening "Invasion" in the izba,
## then the escape to the forest edge. Shared logic and debug arguments are
## in LevelBase; Act I adds:
##   --skip-intro                         start after the invasion (door broken in)
##   --intro-scale=<0.05..1>              shorten the opening's timings

@onready var invasion: InvasionSequence = $Invasion
@onready var gunfire: GunfireAmbience = $Gunfire


func _start_story(full: bool) -> void:
	preload("res://src/rendering/forest_crowns.gd").attach($Forest)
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
		# The squad has left. A quit from here on comes back after the search,
		# not into the middle of it. Enemies are not stored.
		_persist_run()


func _story_state() -> Dictionary:
	if invasion == null:
		return {}
	return {"beat": InvasionSequence.Beat.keys()[invasion.beat]}


## Caught after the squad has left: the reload skips the opening.
func _resume_checkpoint() -> bool:
	return invasion.beat == InvasionSequence.Beat.ESCAPE


## Caught in the opening, from the flare to the look back in: the reload
## starts it again from the flare, not the prologue (docs/ARCHITECTURE.md,
## "Сцена «Вторжение»", 8). Before the flare there is nobody to catch him.
func _retries_opening() -> bool:
	return invasion.beat != InvasionSequence.Beat.PROLOGUE and invasion.beat != InvasionSequence.Beat.ESCAPE
