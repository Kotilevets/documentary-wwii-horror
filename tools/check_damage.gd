extends "res://tools/check_garrison_street.gd"
## First shot at game speed. Replays below only sample the visual state.
## Use --walk to keep the actor, real lens, lights and AI in charge.
const AUDIO := ["glass_break","hinge_snap","pail_drop","tiles_land"]
const KEYS := {
	2:"intact", 46:"approach", 86:"roof", 116:"sashes", 150:"before", 162:"wave", 176:"hit",
	199:"drop", 227:"after", 252:"whole", 271:"crack", 281:"spray", 302:"bent", 328:"teeth",
	359:"ledge", 375:"slip", 391:"free", 407:"air", 421:"below", 438:"pieces", 457:"chips", 481:"clay",
	506:"pail", 527:"swing", 539:"loose", 554:"flip", 571:"bounce", 593:"roll", 620:"still",
	652:"rim", 692:"hinge", 731:"ground", 765:"flints", 794:"wreck", 814:"hole", 842:"edge", 872:"full", 899:"last"
}
var recorded: Array[String] = []
var times: Array[int] = []
var floor_min := 100.0
var rest: Transform3D
var last_tile: Transform3D
var last_glass: Transform3D


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = false
	if OS.get_cmdline_user_args().has("--walk"):
		_fill.free()
		await _walk()
		return
	scene = _level(2,Vector3(-1,1.52,-94.5),Vector3(-6,1.6,-95),52)
	boy = scene.player
	boy.breath.set_physics_process(false)
	fx = scene.get_node("GarrisonStreet")
	fx.set_process(false)
	fx.set_physics_process(false)
	_fill.set_meta(&"visual_bounce", true)
	_fill.omni_range = 7.4
	_fill.light_size = 0.39
	_fill.shadow_enabled = true
	scene.add_child(_fill)
	Perception.set_act(0,0)
	scene._apply_options(PackedStringArray(["--garrison"]))
	scene.remember_place("Garrison")
	for tick in 12:
		await get_tree().physics_frame
	_check(fx.pail.dust_model != OS.get_cmdline_user_args().has("--stock-props"), "pail source follows model setting")
	_check(not fx.damaged and not fx.glass.visible and fx.shutter.tilt == 0.0 and fx.roof.fallen == 0, "intact on arrival")
	_check(not GameState.run.story.has("street_damage"), "ordinary save before blast")
	var checkpoint: Dictionary = GameState.run.checkpoint.duplicate(true)
	_check(fx.find_children("*","CollisionObject3D",true,false).is_empty()
			and fx.find_children("*","Light3D",true,false).is_empty(),"no sight, navigation or lighting changes")
	var record := not Engine.get_write_movie_path().is_empty()
	var roll := record and OS.get_cmdline_user_args().has("--roll")
	var before: Image
	Sfx.played.connect(_monitor)
	Stealth.noise_emitted.connect(_listen)
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 900:
		_index = i
		if i < 240:
			fx._process(DT)
			if i == 164:
				_pause_damage()
			if i == 239:
				_inspect()
				_check(checkpoint == GameState.run.checkpoint, "original marker and satchel unchanged")
		else:
			if i == 240:
				fx._process(11.0)
			_replay(i)
		_shot(i)
		_bounds()
		if roll:
			await RenderingServer.frame_post_draw
		elif record and KEYS.has(i):
			await _frames(3)
			_still(KEYS[i])
			if i in [150,252,359,506]:
				before = get_viewport().get_texture().get_image()
			if i in [227,302,391,539]:
				_compare(before,KEYS[i],0.009)
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	Sfx.played.disconnect(_monitor)
	Stealth.noise_emitted.disconnect(_listen)
	_check(_noise == 0 and scene.scouted.is_empty() and not Stealth.staring, "debris creates no evidence or alert")
	_check(floor_min > -0.0001, "pail, bail and glass stay above ground")
	_modes()
	await _resume()
	print("DAMAGE failures ", failures)
	get_tree().quit(1 if failures else 0)


