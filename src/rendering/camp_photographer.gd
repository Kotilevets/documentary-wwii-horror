extends Node3D
## Pavel Ivanovich's travelling studio. Everything moves in the same frame
## as the tripod. In particular neither hand is attached to the camera view.
const Friends := preload("res://src/rendering/old_friends.gd")
const LENS := Vector3(.13,1.30,.16)
const BIRD := Vector3(.13,1.498,.031)
const RELEASE := Vector3(-.442,1.192,-.068)
const LEVER := Vector3(-.058,1.443,.028)
const MAPLE := Color(.416,.173,.051,.23)
const CHERRY := Color(.189,.061,.019,.24)
const RUSSET := Color(.305,.103,.028,.24)
const GOLD := Color(.591,.317,.082,.48)
const BRONZE := Color(.246,.125,.043,.48)
const NICKEL := Color(.372,.338,.272,.47)
const IRON := Color(.039,.032,.026,.55)
const FOLD := Color(.037,.022,.021,.64)
const BLACK := Color(.01,.009,.012,.67)
const RED := Color(.483,.047,.015,.71)
const INLAY := Color(.81,.683,.422,.74)
const BLUE := Color(.047,.154,.189,.71)
const DARK := Color(.018,.038,.049,.76)
const HONEY := Color(.793,.382,.051,.77)
const AXIS := Vector3.BACK
var pavel := Pavel.new()
var _lever := Node3D.new()
var _bird := Node3D.new()
var _wings: Array[Node3D] = []
var _button := Node3D.new()
var _blades: Array[Node3D] = []
var _bench := Joinery.new()


func build(quality: int) -> void:
	pavel.name = "PavelIvanovich"
	pavel.position = Vector3(-.146,.0,-1.132)
	add_child(pavel)
	pavel.prepare_actor(quality)
	_bench.prepare(quality)
	_bench.begin()
	_tripod()
	_camera()
	_objective()
	_cable()
	_bench.end(self,"FieldCamera")
	_release()
	_bird_toy()
	sample(.0,.0,.0,.0,.0,true)


func eyes() -> Vector3:
	return pavel.transform*pavel.eyes()


func bird_center() -> Vector3:
	return _bird.position


func release_tip() -> Vector3:
	return _button.position


func sample(t: float, peek: float, bird: float, press: float, mouth: float, still: bool) -> void:
	if still:
		t = .0
	var up := clampf(peek,.0,1.)
	var lift := clampf(bird,.0,1.)
	var fire := clampf(press,.0,1.)
	_button.position = RELEASE-Vector3.UP*.016*fire
	_lever.rotation.z = -.096*lift
	_bird.position = BIRD+Vector3.UP*.013*lift
	_bird.rotation = Vector3(-.038*lift,.45+.37*lift,.147*lift)
	for i in 2:
		var s := float(i*2-1)
		_wings[i].rotation.x = -s*(.083+lift*1.16)
	for i in _blades.size():
		var a := TAU*i/_blades.size()
		var span := smoothstep(.0,.85,fire)
		var travel := .037*(1.-span)
		_blades[i].visible = fire>.011
		_blades[i].position = LENS+Vector3(cos(a)*travel,sin(a)*travel,-.013+i*.00041)
		_blades[i].rotation.z = a+.063*fire
		_blades[i].scale.x = maxf(.009,span)
	var pin := _lever.transform*Vector3(-.188,.001,.0)
	pavel.act(t,up,lift,release_tip(),pin,mouth,still)


# Polished timber, tarnished metal, painted surfaces and leather. One
# indexed batch for the static hardware, one per moving part of the toy.
class Joinery:
	const FINISH := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){p=VERTEX*1000.;}
