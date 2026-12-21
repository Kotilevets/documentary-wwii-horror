extends "res://src/rendering/lida_home.gd"
## Local XY runs across the table from the child's seat. The deck, fingers,
## freestanding microphone, photograph and cable use the same metre scale.
const Deck := preload("res://src/rendering/tape_deck.gd")
const Hands := preload("res://src/rendering/tape_hands.gd")
const Pair := preload("res://src/rendering/lida_family.gd")
const Print := preload("res://src/rendering/keepsake_page.gd")
const Toy := preload("res://src/rendering/clockwork_tit.gd")
const GRAPHITE := Color(.014,.019,.018,.73)
const CHROME := Color(.49,.421,.295,.46)
const CHERRY := Color(.305,.031,.018,.82)
var base := Node3D.new()
var deck := Deck.new()
var hands := Hands.new()
var pair := Pair.new()
var toy := Toy.new()
var photo := MeshInstance3D.new()


func layout(quality: int) -> void:
	add_child(base)
	base.transform = Transform3D(Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP),Vector3(.073,.761,.213))
	base.add_child(deck)
	deck.build(quality)
	base.add_child(hands)
	hands.build(quality)
	add_child(pair)
	pair.build(quality)
	add_child(toy)
	toy.build(quality)
	toy.position = base.to_global(Vector3(.389,.166,.0))
	toy.rotation.y = -.48
	var mesh := QuadMesh.new()
	mesh.size = Vector2(.242,.161)
	var emulsion := ShaderMaterial.new()
	emulsion.shader = Shader.new()
	emulsion.shader.code = Print.SEPIA
	emulsion.set_shader_parameter("face",CampPhoto)
	emulsion.set_shader_parameter("old_card",true)
	mesh.material = emulsion
	photo.mesh = mesh
	base.add_child(photo)
	photo.position = Vector3(-.351,.002,.0016)
	photo.rotation.z = .135
	_microphone()


func _microphone() -> void:
	var c := _carve
	var p := Vector3(.291,-.018,.0)
	var up := Vector3.BACK
	c.begin()
	c.tube(p,p+up*.006,.049,GRAPHITE,.05,32)
	c.tube(p+up*.006,p+up*.009,.05,CHROME,.048,32)
	c.tube(p+up*.009,p+up*.022,.048,JADE,.029,32)
	c.tube(p+up*.022,p+up*.034,.016,GRAPHITE,.012)
	c.tube(p+up*.034,p+up*.114,.008,CHROME)
	var head := p+up*.126
	for side in [-1,1]:
		var stem := p+up*.094+Vector3(.039*side,0.,0.)
		c.tube(p+up*.073,stem,.0032,CHROME)
		c.tube(stem,stem+up*.032,.0032,CHROME)
		var pin := head+Vector3(.038*side,0.,0.)
		c.tube(pin-Vector3.RIGHT*.006,pin+Vector3.RIGHT*.006,.0068,CHROME)
	c.tube(head-up*.045,head+up*.044,.032,GRAPHITE,-1.,28)
	c.egg(head+up*.043,Vector3(.032,.032,.011),JADE)
	c.egg(head-up*.044,Vector3(.032,.032,.008),JADE)
	for i in 16:
		var y := (i-7.5)*.0057
		c.tube(head+up*(y-.0011),head+up*(y+.0011),.033,CHROME,-1.,32)
	c.tube(head-up*.047,head-up*.043,.033,CHERRY,-1.,32)
	for y in [-.033,.033]:
		c.box(head+Vector3(.0,y,.0),Vector3(.007,.003,.088),CHROME)
	var wire := Curve3D.new()
	for pt in [Vector3(.19,.035,.038),Vector3(.232,.058,.006),Vector3(.35,.061,.003),
			Vector3(.374,-.049,.003),Vector3(.326,-.053,.008)]:
		wire.add_point(pt)
	for i in range(1,wire.point_count-1):
		var tangent := .166*(wire.get_point_position(i+1)-wire.get_point_position(i-1))
		wire.set_point_in(i,-tangent)
		wire.set_point_out(i,tangent)
	var prev := wire.get_point_position(0)
	for i in 48:
		var tip := wire.samplef((i+1)/12.)
		c.tube(prev,tip,.0024,GRAPHITE)
		prev = tip
	c.end(base,"DeskMicrophone")


func pose(t: float, thread: float, travel: float, mode: int, level: float, press: float,
		reach: float, pinch: bool, key: int, mouth: Vector2, look: float, smile: float) -> void:
	sample(.0 if _still else t)
	deck.sample(thread,travel,mode,level,press)
	var where := Deck.tip_at(thread)+Vector3.BACK*.004 if pinch else Deck.key_at(key)-Vector3.BACK*(.006*press)
	hands.sample(where,reach,float(pinch))
	var watch := deck.global_position.lerp(photo.global_position,.19)
	pair.sample(t,watch,.0,mouth.x,mouth.y,look,smile,_still)
	toy.sample(1.,1.,1.,.0)


func above(x: float, y: float, height: float, pitch: float, field: float, side := .0) -> void:
	var target := base.to_global(Vector3(x,y,.06 if x>-.23 else .0))
	var eye := base.to_global(Vector3(x+side,y-pitch,height))
	frame(eye,target,field,.033,.179)
