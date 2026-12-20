extends Node3D
## A tabletop set in its own viewport. Metres, Y up. No collision, navmesh,
## visibility lights or references to a live level. All the props are local.
const SITES := {
	"GunNest": Vector3(-0.102, 0.003, -0.164),
	"Drums": Vector3(0.286, 0.003, -0.107),
	"Trucks": Vector3(0.234, 0.003, 0.132)
}
const START := Vector3(-0.132, 0.003, 0.147)
const CUP := Vector3(0.481, 0.0, 0.21)
const VIEW := Vector3(0, 1.15, 0.77)
const CLOSE := Vector3(0.086, 0.32, 0.45)
const GRAIN := """
shader_type canvas_item;
uniform float dim;
uniform float still;
float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment() {
	vec3 source = texture(TEXTURE, UV).rgb;
	float y = dot(source, vec3(0.299,0.587,0.114));
	float grain = hash(floor(FRAGCOORD.xy) + (1.0-still)*floor(TIME*16.0)) - 0.5;
	vec2 d = (UV - vec2(0.57,0.49))*vec2(1.3,1.0);
	y = max(0.0, y * (1.0 - 0.88 * dot(d,d)) + grain * 0.037);
	vec3 sepia = vec3(y*1.10,y*0.93,y*0.73);
	sepia += vec3(-0.07,0.01,0.16)*smoothstep(0.62,1.0,y);
	float shade = mix(0.88, 1.0, dim);
	sepia = mix(vec3(0.025,0.021,0.017) + 0.014*grain, sepia,
			mix(0.09,1.0,smoothstep(0.19,0.38,UV.x)) * shade);
	COLOR = vec4(sepia,1.0);
}
"""
var camera: Camera3D
var hand: Node3D
var _left: Node3D
var cup: Node3D
var water: Node3D
var ripples: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _materials: Dictionary = {}
var _grade: ShaderMaterial
var sketch: Array[Node3D] = []


func build(screen: SubViewportContainer) -> void:
	_rng.seed = 1529
	_grade = ShaderMaterial.new()
	_grade.shader = Shader.new()
	_grade.shader.code = GRAIN
	_grade.set_shader_parameter("still", 1.0 if GameState.flag("reduce_motion") else 0.0)
	screen.material = _grade
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.01
	camera.far = 4.0
	add_child(camera)
	focus_cup(0.0)
	camera.current = true
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.04, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.26
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.shadow_bias = 0.015
	sun.shadow_normal_bias = 0.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 2.8
	sun.shadow_blur = 1.4
	add_child(sun)
	sun.look_at(Vector3(0.82, -0.85, 0.7), Vector3.UP)
	_planks()
	var before := get_child_count()
	_map()
	for i in range(before, get_child_count()):
		sketch.append(get_child(i))
	_sticks()
	_enamel()


func focus_cup(t: float) -> void:
	var target := (CUP + Vector3(0.019, 0.045, 0)) * t
	camera.position = VIEW.lerp(CUP + CLOSE, t)
	camera.look_at(target, Vector3.UP)
	camera.size = lerpf(0.70, 0.255, t)
	_grade.set_shader_parameter("dim", t)


func _material(tone: float, surface := "") -> StandardMaterial3D:
	var key := surface + str(snappedf(tone, 0.01))
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	if surface == "wood" or surface == "canvas":
		m = Surfaces.material(surface).duplicate() as StandardMaterial3D
		m.uv1_scale = Vector3.ONE * (2.6 if surface == "wood" else 3.2)
		m.normal_scale = 0.33
	m.albedo_color = Color(tone, tone, tone)
	m.roughness = 0.32 if surface == "china" else 0.94
	_materials[key] = m
	return m


func _mesh(parent: Node3D, form: Mesh, p: Vector3, tone: float, surface := "") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = form
	part.material_override = _material(tone, surface)
	part.position = p
	parent.add_child(part)
	return part


func _block(parent: Node3D, p: Vector3, extent: Vector3, tone: float, surface := "") -> MeshInstance3D:
	var form := BoxMesh.new()
	form.size = extent
	return _mesh(parent, form, p, tone, surface)


func _cyl(parent: Node3D, p: Vector3, radius: float, h: float, tone: float, surface := "") -> MeshInstance3D:
	var form := CylinderMesh.new()
	form.radial_segments = 48 if radius > 0.026 else 16
	form.rings = 1
	form.top_radius = radius
	form.bottom_radius = radius
	form.height = h
	return _mesh(parent, form, p, tone, surface)


