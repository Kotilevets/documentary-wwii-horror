extends "res://tools/check_garrison_street.gd"
## Verify the street shower and its effect on the existing damage sequence.
const Weather := preload("res://src/rendering/garrison_weather.gd")
const VIEWS := {
	2:"start",46:"drizzle",89:"rain",110:"wall",151:"before",169:"impact",195:"after",208:"gap",
	222:"above",269:"lip",311:"edge",339:"stream",375:"side",395:"near",412:"wet",450:"spray",
	477:"glass",501:"macro",540:"drops",570:"frame",590:"teeth",616:"pool",649:"windows",679:"bank",
	711:"mirror",741:"ruts",776:"road",800:"late",821:"still",850:"pools",896:"end"
}
var weather: Weather


func _run() -> void:
	GameState.settings["graphics_quality"] = 1
	GameState.settings["scenery"] = true
	GameState.settings["reduce_motion"] = false
	GunfireAmbience.muted = false
	if OS.get_cmdline_user_args().has("--walk"):
		_fill.free()
		await _walk()
		return
	scene = _level(2,Vector3(0,1.52,-94.5),Vector3(-6,1.6,-95),52)
	boy = scene.player
	boy.breath.set_physics_process(false)
	fx = scene.get_node("GarrisonStreet")
	fx.set_process(false)
	fx.set_physics_process(false)
	weather = scene.get_node("FieldScenery/GarrisonWeather")
	weather.set_process(false)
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
	_checks_before()
	var movie := not Engine.get_write_movie_path().is_empty()
	var roll := movie and OS.get_cmdline_user_args().has("--roll")
	Stealth.noise_emitted.connect(_listen)
	if roll:
		print("TAKE START ", Engine.get_frames_drawn())
	for i in 900:
		if i < 520:
			fx._process(DT)
		_shot(i)
		var seconds := 1.0+i*0.128 if i < 100 else 13.8+(i-100)*DT
		if i >= 720:
			seconds += 18.5*smoothstep(720,834,i)
		weather.sample(seconds)
		weather._mix(DT)
		match i:
			2: _check(weather.intensity < 0.04 and weather.wetness < 0.25, "shower starts gently")
			150: _check(weather.gap == 0.0 and weather.intensity > 0.73 and not fx.damaged, "rain before the impact")
			164: _check(fx.damaged and weather.gap == 0.0, "glass breaks before the water spills")
			188: _check(weather.gap > 0.28 and weather.gap < 0.9, "runoff takes time to reach the ground")
			260: _check(weather.gap == 1.0 and fx.roof.fallen == fx.roof.total, "full flow over the missing tiles")
			420: _check(is_instance_valid(weather.stream) and weather.stream.playing and Sfx.is_world_bus(weather.stream.bus),
					"water audible at the wall")
			580: _check(fx.glass.broken and weather.wetness > 0.97 and fx.panes._openings[0].get_instance_shader_parameter(&"rain_glass").y > 0.97, "remaining panes wet")
			710: _check(not fx.running and weather.gap == 1.0, "runoff continues after all clear")
			870: _check(weather.wetness > 0.42 and not weather.drops.visible and not weather.stream.playing, "pools outlast the rain")
		if roll:
			await RenderingServer.frame_post_draw
		elif movie and VIEWS.has(i):
			await _frames(3)
			_still(VIEWS[i])
			if i in [89,269,412,501,649]:
				await _difference(i)
	if roll:
		print("TAKE END ", Engine.get_frames_drawn())
	Stealth.noise_emitted.disconnect(_listen)
	_check(_noise == 0 and scene.scouted.is_empty() and not Stealth.staring, "weather emits no investigation noise")
	_switches()
	scene.queue_free()
	await get_tree().create_timer(3.2,true,false,true).timeout
	_check(not is_instance_valid(weather), "weather exits with the street")
	print("RAIN failures ", failures)
	get_tree().quit(1 if failures else 0)


