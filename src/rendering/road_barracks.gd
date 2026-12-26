extends Node3D
## A fictional transit camp on Kolya's road. The testimonies collected in
## Bryansk describe reused stores, four tiers of bunks and a double perimeter.
## They do not establish the layout of these buildings or a route to them.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const Fencing := preload("res://src/rendering/fence_motion.gd")
const Rain := preload("res://src/rendering/road_wear.gd")
const LINES := [-92., -102., -112.]
const WIRE := Color(.16, .15, .12, .48)
const NAIL := Color(.063, .056, .044, .48)
const SOOT := Color(.019, .017, .015, .73)
const CLOTH := Color(.082, .076, .067, .73)
const FACE := Color(.235, .195, .152, .73)
const IRON := """
shader_type spatial;
render_mode cull_disabled;
uniform float bow = 0.02;
void vertex() {
	// Keep the ties and tips on the same core. Both ends are pinned.
	VERTEX.y -= UV.x * (bow + .009 * sin(13.*VERTEX.x)) * (.63+.37*UV.y);
}
void fragment() {
	float iron = COLOR.r;
	ALBEDO = vec3(.83*iron);
	METALLIC = .55;
	ROUGHNESS = .47;
	EMISSION = vec3(.34*iron);
}
"""
const DAMP := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D plank : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 p;
void vertex() { p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
	vec2 wall=vec2(p.x*.87+p.z, p.y+.13*p.x);
	vec3 fog=texture(weather,wall*vec2(.153,.039)).rgb;
	float marks=texture(weather,wall*vec2(1.7,.135)).g;
	float rain=smoothstep(.35,.76,.53*fog.r+.47*marks);
	float strip=smoothstep(.02,.84,p.y-.17*fog.g-.14*marks);
	float metal=step(.4,COLOR.a)*(1.-step(.59,COLOR.a));
	float wood=1.-step(.4,COLOR.a);
	float glass=step(.84,COLOR.a);
	vec2 uv=abs(fract(UV*vec2(.53,2.1))*2.-1.);
	float grain=texture(plank,vec2(.017,.048)+vec2(.093,.77)*uv.yx).r;
	vec3 albedo=COLOR.rgb*mix(1.,clamp(.19+2.32*grain,.6,1.52),wood);
	albedo*=mix(.53,1.,strip)*(1.-.33*rain);
	ALBEDO=albedo;
	METALLIC=.49*metal;
	ROUGHNESS=clamp(.83-.18*rain-.16*(1.-strip)-.27*metal-.31*glass,.22,.91);
	SPECULAR=.26;
	// Recessed windows pick up the sky, with no lamp added to the search.
	EMISSION=albedo*(.104+.076*metal+.31*glass);
}
"""

static var _hulls := {}
var _old: Array[CSGBox3D] = []
var _shadows: Array[int] = []
var _craft: Joinery
var _rng := RandomNumberGenerator.new()


func attach(level: Node3D) -> void:
	name = "RoadBarracks"
	level.add_child(self)
	# Keep every body, sight test, sound wall and light shadow in place.
	# FenceMotion still animates the outer strands on the original pins.
	for piece in level.get_node("Layout/Camp").get_children():
		var box := piece as CSGBox3D
		if box and box.use_collision and (box.size.is_equal_approx(Vector3(5,2.6,8))
				or box.size.is_equal_approx(Vector3(.14,2.6,.14))):
			_old.append(box)
			_shadows.append(box.cast_shadow)
	GameState.settings_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = GameState.flag("scenery")
	if visible and get_child_count() == 0:
		_build()
	for i in _old.size():
		if visible:
			_old[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		else:
			_old[i].cast_shadow = _shadows[i] as GeometryInstance3D.ShadowCastingSetting


func _exit_tree() -> void:
	for i in _old.size():
		if is_instance_valid(_old[i]):
			_old[i].cast_shadow = _shadows[i] as GeometryInstance3D.ShadowCastingSetting


func _build() -> void:
	if _hulls.is_empty():
		_craft = Joinery.new()
		_craft.fine = false
		_craft.finish.shader = Shader.new()
		_craft.finish.shader.code = DAMP
		_craft.finish.set_shader_parameter("plank", preload("res://assets/textures/pbr/board/albedo.png"))
		_craft.finish.set_shader_parameter("weather", Rain.noise_tile())
		_rng.seed = 6121942
		for i in 3:
			_craft.begin()
			_store(i)
			_hulls["Warehouse%d"%i] = _craft.surface.commit()
		_craft.begin()
		_fences()
		_hulls["Pins"] = _craft.surface.commit()
		_craft = null
	for i in 3:
		var key := "Warehouse%d"%i
		_mesh(key, _hulls[key], Vector3(-10,0,LINES[i]), 82.)
	_mesh("Pins", _hulls.Pins, Vector3.ZERO, 59.)
	var inner := Node3D.new()
	inner.name = "InnerWire"
	add_child(inner)
	var tie := ShaderMaterial.new()
	tie.shader = Shader.new()
	tie.shader.code = IRON
	var slack := tie.duplicate() as ShaderMaterial
	slack.set_shader_parameter("bow", .106)
	for points in _runs(true):
		for j in points.size()-1:
			var a: Vector3 = points[j]
			var b: Vector3 = points[j+1]
			var span := Fencing._form(PackedFloat32Array([.28,.85,1.89,2.20]),a.distance_to(b))
			var item := _mesh("Bay%d"%inner.get_child_count(), span, (a+b)*.5, 37., inner)
			item.material_override = slack if j%5==1 else tie
			item.rotation.y = PI*.5 if is_equal_approx(a.x,b.x) else 0.


func _mesh(label: String, mesh: ArrayMesh, at: Vector3, sight: float, parent: Node = self) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.position = at
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	piece.visibility_range_end = sight
	piece.visibility_range_end_margin = 3.
	parent.add_child(piece)
	return piece


func _tone(value: float, zone := .22) -> Color:
	return Color(value, value*.916, value*.79, zone)


func _wood(value := .176) -> Color:
	return _tone(value*_rng.randf_range(.8,1.15))


func _store(index: int) -> void:
	var centre := [.04,-1.15,-.09][index] as float
	var gate := 1.36
	# Rough slab on a brick plinth. The front opening faces the road (+X).
	_craft.box(Vector3(0,.038,0), Vector3(4.99,.092,7.99), _tone(.124,.65))
	_craft.box(Vector3(-2.436,1.626,0), Vector3(.112,3.184,7.927), SOOT)
	_craft.box(Vector3(0,3.23,0), Vector3(4.89,.12,7.84), SOOT)
	for side: float in [-1,1]:
		var edge := 3.94*side
		_craft.box(Vector3(-.04,1.64,edge),Vector3(4.82,3.18,.096),SOOT)
		for j in 17:
			var h := .162+.183*j
			_craft.box(Vector3(0,h,edge+.042*side),Vector3(4.925,.18,.034),_wood(.151))
		for j in 8:
			var extent := 2.48-.298*j
			_craft.box(Vector3(.0,3.245+.166*j,edge),Vector3(2.*extent,.164,.061),_wood(.142))
		for x: float in [-2.41, -.77, .77, 2.41]:
			_craft.box(Vector3(x,1.62,edge+side*.082), Vector3(.115,3.23,.094),_wood(.116))
		var start := centre+gate*side
		var distance := absf(edge-start)
		var mid := (edge+start)*.5
		_craft.box(Vector3(2.346,1.666,mid),Vector3(.1,3.12,distance),SOOT)
		_craft.box(Vector3(2.423,.15,mid),Vector3(.151,.29,distance),_tone(.153,.66))
		for j in ceili(distance/.46):
			var z := start+side*(.223+.46*j)
			if absf(z) < 3.86:
				_craft.box(Vector3(2.493,.158,z),Vector3(.022,.247,.444),_tone(_rng.randf_range(.15,.23),.63))
		for j in 16:
			var h := .387+.181*j
			var notch := .021 if index==2 and j==4 else .005
			_craft.box(Vector3(2.419,h,mid),Vector3(.056,.181-notch,distance),_wood(),Basis(Vector3.BACK,-.046))
		for z in [edge, start]:
			_craft.box(Vector3(2.428,1.64,z),Vector3(.159,3.229,.136),_wood(.116))
		if distance > 1.92:
			_window(mid, index == 1 or side < 0.)
		_craft.rail(Vector3(2.473,.43,edge-side*.143),
				Vector3(2.473,1.531,start+side*.09),.056,.128,_wood(.13))
		_craft.box(Vector3(2.445,.315,mid),Vector3(.123,.107,distance),_wood(.108))
		_door(index,side,start,gate)
		_craft.box(Vector3(1.967,3.096,edge),Vector3(.86,.153,.144),_wood(.122))
		_craft.box(Vector3(-2.15,3.096,edge),Vector3(.63,.153,.144),_wood(.122))
	_craft.box(Vector3(2.425,3.03,centre),Vector3(.151,.298,2.*gate+.15),_wood(.167))
	_craft.box(Vector3(2.427,.126,centre),Vector3(.151,.089,2.*gate),_wood(.235))
	_craft.box(Vector3(2.416,3.178,0),Vector3(.168,.149,7.875),_wood(.134))
	_roof()
	_bunks(centre,index)


func _window(z: float, broken: bool) -> void:
	var y := 2.26
	_craft.box(Vector3(2.46,y,z),Vector3(.04,.972,1.458),SOOT)
	for j in 4:
		for i in 2:
			if broken and (j+2*i)%3==0:
				continue
			var shade := .29 if i==1 else .185
			var colour := _tone(shade*_rng.randf_range(.72,1.14),.91)
			_craft.box(Vector3(2.481,y+(i-.5)*.406,z+(j-1.5)*.327),Vector3(.013,.388,.303),colour)
	for i in 5:
		var w := .065 if i%2==0 else .024
		_craft.box(Vector3(2.514,y,z+(i-2)*.327),Vector3(.057,.893,w),_wood(.106))
	for row in 3:
		_craft.box(Vector3(2.522,y+(row-1)*.409,z),Vector3(.066,.06,1.386),_wood(.136))
	_craft.box(Vector3(2.539,y-.481,z),Vector3(.164,.079,1.535),_wood(.184))
	if broken:
		_craft.rail(Vector3(2.58,y-.28,z-.756),Vector3(2.58,y+.14,z+.715),.041,.131,_wood(.122))
	for i in 3:
		_craft.tube(Vector3(2.59,y-.447,z+(i-1)*.392),
				Vector3(2.59,y+.469,z+(i-1)*.392),.013,NAIL,-1.,6)


func _door(index: int, side: float, hinge: float, reach: float) -> void:
	# Splay the leaves inward so the alley by the wire stays open.
	var angle := 1.24 if side < 0 else .98
	if index == 0:
		angle = 1.12 if side > 0 else .36
	if index == 1:
		angle = .16 if side < 0 else .47
	var swing := Basis(Vector3.UP,angle*side)
	var corner := Vector3(2.366,.155,hinge)
	for j in 9:
		var w := reach/9.
		var at := corner + swing*Vector3(0,1.353,-side*w*(.5+j))
		_craft.box(at,Vector3(.067,2.683,w-.004),_wood(.15),swing)
	for height in [.327,1.367,2.34]:
		var rail := corner+swing*Vector3(.067,height,-side*reach*.5)
		_craft.box(rail,Vector3(.071,.153,reach-.036),_wood(.11),swing)
		var bar := corner+swing*Vector3(.113,height,-side*.41)
		_craft.box(bar,Vector3(.02,.062,.82),NAIL,swing)
		for j in 3:
			var spot := bar+swing*Vector3(.014,.0,-side*(j-1)*.307)
			_craft.tube(spot,spot+.018*swing.x,.021,WIRE,-1.,7)
		var pivot := corner+swing*Vector3(.107,height,0)
		_craft.tube(pivot-Vector3.UP*.14,pivot+Vector3.UP*.14,.028,NAIL,-1.,8)
	for offset in [.43,1.47]:
		_craft.rail(corner+swing*Vector3(.068,offset,-side*.07),
				corner+swing*Vector3(.068,offset+.803,-side*(reach-.12)),.062,.116,_wood(.13))
	var latch := corner+swing*Vector3(.147,1.226,-side*1.231)
	_craft.tube(latch,latch+Vector3.UP*.25,.017,WIRE,-1.,6)
	for end: float in [0.,.25]:
		var at := latch+Vector3.UP*end
		_craft.tube(at,at-swing.x*.113,.014,WIRE,-1.,6)


func _roof() -> void:
	for side: float in [-1,1]:
		var slope := Basis(Vector3.BACK,-side*.48)
		var span := 3.043
		for j in 12:
			var z := (j-5.5)*.703
			var length := span
			var line := Vector3(0,4.545,z)
			var mid := line+slope*Vector3(side*length*.5,0,0)
			_craft.box(mid,Vector3(length,.077,.71),_tone(_rng.randf_range(.073,.135),.48),slope)
			var crimp := mid+slope*Vector3(0,.048,.348)
			_craft.box(crimp,Vector3(length,.045,.02),_tone(.209,.46),slope)
			_craft.box(mid-slope.y*.093,Vector3(length,.131,.086),_wood(.12),slope)
			var toe := line+slope*Vector3(side*length,-.061,0)
			_craft.box(toe,Vector3(.048,.151,.702),_wood(.11))
		for gable in [-4.18,4.18]:
			var p := Vector3(0,4.487,gable)+slope*Vector3(side*1.486,0,0)
			_craft.box(p,Vector3(3.018,.162,.09),_wood(.195),slope)
	var cap := Vector3(0,4.576,4.241)
	_craft.tube(cap,Vector3(0,cap.y,-cap.z),.094,WIRE,-1.,10)


func _bunks(z: float, index: int) -> void:
	# Bare wood and scraps of bedding in a narrow shaft of reflected sky.
	var wall := Vector3(.637,1.542,z)
	_craft.box(wall,Vector3(.06,3.019,3.56),_tone(.081,.68))
	for i in 12:
		var p := wall+Vector3(.038,0,(i-5.5)*.274)
		_craft.box(p,Vector3(.021,2.96,.248),_tone(.103+.016*sin(i*1.43),.91))
	for post in [-1.52,1.52]:
		var p := Vector3(1.43,1.483,z+post)
		_craft.box(p,Vector3(.104,2.949,.105),_wood(.125))
		_craft.rail(p+Vector3(0,-1.32,0),p+Vector3(0,-.52,-post*.443),.061,.12,_wood(.108))
	for j in 4:
		var y := .235+j*.702
		var point := Vector3(1.049,y,z)
		for n in 5:
			var at := point+Vector3((n-2)*.165,0,0)
			_craft.box(at,Vector3(.161,.059,3.078),_wood(.179))
		_craft.box(point+Vector3(.388,-.038,.0),Vector3(.092,.082,3.159),_wood(.296))
		var direction := 1. if (index+j)%2==0 else -1.
		if j==2:
			_bundle(point+Vector3(.173,.072,-.357),direction)
		else:
			_resting(point+Vector3(.13,.129,-.291*direction),direction,j==1)
	# Ladder runs to the top tier.
	var offset := z-.862
	for side in [-.225,.225]:
		_craft.rail(Vector3(1.93,.11,offset+side),Vector3(1.515,2.74,offset+side),.053,.052,_wood(.199))
	for j in 8:
		_craft.box(Vector3(1.901-j*.049,.326+j*.318,offset),Vector3(.062,.04,.504),_wood(.227))


func _bundle(p: Vector3, d: float) -> void:
	for j in 9:
		var at := p+Vector3(.012*cos(j*.7),.018*sin(j*1.13),d*j*.083)
		_craft.egg(at,Vector3(.198,.069+.007*cos(j*.68),.086),_tone(.187+j*.003,.75),Vector3.ZERO,10)
	for side in [-1,1]:
		_craft.egg(p+Vector3(.16,-.089,d*(.411+side*.164)),Vector3(.083,.153,.174),CLOTH,
				Vector3(.2,.0,-.33),10)


func _resting(p: Vector3, d: float, raised: bool) -> void:
	var neck := p+Vector3(.029,.156 if raised else .038,d*.354)
	var head := neck+Vector3(.059,.057,d*.108)
	var trunk := p+Vector3(.018,.083 if raised else .031,d*.09)
	_craft.egg(trunk, Vector3(.189,.136,.346),CLOTH, Vector3(-d*.36 if raised else .0,.0,.0),13)
	_craft.egg(head,Vector3(.094,.117,.102),FACE,Vector3(.0,d*.25,.25),12)
	for side: float in [-1,1]:
		var eye := head+Vector3(.086,.025,d*.019+side*.031)
		_craft.egg(eye,Vector3(.008,.005,.019),SOOT,Vector3(.0,.123*d,.05),8)
	_craft.egg(head+Vector3(-.037,.057,0),Vector3(.098,.093,.117),SOOT,Vector3.ZERO,12)
	_craft.egg(head+Vector3(.086,.004,d*.026),Vector3(.021,.029,.021),FACE,Vector3.ZERO,8)
	var shoulder := neck+Vector3(.127,.003,-d*.15)
	var elbow := neck+Vector3(.174,-.087,d*.076)
	var wrist := neck+Vector3(.111,-.02,d*.228)
	_craft.tube(shoulder, elbow,.078,CLOTH,.057,8)
	_craft.tube(elbow,wrist,.059,CLOTH,.042,8)
	_craft.egg(wrist+Vector3(-.036,0,d*.02),Vector3(.072,.033,.052),FACE,Vector3.ZERO,9)
	# Roll the edge around the shoulders and knees, letting the loose side
	# of the blanket fall over the bunk. Keep a little shirt visible.
	var previous := PackedVector3Array()
	for i in 19:
		var row := PackedVector3Array()
		var t := i/18.
		var high := .191-.149*smoothstep(.43,1.,t)+.052*sin(t*4.8*PI+.08)
		if raised:
			high += .061*(1.-smoothstep(.0,.24,t))
		var span := .221-.069*t+.016*sin(14.*t)
		for j in 10:
			var u := 2.*j/9.-1.
			var ridge := .012*cos(u*9.+t*11.)+.011*sin(u*13.+t*14.)
			var rise := (high+.106)*pow(maxf(.0,1.-u*u),.47)-.1
			var q := p+Vector3(u*span,rise+ridge,d*(.25-t*1.41-.031*u*u))
			if j==9 and t>.25 and t<.69:
				q+=Vector3(.096,-.095+.025*cos(t*24.),0)
			row.append(q)
			if i>0 and j>0:
				var tone := _tone(.14+.016*sin(i*3.1+j*.31)+.052*float(i<3),.73)
				_craft.face(row[j-1],row[j],previous[j],previous[j-1],tone)
		previous = row
	_craft.egg(p-Vector3(0,.026,d*1.164),Vector3(.079,.081,.101),CLOTH,Vector3.ZERO,10)


func _runs(inner: bool) -> Array:
	var x := -5.65 if inner else -5.
	var start := -86.65 if inner else -86.
	var stop := -117.35 if inner else -118.
	var long := PackedVector3Array()
	if inner:
		# Keep one bay centred on the two men. No post against a face.
		for z in [-86.65,-89.3,-91.95,-94.6,-97.25,-99.9,-102.55,-105.2,
				-107.85,-110.5,-113.89,-117.35]:
			long.append(Vector3(x,0,z))
	else:
		for i in 13:
			long.append(Vector3(x,0,lerpf(start,stop,i/12.)))
	var rows := [long]
	for z in [start,stop]:
		var across := PackedVector3Array()
		for i in 4:
			across.append(Vector3(lerpf(x,-13.,i/3.),0,z))
		rows.append(across)
	return rows


func _fences() -> void:
	for inner in [false,true]:
		var lines := _runs(inner)
		for j in lines.size():
			var points: PackedVector3Array = lines[j]
			for i in points.size():
				if i==0 and j!=0:
					continue
				var p := points[i]
				var axis := Vector3.BACK if j==0 else Vector3.RIGHT
				_pin(p,axis,inner)
				if i==1 or i==points.size()-2:
					# Braces run within the perimeter, never into the path.
					var toward := 1. if i==1 else -1.
					if points.size()==4:
						toward *= -1.
					_craft.rail(p+Vector3.UP*1.95,p+toward*axis*.976,.084,.093,_wood(.13))
				if i>0 and (i+2*j)%4==0:
					_loose_end(p,axis,inner)


func _pin(p: Vector3, axis: Vector3, inner: bool) -> void:
	var top := _rng.randf_range(2.277,2.38) if inner else _rng.randf_range(2.381,2.439)
	var size := .118 if inner else .142
	var tilt := _rng.randf_range(-.036,.036)
	var half := p+Vector3.UP*top*.5
	_craft.box(half,Vector3(size,top,size),_wood(.148),Basis(Vector3.UP,tilt))
	_craft.box(p+Vector3.UP*.197,Vector3(size+.016,.394,size+.016),_wood(.088))
	_craft.box(p+Vector3.UP*top,Vector3(size,.016,size),_wood(.221),Basis(axis,tilt*2.))
	var marks := [.28,.85,1.89,2.20] if inner else [.5,1.1,1.7,2.3]
	for y: float in marks:
		var at := p+Vector3.UP*y
		_craft.box(at,Vector3(size+.012,.022,size+.012),WIRE,Basis(axis,tilt*3.))
		_craft.box(at+Vector3.UP*.031,Vector3(size+.009,.012,size+.009),NAIL)
		var spike := at+Vector3.RIGHT*(size*.56)
		_craft.tube(spike,spike+axis*.021+Vector3.UP*.057,.007,WIRE,.004,6)


func _loose_end(p: Vector3, axis: Vector3, inner: bool) -> void:
	var start := p+Vector3.UP*(2.2 if inner else 1.7)+Vector3.RIGHT*.087
	var from := start
	var depth := _rng.randf_range(.13,.41)
	for i in range(1,9):
		var u := i/8.
		var q := start+axis*(u*.476)+Vector3.RIGHT*(.034*sin(u*13.))
		q.y -= depth*u*u+.035*sin(16.*u)
		_craft.tube(from,q,.0059,WIRE,-1.,6)
		from = q
