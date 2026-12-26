extends Node3D
## Two crossings after the search. Flight to the forest and the forced
## removal of families are documented. The people, paths, clothes and timing
## here are fictional. No actor is an Enemy, an obstacle or a target.
const Studies := preload("res://src/rendering/study_props.gd")
const Cloth := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float edge = 1.;
void fragment() {
	// Dissolve only at the two distant edges of the street, behind cover.
	if(edge < 1. && fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00583)))) > edge) discard;
	float weave = sin(1383.*UV.x)*cos(1435.*UV.y);
	float nap = fract(52.982 * fract(dot(floor(UV*1860.),vec2(.06711,.00583))))-.5;
	float tint = COLOR.r*(.97+.026*weave+.145*nap);
	float grazing = 1.-abs(dot(NORMAL,VIEW));
	ALBEDO = vec3(tint);
	EMISSION = vec3(tint*(.031+.15*grazing*grazing*grazing));
	ROUGHNESS = .91;
}
"""
const BONE_NAMES := ["Back", "Head", "Load", "UpperArmL", "ForearmL", "UpperArmR", "ForearmR",
		"ThighL", "ShinL", "ShoeL", "ThighR", "ShinR", "ShoeR"]
const SPEED := 1.73
const SLOW := 1.29
const EAST := -PI*.5
# Family members 2 and 3 share a hand, not a stride. Other members have
# deliberately different pacing and responsibilities for their hands.
enum Role { ESCORT, KERCHIEF, MOTHER, CHILD, GRANDFATHER, BUNDLE, REAR, FLEEING, YOUTH, LAST }
const OFFSET: Array[float] = [3.74,2.38,.94,.71,-.54,-2.16,-3.69]
const LANE: Array[float] = [.41,-.09,-.34,.34,-.13,.14,-.47]
const HEIGHT: Array[float] = [1.075,.967,.989,.689,.997,.928,1.052,.96,.784,.973]
const CLOTHES: Array[float] = [.061,.157,.089,.29,.12,.171,.072,.118,.185,.228]
const SHAWL: Array[float] = [.065,.71,.46,.165,.081,.217,.063,.68,.076,.368]
const RUSH: Array[float] = [3.39,3.54,3.21]
const DELAY: Array[float] = [2.77,3.63,4.27]
const REED := Color(.049,.049,.049)
const SOLE := Color(.024,.024,.024)
const SKIN := Color(.371,.371,.371)
const STATIC_END := 54.3
static var _patterns: Dictionary = {}
var _people: Array[Walker] = []
var _crossers: Array[CharacterBody3D] = []
var _cloth := Shader.new()
var _tier := -1
var _elapsed := -1.


func attach(level: LevelBase) -> void:
	name = "VillagePeople"
	_crossers.append(level.player)
	for key in ["SoldierRoad","Shepherd","Feldgendarm","Polizei"]:
		_crossers.append(level.get_node(key))
	level.add_child(self)
	_cloth.code = Cloth
	_tier = GameState.graphics_quality()
	for i in HEIGHT.size():
		var person := Walker.new()
		person.name = Role.keys()[i].to_pascal_case()
		add_child(person)
		var key := i+100*mini(_tier,1)
		if not _patterns.has(key):
			_patterns[key] = Pattern.new().make(i,_tier)
		person.fit(i, _cloth, _tier, _patterns[key])
		_people.append(person)
	pose_at(0.)


func witnesses() -> Array[Vector3]:
	var points: Array[Vector3] = []
	if not is_visible_in_tree():
		return points
	for i in range(Role.KERCHIEF,Role.REAR):
		var person := _people[i]
		if person.visible and person.opacity > .88:
			points.append(person.to_global(Vector3.UP*1.22))
	return points


func runners() -> Array[Vector3]:
	var points: Array[Vector3] = []
	if is_visible_in_tree():
		for i in range(Role.FLEEING,_people.size()):
			var person := _people[i]
			if person.visible and person.opacity > .88:
				points.append(person.to_global(Vector3.UP*1.14))
	return points


func pose_at(seconds: float) -> void:
	if _elapsed == seconds:
		return
	_elapsed = seconds
	visible = seconds > 0. and seconds < STATIC_END
	if not visible:
		return
	var quiet := GameState.flag("reduce_motion")
	var quality := GameState.graphics_quality()
	# Cross the open part quickly, slowing once the last escort is
	# past the patrol lane. Integrating a linear ramp keeps the gait smooth.
	var u := clampf((seconds-15.)*.25,.0,1.)
	var distance := SPEED*seconds-(SPEED-SLOW)*(2.*u*u+maxf(.0,seconds-19.))
	var pace := lerpf(SPEED,SLOW,u)
	for person in _people:
		var i := person.role
		if quality != _tier:
			person.shadows(quality)
		if i >= Role.FLEEING:
			_flight(person, seconds, quiet)
		else:
			_column(person, seconds, quiet, distance, pace)
	_tier = quality


func _column(person: Walker, time: float, quiet: bool, distance: float, pace: float) -> void:
	var i := person.role
	var x := -17.8 + distance + OFFSET[i]
	var alpha := smoothstep(.0,1.2,time)*(1.-smoothstep(51.,55.,x))
	person.reveal(alpha)
	if not person.visible:
		return
	var pair := i == Role.MOTHER or i == Role.CHILD
	var mid := x if not pair else x + .825 - OFFSET[i]
	var z := -14.5+LANE[i]-.7*smoothstep(9.,19.,mid)
	if not pair:
		z += .15*sin(.44*mid+i)
	var centre := Vector3(mid,0.,z-LANE[i] if pair else z)
	# If the player or a patrol crosses the lane, make space. The pair always
	# takes a single detour, keeping the two hands at the same point.
	var sidestep := _room_for(centre,Vector3.RIGHT*pace,.36 if pair else .0)
	person.position = Vector3(x,0.,z) + sidestep
	person.position.y = .013+.007*smoothstep(3.79,4.,person.position.x)*(1.-smoothstep(8.,8.21,person.position.x))
	person.gait(distance+sidestep.x, EAST, quiet)


## The two routes have independent clocks. Offset perpendicular to the
## relative path, so a moving guard can pass in front or behind someone
## without influencing his navigation or interrupting the rest of the line.
func _room_for(at: Vector3,velocity: Vector3,extra: float) -> Vector3:
	var shift := Vector3.ZERO
	var pair := _crossers[2].global_position-_crossers[1].global_position
	var together := pair.length_squared() < 7.84
	for other in _crossers:
		if not is_instance_valid(other) or not other.is_visible_in_tree():
			continue
		if together and other == _crossers[2]:
			continue
		var half := pair*.5 if together and other==_crossers[1] else Vector3.ZERO
		var gap := at + shift - other.global_position - half
		if gap.length_squared() > 22.:
			continue
		var along := velocity-other.velocity
		along.y = .0
		along = along.normalized() if along.length_squared() > .0225 else velocity.normalized()
		var lateral := along.cross(Vector3.UP)
		var side := gap.dot(lateral)
		# The dog sways at heel. Pick the side of the passing group from
		# the handler's projected track, not that small lateral sway.
		var path := (gap+half+.54*other.velocity).dot(lateral) if half != Vector3.ZERO else side
		var span := (.93 if other is Dog else .79)+extra+absf(lateral.dot(half))
		if absf(side) < span:
			var step := (span if path > .0 else -span)-side
			var contact := absf(along.dot(half))
			shift += lateral*step*(1.-smoothstep(.38,2.52,absf(gap.dot(along))-contact))
	return shift.limit_length(1.92)


func _flight(person: Walker, time: float, quiet: bool) -> void:
	var i := person.role-Role.FLEEING
	var d := RUSH[i]*(time-DELAY[i])
	person.reveal(smoothstep(.0,1.7,d)*(1.-smoothstep(41.,47.,d)))
	if not person.visible:
		return
	# West of the charred wall, haystacks and the outermost forest trunk.
	var u := clampf(d/26.,0.,1.)
	var dx := -3.4*6.*u*(1.-u)/26.
	person.position = Vector3(-13.38-.63*i-3.4*smoothstep(.0,1.,u),0.,-3.27-d)
	var run := Vector3(dx,.0,-1.)
	var side := _room_for(person.position,run*RUSH[i],.0)
	person.position += side
	person.gait(d+side.dot(run.normalized()),atan2(-dx,1.),quiet)


## One skinned surface per figure, including headdress, bundle and footwear.
## Bind vertices are authored about each joint. Independent bone targets
## allow level feet, and two different figures to share a world-space grip.
class Walker extends Skeleton3D:
	var role := 0
	var opacity := -1.
	var fabric := ShaderMaterial.new()
	var piece := MeshInstance3D.new()
	var running := false
	var escort := false
	var parcel := false
	var height := 1.

	func fit(index: int,cloth: Shader,quality: int,mesh: ArrayMesh) -> void:
		role = index
		running = role >= Role.FLEEING
		escort = role == Role.ESCORT or role == Role.REAR
		parcel = role == Role.BUNDLE or role == Role.FLEEING
		height = HEIGHT[role]
		fabric.shader = cloth
		var binds := Skin.new()
		for bone in BONE_NAMES:
			var id := add_bone(bone)
			binds.add_bind(id,Transform3D.IDENTITY)
		piece.mesh = mesh
		piece.name = "Clothes"
		piece.material_override = fabric
		add_child(piece)
		piece.skeleton = ^".."
		piece.skin = binds
		piece.custom_aabb = AABB(Vector3(-.72,-.09,-.93),Vector3(1.44,2.19,1.86))
		piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		shadows(quality)
		var contact := Studies.contact(self,"Ground",Vector3.ZERO,Vector2(.59,.87))
		if contact:
			contact.distance_fade_begin = 20.
			contact.distance_fade_length = 9.
		reveal(0.)

	func shadows(quality: int) -> void:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality > 0 \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func reveal(value: float) -> void:
		if value == opacity:
			return
		opacity = value
		visible = value > .001
		fabric.set_shader_parameter("edge",value)

	func _joint(id: int,at: Vector3,axes: Basis) -> void:
		set_bone_pose_position(id,at)
		set_bone_pose_rotation(id,axes.get_rotation_quaternion())

	func _segment(id: int,start: Vector3,tip: Vector3,length: float) -> void:
		_joint(id,start,Basis(Quaternion(Vector3.DOWN,start.direction_to(tip))))
		set_bone_pose_scale(id,Vector3(1.,start.distance_to(tip)/length,1.))

	func _bend(id: int,start: Vector3,end: Vector3,pole: Vector3,length: float) -> void:
		var line := start.direction_to(end)
		var offset := sqrt(maxf(.0004,length*length-.25*start.distance_squared_to(end)))
		var bend := .5*(start+end)+pole.slide(line).normalized()*offset
		_segment(id,start,bend,length)
		_segment(id+1,bend,end,length)

	func gait(distance: float,yaw: float,quiet: bool) -> void:
		basis = Basis(Vector3.UP,yaw).scaled(Vector3.ONE*height)
		var stride := (1.86 if running else 1.147)+.061*sin(2.84*role)
		var phase := distance/(height*stride)+role*.381
		var shift := 0. if quiet else .024*sin(TAU*phase)
		var dip := .0 if quiet else (.044 if running else .016)*cos(2.*TAU*phase)
		var root := Vector3(shift,(.787 if running else .838)-dip,.0)
		var pitch := -.29 if running else (-.23 if role==Role.GRANDFATHER else -.121)
		if escort:
			pitch = -.018
		var twist := .0 if quiet else (.12 if running else .081)*cos(TAU*phase)
		var back := Basis(Vector3.UP,twist)*Basis(Vector3.RIGHT,pitch)
		_joint(0,root,back)
		var glance := .0
		if not quiet:
			# One backward glance, first by the woman who runs, then the
			# boy at his mother's side. No tracking of the player.
			var turn := smoothstep(6.,7.1,distance)*(1.-smoothstep(7.5,8.5,distance))
			glance = turn*.91 if role==Role.LAST else -.15*sin(.75*distance+role)
			if role==Role.CHILD:
				glance += .79*smoothstep(14.,15.,distance)*(1.-smoothstep(16.6,17.4,distance))
			if escort:
				glance += (-.89 if role==Role.ESCORT else .31)*smoothstep(10.,12.,distance)
		var chin := .14 if role==Role.CHILD else (-.041 if escort else -.11)
		_joint(1,root+back*Vector3(0,.676,-.036),Basis.from_euler(Vector3(chin,glance,0)))
		_joint(2,root+back*Vector3(0,.288,-.264),back)
		for j in 2:
			var side := 2.*j-1.
			var cycle := fposmod(phase+.5*j,1.)
			_step(j,side,cycle,stride,root)
			var shoulder := root+back*Vector3(side*.196,.49,.0)
			var hand := root+back*Vector3(side*.239,-.064,-.09)
			if parcel:
				hand = root+back*Vector3(side*.094,.24,-.411)
			elif escort:
				hand = root+back*Vector3(side*.211,.288+.079*side,-.233)
			elif (role==Role.MOTHER and j==1) or (role==Role.CHILD and j==0):
				hand = Vector3(.34*side,.819-position.y,.115*side)/height
			elif role==Role.GRANDFATHER and j==1:
				hand = root+back*Vector3(-.014,.294,-.186)
			else:
				var swing := cos(TAU*cycle)*(.36 if running else .226)
				hand.z += swing
				hand.y += absf(swing)*.44+(.194 if running else .0)
			var tucked := parcel or escort or (role==Role.GRANDFATHER and j==1)
			var pole := Vector3(side*.51,-.82,.33) if tucked else Vector3(side*.2,0.,1.)
			_bend(3+j*2,shoulder,hand,pole,.31)

	func _step(j: int,side: float,cycle: float,stride: float,root: Vector3) -> void:
		# During support the sole advances in local Z exactly the distance
		# the character advances in world space, avoiding foot slide.
		var support := .354 if running else .568
		var swing := clampf((cycle-support)/(1.-support),.0,1.)
		var delta := cycle-.5*support-smoothstep(.0,1.,swing)
		var lift := sin(PI*swing)
		var roll := lift*(.69 if running else .36)*(1.-1.4*swing)
		var hip := root+Vector3(side*.093,.0,.0)
		var ankle := Vector3(side*.088,.079+lift*(.27 if running else .111),stride*delta)
		_bend(7+3*j,hip,ankle,Vector3(.06*side,0.,-1.),.412)
		_joint(9+3*j,ankle,Basis(Vector3.RIGHT,-roll))


class Pattern extends "res://src/rendering/camp_photographer.gd".Joinery:
	var coat := Color.WHITE
	var scarf := Color.WHITE
	var role := 0
	var guard := false
	var kerchief := false

	func _tone(tone: float) -> Color:
		return Color(tone,tone,tone)

	func _bind(id: int) -> void:
		surface.set_bones(PackedInt32Array([id,0,0,0]))
		surface.set_weights(PackedFloat32Array([1.,0.,0.,0.]))

	func make(index: int,quality: int) -> ArrayMesh:
		role = index
		fine = quality > 0
		guard = role in [Role.ESCORT,Role.REAR]
		kerchief = role in [Role.KERCHIEF,Role.MOTHER,Role.BUNDLE,Role.FLEEING,Role.LAST]
		coat = _tone(CLOTHES[role])
		scarf = _tone(SHAWL[role])
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_bind(0)
		_jacket()
		_bind(1)
		_profile()
		_bind(2)
		if role in [Role.BUNDLE,Role.FLEEING]:
			_linen()
		elif guard:
			_sling()
		for j in 2:
			_bind(3+j*2)
			tube(Vector3.UP*.021,Vector3.DOWN*.31,.076,coat,.064,10)
			egg(Vector3.UP*.002,Vector3(.077,.076,.085),coat,Vector3.ZERO,10)
			_bind(4+j*2)
			egg(Vector3.ZERO,Vector3(.069,.07,.07),coat,Vector3.ZERO,9)
			tube(Vector3.UP*.022,Vector3.DOWN*.257,.067,coat,.052,10)
			tube(Vector3.DOWN*.061,Vector3.DOWN*.073,.068,coat.darkened(.17),.064,10)
			tube(Vector3.DOWN*.231,Vector3.DOWN*.259,.056,coat.darkened(.24),.054,10)
			egg(Vector3.DOWN*.297,Vector3(.041,.075,.042),REED if guard else SKIN,Vector3.ZERO,9)
			_bind(7+j*3)
			var legs := coat.darkened(.32)
			tube(Vector3.UP*.034,Vector3.DOWN*.407,.093,legs,.074,10)
			_bind(8+j*3)
			egg(Vector3.ZERO,Vector3(.077,.075,.075),legs,Vector3.ZERO,9)
			tube(Vector3.UP*.032,Vector3.DOWN*.321,.077,legs,.06,10)
			var boot := .091 if guard else .216
			tube(Vector3.DOWN*boot,Vector3.DOWN*.419,.075,REED,.061,10)
			tube(Vector3.DOWN*boot,Vector3.DOWN*(boot+.019),.081,SOLE,.077,10)
			_bind(9+j*3)
			egg(Vector3(.0,-.021,-.054),Vector3(.071,.061,.14),REED,Vector3(.12,.0,.0),10)
			egg(Vector3(.0,-.061,-.059),Vector3(.073,.021,.141),SOLE,Vector3.ZERO,10)
			box(Vector3(.0,-.067,.014),Vector3(.112,.023,.1),SOLE)
		return surface.commit()

	# One continuous outline from the skirt to the collar. Pleats project
	# furthest at the hem. A little asymmetry breaks up identical contours.
	func _jacket() -> void:
		var long := kerchief and role!=Role.FLEEING
		var hem := -.334 if long else -.163
		var foot := .252 if long else .207
		var loops := [[hem,foot,.21,.028],[hem+.029,foot,.204,.023],
			[-.053,.201,.166,.012],[.107,.172,.143,.0],[.299,.187,.163,-.009],
			[.437,.211,.144,-.005],[.501,.211,.121,.0],[.551,.108,.103,.0],[.562,.067,.067,.0]]
		var n := 42 if fine else 18
		for j in range(loops.size()-1):
			for i in n:
				var a := _seam(loops[j],i,n)
				var b := _seam(loops[j],i+1,n)
				var c := _seam(loops[j+1],i+1,n)
				var d := _seam(loops[j+1],i,n)
				face(a,b,c,d,coat.darkened(.25 if j==0 else .024*(i%3)))
				if not j:
					face(b,a,Vector3.UP*hem,Vector3.UP*hem,coat.darkened(.41))
		var trim := coat.darkened(.22)
		rail(Vector3(.011,hem+.008,-.18),Vector3(.011,.09,-.145),.023,.008,trim)
		rail(Vector3(.011,.09,-.145),Vector3(.011,.308,-.17),.022,.008,trim)
		for s: float in [-1.,1.]:
			rail(Vector3(.104*s,.003,-.137),Vector3(.162*s,.104,-.055),.024,.018,trim)
			rail(Vector3(.112*s,.498,-.103),Vector3(.008,.268,-.165),.036,.016,trim)
		tube(Vector3(.0,.51,.0),Vector3(.0,.65,-.027),.067,SKIN,.071,11)
		tube(Vector3.UP*.498,Vector3.UP*.578,.109,scarf if kerchief else coat,.099,12)
		for j in 5:
			var z := [-.146,-.156,-.174,-.17,-.159]
			egg(Vector3(.019,.12+.081*j,z[j]),Vector3(.01,.01,.006),SOLE,Vector3.ZERO,7)
		if guard:
			egg(Vector3(.0,.122,.0),Vector3(.193,.054,.157),SOLE,Vector3.ZERO,14)
			box(Vector3(.0,.122,-.16),Vector3(.079,.058,.022),_tone(.21))
			for s: float in [-1,1]:
				rail(Vector3(.147*s,.5,-.103),Vector3(.119*s,.146,-.121),.037,.024,REED)
				box(Vector3(.144*s,.119,-.128),Vector3(.113,.091,.065),REED)
			rail(Vector3(-.14,.381,.13),Vector3(-.18,.118,.172),.167,.145,REED)
		elif kerchief:
			for side: float in [-1.,1.]:
				var shoulder := Vector3(.211*side,.478,-.047)
				var knot := Vector3(0.,.383,-.172)
				tube(shoulder,knot,.066,scarf,.035,9)
				face(shoulder,Vector3(.097*side,.539,.095),Vector3(0,.271,.174),Vector3(.15*side,.417,.128),scarf)
		elif role==Role.GRANDFATHER:
			egg(Vector3(-.042,.28,-.189),Vector3(.146,.12,.038),REED,Vector3(.23,-.33,.16),13)
			box(Vector3(-.049,.229,-.235),Vector3(.184,.072,.036),SOLE)

	func _seam(ring: Array,idx: int,n: int) -> Vector3:
		var a := TAU*idx/n
		var fold := .016*(.55-float(ring[0]))*sin(8.*a+.31*role+ring[0]*2.)
		return Vector3(sin(a)*(ring[1]+fold),ring[0],ring[3]+cos(a)*(ring[2]+fold))

	func _profile() -> void:
		var factor := 1.16 if role in [Role.YOUTH, Role.CHILD] else 1.
		egg(Vector3(0.,.011,.0),Vector3(.091,.123,.11)*factor,SKIN,Vector3.ZERO,15)
		egg(Vector3(0.,-.053,-.035),Vector3(.074,.072,.067)*factor,SKIN,Vector3(.13,0,0),12)
		egg(Vector3(0.,-.018,-.111)*factor,Vector3(.017,.036,.023)*factor,SKIN,Vector3(.35,.0,.0),9)
		for s: float in [-1.,1.]:
			egg(Vector3(.036*s,.009,-.104)*factor,Vector3(.024,.009,.009),REED,Vector3(.0,-.28*s,.09*s),8)
			egg(Vector3(.089*s,-.013,.0)*factor,Vector3(.014,.029,.018),SKIN,Vector3.ZERO,8)
		egg(Vector3(.0,-.059,-.097)*factor,Vector3(.022,.005,.005),REED,Vector3.ZERO,8)
		if guard:
			egg(Vector3(.0,.069,.0),Vector3(.127,.105,.139),REED,Vector3.ZERO,15)
			tube(Vector3(.0,.023,.011),Vector3(.0,.067,.0),.153,REED,.121,16)
			for s: float in [-1.,1.]:
				rail(Vector3(.093*s,.04,-.012),Vector3(.063*s,-.107,-.048),.011,.014,SOLE)
		elif kerchief:
			egg(Vector3(.0,.072,.028),Vector3(.105,.092,.139),scarf,Vector3.ZERO,15)
			egg(Vector3(.0,-.026,.061),Vector3(.111,.129,.081),scarf,Vector3.ZERO,12)
			for s: float in [-1.,1.]:
				tube(Vector3(.066*s,.084,-.014),Vector3(.092*s,-.064,.018),.059,scarf,.045,10)
				tube(Vector3(.091*s,-.051,.012),Vector3(.0,-.122,-.096),.042,scarf,.026,10)
			egg(Vector3(.0,-.125,-.099),Vector3(.048,.031,.029),scarf,Vector3.ZERO,9)
			var tail := Vector3(.0,-.231,.151)
			face(Vector3(-.112,.002,.091),Vector3(.112,.002,.091),tail,tail,scarf)
			for s: float in [-1.,1.]:
				rail(Vector3(.104*s,.003,.092),tail,.011,.007,scarf.darkened(.31))
		else:
			var hair := _tone(.275) if role==Role.GRANDFATHER else REED
			egg(Vector3(.0,.039,.037),Vector3(.094,.109,.089)*factor,hair,Vector3.ZERO,14)
			if role==Role.GRANDFATHER:
				egg(Vector3(.0,-.118,-.077),Vector3(.077,.099,.058),hair,Vector3(-.12,.0,.0),11)
			else:
				egg(Vector3(.0,.087,.015)*factor,Vector3(.114,.077,.124)*factor,scarf,Vector3(.052,.0,.0),13)
				egg(Vector3(.0,.061,-.092)*factor,Vector3(.09,.013,.072)*factor,scarf.darkened(.29),Vector3(-.211,.0,.0),10)

	func _linen() -> void:
		var cloth := _tone(.438 if role==Role.BUNDLE else .287)
		egg(Vector3.ZERO,Vector3(.235,.146,.153),cloth,Vector3(.0,.104,-.148),16)
		for s: float in [-1.,1.]:
			var knot := Vector3(.0,.139,.016)
			tube(Vector3(.17*s,.007,-.021),knot,.076,cloth.darkened(.12),.036,10)
			egg(knot+Vector3(.059*s,.054,.0),Vector3(.072,.041,.045),cloth,Vector3(.0,.0,.42*s),10)
			rail(Vector3(.061*s,.102,-.108),Vector3(.039*s,-.111,-.1),.012,.013,cloth.darkened(.29))
		egg(Vector3(.0,.144,.012),Vector3(.062,.041,.049),cloth.darkened(.17),Vector3.ZERO,10)

	func _sling() -> void:
		var a := Vector3(-.52,-.184,.057)
		var b := Vector3(.596,.26,.046)
		rail(a,a.lerp(b,.238),.069,.043,_tone(.063))
		rail(a.lerp(b,.226),a.lerp(b,.793),.042,.052,REED)
		tube(a.lerp(b,.269),b,.016,SOLE,.011,9)
		tube(a.lerp(b,.898),b,.021,SOLE,.017,9)
		wire([a.lerp(b,.08),Vector3(-.17,-.228,.043),Vector3(.089,-.171,.043),a.lerp(b,.752)],.009,REED)