func _difference(i: int) -> void:
	var image := get_viewport().get_texture().get_image()
	var t := weather.elapsed
	match i:
		89: weather.drops.hide()
		269,412: weather.runoff.hide()
		501: fx.panes.wet(0.0, 0.0, 0.0)
		649: weather._mud.set_shader_parameter(&"shower",Vector3.ZERO)
	await _frames(3)
	_compare(image,"visible " + VIEWS[i], 0.014 if i == 649 else 0.0007)
	weather.sample(t)


func _checks_before() -> void:
	_check(Weather.sheltered(Vector3(0,1.45,7)) and Weather.sheltered(Vector3(80,1.35,-60))
			and not Weather.sheltered(Vector3(0,1.35,-95)), "dugout and interview room sheltered")
	_check(weather.find_children("*","CollisionObject3D",true,false).is_empty()
			and weather.find_children("*","Light3D",true,false).is_empty(), "no cover or light changes")
	weather.sample(20.0)
	Perception.push_suppression()
	weather._process(0.83)
	_check(weather.elapsed == 20.0, "document pauses the shower")
	Perception.pop_suppression()
	boy.camera.global_position = Vector3(0,1.35,8)
	weather._mix(1.0)
	_check(weather.bed.cover == 1.0 and weather.bed.roof.playing, "under the logs")
	boy.camera.global_position = Vector3(0,1.35,-95)
	weather._mix(1.0)
	_check(weather.bed.cover == 0.0 and weather.bed.yard.playing, "outdoor rain")
	weather.sample(0.0)
	weather._mix(1.0)


func _switches() -> void:
	for quality in 3:
		weather.configure(true,true,quality)
		_check(weather.drops.multimesh.visible_instance_count == Weather.COUNTS[quality], "density " + str(quality))
	weather.sample(18.0)
	weather.configure(true,false,1)
	var before := weather.elapsed
	weather._process(0.5)
	_check(weather.elapsed == before and not weather.drops.visible and not weather.runoff.visible
			and weather._road.get_shader_parameter(&"shower").y == 0.0, "no motion with static wet surfaces")
	weather.configure(false,false,1)
	_check(weather._soil.material_override == null and weather.wetness == 0.0 and not weather.bed.yard.playing
			and not weather.bed.roof.playing and not weather.stream.playing, "stock surfaces and silence")
	weather.configure(true,true,1)
	_check(weather._soil.material_override == weather._mud and weather.gap == 1.0
			and weather.runoff.visible and weather.drops.visible, "wet weather returns without a second blast")


