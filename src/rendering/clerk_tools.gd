extends "res://src/rendering/hamlet.gd"
## Local origins are the centre of the mantle, the top sheet and the
## graphite point. Their positions are also the anchors of the two hands.
const GRIP := Vector3(0,0.219,0)
const FOOT := 0.145
const EDGE_X := 0.106
const INK_Z := 0.0040


func fit(lamp: Node3D, sheet: Node3D, pen: Node3D, head: Node3D) -> void:
	_place(lamp,"StormLantern",Vector3.ZERO,28,_hand_lamp)
	var wick := MeshInstance3D.new()
	wick.name = "Mantle"
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0,0.95,0.84)
	flame.emission_enabled = true
	flame.emission = Color(1,0.92,0.78)
	flame.emission_energy_multiplier = 1.65
	var fuel := CylinderMesh.new()
	fuel.top_radius = 0.024
	fuel.bottom_radius = 0.036
	fuel.height = 0.124
	fuel.radial_segments = 12
	wick.mesh = fuel
	wick.material_override = flame
	wick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(wick)
	_place(sheet,"DeliveryNote",Vector3.ZERO,24,_sheet)
	_label(sheet,"LIEFERSCHEIN",0.104,0.012,0.0037)
	_label(sheet,"Nr. 27",0.061,0.022,0.0037)
	_place(pen,"LedgerPencil",Vector3.ZERO,17,_pencil)
	_place(head,"WireFrames",Vector3.ZERO,15,_spectacles)


func _label(sheet: Node3D, title: String, y: float, height: float, z: float) -> void:
	var text := TextMesh.new()
	text.text = title
	text.font_size = 48
	text.pixel_size = height / 36.0
	text.depth = 0.00022
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.048,0.043,0.032)
	var type := MeshInstance3D.new()
	type.mesh = text
	type.material_override = ink
	type.position = Vector3(0,y,z)
	type.visibility_range_end = 12
	type.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.add_child(type)


func _rod(a: Vector3,b: Vector3,width: float,tone: float) -> void:
	var frame := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_board((a+b)*0.5,Vector3(width,a.distance_to(b)+0.0007,width),tone,frame)


func _hand_lamp() -> void:
	_turn_profile(Vector3.ZERO,PackedVector2Array([
		Vector2(0.005,-FOOT),Vector2(0.075,-FOOT),Vector2(0.084,-0.134),
		Vector2(0.077,-0.094),Vector2(0.048,-0.073),Vector2(0.042,-0.061),
		Vector2(0.005,-0.061)]),PackedFloat32Array([0.52,1.3,0.66,1.0,0.45,1.22]),1.0,0.122)
	_turn_profile(Vector3.ZERO,PackedVector2Array([
		Vector2(0.005,0.061),Vector2(0.086,0.065),Vector2(0.083,0.076),
		Vector2(0.041,0.109),Vector2(0.039,0.135),Vector2(0.046,0.143),
		Vector2(0.002,0.149)]),PackedFloat32Array([1.37,0.57,1.1,0.4,1.38,0.54]),1.0,0.17)
	for s: float in [-1,1]:
		_rod(Vector3(s*0.069,-0.112,0),Vector3(s*0.078,0.087,0),0.013,EDGE)
		_rod(Vector3(s*0.078,0.087,0),Vector3(s*0.047,GRIP.y,0),0.0065,IRON)
		for j: float in [-1,1]:
			_rod(Vector3(-0.041*j,-0.099,0.052*s),Vector3(0.044*j,0.066,0.052*s),0.004,0.14)
	_board(GRIP,Vector3(0.101,0.016,0.016),0.20)


func _sheet() -> void:
	_board(Vector3(0,0,-0.007),Vector3(0.226,0.314,0.012),0.107)
	_board(Vector3.ZERO,Vector3(0.204,0.286,0.005),0.57)
	_board(Vector3(0,0.001,0.0027),Vector3(0.201,0.283,0.0007),0.85)
	_board(Vector3(0,0.136,0.008),Vector3(0.082,0.022,0.009),0.056)
	_board(Vector3(0,0.13,0.014),Vector3(0.074,0.004,0.003),0.31)
	for y: float in [0.087,0.036,0.016,-0.004,-0.024,-0.044,-0.064,-0.112]:
		_board(Vector3(0,y,0.0032),Vector3(0.17,0.0013,0.00024),0.18)
	for x: float in [-0.085,-0.056,0.053,0.085]:
		_board(Vector3(x,-0.014,0.0032),Vector3(0.0014,0.10,0.00024),0.17)
	for i in 3:
		var y := 0.026-0.020*i
		_board(Vector3(-0.07,y,0.0032),Vector3(0.011,0.0046,0.00021),0.085)
		_board(Vector3(-0.033,y,0.0032),Vector3(0.032,0.0036,0.00021),0.163)
		_board(Vector3(0.008,y,0.0032),Vector3(0.041-i*0.009,0.0036,0.00021),0.149)
		_board(Vector3(0.069,y,0.0032),Vector3(0.012,0.0051,0.00021),0.172)


func _pencil() -> void:
	_turn_profile(Vector3.ZERO,PackedVector2Array([
		Vector2(0.0006,0),Vector2(0.0017,0.007),Vector2(0.0058,0.022),
		Vector2(0.0058,0.147),Vector2(0.0061,0.147),Vector2(0.0061,0.156),
		Vector2(0.0056,0.156),Vector2(0.0056,0.164),Vector2(0.0004,0.164)]),
		PackedFloat32Array([0.012,0.49,0.109,0.052,0.183,0.052,0.78,0.57]),1.0,0.94)


func _spectacles() -> void:
	_rod(Vector3(-0.012,0.022,-0.124),Vector3(0.012,0.022,-0.124),0.003,0.28)
	for s: float in [-1,1]:
		var centre := Vector3(0.038*s,0.018,-0.117)
		var prev := centre+Vector3(0.028*s,0,0.006)
		for j in range(1,21):
			var a := j*TAU/20
			var p := centre+Vector3(0.028*s*cos(a),0.023*sin(a),0.006*cos(a))
			_rod(prev,p,0.0031,0.095)
			prev = p
		_rod(prev,Vector3(0.098*s,0.021,-0.081),0.0028,0.12)
		_rod(Vector3(0.098*s,0.021,-0.081),Vector3(0.10*s,0.018,0.024),0.0031,0.085)
