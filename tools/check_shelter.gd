extends "res://tools/check_kettle_view.gd"
## Fixed views from the first village. Ordinary level assets, ordinary senses.
## With --roll --stills save a continuous 480-frame sequence at 30 Hz.
const DT := 1.0 / 30.0
var _roll := false
var _frame_id := 0
var _village: LevelBase
var _p: Player
var _man: Enemy
var _window
var _lamp: OmniLight3D


func _run() -> void:
	_roll = OS.get_cmdline_user_args().has("--roll") and not Engine.get_write_movie_path().is_empty()
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	_village = _level(0, Vector3(6, 1.48, -1), Vector3(6, 1.3, -5), 60)
	_p = _village.player
	_p.breath.set_physics_process(false)
	_man = _village.get_node("SoldierRoad")
	_man.process_mode = Node.PROCESS_MODE_INHERIT
	_man.set_physics_process(false)
	_man.gait.set_physics_process(false)
	_man.gait.stepped.connect(_step_cue)
	_man.show()
	_man.gravity = 0.0
	_man.torch_on = false
	_man.grotesque = 0.0
	_man.call("_update_visual_params")
	_window = _village.get_node("WindowShade")
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color.WHITE
	_lamp.omni_range = 5.2
	_lamp.shadow_enabled = true
	_lamp.set_meta(&"visual_bounce", true)
	_village.add_child(_lamp)
	Perception.set_act(0, 0)
	await _settle(16)
	_window.set_process(false)
	await _periphery()
	await _panes()
	await _cellar()
	await _other_spots()
	_check(_frame_id == 480, "all five takes finish")
	_wardrobe()
	PanicSystem.reset()
	_village.queue_free()
	await _settle(4)
	_check(not Sfx.is_muffled() and absf(Sfx.muffle_db) < 0.01, "no muffling survives a scene change")
	for source in find_children("*", "AudioStreamPlayer3D", true, false):
		source.stop()
	await get_tree().create_timer(0.65, true, false, true).timeout
	print("SHELTER failures ", failures)
	get_tree().quit(1 if failures else 0)


func _step_cue(_at: Vector3, boards: bool) -> void:
	if _roll:
		print("Cue ", _frame_id, " ", "step_boot_board" if boards else "step_boot")


