extends Node3D
## Texture data and chart routing on the player skeleton and both cast LODs.
const Maps := preload("res://src/rendering/hand_maps91.gd")
const CastHand := preload("res://src/rendering/cast_hand87.gd")
const Portrait := preload("res://src/rendering/portrait.gd")
@onready var guard = $RunGuard
var passes := 0
var failures := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passes += int(ok)
	failures += int(not ok)


func _charts() -> void:
	for tex: Texture2D in [Maps.COLOR_MAP,Maps.NORMAL_MAP,Maps.MATERIAL_MAP]:
		var label := tex.resource_path.get_file()
		var image := tex.get_image()
		check(image!=null and image.get_size()==Vector2i(2048,2048) and image.has_mipmaps(),label+" imported with mipmaps")
		if not image or image.get_width()!=2048:
			continue
		var replicated := true
		var detailed := true
		var plates := true
		for row in 2:
			for digit in 6:
				var x0 := 0 if digit==0 else 768+256*(digit-1)
				var x1 := x0+(768 if digit==0 else 256)
				var y0 := row*1024
				var lo := Vector3.ONE
				var hi := Vector3.ZERO
				for y in range(y0+16,y0+1008,19):
					replicated = replicated and image.get_pixel(x0,y)==image.get_pixel(x0+16,y)
					replicated = replicated and image.get_pixel(x1-1,y)==image.get_pixel(x1-17,y)
					for x in range(x0+16,x1-16,11):
						var value := image.get_pixel(x,y)
						var channels := Vector3(value.r,value.g,value.b)
						lo = lo.min(channels)
						hi = hi.max(channels)
				for x in range(x0+16,x1-16,17):
					replicated = replicated and image.get_pixel(x,y0)==image.get_pixel(x,y0+16)
					replicated = replicated and image.get_pixel(x,y0+1023)==image.get_pixel(x,y0+1007)
				detailed = detailed and hi.x-lo.x>.09 and hi.y-lo.y>.105
				if tex==Maps.NORMAL_MAP:
					detailed = detailed and lo.z>.73 and lo.x<.47 and hi.x>.53
				if tex==Maps.MATERIAL_MAP and row==1 and digit>0:
					plates = plates and image.get_pixel(x0+128,y0+141).g<.45
					plates = plates and image.get_pixel(x0+128,141).g>.45
		check(replicated,label+" padded on all four sides of each chart")
		check(detailed,label+" nonuniform on all twelve charts")
		if tex==Maps.MATERIAL_MAP:
			check(plates,"five smoother nail plates, only on dorsal side")


func _material(mat: ShaderMaterial, label: String) -> void:
	check(mat.get_shader_parameter(&"hand_color91")==Maps.COLOR_MAP
			and mat.get_shader_parameter(&"hand_normal91")==Maps.NORMAL_MAP
			and mat.get_shader_parameter(&"hand_material91")==Maps.MATERIAL_MAP,
			label+" uses all shared hand maps")


func _mesh(body: Mesh, player: bool) -> void:
	var arrays := body.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var joints: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var seen := 0
	var distal := 0
	for k in uv.size():
		var id := maxi(0,roundi(joints[k].y))
		var cosine := joints[k].x if player else uv[k].y
		if absf(cosine)>.81:
			var side := 1 << (id+(6 if cosine>0. else 0))
			seen |= side
			if id>0:
				if player:
					var spans: Vector3 = HandRig.LENGTH[id-1]
					if uv[k].y>spans.x+spans.y+.58*spans.z:
						distal |= side
				elif joints[k].x>2.65:
					distal |= side
	var label := "player" if player else "cast"
	check(seen==4095,label+" palm, back and ten finger charts")
	check(distal==4030,label+" both sides of each fingertip")


func _rigs() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var rig := HandRig.new()
	rig.mount(holder)
	_material(rig.skin.material_override,"first person")
	var player_seed: float = rig.skin.material_override.get_shader_parameter(&"hand_seed91")
	_mesh(rig.skin.mesh,true)
	rig.pose(Vector4(.42,.27,.39,.61),.3,.15)
	rig.touch_axis(Vector3.ZERO,Vector3.UP,.022,.63)
	rig.tint_skin(Color("c39577"),.81,.06)
	var mat := rig.skin.material_override as ShaderMaterial
	_material(mat,"retinted hand")
	check(not is_equal_approx(mat.get_shader_parameter(&"hand_seed91"),player_seed),
			"distinct complexion changes print alignment")
	check(is_equal_approx(mat.get_shader_parameter(&"age"),.81)
			and mat.get_shader_parameter(&"contact88").w>.6,"age and contact survive retint")
	holder.free()
	for fine: bool in [true,false]:
		for mode in 5:
			holder = Node3D.new()
			add_child(holder)
			var hand := CastHand.new()
			var role := Portrait.Cast.NEIGHBOUR
			match mode:
				0:
					hand.point()
					role = Portrait.Cast.FATHER
				1:
					hand.bundle(-1.)
					role = Portrait.Cast.YOUTH
				2,3:
					hand.dishes(1.,mode==2)
					role = Portrait.Cast.LIZA if mode==2 else Portrait.Cast.EGOR
				4:
					hand.map_grip()
			hand.place(holder,Color(.36,.25,.19),fine)
			hand.spread(.59,.41)
			mat = hand.mesh.material_override
			_material(mat,"cast "+str(mode))
			check(is_equal_approx(mat.get_shader_parameter(&"hand_age91"),Portrait.AGE87[role])
					and is_equal_approx(mat.get_shader_parameter(&"hand_seed91"),float(role)),
					"cast age and pattern match the portrait")
			_mesh(hand.mesh.mesh,false)
			holder.free()


func _run() -> void:
	guard.begin("HandMaps91")
	_charts()
	_rigs()
	for frame in 4:
		await get_tree().process_frame
	guard.end("HandMaps91")
	guard.finish(passes,failures)
