extends "res://src/rendering/lida_home.gd"
## The embroidered runner, bird and pages share the original tabletop.
const Spread := preload("res://src/rendering/keepsake_page.gd")
const Pair := preload("res://src/rendering/lida_family.gd")
const Toy := preload("res://src/rendering/clockwork_tit.gd")
const Ink := preload("res://src/rendering/keepsake_ink.gd")
var book := Spread.new()
var pair := Pair.new()
var toy := Toy.new()
var hands := preload("res://src/rendering/keepsake_hands.gd").new()
var pen := Ink.new()
var point := Vector3.ZERO
var _appear := .0


func layout(photo: Image, quality: int) -> void:
	add_child(book)
	book.transform = Transform3D(Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP),Vector3(-.041,.778,.218))
	book.build(photo,quality)
	book.add_child(hands)
	hands.position = Spread.PLUS
	hands.build(quality)
	add_child(pair)
	pair.build(quality)
	add_child(toy)
	toy.build(quality)
	toy.position = Vector3(.365,.76,.213)
	toy.rotation.y = -.47
	toy.sample(1.,1.,1.,0.)


func prepare_note(index: int) -> void:
	pen.prepare(index)
	book.inscribe(pen.ink)


func set_note(index: int) -> void:
	book.inscribe(Ink.texture(index) if index>=0 else null)


func write(progress: float, appear: float, t: float) -> void:
	point = pen.sample(progress)
	_appear = appear
	hands.sample(point,appear,t,_still)


func table(t: float, talk: int, mouth: float, look_other: float,
		reverse: float, fixed: float, reach: float, flap: float) -> void:
	sample(.0 if _still else t)
	book.pose(reverse,fixed,reach)
	pair.sample(t,book.card.global_position,.0,mouth if talk%2==0 else .0,
			mouth if talk%2 else .0,look_other,.727,_still)
	toy.sample(1.,1.,1.,flap)


func above(x: float, y: float, height: float, pitch: float, field: float, side := .0) -> void:
	var target := book.to_global(Vector3(x,y,.0))
	var eye := book.to_global(Vector3(x+side,y-pitch,height))
	frame(eye,target,field,.044,.14)