func _ring(parent: Node3D, p: Vector3, radius: float, width: float, tone: float) -> MeshInstance3D:
	var form := TorusMesh.new()
	form.inner_radius = radius - width
	form.outer_radius = radius + width
	form.rings = 48
	form.ring_segments = 10
	return _mesh(parent, form, p, tone, "china")


func _stick(parent: Node3D, a: Vector3, b: Vector3, width: float, tone: float) -> void:
	var item := _block(parent, (a + b) * 0.5, Vector3(width, width, a.distance_to(b)), tone)
	item.look_at(parent.to_global(b), Vector3.UP)


func _planks() -> void:
	for i in range(-6, 8):
		var z := float(i) * 0.145
		_block(self, Vector3(0, -0.026, z), Vector3(3.2, 0.052, 0.1435), _rng.randf_range(0.72, 0.94), "wood")
		for x in [-0.28, 0.532]:
			_cyl(self, Vector3(x, 0.0002, z - 0.035), 0.0044, 0.0005, 0.14)
	# Faint rim left by a previous cup.
	_ring(self, Vector3(0.512, 0.0001, -0.19), 0.039, 0.0006, 0.16)
	_ring(self, Vector3(0.514, 0.0001, -0.189), 0.038, 0.0004, 0.19)


func _map() -> void:
	# Hand-torn scrap without a printed map. A row of pencil marks stands for
	# the road. Only the landmarks are on the table until the boy speaks.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector3(-0.226, 0.001, -0.346), Vector3(0.422, 0.001, -0.312),
			Vector3(0.394, 0.001, 0.352), Vector3(-0.25, 0.001, 0.305)]
	for edge in 4:
		var last: Vector3 = corners[edge]
		for n in range(1, 61):
			var p: Vector3 = corners[edge].lerp(corners[(edge + 1) % 4], n / 60.0)
			if n < 60:
				p += Vector3(_rng.randf_range(-0.002, 0.002), _rng.randf_range(0, 0.0013), _rng.randf_range(-0.002, 0.002))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(0.09, 0.001, 0))
			st.add_vertex(last)
			st.add_vertex(p)
			last = p
	_mesh(self, st.commit(), Vector3.ZERO, 1.12, "canvas")
	for lane in [-1, 1]:
		var last := Vector3.ZERO
		for n in 26:
			var z := -0.307 + 0.024 * n
			var p := Vector3(0.032 + lane * 0.029 + 0.015 * sin(z * 11) + _rng.randf_range(-0.002, 0.002), 0.0022, z)
			if n > 0:
				_stick(self, last, p, 0.0015, _rng.randf_range(0.16, 0.35))
			last = p
	# A carved shed, the exit gap and scraps of charcoal. The gate is open.
	_house(Vector3(0.163, 0.003, -0.107), 0.095, 0.078)
	_house(Vector3(-0.141, 0.003, 0.012), 0.068, 0.049)
	_house(Vector3(-0.035, 0.003, 0.219), 0.044, 0.049)
	for side in [-1, 1]:
		var gate := Vector3(0.029 + side * 0.052, 0.003, -0.261)
		_block(self, gate + Vector3.UP * 0.02, Vector3(0.013, 0.04, 0.013), 0.30)
		_stick(self, gate + Vector3.UP * 0.009, gate + Vector3(0.14 * side, 0.009, 0), 0.007, 0.30)
	for row in [Vector3(0.136, 0.005, -0.201), Vector3(0.136, 0.005, 0.214)]:
		for i in 3:
			_match(self, row + Vector3(i * 0.075, 0, 0), PI * 0.5)
	for i in 5:
		_match(self, Vector3(0.383, 0.005, -0.159 + i * 0.079), 0.0)
	# A graphite pencil lying across the edge of the paper.
	var pencil := Node3D.new()
	pencil.position = Vector3(0.135, 0.0065, 0.298)
	pencil.rotation.y = -1.33
	add_child(pencil)
	_cyl(pencil, Vector3.ZERO, 0.005, 0.164, 0.21).rotation.x = PI * 0.5
	var tip := _cyl(pencil, Vector3(0, 0, 0.092), 0.005, 0.020, 0.74)
	(tip.mesh as CylinderMesh).top_radius = 0.0004
	tip.rotation.x = PI * 0.5
	_cyl(pencil, Vector3(0, 0, 0.103), 0.001, 0.004, 0.08).rotation.x = PI * 0.5


