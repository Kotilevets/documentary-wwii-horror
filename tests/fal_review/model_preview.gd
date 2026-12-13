extends PanelContainer
## Standalone F6 review. No gameplay scripts or imported resources are edited.

const ROOT := "res://assets/models/fal_review/"
const IDS := ["human/base", "human/rig", "human/idle", "human/walk", "human/run", "shepherd/base"]
const TITLES := ["Человек", "Скелет", "Ожидание", "Ходьба", "Бег", "Овчарка"]

@onready var stage: Control = $Layout/Stage
@onready var camera: Camera3D = $Layout/Stage/Render/Studio/Camera
@onready var frame: Node3D = $Layout/Stage/Render/Studio/Frame
@onready var picture: TextureRect = $Layout/Stage/Picture
@onready var status: Label = $Layout/Controls/Status
@onready var play_button: Button = $Layout/Controls/Play
@onready var reset_button: Button = $Layout/Controls/Reset

var selected := 0
var actor: Node3D
var player: AnimationPlayer
var clip := ""
var yaw := 0.0
var pitch := 0.0
var zoom := 1.0
var model_size := Vector3.ONE


func _ready() -> void:
	var group := ButtonGroup.new()
	for i in IDS.size():
		var tab := Button.new()
		tab.text = "%d   %s" % [i + 1, TITLES[i]]
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 42
		tab.focus_mode = Control.FOCUS_NONE
		tab.toggle_mode = true
		tab.button_group = group
		tab.add_theme_color_override("font_pressed_color", Color("f4c884"))
		tab.pressed.connect(_select.bind(i))
		$Layout/Options.add_child(tab)
	stage.gui_input.connect(_orbit)
	stage.resized.connect(_aim)
	reset_button.pressed.connect(_reset_view)
	play_button.pressed.connect(_toggle)
	_select(0)


func _select(index: int) -> void:
	if actor != null:
		frame.remove_child(actor)
		actor.queue_free()
	actor = null
	player = null
	clip = ""
	picture.texture = null
	play_button.text = "Запустить"
	play_button.disabled = true
	reset_button.disabled = true
	selected = wrapi(index, 0, IDS.size())
	$Layout/Options.get_child(selected).button_pressed = true
	var file: String = IDS[selected] + ".glb"
	$Layout/Header/Source.text = file
	var path := ROOT + file
	if not ResourceLoader.exists(path, "PackedScene"):
		_still("Нет импорта GLB")
		return
	var scene := ResourceLoader.load(path, "PackedScene") as PackedScene
	if scene == null or not scene.can_instantiate():
		_still("Не удалось открыть GLB")
		return
	var model := scene.instantiate()
	if not model is Node3D or not _visual_only(model):
		if model != null:
			model.free()
		_still("Лишние узлы в GLB")
		return
	actor = model
	frame.transform = Transform3D.IDENTITY
	frame.add_child(actor)
	var box := AABB()
	var meshes := 0
	for node in [actor] + actor.find_children("*", "", true, false):
		if node is MeshInstance3D and node.mesh and node.is_visible_in_tree() and node.layers:
			var bounds := _rest_bounds(node)
			if not bounds.has_surface():
				continue
			box = bounds if meshes == 0 else box.merge(bounds)
			meshes += 1
		elif node is AnimationPlayer and player == null and selected in [2, 3, 4]:
			_pick_clip(node)
	var span := box.size[box.get_longest_axis_index()]
	if meshes == 0 or not box.is_finite() or span < 0.00001:
		frame.remove_child(actor)
		actor.queue_free()
		actor = null
		player = null
		_still("Нет видимой геометрии")
		return
	# Fit the source in a neutral frame. Do not edit the animated root.
	var ratio := 2.0 / span
	frame.scale = Vector3.ONE * ratio
	frame.position = -box.get_center() * ratio
	model_size = box.size * ratio
	reset_button.disabled = false
	_reset_view()
	status.text = "GLB   ·   Меши %d   ·   %.2f × %.2f × %.2f м" % [meshes, box.size.x, box.size.y, box.size.z]
	if player != null:
		player.active = true
		player.animation_finished.connect(_finished)
		play_button.disabled = false
		status.text += "   ·   %s   ·   %.2f с" % [clip, player.get_animation(clip).length]
	elif selected in [2, 3, 4]:
		status.text += "   ·   Нет доступного клипа"


