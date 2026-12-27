extends MultiMeshInstance3D
## Puffs share the post-graded dust pass and the street clock. Each stays
## with its column of air after it leaves the chimney or exhaust pipe.
const Wear := preload("res://src/rendering/road_wear.gd")
const CLOUD := preload("res://src/rendering/shaders/impact_dust.gdshader")
enum Kind { HEARTH, PIPE, STEAM, EXHAUST }
# Lifetime, rise, initial radius, final radius / brightness, opacity, wind.
const FLOW := [
	[6.1, 4.7, 0.21, 1.36, 0.27, 0.47, 2.43],
	[3.9, 2.6, 0.084, 0.62, 0.31, 0.46, 1.08],
	[2.34, 1.03, 0.122, 0.441, 0.88, 0.48, 0.24],
	[1.54, 0.52, 0.091, 0.72, 0.10, 0.38, 0.18],
]
var source: Kind
var phase: float
var cloth := ShaderMaterial.new()


func _init(kind: Kind, offset := 0.0) -> void:
	source = kind
	phase = offset
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloth.shader = CLOUD
	cloth.render_priority = 101
	cloth.set_shader_parameter(&"field", Wear.noise_tile())
	var puff := QuadMesh.new()
	puff.size = Vector2(2, 2)
	puff.material = cloth
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = puff
	batch.use_custom_data = true
	batch.instance_count = 28 if source == Kind.HEARTH else 21
	batch.custom_aabb = AABB(Vector3(-2, -1, -3), Vector3(7, 8, 6))
	if source == Kind.EXHAUST:
		batch.custom_aabb = AABB(Vector3(-2, -1, -1), Vector3(4, 4, 14))
	multimesh = batch
	# A cinematic or replay camera can see this batch before the player's
	# listener is near enough to start the distance-gated street updates.
	# Give every instance its transform and opacity before its first draw.
	pose(0.)
	visibility_range_end = 48.0 if source == Kind.HEARTH else 30.0
	visibility_range_end_margin = 3.0


func pose(clock: float, speed := 0.0) -> void:
	var cfg: Array = FLOW[source]
	var life: float = cfg[0]
	var t := clock + phase
	cloth.set_shader_parameter(&"time", 0.32 * t)
	var n := multimesh.instance_count
	for i in n:
		var u := fposmod(t / life + float(i) / n, 1.0)
		var birth := t - u * life
		var seed_value := TAU * fposmod(i * 0.618, 1.0)
		var rise := u * (1.22 - 0.22 * u)
		var spread := lerpf(cfg[2], cfg[3], u)
		var sweep := u * u * float(cfg[6]) * (0.92 + 0.19 * sin(0.74 * birth))
		var eddy := Vector3(sin(3.2 * birth + u * 3.5), 0.17 * cos(seed_value), cos(3.8 * birth + u))
		var p := Vector3(sweep, rise * float(cfg[1]), -0.36 * sweep)
		p += eddy * spread * (0.16 + 0.36 * u)
		if source == Kind.STEAM:
			p += Vector3(cos(seed_value), 0, sin(seed_value)) * (0.1 + 0.079 * sin(1.7 * birth))
		if source == Kind.EXHAUST:
			p.z += (speed + 0.62) * u * life
		var envelope := smoothstep(0.0, 0.07, u) * (1.0 - smoothstep(0.19, 1.0, u))
		var alpha := envelope * float(cfg[5]) * (0.79 + 0.21 * cos(4.0 * birth))
		var color := Color(alpha, cfg[4], cos(seed_value), sin(seed_value))
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * spread), p))
		multimesh.set_instance_custom_data(i, color)
