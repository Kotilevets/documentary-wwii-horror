extends Node3D
## F6. 1/2/3 stand, walk, run. Drag to orbit, wheel to zoom, R resets.
## This is an instance of the production Enemy, not a second model.
const ENEMY := preload("res://src/ai/enemy.tscn")
var actor: Enemy
var camera := Camera3D.new()
var speed := 0.0
var yaw := 0.16
var pitch := -0.07
var distance := 5.12
var focus := 1.38


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	Perception.set_act(0.37, 1.0)
	var atmosphere := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("4c5c64")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b0c1d5")
	env.ambient_light_energy = 0.14
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 3.5
	env.fog_depth_end = 24.0
	env.fog_depth_curve = 1.35
	env.fog_density = 0.95
	env.fog_light_color = Color("4c5c64")
	env.fog_height = 1.0
	env.fog_height_density = 0.18
	env.fog_sky_affect = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.tonemap_exposure = 0.96
	atmosphere.environment = env
	add_child(atmosphere)
	_light(Vector3(-27, -138, 0), Color("a4c7df"), 3.2, true)
	_light(Vector3(-39, 43, 0), Color("dce5fe"), 1.28, true)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(130, 130)
	var ground := preload("res://assets/materials/ground.tres").duplicate() as StandardMaterial3D
	ground.metallic_specular = 0.04
	ground.albedo_color = Color("292b2c")
	ground.uv1_scale = Vector3.ONE * 0.95
	floor_mesh.material = ground
	var earth := MeshInstance3D.new()
	earth.mesh = floor_mesh
	add_child(earth)
	_trees()
	actor = ENEMY.instantiate() as Enemy
	actor.rotation.y = PI
	actor.position.z = -4.0
	add_child(actor)
	actor.set_physics_process(false)
	camera.fov = 37
	add_child(camera)
	camera.current = true
	_aim()


func _light(angles: Vector3, color: Color, power: float, shadows: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = angles
	sun.light_color = color
	sun.light_energy = power
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 23.0
	add_child(sun)


func _trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1615
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.28
	trunk.bottom_radius = 1.0
	trunk.height = 1.0
	trunk.radial_segments = 8
	var bark := preload("res://assets/materials/bark.tres").duplicate() as StandardMaterial3D
	bark.metallic_specular = 0.0
	bark.albedo_color = Color("19191b")
	trunk.material = bark
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.mesh = trunk
	trees.instance_count = 360
	for i in trees.instance_count:
		var x := rng.randf_range(3.0, 27.0) * (-1 if i % 2 else 1)
		var z := rng.randf_range(-32.0, 36.0)
		if z < -9.0:
			x *= 0.7
		var r := rng.randf_range(0.075, 0.38)
		var t := Transform3D(Basis(Vector3.FORWARD, rng.randf_range(-0.15, 0.15)), Vector3(x, 6, z))
		trees.set_instance_transform(i, t.scaled_local(Vector3(r, 15, r)))
	var forest := MultiMeshInstance3D.new()
	forest.multimesh = trees
	forest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(forest)
	var brush := MultiMesh.new()
	brush.transform_format = MultiMesh.TRANSFORM_3D
	brush.mesh = trunk
	brush.instance_count = 960
	for i in brush.instance_count:
		var parent := trees.get_instance_transform(i % trees.instance_count)
		var center := parent * Vector3(0, rng.randf_range(-0.43, -0.06), 0)
		var end := center + Vector3(rng.randf_range(-1.35, 1.35), rng.randf_range(-0.25, 1.35), rng.randf_range(-1.35, 1.35))
		var growth := end - center
		var b := Basis(Quaternion(Vector3.UP, growth.normalized()))
		var t := Transform3D(b, center.lerp(end, 0.5))
		brush.set_instance_transform(i, t.scaled_local(Vector3(0.032, growth.length(), 0.032)))
	var branches := MultiMeshInstance3D.new()
	branches.multimesh = brush
	branches.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(branches)
	var stem := CylinderMesh.new()
	stem.top_radius = 0.0
	stem.bottom_radius = 0.012
	stem.height = 1.0
	stem.radial_segments = 3
	stem.material = bark
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = stem
	grass.instance_count = 7000
	for i in grass.instance_count:
		var x := rng.randf_range(0.85, 6.0) * (-1 if i % 2 else 1)
		var z := rng.randf_range(-15.0, 23.0)
		var h := rng.randf_range(0.04, 0.31)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, rng.randf_range(-0.87, 0.87))
		var t := Transform3D(b, Vector3(x, h * 0.29, z))
		grass.set_instance_transform(i, t.scaled_local(Vector3(1, h, 1)))
	var verge := MultiMeshInstance3D.new()
	verge.multimesh = grass
	verge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(verge)


func _physics_process(delta: float) -> void:
	actor.position.z += speed * delta
	if actor.position.z > 18:
		actor.position.z = -4.0


func _process(_delta: float) -> void:
	_aim()


func _aim() -> void:
	var target := actor.position + Vector3.UP * focus
	camera.position = target + Vector3(0, 0, distance).rotated(Vector3.LEFT, pitch).rotated(Vector3.UP, yaw)
	camera.look_at(target)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: speed = 0.0
			KEY_2: speed = actor.walk_speed
			KEY_3: speed = actor.chase_speed
			KEY_R:
				yaw = 0.19
				pitch = -0.07
				distance = 5.12
				focus = 1.38
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.009
		pitch = clampf(pitch + event.relative.y * 0.006, -0.65, 0.8)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance * 0.9, 1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance / 0.9, 9.0)
		focus = lerpf(2.0, 1.38, clampf((distance - 1.5) / 3.15, 0.0, 1.0))