func _shot(i: int) -> void:
	if i < 100:
		var s := smoothstep(-30,132,i)
		_camera(Vector3(-0.15-1.09*s,1.67,-89.28-s),Vector3(-5.84,2.1,-94.62),51,
				Vector3(-3.23,3.98,-93.39),0.84)
	elif i < 212:
		_camera(Vector3(-0.44,2.49,-94.85),Vector3(-5.87,2.72,-95.12),56,
				Vector3(-3.21,3.65,-95.21),1.02)
	elif i < 318:
		var s := smoothstep(197,346,i)
		_camera(Vector3(-4.27-0.09*s,5.86-0.77*s,-96.49-0.31*s),Vector3(-5.74,5.12-0.47*s,-97.6),40,
				Vector3(-4.64,6.91,-97.06),0.88)
	elif i < 389:
		var s := smoothstep(307,401,i)
		_camera(Vector3(-3.72,4.14-3.1*s,-96.87),Vector3(-5.53,4.44-4.1*s,-97.63),46,
				Vector3(-4.28,5.93-3.8*s,-96.71),0.61)
	elif i < 472:
		_camera(Vector3(-4.39,0.38,-96.94),Vector3(-5.37,0.185,-97.6),37,
				Vector3(-4.78,1.72,-96.57),0.47)
	elif i < 536:
		_camera(Vector3(-5.42,1.37,-94.72),Vector3(-5.928,1.352,-94.78),37,
				Vector3(-4.57,2.63,-95.52),0.58)
	elif i < 603:
		var s := smoothstep(530,623,i)
		_camera(Vector3(-5.06+0.35*s,1.35,-94.83-0.15*s),Vector3(-5.928,1.3,-94.94-0.06*s),40,
				Vector3(-4.57,2.63,-95.52),0.58)
	elif i < 721:
		var s := smoothstep(581,749,i)
		_camera(Vector3(-1.72,0.87+0.23*s,-94.74-0.73*s),Vector3(-3.07,0.015,-95.46-0.25*s),52,
				Vector3(-1.79,3.01,-95.31),0.52)
	elif i < 808:
		var s := smoothstep(708,827,i)
		_camera(Vector3(-0.02,0.51-0.13*s,-90.62-0.89*s),Vector3(-0.66,0.01,-93.41-s),43,
				Vector3(-1.54,2.41,-92.96),0.68)
	else:
		var s := smoothstep(801,917,i)
		_camera(Vector3(-0.82+s*0.68,1.49+0.32*s,-92.81+1.6*s),Vector3(-5.38,1.63+0.46*s,-95.26),55,
				Vector3(-3.21,3.68,-94.21),0.93)
	boy.global_position = Vector3(boy.camera.global_position.x,0.0,boy.camera.global_position.z)


func _walk() -> void:
	scene = load(str(GameState.ACTS[2].scene)).instantiate()
	scene.play_intro = false
	add_child(scene)
	boy = scene.player
	fx = scene.get_node("GarrisonStreet")
	weather = scene.get_node("FieldScenery/GarrisonWeather")
	for tick in 12:
		await get_tree().physics_frame
	scene._apply_options(PackedStringArray(["--garrison","--pos=-0.76,0.04,-82.08","--look=-0.76,1.51,-98"]))
	scene.remember_place("Garrison")
	weather.sample(14.0)
	var hz := Engine.physics_ticks_per_second
	var suspicion := 0.0
	print("WALK START ", Engine.get_frames_drawn())
	Input.action_press("move_forward")
	for tick in 19 * hz:
		await get_tree().physics_frame
		if boy.global_position.z < -91.75:
			Input.action_release("move_forward")
			var t := fx._elapsed
			var target := Vector3(-5.83,2.11,-95.1)
			target = target.lerp(Vector3(-5.67,4.35,-97.59),smoothstep(5.5,7.53,t))
			target = target.lerp(Vector3(-5.39,0.21,-97.62),smoothstep(8.03,10.48,t))
			target = target.lerp(Vector3(-2.87,0.07,-95.19),smoothstep(10.98,12.76,t))
			target = target.lerp(Vector3(-5.87,2.35,-95.75),smoothstep(14.11,16.3,t))
			boy.look_towards((boy.global_position+Vector3(0,1.52,-5)).lerp(target,smoothstep(3.45,4.73,t)))
		for guard in get_tree().get_nodes_in_group("enemies"):
			suspicion = maxf(suspicion,guard.suspicion)
		if fx.finished and fx.alert_time() < 0:
			break
	Input.action_release("move_forward")
	print("WALK END ", Engine.get_frames_drawn(), " ",boy.global_position," suspicion ",suspicion)
	_check(fx.finished and fx.damaged and weather.gap == 1.0, "rain and blast on foot")
	_check(is_instance_valid(weather.stream) and weather.stream.playing and weather.wetness > 0.92, "water runs from the damaged roof")
	_check(scene.guide_stage() == "GARRISON" and scene.scouted.is_empty() and suspicion == 0.0, "no changes to observation or suspicion")
	scene.queue_free()
	await get_tree().create_timer(3.25,true,false,true).timeout
	print("RAIN WALK failures ", failures)
	get_tree().quit(1 if failures else 0)
