extends SceneTree
## Route yardstick only. Traverse both sets of street corners with the live
## collision shape. Deliberately exclude combat, choice and reading times.
var h
var errors:=0
var total:=0.
func _initialize():
	_run.call_deferred()

func follow(to:Vector3) -> void:
	var a: Vector3=h.body.position
	for i in 550:
		var offset:Vector3=to-h.body.position
		offset.y=0
		if offset.length()<.012:
			return
		var delta:Vector3=offset.limit_length(.336)
		var contact=h.body.move_and_collide(delta)
		total+=delta.length()
		if contact!=null:
			print("BLOCK ",a," -> ",to," at ",h.body.position)
			errors+=1
			h.body.position=to
			return
	print("TIMEOUT ",a," -> ",to)
	errors+=1

func _run():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	var state=root.get_node("GameState")
	var profile := "user://timing79_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	state.save_path=profile
	state.reset()
	change_scene_to_file("res://src/scenes/long_way/approach.tscn")
	await scene_changed
	h=current_scene
	h.set_physics_process(false)
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	for variant in 2:
		h.state.choices=str(variant).repeat(9)
		h.state.seed=457+variant
		for leg in 9:
			h.state.leg=leg
			h.state.step=0
			h._chapter()
			await physics_frame
			await physics_frame
			var start:=total
			var audio:=.0
			for step in h.ep.steps.size():
				h.state.step=step
				h._pick_step()
				var target:Vector3=h.goal()
				var spot:Vector3=h.body.position
				target.y=spot.y
				target.x+=.83
				target.z+=.77
				if (step+variant)%2==0:
					follow(Vector3(target.x,spot.y,spot.z))
				else:
					follow(Vector3(spot.x,spot.y,target.z))
				follow(target)
				if h.dist()>4.2:
					errors+=1
				var sound: AudioStream=load("res://assets/audio/sfx/"+str(h.current.clip)+".ogg")
				audio+=sound.get_length()
			print("WALK79 ",variant," ",leg," ",snappedf(total-start,.1)," ",snappedf((total-start)/h.WALK,.1)," ",snappedf(audio,.1))
	print("Total ",total," m, errors ",errors)
	unload_current_scene()
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(profile+suffix):
			DirAccess.remove_absolute(profile+suffix)
	for i in 55:
		await process_frame
		OS.delay_msec(10)
	quit(0 if errors==0 else 3)
