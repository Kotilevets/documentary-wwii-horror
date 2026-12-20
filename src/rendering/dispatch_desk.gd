extends Node3D
## A writing slide under the investigator's desk. The carry case now has
## a lifted flap and cut ties. Its two pieces of wax rest on the docket.
const Bag := preload("res://src/rendering/dispatch_bag.gd")
const SLIDE := 0.722
const HANDLE := Vector3(-0.206,SLIDE+0.387,-0.191)
const FLAP := Vector3(0,-0.092,0.053)
const LIFT := -0.297
const RECEIPT := Vector3(-0.444,0.773,-0.19)
const MANIFEST := Vector3(-0.430,0.820,0.133)
var valise := Node3D.new()
var slip := Node3D.new()
var docket := Node3D.new()


func _ready() -> void:
	var maker := Maker.new()
	maker._place(self,"InterviewSlide",Vector3.ZERO,10,maker.drawer)
	_mount(valise,"Unsealed",HANDLE,-1.472,0)
	maker._place(valise,"InterviewValise",Vector3.ZERO,10,maker.open_case)
	var label := Node3D.new()
	valise.add_child(label)
	label.position = FLAP
	label.rotation.x = LIFT
	_type(label,"KURIER",Vector3(0,-0.052,0.012),0.018)
	_type(label,"7",Vector3(0,-0.089,0.012),0.038)
	_mount(slip,"Receipt",RECEIPT,-PI/2,-1.236)
	maker._place(slip,"InterviewReceipt",Vector3.ZERO,10,maker.receipt)
	_type(slip,"EINGANG",Vector3(-0.101,0.041,0.002),0.016)
	_type(slip,"Nr. 27",Vector3(-0.101,0.008,0.002),0.022)
	_mount(docket,"Waybill",MANIFEST,-PI/2,-1.037)
	maker._place(docket,"InterviewWaybill",Vector3.ZERO,10,maker.waybill)
	_type(docket,"FAHRBEFEHL 27",Vector3(0,0.104,0.002),0.016)
	_type(docket,"WAGEN  7",Vector3(0,0.057,0.002),0.025)
	_type(docket,"NORDTOR",Vector3(0,0.019,0.002),0.021)
	_type(docket,"27",Vector3(-0.060,-0.047,0.002),0.016)
	_type(docket,"SÄGEWERK",Vector3(0,-0.102,0.002),0.021)
	for mesh in [get_node("InterviewSlide"),valise.get_node("InterviewValise"),
			slip.get_node("InterviewReceipt"),docket.get_node("InterviewWaybill")]:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func focus() -> Vector3:
	return valise.to_global(Vector3(0,-0.205,0.091))


func wax() -> Vector3:
	return slip.to_global(Vector3(0.047,-0.006,0.008))


## Anchor at the bottom of the diagram. A look at the centre of the sheet
## also counts without letting the cone reach the typewriter behind it.
func order_focus() -> Vector3:
	return docket.to_global(Vector3(-0.035,-0.079,0.005))


func _mount(part: Node3D, label: String, at: Vector3, yaw: float, lean: float) -> void:
	part.name = label
	part.transform = Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,lean),at)
	add_child(part)


func _type(root: Node3D, words: String, at: Vector3, height: float) -> void:
	var text := TextMesh.new()
	text.text = words
	text.font_size = 56
	text.pixel_size = height/41.0
	text.depth = 0.00032
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.016,0.013,0.011)
	var letters := MeshInstance3D.new()
	letters.mesh = text
	letters.material_override = ink
	letters.position = at
	letters.visibility_range_end = 10
	letters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(letters)


