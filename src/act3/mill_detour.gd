extends Node3D
## Optional walk after the release. The normal forest exit stays live.
## The yard is streamed in under the fade and shares the act's player.
const Yard := preload("res://src/rendering/mill_yard.gd")
const Works := preload("res://src/rendering/mill_works.gd")
const Delivery := preload("res://src/rendering/mill_delivery.gd")
const Sound := preload("res://src/rendering/mill_sound.gd")
const FORK := Vector3(2.55,0,-112.7)
const ORIGIN := Vector3(0,0,-210)
const TRAIL := ORIGIN + Vector3(0,1,10.25)
const READY := 40.0
const FINAL := Delivery.END
const Intercept := preload("res://src/act3/mill_intercept.gd")
var level: LevelBase
var signpost := Node3D.new()
var yard: Yard
var works: Works
var delivery: Delivery
var sound: Sound
var transmission: Intercept
var _wait := 0.0
var cargo: GazeTarget
var visiting := false
var changing := false
var clock := 0.0
var _saw_time := 0.0
var _still := false
var _prompted := false


func _ready() -> void:
	level = get_parent() as LevelBase
	signpost.name = "MillSign"
	add_child(signpost)
	signpost.position = FORK
	signpost.rotation.y = -0.53
	Marker.new().build(signpost)
	_light(signpost, Vector3(-0.38,2.31,0.78),0.74,3.65)
	visible = not (level.scouted.has("MillRadio") and level.scouted.has("Intercept"))


func near_sign() -> bool:
	if changing or visiting or not visible or level._ending or level.guide_stage() != "RELEASED" \
			or not level.scouted.has("Route") or level.fade.modulate.a > 0.01:
		return false
	var boy := level.player
	return boy.global_position.distance_to(FORK)<3.62 and boy.is_physics_processing() \
			and not boy.is_input_locked() and not boy.busy() and not boy.is_seated \
			and not boy.archive_ui.is_open and not TraumaEcho.showing_in(get_tree())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and near_sign():
		get_viewport().set_input_as_handled()
		enter()


func enter() -> void:
	if not near_sign():
		return
	changing = true
	level.player.velocity = Vector3.ZERO
	level.player.set_physics_process(false)
	level.subtitle.text = ""
	var fade := create_tween()
	fade.tween_property(level.fade, "modulate:a", 1.0, 0.78)
	fade.tween_callback(_arrive)
	fade.tween_interval(0.35)
	fade.tween_property(level.fade, "modulate:a", 0.0, 1.12)
	fade.tween_callback(_start)


func _arrive() -> void:
	visiting = true
	signpost.hide()
	global_position = ORIGIN
	yard = Yard.new()
	yard.name = "TimberYard"
	add_child(yard)
	works = Works.new()
	works.name = "SawHouse"
	add_child(works)
	delivery = Delivery.new()
	delivery.name = "Seven"
	add_child(delivery)
	sound = Sound.new()
	add_child(sound)
	transmission = Intercept.new()
	add_child(transmission)
	# The boy watches from the timber stacks on the near side of the road.
	for side: float in [-1,1]:
		_fence(Vector3(5.38*side,1,7.52),Vector3(0.42,3.5,7.6))
	_fence(Vector3(0,1,4.03),Vector3(11.4,3.5,0.38))
	_fence(Vector3(0,1,11.0),Vector3(11.4,3.5,0.4))
	_light(self,Vector3(-2.5,5.5,3.5),1.16,14.8)
	_light(self,Vector3(0.95,3.6,2.21),0.59,5.6)
	cargo = GazeTarget.new()
	cargo.name = "MillRadio"
	cargo.active = false
	cargo.done = level.scouted.has("MillRadio")
	cargo.radius = 0.22
	cargo.max_distance = 9.5
	cargo.dwell = 1.1
	add_child(cargo)
	cargo.fixed.connect(_remember)
	var boy := level.player
	boy.global_position = ORIGIN+Vector3(0,0.048,7.05)
	boy.velocity = Vector3.ZERO
	boy.look_towards(ORIGIN+Vector3(1.85,1.73,-1.9))
	boy.reset_physics_interpolation()
	level._reset_ground()
	_still = _reduced()
	if level.scouted.has("Intercept"):
		clock = FINAL
	elif _still or cargo.done:
		clock = READY
	_saw_time = clock
	delivery.sample(clock,0.0)
	works.sample(clock,0.0)
	cargo.global_position = delivery.focus()


func _start() -> void:
	changing = false
	level.player.set_physics_process(true)
	level._say("Из-за брёвен видно весь двор.", 2.7)


func _reduced() -> bool:
	return GameState.flag("reduce_motion") or not GameState.flag("scenery")


