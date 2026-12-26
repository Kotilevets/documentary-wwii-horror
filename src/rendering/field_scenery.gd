extends Node3D
## Ground cover and airborne detail. Purely visual, on the same flat ground as
## the three act layouts. No collision, navigation, shadows or visibility logic.
## Wind clocks belong to the level so they stop during a pause.

const Hamlet := preload("res://src/rendering/hamlet.gd")
const RoadWear := preload("res://src/rendering/road_wear.gd")
const Verge := preload("res://src/rendering/verge.gd")
const GroundDetails := preload("res://src/rendering/ground_details.gd")
const Bark := preload("res://src/rendering/bark.gd")
const Woodland := preload("res://src/rendering/woodland.gd")
const Treeline := preload("res://src/rendering/treeline.gd")
const Ruins := preload("res://src/rendering/ruins.gd")
const Windfall := preload("res://src/rendering/windfall.gd")
const Weather := preload("res://src/rendering/village_weather.gd")
const GarrisonWeather := preload("res://src/rendering/garrison_weather.gd")

const BEND := """
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
uniform float seconds = 0.0;
uniform vec2 breeze = vec2(0.0);

void vertex() {
	// Sample a travelling gust at the clump, not once per blade corner.
	vec2 p = MODEL_MATRIX[3].xz;
	float broad = sin(dot(p, vec2(0.52, -0.23)) - 1.65 * seconds);
	float ripple = sin(dot(p, vec2(1.27, 0.92)) - 3.1 * seconds);
	float lean = 0.14 + 0.17 * broad + 0.07 * ripple;
	float h = max(0.0, VERTEX.y - MODEL_MATRIX[3].y);
	VERTEX.xz += (vec2(lean, -0.36 * lean + 0.06 * ripple) + breeze * 0.065) * h * UV.y;
	VERTEX.y -= 0.5 * lean * lean * h * UV.y;
}

void fragment() {
	ALBEDO = vec3(UV.x * mix(0.36, 1.0, UV.y));
	ROUGHNESS = 1.0;
}
"""

## A single override per level on the existing crown batches. World-space
## distance from the trunk weights the sway, so forks remain connected.
const RUSTLE := """
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
uniform float seconds = 0.0;
uniform vec2 breeze = vec2(0.0);

void vertex() {
	vec2 foot = MODEL_MATRIX[3].xz;
	float phase = dot(foot, vec2(0.52, -0.23)) - 1.65 * seconds;
	float gain = smoothstep(0.37, 3.2, length(VERTEX.xz - foot));
	// Apply the same world direction to differently rotated crowns.
	float gust = 0.14 * sin(phase) + 0.044 * sin(phase * 2.19 + VERTEX.y * 0.31);
	vec3 wind = vec3(gust, 0.032 * sin(phase + 0.7), -0.36 * gust);
	wind.xz += breeze * 0.058;
	VERTEX += wind * gain;
}

void fragment() {
	ALBEDO = vec3(0.024);
	ROUGHNESS = 1.0;
}
"""

const FALL := """
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
uniform float seconds = 0.0;
uniform float height;
uniform float travel;
uniform float period = 1.0;
uniform float shade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float t = fract(INSTANCE_CUSTOM.x + seconds * (0.8 + 0.4 * INSTANCE_CUSTOM.y) / period);
	float a = 15.0 * t + 6.28 * INSTANCE_CUSTOM.z;
	float curl = sin(a);
	float roll = 0.88 * curl;
	float s = sin(roll);
	float c = cos(roll);
	vec3 wing = VERTEX - origin;
	wing.xy = mat2(vec2(c, s), vec2(-s, c)) * wing.xy;
	NORMAL.xy = mat2(vec2(c, s), vec2(-s, c)) * NORMAL.xy;
	// Shrink at both ends instead of dissolving through a transparent pass.
	float extent = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.83, 1.0, t));
	VERTEX = origin + wing * extent;
	VERTEX.y += height * (1.0 - t + 0.032 * curl);
	VERTEX.xz += travel * vec2(t - 0.5 + 0.18 * curl, 0.19 * cos(a));
}

void fragment() {
	ALBEDO = vec3(shade);
	ROUGHNESS = 1.0;
}
"""

static var _tuft: ArrayMesh
static var _flake: ArrayMesh
var _grass: ShaderMaterial
var _air: ShaderMaterial
var _wind: ShaderMaterial
var _crowns: Node3D
var _plume: SmoulderSmoke
var _sway := false
var _drift: MultiMeshInstance3D
var _act := -1
var _elapsed := 0.0
var _rng := RandomNumberGenerator.new()
var _lanes: Array[CSGBox3D] = []
var _track: ShaderMaterial
var _trail: CSGBox3D
var _pads: Array[CSGBox3D] = []
var _ash: ShaderMaterial
var _wood: Node3D
var _bark_active := false
var _windfall: Windfall
var _draft: RefCounted
var _weather: Weather
var _shower: GarrisonWeather
var _camp_coat: RefCounted


