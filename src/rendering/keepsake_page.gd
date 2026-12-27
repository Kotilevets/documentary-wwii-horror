extends Node3D
## Local XY is the open spread seen from the two seats. The mounted print
## and the loose one share a single scale. +Z points away from the table.
const Bench := preload("res://src/rendering/camp_photographer.gd").Joinery
const CampPhoto := preload("res://assets/textures/ui/camp_print.png")
const Hand := preload("res://src/player/hand_rig.gd")
const PLUS := Vector3(.157,0.,.0016)
const LEATHER := Color(.028,.087,.078,.67)
const EDGE := Color(.334,.193,.083,.46)
const PARCHMENT := Color(.584,.464,.291,.68)
const GOLD := Color(.641,.385,.121,.94)
const SATIN := Color(.337,.039,.037,.66)
const SEPIA := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D face:source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D lead:source_color,filter_linear;
uniform bool written=false;
uniform bool old_card=false;
uniform float bow=0.;
void vertex(){
	float wave=sin(3.141593*UV.y);
	VERTEX.z+=.004*wave*bow*(.9+.3*UV.x);
	NORMAL.y+=.07854*bow*cos(3.141593*UV.y);
}
void fragment(){
	vec2 st=UV;
	vec2 mm=min(st,vec2(1.)-st)*vec2(240.,160.);
	if(mm.x<.42+.32*cos(st.y*348.)||mm.y<.42+.32*cos(st.x*522.))discard;
	float grain=fract(52.982*fract(dot(floor(st*vec2(1448.,976.)),vec2(.06711,.00583))))-.5;
	float margin=min(mm.x,mm.y);
	float edge=smoothstep(.15,7.,margin);
	vec3 paper=vec3(.932,.869,.732)*(.874+.126*edge);
	if(!FRONT_FACING){
		NORMAL=normalize(vec3(NORMAL.xy,abs(NORMAL.z)));
		vec2 uv=vec2(st.x,1.-st.y);
		float fibre=.5+.5*sin(uv.y*1763.+12.*uv.x+5.*grain);
		paper*=.933+.036*fibre+.066*grain;
		if(written){
			vec4 ink=texture(lead,uv);
			paper=mix(paper,ink.rgb*.49,min(ink.a*1.35,1.));
		}
	}else if(margin>6.){
		vec3 image=texture(face,(st-.5)*vec2(1.05263,1.08108)+.5).rgb;
		paper=image*.93+.011;
		if(old_card)paper*=vec3(1.,.876,.683)*(.906+.096*edge);
	}
	ALBEDO=paper*((FRONT_FACING ? .685 : .441)+.055*grain);
	EMISSION=paper*.235;
	ROUGHNESS=.79;
	SPECULAR=.125;
}"""
const LEAF := """
shader_type spatial;
void fragment(){
	vec2 mm=UV*vec2(608.,227.);
	float fold=abs(mm.x-304.);
	float d=min(min(mm.x,608.-mm.x),min(mm.y,227.-mm.y));
	float h=fract(52.982*fract(dot(floor(mm*6.),vec2(.06711,.00583))))-.5;
	float fleck=sin(mm.y*25.+h*5.+sin(mm.x*4.5));
	vec3 base=vec3(.548,.476,.32)*(.964+.057*h+.017*fleck);
	base*=.63+.37*smoothstep(0.,18.,fold);
	base*=.82+.18*smoothstep(0.,10.,d);
	base*=1.-.23*exp(-abs(fold-7.5));
	if(fold>13.&&abs(d-7.)<.44)base=vec3(.331,.21,.103);
	if(fold>15.&&abs(d-9.)<.3)base=vec3(.382,.258,.139);
	ALBEDO=base;
	ROUGHNESS=.91;
}
"""
var card := MeshInstance3D.new()
var _corners := Node3D.new()
var _bench := Bench.new()
var _emulsion: ShaderMaterial
var _grip := Node3D.new()
var _hand := Hand.new()
var _tip := Vector3.ZERO
var _ink: Texture2D


func build(image: Image, quality: int) -> void:
	_bench.prepare(quality)
	_cover()
	var vintage := MeshInstance3D.new()
	_print(vintage,CampPhoto,true)
	vintage.position = Vector3(-.157,0.,.0013)
	_tabs(-.157,self)
	add_child(_corners)
	_tabs(.157,_corners)
	var snapshot := image.duplicate() as Image
	snapshot.generate_mipmaps()
	_emulsion = _print(card,ImageTexture.create_from_image(snapshot),false)
	add_child(_grip)
	_hand.mount(_grip)
	_hand.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_hand.tint_skin(Color("cd9776"),.12,.07)
	var cotton := StandardMaterial3D.new()
	cotton.albedo_color = Color("378c97")
	cotton.roughness = .86
	_hand.sleeve.material_override = cotton
	_grip.scale = Vector3.ONE*.816
	pose(.0,.0,.0)


func _print(photo: MeshInstance3D, image: Texture2D, old: bool) -> ShaderMaterial:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(.24,.16)
	sheet.subdivide_width = 16
	sheet.subdivide_depth = 32
	var stock := ShaderMaterial.new()
	stock.shader = Shader.new()
	stock.shader.code = SEPIA
	stock.set_shader_parameter("face",image)
	stock.set_shader_parameter("old_card",old)
	photo.material_override = stock
	photo.mesh = sheet
	add_child(photo)
	return stock


func inscribe(ink: Texture2D) -> void:
	if ink==_ink:
		return
	_ink = ink
	_emulsion.set_shader_parameter("lead",ink)
	_emulsion.set_shader_parameter("written",ink!=null)


func _cover() -> void:
	var c := _bench
	c.begin()
	c.box(Vector3(0,0,-.016),Vector3(.629,.247,.004),LEATHER)
	for i in 7:
		var step := i*.0017
		c.box(Vector3(0,0,-.013+step),Vector3(.608+.00074*sin(i*2.),.227+.00053*cos(i*4.),.00163),
			PARCHMENT if i%2 else Color(.424,.326,.208,.68))
	c.box(Vector3(0,0,-.0012),Vector3(.607,.226,.0018),PARCHMENT)
	c.box(Vector3(.048,-.127,-.006),Vector3(.016,.099,.0011),SATIN,Basis(Vector3.BACK,.134))
	for side: int in [-1,1]:
		c.tube(Vector3(.311*side,-.118,-.0138),Vector3(.311*side,.118,-.0138),.00068,GOLD)
		c.tube(Vector3(-.311,.118*side,-.0138),Vector3(.311,.118*side,-.0138),.00068,GOLD)
		for y: int in [-1,1]:
			c.egg(Vector3(.31*side,.118*y,-.013),Vector3(.0021,.0021,.0011),GOLD)
	for i in 9:
		var y := (i-4)*.024
		for side: int in [-1,1]:
			var p := Vector3(side*.0067,y,.00028)
			c.tube(p,p+Vector3.BACK*.0006,.00236,GOLD,.0021)
			c.tube(p,p+Vector3.BACK*.00073,.00154,LEATHER)
			c.tube(p+Vector3.BACK*.001,Vector3(0,y+.001,.0026),.00093,SATIN)
	c.end(self,"Bookbinding")
	var mount := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(.608,.227)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = LEAF
	sheet.material = mat
	mount.mesh = sheet
	add_child(mount)


func _tabs(x: float, parent: Node3D) -> void:
	_bench.begin()
	for a: int in [-1,1]:
		for b: int in [-1,1]:
			var corner := Vector3(x+.121*a,.081*b,.0025)
			var left := corner-Vector3.RIGHT*.022*a
			var right := corner-Vector3.UP*.022*b
			_bench.face(corner,left,right,corner,LEATHER)
			_bench.tube(left,right,.0006,EDGE)
			var p := corner-Vector3(a,b,0)*.005
			_bench.egg(p,Vector3(.0019,.0019,.00048),GOLD)
	_bench.end(parent,"PhotoMounts")


func pose(reverse: float, fixed: float, reach: float) -> void:
	var air := sin(reverse*PI)
	card.position = PLUS+Vector3(-.009,.004,.002)*(1.-fixed)*(1.-reverse)
	card.position.z += air*.098
	card.basis = Basis(Vector3.BACK,-.064*(1.-fixed)*(1.-reverse))*Basis(Vector3.RIGHT,-PI*reverse)
	_emulsion.set_shader_parameter("bow",air)
	_corners.visible = fixed>.97 and reverse<.038
	_grip.visible = reach>.001
	if _grip.visible:
		_turn(reverse,reach)


func _turn(q: float, hold: float) -> void:
	var air := sin(PI*q)
	var angle := Basis.looking_at(Vector3(.859,.49,-.246),Vector3.BACK)
	_hand.wrist.basis = angle*Basis(Vector3.BACK,-.113-.41*air)
	_hand.pose(Vector4(.084,.33,.51,.63),.19,.079)
	var finger := Transform3D.IDENTITY
	for j in 3:
		finger = finger*_hand.wrist.get_bone_pose(1+j)
	_tip = finger*(Vector3.FORWARD*.017)
	_hand.wrist.position = -(_hand.wrist.basis*_tip)
	var edge := card.transform*Vector3(-.116,-.046,.0035*air)
	_grip.position = edge+Vector3(.0,.0,.0054)+Vector3(-.16,-.197,.052)*(1.-hold)
	var print_space := (_grip.transform*_hand.wrist.transform).affine_inverse()
	_hand.touch_surface(print_space*edge,print_space.basis*card.basis.z,hold,true)
	_hand.aim_sleeve(_hand.wrist.position+Vector3(-.223,-.245,.114))
