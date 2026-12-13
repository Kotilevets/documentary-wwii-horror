extends SceneTree
## Run in a disposable imported copy: godot --headless --path . --script res://tests/check_models.gd
## Static inspection only. No animation playback, retargeting or changes to the game.

const DIR := "res://assets/models/fal_review/"
const MODELS := ["human/base", "human/rig", "human/idle", "human/walk", "human/run", "shepherd/base"]
const CLIPS := ["human/idle", "human/walk", "human/run"]
const DRIFT_LIMIT_M := 0.02
var failures := 0
var warnings := 0
var rig_parents := {}


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	failures += 1
	printerr("FAIL  ", message)


func _run() -> void:
	for id in MODELS:
		var before := failures
		_inspect(id)
		if failures == before:
			print("PASS  ", id)
	print("MODEL CHECKS ", MODELS.size(), ", failures ", failures, ", warnings ", warnings)
	quit(1 if failures > 0 else 0)


func _inspect(id: String) -> void:
	var path := DIR + id + ".glb"
	if not ResourceLoader.exists(path, "PackedScene"):
		_fail("missing or not imported: " + path)
		return
	var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
	if scene == null or not scene.can_instantiate():
		_fail("cannot load " + path)
		return
	var model := scene.instantiate()
	if model == null:
		_fail("cannot instantiate " + path)
		return
	# Keep the GLB off the live tree. Check every ancestor's visibility directly.
	var nodes: Array[Node] = [model]
	nodes.append_array(model.find_children("*", "", true, false))
	var visible_meshes := 0
	var skeleton: Skeleton3D
	for node in nodes:
		if node is MeshInstance3D and _visible_mesh(node):
			visible_meshes += 1
		if node is Skeleton3D and node.get_bone_count() > 0:
			if skeleton == null or node.get_bone_count() > skeleton.get_bone_count():
				skeleton = node
	if visible_meshes == 0:
		_fail(id + " has no visible mesh with surfaces")
	print(id, " visible meshes=", visible_meshes)
	if id == "human/rig" or id in CLIPS:
		if skeleton == null:
			_fail(id + " has no skeleton with bones")
		else:
			_check_skeleton(id, skeleton)
			if id in CLIPS:
				_check_clips(id, nodes, skeleton)
	model.free()


func _visible_mesh(instance: MeshInstance3D) -> bool:
	if instance.mesh == null or instance.mesh.get_surface_count() == 0 or instance.layers == 0:
		return false
	var node: Node = instance
	while node != null:
		if node is Node3D and not node.visible:
			return false
		node = node.get_parent()
	return true


func _check_skeleton(id: String, skeleton: Skeleton3D) -> void:
	var parents := {}
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		var parent := skeleton.get_bone_parent(i)
		if bone.is_empty() or parents.has(bone):
			_fail(id + " has an empty or duplicate bone name: " + bone)
		parents[bone] = skeleton.get_bone_name(parent) if parent >= 0 else ""
	print(id, " bones=", parents.size())
	# Compare parents by name, allowing different numeric bone indices.
	if id == "human/rig":
		rig_parents = parents
	elif rig_parents.is_empty():
		_fail(id + " cannot compare bones without human/rig")
	else:
		for bone in rig_parents:
			if not parents.has(bone) or parents[bone] != rig_parents[bone]:
				_fail("%s missing or reparented bone %s" % [id, bone])
		for bone in parents:
			if not rig_parents.has(bone):
				_fail("%s unexpected bone %s" % [id, bone])


## Translation keys are in the parent's axes. Include the armature scale
## for bones, but never multiply a node's own position by its own scale.
## The model is detached, so global_transform is unavailable.
func _position_basis(target: Node, bone: int) -> Basis:
	var basis := Basis.IDENTITY
	var parent := target.get_parent()
	if bone >= 0:
		var skeleton := target as Skeleton3D
		var parent_bone := skeleton.get_bone_parent(bone)
		if parent_bone >= 0:
			basis = skeleton.get_bone_global_rest(parent_bone).basis
		basis = basis.scaled(Vector3.ONE * skeleton.motion_scale)
		parent = skeleton
	while parent != null:
		if parent is Node3D:
			basis = parent.transform.basis * basis
		parent = parent.get_parent()
	return basis


func _check_clips(id: String, nodes: Array[Node], skeleton: Skeleton3D) -> void:
	var useful := 0
	for node in nodes:
		var player := node as AnimationPlayer
		if player == null:
			continue
		var origin := player.get_node_or_null(player.root_node)
		if origin == null:
			_fail(id + " has an unresolved AnimationPlayer root")
			continue
		for clip in player.get_animation_list():
			if String(clip).get_file().to_upper() == "RESET":
				continue
			var anim := player.get_animation(clip)
			if anim == null or anim.length <= 0.0:
				continue
			var label := "%s/%s" % [id, clip]
			var moving := 0
			for i in anim.get_track_count():
				var kind := anim.track_get_type(i)
				if kind not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
					continue
				if not anim.track_is_enabled(i) or anim.track_get_key_count(i) == 0:
					continue
				var path := anim.track_get_path(i)
				var target := origin.get_node_or_null(NodePath(path.get_concatenated_names()))
				if target == null:
					_fail("%s unresolved track %s" % [label, path])
					continue
				var bone_track := target == skeleton and path.get_subname_count() > 0
				var root_track := target == skeleton or target.is_ancestor_of(skeleton)
				var bone := -1
				if bone_track:
					var name := String(path.get_subname(0))
					bone = skeleton.find_bone(name)
					if bone < 0:
						_fail("%s unresolved bone %s" % [label, name])
						continue
					root_track = skeleton.get_bone_parent(bone) < 0 or name.to_lower().ends_with("hips") or name.to_lower().ends_with("pelvis")
				if anim.track_get_key_count(i) < 2:
					continue
				var first: Variant = anim.track_get_key_value(i, 0)
				var changed := false
				var measure := kind == Animation.TYPE_POSITION_3D and root_track
				var basis := _position_basis(target, bone) if measure else Basis.IDENTITY
				var peak := 0.0
				var drift := 0.0
				for key in range(1, anim.track_get_key_count(i)):
					var value: Variant = anim.track_get_key_value(i, key)
					if not first.is_equal_approx(value):
						changed = true
					if measure:
						var local_delta: Vector3 = value - first
						var delta := basis * local_delta
						drift = Vector2(delta.x, delta.z).length()
						peak = maxf(peak, drift)
				if changed and bone_track:
					moving += 1
				if measure:
					# Only the last minus the first key is net cycle drift.
					# Walking in place can still have sizeable mid-stride sway.
					print("%s %s XZ peak=%.5f m, cycle drift=%.6f m" % [label, path, peak, drift])
					if drift > DRIFT_LIMIT_M:
						warnings += 1
						print("WARN  %s %s ends %.4f m from its start in XZ. Check in-place playback." % [label, path, drift])
			print("%s length=%.3f s, changing bone tracks=%d" % [label, anim.length, moving])
			if moving > 0:
				useful += 1
	if useful == 0:
		_fail(id + " has no changing skeletal animation other than RESET")