func _monitor(key: String, audio: AudioStreamPlayer3D) -> void:
	if key in AUDIO and audio.get_parent() == fx:
		recorded.append(key)
		times.append(_index)
		print("IMPACT ", key, " ", _index, " ", audio.global_position)
		_check(Sfx.is_world_bus(audio.bus), "world bus " + key)


func _pause_damage() -> void:
	var pose := fx.pail.centre.transform
	var t := fx._elapsed
	Perception.push_suppression()
	fx._process(2.0)
	_check(fx._elapsed == t and pose == fx.pail.centre.transform, "document freezes the fall")
	Perception.pop_suppression()


func _bounds() -> void:
	var bucket := fx.pail
	var drum := bucket.centre.transform
	floor_min = minf(floor_min,bucket.low(bucket._sides,drum))
	floor_min = minf(floor_min,bucket.low(bucket._wire,drum * bucket.bail.transform))
	if not fx.glass.broken:
		return
	for i in fx.glass.count:
		var pose := fx.glass._air.get_instance_transform(i)
		var dy := minf(0,minf(pose.basis.x.y,pose.basis.y.y)) - 0.5*absf(pose.basis.z.y)
		floor_min = minf(floor_min,fx.glass.position.y + pose.origin.y + dy)


func _inspect() -> void:
	print("REST glass ",fx.glass.settled," tiles ",fx.roof.fallen," tilt ",fx.shutter.tilt,
			" pail ",fx.pail.centre.position," low ",floor_min," sounds ",times)
	_check(fx.finished and fx.damaged and fx._settled and GameState.run.story.get("street_damage") == true,
			"impact saved into the existing checkpoint")
	_check(recorded == AUDIO and times.size() == 4 and times[0] in [156,157] and times[1] in [159,160]
			and times[2] in [171,172] and times[3] in [189,190],"synchronised debris cues")
	_check(fx.glass.count == 120 and fx.glass.settled == fx.glass.count and fx.glass.visible, "all fragments landed")
	_check(fx.roof.fallen == 8 and fx.roof._shards[2].visible_instance_count == 8, "eight roof gaps and 24 chips")
	_check(is_equal_approx(fx.shutter.tilt,0.38) and fx.shutter._chips.visible_instance_count == 11, "damaged hinge and splinters")
	_check(fx.pail.centre.position.x > -5.0 and absf(fx.pail.centre.basis.y.y) < 0.08, "pail lying on its side")
	rest = fx.pail.centre.transform
	last_glass = fx.glass._air.get_instance_transform(1)
	last_tile = fx.roof._shards[0].get_instance_transform(2)


func _matches(label: String) -> void:
	_check(rest.is_equal_approx(fx.pail.centre.transform) and last_glass.is_equal_approx(fx.glass._air.get_instance_transform(1))
			and last_tile.is_equal_approx(fx.roof._shards[0].get_instance_transform(2)) and fx.glass.broken
			and is_equal_approx(fx.shutter.tilt,0.38) and fx.plaster.fallen > 6, label)


func _modes() -> void:
	_matches("still damaged after the quiet interval")
	GameState.settings["scenery"] = false
	fx._refresh()
	_check(not fx.glass.is_visible_in_tree() and not fx.pail.is_visible_in_tree(), "scenery off")
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = true
	fx._refresh()
	_matches("reduced motion keeps the final pose")
	var quiet := Street.new()
	scene.add_child(quiet)
	quiet.set_process(false)
	quiet.set_physics_process(false)
	quiet.advance(Street.BLAST+0.001)
	_check(quiet.damaged and quiet.glass.settled == 120 and quiet.roof.fallen == 8
			and quiet.pail.centre.transform.is_equal_approx(rest), "no flight under reduced motion")
	quiet.queue_free()
	GameState.settings["reduce_motion"] = false
	fx._refresh()
	_matches("restoring settings cannot repair the building")


