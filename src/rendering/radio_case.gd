extends "res://src/rendering/hamlet.gd"
## Field receiver in the lid. Set coordinates run up the opened instrument
## panel (+Y) and out towards the operator (+Z). The latch travels with it.
const Rig := preload("res://src/rendering/radio_rig.gd")
const HINGE := Vector3(0,0.125,-0.188)
const CATCH := Vector3(0,-0.021,0.394)
const DIAL := Vector3(-0.078,0.012,0.050)
const SCALE := 0.79
const BAKELITE := 0.016


func fit(crate: Node3D) -> void:
	_place(crate,"Stores27",Vector3.ZERO,28,_number)
	_place(crate,"RadioLining",Vector3.ZERO,24,_lining)
	var cover := Node3D.new()
	cover.name = "Lid"
	cover.position = HINGE
	crate.add_child(cover)
	_place(cover,"RadioCover",Vector3.ZERO,33,_lid)
	cover.get_node("RadioCover").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var face := Node3D.new()
	face.name = "Set"
	face.position = Vector3(0,0,0.188)
	face.rotation.x = PI/2
	cover.add_child(face)
	_place(face,"FieldReceiver",Vector3.ZERO,29,_panel)
	_place(face,"ReceiverScale",Vector3.ZERO,17,_scale)
	var moving := Rig.new()
	moving.name = "Rig"
	face.add_child(moving)
	moving.build(crate,DIAL)
	_place(moving.wheel,"TuningDial",Vector3.ZERO,24,_knob.bind(Vector3.ZERO,0.068))
	_place(moving.needle,"Pointer",Vector3.ZERO,17,_pointer)
	_place(moving.indicator,"SignalMeter",Vector3.ZERO,17,_meter)
	moving.indicator.get_node("SignalMeter").material_override = moving._bulb
	_place(moving.band,"Headband",Vector3.ZERO,22,_band)
	for cup in moving.cups:
		_place(cup,"Earpiece",Vector3.ZERO,22,_cup)
	_place(moving.mast.get_parent(),"Swivel",Rig.SOCKET,22,_socket)
	for i in moving.tubes.size():
		_place(moving.tubes[i],"Antenna%d" % i,Vector3.ZERO,26,_sleeve.bind(i))
	lift(crate,0.0)


static func rig(crate: Node3D) -> Rig:
	return crate.get_node("Lid/Set/Rig") as Rig


static func lift(crate: Node3D, amount: float) -> void:
	var hinge := crate.get_node("Lid") as Node3D
	hinge.rotation.x = deg_to_rad(-87.0)*clampf(amount,0,1)
	# Hide the whole instrument and aerial while the lid is closed.
	hinge.get_node("Set").visible = amount>0.001
	crate.get_node("RadioLining").visible = amount>0.001


func _number() -> void:
	# Two cuts in a reusable paint stencil on the face visible from the yard.
	var p := Vector3(-0.174,0,0.187)
	for y: float in [-0.052,0,0.052]:
		_board(p+Vector3(-0.037,y,0),Vector3(0.055,0.014,0.002),0.83)
	for s: float in [-1,1]:
		_board(p+Vector3(-0.037+0.021*s,0.026*s,0),Vector3(0.014,0.033,0.002),0.83)
	_board(p+Vector3(0.042,0.052,0),Vector3(0.064,0.014,0.002),0.83)
	_board(p+Vector3(0.044,-0.008,0),Vector3(0.016,0.108,0.002),0.83,Basis(Vector3.BACK,-0.42))
	_board(p+Vector3(0.041,-0.004,0.0004),Vector3(0.044,0.010,0.002),0.83)


func _lid() -> void:
	for i in 3:
		_board(Vector3(0,0.011,0.188+(i-1)*0.118),Vector3(0.94,0.022,0.114),0.164-i*0.019)
	for s: float in [-1,1]:
		_board(Vector3(0.33*s,0.021,0.188),Vector3(0.041,0.003,0.379),IRON)
		_board(Vector3(0.33*s,0.004,0.0),Vector3(0.083,0.024,0.022),0.19)
		_board(Vector3(0.33*s,-0.015,0.014),Vector3(0.05,0.034,0.015),IRON)
	_board(Vector3(0,-0.056,0.381),Vector3(0.063,0.109,0.014),0.053)
	_board(CATCH,Vector3(0.086,0.024,0.021),0.28)