func _physics_process(delta: float) -> void:
	if level._ending or changing or not visible:
		return
	if not visiting:
		if near_sign() and not _prompted:
			_prompted = true
			level._say("Знак с приказа. Направо — лесопилка. Прямо — к своим.",3.7)
		return
	var boy := level.player
	if boy.global_position.z >= TRAIL.z and not boy.is_input_locked():
		cargo.active = false
		sound.silence()
		transmission.cancel()
		delivery.silence()
		level._on_reached_forest()
		return
	if not level.echo_allowed() or TraumaEcho.showing_in(get_tree()):
		cargo.active = false
		sound.silence()
		transmission.cancel()
		delivery.silence()
		return
	var quiet := _reduced()
	if quiet != _still:
		_still = quiet
		if _still:
			sound.silence()
			delivery.silence()
			clock = maxf(READY,clock)
			delivery.sample(FINAL,0.0)
			works.sample(READY,0.0)
			_saw_time = READY
	var before := clock
	clock = minf(clock+delta,FINAL)
	if not _still:
		_saw_time += delta
		if before < FINAL:
			delivery.sample(clock,delta)
		works.sample(_saw_time,delta)
		sound.advance(before,clock,_saw_time,works,delivery)
	if clock >= READY and not level.scouted.has("Intercept"):
		if transmission.advance(before,clock,level,delivery.mouth()):
			level.scouted.append("Intercept")
			level.remember_place("Released")
			# Leave time for the final digit in the translation.
			get_tree().create_timer(0.72,false).timeout.connect(_repeat_to_self)
		elif clock >= FINAL:
			_wait += delta
			if _wait >= 2.0:
				_wait = 0.0
				clock = READY
				transmission.cancel()
	cargo.global_position = delivery.focus()
	cargo.active = not cargo.done and clock>=Delivery.REVEAL and _clear_view()
	if not cargo.active:
		cargo.held = 0.0


func _repeat_to_self() -> void:
	if visiting and not level._ending and level.echo_allowed() and not TraumaEcho.showing_in(get_tree()):
		level._say(str(level.briefing.intercept_saved),3.9)


# The porters are visual actors, without physics bodies. Don't let the
# boy see the dial through the man who is leaning over it.
func _clear_view() -> bool:
	var eye := level.player.camera.global_position
	for man in delivery.men:
		var chest := man.global_position+Vector3.UP*1.28
		var p := Geometry3D.get_closest_point_to_segment(chest,eye,cargo.global_position)
		if p.distance_to(chest)<0.31:
			return false
	return true


func _remember(target: GazeTarget) -> void:
	if not visiting or changing or level._ending or target!=cargo or not cargo.active \
			or clock<Delivery.REVEAL or not level.scouted.has("Route") or level.scouted.has("MillRadio"):
		return
	cargo.active = false
	level.scouted.append("MillRadio")
	if clock < Intercept.ONSETS[0] or clock >= FINAL:
		level._say(str(level.briefing.mill_again if level.scouted.has("Radio") else level.briefing.mill_radio),4.5)
	# Resume at the existing safe gate marker, never in mid-animation.
	level.remember_place("Released")


func _fence(at: Vector3, extent: Vector3) -> void:
	var body := StaticBody3D.new()
	# The rails stop the boy, but leave a clear view over the timber.
	body.collision_layer = 32  # see_through
	body.collision_mask = 0
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = extent
	hit.shape = shape
	body.add_child(hit)
	body.position = at
	add_child(body)


func _light(root: Node3D, where: Vector3, power: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.set_meta(&"visual_bounce", true)
	light.light_color = Color("f0ebd9")
	light.light_energy = power
	light.omni_range = reach
	light.omni_attenuation = 0.77
	light.position = where
	root.add_child(light)


class Marker extends "res://src/rendering/hamlet.gd":
	func build(root: Node3D) -> void:
		_place(root,"TrailMarker",Vector3.ZERO,27.0,_sign)
		var text := TextMesh.new()
		text.text = "SÄGEWERK"
		text.font_size = 64
		text.pixel_size = 0.0024
		text.depth = 0.002
		var label := MeshInstance3D.new()
		label.mesh = text
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color("171616")
		label.material_override = ink
		label.position = Vector3(0.045,1.38,0.117)
		root.add_child(label)

	func _sign() -> void:
		_board(Vector3(0,0.92,0),Vector3(0.125,1.84,0.13),0.245)
		_board(Vector3(0,1.38,0.087),Vector3(1.42,0.355,0.052),0.73)
		for side: float in [-1,1]:
			_board(Vector3(0,1.38+0.149*side,0.116),Vector3(1.38,0.011,0.006),0.16)
			_board(Vector3(0.566,1.38+0.039*side,0.117),Vector3(0.129,0.031,0.009),0.06,
					Basis(Vector3.BACK,-0.69*side))
		for i in 14:
			var r := Basis(Vector3.BACK,TAU*i/14)
			_board(Vector3(-0.55,1.38,0.117)+r.y*0.064,Vector3(0.045,0.086,0.007),0.058,r*Basis(Vector3.BACK,0.28))
		_board(Vector3(-0.55,1.38,0.119),Vector3(0.058,0.058,0.009),0.068)
