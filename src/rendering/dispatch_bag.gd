extends Node3D
## Single travelling prop. The origin is at the centre of the raised handle.
const SEAL := Vector3(0,-0.244,0.076)
const LEFT := Vector3(-0.066,0,0)
const RIGHT := Vector3(0.066,0,0)


func _ready() -> void:
	var maker := Leather.new()
	maker._place(self,"CourierValise",Vector3.ZERO,30,maker.casework)
	get_node("CourierValise").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_print("KURIER",Vector3(0,-0.144,0.063),0.018)
	_print("7",Vector3(0,-0.181,0.063),0.038)
	_print("7",SEAL+Vector3.BACK*0.004,0.018,true)


func _print(words: String, p: Vector3, height: float, light := false) -> void:
	var text := TextMesh.new()
	text.text = words
	text.font_size = 56
	text.pixel_size = height / 41.0
	text.depth = 0.00032
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.86,0.78,0.71) if light else Color(0.031,0.026,0.023)
	var letters := MeshInstance3D.new()
	letters.mesh = text
	letters.material_override = ink
	letters.position = p
	letters.visibility_range_end = 17
	letters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(letters)


class Leather extends "res://src/rendering/hamlet.gd":
	func _line(a: Vector3, b: Vector3, width: float, shade: float) -> void:
		var axis := a.direction_to(b)
		var up := Vector3.BACK if absf(axis.z)<0.98 else Vector3.UP
		var side := up.cross(axis).normalized()
		_board((a+b)*0.5,Vector3(a.distance_to(b)+0.001,width,width),shade,Basis(axis,side,axis.cross(side)))

	func _coin(p: Vector3, r: float, shade: float) -> void:
		_turn_profile(p,PackedVector2Array([Vector2(r,0),Vector2(r,0.004),
				Vector2(0.83*r,0.006),Vector2(0,0.006)]),PackedFloat32Array([0.6,1.4,1]),
				1,shade,Basis(Vector3.RIGHT,PI/2))

	func casework() -> void:
		# Folded sides, reinforced corners and two stitched straps.
		_board(Vector3(0,-0.237,0),Vector3(0.402,0.274,0.089),0.043)
		_board(Vector3(0,-0.168,0),Vector3(0.428,0.148,0.107),0.093)
		for s: float in [-1,1]:
			_board(Vector3(0,-0.265,0.045*s),Vector3(0.424,0.234,0.01),0.068)
			_board(Vector3(0,-0.238,0.054*s),Vector3(0.426,0.008,0.007),0.166)
			_board(Vector3(s*0.206,-0.242,0),Vector3(0.009,0.255,0.019),0.094)
			for i in 36:
				_board(Vector3((i-17.5)*0.0113,-0.23,s*0.054),Vector3(0.006,0.0016,0.0018),0.48)
			for side: float in [-1,1]:
				var x := 0.143*side
				_board(Vector3(x,-0.239,0.055*s),Vector3(0.035,0.285,0.009),0.028)
				_board(Vector3(0.191*side,-0.36,0.053*s),Vector3(0.046,0.046,0.007),0.15)
				_board(Vector3(x,-0.383,0),Vector3(0.036,0.008,0.121),0.036)
				for k: float in [-1,1]:
					_board(Vector3(x+0.013*k,-0.239,0.06*s),Vector3(0.002,0.277,0.002),0.25)
					_board(Vector3(x+0.019*k,-0.267,0.064*s),Vector3(0.004,0.034,0.005),0.53)
					_board(Vector3(x,-0.267+0.015*k,0.064*s),Vector3(0.04,0.004,0.005),0.53)
			# The two halves of the arch leave room for both hands.
			var ring := Vector3(s*0.135,-0.085,0)
			_board(ring,Vector3(0.048,0.017,0.041),0.43)
			_line(ring,Vector3(s*0.135,-0.027,0),0.019,0.14)
			_line(Vector3(s*0.135,-0.027,0),Vector3(s*0.107,0,0),0.022,0.096)
			for y: float in [-0.258,-0.307,-0.338]:
				_coin(Vector3(s*0.143,y,0.06),0.003,0.512)
		_board(Vector3.ZERO,Vector3(0.23,0.024,0.024),0.054)
		_board(Vector3(0,-0.163,0.057),Vector3(0.119,0.089,0.007),0.32)
		_board(Vector3(0,-0.163,0.061),Vector3(0.106,0.079,0.002),0.83)
		# Light sealing cord through the eyelets and a stamped wax rosette.
		var wax := Vector3(0,-0.244,0.068)
		for s: float in [-1,1]:
			for y: float in [-0.162,-0.34]:
				var eye := Vector3(0.09*s,y,0.058)
				_coin(eye,0.008,0.47)
				_line(eye+Vector3.BACK*0.005,wax,0.0049,0.76)
		_coin(wax,0.032,0.21)
		_coin(wax+Vector3.BACK*0.005,0.024,0.06)
		for i in 24:
			var r := Basis(Vector3.BACK,TAU*i/24)
			_board(wax+r.y*0.026+Vector3.BACK*0.006,Vector3(0.003,0.005,0.003),0.54,r)
