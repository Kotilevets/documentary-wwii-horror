extends Node3D
## Local XY is the top of the recorder. The two grips share the same
## five bone chains and keep the working pad on the moving key or leader.
const Hand := preload("res://src/player/hand_rig.gd")
const SCALE := .816
const KNIT := """
shader_type spatial;
varying vec3 p;
void vertex(){p=VERTEX*1000.;}
void fragment(){
	float z=p.z+1.3*sin(.054*p.x+.011*p.y);
	float u=atan(p.y,p.x+.00001);
	float band=abs(fract((z-61.)/42.+.5)-.5);
	float rib=1.-smoothstep(41.,47.,z);
	float light=1.-smoothstep(.064,.099,band);
	float detail=1.-smoothstep(1.6,4.2,fwidth(z));
	vec3 yarn=mix(vec3(.044,.211,.255),vec3(.637,.567,.393),.91*light);
	yarn*=1.-.31*(1.-smoothstep(.027,.057,abs(band-.153)));
	yarn=mix(yarn,vec3(.019,.091,.132),rib);
	yarn=mix(yarn,vec3(.641,.265,.051),1.-smoothstep(2.,2.92,abs(z-27.)));
	float weave=.045*sin(3.*z)+rib*(.071*sin(82.*u)+.052*sin(117.*u+.92*cos(3.6*z)));
	float fuzz=fract(52.982*fract(dot(floor(p*.97),vec3(.06711,.00583,.12615))))-.5;
	ALBEDO=yarn*(.811+.82*COLOR.r+(weave+.089*fuzz)*detail);
	ROUGHNESS=.88;
	SPECULAR=.24;
}
"""
var hand := Hand.new()
var grip := Node3D.new()
var _pad := Vector3.ZERO


func build(quality: int) -> void:
	add_child(grip)
	grip.scale = Vector3.ONE*SCALE
	hand.mount(grip)
	hand.tint_skin(Color("cd9776"),.12,.07)
	var cotton := ShaderMaterial.new()
	cotton.shader = Shader.new()
	cotton.shader.code = KNIT
	hand.sleeve.material_override = cotton
	if quality>0:
		hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hand.sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hide()


func sample(point: Vector3, reach: float, pinch: float) -> void:
	visible = reach>.0
	if not visible:
		return
	var p := smoothstep(.0,1.,pinch)
	var away := 1.-Hand.lag108(reach,.0,1.,.0 if GameState.flag("reduce_motion") else .022)
	var lift := sin(PI*away)
	var open := smoothstep(.0,.31,away)
	var yaw := clampf(lerpf(.37,.603,p)-point.x*1.29,.16,.78)
	var tilt := deg_to_rad(lerpf(59.,74.63,p)+6.*lift)
	var twist := deg_to_rad(lerpf(-14.,-2.86,p))
	hand.wrist.basis = Basis(Vector3.BACK,yaw-.12*lift)*Basis(
			Vector3.RIGHT,tilt)*Basis(Vector3.BACK,twist)
	# Let the knuckles carry the curl, with a shallower arch at the DIP.
	# Stagger the free fingers from middle to little to clear the rim.
	for i in range(1,4):
		var fold := smoothstep(.0,1.,1.-open)
		var mcp := lerpf(-19.,-28.,fold)-3.4*i-6.*p
		var pip := lerpf(-56.,-83.,fold)-2.4*i+5.*p
		hand._rotate(i*3+1,mcp,-1.-1.7*i,-2.6*i)
		hand._rotate(i*3+2,pip,0.,0.)
		hand._rotate(i*3+3,pip*(.46+.014*i),0.,0.)
	hand._rotate(1,lerpf(-4.,-37.02,p)+open*5.,lerpf(3.,-6.42,p),0.)
	hand._rotate(2,lerpf(-12.,-63.81,p)+open*8.,0.,0.)
	hand._rotate(3,lerpf(-7.,-19.27,p),0.,0.)
	hand._rotate(13,lerpf(-17.,-50.32,p),lerpf(30.,18.49,p)+open*6.,lerpf(62.,115.,p))
	hand._rotate(14,lerpf(-16.,-11.21,p),lerpf(-21.,-3.09,p),0.)
	hand._rotate(15,lerpf(-18.,-8.48,p),0.,0.)
	var index := _distal(0)
	var thumb := _distal(4)
	# Anchor the pad on the button, or the space between both pads on the tape.
	# The latter lies 1.7 mm below the averaged distal landmarks in rig space.
	var button := index*Vector3(.0,-.0056,-.016)
	var leader := (index*Vector3(.0,-.0034,-.016)+thumb*Vector3(.0,-.004,-.019))*.5
	_pad = button.lerp(leader,p)-hand.wrist.basis.inverse()*Vector3.BACK*.0017*p
	hand.wrist.position = -(hand.wrist.basis*_pad)
	if p<.5:
		hand.touch_surface(_pad,hand.wrist.basis.inverse()*Vector3.BACK,
				(1.-open)*(1.-smoothstep(.0,.5,p)))
	else:
		hand.touch_oval(_pad,Vector3.ONE*.002,(1.-open)*smoothstep(.5,.96,p))
	var slide := Vector3(.233*away,-.326*away,.053*away+.063*lift)
	grip.position = point+slide
	var elbow := Vector3(.273,-.422,.203)+slide*.74
	hand.aim_sleeve((elbow-grip.position)/SCALE)


func _distal(digit: int) -> Transform3D:
	var frame := Transform3D.IDENTITY
	for i in 3:
		frame = frame*hand.wrist.get_bone_pose(1+digit*3+i)
	return frame


func tip_position() -> Vector3:
	return grip.transform*(hand.wrist.transform*_pad)