func attach(level: LevelBase) -> void:
	_act = GameState.act_index(level.scene_file_path)
	if _act < 0 or _act > 2 or level.has_node("FieldScenery"):
		free()
		return
	name = "FieldScenery"
	level.add_child(self)
	if _act == 0:
		_draft = preload("res://src/rendering/house_draft.gd").new()
		_draft.listen(level)
	elif _act == 1 and level.has_node("CampDog"):
		_camp_coat = preload("res://src/rendering/patrol_cloth.gd").new()
		_camp_coat.bind(level.get_node("CampDog"))
	GameState.settings_changed.connect(_apply_settings)
	_apply_settings()


func _apply_settings() -> void:
	visible = GameState.flag("scenery")
	if _camp_coat:
		_camp_coat.set_enabled(visible)
	if visible and _grass == null:
		_plant()
	if visible != _bark_active:
		Bark.apply(_wood, visible)
		_bark_active = visible
		if _windfall != null:
			_windfall.show_foliage(visible)
	for lane in _lanes:
		lane.material_override = _track if visible else null
	if _trail != null:
		_trail.material_override = _track if visible else null
	for pad in _pads:
		pad.material_override = _ash if visible else null
	var moving := visible and not GameState.flag("reduce_motion")
	if _drift != null:
		_drift.visible = moving
	# Keep the original static crown meshes even with scenery disabled.
	var sway := moving and GameState.graphics_quality() > 0
	if _crowns != null and _sway != sway:
		_sway = sway
		for branch in _crowns.get_children():
			var stand := branch as MultiMeshInstance3D
			if stand != null:
				stand.material_override = _wind if sway else null
				stand.extra_cull_margin = 0.36 if sway else 0.0
	if _plume != null:
		_plume.visible = sway
		_plume.speed_scale = 1.0 if sway else 0.0
	if _draft:
		_draft.set_moving(moving)
	if _weather:
		_weather.configure(visible, moving, GameState.graphics_quality())
	if _shower:
		_shower.configure(visible, moving, GameState.graphics_quality())
	set_process(moving)


func _process(delta: float) -> void:
	_elapsed += delta
	if _weather:
		_weather.advance(_elapsed)
		var air := _weather.wind
		_grass.set_shader_parameter(&"breeze", air)
		_wind.set_shader_parameter(&"breeze", air)
		_plume.gravity = Vector3(air.x, 0.0, air.y) * 0.105
	if _shower:
		_grass.set_shader_parameter(&"breeze", _shower.wind)
		_wind.set_shader_parameter(&"breeze", _shower.wind)
	if _draft:
		_draft.advance(_elapsed)
	_grass.set_shader_parameter("seconds", _elapsed)
	_air.set_shader_parameter("seconds", _elapsed)
	if _sway:
		_wind.set_shader_parameter("seconds", _elapsed)


func _prepare_road() -> void:
	var level := get_parent()
	if _act == 0:
		_lanes.append(level.get_node("Road") as CSGBox3D)
	else:
		for child in level.get_node("Layout").get_children():
			if child is CSGBox3D and child.has_meta(&"lane"):
				_lanes.append(child)
			elif child is CSGBox3D and child.has_meta(&"trail"):
				_trail = child
	if _lanes.is_empty():
		return
	var main := _lanes[0]
	_track = RoadWear.make(main.material as StandardMaterial3D, main.position.x,
			main.size.x * 0.5, RoadWear.VILLAGE_SEED + _act * 7.0)
	if _trail != null:
		# Two stacked surfaces share the same world-space map. The worn
		# centre follows the footpath while the broad ruts return at the gate.
		_track.set_shader_parameter(&"footpath", Vector2(_trail.position.z, _trail.size.z * 0.5))
	if _act == 0:
		RoadWear.crossing(_track, -14.5, 1.8)
	if _lanes.size() == 2:
		var cross := _lanes[1]
		RoadWear.crossing(_track, cross.position.z, cross.size.z * 0.5)


