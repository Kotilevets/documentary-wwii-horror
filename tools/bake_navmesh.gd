extends SceneTree
## Bake each act's navigation mesh and save it under res://assets/nav/.
## Layouts are built in code, so this runs the level, waits for
## RuntimeNavRegion, and stores the mesh. A later launch loads that file
## and does not parse the geometry again.
##
##   godot --headless --path . --script res://tools/bake_navmesh.gd

const SCENES := [
	"res://src/scenes/act1_village/act1_village.tscn",
	"res://src/scenes/act2_road/act2_road.tscn",
	"res://src/scenes/act3_garrison/act3_garrison.tscn",
]


func _init() -> void:
	_bake_all.call_deferred()


func _bake_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/nav"))
	for scene in SCENES:
		var packed := load(scene) as PackedScene
		if packed == null:
			push_error("bake_navmesh: cannot load %s" % scene)
			quit(1)
			return
		var level := packed.instantiate()
		root.add_child(level)
		var nav := level.get_node_or_null("Navigation") as RuntimeNavRegion
		if nav == null:
			push_error("bake_navmesh: no Navigation in %s" % scene)
			quit(1)
			return
		var waited := 0
		while not nav.is_baked and waited < 900:
			await process_frame
			waited += 1
		var mesh := nav.navigation_mesh
		var file := "res://assets/nav/%s.navmesh.res" % scene.get_file().get_basename()
		if mesh == null or mesh.get_polygon_count() == 0:
			push_error("bake_navmesh: empty mesh for %s" % scene)
			quit(1)
			return
		var err := ResourceSaver.save(mesh, file)
		print("bake_navmesh: %s polygons=%d -> %s (%s)" % [scene, mesh.get_polygon_count(), file, error_string(err)])
		if err != OK:
			quit(1)
			return
		level.queue_free()
		await process_frame
	quit(0)
