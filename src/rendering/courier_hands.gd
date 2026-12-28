extends Node3D
## Table space matches the room. A forefinger pulls on the wet cord. Cut
## from the opened cloth to the toy on a small upturned palm.
const Transfer := preload("res://src/rendering/transfer106.gd")
const Hand := preload("res://src/player/hand_rig.gd")
const HOME := Vector3(-.287,.001,-.102)
var _hand := Hand.new()
var _bird: Node3D
var _rest: Transform3D


func build(toy: Node3D) -> void:
	_bird = toy
	_rest = toy.transform
	_hand.mount(self)
	_hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_hand.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func sample(t: float, opened: float, holding: bool, whistle: float, still: bool, give := -1., target := Vector3.ZERO) -> void:
	visible = holding or (not still and opened>.0 and opened<.53)
	if not holding:
		_bird.transform = _rest
		if visible:
			_tug(opened)
		return
	var u := 0. if still else t
	var lift := 0. if still else whistle
	var wrist := _hand.wrist
	var drift := Vector3(.003*sin(u*1.74),.005*sin(u*2.26),.002*cos(u*2.81))
	var p := Vector3(-.066,.253,.326).lerp(Vector3(-.018,.334,.667),lift)+drift
	var part := 0.
	var support := Transfer.whistle(give,still)
	var pressure := Transfer.pressures((give-Transfer.WHISTLE_LAND)/Transfer.WHISTLE_SHARE).x
	if give>=0. and still:
		pressure = 0.
	if give>=0.:
		var reach := 1. if still else Hand.lag108(give,.0,Transfer.WHISTLE_LAND,.018)
		p = target+Vector3(.124,.034,.106)*(1.-reach)
		part = 1. if still else Hand.lag108(give,Transfer.WHISTLE_LAND+.70*Transfer.WHISTLE_SHARE,1.31,.018)
		visible = part<1.
	var relax := Vector4(.24,.22,.21,.18)*(1.-pressure)
	_hand.pose(Vector4(.39,.43,.47,.51)-relax,.17+.26*pressure,.32+.1*(1.-pressure))
	wrist.basis = Basis(Vector3.UP,1.16-.96*lift)*Basis(Vector3.RIGHT,.076)*Basis(Vector3.BACK,PI-.10+support.w)
	wrist.position = p-wrist.basis*Vector3(.003,-.039,-.064)
	if give>=0.:
		wrist.position += Vector3(.032,.0,-.026)+part*Vector3(.204,-.11,.061)
	_hand.aim_sleeve(wrist.position+Vector3(.238,-.17,.297))
	_hand.touch_oval(wrist.transform.affine_inverse()*p,Vector3(.028,.024,.044),pressure*(.42+.58*support.x))
	var turn := .71 if give>=0. else -.17-1.24*lift+.065*sin(.87*u)
	_bird.global_transform = Transform3D(Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,-.11)*Basis(Vector3.BACK,.09*lift+support.w),p)


func _tug(u: float) -> void:
	var reach := smoothstep(.0,.139,u)
	var grip := smoothstep(.074,.166,u)*(1.-smoothstep(.296,.386,u))
	var pull := smoothstep(.146,.331,u)
	var back := smoothstep(.31,.53,u)
	_hand.pose(Vector4(.28,.42,.56,.61)*grip,.65*grip,.14)
	var wrist := _hand.wrist
	wrist.basis = Basis(Vector3.UP,.84)*Basis(Vector3.RIGHT,-.55+.14*pull)
	var tip := wrist.get_bone_global_pose(3)*Vector3(0,0,-.017)
	var target := HOME+Vector3(.007+.158*pull,.117+.016*sin(PI*pull)-.026*pull,.014+.062*pull)
	target = target.lerp(Vector3(.242,.204,.522),1.-reach+back)
	target.y += .086*sin(reach*PI)+.061*sin(back*PI)
	wrist.position = target-wrist.basis*tip
	_hand.touch_axis(tip,wrist.basis.inverse()*Vector3.RIGHT,.0021,grip)
	_hand.aim_sleeve(wrist.position+Vector3(.232,.018,.38))
