extends "res://src/rendering/field_lorry.gd"
## The depot vehicle uses the road lorry's chassis, rolling gear and canvas.
## All moving panels are children of the sprung body. Keep the two handholds
## on the boards themselves, even when the lorry rocks or backs up.
const CAB_HINGE := Vector3(-0.868,0,-1.45)
const BED_HINGE := Vector3(0,1.08,2.81)
const INSIDE := Vector3(0.078,1.42,0.73)
const OUTSIDE := Vector3(-0.042,1.48,0.75)
const GRIP := Vector3(0.74,0.51,0.06)
var gate: Node3D
var door: Node3D


func _ready() -> void:
	var shop := Joiner.new()
	shop.unloading = true
	_assemble(shop)
	gate = _hinge("Tailgate",BED_HINGE)
	door = _hinge("DriverDoor",CAB_HINGE)
	shop.fit(gate,"DepotTailboard",shop.tailboard,0.86)
	shop.fit(door,"DepotDoor",shop.panel,0.64)
	var pane := shop.fit(door,"DepotDoorGlass",shop.pane,0.23)
	pane.material_override = body.get_node("DepotLorryGlass").material_override
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _hinge(label: String, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = label
	pivot.position = at
	body.add_child(pivot)
	return pivot


func open_gate(amount: float) -> void:
	gate.rotation.x = deg_to_rad(175.0) * clampf(amount,0,1)


func open_door(amount: float) -> void:
	door.rotation.y = -1.24 * clampf(amount,0,1)


func latch(side: int) -> Vector3:
	return gate.to_global(GRIP if side == 1 else GRIP * Vector3(-1,1,1))


func handle(inside: bool) -> Vector3:
	return door.to_global(INSIDE if inside else OUTSIDE)


class Joiner extends Coachworks:
	func _cab() -> void:
		super._cab()
		# Footwell, cowl, sill, rear bulkhead and passenger door lining.
		_board(Vector3(0,0.777,-1.02),Vector3(1.70,0.086,1.14),IRON)
		_board(Vector3(0,1.178,-1.529),Vector3(1.70,0.80,0.134),PAINT)
		_board(Vector3(0,1.522,-1.467),Vector3(1.52,0.157,0.165),0.049)
		_board(Vector3(0,1.175,-0.493),Vector3(1.70,0.775,0.098),PAINT)
		_board(Vector3(0.819,1.193,-1.014),Vector3(0.071,0.772,1.052),0.049)
		_board(Vector3(-0.828,1.88,-1.485),Vector3(0.047,0.61,0.052),PAINT)
		for y: float in [0.956,1.46]:
			_board(Vector3(-0.868,y,-1.453),Vector3(0.068,0.076,0.058),RIM)
		# Bench with a piping strip across the front of the cushion.
		_board(Vector3(0,0.933,-0.809),Vector3(1.39,0.226,0.418),IRON)
		_board(Vector3(0,1.068,-0.83),Vector3(1.48,0.104,0.482),0.057)
		_board(Vector3(0,1.092,-1.074),Vector3(1.465,0.013,0.008),0.126)
		_board(Vector3(0,1.317,-0.596),Vector3(1.474,0.525,0.087),0.057,Basis(Vector3.RIGHT,0.099))
		# The inclined wheel is mounted on the column, clear of the glass.
		var hub := Vector3(-0.41,1.52,-1.30)
		var turn := Basis(Vector3.RIGHT,PI/4)
		_rod(hub-turn.y*0.52,hub,0.045,IRON)
		_turn_profile(hub,PackedVector2Array([Vector2(0,0),Vector2(0.039,0),Vector2(0.04,0.031),
				Vector2(0,0.035)]),PackedFloat32Array([0.053,0.14,0.079]),1,1,turn)
		for i in 30:
			var a := turn * Vector3.RIGHT.rotated(Vector3.UP,TAU*i/30.0)
			var b := turn * Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/30.0)
			_rod(hub+0.20*a,hub+0.20*b,0.021,CHAR)
			if i%10 == 0:
				_rod(hub+turn.y*0.008,hub+0.20*a,0.014,RIM)
		_rod(Vector3(-0.043,0.817,-1.206),Vector3(0,1.26,-1.063),0.023,IRON)
		_board(Vector3(0,1.26,-1.063),Vector3(0.046,0.049,0.046),RUBBER)


	func panel() -> void:
		_board(Vector3(0.007,1.196,0.45),Vector3(0.048,0.763,0.891),IRON)
		_board(Vector3(-0.015,1.196,0.45),Vector3(0.019,0.724,0.863),0.101)
		_board(Vector3(0.031,1.207,0.45),Vector3(0.024,0.629,0.763),0.079)
		for z: float in [0.021,0.179,0.878]:
			_board(Vector3(0.011,1.89,z),Vector3(0.038,0.597,0.033),PAINT)
		for y: float in [1.587,2.168]:
			_board(Vector3(0.011,y,0.45),Vector3(0.055,0.042,0.897),RIM)
		for grip: Vector3 in [INSIDE,OUTSIDE]:
			_board(grip,Vector3(0.023,0.026,0.153),0.243)
			for offset: float in [-0.068,0.068]:
				var pin := grip+Vector3.BACK*offset
				_rod(pin,Vector3(0,pin.y,pin.z),0.016,RIM)
		_rod(Vector3(0.065,1.34,0.198),Vector3(0.065,1.279,0.293),0.019,RIM)
		_board(Vector3(0.079,1.279,0.293),Vector3(0.048,0.035,0.035),CHAR)


	func pane() -> void:
		_quad(Vector3(0.011,1.595,0.024),Vector3(0.011,2.17,0.024),
				Vector3(0.011,2.17,0.878),Vector3(0.011,1.595,0.878),0.103)


	func tailboard() -> void:
		# Four separate planks with rubbed top edges. Both faces are seen
		# when the storemen lower the panel past the horizontal.
		for j in 4:
			var y := 0.091 + j*0.142
			var tone := 0.088+0.014*((j+1)%3)
			_board(Vector3(0,y,-0.033),Vector3(1.923,0.137,0.054),tone)
			for sign_z: float in [-1,1]:
				_board(Vector3(0,y+0.064,-0.033+sign_z*0.027),Vector3(1.92,0.007,0.003),tone+0.059)
		for side: float in [-1,1]:
			for x: float in [side*0.41,side*0.91]:
				_board(Vector3(x,0.295,0.005),Vector3(0.065,0.586,0.026),IRON)
				_board(Vector3(x,0.30,-0.068),Vector3(0.051,0.56,0.018),0.061)
				for k in 4:
					_board(Vector3(x,0.087+k*0.135,0.019),Vector3(0.019,0.019,0.009),RIM)
				_rod(Vector3(x-0.09,0,0),Vector3(x+0.09,0,0),0.042,0.104)
			# One long bail per man, spanning both hand positions.
			var grip := GRIP * Vector3(side,1,1)
			_rod(grip-Vector3.RIGHT*0.36*side,grip+Vector3.RIGHT*0.108*side,0.026,0.209)
			for offset: float in [-0.355,-0.13,0.103]:
				var pin := grip+Vector3.RIGHT*offset*side
				_rod(pin,pin-Vector3.BACK*0.075,0.026,RIM)
				_board(pin-Vector3.BACK*0.059,Vector3(0.057,0.079,0.015),IRON)
