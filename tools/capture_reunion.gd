extends Node
## After importing textures, run this scene with -- --dest ABSOLUTE_NEW_FILE.png
## to expose a three-by-two print of the final pose, without the game's HUD.
const Plate := preload("res://src/rendering/album_plate.gd")


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--dest")
	if index<0 or index+1>=args.size() or not args[index+1].ends_with(".png") or FileAccess.file_exists(args[index+1]):
		printerr("Please supply an unused PNG path.")
		get_tree().quit(2)
		return
	var photo := SubViewport.new()
	photo.size = Vector2i(1800,1200)
	photo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(photo)
	var screen := SubViewportContainer.new()
	photo.add_child(screen)
	var lens := SubViewport.new()
	lens.size = photo.size
	lens.own_world_3d = true
	lens.msaa_3d = Viewport.MSAA_4X
	screen.add_child(lens)
	var world := Plate.Clearing.new()
	lens.add_child(world)
	world.assemble(screen,false,2)
	var scene := Plate.new()
	scene.build(world,screen,2,int(args.has("--meadow")))
	world.sample(4.76)
	scene.pose(4.76,1.,1.,1.,.0,false)
	scene.portrait(4.76)
	for i in 12:
		await get_tree().process_frame
	var shot := photo.get_texture().get_image()
	if shot==null or shot.get_size()!=photo.size:
		get_tree().quit(3)
		return
	var error := shot.save_png(args[index+1])
	print("Print ",shot.get_size()," ",error_string(error))
	get_tree().quit(error)
