extends "res://tools/check_kettle_view.gd"
## Play the street encounter once at game speed. The remaining shots
## isolate the same reactions with a close lens and a slower clock.
const DT := 1.0 / 30.0
const Street := preload("res://src/rendering/garrison_street.gd")
const Prints := {
	8:"corner", 25:"report", 46:"first", 69:"verge", 80:"burst", 94:"rise", 123:"drift",
	141:"front", 159:"shock", 182:"fall", 231:"still",
	245:"glass", 263:"ring", 299:"sash", 351:"cup", 364:"kick", 391:"rock", 445:"rest",
	462:"wall", 485:"chips", 516:"break", 542:"brick", 570:"drop", 588:"bounce",
	640:"grit", 702:"after"
}
const CUES := ["gunshot_far", "gunfire_burst_far", "garrison_thump", "pane_rattle", "tin_clink", "plaster_fall"]
var scene: LevelBase
var boy: Player
var fx: Street
var _fill := OmniLight3D.new()
var _index := 0
var _noise := 0
var _cues: Array[String] = []
var _times: Array[int] = []
var _peak := Vector3.ZERO
var _mug: Vector3
var _spoon: Vector3


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	scene = _level(2, Vector3(0, 1.37, -87), Vector3(-2, 1.2, -92), 52.0)
	boy = scene.player
	boy.breath.set_physics_process(false)
	fx = scene.get_node("GarrisonStreet")
	fx.set_process(false)
	_fill.set_meta(&"visual_bounce", true)
	_fill.omni_range = 6.8
	_fill.light_size = 0.26
	_fill.shadow_enabled = true
	scene.add_child(_fill)
	Perception.set_act(0, 0)
	for i in 12:
		await get_tree().physics_frame
	_mug = fx.cup.mug.position
	_spoon = fx.cup.spoon.position
	_check(fx.panes.get_child_count() == 6, "four east windows and two facing the road")
	_check(fx.find_children("*", "CollisionObject3D", true, false).is_empty(), "no new blockers or cover")
	_check(not fx.running and not fx.finished, "silent in the dugout")
	fx._process(2.0)
	_check(not fx.running, "leaving the dugout without admission cannot trigger the exchange")
	scene.stage = scene.Stage.GARRISON
	boy.position = Vector3(0, 0, -70)
	fx._process(3.0)
	_check(not fx.running, "silent on approach past the depot")
	boy.position = Vector3(0, 0, -87)
	GunfireAmbience.muted = true
	fx._process(3.0)
	_check(not fx.running, "the no-gunfire switch works")
	GunfireAmbience.muted = false
	Perception.push_suppression()
	fx._process(3.0)
	_check(not fx.running, "a document postpones the exchange")
	Perception.pop_suppression()
	Sfx.played.connect(_hear)
	Stealth.noise_emitted.connect(_listen)
	var movie := not Engine.get_write_movie_path().is_empty()
	var roll := movie and OS.get_cmdline_user_args().has("--roll")
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	var before: Image
	for i in 720:
		_index = i
		if i < 240:
			_street(i)
		else:
			if i == 240:
				_observe()
			_detail(i)
		if roll:
			await RenderingServer.frame_post_draw
		elif movie and Prints.has(i):
			await _frames(3)
			_still(Prints[i])
			if i in [94, 245, 351, 462]:
				before = get_viewport().get_texture().get_image()
			match i:
				94:
					fx.dust.get_child(0).hide()
					await _frames(3)
					_compare(before, "dust survives the camera grade", 0.03)
					fx.dust.get_child(0).show()
				263:
					_compare(before, "reflections and latch visibly shift", 0.014)
				364:
					_compare(before, "the cup rocks in the close shot", 0.025)
				542:
					_compare(before, "the old plaster reveals the brick", 0.019)
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	_checks()
	Sfx.played.disconnect(_hear)
	Stealth.noise_emitted.disconnect(_listen)
	await get_tree().create_timer(0.52 if movie else 3.0, true, false, true).timeout
	scene.queue_free()
	for i in 6:
		await get_tree().physics_frame
	_check(not is_instance_valid(fx), "street and all cues belong to the act")
	print("GARRISON STREET failures ", failures)
	get_tree().quit(1 if failures else 0)


