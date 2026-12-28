extends Node3D
## Blocking in the frame of the old pip. The fruit meshes never change
## ownership. Both hands follow the same centre during the exchange.
const Response108 := preload("res://src/player/hand_rig.gd")
const Person := preload("res://src/rendering/orchard_friend.gd")
const Hand := preload("res://src/rendering/apple_hand.gd")
const TreeModel := preload("res://src/rendering/orchard_tree.gd")
const Quill := preload("res://src/rendering/float_gift.gd")
const Parcel := preload("res://src/rendering/courier_parcel.gd")
const Transfer := preload("res://src/rendering/transfer106.gd")
const TOUCH := 4.08
const OVERLAP := .82
enum Beat { BRANCH, FIRST, TURN, TOKEN, SECOND, PAIR, GIVE, SMILE, END }
const SPOT := Vector3(.58,.0,-3.015)
const EYE := Vector3(.58,1.63,-1.91)
const FIRST := Vector3(.622,1.429,-1.502)
const OTHER := Vector3(.504,1.44,-1.513)
const MINE := Vector3(.498,1.288,-2.324)
const YOURS := Vector3(.681,1.30,-2.33)
const REST := Vector3(.276,.851,.133)
const SHOW := Vector3(.083,1.239,.475)
const RECEIVE := Vector3(.089,1.148,.429)
const HEART := Vector3(.113,1.348,.282)
const UP := Vector3.UP
const R1 := .054
const R2 := .045
var friend := Person.new()
var palm := Hand.new()
var left := Hand.new()
var right := Hand.new()
var token: Node3D
var fruit: Node3D
var second: Node3D
var _root: Transform3D
var _other: Transform3D
var _bird := false
var _rest := Basis.IDENTITY
var quiet := false
var distance := 1.
var blur := .0
var _camera: Camera3D
var _bounce := OmniLight3D.new()
var _load106 := Vector4(1.,.0,.0,.0)
var _grips106 := Vector2(1.,.0)


func build(tree: TreeModel, camera: Camera3D, quality: int, gift: int, still: bool) -> void:
	quiet = still
	_camera = camera
	fruit = tree.fruit
	second = tree.second
	_root = fruit.transform
	_other = second.transform
	add_child(friend)
	friend.position = SPOT
	friend.build(quality)
	friend.add_child(palm)
	palm.build(true,true)
	add_child(left)
	left.build(true,false)
	add_child(right)
	right.build(false,false)
	_bird = gift==1
	if _bird:
		var parcel := Parcel.new()
		parcel._wood = parcel._shader(Parcel.WOOD)
		parcel._songbird()
		token = parcel.bird
		parcel.free()
		token.name = "Whistle"
		token.scale = Vector3.ONE*.83
		token.position = Vector3(.0,.043,-.078)
		token.rotation.y = -.45
	else:
		var model := Quill.new()
		var mesh := MeshInstance3D.new()
		mesh.mesh = model._quill()
		model.free()
		token = mesh
		token.name = "Float"
		token.position = Vector3(.0,.028,-.078)
		token.rotation = Vector3(-.14,.0,-1.51)
		token.scale = Vector3.ONE*.53
	palm.add_child(token)
	_rest = token.basis
	_bounce.position = Vector3(1.194,2.038,-2.19)
	_bounce.omni_range = 1.94
	_bounce.light_energy = .338
	_bounce.light_color = Color("fff0d6")
	_bounce.light_specular = .62
	add_child(_bounce)


func _visitor(beat: int, t: float, clock: float, mouth: float, look: Vector2) -> void:
	friend.visible = beat>=Beat.TURN
	if not friend.visible:
		return
	var display := 1. if beat==Beat.TOKEN else 1.-smoothstep(.0,.94,t) if beat==Beat.SECOND else .0
	if beat==Beat.TOKEN:
		display = Response108.lag108(t,.16,2.56,.0 if quiet else .031)
	var take := Response108.lag108(t,.1,2.16,.0 if quiet else .031) if beat==Beat.GIVE else float(beat>Beat.GIVE)
	var raise := Response108.lag108(t,.33,3.8,.0 if quiet else .031) if beat==Beat.SMILE else float(beat==Beat.END)
	var wrist := REST.lerp(SHOW,display).lerp(RECEIVE,take).lerp(HEART,raise)
	var lift := maxf(display,take)
	wrist.x += .093*sin(lift*PI)
	wrist.z += .137*sin(lift*PI)
	wrist += Vector3(.058,-.014,.067)*sin(raise*PI)
	if not quiet:
		wrist.y += .002*sin(clock*2.7)*lift
	var phase := smoothstep(2.16,3.4,t) if beat==Beat.TOKEN else .0
	var rot := Basis(UP,PI+.24+.16*display+look.x*phase)
	rot = rot*Basis(Vector3.RIGHT,lerpf(-1.414,.08,lift)+look.y*phase-.22*raise)
	rot = rot*Basis(Vector3.BACK,-.08*display+.18*raise)
	# Tip about the fruit, not the wrist. The other hand follows this
	# same centre until the last donor finger is clear.
	var yield_axes := Basis(Vector3.RIGHT,-_load106.w)
	var centre := rot*palm.center(R2)
	wrist += centre-yield_axes*centre-UP*_load106.z
	rot = yield_axes*rot
	palm.transform = Transform3D(rot,wrist)
	if beat>=Beat.GIVE:
		palm.grasp(R2,lerpf(.39,.025,lift)+.975*_grips106.y,.68*_grips106.y+.32*_load106.y)
	else:
		palm.grasp(R2,lerpf(.39,.025,lift))
	token.visible = beat<=Beat.TOKEN or (beat==Beat.SECOND and t<1.11)
	token.basis = Basis(UP,.7*look.x*phase)*_rest
	var smile := smoothstep(3.79,5.88,t)*.45 if beat==Beat.TURN else .45
	if beat==Beat.SMILE:
		smile += .55*smoothstep(.86,3.58,t)
	elif beat==Beat.END:
		smile = 1.
	friend.gaze = maxf(display,take*(1.-smoothstep(2.,3.55,t) if beat==Beat.SMILE else float(beat<Beat.END)))
	var fruit_at := palm.transform*palm.center(R2) if _grips106.y>0. else Vector3.INF
	friend.sample(clock,mouth,smile,wrist,quiet,true,fruit_at,rot,.12+.22*_load106.y)