func _house(at: Vector3, w: float, d: float) -> void:
	var h := w * 0.45
	_block(self, at + Vector3.UP * h * 0.5, Vector3(w, h, d), 0.53)
	for side in [-1, 1]:
		var plank := _block(self, at + Vector3(side * w * 0.26, h + 0.011, 0),
				Vector3(w * 0.635, 0.006, d + 0.01), 0.33)
		plank.rotation.z = -side * 0.5
	_block(self, at + Vector3(0, h * 0.31, d * 0.5), Vector3(w * 0.26, h * 0.62, 0.002), 0.19)
	for side in [-1, 1]:
		_block(self, at + Vector3(w * side * 0.312, h * 0.42, d * 0.5),
				Vector3(w * 0.125, h * 0.27, 0.002), 0.28)


func _match(parent: Node3D, at: Vector3, yaw: float) -> void:
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	_stick(parent, at - dir * 0.034, at + dir * 0.034, 0.0043, 0.81)
	_cyl(parent, at + dir * 0.033, 0.0035, 0.008, 0.17).rotation = Vector3(PI / 2, yaw, 0)


func _sticks() -> void:
	var box := Node3D.new()
	box.position = Vector3(0.493, 0.0, -0.041)
	box.rotation.y = 0.26
	add_child(box)
	_block(box, Vector3(0, 0.015, 0), Vector3(0.074, 0.03, 0.096), 0.33)
	_block(box, Vector3(0, 0.031, 0), Vector3(0.065, 0.002, 0.085), 0.74)
	_block(box, Vector3(0, 0.033, 0), Vector3(0.051, 0.001, 0.071), 0.42)
	# Faded spruce on the box label.
	_block(box, Vector3(0, 0.0338, 0), Vector3(0.0015, 0.0004, 0.045), 0.78)
	for i in 6:
		for side in [-1, 1]:
			var top := Vector3(0, 0.0339, -0.022 + i * 0.0065)
			_stick(box, top, top + Vector3(side * (0.005 + i * 0.002), 0, 0.009), 0.0016, 0.78)
	for side in [-1, 1]:
		_block(box, Vector3(0, 0.0338, side * 0.028), Vector3(0.032, 0.0004, 0.001), 0.73)
	_block(box, Vector3(0, 0.006, -0.073), Vector3(0.066, 0.011, 0.062), 0.56)
	for i in 8:
		_match(box, Vector3(-0.025 + 0.007 * i, 0.014, -0.064), _rng.randf_range(-0.05, 0.05))
	for i in 4:
		_match(self, Vector3(0.46 + 0.016 * i, 0.0024, 0.048 + i * 0.006), -0.24 + i * 0.16)


func _enamel() -> void:
	cup = Node3D.new()
	cup.position = CUP
	add_child(cup)
	# Hollow enamel cup, dark rolled lip, two seams on the foot and bowed handle.
	_cyl(cup, Vector3(0, 0.035, 0), 0.045, 0.070, 0.78, "china")
	for i in 48:
		var yaw := i * TAU / 48.0
		var rim := _block(cup, Vector3(0.044 * sin(yaw), 0.0785, 0.044 * cos(yaw)),
				Vector3(0.0061, 0.019, 0.00195), 0.78, "china")
		rim.rotation.y = yaw
	_ring(cup, Vector3.UP * 0.088, 0.0445, 0.002, 0.14)
	_ring(cup, Vector3.UP * 0.004, 0.0445, 0.001, 0.47)
	_ring(cup, Vector3.UP * 0.067, 0.0449, 0.00052, 0.23)
	_ring(cup, Vector3.UP * 0.064, 0.0449, 0.00031, 0.28)
	var ear := _ring(cup, Vector3(-0.049, 0.047, 0), 0.026, 0.0048, 0.71)
	ear.rotation.x = PI * 0.5
	ear.scale.x = 0.84
	# Only the outer semicircle belongs to the handle. A full torus
	# comes through the back wall and breaks the surface of the drink.
	var arr := ear.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var outside := PackedInt32Array()
	for j in range(0, indices.size(), 3):
		if points[indices[j]].x + points[indices[j+1]].x + points[indices[j+2]].x < 0.0:
			outside.append_array(indices.slice(j, j+3))
	arr[Mesh.ARRAY_INDEX] = outside
	var handle := ArrayMesh.new()
	handle.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	ear.mesh = handle
	for y in [0.023, 0.071]:
		_block(cup, Vector3(-0.0475, y, 0), Vector3(0.007, 0.012, 0.016), 0.66, "china")
	water = Node3D.new()
	water.position = Vector3.UP * 0.0715
	cup.add_child(water)
	var tea := _cyl(water, Vector3.ZERO, 0.0432, 0.0014, 0.19, "china")
	(tea.material_override as StandardMaterial3D).roughness = 0.14
	for i in 3:
		ripples.append(_ring(water, Vector3.UP * 0.00072, 0.04, 0.00042, 0.51))
	hand = preload("res://src/player/hand_rig.gd").beside_cup(0.045)
	add_child(hand)
	hand.visible = false
	for r in ripples:
		r.visible = false


