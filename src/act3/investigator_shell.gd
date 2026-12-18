class_name InvestigatorShell
extends Node3D
## The investigator's "monstrous shell" (CLAUDE.md, 3, Act III): a plaster
## carapace over the face with hollow eye slits, a metal crest grown into
## the skull, plates on the shoulders - and under it an ordinary tired face
## (glasses, bags under the eyes, a cap). As the boy's illusion weakens the
## plates crack apart (crack 0..1); shatter() drops them to the floor.
## Black-and-white only: the red is the armband on the uniform.
## Add as a child of the enemy's Visual node; follows its distortion.

signal shattered

const BODY_SHADER := preload("res://src/rendering/shaders/enemy_body.gdshader")
const HEAD := Vector3(0, 1.62, 0)

## 0 = whole, 1 = about to fall apart.
var crack: float = 0.0:
	set(v):
		var before := crack
		crack = clampf(v, 0.0, 1.0)
		_on_crack(before)
var is_shattered := false

var enemy: Enemy
var _plates: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
var _dirs: Array[Vector3] = []
var _spin: Array[Vector3] = []
var _slits: Array[MeshInstance3D] = []
var _face: Array[GeometryInstance3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1942
	enemy = _find_enemy()
	_build_face()
	_build_mask()
	_build_crest()
	_build_shoulders()


# The parent's Enemy._ready collects these pieces after our _ready.
# Its regular shader update covers the shell, including detached plates.
func plates() -> Array[MeshInstance3D]:
	return _plates


## The carapace falls off: plates drop to the floor around the feet.
func shatter(duration: float = 1.2) -> void:
	if is_shattered:
		return
	is_shattered = true
	for s in _slits:
		s.visible = false
	Sfx.play_at("shell_fall", global_position + HEAD)
	for i in _plates.size():
		var pl := _plates[i]
		var delay := _rng.randf_range(0.0, duration * 0.5)
		var t := _rng.randf_range(0.45, 0.75)
		var land := Vector3(_rng.randf_range(-0.45, 0.45), 0.012, _rng.randf_range(-0.55, -0.1))
		var rot := Vector3(PI * 0.5 * (1 if _rng.randf() < 0.5 else -1), _rng.randf_range(-PI, PI), 0)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(pl, "position", land, t).set_delay(delay) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(pl, "rotation", rot, t).set_delay(delay)
	get_tree().create_timer(duration + 0.3, false).timeout.connect(shattered.emit)


# --- building ------------------------------------------------------------------

func _find_enemy() -> Enemy:
	var n := get_parent()
	while n != null and not (n is Enemy):
		n = n.get_parent()
	return n as Enemy


func _material(grey: float, roughness: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BODY_SHADER
	m.set_shader_parameter("albedo", Color(grey, grey, grey * 0.97))
	m.set_shader_parameter("roughness_value", roughness)
	return m


func _piece(mesh: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _plate(mesh: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := _piece(mesh, pos, rot, mat)
	_plates.append(mi)
	_rest.append(mi.transform)
	var out := pos - HEAD
	out.y *= 0.5
	_dirs.append(out.normalized() if out.length() > 0.01 else Vector3.FORWARD)
	_spin.append(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)))


func _oval(span: Vector3) -> SphereMesh:
	var shape := SphereMesh.new()
	shape.radius = span.x * 0.5
	shape.height = span.y
	shape.radial_segments = 12
	shape.rings = 6
	return shape


func _feature(span: Vector3, pos: Vector3, tilt: float, mat: Material) -> void:
	var mi := _piece(_oval(span), pos, Vector3(0, 0, tilt), mat)
	mi.scale.z = span.z / span.x
	_face.append(mi)


## Bent wire from one hinge to the other, plus the two temple arms. Batch
## both rims and the connecting pieces into one draw under the mask.
func _wire(st: SurfaceTool, path: PackedVector3Array) -> void:
	for i in path.size() - 1:
		var delta := path[i + 1] - path[i]
		var rod := CylinderMesh.new()
		rod.top_radius = 0.0016
		rod.bottom_radius = 0.0016
		rod.height = delta.length() + 0.001
		rod.radial_segments = 6
		rod.rings = 0
		rod.cap_bottom = false
		rod.cap_top = false
		var axis := Basis(Quaternion(Vector3.UP, delta.normalized()))
		st.append_from(rod, 0, Transform3D(axis, path[i].lerp(path[i + 1], 0.5)))


func _spectacles() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.0195
	ring.outer_radius = 0.0225
	ring.rings = 24
	ring.ring_segments = 6
	for side in [-1.0, 1.0]:
		var s := float(side)
		st.append_from(ring, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5),
				Vector3(0.042 * s, 1.648, -0.122)))
		_wire(st, PackedVector3Array([
			Vector3(0.063 * s, 1.648, -0.122), Vector3(0.092 * s, 1.647, -0.112),
			Vector3(0.108 * s, 1.65, -0.016), Vector3(0.108 * s, 1.64, 0.013)]))
	_wire(st, PackedVector3Array([
		Vector3(-0.021, 1.651, -0.122), Vector3(-0.011, 1.656, -0.124),
		Vector3(0.011, 1.656, -0.124), Vector3(0.021, 1.651, -0.122)]))
	return st.commit()