func _hold(hand: Hand, apple: Node3D, at: Vector3, basis: Basis, bend: float,
		off: Vector3, elbow: Vector3, contact := -1.) -> void:
	var r := R1 if hand==left else R2
	apple.position = at
	hand.transform = Transform3D(basis,at-basis*hand.center(r)+off)
	hand.grasp(r,bend,contact)
	hand.aim(basis.inverse()*(elbow-hand.position))


func _pick(first: bool, t: float, origin: Transform3D, goal: Vector3) -> void:
	var sided := 1. if first else -1.
	var hand := left if first else right
	var apple := fruit if first else second
	var reach := Response108.lag108(t,.25,1.93,.0 if quiet else .031)
	var bend := smoothstep(1.67,2.35,t)
	var twist := smoothstep(2.13,2.75,t)
	var pick := smoothstep(2.63,4.84,t)
	var turn := Basis(UP,PI-sided*(.55+.21*twist))
	var pose := turn*Basis(Vector3.RIGHT,lerpf(.37,.105,pick))*Basis(Vector3.BACK,sided*(.49-.31*pick))
	var lift := sin(PI*twist)
	var at := origin.origin.lerp(goal,pick)
	at += Vector3(.009*sided,.013,-.012)*lift
	at += Vector3(.033*sided,-.027,-.022)*sin(PI*pick)
	apple.basis = Basis(UP,-.74*sided*twist)*Basis(Vector3.BACK,.29*sided*twist)*origin.basis
	var below := Vector3(.135*sided,-.492,-.275)*(1.-reach)
	_hold(hand,apple,at,pose,bend,below,Vector3(.58+.32*sided,1.175,-1.952))


func _share(beat: int, t: float) -> void:
	var joined := SPOT+palm.transform*palm.center(R2)
	var move := smoothstep(.75,TOUCH,t) if beat==Beat.GIVE else float(beat>Beat.GIVE)
	var away := Response108.lag108(t,TOUCH+OVERLAP,6.45,.0 if quiet else .031) if beat==Beat.GIVE else float(beat>Beat.GIVE)
	var offer := sin(PI*move)
	var at := YOURS.lerp(joined,move)+Vector3(.051,.093,.017)*offer
	var turn := smoothstep(.0,.74,move)
	var pose := Basis(UP,.57+.28*turn)*Basis(Vector3.RIGHT,-.01)*Basis(Vector3.BACK,.37+1.45*turn)
	var follow := Basis.IDENTITY
	if move>=1.:
		var receive := Basis(UP,PI+.24)*Basis(Vector3.RIGHT,.08)
		follow = palm.basis*receive.transposed()
	var leave := Vector3(.271*away,.048*sin(PI*away)-.285*away,.278*away)
	var elbow := Vector3(.938,1.023+.203*turn,-1.892)
	_hold(right,second,at,follow*pose,_grips106.x,leave,elbow,.68*_grips106.x+.32*_load106.x)
	right.visible = away<1.
	second.basis = follow*Basis(UP,.74-.64*move)*Basis(Vector3.BACK,-.29+.17*move)*_other.basis
	var present := Response108.lag108(t,.37,2.69,.0 if quiet else .031) if beat==Beat.END else .0
	var lower := smoothstep(.05,1.9,t) if beat==Beat.GIVE else float(beat>Beat.GIVE)
	var mine := MINE+Vector3(-.046,-.158,.02)*lower+Vector3(-.003,.323,.012)*present
	_hold(left,fruit,mine,Basis(UP,-.58)*Basis(Vector3.BACK,-.29),.91,Vector3.ZERO,Vector3(.268,1.016,-1.892))


