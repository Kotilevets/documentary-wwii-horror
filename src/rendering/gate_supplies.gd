extends Node3D
## Dressing beyond the north gate. Keep both paths beside the loads clear.
const Yard := preload("res://src/rendering/yard.gd")
const Studies := preload("res://src/rendering/study_props.gd")
const CART := Vector3(-3.55, 0, -108.05)
const STACK := Vector3(4.65, 0, -109.5)


func _ready() -> void:
	var shop := Stores.new()
	if not Yard.place(self, "cart", CART, PI * 0.5, false):
		shop.fit(self, "Handcart", CART, shop.handcart)
	shop.fit(self, "CartLoad", CART, shop.load_cart)
	shop.fit(self, "TransitCases", STACK, shop.stack)
	Studies.contact(self, "WheelShade", CART, Vector2(1.76, 3.14))
	Studies.contact(self, "CaseShade", STACK, Vector2(1.79, 3.15))


class Stores extends "res://src/rendering/hamlet.gd":
	func fit(root: Node3D, label: String, at: Vector3, build: Callable) -> void:
		_place(root, label, at, 31.0, build)
		var mesh := root.get_node(NodePath(label)) as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mesh.visibility_range_end_margin = 0.0


	func load_cart() -> void:
		# The Dust deck is at 0.71 m. Its local X runs from -0.26 to
		# 1.49 m under the cargo, and points north after the quarter turn.
		for i in 2:
			var base := Vector3(0, 0.708, -0.202 - 0.79 * i)
			_case(base, Vector3(0.958, 0.402, 0.731), 0.113)
			_case(base + Vector3(0.014 - 0.023*i, 0.402, 0), Vector3(0.924, 0.384, 0.708), 0.184 - 0.05*i)


	func stack() -> void:
		for i in 3:
			var x := 0.016 * sin(4.4*i)
			_case(Vector3(x, 0.51*i, -0.745), Vector3(1.52, 0.51, 1.333), 0.135 + 0.024*i)
			if i != 2:
				_case(Vector3(-x, 0.51*i, 0.746), Vector3(1.59, 0.51, 1.393), 0.164 - 0.037*i)
		_case(Vector3(0.107, 1.02, 0.676), Vector3(1.147, 0.454, 1.135), 0.21)
		_canvas()


	## Cleats at the ends, two hoop irons over the lid and a recessed pull.
	func _case(base: Vector3, size: Vector3, tone: float) -> void:
		var mid := base + Vector3.UP * (0.5*size.y)
		var x := size.x * 0.5
		var z := size.z * 0.5
		var top := size.y * 0.5
		_board(mid, size - Vector3(0, 0.014, 0), tone)
		var front := mid + Vector3.BACK*(z+0.002)
		var side := mid + Vector3.LEFT*(x+0.006)
		for y: float in [-0.32, 0.0, 0.32]:
			var gap := Vector3.UP * (size.y*y)
			_face(front+gap, Vector3.RIGHT*x, Vector3.UP*0.004, CHAR)
			_face(side+gap, Vector3.BACK*z, Vector3.UP*0.005, CHAR)
		for s: float in [-1, 1]:
			var foot := side + Vector3.BACK * (z-0.062) * s
			_board(foot, Vector3(0.035,size.y-0.016,0.083),tone*0.87)
			for k: float in [-1,1]:
				_board(foot + Vector3(-0.021,k*(top-0.047),0), Vector3(0.012,0.017,0.018),IRON)
		_face(side, Vector3.BACK*0.12, Vector3.UP*0.051, CHAR)
		_board(side+Vector3(-0.022,0.03,0), Vector3(0.036,0.026,0.243),0.074)
		for s: float in [-1, 1]:
			var post := mid + Vector3.RIGHT * s * (x-0.037)
			_board(post, Vector3(0.082, size.y, size.z+0.048), tone*1.35)
			var hoop := Vector3.RIGHT * s * (x-0.116)
			_face(mid+hoop+Vector3.UP*(top-0.004), Vector3.BACK*z, Vector3.RIGHT*0.021, IRON)
			for sign_z: float in [-1, 1]:
				var strap := mid+hoop+Vector3.BACK*sign_z*(z+0.004)
				_face(strap, Vector3.RIGHT*0.021*sign_z, Vector3.UP*(top-0.004), IRON)
				_board(strap+Vector3.UP*0.074, Vector3(0.059, 0.027, 0.012), 0.091)
		_face(front+Vector3.BACK*0.001, Vector3.RIGHT*0.097, Vector3.UP*0.044, CHAR)
		_board(front+Vector3(0, 0.008, 0.015), Vector3(0.216, 0.024, 0.027), 0.07)


	## The oiled sheet hangs over the sides of the taller pile. The longer
	## folds at either end hang free of the straps pressing down the middle.
	func _canvas() -> void:
		var previous := PackedVector3Array()
		for i in 21:
			var t := i / 20.0
			var z := -1.444 + 1.397*t
			var fold := sin(39*t + 1.8*cos(15*t))
			var span := 0.805 + 0.014*fold
			var hem := 0.73 + 0.192*sin(PI*t) + 0.029*fold
			var crest := 1.546 + 0.011*cos(24*t)
			var strip := PackedVector3Array([
				Vector3(-span-0.033, hem, z), Vector3(-span, 1.295+0.07*fold, z),
				Vector3(-0.798, 1.504, z), Vector3(-0.754, crest, z),
				Vector3(0.001, crest+0.013, z), Vector3(0.753, crest, z),
				Vector3(0.793, 1.507, z), Vector3(span, 1.25, z),
				Vector3(span+0.023, hem+0.165, z)
			])
			if i > 0:
				for k in range(strip.size() - 1):
					var cloth := 0.071 + 0.018*fold + 0.009*sin(2.31*k + 1.93*i)
					var tone := IRON if i in [4, 17] else cloth
					_quad(previous[k], previous[k+1], strip[k+1], strip[k], tone)
			previous = strip


	func handcart() -> void:
		_board(Vector3(0, 0.669, -0.605), Vector3(1.132, 0.078, 1.812), TIMBER)
		_board(Vector3(0, 0.523, -0.49), Vector3(1.491, 0.084, 0.092), IRON)
		for s: float in [-1, 1]:
			_wheel(Vector3(s*0.727, 0.524, -0.49), 0.0)
			_board(Vector3(s*0.368, 0.584, -0.544), Vector3(0.087, 0.094, 1.872), TIMBER)
			_board(Vector3(s*0.368, 0.455, 0.872), Vector3(0.057, 0.061, 1.427),
					TIMBER, Basis(Vector3.RIGHT, 0.208))
			_board(Vector3(s*0.368, 0.191, 1.319), Vector3(0.067, 0.382, 0.082), IRON)
			for i in 5:
				_board(Vector3(s*0.555, 0.76+0.105*i, -0.606), Vector3(0.043, 0.099, 1.82), 0.114+0.016*sin(i))
				_board(Vector3(0, 0.76+0.105*i, -0.606+s*0.891), Vector3(1.062, 0.099, 0.042), EDGE)
			for z: float in [-1.416, -0.535, 0.193]:
				_board(Vector3(s*0.594, 0.988, z), Vector3(0.036, 0.582, 0.045), IRON)