func _line(a: Vector3,b: Vector3,width: float,tone: float) -> void:
	var turn := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_board(a.lerp(b,0.5),Vector3(width,a.distance_to(b)+0.002,width),tone,turn)


func _lining() -> void:
	# Recess the spare cable and battery pack beneath the folded panel.
	_board(Vector3(0,-0.116,0),Vector3(0.921,0.02,0.341),0.038)
	for s: float in [-1,1]:
		# The phone side is recessed far enough for the folded earpieces.
		var top := 0.051 if s<0 else 0.019
		_board(Vector3(0.389*s,(top-0.108)*0.5,0),Vector3(0.139,top+0.108,0.314),0.073)
		_board(Vector3(0,-0.026,0.163*s),Vector3(0.91,0.172,0.018),0.049)
		_board(Vector3(0.389*s,top+0.005,0),Vector3(0.036,0.016,0.31),0.18)
	_board(Vector3(-0.158,-0.040,0),Vector3(0.271,0.132,0.268),0.105)
	for s: float in [-1,1]:
		_board(Vector3(-0.158+0.104*s,0.026,0),Vector3(0.026,0.008,0.255),0.058)
		_board(Vector3(-0.158+0.104*s,0.041,-0.09),Vector3(0.038,0.027,0.031),0.231)
	for j in 4:
		var radius := 0.086+0.009*j
		var point := Vector3(0.15,0.024,0)
		for i in 20:
			var a := TAU*i/20.0
			var b := TAU*(i+1)/20.0
			_line(point+radius*Vector3(cos(a),0,sin(a)),point+radius*Vector3(cos(b),0,sin(b)),0.009,BAKELITE)
	for s: float in [-1,1]:
		_board(Vector3(0.15,0.03,0.093*s),Vector3(0.03,0.019,0.062),0.154)


# A stepped bezel and a solid disc normal to the front of the receiver.
func _disc(c: Vector3,r: float,d: float,tone: float,n: int = 20) -> void:
	var end := c+Vector3.BACK*d
	for i in n:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/n)*r
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/n)*r
		_quad(c+a,end+a,end+b,c+b,tone*0.78)
		_triangle(end,end+b,end+a,tone)


func _panel() -> void:
	_board(Vector3(0,0,0.012),Vector3(0.881,0.302,0.025),0.055)
	_board(Vector3(0,0,0.025),Vector3(0.853,0.278,0.008),0.142)
	for side: float in [-1,1]:
		for x: float in [-0.412,-0.221,0.219,0.412]:
			_disc(Vector3(x,0.124*side,0.029),0.006,0.005,0.38,8)
		_board(Vector3(0.223*side,0,0.033),Vector3(0.006,0.257,0.009),0.059)
	# Slotted speaker and its guard.
	var centre := Vector3(-0.318,0.023,0.03)
	_disc(centre,0.083,0.009,IRON,30)
	_disc(centre+Vector3.BACK*0.009,0.076,0.002,BAKELITE,30)
	for i in 9:
		var y := (i-4)*0.015
		_board(centre+Vector3(0,y,0.015),Vector3(2*sqrt(0.075*0.075-y*y),0.008,0.01),0.221)
	for x: float in [-0.371,-0.314,-0.257]:
		_disc(Vector3(x,-0.086,0.029),0.018,0.007,0.31)
		_disc(Vector3(x,-0.086,0.036),0.011,0.017,IRON)
	# The luminous-looking dial is ivory, with no light source of its own.
	var instrument := Vector3(DIAL.x,DIAL.y,0.03)
	_disc(instrument,0.121,0.013,IRON,48)
	_disc(instrument+Vector3.BACK*0.013,0.111,0.008,0.32,48)
	_disc(instrument+Vector3.BACK*0.021,0.104,0.002,SCALE,48)
	for z in [0.102,0.172]:
		_knob(Vector3(z,-0.084,0.03),0.027)
	_board(Vector3(0.317,0.105,0.05),Vector3(0.021,0.04,0.052),0.216)
	_disc(Vector3(0.317,-0.124,0.029),0.014,0.009,0.285)
	_disc(Vector3(0.317,-0.124,0.038),0.009,0.021,CHAR)


