extends SceneTree

signal trigger(actor: Node)
var failures := 0

func verify(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var all_props = JSON.parse_string(FileAccess.get_file_as_string("res://tools/media_sources/props.json"))
	if not all_props is Array or all_props.size() != 9:
		printerr("Expected nine props in props.json")
		quit(1)
		return
	for entry in all_props:
		var id := str(entry.id)
		var model := PropVisual.create(id, 1 << 19)
		verify(model != null, id + " rejected")
		if model == null:
			continue
		root.add_child(model)
		var first := true
		var bounds := AABB()
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			verify(mesh.layers == 1 << 19, id + " layer")
			var box := mesh.global_transform * mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
			for i in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(i) as BaseMaterial3D
				verify(mat != null and mat.albedo_texture != null and mat.albedo_texture.get_width() == 256, id + " palette")
		var mm = entry.mm
		var expected := Vector3(mm[0],mm[1],mm[2]) / 1000.0
		verify(bounds.size.distance_to(expected) < 0.0005, id + " size")
		verify(bounds.get_center().length() < 0.0005, id + " origin")
		if id == "door_latch":
			PropVisual.bind_use(model, trigger)
			trigger.emit(null)
			var players := model.find_children("*","AnimationPlayer",true,false)
			verify(not players.is_empty(), "missing player")
			if not players.is_empty():
				var ap := players[0] as AnimationPlayer
				verify(ap.is_playing() and ap.current_animation == "use", "use binding")
				var slider := model.find_child("Slider",true,false) as Node3D
				if slider != null and ap.is_playing():
					ap.advance(0.15)
					verify(absf(slider.position.x - 0.021) < 0.0001, "slider offset")
					ap.advance(0.25)
					verify(slider.position.length() < 0.0001, "slider reset")
				else:
					verify(false,"slider node or clip")
		print(id, " ", bounds.size * 1000.0, " mm")
		model.free()
	verify(PropVisual.create("missing_kit_prop",1) == null, "missing prop fallback")
	print("FAILED=",failures)
	quit(1 if failures else 0)
