extends SceneTree
## Inspect packed scenes without starting their scenes' _ready() callbacks.
## Only the explicitly listed environment builders enter an isolated viewport.
const MAX_LOCAL_SHADOWS := 4
const PACKED_ROOMS := {
	"src/scenes/act1_village/act1_village.tscn": ["IzbaA","IzbaB","Barn"],
	"src/scenes/act3_garrison/act3_garrison.tscn": ["OfficeScene"],
}
const ROOMS := {
	"home": "res://src/rendering/before_home.gd",
	"school": "res://src/rendering/before_school.gd",
	"neighbors": "res://src/rendering/before_neighbors.gd",
	"night": "res://src/scenes/interlude_night/night_layout.gd",
}

var failures := 0
var checked := 0
var rooms := 0
var _cache: Array[PackedScene] = []


func _initialize() -> void:
	_run.call_deferred()


func _fail(reason: String) -> void:
	printerr("FAIL ",reason)
	failures += 1


func _inspect(node: Node, visible: bool, path: String) -> int:
	var script := node.get_script() as Script
	if script != null and not script.can_instantiate():
		_fail(path+" invalid script at "+str(node.name))
	if node is Node3D:
		visible = visible and node.visible
	var shadows := 0
	if visible and (node is OmniLight3D or node is SpotLight3D):
		shadows = int(node.shadow_enabled and node.light_energy > 0.0)
	for child in node.get_children(true):
		shadows += _inspect(child,visible,path)
	return shadows


func _scene(path: String) -> void:
	var packed := load("res://"+path) as PackedScene
	if packed == null or not packed.can_instantiate():
		_fail(path+" cannot load PackedScene")
		return
	# Keep shared dependencies alive until the last test scene is loaded.
	_cache.append(packed)
	# Field initializers allocate unattached nodes that would normally
	# be parented in _ready(). Track only this synchronous instantiation.
	var before := Node.get_orphan_node_ids()
	var instance := packed.instantiate()
	if not instance:
		_fail(path+" cannot instantiate")
		return
	# A packed outdoor level can contain many separate rooms. This count
	# describes the saved tree, not the simultaneous budget of one room.
	var count := _inspect(instance,true,path)
	for section in PACKED_ROOMS.get(path,[]):
		var room := instance.get_node_or_null(NodePath(section))
		if not room:
			_fail(path+" missing room "+section)
			continue
		var active := _inspect(room,true,path)
		if active>MAX_LOCAL_SHADOWS:
			_fail("%s has %d local shadow lights" % [section,active])
		print("PACKED ROOM ",section," | active local shadows ",active)
	instance.free()
	for id in Node.get_orphan_node_ids():
		if id not in before and is_instance_id_valid(id):
			var pending := instance_from_id(id) as Node
			if pending and not pending.get_parent() and not pending.is_inside_tree():
				pending.free()
	print("SCENE ",path," | saved local shadows ",count)
	checked += 1


func _room(view: SubViewport, key: String) -> void:
	var script := load(ROOMS[key]) as Script
	if script == null or not script.can_instantiate():
		_fail("missing room "+key)
		return
	var room := script.new() as Node3D
	view.add_child(room)
	if key!="night":
		room.call("build")
		room.call("pose",3.4)
	else:
		room.call("block_doorway",true)
		room.call("flare",4.)
		room.call("_process",.1)
	var count := _inspect(room,true,key)
	if count>MAX_LOCAL_SHADOWS:
		_fail("%s has %d local shadow lights, limit %d" % [key,count,MAX_LOCAL_SHADOWS])
	print("ROOM ",key," | active local shadows ",count)
	room.free()
	rooms += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not FileAccess.file_exists(args[0]):
		_fail("pass a scene list from tools/verify.py")
		quit(1)
		return
	var paths := FileAccess.get_file_as_string(args[0]).split("\n",false)
	for path in paths:
		if not path.ends_with(".tscn") or path.is_absolute_path() or ".." in path.split("/"):
			_fail("unexpected scene name "+path)
			continue
		_scene(path)
	if checked==0 or checked!=paths.size():
		_fail("incomplete scene scan")
	_cache.clear()
	var view := SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	var state := root.get_node("GameState")
	var old: Dictionary = state.settings.duplicate(true)
	state.settings.graphics_quality = 2
	state.settings.scenery = true
	for key in ROOMS:
		_room(view,key)
	state.settings = old
	view.free()
	if rooms!=ROOMS.size():
		_fail("incomplete lighting scan")
	var routes := load("res://tests/route_saves.gd") as GDScript
	if not routes or not routes.check():
		_fail("route saves")
	print("INTEGRITY scenes=%d rooms=%d failures=%d" % [checked,rooms,failures])
	quit(1 if failures>0 else 0)
