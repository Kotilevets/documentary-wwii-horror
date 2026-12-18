extends "res://tools/check_study_props.gd"
## Capture identical views in this checkout and the preceding clean project.
## --baseline skips the new geometry checks on the previous checkout only.

const SPOTS := {
	"cart": Vector3(11.45, 0, 0.52),
	"well": Vector3(-4.81, 0, 4.12),
	"fence": Vector3(-8.74, 0, 3.92),
	"ruin": Vector3(5.33, 0.04, -18.0),
	"table": Vector3(1.4, 0, 9.4),
	"bench": Vector3(1.4, 0, 8.6),
}


func _run() -> void:
	stock = OS.get_cmdline_user_args().has("--baseline") or OS.get_cmdline_user_args().has("--stock-props")
	GameState.settings["scenery"] = true
	await _village()
	await _burned()
	await _quarters()
	await get_tree().create_timer(0.45, true, false, true).timeout
	print("YARD failures ", failures)
	get_tree().quit(1 if failures else 0)


func _solid(level: LevelBase, path: String, key: String) -> MeshInstance3D:
	var mesh := level.get_node_or_null(path) as MeshInstance3D
	if stock:
		_check(mesh == null, key + " absent in previous layout")
		return null
	_check(mesh != null and mesh.is_visible_in_tree(), key + " in scene")
	if mesh == null:
		return null
	var bb := mesh.global_transform * mesh.get_aabb()
	print(key, " bounds ", bb, " triangles ", mesh.mesh.get_faces().size() / 3)
	_check(mesh.global_position.distance_to(SPOTS[key]) < 0.003 and absf(bb.position.y - mesh.global_position.y) < 0.003,
			key + " rests on its support")
	_check(mesh.mesh.get_surface_count() == 1 and mesh.mesh.get_faces().size() <= 8000 * 3,
			key + " single surface and triangle budget")
	var body := mesh.get_node_or_null("Solid") as StaticBody3D
	_check(body != null and body.get_child_count() == 1 and body.collision_layer == 1,
			key + " part of sight and navigation")
	return mesh


func _ray(level: LevelBase, a: Vector3, b: Vector3) -> Dictionary:
	return level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


func _hits(level: LevelBase, mesh: MeshInstance3D, a: Vector3, b: Vector3) -> bool:
	var hit := _ray(level, mesh.to_global(a), mesh.to_global(b))
	return hit.get("collider") == mesh.get_node("Solid")


func _route(level: LevelBase, start: Vector3, finish: Vector3, label: String) -> void:
	var nav := level.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(nav, start, finish, true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	print("Route ", label, " ", length, " m")
	_check(path.size() >= 2 and path[0].distance_to(start) < 0.65 and path[-1].distance_to(finish) < 0.65
			and length < start.distance_to(finish) * 1.65 + 0.4, label)


func _village() -> void:
	var level := _level(0, Vector3(8.93, 1.51, 4.2), Vector3(11.45, 0.68, 0.52), 37)
	await _frames(8)
	var cart := _solid(level, "Yard/Cart", "cart")
	var well := _solid(level, "Yard/Well", "well")
	var fence := _solid(level, "Yard/Fence", "fence")
	if cart:
		_check(_hits(level, cart, Vector3(0.62, 0.495, 1.4), Vector3(0.62, 0.495, 0)), "cart axle stops a ray")
		_check(not _hits(level, cart, Vector3(-1, 0.12, 0.8), Vector3(-1, 0.12, -0.8)), "space below shafts open")
	if well:
		_check(_hits(level, well, Vector3(0, 0.41, 1.25), Vector3(0, 0.41, 0)), "well side is solid")
	if fence:
		_check(_hits(level, fence, Vector3(1.185, 0.42, 0.8), Vector3(1.185, 0.42, -0.8)), "post is solid")
	await _take(level, "cart", Vector3(9.26, 1.41, 3.91), Vector3(11.47, 0.635, 0.52), 33)
	await _take(level, "well", Vector3(-5.96, 1.515, -0.544), Vector3(-4.81, 1.285, 4.12), 41)
	await _take(level, "fence", Vector3(-7.324, 1.103, 1.037), Vector3(-8.74, 0.687, 3.92), 36)
	_route(level, Vector3(6, 0.05, 2), Vector3(1.5, 0.05, 2.3), "search team can reach doorway")
	_route(level, Vector3(7.5, 0.05, -4), Vector3(11.37, 0.05, -4), "barn entrance remains accessible")
	_route(level, Vector3(-2, 0.05, 1.5), Vector3(-4, 0.05, -8), "west patrol clear")
	level.queue_free()
	await _frames(2)


func _burned() -> void:
	var level := _level(1, Vector3(1.35, 1.4, -16.24), Vector3(5.33, 1.07, -18), 42)
	await _frames(8)
	var wall := _solid(level, "Layout/AshYard/Ruin", "ruin")
	await _take(level, "ruin", Vector3(1.24, 1.46, -16.61), Vector3(5.33, 1.278, -18), 44)
	if wall:
		_check(not _hits(level, wall, Vector3(-0.49, 1.38, 0.86), Vector3(-0.49, 1.38, -0.62)),
				"empty window passes sight")
		_check(_hits(level, wall, Vector3(-0.49, 0.35, 0.86), Vector3(-0.49, 0.35, -0.62)),
				"lower logs block sight")
		var blocked := 0
		var clear := 0
		for i in range(-9, 10):
			for j in range(7, 18):
				var u := Vector3(i * 0.1, j * 0.1, 0)
				if _hits(level, wall, u + Vector3.BACK, u + Vector3.FORWARD):
					blocked += 1
				else:
					clear += 1
		_check(clear > 15 and blocked > 15, "sight passes through gaps but not the wall")
	_route(level, Vector3(0, 0.05, -16), Vector3(3, 0.05, -30), "patrol stays on the road")
	_route(level, Vector3(0, 0.05, -26), Vector3(6.76, 0.05, -25.91), "kettle still reachable")
	_route(level, Vector3(0, 0.05, -26), Vector3(-6.76, 0.05, -25.91), "bread still reachable")
	level.queue_free()
	await _frames(2)


func _quarters() -> void:
	var level := _level(2, Vector3(0, 1.3, 10.8), Vector3(1.4, 0.56, 9.4), 41)
	await _frames(8)
	var table := _solid(level, "Layout/Dugout/Table", "table")
	var bench := _solid(level, "Layout/Dugout/Bench", "bench")
	for spot: String in ["table", "bench"]:
		var top := 0.78 if spot == "table" else 0.42
		var p: Vector3 = SPOTS[spot] + Vector3(0.06, 0, -0.033)
		var hit := _ray(level, p + Vector3.UP * 1.4, p)
		_check(not hit.is_empty() and absf(hit.position.y - top) < 0.003, spot + " load surface unchanged")
	for marker in ["Bundle", "Sample"]:
		var p := (level.get_node(marker) as Node3D).global_position
		_check(_ray(level, Vector3(0.44, 1.43, 9.93), p + Vector3.UP * 0.019).is_empty(),
				"view to " + marker + " is clear")
	await _take(level, "table", Vector3(0.417, 1.258, 10.98), Vector3(1.404, 0.448, 9.42), 42)
	await _take(level, "bench", Vector3(0.774, 0.76, 7.279), Vector3(1.38, 0.305, 8.635), 35)
	_route(level, Vector3(0, 0.05, 10.8), Vector3(0, 0.05, 3.35), "dugout exit clear")
	level.queue_free()
	await _frames(2)
