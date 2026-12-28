extends Node3D
## Verify the actual wrist and prop frames, including a reverse delivery.
const Transfer := preload("res://src/rendering/transfer106.gd")
const Post := preload("res://src/rendering/letter_messenger.gd")
const Visit := preload("res://src/rendering/orchard_visit.gd")
const Family := preload("res://src/rendering/lida_family.gd")
const Shop := preload("res://src/rendering/lida_repair.gd")
const Farewell := preload("res://src/scenes/epilogue/farewell.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const EPS := .00005
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _apple() -> void:
	var scene := Visit.new()
	var tree := Visit.TreeModel.new()
	var lens := Camera3D.new()
	add_child(scene)
	add_child(tree)
	add_child(lens)
	tree.build(0)
	scene.build(tree,lens,0,0,false)
	var locked := true
	var frame := Transform3D.IDENTITY
	for i in 11:
		var t := Visit.TOUCH+Visit.OVERLAP*i/10.
		scene.sample(Visit.Beat.GIVE,t,1.3,.0,Vector2.ZERO)
		var centre := tree.second.global_position
		for palm in [scene.palm,scene.right]:
			locked = locked and palm.to_global(palm.center(Visit.R2)).distance_to(centre)<EPS
		if i==5:
			check(minf(scene.palm.hand._shape.w,scene.right.hand._shape.w)>.8,"apple both grips precede release")
			frame = tree.second.global_transform
	check(locked,"apple stays centred in both hands for the full overlap")
	var in_palm := scene.palm.global_transform.affine_inverse()*tree.second.global_transform
	scene.sample(Visit.Beat.SMILE,3.8,4.7,.0,Vector2.ZERO)
	check(not scene.right.visible and scene.right.hand._shape.w==.0 and
			(scene.palm.global_transform*in_palm).is_equal_approx(tree.second.global_transform),
			"apple follows the raised palm without changing orientation in the grip")
	scene.sample(Visit.Beat.GIVE,Visit.TOUCH+Visit.OVERLAP*.5,1.3,.0,Vector2.ZERO)
	check(frame.is_equal_approx(tree.second.global_transform),"apple seek")
	scene.quiet = true
	scene.sample(Visit.Beat.GIVE,Visit.TOUCH+Visit.OVERLAP*.5,1.3,.0,Vector2.ZERO)
	var quiet := tree.second.global_transform
	scene.sample(Visit.Beat.GIVE,Visit.TOUCH+Visit.OVERLAP*.5,1.7,.0,Vector2.ZERO)
	check(quiet.is_equal_approx(tree.second.global_transform) and not frame.basis.is_equal_approx(quiet.basis),
			"apple reduced motion retains contacts without tilt or bob")
	scene.free()
	tree.free()
	lens.free()


func _letters() -> void:
	var post := Post.new()
	add_child(post)
	for reverse in [false,true]:
		var locked := true
		var both := false
		var sheet := Transform3D.IDENTITY
		for i in 11:
			var progress := i/10. if not reverse else 1.-i/10.
			var give := lerpf(Post.BOTH,Post.FREE,progress)
			post.sample(4.5,1.,give,.0,false,reverse)
			var inv := post.paper().affine_inverse()
			var runner := inv*post.actor._hands[0].global_position
			var reader := inv*post.hand.wrist.global_position
			locked = locked and runner.distance_to(Post.PALM)<EPS and reader.distance_to(Post.PINCH)<EPS
			if i==5:
				var grip := post.actor._fingers87[0]
				both = grip._bearing==Vector2.ONE and post.hand._shape.w>.999
				sheet = post.paper()
		check(locked and both,"two stationary edges on a single moving page, reply %s"%reverse)
		post.sample(4.5,1.,.51 if reverse else .68,.0,false,reverse)
		var bearing := post.actor._fingers87[0]._bearing
		var released := bearing==Vector2.ONE and post.hand._shape.w==.0 if reverse else (
				bearing==Vector2.ZERO and post.hand._shape.w==1.)
		check(released,"only the recipient retains the letter, reply %s"%reverse)
		post.sample(4.5,1.,(Post.BOTH+Post.FREE)*.5,.0,false,reverse)
		check(post.paper().is_equal_approx(sheet),"letter seek, reply %s"%reverse)
	post.free()


func _parcel() -> void:
	var courier := Post.Runner.new()
	add_child(courier)
	courier.build(0)
	var above := true
	for j in 17:
		courier.sample(4.,1.,.4+.02*j,.0,.3,false)
		for x in [-.094,.094]:
			for z in [-.066,.066]:
				var corner := courier.parcel()*Vector3(x,.0,z)
				above = above and corner.y>=Post.Runner.TABLE.y-EPS
	var seated := courier.parcel()
	var palm := courier._hands[0].transform
	courier.sample(4.,1.,.805,.0,.3,false)
	check(above and seated.origin.distance_to(Post.Runner.TABLE)<EPS and seated.is_equal_approx(courier.parcel()),
			"wet parcel clears tabletop and remains seated")
	check(courier._hands[0].transform.is_equal_approx(palm) and courier._fingers87[0]._bearing==Vector2.ZERO,
			"fingers free before parcel hand withdraws")
	courier.free()


func _touch_point(hand: Hand) -> Vector3:
	return hand.wrist.to_global(hand._space.inverse().origin*.001)


func _family() -> void:
	var pair := Family.new()
	add_child(pair)
	pair.build(0)
	var adult := pair._lida._hands[1]
	var child := pair._boy._hands[1]
	var correct := true
	var centre := Transform3D.IDENTITY
	for i in 11:
		var t := Shop.TOUCH+Shop.OVERLAP*i/10.
		var u := smoothstep(.56,6.41,t)
		var support := Shop.support106(u,false)
		var base := Shop.handover(u,support.z)
		pair.sample(t,base,u,.0,.0,.0,.0,false)
		var roll := Basis(Vector3.BACK,-support.w)
		var adult_at := base+roll*Family.Relative.OFFER
		var child_at := base+roll*Family.Relative.SUPPORT
		correct = correct and absf(Shop.elapsed106(u)-t)<EPS
		correct = correct and adult_at.distance_to(adult.wrist.global_position)<EPS
		correct = correct and child_at.distance_to(child.wrist.global_position)<EPS
		if i==5:
			centre = adult.wrist.global_transform
			var contact := base+roll*(Vector3.UP*.034)
			check(minf(child._shape.w,adult._shape.w)>.999 and _touch_point(adult).distance_to(contact)<EPS
					and _touch_point(child).distance_to(contact)<EPS,"two palm contacts on the tilted toy")
	check(correct,"toy anchors stay locked until Lida releases the base")
	pair.sample(6.41,Shop.handover(1.),1.,.0,.0,.0,.0,true)
	check(child._shape.w==1. and pair._boy._hands[0]._shape.w==1. and adult._shape.x==.0,
			"second hand of the child replaces Lida's hand")
	var midpoint := Shop.TOUCH+Shop.OVERLAP*.5
	var share := smoothstep(.56,6.41,midpoint)
	var motion := Shop.support106(share,false)
	pair.sample(midpoint,Shop.handover(share,motion.z),share,.0,.0,.0,.0,false)
	check(centre.is_equal_approx(adult.wrist.global_transform) and motion.z>.0 and Shop.support106(share,true).z==.0,
			"toy seek and reduced motion")
	pair.free()


func _float_gift() -> void:
	var scene := Farewell.new()
	var child := Farewell.Boy.Crew.Whistler.new()
	add_child(child)
	child.build(0)
	child.position = Vector3(-.51,.0,-4.875)
	child.rotation.y = .205
	child.pose(.0,.0,.0)
	scene.actor = Farewell.Boy.new()
	scene.actor.prepare(child)
	add_child(scene.pack)
	add_child(scene.gift)
	var locked := true
	var relative := Vector3.ZERO
	for i in 11:
		var t := Farewell.TOUCH+Farewell.OVERLAP*i/10.
		scene._give_float(t,false)
		var quill := scene.gift.quill.global_transform
		var wrist := quill.affine_inverse()*scene.gift.hand.wrist.global_position
		if i==0: relative=wrist
		locked = locked and wrist.distance_to(relative)<EPS
		for j in 2:
			var point := child._palms[j].to_global(Vector3(.0,.0,.043))
			var shaft := quill.origin+quill.basis.y.normalized()*((j*2-1)*.063)
			locked = locked and absf(point.distance_to(shaft)-.02209)<EPS
	check(locked and scene.gift.hand._shape.w<.001,"two mitten contacts and a stationary releasing hand")
	scene._give_float(2.4,false)
	check(not scene.gift.arm.visible and scene.gift.quill.visible,"float remains with the child")
	scene._give_float(Farewell.TOUCH,false)
	check(scene.gift.arm.visible and scene.gift.hand._shape.w>.999,"float rewind")
	scene.gift.free()
	scene.pack.free()
	child.free()


func _run() -> void:
	guard.begin("Exchange106")
	_apple()
	_letters()
	_parcel()
	_family()
	_float_gift()
	guard.end("Exchange106")
	guard.finish(passed,failed)
