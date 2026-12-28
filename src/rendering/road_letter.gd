extends Node3D
## A single sheet in the plane XY. The boy unfolds the upper flap first,
## then opens the book fold on the right. Both joins run through the stock.
const Hand := preload("res://src/player/hand_rig.gd")
const Wear := preload("res://src/rendering/road_wear.gd")
const PAPER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D message : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D graphite : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 folds;
uniform vec3 offset;
uniform float time_air;
uniform float unfolded;
uniform float addressed;
uniform float flatness;
uniform bool weathered = false;
uniform vec3 margin;
uniform vec3 pencil;
vec2 hinge(vec2 q,vec2 turn,float r) {
	if (q.x<=0.) return q;
	// Offset the underside by the thickness of the enclosed sheets.
	vec2 corner=vec2(q.x*turn.x-q.y*turn.y,q.x*turn.y+q.y*turn.x);
	return corner+smoothstep(0.,r*1.54,q.x)*vec2(r*turn.y,r*(1.-turn.x));
}
vec3 point(vec2 p) {
	vec3 q=vec3(p,0.);
	q.xz=hinge(q.xz,folds.xy,.00054);
	q.yz=hinge(q.yz,folds.zw,.00187);
	q+=offset;
	float a=q.x/.15, b=q.y/.105;
	// Spring in the paper, a little curl at the corners and memory of
	// the pressure at the two creases even when the sheet is open.
	float crease=exp(-abs(p.x)*190.)+.78*exp(-abs(p.y)*230.);
	q.z+=.0031*(a*a-.46)+.0018*a*b+.0012*sin(a*6.+b*4.+.31*sin(time_air*2.));
	q.z+=.0004*cos(11.*b-7.*a)+unfolded*(.0016*crease+.0011*b*b);
	q.z+=.0017*pow(abs(b),8.)*cos(6.*a+.57*sin(time_air*3.));
	q.xy+=.00029*vec2(sin(107.*q.y+cos(375.*q.y)),sin(82.*q.x+sin(284.*q.x)));
	q.z*=1.-flatness;
	return q;
}
void vertex() {
	vec2 p=VERTEX.xy;
	VERTEX=point(p);
	vec3 dx=point(p+vec2(.00028,0.))-point(p-vec2(.00028,0.));
	vec3 dy=point(p+vec2(0.,.00028))-point(p-vec2(0.,.00028));
	NORMAL=normalize(cross(dx,dy));
}
float ink(float d,float w){
	return 1.-smoothstep(w,w+max(.00013,fwidth(d)),abs(d));
}
void fragment() {
	vec2 p=UV*vec2(.3,.21);
	vec2 crease=p-vec2(.15,.105);
	vec2 edge=min(vec2(.3,.21)-p,p);
	float d=min(edge.x,edge.y);
	float fibre=texture(grain,p*29.).r-.5;
	float dust=texture(grain,p*5.6).g-.5;
	float age=texture(grain,p*.46).r-.5;
	float worn=(1.-smoothstep(.0,.013,d))*(.116+.089*dust);
	float ridge=ink(crease.x,.00028)+ink(crease.y,.00021);
	float shine=ink(crease.x-.00078,.00026)+ink(crease.y+.00069,.00023);
	vec3 stock=vec3(.759,.657,.489);
	vec4 front=texture(picture,UV);
	vec4 back=texture(message,vec2(1.-UV.x,UV.y));
	vec4 paint=FRONT_FACING ? front : back;
	vec3 sheet=mix(stock,paint.rgb,paint.a);
	// The address is written across the outside of the folded packet.
	// When the second fold opens this surface faces the ground, ready
	// for the complete note on the other side.
	if (!FRONT_FACING && unfolded<.99) {
		float name=texture(graphite,vec2(UV.x, .5-UV.y)*2.).r;
		sheet=mix(stock,vec3(.056,.048,.039),name*addressed);
	}
	// Contact shadows are too small for the clearing's cascaded map.
	if (flatness>0.) {
		vec2 mm=p*1000.;
		vec2 v=mm-pencil.xy;
		float pressure=1.-smoothstep(0.,34.,pencil.z);
		float point=length(v-vec2(1.3,2.2)*max(.4,pencil.z*.4));
		float nib=(1.-smoothstep(.3,4.4+pencil.z,point))*.37;
		float thumb=length((v-vec2(16.,30.))*vec2(1.,.62));
		float palm=length((v-vec2(61.,42.))*vec2(.74,1.));
		float shade=nib+.23*(1.-smoothstep(0.,16.,thumb))+.28*(1.-smoothstep(7.,67.,palm));
		sheet*=1.-shade*pressure;
		sheet*=1.-.26*(1.-smoothstep(0.,16.,length(mm-vec2(9.,162.))));
	}
	if (margin.z>0.) {
		vec2 mm=p*1000.;
		vec2 bounds=abs(mm-vec2(247.,54.))-vec2(34.,35.);
		float frame=ink(max(bounds.x,bounds.y),.17)*step(.43,fract((mm.x+mm.y)*.17));
		float ring=ink(length(mm-margin.xy)-2.45,.28);
		sheet=mix(sheet,vec3(.023,.117,.141),max(.43*frame,.81*ring));
	}
	sheet*=1.-worn+.057*age+.061*fibre+.044*dust-.15*ridge+.07*shine;
	sheet*=1.-.25*ink(d,.00033);
	if (weathered) {
		// Faded dye, oxidised edges and two old rain marks. Wear follows
		// the paper UV on both faces throughout the two folds.
		vec2 a=(p-vec2(.238,.168))*vec2(1.1,.84);
		float spot=length(a)+.0018*dust+.00054*fibre;
		float fade=1.-smoothstep(.0,.066,d-.011*dust);
		float stain=(1.-smoothstep(.018,.021,spot))*.11+ink(spot-.019,.00047)*.12;
		stain+=.105*(1.-smoothstep(.005,.006,length(a-vec2(-.023,.013))+.0007*dust));
		float stress=ink(crease.x+.00066*fibre,.00052)+ink(crease.y+.0006*fibre,.00047);
		sheet=mix(sheet,stock,.05+.19*stress);
		sheet*=vec3(.98,.827,.586)-vec3(.12,.21,.22)*fade-stain;
		sheet*=1.+.135*fibre+.11*dust+.10*age;
		float nick=.0013*(.54+fibre)*pow(abs(dust)*2.,2.);
		if (d<nick || edge.x+edge.y<.005+.0028*dust) discard;
	}
	ALBEDO=sheet*.86;
	EMISSION=sheet*.135;
	SPECULAR=.136;
	ROUGHNESS=.92;
}"""
var hands := Node3D.new()
var sheet := MeshInstance3D.new()
var _right := Hand.new()
var _left := Hand.new()
var _body := Node3D.new()
var _paper := ShaderMaterial.new()
static var _name_texture: Texture2D


func setup(front: Texture2D, back: Texture2D, address: Texture2D = null) -> void:
	add_child(_body)
	_body.name = "Letter"
	_body.add_child(sheet)
	sheet.name = "FoldedSheet"
	sheet.mesh = _mesh()
	sheet.custom_aabb = AABB(Vector3(-.19,-.145,-.16),Vector3(.38,.29,.35))
	_paper.shader = Shader.new()
	_paper.shader.code = PAPER
	_paper.set_shader_parameter("picture",front)
	_paper.set_shader_parameter("message",back)
	_paper.set_shader_parameter("grain",Wear.noise_tile())
	_paper.set_shader_parameter("graphite",address if address else _name_tag())
	sheet.material_override = _paper
	_body.add_child(hands)
	hands.name = "Hands"
	var mirror := Node3D.new()
	hands.add_child(mirror)
	mirror.scale.x = -1.
	_right.mount(hands)
	_left.mount(mirror,_right)
	sample(0.,0.,0.,0.,true)


# Extra rows around the two hinges avoid a gap at the closed spine.
func _axis(half: float, n: int) -> PackedFloat32Array:
	var span := PackedFloat32Array()
	for i in range(-n,n+1):
		var r := float(absi(i))/n
		span.append(half*signf(i)*(.11*r+.89*r*r))
	return span


func _mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := _axis(.15,48)
	var ys := _axis(.105,36)
	var width := xs.size()
	for j in ys.size():
		for i in width:
			var x := xs[i]
			var y := -ys[j]
			st.set_uv(Vector2(.5+x/.30,.5-y/.21))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(x,y,0.))
			if i and j:
				var k := j*width+i
				for index: int in [k-width-1,k-width,k-1,k-1,k-width,k]:
					st.add_index(index)
	return st.commit()


# Catmull-Rom pen strokes for the address, in the folded quarter's UVs.
# The nib changes width with the direction of travel, like a worn pencil.
static func _stroke(page: Image, path: Array, width := 1.9) -> void:
	for i in range(path.size()-1):
		var a := Vector2(path[i][0],path[i][1])
		var b := Vector2(path[i+1][0],path[i+1][1])
		var before: Array = path[maxi(0,i-1)]
		var after: Array = path[mini(i+2,path.size()-1)]
		var count := 1+ceili(a.distance_to(b)*1.46)
		for j in count:
			var p := a.cubic_interpolate(b,Vector2(before[0],before[1]),Vector2(after[0],after[1]),float(j)/count)
			var r: float = width*(.82+.35*a.direction_to(b).y+.065*sin(.38*p.x+.26*p.y))
			for y in range(int(p.y)-3,int(p.y)+4):
				for x in range(int(p.x)-3,int(p.x)+4):
					var coverage := 1.-smoothstep(r-.54,r+.84,p.distance_to(Vector2(x,y)))
					var grey := coverage*(.88+.083*sin(13.35*x+21.52*y))
					if grey>page.get_pixel(x,y).r:
						page.set_pixel(x,y,Color(grey,0.,0.))


static func _name_tag() -> Texture2D:
	if _name_texture:
		return _name_texture
	var page := Image.create(640,448,false,Image.FORMAT_R8)
	_stroke(page,[[182,213],[176,207],[185,192],[207,175],[230,166],[235,171],[226,193],[203,247],[196,260]])
	_stroke(page,[[215,220],[236,207],[283,159],[296,156],[298,161],[290,169]])
	_stroke(page,[[213,218],[235,217],[240,243],[247,251],[261,243],[277,217]])
	_stroke(page,[[288,208],[272,216],[261,238],[263,250],[276,252],[295,237],[303,212],[297,207],[286,211],[289,221],[305,222],[320,215]])
	_stroke(page,[[300,245],[302,252],[314,249],[332,224],[346,201],[350,201],[339,239],[343,247],[356,242],[372,233]])
	_stroke(page,[[369,231],[388,221],[401,203],[395,198],[380,205],[367,225],[366,239],[383,243],[405,233],[427,218]])
	_stroke(page,[[232,278],[271,268],[357,256],[442,251],[473,255],[460,259]],1.0)
	page.generate_mipmaps()
	_name_texture = ImageTexture.create_from_image(page)
	return _name_texture


func sample(first: float, second: float, flip: float, clock: float, still: bool) -> void:
	var t := 0. if still else clock
	var upper := smoothstep(.094,.828,first)
	var across := smoothstep(.159,.824,second)
	var rotate_page := smoothstep(.081,.929,flip)
	var a := PI*(1.-across)
	var b := PI*(1.-upper)
	var turn := PI*rotate_page
	var sx := sin(a)
	var sy := sin(b)
	var offset := Vector3(.075*(1.-maxf(.0,cos(a))),.0525*(1.-maxf(.0,cos(b))),
			-.046*sx-.019*sy)
	_paper.set_shader_parameter("folds",Vector4(cos(a),sx,cos(b),sy))
	_paper.set_shader_parameter("offset",offset)
	_paper.set_shader_parameter("time_air",t)
	_paper.set_shader_parameter("unfolded",across)
	_paper.set_shader_parameter("addressed",1.-smoothstep(.39,.72,first))
	_body.position = Vector3(.00095*sin(1.71*t),.0014*sin(2.27*t),-.064*sin(turn))
	_body.rotation.z = .007*sin(1.53*t)+.028*sy-.033*sx-.044*sin(turn)
	sheet.rotation.y = turn
	if not hands.visible:
		return
	# The lower left corner stays pinched. Right fingers pull the top
	# edge up, slide to the far corner, then open it out to the right.
	var left := Vector3(-.15,-.071,.0)+offset
	var right := Vector3(.0,.069*cos(b),.069*sy)+offset
	var reach := Hand.lag108(second,.0,.172,.0 if still else .006)
	var settle := smoothstep(.804,.997,second)
	var corner := Vector3(.128*cos(a),.099,.128*sx)+offset
	right = right.lerp(corner,reach)+Vector3.UP*.017*sin(reach*PI)
	right = right.lerp(Vector3(.15,-.062,0.),settle)
	right.z += .032*sin(reach*PI)+.018*sin(settle*PI)
	var left_open := .0
	var right_open := .60*sin(reach*PI)+.51*sin(settle*PI)
	if flip>0.:
		# Hand-over-hand transfer. Let go of the retreating edge and
		# catch the nearer one before the other wrist moves away.
		var edge := absf(cos(turn))*.15
		var lift := sin(turn)
		var palm := smoothstep(.24,.49,rotate_page)
		var release := smoothstep(.5,.79,rotate_page)
		left_open = sin(release*PI)
		right_open = sin(palm*PI)
		left = Vector3(-edge-.069*left_open,-.071-.021*lift,.15*lift*(1.-2.*release))
		right = Vector3(edge+.069*right_open,-.062+.053*lift,.15*lift*(2.*palm-1.))
	_pinch(_left,Vector3(-left.x,left.y,left.z),left_open)
	_pinch(_right,right,right_open)


func _pinch(hand: Hand, edge: Vector3, loose: float) -> void:
	hand.pose(Vector4(.072,.061,.094,.119)+Vector4(.024,.083,.16,.23)*loose,.0,.32)
	var wrist := hand.wrist
	# Palm facing the reader, fingers behind the paper, thumb in front.
	wrist.basis = Basis(Vector3(-.6,-.8,0.),Vector3.FORWARD,Vector3(.8,-.6,0.))
	wrist.position = edge+Vector3(.063,-.058,-.021)+Vector3(.009,.006,.013)*loose
	var p: Vector3 = wrist.transform*(Hand.BASE[4]*.001)
	var joints: Array[Vector3] = [Vector3(.033,-.012,.005),Vector3(.012,-.001,.013),Vector3(-.007,.006,.009)]
	var parent := wrist.basis
	for i in 3:
		var target: Vector3 = edge+Vector3(.012,.003,.017)*loose+joints[i]
		var direction := p.direction_to(target)
		var bone := Basis.looking_at(direction,Vector3.BACK)
		wrist.set_bone_pose_rotation(13+i,(parent.inverse()*bone).get_rotation_quaternion())
		p += direction*Hand.LENGTH[4][i]*.001
		parent = bone
	hand.aim_sleeve(wrist.position+Vector3(.246,-.321,.305))
	hand.touch_surface(wrist.transform.affine_inverse()*edge,
			wrist.basis.inverse()*Vector3.BACK,1.-loose,true)
