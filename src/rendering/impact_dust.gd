extends Node3D
## Eight small disturbances on the bare verge. Grains and dust billows
## share one clock, with no physics bodies, detection or navigation.
const Wear := preload("res://src/rendering/road_wear.gd")
const CLOUD := preload("res://src/rendering/shaders/impact_dust.gdshader")
const PUFFS := 10
const GRAINS := 18
const MAX_HITS := 8
const LIFE := 1.75

var hits := 0
var active := false
var _time := 0.0
var _plumes: Array[Particle] = []
var _grit: Array[Particle] = []
var _air: MultiMesh
var _soil: MultiMesh
var _material := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()


class Particle:
	var origin: Vector3
	var velocity: Vector3
	var size: float
	var spin: float
	var delay: float
	var tint: float


func _ready() -> void:
	position = Vector3(-2.31, 0.0, -90.8)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_material.shader = CLOUD
	# The camera copies the opaque frame at priority 100. Composite
	# after that pass, with the same monochrome, grain and blink.
	_material.render_priority = 101
	_material.set_shader_parameter(&"field", Wear.noise_tile())
	quad.material = _material
	_air = _batch(quad, PUFFS, true)
	var grain := SphereMesh.new()
	grain.radial_segments = 5
	grain.rings = 2
	grain.radius = 1.0
	grain.height = 1.6
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color(0.27, 0.245, 0.214)
	earth.roughness = 1.0
	grain.material = earth
	_soil = _batch(grain, GRAINS, false)
	reset()


func _batch(mesh: Mesh, count: int, cloud: bool) -> MultiMesh:
	var piece := MultiMeshInstance3D.new()
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.use_custom_data = cloud
	batch.instance_count = count * MAX_HITS
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 3.2, 4))
	piece.multimesh = batch
	add_child(piece)
	return batch


func reset() -> void:
	_rng.seed = 232415
	_plumes.clear()
	_grit.clear()
	_air.visible_instance_count = 0
	_soil.visible_instance_count = 0
	_time = 0.0
	hits = 0
	active = false


func hit() -> void:
	if hits >= MAX_HITS:
		return
	var spot := Vector3(_rng.randf_range(-0.15, 0.12), 0.0, 0.16 if hits == 0 else -0.92 + 0.305 * (hits - 1))
	var scale_factor := 1.0 if hits == 0 else 0.72
	for i in PUFFS + GRAINS:
		var mote := Particle.new()
		var angle := _rng.randf_range(0, TAU)
		var aim := Vector3(cos(angle), 0.0, sin(angle))
		mote.origin = spot + aim * _rng.randf_range(0.005, 0.048)
		mote.spin = _rng.randf_range(1.6, 8.7)
		mote.delay = _time + _rng.randf_range(0, 0.042)
		if i < PUFFS:
			# Some of the dust skirts the soil, some rises in a narrow jet.
			var high := i < PUFFS / 2
			mote.size = _rng.randf_range(0.17, 0.31) * scale_factor
			mote.velocity = aim * (0.16 if high else 0.86)
			mote.velocity.y = _rng.randf_range(0.72, 1.43) if high else _rng.randf_range(0.13, 0.51)
			mote.velocity *= scale_factor
			mote.tint = _rng.randf_range(0.27, 0.57)
			_plumes.append(mote)
		else:
			mote.size = _rng.randf_range(0.003, 0.014)
			mote.velocity = aim * _rng.randf_range(0.36, 1.04)
			mote.velocity.y = _rng.randf_range(0.59, 2.9) * scale_factor
			_grit.append(mote)
	hits += 1
	active = true


func advance(dt: float) -> void:
	if not active:
		return
	_time += dt
	_material.set_shader_parameter(&"time", _time)
	var n := 0
	for p in _plumes:
		var t := _time - p.delay
		if t < 0.0 or t >= LIFE:
			continue
		var grow := 1.0 - exp(-t * 6.3)
		var radius := p.size * (0.1 + 0.7 * grow + t * 0.58)
		var centre := p.origin + p.velocity * (0.38 * grow)
		centre += Vector3(0.25, 0.072, -0.13) * t
		var opacity := 0.74 * smoothstep(0.0, 0.046, t) * (1.0 - smoothstep(0.16, LIFE, t))
		_air.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * radius), centre))
		_air.set_instance_custom_data(n, Color(opacity, p.tint, sin(p.spin), cos(p.spin)))
		n += 1
	_air.visible_instance_count = n
	n = 0
	for p in _grit:
		var t := _time - p.delay
		if t < 0.0 or t * 4.905 > p.velocity.y:
			continue
		var centre := p.origin + p.velocity * t - Vector3.UP * 4.905 * t * t
		var turn := Basis(Vector3.FORWARD, p.spin * 3.1 * t)
		_soil.set_instance_transform(n, Transform3D(turn.scaled(Vector3(1, 0.72, 0.64) * p.size), centre))
		n += 1
	_soil.visible_instance_count = n
	if _time >= _plumes[-1].delay + LIFE + 0.05:
		_plumes.clear()
		_grit.clear()
		active = false
