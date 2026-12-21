extends RefCounted
## The same cast, log, tree, camera and sunlight in the scene and in the
## photograph kept in the archive. A new playthrough needs no file access.
const Clearing := preload("res://src/rendering/old_camp.gd")
const TreeModel := preload("res://src/rendering/orchard_tree.gd")
const Bed := preload("res://src/rendering/seed_bed.gd")
const Friends := preload("res://src/rendering/old_friends.gd")
const Print := preload("res://src/rendering/photo_print.gd")
const Sun := preload("res://src/rendering/orchard_light.gd")
const EYE := Vector3(.093,1.184,2.781)
const AIM := Vector3(.0,1.083,.139)
const FIELD := 26.2
var pair := Friends.new()
var tree := TreeModel.new()
var print_card := Print.new()
var light := Sun.new()
var camera: Camera3D
var bounce := OmniLight3D.new()


func build(world: Clearing, screen: SubViewportContainer, quality: int, plot: int) -> void:
	camera = world.camera
	light.setup(world,screen,quality)
	world.add_child(tree)
	var pip: Vector2 = Bed.LAND[1]
	tree.position = Clearing.BEDS[clampi(plot,0,1)]-Vector3(pip.x,0.,pip.y)
	tree.build(quality)
	tree.fruit.hide()
	tree.second.hide()
	tree.add_child(pair)
	pair.position = Vector3(.025,.0,-.912)
	pair.rotation.y = PI
	pair.build(quality)
	pair.add_child(print_card)
	pair.add_child(bounce)
	bounce.position = Vector3(.92,1.97,1.14)
	bounce.light_color = Color("ffecd3")
	bounce.light_energy = .66
	bounce.omni_range = 2.64
	bounce.omni_attenuation = 1.03
	bounce.light_specular = .45


func pose(t: float, sit: float, reach: float, together: float, voice: float, still: bool) -> void:
	tree.sample(t,still)
	pair.sample(t,sit,reach,together,voice,still)
	print_card.visible = reach>=.29
	if print_card.visible:
		print_card.transform = pair.card_pose()


func frame(eye: Vector3, aim: Vector3, angle: float, t: float, blur := .073, up := Vector3.UP) -> void:
	camera.global_transform = pair.global_transform*Transform3D(Basis.looking_at(aim-eye,up),eye)
	camera.fov = angle
	camera.reset_physics_interpolation()
	light.sample(t,false,eye.distance_to(aim)+.146,blur)


func portrait(t: float) -> void:
	frame(EYE,AIM,FIELD,t,.093)
