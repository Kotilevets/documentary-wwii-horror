extends "res://tools/check_kettle_view.gd"
## Real field scenery. Use --stills for sparse comparisons, or --roll
## --stills in movie mode at 30 Hz for an uninterrupted sequence.
const DT := 1.0 / 30.0
const Draft := preload("res://src/rendering/house_draft.gd")
const Studies := preload("res://src/rendering/study_props.gd")
var _roll := false
var _n := 0
var _p: Player
var _field
var _door: IzbaDoor
var _draft: Draft
var _light: OmniLight3D
var _level_light: OmniLight3D


func _run() -> void:
	_roll = OS.get_cmdline_user_args().has("--roll") and not Engine.get_write_movie_path().is_empty()
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	await _house()
	await _skip()
	await _ruin()
	_check(_n == 510, "five uninterrupted takes")
	for source in find_children("*", "AudioStreamPlayer3D", true, false):
		source.stop()
		source.queue_free()
	await get_tree().create_timer(0.85, true, false, true).timeout
	print("DRAFT failures ", failures)
	get_tree().quit(1 if failures else 0)


func _settle(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _film(mark := "") -> void:
	if _roll:
		await RenderingServer.frame_post_draw
		_still("wind%03d" % _n)
	elif not mark.is_empty() and not Engine.get_write_movie_path().is_empty():
		await _frames(3)
		_still(mark)
	_n += 1


func _aim(eye: Vector3, target: Vector3, fov: float) -> void:
	_p.camera.top_level = true
	_p.camera.global_position = eye
	_p.camera.look_at(target)
	_p.camera.fov = fov
	_p.camera.make_current()


func _fill(level: LevelBase, at: Vector3, gain: float) -> void:
	_light = OmniLight3D.new()
	_light.position = at
	_light.light_color = Color.WHITE
	_light.omni_range = 4.0
	_light.light_energy = gain
	_light.shadow_enabled = true
	_light.set_meta(&"visual_bounce", true)
	level.add_child(_light)


func _house() -> void:
	var level = load(str(GameState.ACTS[0].scene)).instantiate()
	level.play_intro = true
	add_child(level)
	level.set_physics_process(false)
	level.invasion.set_process(false)
	_p = level.player
	_p.set_physics_process(false)
	_p.set_process(false)
	_field = level.get_node("FieldScenery")
	_field.set_process(false)
	_door = level.get_node("IzbaDoor")
	_door.set_physics_process(false)
	_draft = _field._draft
	_level_light = level.get_node("IzbaA/Lamp")
	var light_pose := _level_light.global_transform
	var base_energy := _level_light.light_energy
	_fill(level, Vector3(-1.3, 2.38, 5.3), 0.88)
	await _settle(16)
	_check(not _draft._plaster.visible and _draft.age < 0 and not _door.is_open, "intact stove before the invasion")
	_check(_field.get_node("Linen").get_child_count() == 2, "cloth at both windows")
	_check(_draft._lamp.name == ("Lantern" if Studies.enabled() else "StockLamp"), "correct suspended lamp")
	_check(_field.has_node("Tea") and _field.has_node("Mug" if Studies.enabled() else "TinCup"), "cup and contents")
	var bread := level.get_node("IzbaA/Bread") as Pickup
	var board := _field.get_node("Supper") as MeshInstance3D
	_check(absf(board.global_position.y + 0.01 - (bread.global_position.y - 0.04)) < 0.001
			and bread.can_interact(_p), "the bread rests on the board and remains usable")
	var low := 1.0
	var high := 0.0
	for i in 90:
		var t := smoothstep(0.0, 90.0, i)
		_aim(Vector3(-1.08 - 0.31 * t, 1.42, 5.71 + 0.50 * t), Vector3(-2.66, 1.46, 6.03), 44)
		_field._process(DT)
		low = minf(low, _draft.gust)
		high = maxf(high, _draft.gust)
		await _film({2:"window", 34:"wind", 77:"hem"}.get(i, ""))
	_check(high - low > 0.22 and _draft.shock == 0.0, "uneven wind with the door closed")
	_light.light_energy = 0.0
	for i in 90:
		var t := smoothstep(1.0, 88.0, i)
		_aim(Vector3(-2.18 + 0.246 * t, 1.037 - 0.054 * t, 6.926 + 0.04 * t),
				Vector3(-1.86, 0.872, 7.345), 36)
		_field._process(DT)
		await _film({3:"cup", 47:"tea", 85:"steam"}.get(i, ""))
	level.invasion.beat = InvasionSequence.Beat.KNOCK
	_door.open()
	for i in 27:
		_door._turn(DT)
	_door.close()
	for i in 27:
		_door._turn(DT)
	_check(_draft.age < 0.0 and not _draft._plaster.visible, "an ordinary opening cannot loosen lime")
	level.invasion.prologue_zone.set_active(false)
	Perception.cut_sepia()
	_light.position = Vector3(0.62, 2.4, 5.30)
	_light.light_energy = 1.15
	var airborne := 0
	var swing := 0.0
	var surge := 0.0
	var rest := _draft._rest
	var offset := rest.affine_inverse() * Draft.BAIL
	var error := 0.0
	var eccentricity := 0.0
	for i in 180:
		if i == 15:
			_door.open(true)
		_door._turn(DT)
		_field._process(DT)
		airborne = maxi(airborne, _draft._plaster.airborne)
		swing = maxf(swing, absf(_draft.angle))
		surge = maxf(surge, _draft.shock)
		error = maxf(error, (_draft._lamp.transform * offset).distance_to(Draft.BAIL))
		eccentricity = maxf(eccentricity, _draft._lamp.to_global(rest.affine_inverse()
				* light_pose.origin).distance_to(light_pose.origin))
		if i < 60:
			var t := smoothstep(17.0, 53.0, i)
			_aim(Vector3(0.45, 1.155, 4.68), Vector3(1.42, 1.08 - 0.405 * t, 6.30), 54)
		else:
			_light.light_energy = 0.0
			var t := smoothstep(60.0, 179.0, i)
			_aim(Vector3(-0.74 - 0.32 * t, 1.316 - 0.112 * t, 6.42), Vector3(-1.4, 1.20, 7.2), 34)
		await _film({7:"wall", 18:"split", 23:"flakes", 30:"fall", 43:"floor", 58:"rest",
				62:"lamp", 76:"bail", 105:"light", 169:"still"}.get(i, ""))
	print("Chips ", airborne, " angle ", swing, " surge ", surge, " offset ", eccentricity)
	_check(airborne > 15 and _draft._plaster.airborne == 0, "lime falls and comes to rest")
	_check(_draft.age == Draft.SETTLED and _draft._plaster.visible, "damage stays after the last flake")
	_check(surge > 0.89 and swing > 0.12 and absf(_draft.angle) < 0.05, "cloth responds and swing decays")
	_check(error < 0.0001 and eccentricity < 0.042, "the bail stays fixed and the globe surrounds its light")
	_check(_level_light.global_transform == light_pose and _level_light.light_energy == base_energy, "gameplay lighting unchanged")
	_check(_field.find_children("*", "CollisionObject3D", true, false).is_empty()
			and _field.find_children("*", "Light3D", true, false).is_empty(), "nothing blocks a path or lights the player")
	_controls()
	level.queue_free()
	await _settle(5)


func _controls() -> void:
	_door.close()
	for i in 28:
		_door._turn(DT)
	_door.open()
	for i in 15:
		_door._turn(DT)
		_field._process(DT)
	_check(_draft.age == Draft.SETTLED and _draft.shock == 0.0, "opening normally cannot replay the impact")
	var count: int = _field.get_child_count()
	GameState.settings["reduce_motion"] = true
	_field._apply_settings()
	_check(not _field.is_processing() and _draft._linen.draft == Vector3.ZERO
			and _draft._lamp.transform.is_equal_approx(_draft._rest), "quiet mode fixes cloth and lamp")
	GameState.settings["scenery"] = false
	_field._apply_settings()
	_check(not _draft._plaster.is_visible_in_tree() and not _draft._lamp.is_visible_in_tree(), "all details can be hidden")
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	_field._apply_settings()
	_check(_field.get_child_count() == count and _draft._plaster.visible, "restoring details keeps damage without duplicates")


func _skip() -> void:
	GameState.settings["scenery"] = false
	var level := _level(0, Vector3(0.46, 1.22, 4.68), Vector3(1.42, 0.92, 6.3), 55)
	_field = level.get_node("FieldScenery")
	GameState.settings["scenery"] = true
	_field._apply_settings()
	_draft = _field._draft
	_check(_draft.age == Draft.SETTLED and _draft._plaster.visible and _draft._plaster.airborne == 0,
			"skipping to the escape starts after the fall, even if details were off")
	level.queue_free()
	await _settle(4)


func _ruin() -> void:
	var road := _level(1, Vector3(-4.74, 1.08, -16.84), Vector3(-6.20, 0.14, -18.18), 37)
	_field = road.get_node("FieldScenery")
	_p = road.player
	var spot: Node3D = _field.get_node("Abandoned")
	_check(spot.has_node("Crockery") and spot.has_node("FallenStool") and spot.has_node("EscapeTrail")
			and spot.has_node("Mug"), "four signs of a hurried departure")
	_check(spot.find_children("*", "CollisionObject3D", true, false).is_empty()
			and spot.find_children("*", "NavigationRegion3D", true, false).is_empty(), "the trail does not affect navigation")
	_fill(road, Vector3(-6.62, 1.9, -17.32), 1.15)
	await _settle(7)
	for i in 150:
		var t := smoothstep(0.0, 145.0, i)
		_aim(Vector3(-4.74, 1.08, -16.84).lerp(Vector3(-5.78, 0.70, -17.32), t),
				Vector3(-6.20, 0.14, -18.18).lerp(Vector3(-6.23, 0.12, -18.24), t), lerpf(37, 43, t))
		await _film({2:"ash", 72:"rush", 145:"shards"}.get(i, ""))
	GameState.settings["scenery"] = false
	_field._apply_settings()
	_check(not spot.is_visible_in_tree(), "the abandoned corner follows the scenery setting")
	road.queue_free()
	await _settle(5)
