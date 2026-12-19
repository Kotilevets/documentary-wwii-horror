extends Node3D
## A rough offcut laid across one of the bags on the street side.
## Both things rock about their own contact points, then slide to rest.
const Studies := preload("res://src/rendering/study_props.gd")
const CUP := Vector3(-0.049, 0.0, -0.024)
const SPOON := Vector3(0.081, 0.0, 0.052)
const YAW := -PI * 0.4
var mug: MeshInstance3D
var spoon: MeshInstance3D
var active := false
var _under: Decal
var _shade: Decal
var _age := 0.0
var _strength := 0.0


func _ready() -> void:
	rotation.y = YAW
	position = Vector3(-4.5, 0.822, -88) + basis * Vector3(0, 0, -1.3)
	var maker := Ware.new()
	maker._place(self, "ServingBoard", Vector3.ZERO, 18.0, maker.plank)
	var wood := Surfaces.material("wood")
	if wood != null:
		var cut := wood.duplicate() as StandardMaterial3D
		cut.uv1_world_triplanar = false
		cut.uv1_scale = Vector3(1.11, 1.14, 1.55)
		cut.albedo_color = Color(0.78, 0.78, 0.78)
		cut.vertex_color_use_as_albedo = true
		cut.cull_mode = BaseMaterial3D.CULL_DISABLED
		$ServingBoard.material_override = cut
	mug = Studies.place(self, "mug", CUP, 0.0, 1.24)
	if mug == null:
		maker._place(self, "StockCup", CUP, 16.0, maker.tin)
		mug = get_node("StockCup")
	maker._place(self, "Spoon", SPOON, 12.0, maker.cutlery)
	spoon = get_node("Spoon")
	mug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spoon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_under = Studies.contact(self, "MugShadow", CUP, Vector2(0.161, 0.153))
	_shade = Studies.contact(self, "SpoonShadow", SPOON, Vector2(0.199, 0.054))
	reset()


func reset() -> void:
	active = false
	_age = 0.0
	_strength = 0.0
	_pose()


func strike(strength: float) -> void:
	if strength <= 0.0:
		return
	_strength = clampf(strength, 0.0, 1.0)
	_age = 0.0
	active = true
	_pose()


func advance(dt: float) -> void:
	if not active:
		return
	_age = minf(_age + dt, 1.35)
	active = _age < 1.35
	_pose()


func _pose() -> void:
	var t := _age
	var fade := exp(-4.6 * t) * (1.0 - smoothstep(0.92, 1.35, t)) * _strength
	var tilt := sin(t * 34.0) * 0.29 * fade
	var shift := (1.0 - exp(-10.0 * t)) * _strength
	# Lift the low edge just enough for the cup to pivot on the rim.
	mug.rotation = Vector3(tilt, 0.82 + shift * 0.19, -tilt * 0.32)
	mug.position = CUP + Vector3(-0.008 * shift, absf(sin(tilt)) * 0.055, 0.024 * shift)
	var rattle := 0.14 * sin(t * 65.0) * fade
	spoon.rotation = Vector3(0.0, -0.3 + shift * 0.52, rattle)
	spoon.position = SPOON + Vector3(0.043 * shift, absf(sin(rattle)) * 0.08, 0.036 * shift)
	if _under != null:
		_under.position = mug.position.slide(Vector3.UP)
		_shade.position = spoon.position.slide(Vector3.UP)
		_shade.rotation.y = spoon.rotation.y


class Ware extends "res://src/rendering/hamlet.gd":
	func plank() -> void:
		_board(Vector3(0, -0.012, 0), Vector3(0.56, 0.024, 0.31), 0.59)
		for x: float in [-0.238, 0.238]:
			for z: float in [-0.103, 0.103]:
				_turn_profile(Vector3(x, 0, z), PackedVector2Array([Vector2(0.005, 0),
						Vector2(0.004, 0.001), Vector2(0, 0.001)]), PackedFloat32Array([0.38, 0.55]), 1.0, 0.15)

	func tin() -> void:
		_turn_profile(Vector3.ZERO, PackedVector2Array([Vector2(0, 0), Vector2(0.052, 0),
				Vector2(0.055, 0.099), Vector2(0.058, 0.1), Vector2(0.054, 0.103),
				Vector2(0.052, 0.1), Vector2(0.05, 0.006), Vector2(0, 0.006)]),
				PackedFloat32Array([0.3, 0.83, 0.24, 0.54, 0.44, 0.69, 0.34]), 1.0, 0.54)
		for j in 12:
			var a := PI * j / 12
			var b := PI * (j + 1) / 12
			var p := Vector3(0.051 + sin(a) * 0.037, 0.052 + cos(a) * 0.031, 0)
			var q := Vector3(0.051 + sin(b) * 0.037, 0.052 + cos(b) * 0.031, 0)
			_board((p + q) * 0.5, Vector3(0.006, p.distance_to(q) + 0.002, 0.013), 0.29,
					Basis(Quaternion(Vector3.UP, p.direction_to(q))))

	func cutlery() -> void:
		for i in 24:
			var a := TAU * i / 24
			var b := TAU * (i + 1) / 24
			for j in 4:
				var p := float(j) / 4.0
				var q := float(j + 1) / 4.0
				var tone := 0.27 + 0.08 * cos(a) + 0.08 * q
				_quad(_bowl(a, p), _bowl(b, p), _bowl(b, q), _bowl(a, q), tone)
		for i in 18:
			var p := i / 18.0
			var q := (i + 1) / 18.0
			_quad(_spoon_handle(p, -1), _spoon_handle(p, 1), _spoon_handle(q, 1), _spoon_handle(q, -1), 0.32)

	func _bowl(angle: float, radius: float) -> Vector3:
		return Vector3(0.058 + 0.032 * radius * cos(angle), 0.0007 + 0.011 * radius * radius,
				0.021 * radius * sin(angle))

	func _spoon_handle(t: float, side: float) -> Vector3:
		return Vector3(0.028 - 0.12 * t, 0.011 * (1.0 - t) + 0.0008 + 0.006 * sin(PI * t),
				side * (0.004 + 0.005 * smoothstep(0.46, 0.88, t) - 0.004 * smoothstep(0.88, 1.0, t)))
