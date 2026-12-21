extends Node3D
## Same recorder and hand skeleton as the first visit. The wrist is now
## full size, and the watch sits on the exposed forearm below the cuff.
const Earlier := preload("res://src/rendering/tape_hands.gd")
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const KNIT := """
shader_type spatial;
varying vec3 p;
void vertex(){p=VERTEX*1000.;}
void fragment(){
	float a=atan(p.y,p.x+.00001);
	float z=p.z+1.6*sin(.041*p.x+.012*p.y)+.41*cos(5.*a);
	float cuff=1.-smoothstep(41.,48.,z);
	float stripe=abs(fract((z-76.)/56.+.5)-.5);
	float stitch=1.-smoothstep(1.3,4.,fwidth(z));
	float lint=fract(52.982*fract(dot(floor(p*1.52),vec3(.06711,.00583,.12615))))-.5;
	float worn=smoothstep(.15,.95,.62*sin(3.*a+.013*z)+.38*cos(.27*z+7.*a));
	vec3 wool=mix(vec3(.015,.083,.101),vec3(.032,.114,.118),worn);
	wool=mix(wool,vec3(.153,.222,.207),1.-smoothstep(.032,.06,stripe));
	wool=mix(wool,vec3(.259,.196,.111),.74*(1.-smoothstep(.006,.021,abs(stripe-.104))));
	wool=mix(wool,vec3(.011,.046,.054),cuff);
	wool=mix(wool,vec3(.237,.164,.093),.65*(1.-smoothstep(.74,1.69,abs(z-26.))));
	float rib=mix(37.,80.,cuff);
	float v=.07*sin(3.57*z+1.9*abs(sin(72.*a)))+(.047+.096*cuff)*cos(rib*a);
	ALBEDO=wool*(.76+COLOR.r+.14*worn+stitch*(v+.23*lint));
	ROUGHNESS=.86;
	SPECULAR=.26;
}
"""
const SKIN := """
shader_type spatial;
varying vec3 p;
void vertex(){p=VERTEX*1000.;}
void fragment(){
	float v=COLOR.r;
	float nail=smoothstep(.62,.694,v);
	float crease=1.-smoothstep(.399,.539,v);
	float pore=fract(52.982*fract(dot(floor(p*2.7),vec3(.06711,.00583,.12615))))-.5;
	float tint=.52*sin(.26*p.x+.4*sin(.13*p.z))+.48*cos(.44*p.z+.19*p.y);
	// A shallow vein and the warmer skin across the knuckles.
	float back=smoothstep(8.,14.,p.y)*(1.-smoothstep(51.,69.,-p.z));
	float vein=abs(p.x+.201*p.z+2.35*sin(.119*p.z)+3.);
	vec3 skin=vec3(.365,.188,.115)+vec3(.018,.006,.003)*tint;
	skin=mix(skin,vec3(.251,.176,.124),back*(1.-smoothstep(.03,1.97,vein))*.56);
	skin+=vec3(.033,.002,.001)*smoothstep(46.,71.,-p.z);
	skin=mix(skin,vec3(.449,.254,.178),nail)+smoothstep(.72,.78,v)*.058;
	ALBEDO=skin*(.895+.187*v-.208*crease+.077*pore);
	ROUGHNESS=mix(.72,.44,nail);
	SPECULAR=.28+.13*nail;
}
"""
const HIDE := Color(.093,.036,.017,.66)
const WELT := Color(.189,.078,.031,.66)
const BRASS := Color(.495,.287,.097,.48)
const STEEL := Color(.394,.352,.269,.51)
const IVORY := Color(.827,.716,.488,.87)
const INK := Color(.026,.031,.033,.79)
var rig := Earlier.new()
var arm := Node3D.new()


func build(quality: int) -> void:
	add_child(rig)
	rig.build(quality)
	rig.grip.scale = Vector3.ONE
	rig.grip.add_child(arm)
	rig.hand.skin.material_override.shader.code = SKIN
	rig.hand.sleeve.material_override.shader.code = KNIT
	var metal := Joinery.new()
	metal.prepare(quality)
	metal.begin()
	_wrist(metal)
	_dial(metal)
	metal.end(arm,"Watch")
	hide()


func sample(point: Vector3, reach: float, action: int) -> void:
	visible = reach>0.
	if not visible:
		return
	rig.sample(point,reach,float(action!=0))
	if action==2:
		_hold_reel(point,1.-smoothstep(.0,1.,reach))
	elif action==1:
		# When the belt seats, the near edge of the pad meets the cord.
		# Leave room for the pulley directly to the left of the loop.
		var belt := smoothstep(.098,.112,point.x)
		var seat := smoothstep(.12,.14,point.x)
		var offset := Vector3(.0019+.0018*seat,.00065*seat,.0016+.00118*seat)*belt
		rig.hand.wrist.basis = Basis(Vector3.RIGHT,.28*seat)*rig.hand.wrist.basis
		rig._pad -= rig.hand.wrist.basis.inverse()*offset
		rig.hand.wrist.position = -(rig.hand.wrist.basis*rig._pad)
	var slide := rig.grip.position-point
	var elbow := Vector3(.316+.53*point.x,-.431,.149+.36*point.z)+slide*.76
	arm.position = rig.hand.wrist.position
	arm.basis = Basis.looking_at(arm.position+rig.grip.position-elbow,Vector3.BACK)
	rig.hand.sleeve.basis = arm.basis
	rig.hand.sleeve.position = arm.position+arm.basis.z*.042


