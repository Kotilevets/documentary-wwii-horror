class_name PropVisual
extends RefCounted
## Optional presentation of a prop. The gameplay scene owns the original
## Mesh, transforms, interaction signal, shapes and attachment points.


static func create(id: String, layers: int) -> Node3D:
	if id.is_empty() or not id.is_valid_ascii_identifier():
		return null
	var path := "res://assets/visuals/%s.tscn" % id
	if not ResourceLoader.exists(path):
		path = "res://assets/models/%s.glb" % id
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	# A wrapper can still be on disk while its source GLB is being replaced.
	for dependency in ResourceLoader.get_dependencies(path):
		var source := dependency.split("::")[-1]
		if not ResourceLoader.exists(source):
			return null
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if packed == null or not packed.can_instantiate():
		return null
	var model := packed.instantiate()
	if model == null:
		return null
	if not prepare(model, layers):
		model.free()
		push_warning("Ignoring incompatible visual: " + path)
		return null
	return model as Node3D


## Validate before entering the tree. Imported collisions, cameras, audio,
## scripts and groups must never participate in a level.
static func prepare(model: Node, layers: int) -> bool:
	if not model is Node3D:
		return false
	var nodes: Array[Node] = [model]
	nodes.append_array(model.find_children("*", "", true, false))
	var has_mesh := false
	for node in nodes:
		if node.get_script() != null or not node.get_groups().is_empty():
			return false
		if node is AnimationPlayer:
			node.autoplay = ""
			continue
		if node.get_class() not in ["Node3D", "MeshInstance3D", "Skeleton3D", "BoneAttachment3D", "Marker3D"]:
			return false
		if (node as Node3D).top_level:
			return false
		if node is MeshInstance3D:
			var part := node as MeshInstance3D
			if part.mesh == null or part.mesh.get_surface_count() == 0:
				return false
			for surface in part.mesh.get_surface_count():
				var material := part.get_active_material(surface)
				if material != null and not material is BaseMaterial3D:
					return false
			part.layers = layers
			# The model is still detached, so is_visible_in_tree() is false.
			var ancestor: Node3D = part
			while ancestor != null and ancestor.visible:
				ancestor = ancestor.get_parent() as Node3D
			if ancestor == null:
				has_mesh = true
	return has_mesh


## A "use" clip can move only the imported visual. A missing or unsuitable
## clip leaves the prop static. Never wait for animation to accept an action.
static func bind_use(model: Node3D, interacted: Signal) -> void:
	for node in model.find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		if player.has_animation(&"use") and _local_clip(player):
			interacted.connect(func(_actor: Node) -> void:
				player.stop()
				player.play(&"use"))
			return


static func _local_clip(player: AnimationPlayer) -> bool:
	if player.root_node.is_absolute():
		return false
	var root := player.get_node_or_null(player.root_node)
	if root == null:
		return false
	var clip := player.get_animation(&"use")
	if clip.loop_mode != Animation.LOOP_NONE or player.animation_get_next(&"use") != &"":
		return false
	for i in clip.get_track_count():
		if clip.track_get_type(i) not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D,
				Animation.TYPE_SCALE_3D, Animation.TYPE_BLEND_SHAPE]:
			return false
		var path := clip.track_get_path(i)
		if path.is_absolute() or root.get_node_or_null(path) == null:
			return false
	return true
