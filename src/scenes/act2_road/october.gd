extends Node3D
## A composite road, autumn 1942. The references live separately in the album.
const DATA := "res://assets/data/road_october.json"
const Acting := preload("res://src/rendering/performance84.gd")
const Captives := preload("res://src/rendering/road_captives.gd")
const Refuge := preload("res://src/rendering/road_refuge.gd")
const Ash := preload("res://src/rendering/road_ash.gd")
const Voices := preload("res://src/audio/road_voices.gd")
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
# Street-facing edge of the third stove on the right, clear of the bread.
const STOVE := Vector3(7.55, 1.1, -33.32)
const SIGN_TARGET := STOVE + Vector3(-.09, -.2, 0.)
const FACE := Vector3(-6.48, 1.21, -112.1)
const HOLD := .68
const RELEASE := .255
const GRAVITY := 9.81
var level: LevelBase
var boy: Player
var elapsed := 0.
var heard_family := false
var saw_captives := false
var gave_bread := false
var saw_share := false
var data: Dictionary
var ash := Ash.new()
var people := Captives.new()
var refuge := Refuge.new()
var voice := Voices.new()
var holding := 0.
var available := false
var _armed := false
var _attending := 0.
var _last_shot := -10.
var _startle := 0.
var _offered := false
var _launch := -1.
var _departure := Vector3.ZERO
var _air_time := 0.
var _since := -1.
var _bread := Node3D.new()
var _daughter := -1.
var _paper := false
var _distant := false
var _chimneys := false
var _sign := ""
var _sign_look := 0.
var _intro: VBoxContainer


func attach(root: LevelBase, opening: bool) -> void:
	level = root
	boy = level.player
	name = "October"
	root.add_child(self)
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	ash.attach(root)
	preload("res://src/rendering/road_barracks.gd").new().attach(root)
	people.attach(root)
	refuge.attach(root)
	voice.attach(root, data)
	_family_sign()
	var gunfire := root.get_node("Layout/Gunfire") as GunfireAmbience
	gunfire.fired.connect(_on_distant_shot)
	_bread.name = "Crust"
	add_child(_bread)
	ash.shape_bread(_bread)
	_bread.hide()
	level.slice_finished.connect(_end, CONNECT_ONE_SHOT)
	if opening:
		_introduction()


## Liza leaves the object actually handed to her. A direct start of the
## road, or an older save without this choice, must not invent a decision.
func _family_sign() -> void:
	if GameState.memories.has("path_ribbon"):
		_sign = "ribbon"
		data.subtitle = "У третьей печки справа я искал Дунину ленту."
	elif GameState.memories.has("path_height"):
		_sign = "height"
		data.subtitle = "У третьей печки справа я искал Митину дощечку."
	else:
		return
	var pieces := Joinery.new()
	pieces.prepare(GameState.graphics_quality())
	pieces.begin()
	pieces.box(STOVE + Vector3(.127,.064,0.), Vector3(.21,.115,.33), Color(.29,.13,.074,.65))
	if _sign == "ribbon":
		var cloth := Color(.63,.057,.036,.69)
		var hem := Color(.79,.48,.29,.64)
		var edge := Vector3(0.,0.,.053)
		var a := STOVE + Vector3(.223,.005,0.)
		for offset: Vector3 in [Vector3(-.02,.005,0.), Vector3(-.032,-.12,.01),
				Vector3(-.023,-.24,-.009), Vector3(-.06,-.388,.015)]:
			var b := STOVE + offset
			pieces.face(a-edge, a+edge, b+edge, b-edge, cloth)
			for side in [-1,1]:
				pieces.tube(a+side*edge, b+side*edge, .002, hem, .002, 5)
			a = b
		# The bitten end Dunya said her father would recognise.
		for i in 7:
			var tip := a + Vector3(0., 0., (i-3)*.015)
			pieces.rail(tip, tip+Vector3(-.003, -.011-.012*(i%2), 0.), .003, .015, cloth)
	else:
		var cord := Color(.52,.38,.24,.63)
		pieces.tube(STOVE+Vector3(.188,.004,0.), STOVE+Vector3(-.073,.004,0.), .006, cord)
		pieces.tube(STOVE+Vector3(-.073,.004,0.), STOVE+Vector3(-.073,-.07,0.), .006, cord)
		pieces.box(STOVE+Vector3(-.04,-.26,0.), Vector3(.052,.48,.15), Color(.38,.23,.12,.24))
		pieces.egg(STOVE+Vector3(-.069,-.07,0.), Vector3(.013,.012,.012), cord)
		for i in 4:
			var y := -.13 - i*.061 if i < 3 else -.413
			var z := .066 if i < 3 else .018
			pieces.rail(STOVE+Vector3(-.067,y,-.074), STOVE+Vector3(-.067,y+.009,z),
					.005, .012, Color(.83,.64,.41,.26))
	pieces.end(self, "FamilyRibbon" if _sign == "ribbon" else "FamilyBoard")


