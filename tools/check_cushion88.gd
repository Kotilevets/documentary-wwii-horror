extends Node3D
## Check the generated arrays, not just authored anchors. Scene clocks can
## move backwards, so a release must not leave a stale shadow on the prop.
const Hand := preload("res://src/rendering/cast_hand87.gd")
const Runner := preload("res://src/rendering/courier_actor.gd")
const Angler := preload("res://src/rendering/fishing_father.gd")
const Commander := preload("res://src/rendering/dugout_commander.gd")
const Meal := preload("res://src/rendering/morning_commander.gd")
const Post := preload("res://src/rendering/letter_messenger.gd")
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


func _test(hand: Hand, tag: String, fine: bool, pads: int) -> void:
	var holder := Node3D.new()
	add_child(holder)
	hand.place(holder,Color(.42,.28,.19),fine)
	var arrays := hand.mesh.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var param: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var deformations: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
	var touch := PackedInt32Array([0,0,0,0,0])
	var near := PackedFloat32Array([10.,10.,10.,10.,10.])
	var disp := .0
	var bulge := .0
	var shadow := .0
	var exposed := .0
	var nail := .0
	var index := -1
	var correct := deformations.size()==positions.size()*8 and colors.size()==positions.size()
	check(correct,tag+" has signed half-float compression offsets")
	if not correct:
		holder.free()
		return
	for i in positions.size():
		if param[i].y<0.:
			continue
		if param[i-1].y<0. or param[i-1].x-param[i].x>2.:
			index += 1
		var b := i*8
		if param[i].x>.45:
			shadow = maxf(shadow,deformations.decode_half(b+6))
			exposed = maxf(exposed,1.-deformations.decode_half(b+6))
		var v := Vector3(deformations.decode_half(b),deformations.decode_half(b+2),deformations.decode_half(b+4))
		if param[i].x>2.45 and param[i].x<3.10 and uv[i].y>.85:
			nail = maxf(nail,v.length())
		if colors[i].g>.16:
			near[index] = minf(near[index],absf(hand._pads[index].distance(positions[i]))*1000.)
			if v.length()>.08:
				touch[index] += 1
		disp = maxf(disp,v.length())
		bulge = maxf(bulge,colors[i].b)
	print(tag," loaded ",touch," gap mm ",near," max mm ",disp)
	check(nail<.001 and disp<=2.72 and index==4,tag+" hard nails and bounded soft pads")
	check(shadow>.7 and exposed>.99,tag+" interdigit shadows leave open surfaces lit")
	if pads==0:
		check(is_zero_approx(disp) and hand._decals.is_empty(),tag+" no false contact in air")
	else:
		check(touch.size()-touch.count(0)==pads and bulge>.07,tag+" pressure and rim redistribution")
		var contact := true
		for i in 5:
			if hand._pads[i].weight>0.:
				contact = contact and near[i]<.36
		check(contact,tag+" loaded surface within 0.36 mm of support proxy")
		if fine and RenderingServer.get_current_rendering_method()!="gl_compatibility":
			var count := 0
			for i in hand._decals.size():
				var mark := hand._decals[i]
				if mark and mark.visible and mark.albedo_mix>.1:
					count += 1
					correct = correct and mark.basis.is_conformal() and mark.basis.y.dot(hand._pads[i].normal)>.99
			check(count==pads and correct,tag+" projected contact tracks each pad")
		hand.spread(.0,1.)
		check(hand._bearing==Vector2(1.,.0),tag+" thumb releases independently")
		hand.spread(1.)
		var clear := hand._bearing==Vector2.ZERO
		for mark in hand._decals:
			if mark and mark.visible:
				clear = false
		check(clear,tag+" no stale mark")
		hand.spread(.0)
		var uniforms: Vector4 = hand.mesh.material_override.get_shader_parameter("pressure88")
		check(uniforms==Vector4(1.,1.,.0,.0),tag+" deterministic pressure after rewind")
	holder.free()


func _rigs() -> void:
	var c := Runner.new()
	add_child(c)
	c.build(2)
	c.sample(4.,1.,.4,.0,.3,false)
	var grip := c._fingers87[0]
	check(grip._bearing==Vector2.ONE,"courier supports parcel")
	c.sample(4.,1.,.81,.0,.3,false)
	check(grip._bearing==Vector2.ZERO,"courier releases parcel")
	c.sample(4.,1.,.4,.0,.3,false)
	check(grip._bearing==Vector2.ONE,"parcel seek")
	c.free()
	var note := Post.new()
	add_child(note)
	note.sample(4.5,1.,.51,.0,false)
	var pinch := note.actor._fingers87[0]
	check(pinch._bearing==Vector2.ONE,"letter pinch")
	note.sample(4.5,1.,.68,.0,false)
	check(pinch._bearing==Vector2.ZERO,"letter offer")
	note.free()
	var father := Angler.new()
	add_child(father)
	father.build(0)
	father.sample(2.,0.,.42,.0,.53,false)
	check(father._rod87._bearing.x>.76,"rod keeps contact while pointing")
	father.free()
	var reader := Commander.new()
	add_child(reader)
	reader.pose(5.3,.0,false)
	check(reader._reader87._bearing==Vector2.ONE,"holds map")
	reader.pose(10.73,.0,false)
	check(reader._writer87._bearing==Vector2.ONE and reader._reader87._bearing==Vector2.ZERO,"hand lifts from map to write")
	reader.free()
	var meal := Meal.new()
	add_child(meal)
	meal.sample(4.,1.,.0,.0,.0,false,.5)
	check(meal._reader87._bearing==Vector2.ZERO,"hand over bread")
	meal.sample(4.,1.,.0,.0,.0,false,1.)
	check(meal._reader87._bearing==Vector2.ONE,"fingers settle on bread")
	meal.free()


func _run() -> void:
	guard.begin("Cushion88")
	for pose in [["bundle",[1.]],["bundle",[-1.]],["dishes",[1.,false]],["dishes",[-1.,true]],
			["pole",[]],["handset",[]],["write",[]],["map_grip",[]],["breakfast",[1.]],
			["page",[]],["open",[-1.]],["point",[]]]:
		var h := Hand.new()
		h.callv(pose[0],pose[1])
		var n := 0 if pose[0] in ["open","point"] else (3 if pose[0]=="write" else 5)
		_test(h,str(pose[0]),true,n)
	var coarse := Hand.new()
	coarse.pole()
	_test(coarse,"coarse rod",false,5)
	_rigs()
	for i in 8:
		await get_tree().process_frame
	guard.end("Cushion88")
	guard.finish(passes,failures)