func prepare_grip() -> void:
	# Put the handle behind the cup so both palms can warm on the enamel.
	cup.rotation.y = -PI * 0.5
	_left = Node3D.new()
	_left.name = "SupportingHand"
	_left.scale.x = -1.0
	_left.add_child(preload("res://src/player/hand_rig.gd").beside_cup(0.045))
	add_child(_left)
	_left.hide()


func reach(seconds: float, still: bool) -> void:
	var blend := 1.0 if still else smoothstep(0.0, 1.42, seconds)
	focus_cup(blend)
	hand.visible = true
	var motion := 0.0 if still else smoothstep(0.6, 1.65, seconds) * exp(-0.14 * maxf(seconds - 1.8, 0))
	var tremor := (sin(seconds * 34.0) + sin(seconds * 23.8) * 0.5) * motion
	var lift := smoothstep(1.16, 1.9, seconds) if not still else 1.0
	cup.position = CUP + Vector3(0.015 * lift, 0.003 * lift, 0.013 * lift)
	cup.position += Vector3(0.0013, 0.00065, 0.001) * tremor
	hand.position = cup.position + Vector3(0.31, 0.025, 0.11) * (1.0 - blend)
	if _left != null:
		var support := 1.0 if still else smoothstep(0.21, 1.57, seconds)
		_left.show()
		_left.position = cup.position + Vector3.DOWN * 0.004 + Vector3(-0.36, 0.034, 0.21) * (1.0 - support)
	water.rotation.z = 0.017 * tremor
	for i in ripples.size():
		var p := fposmod(seconds * 0.71 + i / 3.0, 1.0)
		var r := ripples[i]
		r.visible = motion > 0.05
		r.scale = Vector3(p, 1.0, p)
		r.position.y = 0.00033 + 0.00056 * sin(PI * p) * motion


func piece(subject: String) -> Node3D:
	var root := Node3D.new()
	root.name = subject
	sketch.append(root)
	add_child(root)
	match subject:
		"Trucks":
			for x in [-0.027, 0.027]:
				_block(root, Vector3(x, 0.012, 0), Vector3(0.033, 0.012, 0.076), 0.30)
				_block(root, Vector3(x, 0.027, 0.013), Vector3(0.036, 0.023, 0.048), 0.48)
				_block(root, Vector3(x, 0.024, -0.024), Vector3(0.032, 0.019, 0.019), 0.33)
				_block(root, Vector3(x, 0.035, -0.024), Vector3(0.034, 0.004, 0.021), 0.61)
				_block(root, Vector3(x, 0.028, -0.012), Vector3(0.027, 0.007, 0.004), 0.17)
				for rib in 3:
					_block(root, Vector3(x, 0.027, -0.005 + rib * 0.018), Vector3(0.038, 0.025, 0.002), 0.37)
				for s in [-1, 1]:
					for z in [-0.024, 0.009, 0.027]:
						_cyl(root, Vector3(x + s * 0.017, 0.008, z), 0.008, 0.006, 0.10).rotation.z = PI / 2.0
		"Drums":
			for i in 8:
				var p := Vector3((i % 4 - 1.5) * 0.029, 0, (floorf(i / 4.0) - 0.5) * 0.029)
				_cyl(root, p + Vector3.UP * 0.019, 0.012, 0.038, 0.32)
				for y in [0.009, 0.029, 0.038]:
					_cyl(root, p + Vector3.UP * y, 0.0129, 0.002, 0.58)
		"GunNest":
			for i in 7:
				var a := lerpf(-1.95, 1.95, i / 6.0)
				var p := Vector3(sin(a), 0, -cos(a)) * 0.038
				_block(root, p + Vector3.UP * 0.010, Vector3(0.022, 0.020, 0.012), 0.48).rotation.y = -a
			_cyl(root, Vector3.UP * 0.013, 0.006, 0.026, 0.30)
			_block(root, Vector3(0, 0.027, 0), Vector3(0.014, 0.011, 0.029), 0.19)
			_match(root, Vector3(0, 0.027, -0.036), PI)
	return root
