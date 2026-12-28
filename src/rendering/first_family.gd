extends Node3D
## The feet stay planted. Hip movement, hand contacts and eye lines all use
## the same instant, including when a still photo freezes the animation.
const PERCH := Vector3(0,1.14,0)
const CARRIED := Vector3(.012,1.154,-.157)
var _lida := Standing.new()
var _boy := Standing.new()
var _base := CARRIED
var _lens := Vector3.ZERO


func build(quality: int) -> void:
	_lida.name = "Lida"
	_boy.name = "Grandson"
	add_child(_lida)
	add_child(_boy)
	_lida.position = Vector3(-.477,0,-.52)
	_boy.position = Vector3(.211,0,-.505)
	_lida.dress(quality,true)
	_boy.dress(quality,false)
	sample(0,0,0,0,0,0,true)


func toy_position() -> Vector3:
	return to_global(_base)


func lida_eyes() -> Vector3:
	return _lida.eyes()


func boy_eyes() -> Vector3:
	return _boy.eyes()


func photographer(active: bool, lens := Vector3(0,1.35,1.1)) -> void:
	_boy.visible = not active
	_lens = lens


func sample(t: float, put: float, lida: float, boy: float, look: float, smile: float, still: bool) -> void:
	if still:
		t = 0.
	var move := smoothstep(.1,.65,put)
	var weight := smoothstep(.075,.52,put)*(1.-smoothstep(.72,1.,put))
	var exchange := clampf(look,0.,1.)
	var level := clampf(smile,0.,1.)
	# Lift before reaching the bark, then lower the base squarely.
	_base = CARRIED.lerp(PERCH,move)
	_base.y += .077*4.*move*(1.-move)
	if not _boy.visible:
		_lida.stand(t,0.,0.,lida,still)
		_lida.drape(t,still)
		_lida.attend(t,_lens,_lens,0.,level,lida)
		_lida.rest()
		return
	# While the boy is reaching, he can look round but his shoulders must
	# remain square to the bough so his far wrist can still reach the toy.
	_boy.stand(t,weight,exchange*(1.-weight),boy,still)
	_base.y += .9*(_boy._body.position.y-_boy._waist)*(1.-move)
	_boy.drape(t,still)
	_lida.stand(t,weight,exchange,lida,still)
	_lida.drape(t,still)
	var gaze := toy_position()+Vector3.UP*.096
	_lida.attend(t,gaze,_boy.reference(),exchange,level,lida)
	_boy.attend(t,gaze,_lida.reference(),exchange,level,boy)
	_boy.set_down(_boy.to_local(toy_position()),put)
	_lida.steady(_lida.global_transform.affine_inverse()*_boy._body.global_transform)