func _lens(eye: Vector3, aim: Vector3, fov: float, focus: float, amount: float, look := Vector2.ZERO) -> void:
	var turn := Basis.looking_at(aim-eye,UP)*Basis(UP,-look.x)*Basis(Vector3.RIGHT,-look.y)
	_camera.global_transform = Transform3D(turn,to_global(eye))
	_camera.fov = fov
	_camera.reset_physics_interpolation()
	distance = focus
	blur = amount


func _shots(beat: int, t: float, look: Vector2) -> void:
	var face := SPOT+friend.eyes()-UP*.049
	var token_at := SPOT+palm.transform*token.position
	match beat:
		Beat.BRANCH:
			var u := .86 if quiet else smoothstep(.83,4.07,t)
			_lens(EYE+Vector3(-.055,-.05,-.327)*(1.-u),_root.origin,lerpf(38.,33.,u),1.12-.33*u,.121,look)
		Beat.FIRST:
			var listen := .0 if quiet else smoothstep(5.26,6.79,t)
			_lens(EYE,fruit.position+UP*.065*listen,33.,.79,.126,look)
		Beat.TURN:
			var turn := 1. if quiet else smoothstep(.19,2.52,t)
			var near := 1. if quiet else smoothstep(2.42,5.93,t)
			var gaze := Vector3(sin(PI*turn)+.103*(1.-turn),lerpf(-.34,.0,turn),cos(PI*turn))
			var aim := (EYE+gaze).lerp(face,smoothstep(.72,1.,turn))
			_lens(EYE,aim,lerpf(33.,41.,turn)-15.*near,1.27,.102,look)
		Beat.TOKEN:
			var up := 1. if quiet else smoothstep(.0,2.68,t)
			var end := SPOT+SHOW+Vector3(-.026,.028,.075)
			var aim := face.lerp(end,up).lerp(token_at-UP*.024,smoothstep(.66,1.,up))
			var eye := EYE.lerp(Vector3(.501,1.68,-2.051),up)
			_lens(eye,aim,26.-(8. if _bird else 3.2)*up,1.29-.61*up,.134)
		Beat.SECOND:
			if t<1.12:
				_lens(Vector3(.501,1.68,-2.051),SPOT+SHOW+Vector3(-.029,.012,.075),18. if _bird else 22.8,.69,.122)
			else:
				_lens(EYE,second.position,32.,.9,.13,look)
		Beat.PAIR:
			var near := 1. if quiet else smoothstep(.17,2.6,t)
			_lens(EYE,(MINE+YOURS)*.5,35.-5.*near,.68,.093,look)
		Beat.GIVE:
			var take := 1. if quiet else smoothstep(.06,3.8,t)
			var aim := ((MINE+YOURS)*.5).lerp(SPOT+RECEIVE+Vector3(-.018,.072,.077),take)
			_lens(EYE,aim,30.-4.*take,.93,.092)
		Beat.SMILE:
			var up := 1. if quiet else smoothstep(.39,3.88,t)
			var aim := (SPOT+RECEIVE+Vector3(-.018,.072,.077)).lerp(face,up)
			_lens(EYE,aim,26.+8.*sin(up*PI)-3.*up,1.18,.109,look)
		Beat.END:
			var ease := 1. if quiet else smoothstep(.0,3.03,t)
			var aim := face.lerp(Vector3(.566,1.47,-2.716),ease)
			_lens(EYE,aim,23.+24.*ease,1.37,.074,look)


func sample(beat: int, t: float, clock: float, mouth: float, look: Vector2) -> void:
	var seconds := t if beat==Beat.GIVE else (6. if beat>Beat.GIVE else .0)
	_load106 = Transfer.sample(seconds,TOUCH,OVERLAP,.16,quiet)
	_grips106 = Transfer.pressures((seconds-TOUCH)/OVERLAP)
	_visitor(beat,t,clock,mouth,look)
	left.visible = beat in [Beat.FIRST,Beat.PAIR,Beat.GIVE,Beat.SMILE,Beat.END]
	right.visible = beat>=Beat.PAIR or (beat==Beat.SECOND and t>=1.12)
	_bounce.visible = beat>=Beat.TURN and (beat!=Beat.SECOND or t<1.12)
	match beat:
		Beat.FIRST:
			_pick(true,t,_root,FIRST)
		Beat.TURN:
			var turn := smoothstep(.19,2.52,t)
			left.visible = turn<.5
			_hold(left,fruit,FIRST+Vector3(.12,-.57,.0)*smoothstep(.0,.48,turn),
					Basis(UP,PI-.76)*Basis(Vector3.RIGHT,.105)*Basis(Vector3.BACK,.18),
					1.,Vector3.ZERO,Vector3(.90,1.175,-1.952))
		Beat.SECOND:
			if t>=1.12:
				_pick(false,t-1.12,_other,OTHER)
		Beat.PAIR,Beat.GIVE,Beat.SMILE,Beat.END:
			_share(beat,t)
	# Both grips share the same apple. Re-evaluate the distance even
	# when the fruit rig caches an unchanged curl across camera cuts.
	Response108.pair109(right.hand,palm.hand,float(beat==Beat.GIVE and right.visible and palm.visible))
	_shots(beat,t,look)
