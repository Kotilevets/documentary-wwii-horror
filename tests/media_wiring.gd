extends Node
## Exercise the same scene paths with the installed kit and with no optional art.
## Use -- --fallback only in a clean fixture without models, maps or preview MP3s.
const ITEMS := ["bread", "bandage", "doc_kommandantur_order", "doc_registration_notice",
		"doc_arbeitsamt_summons", "forged_pass"]
var failures := 0
var checks := 0
var fallback := false


func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL  ", label)


func check_surfaces(parent: Node, layer: int, id: String) -> void:
	var visible_meshes := 0
	for child in parent.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if not part.is_visible_in_tree() or part.mesh == null:
			continue
		visible_meshes += 1
		verify(part.layers == layer, id + " render layer")
		for index in part.mesh.get_surface_count():
			var m := part.get_active_material(index)
			verify(ColorMask.channel_of(m) == ColorMask.Channel.INTERACTIVE, id + " stencil")
			if not fallback:
				verify(m is BaseMaterial3D and m.albedo_texture != null, id + " palette after tint")
	verify(visible_meshes > 0, id + " visible mesh")


func check_world(prop: Interactable, id: String) -> void:
	var mesh := prop.get_node("Mesh") as MeshInstance3D
	var shape := prop.get_node("Shape") as CollisionShape3D
	verify(prop.visual_id == id and mesh.visible == fallback, id + " selected visual")
	verify(shape.shape != null and not shape.disabled and prop.collision_layer == 8
			and prop.collision_mask == 0, id + " interaction")
	verify(prop.find_children("*", "CollisionShape3D", true, false).size() == 1, id + " unique shape")
	check_surfaces(prop, mesh.layers, id)


func _ready() -> void:
	call_deferred("_exercise")


func _exercise() -> void:
	fallback = OS.get_cmdline_user_args().has("--fallback")
	Inventory.clear()
	var bag := SatchelView.new()
	add_child(bag)
	for id in ITEMS:
		var pickup := preload("res://src/interaction/pickup.tscn").instantiate() as Pickup
		pickup.item = load("res://assets/data/items/%s.tres" % id)
		add_child(pickup)
		check_world(pickup, id)
		pickup.interact(self)
		verify(pickup.is_queued_for_deletion() and Inventory.has_item(id), id + " collected")
	verify(Inventory.documents.size() == 3, "three document IDs")
	bag.open()
	for id in ITEMS:
		var holder := bag.get_node_or_null("Item_" + id)
		verify(holder != null, id + " stored")
		if holder:
			check_surfaces(holder, SatchelView.LAYER, id + " satchel")
	bag.close()
	Inventory.clear()
	var hatch := preload("res://src/interaction/cellar_hatch.tscn").instantiate() as HideSpot
	add_child(hatch)
	check_world(hatch, "cellar_hatch")
	verify(hatch.view_point == hatch.get_node("ViewPoint"), "hatch socket")
	var door := preload("res://src/props/izba_door.tscn").instantiate() as IzbaDoor
	add_child(door)
	check_world(door.latch, "door_latch")
	var before := door.is_open
	door.latch.interact(self)
	verify(door.is_open != before and door.get_node("Panel").collision_layer == 16,
			"door moves through its existing signal")
	var animators := door.latch.find_children("*", "AnimationPlayer", true, false)
	if not fallback:
		verify(animators.size() == 1 and animators[0].current_animation == "use", "latch clip")
	var wall := (door.get_node("Panel/Mesh") as MeshInstance3D).get_active_material(0) as BaseMaterial3D
	verify(wall != null and wall.albedo_texture != null and
			wall.albedo_texture.resource_path.contains("/pbr/") != fallback, "door material")
	var act := preload("res://src/scenes/act3_garrison/act3_garrison.tscn").instantiate()
	var bundle := act.get_node("Bundle") as Interactable
	act.remove_child(bundle)
	act.free()
	add_child(bundle)
	check_world(bundle, "pass_bundle")
	for cue in ["menu", "dream", "dugout"]:
		var scene := Node.new()
		add_child(scene)
		SceneMusic.start(scene, cue)
		SceneMusic.start(scene, cue)
		var track := scene.get_node_or_null("SceneMusic") as AudioStreamPlayer
		if fallback or not FileAccess.file_exists(SceneMusic.PREVIEW):
			verify(track == null, cue + " silent")
		else:
			var config := ConfigFile.new()
			config.load(SceneMusic.PREVIEW)
			var filename := str(config.get_value("tracks", cue, ""))
			var present := FileAccess.file_exists("res://music/" + filename)
			verify((track != null) == present, cue + " availability")
			if present and track != null:
				verify(track.playing and scene.get_child_count() == 1 and track.bus == Sfx.WORLD_BUS
						and track.stream is AudioStreamMP3 and not track.stream.loop, cue + " preview")
				track.stop()
		scene.free()
	await get_tree().process_frame
	# Real door and pickup recordings may outlast this scene-level test.
	await get_tree().physics_frame
	for source in find_children("*", "AudioStreamPlayer3D", true, false):
		source.stop()
		source.queue_free()
	await get_tree().create_timer(0.5).timeout
	print("MEDIA CHECKS ", checks, ", failures ", failures, ", fallback ", fallback)
	get_tree().quit(1 if failures else 0)
