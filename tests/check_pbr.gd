extends SceneTree
func _initialize() -> void:
	var queue = JSON.parse_string(FileAccess.get_file_as_string("res://tools/media_sources/queue.json"))
	if not queue is Dictionary or queue.get("surfaces", []).size() != 24:
		printerr("Expected 24 materials in queue.json")
		quit(1)
		return
	var bad := 0
	for entry in queue.surfaces:
		var id := str(entry.id)
		var folder := "res://assets/textures/pbr/" + id + "/"
		var mat := Surfaces.material(id)
		var ok := mat != null and mat.albedo_texture != null and mat.normal_enabled and mat.normal_texture != null
		if ok:
			ok = mat.albedo_texture.resource_path == folder + "albedo.png" and mat.normal_texture.resource_path == folder + "normal.png"
			ok = ok and mat.ao_enabled and mat.ao_texture != null and mat.ao_texture.resource_path == folder + "orm.png"
			ok = ok and mat.roughness_texture == mat.ao_texture and mat.metallic_texture == mat.ao_texture
			ok = ok and mat.ao_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED
			ok = ok and mat.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			ok = ok and mat.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			ok = ok and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			ok = ok and mat.texture_repeat and mat.uv1_triplanar
		if not ok:
			bad += 1
			printerr("FAIL ", id)
	print("Materials checked 24, failed ",bad)
	quit(1 if bad else 0)