class Maker extends Bag.Leather:
	func drawer() -> void:
		_board(Vector3(-0.324,SLIDE-0.017,-0.062),Vector3(0.602,0.034,0.87),0.086)
		_board(Vector3(-0.62,SLIDE-0.019,-0.062),Vector3(0.022,0.041,0.876),0.149)
		_board(Vector3(-0.628,SLIDE-0.023,-0.062),Vector3(0.012,0.01,0.878),0.049)
		# Tongues run under the existing desk top. Two brass pulls.
		for s: float in [-1,1]:
			var z := -0.062+s*0.368
			_board(Vector3(0.125,SLIDE-0.022,z),Vector3(0.589,0.068,0.053),0.046)
			_board(Vector3(-0.112,SLIDE-0.025,z),Vector3(0.19,0.024,0.058),0.184)
			var p := Vector3(-0.632,SLIDE-0.018,-0.062+s*0.274)
			_board(p,Vector3(0.005,0.036,0.091),0.22)
			_line(p+Vector3(-0.026,0,-0.028),p+Vector3(-0.026,0,0.028),0.009,0.405)
			for k: float in [-1,1]:
				var pin := p+Vector3(0,0,0.028*k)
				_line(pin,pin+Vector3.LEFT*0.026,0.008,0.324)
		# Two resting heights for the opened leaves on the ledgers.
		_board(Vector3(-0.379,0.751,-0.19),Vector3(0.057,0.058,0.291),0.093)
		var book := Vector3(-0.321,0.786,0.133)
		_board(book,Vector3(0.089,0.115,0.237),0.37)
		for y: float in [-0.061,0.061]:
			_board(book+Vector3.UP*y,Vector3(0.094,0.006,0.251),0.055)
		_board(book+Vector3.LEFT*0.043,Vector3(0.009,0.128,0.246),0.068)


	func open_case() -> void:
		_board(Vector3(0,-0.249,0),Vector3(0.402,0.25,0.089),0.043)
		_board(Vector3(0,-0.237,-0.046),Vector3(0.424,0.288,0.013),0.064)
		_board(Vector3(0,-0.27,0.046),Vector3(0.424,0.222,0.012),0.078)
		_board(Vector3(0,-0.096,0),Vector3(0.422,0.014,0.111),0.099)
		for i in 4:
			_board(Vector3(0,-0.216,0.060+0.003*i),Vector3(0.368,0.082,0.0026),0.42+0.064*i,
					Basis(Vector3.RIGHT,0.08))
		for s: float in [-1,1]:
			var x := 0.143*s
			_board(Vector3(s*0.206,-0.242,0),Vector3(0.009,0.255,0.019),0.094)
			_board(Vector3(s*0.206,-0.159,0.026),Vector3(0.018,0.12,0.121),0.061)
			_board(Vector3(x,-0.24,-0.055),Vector3(0.035,0.285,0.009),0.028)
			_board(Vector3(s*0.191,-0.36,0.055),Vector3(0.046,0.046,0.008),0.17)
			_board(Vector3(x,-0.383,0),Vector3(0.036,0.008,0.121),0.036)
			_board(Vector3(x,-0.319,0.059),Vector3(0.035,0.127,0.009),0.029)
			for k: float in [-1,1]:
				_board(Vector3(x+0.013*k,-0.319,0.064),Vector3(0.002,0.127,0.002),0.248)
				_board(Vector3(x+0.019*k,-0.27,0.068),Vector3(0.004,0.034,0.005),0.549)
				_board(Vector3(x,-0.27+0.015*k,0.068),Vector3(0.04,0.004,0.005),0.549)
			_line(Vector3(x,-0.284,0.068),Vector3(x+0.008,-0.254,0.08),0.003,0.47)
			for y: float in [-0.307,-0.338]:
				_coin(Vector3(x,y,0.064),0.003,0.43)
			var ring := Vector3(s*0.135,-0.085,0)
			_board(ring,Vector3(0.048,0.017,0.041),0.43)
			_line(ring,Vector3(s*0.135,-0.027,0),0.019,0.14)
			_line(Vector3(s*0.135,-0.027,0),Vector3(s*0.107,0,0),0.022,0.096)
			var eye := Vector3(0.09*s,-0.34,0.055)
			_coin(eye,0.008,0.47)
			_cord(eye+Vector3.BACK*0.005,Vector3(0.043*s,-0.365,0.064),0.011)
		_board(Vector3.ZERO,Vector3(0.23,0.024,0.024),0.054)
		var r := Basis(Vector3.RIGHT,LIFT)
		_board(FLAP+r*Vector3(0,-0.074,0),Vector3(0.428,0.148,0.01),0.123,r)
		_board(FLAP+r*Vector3(0,-0.147,0.003),Vector3(0.426,0.008,0.007),0.196,r)
		for i in 36:
			_board(FLAP+r*Vector3((i-17.5)*0.0113,-0.138,0.0055),Vector3(0.006,0.0016,0.0018),0.48,r)
		_board(FLAP+r*Vector3(0,-0.071,0.007),Vector3(0.119,0.089,0.005),0.38,r)
		_board(FLAP+r*Vector3(0,-0.071,0.01),Vector3(0.106,0.079,0.002),0.83,r)
		for s: float in [-1,1]:
			var x := 0.143*s
			_board(FLAP+r*Vector3(x,-0.091,0.009),Vector3(0.034,0.179,0.008),0.035,r)
			for k: float in [-1,1]:
				_board(FLAP+r*Vector3(x+0.013*k,-0.091,0.014),Vector3(0.002,0.173,0.002),0.22,r)
			for j in 3:
				_coin(FLAP+r*Vector3(x,-0.129-0.019*j,0.014),0.003,0.013)
			var eye := FLAP+r*Vector3(0.09*s,-0.07,0.006)
			_coin(eye,0.008,0.53)
			_cord(eye+Vector3.BACK*0.006,Vector3(s*0.060,-0.249-0.012*s,0.11),0.009)


	func _cord(a: Vector3, b: Vector3, droop: float) -> void:
		var p := a
		for i in 12:
			var u := float(i+1)/12
			var q := a.lerp(b,u)+Vector3(0.002*sin(6*u),-droop*sin(PI*u),0.004*sin(PI*u))
			_line(p,q,0.0046,0.65+0.09*(i%2))
			p = q
		for s: float in [-1,1]:
			_line(p,p+Vector3(s*0.004,-0.008,0.003*s),0.0016,0.76)


	func receipt() -> void:
		_board(Vector3(0,0,-0.009),Vector3(0.376,0.213,0.015),0.047)
		_board(Vector3(0,0,-0.001),Vector3(0.362,0.201,0.002),0.496)
		_board(Vector3(-0.089,0,0.0003),Vector3(0.171,0.192,0.0005),0.697)
		for y: float in [-0.078,0.079]:
			_board(Vector3(-0.09,y,0.0008),Vector3(0.133,0.0017,0.0004),0.079)
		for i in 4:
			_board(Vector3(-0.098,-0.024-i*0.011,0.0008),Vector3(0.117,0.0014,0.0004),0.186)
		# Detached end of the string and a pair of jagged halves. Keep the
		# split stroke of the embossed seven legible on both pieces.
		for s: float in [-1,1]:
			var p := Vector3(0.047+s*0.0036,-0.006+0.001*s,0.0006)
			var r := Basis(Vector3.BACK,-0.052*s)
			_half_seal(p,r,s)
			var end := p+Vector3(s*0.076,-0.054*s,0.002)
			_cord(p+r*Vector3(0.025*s,-0.01*s,0.002),end,0.014)
		for i in 4:
			_coin(Vector3(0.074+0.009*i,0.022+sin(i*2.7)*0.008,0.0009),0.001+0.001*(i%3),0.139)


	func _half_seal(p: Vector3, r: Basis, s: float) -> void:
		for i in 20:
			var a := PI*i/20.0
			var b := PI*(i+1)/20.0
			var e := p+r*Vector3(0.032*s*sin(a),0.032*cos(a),0)
			var f := p+r*Vector3(0.032*s*sin(b),0.032*cos(b),0)
			var left := p+r*Vector3(0.003*sin(5*a),0.032*cos(a),0)
			var right := p+r*Vector3(0.003*sin(5*b),0.032*cos(b),0)
			var h := Vector3.BACK*0.008
			_quad(e,f,f+h,e+h,0.071)
			_quad(left,right,right+h,left+h,0.174)
			_quad(left+h,right+h,f+h,e+h,0.095)
			var c := p.lerp(e,0.837)
			var d := p.lerp(f,0.837)
			_line(c+h,d+h,0.0023,0.41 if i%2 else 0.26)
		_line(p+r*Vector3(0.001*s,0.011,0.009),p+r*Vector3(0.009*s,0.011,0.009),0.003,0.79)
		var upper := Vector3(0.009,0.011,0.009) if s>0 else Vector3(-0.003,-0.004,0.009)
		var lower := Vector3(0.001,0.001,0.009) if s>0 else Vector3(-0.009,-0.012,0.009)
		_line(p+r*upper,p+r*lower,0.0038,0.77)


	func waybill() -> void:
		_board(Vector3(0,0,-0.01),Vector3(0.246,0.324,0.017),0.078)
		_board(Vector3(0.009,0.002,-0.002),Vector3(0.223,0.302,0.002),0.42,Basis(Vector3.BACK,0.08))
		_board(Vector3.ZERO,Vector3(0.217,0.291,0.001),0.741)
		for s: float in [-1,1]:
			_board(Vector3(0,0.13*s,0.001),Vector3(0.192,0.002,0.0003),0.132)
			_board(Vector3(0.095*s,0,0.001),Vector3(0.002,0.26,0.0003),0.132)
		for y: float in [0.081,-0.003,-0.078]:
			_board(Vector3(0,y,0.001),Vector3(0.19,0.002,0.0003),0.048)
		_print_route()
		_board(Vector3(0,0.146,0.003),Vector3(0.083,0.021,0.006),0.144)
		_board(Vector3(0,0.142,0.009),Vector3(0.065,0.011,0.013),0.34)
		for s: float in [-1,1]:
			_coin(Vector3(s*0.029,0.146,0.008),0.005,0.229)


	# All marks are flat faces in the same paper batch. Coordinates are
	# millimetres from the middle of the sheet, positive Y towards the clip.
	func _stroke(x0: float, y0: float, x1: float, y1: float, w := 3.2) -> void:
		var a := Vector3(x0,y0,1.3)*0.001
		var b := Vector3(x1,y1,1.3)*0.001
		var cap := a.direction_to(b)*w*0.0005
		_face((a+b)*0.5,(b-a)*0.5+cap,Vector3.BACK.cross(cap),0.027)


	func _print_route() -> void:
		# Crate 27, seen from above and a little to the right.
		for x: float in [-84,-36]:
			_stroke(x,-26,x,-67)
			_stroke(x,-26,x+12,-16)
		for y: float in [-67,-26]:
			_stroke(-84,y,-36,y)
			_stroke(-36,y,-24,y+10)
		_stroke(-72,-16,-24,-16)
		_stroke(-24,-16,-24,-57)
		for x: float in [-78,-42]:
			_stroke(x,-28,x,-66,2.4)
			_stroke(x,-26,x+12,-16,2.4)
		for y: float in [-38,-53]:
			_stroke(-35,y,-24,y+9,2.5)
		# Direction of transport, then the blade over a timber stack.
		_stroke(-15,-41,6,-41,5.0)
		_triangle(Vector3(0.007,-0.030,0.0013),Vector3(0.022,-0.041,0.0013),
				Vector3(0.007,-0.052,0.0013),0.027)
		var hub := Vector3(0.057,-0.035,0.0013)
		for i in 14:
			var a := Basis(Vector3.BACK,i*TAU/14).x
			var b := Basis(Vector3.BACK,(i+1)*TAU/14).x
			_quad(hub+a*0.005,hub+b*0.005,hub+b*0.018,hub+a*0.018,0.027)
			_triangle(hub+a*0.018,hub+b*0.018,hub+b*0.024,0.027)
		for i in 2:
			_stroke(31+4*i,-62-6*i,83-4*i,-62-6*i,3.8)