func _resume() -> void:
	var path := scene.scene_file_path
	scene.queue_free()
	await get_tree().create_timer(2.45,true,false,true).timeout
	GameState.run = {}
	GameState.load_progress()
	_check(GameState.run.get("story",{}).get("street_damage") == true and GameState.prepare_resume() == path,
			"read real checkpoint from disk")
	var next := load(path) as PackedScene
	scene = next.instantiate()
	scene.play_intro = false
	add_child(scene)
	fx = scene.get_node("GarrisonStreet")
	for tick in 8:
		await get_tree().physics_frame
	_check(scene.resumed and fx.finished and not fx.running and fx.dust.hits == 0 and scene.guide_stage() == "GARRISON",
			"continue avoids a second explosion")
	_matches("restored the same individual fragments")
	var rain := scene.get_node("FieldScenery/GarrisonWeather")
	_check(rain.gap == 1.0 and rain.wetness > 0.8 and rain.runoff.visible, "water returns with the roof gap")
	scene.queue_free()
	await get_tree().create_timer(2.45,true,false,true).timeout
	if not GameState.run.is_empty():
		GameState.run.story.erase("street_damage")
		GameState.save()
		GameState.load_progress()
		_check(GameState.prepare_resume() == path, "older checkpoint accepted")
		scene = next.instantiate()
		scene.play_intro = false
		add_child(scene)
		fx = scene.get_node("GarrisonStreet")
		_check(scene.resumed and not fx.damaged and not fx.finished and not fx.glass.visible, "old checkpoint starts intact")
		scene.queue_free()
	await get_tree().create_timer(3.25,true,false,true).timeout
	_check(not is_instance_valid(fx),"all effects leave with the level")


func _replay(i: int) -> void:
	var age := 3.0
	if i < 345:
		age = (i-259)/68.0
		if i == 266:
			Sfx.play_at("glass_break",Street.WINDOW,0.84,self)
		if i == 272:
			Sfx.play_at("hinge_snap",Vector3(-5.824,0.96,-94.48),0.74,self)
	elif i < 495:
		age = (i-360)/60.0
		if i == 432:
			Sfx.play_at("tiles_land",Vector3(-4.03,0.1,-97.62),0.74,self)
	elif i < 632:
		age = (i-514)/60.0
		if i == 550:
			Sfx.play_at("pail_drop",Vector3(-4.97,0.16,-92.26),0.8,self)
	fx._damage(age)


func _shot(i: int) -> void:
	if i < 70:
		var s := smoothstep(0,83,i)
		_camera(Vector3(-0.15-1.08*s,2.4,-89.62-s),Vector3(-5.84,2.44,-94.42),48,
				Vector3(-3.23,3.98,-93.39),1.02)
	elif i < 111:
		_camera(Vector3(-3.77,6.17,-94.81),Vector3(-6.43,5.25,-96.21),39,
				Vector3(-4.63,7.44,-96.26),1.32)
	elif i < 240:
		_camera(Vector3(-1.22,1.43,-94.23),Vector3(-5.87,1.38,-94.83),39,
				Vector3(-3.21,3.65,-93.21),1.18)
	elif i < 345:
		_camera(Vector3(-4.05,1.47,-94.96),Vector3(-5.88,1.29,-94.82),49,
				Vector3(-4.61,2.67,-95.86),0.63)
	elif i < 403:
		var s := smoothstep(364,417,i)
		_camera(Vector3(-4.24+0.93*s,6.1-0.87*s,-96.48),Vector3(-6.13+s,5.2-0.82*s,-97.62),40,
				Vector3(-4.64,6.91,-97.06),1.24)
	elif i < 426:
		var s := (i-403)/23.0
		_camera(Vector3(-2.39,3.24-1.85*s,-96.42),Vector3(-4.89+0.61*s,4.52-2.67*s,-97.7),54,
				Vector3(-3.45,4.51-2.05*s,-96.47),1.22)
	elif i < 495:
		_camera(Vector3(-2.58,0.81,-96.27),Vector3(-3.91,0.29,-97.57),44,
				Vector3(-3.28,2.21,-96.65),0.68)
	elif i < 548:
		var s := smoothstep(518,556,i)
		_camera(Vector3(-4.27,1.28,-91.83),Vector3(-5.69+0.57*s,1.25-0.78*s,-92.41),37,
				Vector3(-4.66,2.38,-93.54),0.84)
	elif i < 632:
		var s := smoothstep(548,630,i)
		_camera(Vector3(-3.69,0.41,-91.31),Vector3(-4.84,0.24,-92.26+0.53*s),34,
				Vector3(-4.35,1.45,-91.59),0.76)
	elif i < 676:
		_camera(Vector3(-5.26,1.47,-94.95),Vector3(-5.94,1.29,-95.18),42,
				Vector3(-4.65,2.31,-95.87),0.59)
	elif i < 717:
		_camera(Vector3(-4.56,0.95,-93.63),Vector3(-5.86,1.22,-94.59),43,
				Vector3(-4.69,2.49,-93.97),0.69)
	elif i < 796:
		var s := smoothstep(717,810,i)
		_camera(Vector3(-3.82,0.28,-93.89-1.46*s),Vector3(-4.72,0.058,-94.85-2.39*s),48,
				Vector3(-4.19,1.13,-94.23-2.19*s),0.39)
	elif i < 842:
		_camera(Vector3(-3.77,6.17,-94.81),Vector3(-6.43,5.25,-96.21),39,
				Vector3(-4.63,7.44,-96.26),1.32)
	else:
		var s := smoothstep(842,904,i)
		_camera(Vector3(-1.22+1.23*s,1.43+0.97*s,-94.23+1.74*s),Vector3(-5.87,1.38+0.83*s,-94.83),39+9*s,
				Vector3(-3.21,3.65,-93.21),1.18)
	if i >= 240:
		boy.global_position = Vector3(boy.camera.global_position.x,0,boy.camera.global_position.z)


