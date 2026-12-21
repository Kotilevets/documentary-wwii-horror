extends "res://src/rendering/road_letter.gd"
## The same folded drawing, held years later. The larger grip still pivots
## about the contact on the edge, including when the second fold is opened.
const Mail := preload("res://src/scenes/epilogue/road_mail.gd")
const SIZE := 1.145


func prepare(gift: int) -> void:
	setup(Mail.DRAWING,Mail.NOTES[1+clampi(gift,-1,1)])
	_paper.set_shader_parameter("weathered",true)
	for hand: Hand in [_right,_left]:
		var skin := hand.skin.get_active_material(0).duplicate() as StandardMaterial3D
		skin.albedo_color = Color("c39577")
		skin.roughness = .82
		hand.skin.material_override = skin
		var wool := hand.sleeve.get_active_material(0).duplicate() as StandardMaterial3D
		wool.albedo_color = Color("667c89")
		hand.sleeve.material_override = wool


func _pinch(hand: Hand, edge: Vector3, loose: float) -> void:
	super(hand,edge,loose)
	hand.wrist.scale = Vector3.ONE*SIZE
	hand.wrist.position = edge+(hand.wrist.position-edge)*SIZE
	hand.sleeve.position = hand.wrist.position
	hand.sleeve.scale = Vector3(SIZE,SIZE,1.)