func _settle(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _film(mark := "") -> void:
	if _roll:
		await RenderingServer.frame_post_draw
		_still("take%03d" % _frame_id)
	elif not mark.is_empty() and not Engine.get_write_movie_path().is_empty():
		await _frames(3)
		_still(mark)
	_frame_id += 1


func _aim(eye: Vector3, target: Vector3, lens: float) -> void:
	_p.camera.top_level = true
	_p.camera.global_position = eye
	_p.camera.look_at(target)
	_p.camera.fov = lens
	_p.camera.make_current()


func _tick() -> void:
	_man.gait._physics_process(DT)
	_window._process(DT)
	_p._update_torch_leak(DT)
	_p._update_dust(DT)
	_p.near_patrol.update(_p, DT, _p._opened_k)


func _periphery() -> void:
	_lamp.position = Vector3(5.2, 2.85, -3.1)
	_lamp.light_energy = 2.0
	PanicSystem.floor_level = 0.48
	PanicSystem.level = 0.48
	_aim(Vector3(6, 1.44, -2.0), Vector3(6, 1.18, -5.0), 56)
	_man.rotation.y = -PI * 0.5
	var peak := 0.0
	var left := false
	var right := false
	for i in 120:
		_man.position = Vector3(2.75 + i * 0.0546, 0.01, -4.25)
		_tick()
		var focus := _p.near_patrol.focus
		peak = maxf(peak, focus.z * focus.w)
		left = left or (focus.x < 0.3 and focus.z > 0.3)
		right = right or (focus.x > 0.7 and focus.z > 0.3)
		await _film({0:"empty", 32:"left", 60:"centre", 90:"right"}.get(i, ""))
	print("Peripheral response ", peak)
	_check(peak > 0.36 and left and right, "both visible sides respond to a passing body")
	Perception.push_suppression()
	_check(_p.near_patrol.focus == Vector4.ZERO, "reading clears the lens immediately")
	Perception.pop_suppression()
	_man.position = Vector3(5.0, 0, -4.3)
	_man.hide()
	for i in 10:
		_tick()
	_check(_p.near_patrol.focus == Vector4.ZERO, "an invisible patrol is ignored")
	_man.show()
	_man.position = Vector3(6, 0, 1)
	for i in 10:
		_tick()
	_check(_p.near_patrol.focus == Vector4.ZERO, "nothing is projected from behind the camera")
	_aim(Vector3(0, 1.4, 6), Vector3(-0.2, 1.29, 3.5), 55)
	_man.position = Vector3(0, 0, 2.78)
	for i in 14:
		_tick()
	_check(_p.near_patrol.focus == Vector4.ZERO, "solid wall hides both head and chest")
	_p.near_patrol.reset()


func _panes() -> void:
	_lamp.hide()
	PanicSystem.floor_level = 0.08
	PanicSystem.level = 0.08
	_aim(Vector3(0.25, 1.49, 5.25), Vector3(-0.28, 1.35, 8.26), 36)
	_man.rotation.y = PI / 2.0
	var peak := 0.0
	for i in 105:
		_man.position = Vector3(-0.20 - 0.035 * i, 0.01, 1.5)
		_tick()
		peak = maxf(peak, _window._strength.x)
		await _film({4:"glass", 44:"brim", 53:"shadow", 72:"gone"}.get(i, ""))
	print("North projection ", peak)
	_check(peak > 0.7 and _window._strength.x < 0.05, "patrol crosses the north opening and leaves")
	_man.position = Vector3(-4.3, 0.01, 6.2)
	for i in 16:
		_tick()
	print("West projection ", _window._strength.y)
	_check(_window._strength.y > 0.65, "west window independently projects a figure")
	Perception.push_suppression()
	_check(not _window.visible, "document suppresses projection")
	Perception.pop_suppression()
	_window.set_process(false)
	GameState.settings["reduce_motion"] = true
	_tick()
	_check(not _window.visible and _p.near_patrol.focus == Vector4.ZERO, "no extra motion in reduced mode")
	GameState.settings["reduce_motion"] = false
	_window._refresh()
	_window.set_process(false)


func _enter(spot: HideSpot) -> void:
	_p.breath.air = 1.0
	_p.breath.shown_air = 1.0
	_p.breath.holding = true
	_p.breath.strain = 0.0
	_p.breath.exposure = 0.0
	_p.camera.fov = 69
	spot.admit(_p)


func _cellar() -> void:
	var hatch := _village.get_node("IzbaA/CellarHatch") as HideSpot
	_enter(hatch)
	_man.torch_on = true
	_man.rotation.y = PI / 2.0
	var steps := _p.dust_falls
	var peak := 0.0
	var leak := 0.0
	var high := 0.0
	for i in 120:
		_man.position = Vector3(1.02 - 0.031 * i, 0.01, 5.57)
		_man._aim_torch(hatch.leak_point(), DT)
		_p.breath.step(DT, true, 1.2)
		_tick()
		peak = maxf(peak, _p.near_patrol.impact)
		high = maxf(high, _p.near_patrol.strain)
		leak = maxf(leak, _p.shown_leak())
		await _film({8:"boards", 26:"beam", 51:"boot", 83:"dust", 115:"grip"}.get(i, ""))
	print("Cellar steps ", _p.dust_falls - steps, " impact ", peak, " leak ", leak, " grip ", high)
	_check(peak > 0.25 and _p.dust_falls > steps, "actual gait on boards shakes the hiding place")
	_check(leak > 0.08 and high > 0.4, "torch leak and holding breath affect the hand")
	var hand := _p.hide_overlay.get_node_or_null("ShelterHand")
	_check(hand != null and hand.visible, "hand visible while hiding")
	hatch.eject(_p)
	_check(not hand.visible and _p.near_patrol.impact == 0.0, "leaving clears the hand and falloff")
	_man.torch_on = false


func _other_spots() -> void:
	_lamp.show()
	_lamp.light_energy = 1.65
	var mat := _p.hide_overlay.material as ShaderMaterial
	for place: String in ["IzbaA/StoveNook", "Barn/HayHide"]:
		var stove := place == "IzbaA/StoveNook"
		var spot := _village.get_node(place) as HideSpot
		_enter(spot)
		_lamp.position = Vector3(1.3, 2.2, 6.6) if stove else Vector3(12.4, 2.5, -3.2)
		_man.rotation.y = -2.35 if stove else -1.32
		var frames := 75 if stove else 60
		var peak := 0.0
		for i in frames:
			var t := float(i) / float(frames - 1)
			if stove:
				_man.position = Vector3(-0.95 + 1.6 * t, 0.01, 6.45 + 1.72 * t)
			else:
				_man.position = Vector3(8.7 + 3.08 * t, 0.01, -3.86 - 0.74 * t)
			_p.breath.step(DT, true, INF)
			_tick()
			peak = maxf(peak, _p.near_patrol.pressure)
			var mark := "stove" if stove else "hay"
			await _film(mark if i == 42 else (mark + "_end" if i == frames - 1 else ""))
		_check(peak > 0.28, "nearby patrol in view through " + place)
		_check(mat.get_shader_parameter("shelter_kind") == (2 if stove else 1), "surface matches " + place)
		_check(_p.near_patrol.impact == 0.0, "no carried footfall in " + place)
		spot.eject(_p)
		_check(not _p.hide_overlay.visible and _p.near_patrol.strain == 0.0, "clear view on leaving " + place)


func _wardrobe() -> void:
	var closet := preload("res://src/interaction/wardrobe_hide.tscn").instantiate() as HideSpot
	_village.add_child(closet)
	closet.position = Vector3(6, 0.0, 3.5)
	_enter(closet)
	_tick()
	var mat := _p.hide_overlay.material as ShaderMaterial
	var hand := _p.hide_overlay.get_node("ShelterHand")
	_check(mat.get_shader_parameter("shelter_kind") == 0 and hand.visible, "wardrobe has wooden boards")
	Perception.push_suppression()
	_check(not hand.visible, "no hand over a document")
	Perception.pop_suppression()
	GameState.settings["reduce_motion"] = true
	_tick()
	_check(not hand.visible and mat.get_shader_parameter("shelter") > 0.9, "static boards in reduced mode")
	GameState.settings["reduce_motion"] = false
	_tick()
	_check(hand.visible, "return to the same shelter")
	closet.begin_check(_man)
	for i in 25:
		_tick()
	_check(not hand.visible and _p._opened_k > 0.99, "no floating hand when the doors open")
	# Leave and immediately unload, before the normal 350 ms release completes.
	Sfx.set_muffle(closet.muffle_hz, closet.muffle_db, 0.0)
	closet.eject(_p)
	_check(not _p.hide_overlay.visible and not hand.visible, "wardrobe releases the view")