func _plant() -> void:
	if _tuft == null:
		_tuft = _make_tuft()
		_flake = _make_flake()
	_rng.seed = 30593 + _act
	_grass = _material(BEND)
	_air = _material(FALL)
	_wind = _material(RUSTLE)
	var layout := "Forest" if _act == 0 else "Layout"
	_wood = get_parent().get_node(layout) as Node3D
	_crowns = _wood.get_node_or_null("ForestCrowns") as Node3D
	Woodland.attach(self, _wood)
	Treeline.new().attach(self, _act)
	if _act == 2:
		_windfall = Windfall.new()
		_windfall.attach(self, _wood)
	Hamlet.new().attach(self, _act)
	_prepare_road()
	if _act == 1:
		for child in get_parent().get_node("Layout/BurnedVillage").get_children():
			if child is CSGBox3D and child.has_meta(&"ash_pad"):
				_pads.append(child)
		if not _pads.is_empty():
			var size := _pads[0].size
			_ash = GroundDetails.ash_material(Vector2(size.x, size.z) * 0.5)
	GroundDetails.new().attach(self, _act)
	Ruins.new().attach(self, _act)
	Verge.attach(self, _act)
	match _act:
		0:
			_draft.furnish(self)
			_chimney_smoke()
			_weather = Weather.new()
			_weather.build(self, _track)
			# Short weeds under the windows. Leave the whole doorway clear.
			_band(Rect2(-3.1, 2.27, 3.3, 0.52), 12, 0.82)
			_band(Rect2(-4.46, 2.7, 0.72, 6.5), 14, 0.92)
			_band(Rect2(-11.5, 3.0, 5.2, 1.9), 14, 0.74)
			_band(Rect2(-6.3, -9, 8.6, 10), 53, 0.66)
			_band(Rect2(2.84, -28, 0.67, 30), 54, 0.89)
			_band(Rect2(8.54, -26, 3.8, 18), 35, 0.92)
			_band(Rect2(-21, -25, 22, 15), 115, 1.08)
			_band(Rect2(-23, -38, 25, 12), 116, 1.13)
			_band(Rect2(9, -38, 12, 11), 58, 1.0)
			# Fine dust confined to the lamplight over the table.
			_fall(Rect2(-2.16, 6.25, 1.42, 1.56), 0.93, 1.51, 0.28, 14.0, 0.009, 0.53, 44)
		1:
			preload("res://src/rendering/abandoned.gd").attach(get_parent())
			# Bare ash around the stoves. No ground cover in the field,
			# at the gap in the fence or across the crossroads.
			for x in [-4.25, 2.68]:
				_band(Rect2(x, -14, 1.54, 24), 52, 1.06)
				_band(Rect2(x, -38, 1.54, 23), 36, 0.72)
				_band(Rect2(x, -124, 1.54, 34), 44, 0.77)
			_band(Rect2(11.9, -27, 9.5, 32), 83, 0.91)
			_band(Rect2(18, -124, 11, 33), 86, 0.88)
			_band(Rect2(-12, -156, 9, 24), 83, 1.12)
			_band(Rect2(3, -156, 21, 24), 107, 1.05)
			_fall(Rect2(-2.5, -36, 5, 23), 0.14, 4.7, 2.8, 9.0, 0.029, 0.2, 74)
		2:
			preload("res://src/rendering/garrison_details.gd").new().dress(self)
			_shower = GarrisonWeather.new()
			_shower.build(self, _track)
			# Forest path, then low stubble by the houses and taller sedge
			# beyond the final gate. Keep the centre of the road bare.
			for x in [-6.0, 2.0]:
				_band(Rect2(x, -38, 4, 40), 143, 1.04)
			_band(Rect2(-5.83, -99, 1.54, 49), 62, 0.56)
			_band(Rect2(2.01, -99, 1.4, 49), 58, 0.5)
			_band(Rect2(-14, -132, 12, 25), 110, 0.98)
			_band(Rect2(2.1, -132, 21, 25), 142, 1.03)
			_fall(Rect2(-4.7, -33, 8, 33), 0.15, 5.2, 2.8, 8.5, 0.087, 0.13, 61)


## A narrow, fading plume. This is separate from the ruin smoke controlled
## by MemoryFlash. It uses the same alpha-hash material through the film pass.
func _chimney_smoke() -> void:
	_plume = SmoulderSmoke.new()
	_plume.name = "ChimneyWisp"
	_plume.position = Hamlet.FLUE + Vector3.UP * 0.065
	_plume.height = 3.5
	_plume.wind = Vector3(0.13, 0, -0.047)
	add_child(_plume)
	_plume.amount = 24
	_plume.spread = 4.0
	_plume.emission_box_extents = Vector3(0.09, 0.03, 0.09)
	_plume.scale_amount_min = 0.29
	_plume.scale_amount_max = 0.46
	_plume.visibility_range_end = 48.0