## Compare fixed views above the film grain level. The dust pass must be
## visible after the camera grade, even when the soil grains alone are drawn.
func _compare(before: Image, label: String, fraction: float) -> void:
	var after := get_viewport().get_texture().get_image()
	var changed := 0
	var samples := 0
	var w := after.get_width()
	var h := after.get_height()
	for y in range(int(h * 0.19), int(h * 0.83), 3):
		for x in range(int(w * 0.16), int(w * 0.84), 3):
			if absf(after.get_pixel(x, y).r - before.get_pixel(x, y).r) > 0.095:
				changed += 1
			samples += 1
	print("Field samples ", label, " ", changed, "/", samples)
	_check(changed > samples * fraction, label)


func _listen(_at: Vector3, _loudness: float, _who: Node) -> void:
	_noise += 1


func _hear(id: String, p: AudioStreamPlayer3D) -> void:
	if id in CUES:
		_cues.append(id)
		_times.append(_index)
		print("Cue ", _index, " ", id, " ", p.global_position)


func _camera(eye: Vector3, aim: Vector3, angle: float, light: Vector3, energy: float) -> void:
	boy.camera.global_position = eye
	boy.camera.look_at(aim)
	boy.camera.fov = angle
	_fill.position = light
	_fill.light_energy = energy


func _street(i: int) -> void:
	if i < 67:
		_camera(Vector3(0.31, 1.41, -86.13 - i * 0.007), Vector3(-2.87, 0.98, -90.63), 45,
				Vector3(-0.15, 3.34, -88.94), 1.15)
	elif i < 134:
		_camera(Vector3(-0.83, 0.41, -89.61), Vector3(-2.31, 0.31, -90.78), 39,
				Vector3(-2.62, 2.45, -91.2), 0.53)
	else:
		_camera(Vector3(-0.78, 1.63, -89.48 - (i - 134) * 0.008), Vector3(-5.96, 2.51, -93.08), 49,
				Vector3(-2.6, 3.66, -91.74), 1.48)
	fx._process(DT)
	_peak.x = maxf(_peak.x, fx.panes.displacement)
	_peak.y = maxf(_peak.y, fx.cup.mug.position.y)
	_peak.z = maxf(_peak.z, fx.dust._air.visible_instance_count)


func _observe() -> void:
	print("PEAKS ", _peak, " hits ", fx.dust.hits, " fallen ", fx.plaster.fallen, " cues ", _times)
	_check(fx.finished and not fx.running, "one exchange runs to completion on foot")
	_check(_cues == CUES, "single shot, burst and four synchronised recordings")
	_check(_times.size() == 6 and _times[2] < _times[3] and _times[3] < _times[4]
			and _times[4] < _times[5] and _times[5] - _times[2] in [25, 26],
			"the thump precedes the catch, the cup and the falling plaster")
	_check(_noise == 0, "no hearing event for the patrol")
	_check(fx.dust.hits == 8 and _peak.z >= 50, "one plume per shot of the original bank")
	_check(not fx.dust.active and fx.dust._air.visible_instance_count == 0
			and fx.dust._soil.visible_instance_count == 0, "all dust and grains clear")
	_check(_peak.x > 0.019 and fx.panes.displacement == 0.0, "casements move then settle")
	_check(_peak.y > 0.005 and not fx.cup.active, "the cup rocks and lands on the wood")
	_check(fx.cup.mug.position.distance_to(_mug) > 0.012 and fx.cup.spoon.position.distance_to(_spoon) > 0.032,
			"the spoon slides farther than the mug")
	_check(fx.plaster.fallen > 6 and not fx.plaster.active and fx.plaster.get_node("Masonry").visible,
			"the chips stay on the ground and reveal the brick")
	var count := _cues.size()
	fx._process(12.0)
	_check(count == _cues.size(), "walking back to the corner cannot replay the sounds")
	_check(scene.scouted.is_empty() and not Stealth.staring, "the exchange cannot complete or disturb scouting")
	_check(fx._strength(Street.SHELL) > fx._strength(Street.WINDOW) and fx._strength(Vector3(0, 0, -12)) == 0.0,
			"nearby objects take a stronger impulse")