## The ordinary face, there all along under the shell.
func _build_face() -> void:
	var dark := _material(0.08, 0.6)
	var skin_shadow := _material(0.3, 0.8)
	var metal := _material(0.55, 0.3)
	for side in [-1.0, 1.0]:
		var s := side as float
		_feature(Vector3(0.029, 0.008, 0.009), Vector3(0.042 * s, 1.648, -0.102), -0.06 * s, dark)
		_feature(Vector3(0.031, 0.008, 0.009), Vector3(0.042 * s, 1.635, -0.108), -0.13 * s, skin_shadow)
		_feature(Vector3(0.043, 0.007, 0.011), Vector3(0.044 * s, 1.672, -0.105), -0.21 * s, dark)
		_feature(Vector3(0.021, 0.051, 0.033), Vector3(0.101 * s, 1.626, -0.002), 0.13 * s, skin_shadow)
	var glasses := _piece(_spectacles(), Vector3.ZERO, Vector3.ZERO, metal)
	glasses.name = "Spectacles"
	_face.append(glasses)
	_feature(Vector3(0.051, 0.004, 0.008), Vector3(0, 1.578, -0.109), -0.055, dark)


## Convex plaster chips with a raised face and broken bevel. Each keeps its
## own local centre so the same crack/shatter motion can pull it away.
func _chip(width: float, cut: float) -> ArrayMesh:
	var contour := PackedVector2Array([
		Vector2(-0.52, -0.41), Vector2(-0.36, -0.55), Vector2(0.31, -0.51),
		Vector2(0.53, -0.34), Vector2(0.54, 0.47 - cut), Vector2(0.34, 0.53),
		Vector2(-0.44 + cut, 0.55), Vector2(-0.54, 0.26)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front := Vector3(0.0, 0.0, -0.014)
	var back := Vector3(0.0, 0.0, 0.009)
	for i in contour.size():
		var p := contour[i]
		var q := contour[(i + 1) % contour.size()]
		var a := Vector3(p.x * width, p.y * 0.07, 0.0)
		var b := Vector3(q.x * width, q.y * 0.07, 0.0)
		var u := a * 0.87 + Vector3.FORWARD * 0.009
		var v := b * 0.87 + Vector3.FORWARD * 0.009
		for point in [front, u, v, u, a, b, u, b, v, a, a + back, b + back,
				a, b + back, b, back, b + back, a + back]:
			st.add_vertex(point)
	st.generate_normals()
	return st.commit()


## Wrap the flanks towards the ears and taper the lower row to the chin.
func _build_mask() -> void:
	var plaster := _material(0.66, 0.9)
	for row in 4:
		var w := 0.067 if row == 0 else 0.085
		var chip := _chip(w, 0.04 * row)
		for col in 3:
			var x := (col - 1) * w
			var y := 1.53 + row * 0.07
			var z := -0.152 + 0.016 * absf(col - 1) - (0.014 if row == 3 else 0.0)
			var rot := Vector3(_rng.randf_range(-0.12, 0.12), (1 - col) * 0.38, _rng.randf_range(-0.15, 0.15))
			_plate(chip, Vector3(x, y, z), rot, plaster)
	var black := _material(0.0, 1.0)
	for side in [-1.0, 1.0]:
		_slits.append(_piece(_box(Vector3(0.05, 0.016, 0.022)), Vector3(0.045 * float(side), 1.648, -0.16),
				Vector3(0, -0.18 * float(side), 0.3 * float(side)), black))


## A crest of metal grown into the skull (the helmet and skull fused).
func _build_crest() -> void:
	var metal := _material(0.2, 0.45)
	var tooth := _box(Vector3(0.07, 0.2, 0.025))
	for i in 7:
		var a := lerpf(-PI * 0.75, PI * 0.75, i / 6.0)
		var pos := HEAD + Vector3(sin(a) * 0.12, 0.2, -cos(a) * 0.12 + 0.02)
		_plate(tooth, pos, Vector3(-cos(a) * 0.35, -a, sin(a) * 0.35), metal)
	_plate(_box(Vector3(0.05, 0.28, 0.05)), HEAD + Vector3(0, 0.3, 0.02), Vector3(0.1, 0, 0), metal)


func _build_shoulders() -> void:
	var metal := _material(0.24, 0.5)
	for side in [-1.0, 1.0]:
		var s := side as float
		_plate(_box(Vector3(0.2, 0.035, 0.3)), Vector3(0.22 * s, 1.47, 0), Vector3(0, 0, -0.45 * s), metal)
		_plate(_box(Vector3(0.16, 0.03, 0.26)), Vector3(0.3 * s, 1.4, 0), Vector3(0, 0, -0.9 * s), metal)


func _on_crack(before: float) -> void:
	if is_shattered or _plates.is_empty():
		return
	for i in _plates.size():
		var t := _rest[i]
		t.origin += _dirs[i] * crack * 0.03
		t.basis = t.basis * Basis.from_euler(_spin[i] * crack * 0.18)
		_plates[i].transform = t
	# A dry crack at every third of the way.
	if floori(crack * 3.0) > floori(before * 3.0):
		Sfx.play_at("plaster_crack", global_position + HEAD)
