extends "res://src/rendering/return_home.gd"
## The loose reel, leader, fingers and both photographs use deck coordinates.
const Deck := preload("res://src/rendering/return_deck.gd")
const Hands := preload("res://src/rendering/return_hands.gd")
const Print := preload("res://src/rendering/keepsake_page.gd")
const Ink := preload("res://src/rendering/keepsake_ink.gd")
const Toy := preload("res://src/rendering/clockwork_tit.gd")
var base := Node3D.new()
var deck := Deck.new()
var hands := Hands.new()
var toy := Toy.new()
var photo: MeshInstance3D
var inscribed := false


func layout(quality: int) -> void:
	add_child(base)
	base.transform = Transform3D(Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP),Vector3(-.038,.761,.196))
	base.add_child(deck)
	deck.build(quality)
	base.add_child(hands)
	hands.build(quality)
	add_child(toy)
	toy.build(quality)
	toy.position = Vector3(.35,.761,.42)
	toy.rotation.y = -.48
	_card(CampPhoto,true)
	var image := GameState.first_print()
	if image:
		image.generate_mipmaps()
		photo = _card(ImageTexture.create_from_image(image),false)
		var index := GameState.first_inscription()
		if index>=0:
			inscribed = true
			var paper := photo.mesh.material as ShaderMaterial
			paper.set_shader_parameter("lead",Ink.texture(index))
			paper.set_shader_parameter("written",true)
	elif GameState.has_reunion_photo():
		photo = _card(load("res://assets/textures/ui/reunion_meadow.png" if GameState.reunion_in_meadow()
				else "res://assets/textures/ui/reunion_print.png"),false)


func _card(face: Texture2D, old: bool) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(.228,.152)
	if not old:
		mesh.subdivide_width = 16
		mesh.subdivide_depth = 32
	var paper := ShaderMaterial.new()
	paper.shader = Shader.new()
	paper.shader.code = Print.SEPIA
	paper.set_shader_parameter("face",face)
	paper.set_shader_parameter("old_card",old)
	mesh.material = paper
	var card := MeshInstance3D.new()
	card.mesh = mesh
	base.add_child(card)
	card.position = Vector3(-.34,.005,.0013) if old else Vector3(-.342,-.176,.002)
	card.rotation.z = .12 if old else -.059
	return card


func turn_card(fraction: float) -> Vector3:
	var curve := sin(PI*fraction)
	photo.rotation.x = -PI*fraction
	photo.position.z = .002+.095*curve
	photo.mesh.material.set_shader_parameter("bow",curve)
	return photo.transform*Vector3(.108,-.034,.0)+Vector3.BACK*.005


func above(x: float, y: float, height: float, pitch: float, field: float, side := .0, z := .06) -> void:
	var target := base.to_global(Vector3(x,y,z))
	var eye := base.to_global(Vector3(x+side,y-pitch,height))
	frame(eye,target,field,.033,.179)


func bird_view() -> void:
	frame(Vector3(.176,.979,.758),Vector3(.35,.818,.42),29.,.137,.102)


func chair_view(ease: float) -> void:
	frame(Vector3(.30,1.22,.99).lerp(Vector3(.12,1.19,.74),ease),
			Vector3(-.47,1.043,-.58),29.,.114,.149)
