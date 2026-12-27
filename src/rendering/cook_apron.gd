extends Node3D
## A cook from the supply detail, without helmet or belt pouches. Both
## pieces use the patrol wool shader so their folds darken in the rain.
const Runner := preload("res://src/rendering/supply_runner.gd")
const Uniform := preload("res://src/rendering/uniform.gd")
var _visual: Node3D
var _head: MeshInstance3D
var _coat: MeshInstance3D
var _cap: MeshInstance3D
var _apron: MeshInstance3D


func fit(man: Runner) -> void:
	_visual = man.get_node("Visual")
	_head = man._head
	_coat = _visual.get_node("Coat")
	_visual.get_node("Helmet").hide()
	man.gear.hide()
	# SupplyRunner has already made this man's face material private.
	var face := _head.material_override as ShaderMaterial
	face.set_shader_parameter(&"physique", Vector4(8,1,4,3))
	face.set_shader_parameter(&"features", Vector4(-2,3,4,2))
	face.set_shader_parameter(&"grooming", Vector4(47,0.44,2,-1))
	preload("res://src/rendering/patrol_roster.gd").finish94(face, "mess_cook")
	var cut := Uniform.Pattern.new()
	_side_cap(cut)
	_cap = _finish(cut, "SideCap", 0.32, 5.0)
	cut = Uniform.Pattern.new()
	_front(cut)
	_ties(cut)
	_apron = _finish(cut, "Apron", 0.67, 2.0)
	_apron.set_instance_shader_parameter(&"issued", true)
	_apron.extra_cull_margin = _coat.extra_cull_margin
	update_pose()


func update_pose() -> void:
	transform = _visual.transform
	_cap.transform = _head.transform
	_apron.transform = _coat.transform
	# Carry exactly the same knee, trailing calf and hem displacement.
	# There is no independent cloth clock to reset on a sudden halt.
	for key in [&"joint", &"ankles", &"drape", &"patrol_wetness"]:
		_apron.set_instance_shader_parameter(key, _coat.get_instance_shader_parameter(key))
	_cap.set_instance_shader_parameter(&"patrol_wetness", _coat.get_instance_shader_parameter(&"patrol_wetness"))


func _finish(cut: Uniform.Pattern, label: String, shade: float, fabric: float) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = cut.v
	arrays[Mesh.ARRAY_NORMAL] = cut.n
	arrays[Mesh.ARRAY_COLOR] = cut.c
	arrays[Mesh.ARRAY_INDEX] = cut.idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var wool := ShaderMaterial.new()
	wool.shader = preload("res://src/rendering/shaders/enemy_body.gdshader")
	wool.set_shader_parameter(&"albedo", Color(shade,shade,shade))
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = wool
	add_child(part)
	part.set_instance_shader_parameter(&"fabric", fabric)
	part.set_instance_shader_parameter(&"grotesque", 0.0)
	return part


# Rest space of the coat. Ease out over the breast pockets and the
# buckle. Keep the edge clear of the seam on the advancing thigh.
func _linen(u: float, y: float) -> Vector3:
	var bib := smoothstep(0.081, 0.36, y)
	var loose := smoothstep(0.0, 0.44, -y)
	var hem := smoothstep(0.32, 0.44, -y)
	var x := u * (0.171 - 0.059 * bib + 0.043 * loose)
	var ripple := sin(13.0 * u + 2.6 * y) + 0.41 * sin(24.0 * u - 5.3 * y)
	var z := -0.181 - 0.024 * sin(PI * bib) - 0.021 * loose
	z += (0.065 - 0.048 * bib + 0.02 * loose) * u * u
	z += (0.003 + 0.006 * loose) * ripple
	return Vector3(x, y + 0.007 * hem * ripple + 0.009 * u * u * bib, z)


func _front(cut: Uniform.Pattern) -> void:
	const ROWS := [-0.447,-0.437,-0.393,-0.326,-0.260,-0.193,-0.126,-0.06,
			0.02,0.044,0.091,0.146,0.19,0.24,0.27,0.314,0.35,0.36]
	for i in 24:
		var u := i / 12.0 - 1.0
		var v := (i+1) / 12.0 - 1.0
		for j in ROWS.size()-1:
			var a: float = ROWS[j]
			var b: float = ROWS[j+1]
			var seam := i == 0 or i == 23 or j == 0 or j == ROWS.size()-2
			var tone := -0.34 if seam else -0.16 * smoothstep(0.12,0.44,-a)
			cut._panel(_linen(u,a), _linen(v,a), _linen(v,b), _linen(u,b), Vector3.FORWARD, tone)
	# A patch pocket with clipped corners and a turned, slightly slack lip.
	const TOP := [-0.191,-0.165,-0.126,-0.060,-0.038,-0.032]
	for i in 12:
		var u := i / 6.0 - 1.0
		var v := (i+1) / 6.0 - 1.0
		for j in TOP.size()-1:
			var a: float = TOP[j]
			var b: float = TOP[j+1]
			var tone := -0.45 if j == 0 or j == 4 or i == 0 or i == 11 else -0.17
			cut._panel(_pocket(u,a), _pocket(v,a), _pocket(v,b), _pocket(u,b), Vector3.FORWARD, tone)