func _detail(i: int) -> void:
	if i < 345:
		_camera(Vector3(-5.53, 1.235, -94.53), Vector3(-5.91, 1.334, -95), 35,
				Vector3(-4.54, 2.43, -95.84), 0.63)
		if i == 252:
			fx.panes.strike(fx._strength(Street.WINDOW))
			Sfx.play_at("pane_rattle", Street.WINDOW, 0.29, self)
		fx.panes.advance(DT * 0.2)
	elif i < 455:
		var at := fx.cup.global_position
		_camera(at + Vector3(0.412, 0.335, 0.144), at + Vector3(0.0, 0.039, 0.036), 31,
				at + Vector3(-0.47, 1.11, 0.53), 0.79)
		if i == 345:
			fx.cup.reset()
		if i == 357:
			fx.cup.strike(fx._strength(at))
			Sfx.play_at("tin_clink", at, 0.24, self)
		fx.cup.advance(DT * 0.25)
	elif i < 659:
		if i == 455:
			fx.plaster.reset()
		if i == 467:
			fx.plaster.strike(fx._strength(Street.PLINTH))
		if i < 545:
			_camera(Vector3(-4.65, 2.72, -91.13), Vector3(-5.89, 2.84, -91.91), 37,
					Vector3(-5.04, 3.7, -90.65), 0.59)
			fx.plaster.advance(DT * 0.25)
		else:
			_camera(Vector3(-4.37, 0.22, -90.88), Vector3(-5.34, 0.22, -91.87), 43,
					Vector3(-5.72, 1.43, -92.99), 0.57)
			if i == 562:
				Sfx.play_at("plaster_fall", Street.PLINTH, 0.37, self)
			fx.plaster.advance(DT / 3.0)
	else:
		_camera(Vector3(-3.21, 0.38, -90.48 - (i - 659) * 0.007), Vector3(-5.77, 0.66, -92.38),
				44, Vector3(-3.68, 2.71, -91.28), 1.27)
		fx.plaster.advance(DT)


func _checks() -> void:
	_check(not fx.plaster.active and fx.plaster.fallen == fx.plaster._pieces.size(), "all fragments landed")
	var previous := fx.plaster.fallen
	var sashes := fx.panes.get_children()
	fx.plaster.strike(1.0)
	fx.plaster.advance(0.35)
	_check(fx.plaster.fallen == previous, "a second shock cannot build the wall again")
	GameState.settings["reduce_motion"] = true
	fx._refresh()
	_check(not fx.panes.active and not fx.plaster.active and fx.cup.mug.position == _mug,
			"reduced motion returns all moving pieces to rest")
	var n := _cues.size()
	var quiet := Street.new()
	scene.add_child(quiet)
	quiet.advance(Street.TIN + 0.02)
	_check(not quiet.cup.active and not quiet.panes.active and not quiet.plaster.active and _cues.size() == n + 5,
			"sound remains available with no sudden motion")
	quiet.set_process(false)
	GameState.settings["scenery"] = false
	fx._refresh()
	_check(not fx.is_visible_in_tree() and not fx.panes.is_visible_in_tree(), "stock scenery works")
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	fx._refresh()
	_check(fx.visible and fx.cup.visible and fx.panes.get_children() == sashes, "restoring decorations adds no duplicates")
	var cut := Street.new()
	scene.add_child(cut)
	cut._process(0.1)
	scene.stage = scene.Stage.INTERROGATION
	cut._process(1.0)
	_check(cut.finished and not cut.running and cut.dust.hits == 0, "detention cuts the encounter short")
	cut.queue_free()