func _walk() -> void:
	scene = load(str(GameState.ACTS[2].scene)).instantiate()
	scene.play_intro = false
	add_child(scene)
	boy = scene.player
	fx = scene.get_node("GarrisonStreet")
	for tick in 12:
		await get_tree().physics_frame
	scene._apply_options(PackedStringArray(["--garrison","--pos=-0.76,0.04,-82.08","--look=-0.76,1.51,-98"]))
	scene.remember_place("Garrison")
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	Sfx.played.connect(_monitor)
	print("WALK START ", Engine.get_frames_drawn())
	Input.action_press("move_forward")
	for tick in 19 * hz:
		await get_tree().physics_frame
		_index = tick
		if boy.global_position.z < -91.75:
			Input.action_release("move_forward")
			var t := fx._elapsed
			var target := Vector3(-5.83,2.11,-95.1)
			target = target.lerp(Vector3(-4.86,0.29,-92.27),smoothstep(6.6,8.35,t))
			target = target.lerp(Vector3(-5.84,1.19,-94.92),smoothstep(9.03,10.64,t))
			target = target.lerp(Vector3(-4.02,0.28,-97.7),smoothstep(11.02,12.76,t))
			target = target.lerp(Vector3(-5.87,3.73,-96.75),smoothstep(13.71,15.92,t))
			var a := smoothstep(3.45,4.73,t)
			boy.look_towards((boy.global_position+Vector3(0,1.52,-5)).lerp(target,a))
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
		if fx.finished and fx.alert_time() < 0:
			break
	Input.action_release("move_forward")
	print("WALK END ", Engine.get_frames_drawn(), " ",boy.global_position," suspicion ",suspicion)
	Sfx.played.disconnect(_monitor)
	_check(recorded == AUDIO and fx.finished and not fx.running and fx.damaged, "one full sequence on foot")
	_check(fx.glass.settled == 120 and fx.roof.fallen == fx.roof.total, "debris remains after all clear")
	_check(scene.guide_stage() == "GARRISON" and scene.scouted.is_empty() and suspicion == 0.0, "walk does not change observation or suspicion")
	scene.queue_free()
	await get_tree().create_timer(3.25,true,false,true).timeout
	print("DAMAGE WALK failures ", failures)
	get_tree().quit(1 if failures else 0)
