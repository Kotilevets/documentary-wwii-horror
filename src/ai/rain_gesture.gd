extends RefCounted
## Detail local to the ordinary human rig. Lift the actual, sewn lapel
## with an instance weight, never a shared material or a second jacket.
const Uniform := preload("res://src/rendering/uniform.gd")
const BURSTS := [1.04, 1.65]
const PER_FLICK := 14
static var _cuts: Dictionary = {}
var _coat: MeshInstance3D
var _plain: Mesh
var spray: MultiMeshInstance3D


func clear() -> void:
	if is_instance_valid(_coat):
		_coat.mesh = _plain
	_coat = null
	_plain = null
	if is_instance_valid(spray):
		spray.multimesh.visible_instance_count = 0
		spray.hide()


func turn(visual: Node3D, lift: float) -> void:
	if _coat == null:
		if lift <= 0.0:
			return
		_coat = visual.get_node("Coat")
		_plain = _coat.mesh
		if not _cuts.has(_plain):
			_cuts[_plain] = _tailor(_plain)
		_coat.mesh = _cuts[_plain]
	_coat.set_blend_shape_value(0, lift)


static func _tailor(plain: Mesh) -> ArrayMesh:
	# Ask the original pattern for its seam vertices. No dependence on
	# the shoulder tabs, buttons, belt, or how the rest of the mesh is indexed.
	var template := Uniform.Pattern.new()
	template._collar(false)
	var seam := {}
	for p in template.v:
		seam[p] = true
	var arrays := plain.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	for i in points.size():
		var p := points[i]
		if not seam.has(p):
			continue
		# The right leaf follows the thumb. Tension dies off at the nape.
		var side := smoothstep(-0.066, 0.076, p.x)
		var rear := 1.0 - 0.74*smoothstep(0.0, 0.146, p.z)
		var rise := side * rear * smoothstep(0.426, 0.493, p.y)
		# Let the pointed tip come up with the fold, keeping the shirt
		# front tucked into the tunic.
		if p.x > 0.053 and p.z < -0.126:
			rise = maxf(rise, 0.95 * side)
		var rim := smoothstep(0.47, 0.57, p.y)
		points[i] = p + Vector3(0.013 + 0.008*rim, 0.094 - 0.027*rim, 0.014 - 0.025*rim) * rise
		normals[i] = normals[i].rotated(Vector3.BACK, -0.45 * rise)
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = normals
	shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
	var cut := ArrayMesh.new()
	cut.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	cut.add_blend_shape("TurnedCollar")
	cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [shape])
	return cut


## Load the forearm, then snap the wrist twice. A smaller follow-through
## on the second stroke lets the fingers settle before taking the stock.
static func flick(t: float) -> Transform3D:
	var load_up := smoothstep(0.55,0.87,t) - smoothstep(0.90,1.08,t)
	var recoil := smoothstep(0.94,1.10,t) - smoothstep(1.13,1.37,t)
	load_up += 0.81 * (smoothstep(1.16,1.47,t) - smoothstep(1.51,1.69,t))
	recoil += 0.76 * (smoothstep(1.55,1.71,t) - smoothstep(1.74,2.06,t))
	var pos := Vector3(0.413,1.147,-0.318)
	pos += Vector3(-0.042,0.155,-0.034) * load_up + Vector3(0.107,-0.105,0.038) * recoil
	var pitch := 0.63 + 0.73*load_up - 0.81*recoil
	var rot := Basis(Vector3.UP,-0.43) * Basis(Vector3.RIGHT,pitch) * Basis(Vector3.BACK,0.11+0.38*recoil)
	return Transform3D(rot,pos)


func shed(visual: Node3D, age: float) -> void:
	if age < BURSTS[0] or age > 2.26:
		if is_instance_valid(spray):
			spray.multimesh.visible_instance_count = 0
			spray.hide()
		return
	if spray == null:
		_build(visual)
	var batch := spray.multimesh
	var count := 0
	for release: float in BURSTS:
		for i in PER_FLICK:
			var start := release - 0.021 + i * 0.004
			var t := age - start
			if t < 0.0:
				continue
			var u := fposmod(0.618*i + release,1.0)
			var v := fposmod(0.417*i + 0.1,1.0)
			var cuff := Vector3(0.039 + v*0.017,0.069,-0.021 + 0.069*u)
			var origin := flick(start) * cuff
			var travel := Vector3(0.56+1.24*u,0.39-1.42*v,-0.41+0.62*sin(i*1.72))
			var at := origin + t * (travel + Vector3.DOWN * (4.905*t))
			if at.y < 0.015:
				continue
			var axis := travel + Vector3.DOWN * (9.81*t)
			var turn := Basis(Quaternion(Vector3.UP,axis.normalized()))
			var size := (0.0032+0.0027*v) * (1.0-smoothstep(0.35,0.56,t))
			var scale := Vector3(size,size*(1.0+0.57*axis.length()),size)
			batch.set_instance_transform(count,Transform3D(turn * Basis.from_scale(scale),at))
			count += 1
	batch.visible_instance_count = count
	spray.visible = count > 0


func _build(visual: Node3D) -> void:
	var drop := SphereMesh.new()
	drop.radius = 1.0
	drop.height = 2.0
	drop.radial_segments = 8
	drop.rings = 3
	var bead := StandardMaterial3D.new()
	bead.albedo_color = Color(0.58,0.58,0.58)
	bead.roughness = 0.18
	bead.emission_enabled = true
	bead.emission = Color(0.34,0.34,0.34)
	drop.material = bead
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = drop
	batch.instance_count = PER_FLICK * BURSTS.size()
	batch.visible_instance_count = 0
	spray = MultiMeshInstance3D.new()
	spray.name = "CuffDrops"
	spray.multimesh = batch
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visual.add_child(spray)