func _pocket(u: float, y: float) -> Vector3:
	var lip := smoothstep(-0.15,-0.03,y)
	var corner := smoothstep(0.73,1.0,absf(u)) * (1.0-smoothstep(-0.191,-0.165,y))
	var p := _linen(0.5*u, y + 0.02*corner - 0.011*lip*(1.0-u*u))
	var seam := smoothstep(-0.191,-0.165,y) * (1.0-smoothstep(0.82,1.0,absf(u)))
	p.z -= 0.001 + seam * (0.008 + 0.016*lip*(1.0-u*u))
	return p


func _ties(cut: Uniform.Pattern) -> void:
	# Two folded straps run over the shoulders to the tie at the back.
	for s: float in [-1,1]:
		var points := PackedVector3Array([Vector3(0.091*s,0.342,-0.154),
				Vector3(0.107*s,0.408,-0.159),Vector3(0.122*s,0.478,-0.129),
				Vector3(0.127*s,0.524,-0.075),Vector3(0.13*s,0.538,0.015),
				Vector3(0.125*s,0.512,0.093),Vector3(0.121*s,0.43,0.14),
				Vector3(0.104*s,0.288,0.173),Vector3(0.062*s,0.068,0.166)])
		var edge := Vector3.RIGHT * 0.014
		for j in points.size()-1:
			var a := points[j]
			var b := points[j+1]
			cut._panel(a-edge,a+edge,b+edge,b-edge,(b-a).cross(edge),-0.18)
		# A complete wrap, including the two ends of the knot.
		cut._panel(Vector3(0,0.082,0.177),Vector3(0.018*s,0.071,0.18),
				Vector3(0.076*s,-0.096,0.195),Vector3(0.046*s,-0.102,0.199),Vector3.BACK,-0.28)
	for i in 40:
		var a := TAU*i/40.0
		var b := TAU*(i+1)/40.0
		var p := Vector3(0.201*sin(a),0.044,-0.186*cos(a)-0.005)
		var q := Vector3(0.201*sin(b),0.044,-0.186*cos(b)-0.005)
		var height := Vector3.UP*0.047
		cut._panel(p,q,q+height,p+height,p+q,-0.26)
	cut._box(Vector3(0,0.063,0.181),Vector3(0.05,0.034,0.025),-0.18)


# The upturned brim has a narrow welt. Above it the front and back
# retain their points as the two sides fold together along the crown.
func _side_cap(cut: Uniform.Pattern) -> void:
	const PROFILE := [
		Vector3(0.077,0.059,0.09),Vector3(0.109,0.059,0.122),
		Vector3(0.11,0.067,0.125),Vector3(0.111,0.108,0.13),
		Vector3(0.112,0.112,0.131),Vector3(0.101,0.112,0.122),
		Vector3(0.082,0.149,0.12),Vector3(0.036,0.176,0.116),
		Vector3(0.0,0.166,0.109)]
	const TONES := [-0.57,-0.08,-0.27,0.19,-0.48,-0.13,0.03,-0.34]
	for i in 28:
		var a := TAU*i/28.0
		var b := TAU*(i+1)/28.0
		for j in TONES.size():
			var p := _crown(PROFILE[j],a)
			var q := _crown(PROFILE[j],b)
			var outside := Vector3(sin(a),-1.0 if j == 0 else 0.7,-cos(a))
			cut._panel(p,q,_crown(PROFILE[j+1],b),_crown(PROFILE[j+1],a),
					Vector3.UP if j == TONES.size()-1 else outside,TONES[j])


func _crown(row: Vector3, a: float) -> Vector3:
	var fold := smoothstep(0.095,0.176,row.y)
	return Vector3(row.x*sin(a) - 0.014*fold,
			row.y + 0.009*cos(a) - 0.006*sin(a) + 0.008*fold*cos(2.0*a),
			0.006-row.z*cos(a))
