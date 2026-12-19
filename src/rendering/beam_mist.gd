extends MeshInstance3D
## Thin layers of damp air inside the existing searchlight. Opaque meshes
## write the tower's shadow map. Lighting, including the moving shadow in
## the haze, is evaluated by that same lamp on every visible fragment.
const Wear := preload("res://src/rendering/road_wear.gd")
const HAZE := preload("res://src/rendering/shaders/beam_mist.gdshader")
const LEVELS := [0.048, 0.116, 0.215, 0.365, 0.566, 0.846, 1.17, 1.55]
var _mist := ShaderMaterial.new()
var _elapsed := 0.0


static func attach(tower: SearchlightTower) -> void:
	var turn := tower.lamp.get_parent_node_3d()
	if turn.has_node("BeamMist"):
		return
	var bed = new()
	bed.name = "BeamMist"
	turn.add_child(bed)
	bed._setup(tower)


func _setup(tower: SearchlightTower) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var source := tower.lamp.global_position
	var down := source.y - tower.global_position.y
	var far := tower.beam_range
	var width := tan(deg_to_rad(tower.lamp.spot_angle + 1.0))
	# Horizontal slices rotate with the real pan, never with the viewer.
	# The top one is the faintest. The ray from the light travels further
	# than the ray along the ground, so the cone clips its own far end.
	for h: float in LEVELS:
		var near := (down - h) / tan(deg_to_rad(tower.tilt_down + tower.lamp.spot_angle + 1.0))
		for p: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
				Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			var d := lerpf(near, far, p.y)
			surface.set_uv(Vector2(h, d))
			surface.add_vertex(Vector3((2.0 * p.x - 1.0) * d * width, h - down, -d))
	mesh = surface.commit()
	_mist.shader = HAZE
	_mist.set_shader_parameter(&"lamp", source)
	_mist.set_shader_parameter(&"mist_map", Wear.noise_tile())
	material_override = _mist
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	GameState.settings_changed.connect(_refresh)
	Perception.suppression_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = GameState.flag("scenery") and GameState.graphics_quality() > 0 and not Perception.is_suppressed()
	set_process(visible and not GameState.flag("reduce_motion"))


func _process(dt: float) -> void:
	_elapsed += dt
	_mist.set_shader_parameter(&"elapsed", _elapsed)