void fragment(){
	vec3 c=COLOR.rgb;
	float grain=fract(52.982*fract(dot(floor(p*1.83),vec3(.06711,.00583,.12615))))-.5;
	float zone=COLOR.a;
	float u=UV.x*1000.;
	float v=UV.y*1000.;
	float wave=sin(v*.033+1.65*sin(u*.057));
	float vein=v+wave*.91+1.03*sin(u*.023)+.49*sin(.071*u+.022*v);
	if(zone<.4){
		float knot=sin(vein*.62)+.53*cos(vein*1.21)+.36*cos(vein*5.42+u*.27);
		c*=.97+.19*knot+.121*grain+.115*wave;
		ROUGHNESS=.51;
		SPECULAR=.34;
	}else if(zone<.59){
		float patina=.5+.5*sin(p.x*.229+2.*cos(.186*p.y)+.062*p.z);
		c*=.853+.246*patina+.249*grain;
		ROUGHNESS=.26+.148*patina;
		METALLIC=.722;
	}else if(zone<.7){
		c*=.94+.37*grain+.08*cos(4.2*v)*sin(2.94*u);
		ROUGHNESS=.76;
	}else{
		c*=.969+.148*grain+.085*sin(.68*p.y+.15*p.x+sin(.4*p.z));
		ROUGHNESS=.516;
	}
	ALBEDO=c;
}
"""
	var surface := SurfaceTool.new()
	var finish := ShaderMaterial.new()
	var fine := true
	var count := 0

	func prepare(quality: int) -> void:
		fine = quality>0
		finish.shader = Shader.new()
		finish.shader.code = FINISH

	func begin() -> void:
		count = 0
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(finish)

	func end(node: Node3D, label: String) -> void:
		var piece := MeshInstance3D.new()
		piece.name = label
		piece.mesh = surface.commit()
		node.add_child(piece)

	func point(at: Vector3, normal: Vector3, uv: Vector2, c: Color) -> void:
		surface.set_normal(normal)
		surface.set_uv(uv)
		surface.set_color(c)
		surface.add_vertex(at)
		count += 1

	func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Color) -> void:
		var n := (b-a).cross(c-a).normalized()
		var u := a.distance_to(b)
		var v := a.distance_to(d)
		var first := count
		point(a,n,Vector2.ZERO,tone)
		point(b,n,Vector2(u,0),tone)
		point(c,n,Vector2(u,v),tone)
		point(d,n,Vector2(0,v),tone)
		for j: int in [0,2,1,0,3,2]:
			surface.add_index(first+j)

	func box(at: Vector3, size: Vector3, tone: Color, axes := Basis.IDENTITY) -> void:
		var sides := [axes.x*size.x*.5,axes.y*size.y*.5,axes.z*size.z*.5]
		for i in 3:
			var u: Vector3 = sides[(i+1)%3]
			var v: Vector3 = sides[(i+2)%3]
			if u.length_squared()<v.length_squared():
				var swap := v
				v = -u
				u = swap
			for s: float in [-1,1]:
				var p: Vector3 = at+s*sides[i]
				face(p-s*u-v,p+s*u-v,p+s*u+v,p-s*u+v,tone)

	func rail(a: Vector3, b: Vector3, width: float, depth: float, tone: Color) -> void:
		var axes := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
		box((a+b)*.5,Vector3(width,a.distance_to(b),depth),tone,axes)

	func tube(a: Vector3, b: Vector3, r: float, tone: Color, tip := -1., steps := 14) -> void:
		var high := r if tip<0. else tip
		var axis := a.direction_to(b)
		var distance := a.distance_to(b)
		var n := steps if fine else maxi(6,roundi(steps*.64))
		var frame := Basis(Quaternion(Vector3.BACK,axis))
		var first := count
		for i in n+1:
			var angle := TAU*i/n
			var out := frame*Vector3(cos(angle),sin(angle),.0)
			var normal := (out*distance+axis*(r-high)).normalized()
			point(a+out*r,normal,Vector2(.0,angle*r),tone)
			point(b+out*high,normal,Vector2(distance,angle*r),tone)
			point(a+out*r,-axis,Vector2(cos(angle),sin(angle))*r,tone)
			point(b+out*high,axis,Vector2(cos(angle),sin(angle))*high,tone)
			if i:
				var p := first+4*(i-1)
				for k: int in [0,1,4,4,1,5]:
					surface.add_index(p+k)
				if i>1:
					for k: int in [first+2,p+2,p+6,first+3,p+7,p+3]:
						surface.add_index(k)

	func egg(at: Vector3, size: Vector3, tone: Color, angles := Vector3.ZERO, steps := 18) -> void:
		var n := steps if fine else maxi(8,roundi(steps*.64))
		var frame := Basis.from_euler(angles)
		var first := count
		var rows := maxi(5,roundi(n*.52))
		for j in rows+1:
			var h := PI*j/rows
			for i in n+1:
				var a := TAU*i/n
				var norm := Vector3(sin(h)*cos(a),-cos(h),sin(h)*sin(a))
				point(at+frame*(norm*size),frame*(norm/size).normalized(),Vector2(a*size.x,h*size.y),tone)
				if j and i:
					var v := first+j*(n+1)+i
					for q: int in [v-n-2,v-n-1,v,v-n-2,v,v-1]:
						surface.add_index(q)

	func wire(path: Array[Vector3], r: float, tint: Color) -> void:
		for i in range(1,path.size()):
			tube(path[i-1],path[i],r,tint,r,8)


func _tripod() -> void:
	var head := Vector3(.13,1.097,-.08)
	_bench.tube(head-Vector3.UP*.028,head+Vector3.UP*.038,.106,CHERRY,.101,44)
	_bench.tube(head+Vector3.UP*.024,head+Vector3.UP*.03,.104,GOLD,.104,44)
	for i in 3:
		var a := TAU*i/3.+.24
		var outward := Vector3(sin(a),.0,cos(a))
		var side := Vector3(cos(a),.0,-sin(a))
		var top := head+outward*.086
		var foot := Vector3(.13,.009,-.08)+outward*.523
		var span := foot-top
		var axes := Basis(side,-span.normalized(),side.cross(-span.normalized()))
		_bench.box(top,Vector3(.09,.051,.048),BRONZE,axes)
		_bench.tube(top-side*.055,top+side*.055,.0085,GOLD)
		for s: float in [-1.,1.]:
			var p := top+side*(s*.022)
			_bench.box(p+span*.339,Vector3(.016,.68*span.length(),.031),RUSSET,axes)
			_bench.box(p+span*.339+axes.z*.016,Vector3(.006,.633*span.length(),.0016),MAPLE,axes)
		_bench.box(top+.695*span,Vector3(.027,.559*span.length(),.027),MAPLE,axes)
		for f: float in [.074,.429,.65]:
			var clamp_at := top+span*f
			_bench.box(clamp_at,Vector3(.066,.022,.039),BRONZE,axes)
			_bench.tube(clamp_at-side*.039,clamp_at+side*.039,.0046,GOLD)
			if f>.61:
				_bench.box(clamp_at-side*.04,Vector3(.007,.009,.036),GOLD,axes)
		_bench.tube(top+span*.954,foot,.022,IRON,.004)
	_bench.tube(head+Vector3(-.071,.0,.0),head+Vector3(-.248,-.127,-.12),.0076,BRONZE)
	_bench.tube(head+Vector3(-.22,-.107,-.101),head+Vector3(-.288,-.15,-.151),.017,CHERRY,.024)

func _camera() -> void:
	var p := Vector3(.13,1.30,.0)
	_bench.box(p+Vector3(.0,-.153,-.066),Vector3(.244,.029,.358),CHERRY)
	for s: float in [-1,1]:
		var rail := p+Vector3(.099*s,-.133,-.064)
		_bench.box(rail,Vector3(.027,.014,.344),MAPLE)
		_bench.box(rail+Vector3.UP*.009,Vector3(.012,.006,.346),BRONZE)
		for j in 17:
			_bench.box(rail+Vector3(.0,.012,.155-.011*j),Vector3(.014,.002,.0016),GOLD)
	# Film holder and rear standard. Brass slides permit front rise.
	_bench.box(p-AXIS*.204,Vector3(.32,.273,.041),CHERRY)
	_bench.box(p-AXIS*.23,Vector3(.293,.243,.015),BLACK)
	_bench.box(p+Vector3(0,.0,-.179),Vector3(.301,.255,.016),MAPLE)
	_bench.box(p+Vector3(0,.147,-.207),Vector3(.091,.027,.014),IRON)
	for s: float in [-1.,1.]:
		var pivot := p+Vector3(.116*s,-.129,.052)
		_bench.box(pivot+Vector3.UP*.118,Vector3(.021,.263,.032),CHERRY)
		_bench.box(pivot+Vector3(.0,.123,.018),Vector3(.012,.22,.006),GOLD)
		_bench.box(pivot+Vector3(.0,.121,.023),Vector3(.004,.143,.005),IRON)
		_bench.tube(pivot+Vector3(.0,.149,.013),pivot+Vector3(.0,.149,.033),.009,GOLD)
		var rear := p+Vector3(.151*s,.0,-.155)
		_bench.box(rear,Vector3(.021,.29,.031),RUSSET)
		_bench.box(rear+AXIS*.017,Vector3(.017,.287,.004),GOLD)
		for h: float in [-.127,.0,.127]:
			_bench.tube(rear+Vector3(.0,h,.019),rear+Vector3(.0,h,.024),.0056,IRON)
	# Stiff corners meet along the diagonal, not as overlapping boxes.
	for j in 26:
		var u := float(j)/26.
		var v := float(j+1)/26.
		var radii := Vector2(.141,.118).lerp(Vector2(.108,.093),u)
		var ends := Vector2(.141,.118).lerp(Vector2(.108,.093),v)
		var a := p-AXIS*(.173-.222*u)
		var b := p-AXIS*(.173-.222*v)
		if j%2==0:
			radii -= Vector2.ONE*.013
		else:
			ends -= Vector2.ONE*.013
		for s: float in [-1,1]:
			var x := Vector3.RIGHT*s*radii.x
			var y := Vector3.UP*s*radii.y
			var x2 := Vector3.RIGHT*s*ends.x
			var y2 := Vector3.UP*s*ends.y
			_bench.face(a+x-y,a+x+y,b+x2+y2,b+x2-y2,FOLD)
			_bench.face(a+y+x,a+y-x,b+y2-x2,b+y2+x2,FOLD)
	_bench.box(p+AXIS*.055,Vector3(.219,.2,.025),RUSSET)
	_bench.box(p+AXIS*.069,Vector3(.196,.18,.005),CHERRY)
	_bench.box(p+AXIS*.073,Vector3(.18,.169,.005),IRON)
	for s: float in [-1,1]:
		for t: float in [-1,1]:
			var spot := p+Vector3(.08*s,.074*t,.076)
			_bench.tube(spot,spot+AXIS*.0024,.0056,GOLD)
			_bench.box(spot+AXIS*.0025,Vector3(.008,.0011,.0006),IRON,Basis(AXIS,s*.47))
		_bench.box(p+Vector3(.0,.094*s,.072),Vector3(.216,.0045,.004),MAPLE)
	# Focusing screw, lock and handle.
	var axle := p+Vector3(.0,-.137,.083)
	_bench.tube(axle-Vector3.RIGHT*.145,axle+Vector3.RIGHT*.145,.0058,GOLD)
	for s: float in [-1.,1.]:
		_bench.tube(axle+Vector3.RIGHT*.12*s,axle+Vector3.RIGHT*.14*s,.017,IRON)
		_bench.tube(axle+Vector3.RIGHT*.139*s,axle+Vector3.RIGHT*.144*s,.0145,GOLD)
	# The toy is perched on the camera's travelling crosspiece.
	_bench.box(p+Vector3(.0,.119,.045),Vector3(.254,.017,.043),CHERRY)
	_bench.tube(p+Vector3(.0,.127,.031),p+Vector3(.0,.146,.031),.018,BRONZE)
	_bench.tube(p+Vector3(.0,.143,.018),p+Vector3(.0,.143,.049),.008,GOLD)


func _objective() -> void:
	var core := LENS-AXIS*.085
	# A stepped barrel, focusing ring and recessed front element.
	for row: Array in [[.0,.008,.077,BRONZE],[.008,.011,.073,GOLD],[.011,.036,.056,BRONZE],
			[.015,.019,.058,GOLD],[.022,.03,.06,IRON],[.036,.049,.063,GOLD],
			[.049,.056,.059,BRONZE],[.056,.059,.061,GOLD],[.059,.063,.058,IRON]]:
		_bench.tube(core+AXIS*row[0],core+AXIS*row[1],row[2],row[3],-1.,64)
	for i in 64:
		var a := TAU*i/64.
		var rim := Vector3(cos(a),sin(a),.0)
		var groove := core+rim*.063
		_bench.tube(groove+AXIS*.037,groove+AXIS*.048,.00148,BRONZE,-1.,7)
		var tick := core+rim*.069+AXIS*.0115
		_bench.box(tick,Vector3(.004 if i%4==0 else .002,.0013,.0009),IRON,Basis(AXIS,a))
	# Glass and shutter behind a real annular lip with an inner bevel.
	var glass := MeshInstance3D.new()
	glass.name = "CoatedGlass"
	var surface := SphereMesh.new()
	surface.radius = .038
	surface.height = .076
	glass.mesh = surface
	glass.position = LENS-AXIS*.019
	glass.scale.z = .143
	var coat := ShaderMaterial.new()
	coat.shader = Shader.new()
	coat.shader.code = GLASS
	glass.material_override = coat
	add_child(glass)
	for i in 92:
		var a := TAU*i/92.
		var b := TAU*(i+1)/92.
		var v := Vector3(cos(a),sin(a),.0)
		var w := Vector3(cos(b),sin(b),.0)
		var back := LENS-AXIS*.022
		_bench.face(back+v*.056,back+w*.056,LENS+w*.054,LENS+v*.054,BRONZE)
		_bench.face(LENS+v*.054,LENS+w*.054,LENS+w*.05,LENS+v*.05,GOLD)
		_bench.face(LENS+v*.05,LENS+w*.05,LENS+w*.039,LENS+v*.039,IRON)
		_bench.face(LENS+v*.039,LENS+w*.039,back+w*.036,back+v*.036,BLACK)
		if i%2==0:
			var tick := LENS+v*.046
			_bench.box(tick,Vector3(.0033 if i%6==0 else .0012,.00093,.00065),INLAY,Basis(AXIS,a))


const GLASS := """
shader_type spatial;
varying vec2 point;
void vertex(){point=VERTEX.xy/.038;}
void fragment(){
	vec2 q=point;
	float d=length(q);
	float edge=smoothstep(.57,.98,d);
	float sky=smoothstep(.04,.44,q.y+.12*q.x+.38*d*d);
	vec3 paint=mix(vec3(.006,.009,.017),vec3(.039,.109,.115),sky);
	paint+=vec3(.065,.022,.045)*edge;
	float halo=1.-smoothstep(.0,.064,abs(d-.8));
	paint+=vec3(.043,.026,.076)*halo;
	float shine=1.-smoothstep(.14,.28,length((q-vec2(-.39,.51))*vec2(.72,1.8)));
	shine+=.73*(1.-smoothstep(.03,.07,length(q-vec2(-.16,.33))));
	paint+=shine*vec3(.31,.36,.33);
	ALBEDO=paint;
	EMISSION=paint*.59;
	ROUGHNESS=.21;
	SPECULAR=.49;
}
"""


func _cable() -> void:
	var at := LENS+Vector3(-.052,-.026,-.058)
	var start := at+Vector3(-.034,-.012,.0)
	var end := RELEASE-Vector3.UP*.126
	_bench.tube(at,start,.0063,GOLD)
	var path: Array[Vector3] = []
	for i in 43:
		var f := i/42.
		var p := start.bezier_interpolate(start+Vector3(-.164,-.086,.081),
				end+Vector3(.036,-.465,.037),end,f)
		path.append(p)
	_bench.wire(path,.0034,BLACK)
	_bench.tube(end,end+Vector3.UP*.038,.006,BRONZE,.012)
	_bench.tube(end+Vector3.UP*.031,end+Vector3.UP*.1,.012,IRON)
	for i in 16:
		var band := end+Vector3.UP*(.028+.0042*i)
		_bench.tube(band,band+Vector3.UP*.0017,.0127,BRONZE)
	_bench.tube(end+Vector3.UP*.094,end+Vector3.UP*.102,.018,GOLD,-1.,26)


func _release() -> void:
	add_child(_button)
	_bench.begin()
	_bench.tube(Vector3.DOWN*.039,Vector3.DOWN*.004,.004,NICKEL)
	_bench.tube(Vector3.DOWN*.009,Vector3.DOWN*.002,.013,GOLD)
	_bench.egg(Vector3.DOWN*.002,Vector3(.011,.005,.011),RED)
	_bench.end(_button,"CablePlunger")
	for i in 6:
		var blade := Node3D.new()
		add_child(blade)
		_blades.append(blade)
		_bench.begin()
		_bench.box(Vector3(.018,0,0),Vector3(.039,.042,.00033),IRON)
		_bench.end(blade,"Shutter")

func _bird_toy() -> void:
	add_child(_lever)
	_lever.position = Vector3(LENS.x,LEVER.y,LEVER.z)
	_bench.begin()
	_bench.box(Vector3(-.092,.0,.0),Vector3(.191,.006,.012),BRONZE)
	_bench.egg(Vector3(-.188,.005,.0),Vector3(.015,.008,.012),RED)
	_bench.end(_lever,"Lift")
	add_child(_bird)
	make_tit(_bench,_bird,_wings)


# The camera and the wind-up toy share the same carving.
static func make_tit(bench: Joinery, body: Node3D, wings: Array[Node3D]) -> void:
	bench.begin()
	var bottom := Vector3.DOWN*.039
	bench.tube(bottom-Vector3.UP*.04,bottom,.0056,GOLD)
	bench.tube(bottom-Vector3.UP*.003,bottom+Vector3.UP*.002,.024,MAPLE)
	bench.egg(Vector3(.003,.0,.0),Vector3(.052,.031,.029),HONEY,Vector3(.0,.0,-.17),28)
	bench.egg(Vector3(.007,.009,.0),Vector3(.05,.024,.027),BLUE,Vector3(.0,.0,-.17),26)
	bench.egg(Vector3(-.031,.02,.0),Vector3(.03,.029,.026),DARK,Vector3.ZERO,26)
	bench.tube(Vector3(-.057,.018,.0),Vector3(-.08,.016,.0),.0098,MAPLE,.00058)
	bench.tube(Vector3(-.056,.016,.0),Vector3(-.077,.011,.0),.0056,CHERRY,.0004)
	for s: float in [-1,1]:
		var cheek := Vector3(-.036,.016,.019*s)
		bench.egg(cheek,Vector3(.016,.01,.0068),INLAY,Vector3(.0,.24*s,-.11))
		var eye := Vector3(-.043,.026,.021*s)
		bench.egg(eye,Vector3.ONE*.0057,MAPLE)
		bench.egg(eye+Vector3(-.0006,.0001,.0011*s),Vector3.ONE*.005,BLACK)
		bench.egg(eye+Vector3(-.003,.002,.005*s),Vector3.ONE*.0011,INLAY)
		var ankle := Vector3(.001,-.038,.009*s)
		bench.tube(ankle,ankle+Vector3(-.007,.019,.0),.0025,RUSSET)
		bench.tube(ankle,ankle+Vector3(-.016,.0,.003*s),.0022,BRONZE,.0012)
	for j in 5:
		var y := (j-2.)*.0062
		bench.egg(Vector3(.059,.007,y),Vector3(.043,.0052,.006),DARK if j%2==0 else BLUE,
			Vector3(.0,-y*19.,.244),14)
	bench.end(body,"CarvedTit")
	for s: float in [-1.,1.]:
		var wing := Node3D.new()
		body.add_child(wing)
		wings.append(wing)
		wing.position = Vector3(-.009,.013,.021*s)
		bench.begin()
		bench.egg(Vector3(.018,-.012,.003*s),Vector3(.031,.017,.0078),BLUE,Vector3(0,0,-.34))
		for j in 5:
			var a := -.25-.212*j
			var feather := Vector3(cos(a),sin(a),.0)
			var mid := Vector3(.011,-.008,.004*s)+feather*.025
			bench.egg(mid,Vector3(.032-.002*j,.0069,.0046),DARK if j%2==0 else BLUE,Vector3(.0,.0,a),16)
			var mark := mid-feather*.006+Vector3(.0,.0,.005*s)
			bench.egg(mark,Vector3(.004,.003,.0015),INLAY,Vector3(.0,.0,a),12)
		bench.end(wing,"Wing")


# The leg rig keeps both feet planted. The wrist positions come from the
# lever and plunger rather than from independent arm animations.
class Pavel extends Friends.Sitter:
	const FLANNEL := Color(.478,.371,.244,.44)
	const HEM := Color(.325,.224,.128,.44)
	const WALNUT := Color(.147,.066,.032,.42)
	const VEST := Color(.094,.067,.053,.41)
	const FELT := Color(.21,.149,.106,.42)
	const STRAP := Color(.053,.028,.017,.59)
	const COPPER := Color(.481,.217,.063,.95)
	const INK := Color(.103,.017,.009,.44)
	const GRIP := Basis(Vector3.DOWN,Vector3.LEFT,Vector3.FORWARD)
	var _left := Hand.new()
	var _thimble := Vector3.ZERO

	func prepare_actor(quality: int) -> void:
		build(quality)
		_head.name = "Pavel"
		_chest.name = "Waistcoat"
		# This sitter uses a cable release. The spare apple rig never builds
		# its subtree, so its unattached mount also needs releasing.
		apple_hand._mount.free()
		apple_hand.free()
		_left.mount(self)
		_left.sleeve.hide()
		_left.tint_skin(Color("be8b6a"),.78,.11)
		_left.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_left.pose(Vector4(.0,.91,.915,.873),.27,.05)
		var index := _left.wrist.get_bone_pose(1)*_left.wrist.get_bone_pose(2)*_left.wrist.get_bone_pose(3)
		_thimble = index*(Vector3.FORWARD*.017)

	func _cut(rows: Array, cloth: Color, folds := .0, steps := 32, at := Transform3D.IDENTITY) -> void:
		if cloth==SHIRT:
			cloth = FLANNEL
		elif cloth==SEAM:
			cloth = STRAP
		elif cloth==WELT:
			cloth = HEM
		super(rows,cloth,folds,steps,at)

	func _hair() -> void:
		var carving := Portrait.Carving.new()
		var features := _head.get_child(0) as MeshInstance3D
		var profile: Array = Shape.SECTIONS.Head.duplicate(true)
		# Taper the underside into the independent collar during a lean.
		profile[0] = [-.154,.053,.056,.012]
		profile[1] = [-.112,.043,.049,.008]
		features.mesh = carving.build(profile,0)
		Portrait.bind_skin(_face, Portrait.Cast.SOLDIER, "pavel")
		Portrait.Cornea.track(_head,_face)
		_face.set_shader_parameter(Portrait.Acting.TRAVEL,7.9)
		Hair.new().stage(_head,Hair.Style.CAP,Color(.094,.047,.021),_detail)
		_face.shader.code = FACE.replace("2.694*u*u","2.26*u*u").replace(".0087+",".0121+").replace(
				"vec3(.356,.347,.319)","vec3(.079,.042,.024)").replace(
				"vec3(.082,.152,.172)","vec3(.123,.067,.028)").replace("front*shade","front*.43*shade")
		_start()
		# Soft cap, stitched band and a short dark peak.
		var slant := Transform3D(Basis.from_euler(Vector3(-.096,.048,.077)),Vector3(.0,.0,-.004))
		_cut([[.062,.083,.086,.009],[.064,.108,.122,.006],[.07,.116,.13,.0],
			[.081,.128,.143,-.008],[.099,.129,.143,-.012],[.123,.113,.126,-.007],
			[.14,.093,.092,.002],[.151,.053,.06,.008],[.155,.001,.001,.006]],FELT,.42,62,slant)
		_cut([[.061,.108,.118,.004],[.065,.111,.121,.005],[.077,.113,.127,.006]],
			STRAP,.18,58,slant)
		_cut([[.07,.014,.026,-.074],[.072,.106,.093,-.074],[.076,.105,.093,-.074],
			[.083,.024,.021,-.077]],WALNUT,.126,62,slant)
		_cut([[.153,.008,.008,.006],[.159,.006,.006,.006],[.16,.0,.0,.006]],STRAP,.0,18,slant)
		for s: float in [-1,1]:
			for i in 36:
				var u := i/35.
				var x := s*(.001+.032*u)
				var y := -.022-.004*u+.0017*cos(2.4*u)
				var root := Vector3(x,y,.001*carving._depth(x*1000.,y*1000.)-.001)
				var end_x := x+s*(.006+.002*u)
				var end_y := y-.0097+.005*u*u-.0007*sin(i*1.34)
				var tip := Vector3(end_x,end_y,.001*carving._depth(end_x*1000.,end_y*1000.)-.005)
				_cord(root,tip,.0027-.0013*u,Color(.071+.014*sin(4.32*i),.036,.016,.43))
		_finish(_head)

	func _clothes() -> void:
		_start()
		_cut([[-.055,.191,.17,0],[-.045,.189,.168,.002],[.034,.188,.161,.0],
			[.077,.191,.161,.005],[.154,.187,.153,.008],[.236,.195,.152,.003],
			[.341,.208,.16,.0],[.399,.218,.153,-.004],[.434,.216,.139,-.004],
			[.469,.199,.122,-.006],[.495,.151,.09,-.006],[.502,.056,.073,.012]],
			VEST,.58,54)
		_cut([[.469,.057,.051,.023],[.51,.044,.042,.016],[.544,.023,.024,.018]],SKIN,.03,36)
		_cut([[.483,.089,.092,.008],[.518,.08,.079,.011],[.537,.066,.071,.015]],FLANNEL,.091,40)
		_panel(Vector3(-.011,.252,.166),Vector3(.011,.252,.166),Vector3(-.099,.398,.143),
				Vector3(.099,.398,.143),FLANNEL,.026)
		_panel(Vector3(-.099,.398,.143),Vector3(.099,.398,.143),Vector3(-.042,.515,.102),
				Vector3(.042,.515,.102),FLANNEL,.027)
		# Folded collar, claret tie and a thin watch chain.
		for s: float in [-1,1]:
			var p := Vector3(.009*s,.241,.166)
			var q := Vector3(.113*s,.409,.143)
			var h := Vector3(.072*s,.506,.089)
			_cord(p,q,.0051,WALNUT)
			_cord(q,h,.0051,WALNUT)
			var a := Vector3(.052*s,.408,.175)
			var b := Vector3(.085*s,.486,.129)
			var c := Vector3(.017*s,.524,.116)
			if s>0.:
				_panel(a,a+Vector3.RIGHT*.004,c,b,FLANNEL,.004)
			else:
				_panel(a-Vector3.RIGHT*.004,a,b,c,FLANNEL,.004)
			_cord(a,c,.0014,HEM)
			_cord(a,b,.0016,HEM)
			var pocket := Vector3(.068*s,.105,.157)
			var seam := Vector3(.157*s,.118,.098)
			_panel(pocket,seam,pocket+Vector3.UP*.016,seam+Vector3.UP*.016,WALNUT,.013)
		_cut([[.257,.003,.004,.176],[.301,.026,.004,.189],[.396,.023,.005,.177],
			[.453,.015,.006,.155],[.462,.021,.012,.155],[.484,.024,.013,.15],
			[.491,.019,.009,.147],[.492,.0,.0,.147]],INK,.084,29)
		for i in 5:
			_stud(Vector3(.0,.22-i*.055,.167),.0076)
		var prev := Vector3(.0,.162,.174)
		for i in range(1,29):
			var u := i/28.
			var p := Vector3(.104*u,.162-.138*u+.094*u*u,.174-.03*u*u)
			_cord(prev,p,.00185,COPPER if i%2 else WALNUT)
			prev = p
		_finish(_chest)

	func _grip(button: Vector3) -> void:
		var rest := RELEASE-position
		var wrist := rest+Vector3(-.029,-.051,-.082)
		_right.wrist.transform = Transform3D(GRIP*Basis.from_scale(Vector3.ONE*1.14),wrist)
		_right.pose(Vector4(.757,.769,.784,.813),.0,.07)
		# Aim all three joints at the plunger. Thumb travel and shutter
		# travel are functions of the same input, including a partial press.
		var p := _right.wrist.transform*(Hand.BASE[4]*.001)
		var parent := GRIP
		var joints := [rest+Vector3(-.022,-.003,-.04),button-position+Vector3(-.01,.01,-.02),
				button-position+Vector3(.002,.009,.005)]
		for i in 3:
			var ray := p.direction_to(joints[i])
			var aim := Basis.looking_at(ray,Vector3.LEFT)
			_right.wrist.set_bone_pose_rotation(13+i,(parent.inverse()*aim).get_rotation_quaternion())
			p += ray*Hand.LENGTH[4][i]*.00114
			parent = aim
		_right.touch_oval(_right.wrist.transform.affine_inverse()*(button-position),Vector3.ONE*.008,1.)
		_reach(0,wrist)

	func act(t: float, peek: float, lift: float, button: Vector3, pin: Vector3, mouth: float, still: bool) -> void:
		var smile := smoothstep(.16,1.,peek)*(.678+.275*lift)
		var bend := sin(PI*peek)
		var breathe := _sample103(t,mouth,smile,Vector3(.178,.97,.266),still,false,3.54,.18+.18*bend)
		_hips.position = Vector3(.103,.888,.353).lerp(Vector3(-.032,.951,.47),peek)
		_knees(.0)
		_chest.position = _hips.position+Vector3(.0,.0028*breathe,-.036*bend)
		_chest.rotation = Vector3(.805-.57*peek+.005*breathe,.24-.181*peek,
				-.075+.311*peek+.072*bend)
		_head.position = _chest.transform*Vector3(.0,.633,.015)
		var yaw := .022+.097*peek+.261*lift+.018*sin(1.61*t)
		var tilt := .063+.064*peek+.026*mouth-.057*lift+.011*sin(1.21*t)
		var roll := .017-.087*peek+.037*lift+.015*sin(1.72*t)
		_head.basis = Basis.from_euler(Vector3(tilt,yaw,roll))*Basis(Vector3.UP,PI)
		_head.scale = Vector3(.899,.96,.96)
		Hair.move_locks(_head,t,still,.78)
		preload("res://src/rendering/throat97.gd").bind_pose(_face,_head,_chest,Vector3(.0,.481,.018),.059,.061,.074)
		_face.set_shader_parameter(&"glance",Vector2(-.37*peek-1.96*lift+.14*sin(3.2*t),-.21))
		_grip(button)
		var raise := smoothstep(.09,.92,peek)
		var point := Vector3(.001,1.173,-.195).lerp(pin,raise)+Vector3(-.131,.0,-.025)*bend
		var direction := Vector3(.26,.967,.14).normalized()
		var base := Basis.looking_at(direction,Vector3.BACK)*Basis.from_scale(Vector3(-1.14,1.14,1.14))
		var wrist := point-position-base*_thimble
		_left.wrist.transform = Transform3D(base,wrist)
		_left.touch_oval(_left.wrist.transform.affine_inverse()*(pin-position),Vector3.ONE*.005,raise)
		_reach(1,wrist)