func _knob(p: Vector3,r: float) -> void:
	_disc(p,r,0.006,0.48)
	_disc(p+Vector3.BACK*0.006,r*0.87,0.026,0.034)
	_disc(p+Vector3.BACK*0.032,r*0.68,0.007,BAKELITE)
	_board(p+Vector3(0.18*r,0.29*r,0.04),Vector3(0.12*r,0.68*r,0.003),0.74,Basis(Vector3.BACK,-0.55))


func _scale() -> void:
	var c := DIAL+Vector3.BACK*0.004
	for i in 45:
		var angle := lerpf(-2.28,2.28,i/44.0)
		var rot := Basis(Vector3.BACK,angle)
		var long_tick := i%4==0
		_board(c+rot.y*(0.082 if long_tick else 0.089),Vector3(0.003,0.025 if long_tick else 0.012,0.002),CHAR,rot)
		if long_tick:
			_board(c+rot.y*0.060,Vector3(0.006,0.006,0.002),CHAR,rot)
	_disc(c,0.015,0.008,IRON)
	_disc(c+Vector3.BACK*0.008,0.007,0.004,0.37)
	_board(c+Vector3(0,-0.051,0),Vector3(0.055,0.021,0.001),0.23)


func _pointer() -> void:
	var turn := Basis(Vector3.BACK,0.82)
	_board(Vector3.BACK*0.003+turn.y*0.037,Vector3(0.005,0.121,0.003),CHAR,turn)


func _meter() -> void:
	for i in 5:
		_board(Vector3((i-2)*0.009,0,0),Vector3(0.004,0.012,0.002),0.69)


func _band() -> void:
	var c := Vector3(0,0.07,0.006)
	for i in 22:
		var a := Vector3.RIGHT.rotated(Vector3.BACK,PI*i/22.0)
		var b := Vector3.RIGHT.rotated(Vector3.BACK,PI*(i+1)/22.0)
		for r: float in [0.079,0.087]:
			_line(c+a*r,c+b*r,0.006,IRON)
		if i>=5 and i<17:
			_line(c+a*0.084,c+b*0.084,0.018,0.024)
	for s: float in [-1,1]:
		_line(c+Vector3(0.084*s,0,0),Vector3(0.084*s,0,0),0.008,0.313)
		_board(Vector3(0.084*s,0.047,0.003),Vector3(0.012,0.018,0.014),0.156)


func _cup() -> void:
	_disc(Vector3(0,0,-0.025),0.044,0.028,BAKELITE)
	_disc(Vector3(0,0,0.003),0.042,0.009,0.225)
	_disc(Vector3(0,0,0.012),0.033,0.008,0.046)
	_disc(Vector3(0,0,0.020),0.012,0.005,0.157)


func _socket() -> void:
	_board(Vector3(0,-0.013,0),Vector3(0.067,0.019,0.056),IRON)
	for s: float in [-1,1]:
		_board(Vector3(0,0,0.019*s),Vector3(0.03,0.026,0.007),0.116)
	_disc(Vector3(0,0,-0.026),0.009,0.052,0.35)


func _sleeve(index: int) -> void:
	var r := 0.014-0.0014*index
	var h := Rig.STEM
	var lip := r+0.001
	_turn_profile(Vector3.ZERO,PackedVector2Array([
		Vector2(r,0),Vector2(r,h-0.018),Vector2(lip,h-0.017),Vector2(lip,h-0.006),
		Vector2(r,h-0.005),Vector2(r,h),Vector2(r-0.0014,h)
	]),PackedFloat32Array([0.72,1.3,0.16,1.3,0.69,0.46]),1.0,0.34 if index%2 else 0.21)
	if index==3:
		_turn_profile(Vector3.ZERO,PackedVector2Array([
			Vector2(0.012,h),Vector2(0.014,h+0.002),Vector2(0.014,h+0.01),Vector2(0.008,h+0.012)
		]),PackedFloat32Array([0.33,1.0,0.39]),1.0,0.14)
	if index==Rig.SECTIONS-1:
		_turn_profile(Vector3.ZERO,PackedVector2Array([
			Vector2(r,h),Vector2(r,h+0.018),Vector2(0.008,h+0.02),Vector2(0.009,h+0.03),
			Vector2(0.004,h+0.033),Vector2(0.001,h+0.034)
		]),PackedFloat32Array([0.75,0.3,0.97,1.4,0.5]),1.0,0.43)
