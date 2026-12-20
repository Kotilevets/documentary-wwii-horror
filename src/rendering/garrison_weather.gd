extends Node3D
## Act III. The surface film lags behind the squall. The stream at the
## gutter follows the physical roof state, including a resumed checkpoint.
const Village := preload("res://src/rendering/village_weather.gd")
const Road := preload("res://src/rendering/road_wear.gd")
const Street := preload("res://src/rendering/garrison_street.gd")
const COUNTS := [6100, 17000, 24600]
const LANDING := Vector3(-5.39, 0.065, -97.62)
const PERIOD := 72.0

var runoff := preload("res://src/rendering/roof_runoff.gd").new()
var detail := preload("res://src/rendering/depot_detail.gd").new()
var steps := preload("res://src/rendering/wet_steps.gd").new()
var bed := preload("res://src/audio/rain_mix.gd").new()
var drops := MultiMeshInstance3D.new()
var wind := Vector2.ZERO
var elapsed := 0.0
var intensity := 0.0
var wetness := 0.0
var gap := 0.0
var stream: AudioStreamPlayer3D
var _street: Street
var _soil: CSGBox3D
var _mud: ShaderMaterial
var _road: ShaderMaterial
var _rain := ShaderMaterial.new()
var _enabled := false
var _moving := false


func build(field: Node3D, road: ShaderMaterial) -> void:
	name = "GarrisonWeather"
	field.add_child(self)
	process_priority = 1
	var level := field.get_parent()
	_street = level.get_node("GarrisonStreet")
	# A saved breach drains immediately on return. No new save schema.
	if _street.damaged:
		elapsed = 18.0
	_road = road
	_soil = level.get_node("Layout/YardSoil")
	_mud = Road.make(_soil.material, 0.0, 65.0, Road.VILLAGE_SEED + 14.0)
	_mud.set_shader_parameter(&"yard_soil", true)
	_mud.set_shader_parameter(&"garrison", true)
	_road.set_shader_parameter(&"garrison", true)
	_rain.shader = Village.RAIN
	_rain.set_shader_parameter(&"garrison", true)
	drops.name = "Rain"
	drops.multimesh = Village.rain_tile(COUNTS.back(), AABB(Vector3(-33,-1,-155), Vector3(80,13,189)))
	drops.material_override = _rain
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(drops)
	runoff.name = "Runoff"
	add_child(runoff)
	bed.name = "RainMix"
	add_child(bed)
	detail.name = "Depot"
	add_child(detail)
	detail.build(level)
	detail.post.air.message_heard.connect(level.on_north_message)
	Perception.suppression_changed.connect(_quiet)
	add_child(steps)
	var terrain := preload("res://src/rendering/garrison_soil.gd").new()
	steps.setup_street(level, _road, _mud, terrain, sheltered)
	for man in detail.men:
		steps.patrol.register(man)
	steps.patrol.register(detail.delivery.driver)
	steps.patrol.register(detail.receipt.clerk)
	steps.patrol.register(detail.post.man)
	var life := level.get_node("GarrisonLife")
	steps.patrol.register(life.north.delivery.man)
	steps.patrol.register(life.north.delivery.officer)
	for man in life.runners + life.mess.men + life.relief.men:
		steps.patrol.register(man)


func _quiet() -> void:
	if Perception.is_suppressed():
		detail.delivery.silence()
		detail.receipt.silence()
		detail.post.silence()


func configure(enabled: bool, moving: bool, quality: int) -> void:
	_enabled = enabled
	_moving = enabled and moving
	drops.multimesh.visible_instance_count = COUNTS[quality]
	_soil.material_override = _mud if enabled else null
	set_process(enabled)
	bed.set_active(enabled)
	detail.configure(_moving)
	steps.configure(enabled, _moving)
	sample(elapsed)
	steps.advance(0.0, intensity, wetness, wind)
	_mix(0.0)


static func sheltered(p: Vector3) -> bool:
	# The interrogation room is a separate interior, east of the map.
	var canopy := absf(p.x-15.0) < 2.12 and absf(p.z+75.82) < 1.18 and p.y < 2.56
	return canopy or p.x > 45.0 or (absf(p.x) < 3.0 and absf(p.z-8.0) < 4.4 and p.y < 2.7)


static func shower_at(seconds: float) -> float:
	var t := fposmod(seconds, PERIOD)
	var mass := smoothstep(0.0, 13.0, t) * (1.0 - smoothstep(33.0, 53.0, t))
	var gust := 0.84 + 0.105*sin(0.53*t) + 0.052*sin(1.11*t)
	return mass * gust


static func water_at(seconds: float) -> float:
	var t := fposmod(seconds, PERIOD)
	return 0.22 + 0.78*smoothstep(3.0, 22.0, t)*(1.0-smoothstep(43.0, PERIOD, t))


func _process(delta: float) -> void:
	if _moving and not Perception.is_suppressed():
		sample(elapsed + delta)
		detail.advance(delta, intensity, _street.alert_time())
	elif _street.damaged and gap < 1.0 and not _moving:
		sample(elapsed)
	if not Perception.is_suppressed():
		steps.advance(delta, intensity, wetness, wind)
	_mix(delta)


func sample(seconds: float) -> void:
	elapsed = seconds
	var t := elapsed if _moving else 18.0
	intensity = shower_at(t) if _enabled else 0.0
	wetness = water_at(t) if _enabled else 0.0
	wind = Vector2(-1.19-0.58*sin(0.57*t), 0.37*sin(0.38*t)-0.25)
	var fall := intensity if _moving else 0.0
	var clock := t if _moving else 0.0
	gap = 0.0
	if _street.damaged:
		gap = 1.0 if _street.finished or not _moving else clampf((_street.alert_time()-Street.BLAST-0.55)/1.15,0,1)
	_rain.set_shader_parameter(&"seconds", clock)
	_rain.set_shader_parameter(&"strength", fall)
	_rain.set_shader_parameter(&"wind", wind)
	drops.visible = fall > 0.001
	runoff.visible = drops.visible
	runoff.sample(fall, wetness, clock, gap)
	detail.awning.wet(fall, clock)
	_street.panes.wet(fall, wetness, clock)
	_street.roof.wet(wetness)
	for surface: ShaderMaterial in [_road, _mud]:
		surface.set_shader_parameter(&"shower", Vector3(clock, fall, wetness))
		surface.set_shader_parameter(&"breach", smoothstep(0.71,1.0,gap))


func _mix(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or not _enabled:
		if is_instance_valid(stream):
			stream.stop()
		return
	var at := eye.global_position
	bed.mix_at(dt, intensity, sheltered(at), absf(wind.x))
	# Keep the dialogue intelligible through the thick office walls.
	if at.x > 45.0:
		bed.yard.volume_db = -80.0
		bed.roof.volume_db -= 9.0
	var flow := smoothstep(0.73,1.0,gap) * intensity
	if flow < 0.001 or at.distance_squared_to(LANDING) > 144.0:
		if is_instance_valid(stream) and stream.playing:
			stream.stop()
		return
	if not is_instance_valid(stream):
		stream = Sfx.play_at("roof_trickle", LANDING, flow, self)
		if stream == null:
			return
		stream.unit_size = 2.6
	stream.volume_db = Sfx.volume_of("roof_trickle") + linear_to_db(flow)
	if not stream.playing:
		stream.play()