func _hold_reel(point: Vector3, away: float) -> void:
	# Oppose the pads across the seven millimetre rim. The thumb stays
	# outside, the index hooks into the opening, other fingers clear the flange.
	var opened := smoothstep(.0,.14,away)
	var carry := clampf((point.x-.103)/.227,.0,1.)
	var roll := Basis(Vector3.RIGHT,-.133*sin(PI*carry))
	var h := rig.hand
	h.wrist.basis = roll*Basis(Vector3.BACK,.6336-.09*opened)*Basis(Vector3.RIGHT,1.31965)*Basis(Vector3.BACK,.11973)
	h._rotate(1,-35.99+opened*9.,-15.83,0.)
	h._rotate(2,-57.94+opened*7.,0.,0.)
	h._rotate(3,-7.74,0.,0.)
	h._rotate(13,-46.87,17.49+opened*10.,125.53)
	h._rotate(14,-3.73,7.65,0.)
	h._rotate(15,3.25,0.,0.)
	for i in range(1,4):
		h._rotate(i*3+1,-14.-i*4.,-13.,-2.*i)
		h._rotate(i*3+2,-95.+opened*19.,0.,0.)
		h._rotate(i*3+3,-44.,0.,0.)
	var index := rig._distal(0)*Vector3(.0,-.00765,-.01292)
	var thumb := rig._distal(4)*Vector3(.0,-.00895,-.0152)
	rig._pad = (index+thumb)*.5-h.wrist.basis.inverse()*(roll*Vector3.UP)*.00023
	h.wrist.position = -(h.wrist.basis*rig._pad)
	# Withdraw vertically until both nails are above the flange.
	var slide := rig.grip.position-point
	slide.x *= opened
	slide.y *= opened
	rig.grip.position = point+slide


func tip_position() -> Vector3:
	return rig.tip_position()


# Local +Z points towards the elbow, +Y faces out from the back of the hand.
func _wrist(m: Joinery) -> void:
	var rings := [
		Vector3(-11,6,6), Vector3(-5,21,14), Vector3(3,24,16), Vector3(15,25,17),
		Vector3(17,26,17.8), Vector3(18,26.6,18.6), Vector3(19,27,19),
		Vector3(34,27.7,19.5), Vector3(35,27.5,19.2), Vector3(36,26.6,18.6),
		Vector3(37,26.5,18.3), Vector3(52,27,20), Vector3(68,28,21)]
	var n := 60 if m.fine else 32
	for i in n:
		var a := Vector3(cos(TAU*i/n),sin(TAU*i/n),1.)
		var b := Vector3(cos(TAU*(i+1)/n),sin(TAU*(i+1)/n),1.)
		for j in range(1,rings.size()):
			var r: Vector3 = rings[j-1]
			var s: Vector3 = rings[j]
			var lo := Vector3(r.y,r.z,r.x)*.001
			var hi := Vector3(s.y,s.z,s.x)*.001
			var tone := HIDE if j==7 else WELT if j in [5,6,8,9] else Color(.369,.195,.123,.87)
			m.face(a*lo,b*lo,b*hi,a*hi,tone)
		if m.fine:
			for z: float in [20.,33.]:
				var scale := Vector3(27.5,19.65,z)*.001
				m.tube(a*scale,a.lerp(b,.6)*scale,.00024,Color(.51,.309,.135,.66),-1.,5)


func _dial(m: Joinery) -> void:
	var centre := Vector3(0,.018,.0265)
	for side: float in [-1,1]:
		for edge: float in [-1,1]:
			var p := centre+Vector3(.017*side,.001,.0104*edge)
			m.box(p,Vector3(.008,.0037,.0025),STEEL,Basis(Vector3.BACK,-side*.27))
		m.tube(centre+Vector3(.020*side,-.0006,-.01),centre+Vector3(.020*side,-.0006,.01),
				.00125,WELT)
	var axis := Vector3.UP*.001
	var base := centre-axis
	for stage: Vector3 in [Vector3(14.2,17.6,1.7),Vector3(17.6,17.6,3.7),Vector3(17.7,16.9,1.04),
			Vector3(16.9,16.1,.56),Vector3(15.7,15.2,.37),Vector3(14.8,14.8,.14)]:
		var top := base+axis*stage.z
		var tone := IVORY if stage.z<.2 else INK if stage.z<.4 else BRASS if stage.z<.9 else STEEL
		m.tube(base,top,stage.x*.001,tone,stage.y*.001,56)
		base = top
	var crown := centre+axis*2.45
	m.tube(crown+Vector3.BACK*.016,crown+Vector3.BACK*.0204,.00195,BRASS,.00228,20)
	for i in 60:
		if i%5 and not m.fine:
			continue
		var angle := -TAU*i/60.
		var turn := Basis(Vector3.UP,angle)
		var bar := Vector3(2.94 if i%15==0 else 2.2 if i%5==0 else .84,.19,
				1.17 if i%15==0 else .72 if i%5==0 else .26)
		m.box(base+turn.x*(14.3-.5*bar.x)*.001+axis*.1,bar*.001,INK,turn)
	for needle: Vector3 in [Vector3(10.16/12.,9.1,1.22),Vector3(8./60.,12.6,.84),Vector3(38./60.,13.4,.36)]:
		var turn := Basis(Vector3.UP,-TAU*needle.x)
		base += axis*.26
		var tint := Color(.343,.031,.016,.79) if needle.z<.5 else INK
		m.box(base+turn.x*(needle.y-2.6)*.0005,Vector3(needle.y+2.6,.23,needle.z)*.001,tint,turn)
	m.tube(base-axis*.7,base+axis*.38,.00131,BRASS,.00094,24)