class Standing extends "res://src/rendering/lida_family.gd".Relative:
	const REST := Vector4(.17,.206,.245,.288)
	# The short little finger rests against the rim. Only the longer
	# fingers curl all the way around the front of the wooden cylinder.
	const GRIP := Vector4(.355,.334,.273,.126)
	const SOLE := Color(.028,.017,.014,.45)
	const STOCKING := Color(.298,.188,.126,.42)

	func dress(quality: int, adult: bool) -> void:
		prepare(quality,adult,false)
		_waist = .932 if adult else .829
		_begin()
		if adult:
			_skirt()
		else:
			_trousers()
		for s: float in [-1,1]:
			var foot := Vector3(s*(.096 if adult else .085),0.,s*(.035 if adult else -.036))
			_shoe(foot,s)
		_end(self)
		_skirt85 = get_child(-1) as MeshInstance3D

	func _skirt() -> void:
		_form([[.346,.222,.154,.012],[.356,.221,.153,.011],[.483,.207,.15,.01],
				[.69,.195,.141,.008],[.79,.188,.139,.002],[.855,.18,.132,.0],
				[.919,.162,.113,.0],[.953,.123,.082,.0]],SKIRT85,1.17,64)
		_form([[.363,.223,.155,.012],[.368,.223,.155,.012]],TRIM,.62,64)
		for s: float in [-1,1]:
			var heel := Vector3(s*.096,0,s*.035)
			_form([[.045,.032,.037,0],[.098,.032,.036,-.006],[.163,.03,.037,-.007],
					[.279,.044,.054,-.017],[.384,.053,.058,-.011],[.494,.045,.053,.006]],
					STOCKING,.06,26,heel)

	func _trousers() -> void:
		_form([[.692,.094,.069,0],[.74,.117,.088,.0],[.796,.118,.089,.0],
				[.837,.11,.08,.008],[.857,.086,.07,.008]],TROUSER,.77,44)
		for s: float in [-1,1]:
			var ankle := Vector3(s*.085,0,-s*.036)
			_form([[.047,.029,.03,.0],[.098,.029,.032,.0],[.162,.033,.036,-.006],
					[.189,.033,.037,-.006]],MILK,.21,24,ankle)
			var line := Vector3(s*.059,.77,0)-ankle
			var axes := Basis(Quaternion(Vector3.UP,line.normalized()))
			_form([[.112,.043,.05,0],[.139,.048,.053,.0],[.16,.045,.047,.0],
					[.21,.04,.048,.0],[.336,.047,.058,.0],[.388,.05,.058,.02],
					[.405,.047,.055,.022],[.424,.051,.056,.018],[.484,.053,.061,.012],
					[.623,.061,.069,.0],[.739,.065,.076,.0]],TROUSER,.89,32,ankle,axes)
			_form([[.111,.048,.053,.0],[.143,.05,.056,.0],[.144,.046,.048,.0]],TRIM,.28,32,ankle,axes)

	func _shoe(at: Vector3, s: float) -> void:
		var axes := Basis(Vector3.UP,s*.147+(.237 if _adult else -.124))
		if not _adult:
			axes = axes.scaled(Vector3.ONE*.816)
		_form([[.0,.049,.12,.064],[.016,.052,.125,.065],[.019,.051,.122,.064]],SOLE,.0,32,at,axes)
		_form([[.017,.05,.122,.064],[.047,.052,.118,.062],[.057,.05,.112,.058],
				[.064,.045,.085,.033],[.078,.044,.061,.013],[.088,.042,.054,.008],
				[.09,.035,.043,.005]],BOOT_LEATHER,.0,32,at,axes)
		for i in 3:
			var start := Vector3(-.026,.082-.005*i,.048+.014*i)
			var end := start+Vector3(.052,0,.012)
			_curved(at+axes*start,at+axes*end,Vector3.UP*.008,.0024,LINEN,.0024,4)

	func stand(t: float, weight: float, exchange: float, speech := .0, still := false) -> void:
		var breath := Costume.Body.Air.breathe(_body,t,1.22 if _adult else .534,.26+.21*weight,
				speech,not _adult,still,Costume.Body.Air.ADULT if _adult else Costume.Body.Air.CHILD)
		var turn := .31+.16*exchange
		var lean := .085+.085*exchange
		var roll := -.033-.034*exchange
		_body.position = Vector3(.012+.013*weight,_waist+.002*breath,.019)
		if not _adult:
			_body.position = Vector3(-.019*weight,_waist+.002*breath,.019*weight)
			turn = -.19-.294*exchange
			lean = .112+.141*weight-.089*exchange
			roll = .021+.184*weight+.063*exchange
		_body.basis = Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,lean+.008*breath)*Basis(Vector3.BACK,roll)
		_head.position = _body.transform*Vector3(0,.58 if _adult else .437,.043)

	func _at_side(s: float) -> Basis:
		return _body.basis*Basis(Vector3.RIGHT,1.327)*Basis(Vector3.BACK,s*1.497)*UPWARD

	func _free_hand() -> void:
		_reach(0,_body.transform*Vector3(-.238,-.151,.095),_at_side(-1.),REST,.21,.157)

	func rest() -> void:
		_free_hand()
		_reach(1,_body.transform*Vector3(.234,-.15,.126),_at_side(1.),REST,.224,.128)

	func steady(child: Transform3D) -> void:
		_free_hand()
		# Follow the child's shoulder as he leans towards the branch.
		var rest := child*Vector3(-.214,.333,-.05)
		var hand := child.basis*Basis(Vector3.UP,PI+.745)*Basis(Vector3.RIGHT,-.042)
		_reach(1,rest,hand,Vector4(.275,.244,.212,.204),.234,.163)

	func set_down(toy: Vector3, put: float) -> void:
		for i in 2:
			var s := -1. if i==0 else 1.
			# Fingers open to the sides before the arms withdraw, staggered by
			# a few frames. Neither palm passes underneath the wooden base.
			var delay := i*.019
			var release := smoothstep(.65+delay,.763+delay,put)
			var retreat := smoothstep(.707+delay,.98+delay,put)
			var hold := toy+Vector3(s*(.055+.064*release),.036+.021*release,-.062-.111*release)
			var rest := _body.transform*Vector3(s*.179,-.099,.059)
			var wrist := hold.lerp(rest,retreat)
			var cradle := Basis(Vector3.RIGHT,.164)*Basis(Vector3.BACK,s*1.467)*UPWARD
			var hand := cradle.slerp(_at_side(s),retreat)
			var curl := GRIP.lerp(Vector4(.046,.065,.094,.129),release).lerp(REST,retreat)
			_reach(i,wrist,hand,curl,.321-.16*release+.056*retreat,.131,toy,.41*(1.-release))