static func _material(source: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = source
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


## One draw per patch. Grow groups of four tufts to leave irregular gaps.
func _band(area: Rect2, clusters: int, height: float) -> void:
	var batch := _batch(_tuft, _grass, clusters * 4, 0.34)
	for i in clusters:
		var centre := area.position + area.size * Vector2(_rng.randf(), _rng.randf())
		var vigour := _rng.randf_range(0.46, 1.12) * height
		for j in 4:
			var delta_p := Vector2.from_angle(_rng.randf() * TAU) * (j * 0.23)
			var p := (centre + delta_p).clamp(area.position, area.end)
			# Keep the crossing and the wheel ruts clear without changing the wind seed.
			if _act == 0 and absf(p.y + 14.5) < 1.85:
				p.y = -14.5 + (1.9 if p.y > -14.5 else -1.9) + (p.y + 14.5) * 0.21
			if _act == 0 and p.x < -21.0:
				p.x = -20.95 + 0.27 * (-21.0 - p.x)
			# Worn ground below the pail. Preserve the seed for the rest of the street.
			if _act == 2 and Rect2(-5.53, -92.73, 1.31, 1.55).has_point(p):
				p.x = -5.59 - 0.21 * (p.x + 5.53) / 1.31
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
			var width := _rng.randf_range(0.72, 1.36)
			var stretch := Vector3(width, vigour * _rng.randf_range(0.62, 1.03), width)
			batch.set_instance_transform(i * 4 + j, Transform3D(basis.scaled(stretch), Vector3(p.x, 0, p.y)))


func _fall(area: Rect2, floor_y: float, height: float, travel: float, period: float,
		span: float, shade: float, count: int) -> void:
	_air.set_shader_parameter("height", height)
	_air.set_shader_parameter("travel", travel)
	_air.set_shader_parameter("period", period)
	_air.set_shader_parameter("shade", shade)
	var batch := _batch(_flake, _air, count, height + travel, true)
	for i in count:
		var p := area.position + area.size * Vector2(_rng.randf(), _rng.randf())
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
		var scale_factor := span * _rng.randf_range(0.52, 1.07)
		batch.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * scale_factor), Vector3(p.x, floor_y, p.y)))
		batch.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), 1.0))


func _batch(mesh: Mesh, mat: ShaderMaterial, count: int, margin: float, air := false) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = air
	batch.mesh = mesh
	batch.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.extra_cull_margin = margin
	if air:
		_drift = node
		node.name = "Drift"
	add_child(node)
	return batch


## A kinked ribbon per blade, with broader seed heads on the tall stems.
## UV.x stores linear reflectance, UV.y the bend weight (zero at the root).
static func _make_tuft() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 58316
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var d := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var side := d.cross(Vector3.UP)
		var root := d * rng.randf_range(0.015, 0.16) - Vector3.UP * 0.012
		var reed := i % 7 == 0
		var h := rng.randf_range(0.32, 0.45) if reed else rng.randf_range(0.11, 0.29)
		var lean := rng.randf_range(0.035, 0.09) if reed else rng.randf_range(0.08, 0.19)
		var width := 0.006 if reed else rng.randf_range(0.009, 0.018)
		var tone := rng.randf_range(0.047, 0.17)
		var joint := root + Vector3.UP * h * 0.63 + d * lean * 0.3
		var tip := root + Vector3.UP * h + d * lean
		var a := root - side * width
		var b := root + side * width
		var c := joint - side * width * 0.66
		var e := joint + side * width * 0.66
		_face(st, a, b, c, tone, Vector3(0, 0, 0.58))
		_face(st, b, e, c, tone, Vector3(0, 0.58, 0.58))
		_face(st, c, e, tip, tone, Vector3(0.58, 0.58, 1))
		if reed:
			var head := tip.lerp(joint, 0.33)
			var husk := side * 0.016
			_face(st, head - husk, head + husk, tip, 0.23, Vector3(0.86, 0.86, 1))
			_face(st, head - husk, head + husk, tip.lerp(joint, 0.54), 0.19, Vector3(0.86, 0.86, 0.77))
	return st.commit()


static func _make_flake() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(0, 0, 0.47)
	var b := Vector3(0, -0.08, -0.53)
	_face(st, a, b, Vector3(-0.3, 0.17, 0.09), 0.0, Vector3.ZERO)
	_face(st, b, a, Vector3(0.32, 0.09, -0.03), 0.0, Vector3.ZERO)
	return st.commit()


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tone: float, weights: Vector3) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	st.set_uv(Vector2(tone, weights.x))
	st.add_vertex(a)
	st.set_uv(Vector2(tone, weights.y))
	st.add_vertex(b)
	st.set_uv(Vector2(tone, weights.z))
	st.add_vertex(c)