func _introduction() -> void:
	_intro = VBoxContainer.new()
	_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_theme_constant_override("separation", 13)
	level.caption.get_parent().add_child(_intro)
	for spec in [["heading", 23], ["title", 54], ["subtitle", 28], ["fiction", 21]]:
		var label := MenuStyle.label(data[spec[0]], spec[1], MenuStyle.BRIGHT if spec[0] == "title" else Color("bfbcb6"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_intro.add_child(label)
	_intro.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_intro.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_intro.grow_vertical = Control.GROW_DIRECTION_BOTH
	var t := create_tween()
	t.tween_interval(3.)
	t.tween_property(_intro, "modulate:a", 0., 1.)
	t.tween_callback(_intro.queue_free)
	boy.archive_ui.opened.connect(_intro.hide, CONNECT_ONE_SHOT)


func _end() -> void:
	var line := MenuStyle.label(data.end, 25, Color("c9c6bf"))
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.caption.get_parent().add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	line.position.y += 156.
	line.modulate.a = 0.
	create_tween().tween_property(line, "modulate:a", 1., .6)


func record() -> Dictionary:
	return {"saw_captives": saw_captives, "gave_bread": gave_bread,
			"saw_share": saw_share, "heard_family": heard_family}


func restore(state: Dictionary) -> void:
	saw_captives = state.get("saw_captives", false) == true
	gave_bread = state.get("gave_bread", false) == true
	saw_share = gave_bread and state.get("saw_share", false) == true
	heard_family = state.get("heard_family", false) == true
	_offered = gave_bread
	_distant = saw_captives
	_paper = Inventory.documents.has(GameState.ROAD_FIND)
	_chimneys = level.checkpoint_index >= 1
	ash.spent = level.checkpoint_index >= 0
	_since = 99. if gave_bread else -1.
	people.pose(elapsed, _since)


func save_observations() -> void:
	if level.checkpoint_index >= 0 and not level._ending:
		level._persist_run()


func _can_watch() -> bool:
	return not boy.is_hidden and not level._ending and not boy.is_input_locked() and not boy.busy() \
			and not boy.archive_ui.is_open and not TraumaEcho.showing_in(get_tree()) \
			and level.fade.modulate.a < .35 and not get_tree().paused


## Check line of sight up to the *outer* wire. The whole fence has an
## invisible collision plane. Rays run past the haystacks, never through them.
func _face_in_view() -> bool:
	var eye := boy.camera.get_camera_transform()
	var target := FACE if not gave_bread else FACE + Vector3(0., -.4, .26)
	if eye.origin.x < -4.85 or eye.origin.distance_squared_to(target) > 20. * 20.:
		return false
	if -eye.basis.z.dot(eye.origin.direction_to(target)) < cos(deg_to_rad(20.)):
		return false
	var edge := eye.origin.lerp(target, (-4.86 - eye.origin.x) / (target.x - eye.origin.x))
	var ray := PhysicsRayQueryParameters3D.create(eye.origin, edge, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released("interact"):
		_cancel()
	elif event.is_action_pressed("interact") and available and _can_watch() and _face_in_view():
		_armed = true
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_cancel()


func _cancel() -> void:
	_armed = false
	holding = 0.


func _camp(delta: float, pos: Vector3, free: bool) -> void:
	var near := absf(pos.z - FACE.z) < 14. and pos.x < 14.
	var watching := free and near and _face_in_view()
	_attending = _attending + delta if watching else 0.
	if not saw_captives and _attending >= .52:
		saw_captives = true
		save_observations()
	available = watching and not gave_bread and Inventory.has_item("bread") \
			and pos.x > -4.38 and pos.x <= 1.65 and absf(pos.z - FACE.z) < 3.65
	if watching and not _offered and _attending > .3 and pos.distance_to(FACE) < 10. and voice.idle():
		_offered = true
		voice.say("ask", FACE)
	if _armed:
		if not available or not Input.is_action_pressed("interact"):
			_cancel()
		else:
			holding += delta
			if holding >= HOLD:
				_throw()
	# The look has to span the transfer itself. A child holding bread
	# afterwards tells Kolya nothing about what the woman did with it.
	var after_pass := _since - Captives.PASS
	if not saw_share and after_pass >= .33 and after_pass < .56 and _attending >= after_pass + .23:
		saw_share = true
		voice.say("share")
		save_observations()


func _throw() -> void:
	_cancel()
	if gave_bread or not available or not Inventory.remove_item("bread"):
		return
	gave_bread = true
	available = false
	saw_captives = true
	_launch = 0.
	var hand := boy.camera.get_node_or_null("ReachGesture")
	if hand != null:
		hand.offer_bread()
	# Only the gift is permanent. Do not move the safe marker, change
	# bleeding or save a dangerous position next to the guard.
	level.commit_bread()


func _flight(delta: float) -> void:
	if _since >= 0.:
		_since += delta
	elif _launch >= 0.:
		var old := _launch
		_launch += delta
		if old < RELEASE and _launch >= RELEASE:
			var eye := boy.camera.get_camera_transform()
			_departure = eye * Vector3(.085, -.05, -.39)
			_departure.x = maxf(_departure.x, -4.62)
			# Solve the ballistic arc for clearance of both lines. The
			# landing point is just half a metre past the inner fence.
			var lift := 3.
			for x in [-5., -5.65]:
				var u: float = (x - _departure.x) / (Captives.LANDING.x - _departure.x)
				var height := lerpf(_departure.y, Captives.LANDING.y, u)
				lift = maxf(lift, (2.79 - height) / (u * (1. - u)))
			_air_time = sqrt(2. * lift / GRAVITY)
			_bread.show()
		if _launch >= RELEASE:
			var t := minf(_launch - RELEASE, _air_time)
			var part := t / _air_time
			_bread.position = _departure.lerp(Captives.LANDING, part) + Vector3.UP * GRAVITY * .5 * t * (_air_time - t)
			_bread.rotation = Vector3(sin(PI * part) * .44, TAU * part, TAU * part)
			if t >= _air_time:
				_bread.hide()
				_since = 0.
				Sfx.play_at("step_gravel", Captives.LANDING, .35, self)


func _on_distant_shot(_at: Vector3, burst: bool) -> void:
	_last_shot = elapsed
	_startle = 1. if burst else .65


func advance(delta: float) -> void:
	elapsed += delta
	var pos := boy.global_position
	var free := _can_watch()
	ash.advance(delta, free, pos)
	voice.advance(pos, level._ending)
	_flight(delta)
	# Everyone hears the same distant shot. No extra sound or panic.
	var since_shot := elapsed - _last_shot
	var alarm := _startle * smoothstep(.06, .34, since_shot) * (1. - smoothstep(.61, 2.4, since_shot))
	people.visible = pos.z < -45.
	if people.visible:
		Acting.mark(people,"road_ask" if voice.line_id=="ask" else "",voice.line_age())
		var call := Acting.speaker_level(people,voice.level_at("ask")) if data.levels.has("ask") else .0
		people.pose(elapsed, _since, alarm, call)
	refuge.visible = pos.z < -91.
	if refuge.visible:
		Acting.mark(refuge,"road_"+voice.line_id,voice.line_age())
		refuge.pose(elapsed, alarm, _daughter)
		var girl := Acting.speaker_level(refuge,voice.level_at("girl")) if voice.line_id=="girl" else .0
		var mother := Acting.speaker_level(refuge,voice.level_at("mother")) if voice.line_id=="mother" else .0
		refuge.talk(girl,mother)
	if level._ending:
		_cancel()
		return
	_camp(delta, pos, free)
	var close := pos.distance_squared_to(Refuge.FOCUS) < 10.6 * 10.6
	if not close:
		_daughter = -1.
	if not free:
		_sign_look = 0.
		return
	if pos.z < -8. and pos.z >= -26. and not _chimneys and voice.idle():
		_chimneys = true
		voice.say("roofs")
	if not _paper and Inventory.documents.has(GameState.ROAD_FIND) and pos.z > -60. and voice.idle():
		_paper = true
		voice.say("notice")
	if not _sign.is_empty():
		var near := 1.85 if _sign == "ribbon" else 2.7
		var looking := pos.x < STOVE.x and Gaze.looks_at(boy.camera, SIGN_TARGET, .31, near)
		_sign_look = _sign_look + delta if looking else 0.
		if _sign_look >= .3 and voice.idle():
			voice.say(_sign)
			_sign = ""
	if pos.z < -78. and pos.z > -109. and not _distant and voice.idle():
		_distant = true
		voice.say("murmur")
	# Stay and listen by the shelter. Walking away cannot add the reply.
	if close and not heard_family:
		if _daughter < 0.:
			if pos.z < -131. and voice.idle():
				_daughter = 0.
				voice.say("girl", Refuge.FOCUS)
		elif _daughter < 2.85:
			_daughter = minf(_daughter + delta, 2.85)
		elif _daughter < 3.:
			if voice.idle():
				voice.say("mother", Refuge.FOCUS)
				_daughter = 3.
		else:
			_daughter += delta
			if _daughter >= 6.85 and voice.idle():
				heard_family = true
				save_observations()