func _rest_bounds(instance: MeshInstance3D) -> AABB:
	var local_box := instance.get_aabb()
	var skin := instance.skin
	if skin == null:
		return instance.global_transform * local_box
	var skeleton := instance.get_node_or_null(instance.skeleton) as Skeleton3D
	if skeleton == null:
		return AABB()
	# Skin vertices live in bind space. The inverse binds cancel the armature's
	# unit scale, which the mesh node transform by itself would apply twice.
	# At rest these transforms normally agree. Merge to cover differing binds.
	var bounds := AABB()
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		var bone_name := skin.get_bind_name(i)
		if not bone_name.is_empty():
			bone = skeleton.find_bone(bone_name)
		if bone < 0 or bone >= skeleton.get_bone_count():
			return AABB()
		var rest := skeleton.global_transform * skeleton.get_bone_global_rest(bone)
		var box := (rest * skin.get_bind_pose(i)) * local_box
		bounds = box if i == 0 else bounds.merge(box)
	return bounds


func _still(reason: String) -> void:
	var path := "res://tests/fal_review/" + String(IDS[selected]).get_slice("/", 0) + ".png"
	if ResourceLoader.exists(path, "Texture2D"):
		picture.texture = ResourceLoader.load(path, "Texture2D") as Texture2D
	status.text = reason + ("   ·   Статичное превью PNG" if picture.texture != null else "   ·   Превью отсутствует")


# Inspect the imported tree before adding it. Autoplay and non-visual nodes
# cannot enter the studio. Only the selected player is activated later.
func _visual_only(model: Node3D) -> bool:
	for node in [model] + model.find_children("*", "", true, false):
		if node.get_script() != null:
			return false
		if node is AnimationPlayer:
			node.autoplay = ""
			node.active = false
		elif node.get_class() not in ["Node", "Node3D", "MeshInstance3D", "Skeleton3D", "BoneAttachment3D"]:
			return false
	return true


func _pick_clip(candidate: AnimationPlayer) -> void:
	var origin := candidate.get_node_or_null(candidate.root_node)
	if origin == null or not (origin == actor or actor.is_ancestor_of(origin)):
		return
	for name_in_library in candidate.get_animation_list():
		if String(name_in_library).get_file().to_upper() == "RESET":
			continue
		var animation := candidate.get_animation(name_in_library)
		if animation == null or animation.length <= 0.0:
			continue
		var allowed := animation.get_track_count() > 0
		for i in animation.get_track_count():
			if animation.track_get_type(i) not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D, Animation.TYPE_BLEND_SHAPE]:
				allowed = false
				break
			var path := animation.track_get_path(i)
			var target := origin.get_node_or_null(NodePath(path.get_concatenated_names()))
			if target == null or not (target == actor or actor.is_ancestor_of(target)):
				allowed = false
				break
		if allowed:
			player = candidate
			clip = name_in_library
			return


func _toggle() -> void:
	if player == null:
		return
	if player.is_playing():
		player.pause()
		play_button.text = "Продолжить"
	else:
		player.play(clip)
		play_button.text = "Пауза"


func _finished(_clip: StringName) -> void:
	play_button.text = "Повторить"


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.is_command_or_control_pressed() or event.alt_pressed:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_6:
		_select(event.keycode - KEY_1)
	elif event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
		_select(selected + (1 if event.keycode == KEY_RIGHT else -1))
	elif event.keycode == KEY_SPACE:
		_toggle()
	elif event.physical_keycode == KEY_R or event.keycode == KEY_R:
		_reset_view()
	else:
		return
	get_viewport().set_input_as_handled()


func _orbit(event: InputEvent) -> void:
	if actor == null:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.01
		pitch = clampf(pitch + event.relative.y * 0.008, -1.2, 1.2)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom = clampf(zoom * (1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12), 0.5, 5.0)
	else:
		return
	_aim()


func _reset_view() -> void:
	yaw = 0.0
	pitch = 0.0
	zoom = 1.0
	_aim()


func _aim() -> void:
	if actor == null or stage.size.x <= 0 or stage.size.y <= 0:
		return
	camera.position = Vector3(0, 0, 5).rotated(Vector3.RIGHT, -pitch).rotated(Vector3.UP, yaw)
	camera.look_at(Vector3.ZERO)
	# Orthographic projection. Keep the whole bounding box in view when
	# orbiting around a long model, even in a narrow window.
	var width := camera.basis.x.abs().dot(model_size)
	var height := camera.basis.y.abs().dot(model_size)
	var span := maxf(height, width * stage.size.y / stage.size.x)
	camera.size = 1.22 * maxf(span, 1.0) / zoom
