extends SceneTree
## Rebuild with --headless --path . --script res://tests/bake_dream_motion.gd
## Reuse just the imported bone keys, never the duplicate mesh or player.

const DIR := "res://assets/models/fal_review/human/"
const TARGET := "res://assets/animations/dream_motion.res"
const BONES := ^"Armature/Skeleton3D"


func _initialize() -> void:
	var rig := _instance("rig")
	var skeleton := rig.get_node_or_null(BONES) as Skeleton3D if rig != null else null
	var ok := skeleton != null and skeleton.get_bone_count() == 24
	var library := AnimationLibrary.new()
	for id in ["idle", "walk", "run"]:
		if not ok:
			break
		var scene := _instance(id)
		var clip := _extract(scene, skeleton) if scene != null else null
		if scene != null:
			scene.free()
		ok = clip != null and library.add_animation(id, clip) == OK
		if ok:
			print(id, "  ", clip.length, " s  ", clip.get_track_count(), " tracks")
	if ok:
		ok = preload("res://src/rendering/dream_motion.gd").valid_clips(library, skeleton)
	if rig != null:
		rig.free()
	if not ok:
		printerr("No usable rig or matching clips. Previous library unchanged.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET.get_base_dir()))
	var result := ResourceSaver.save(library, TARGET, ResourceSaver.FLAG_COMPRESS)
	print("Saved ", TARGET, "  ", error_string(result))
	quit(0 if result == OK else 1)


func _instance(id: String) -> Node:
	var path := DIR + id + ".glb"
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var scene := load(path) as PackedScene
	return scene.instantiate() if scene != null and scene.can_instantiate() else null


func _extract(scene: Node, target: Skeleton3D) -> Animation:
	var sk := scene.get_node_or_null(BONES) as Skeleton3D
	var player := scene.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if sk == null or player == null or sk.get_bone_count() != target.get_bone_count():
		return null
	for i in sk.get_bone_count():
		if sk.get_bone_name(i) != target.get_bone_name(i) or sk.get_bone_parent(i) != target.get_bone_parent(i):
			return null
		if not sk.get_bone_rest(i).is_equal_approx(target.get_bone_rest(i)):
			return null
	if player.root_node != ^".." or player.get_animation_list().size() != 1:
		return null
	var clip := player.get_animation(player.get_animation_list()[0]).duplicate() as Animation
	clip.loop_mode = Animation.LOOP_LINEAR
	return clip
