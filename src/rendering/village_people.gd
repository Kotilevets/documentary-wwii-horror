extends Node3D
## Two crossings after the search. Flight to the forest and the forced
## removal of families are documented. The people, paths, clothes and timing
## here are fictional. No actor is an Enemy, an obstacle or a target.
const Studies := preload("res://src/rendering/study_props.gd")
const Head := preload("res://src/rendering/street_portrait.gd")
const Locomotion := preload("res://src/rendering/motion83.gd")
const Weave := preload("res://src/rendering/cloth83.gd")
const Body := preload("res://src/rendering/anatomy84.gd")
const Hair := preload("res://src/rendering/hair84.gd")
const Cloth := """
shader_type spatial;
render_mode cull_disabled;
uniform float edge = 1.;
""" + Head.MOTION + Weave.SHADER + """
void fragment() {
	// Dissolve only at the two distant edges of the street, behind cover.
	if(edge < 1. && fract(52.982 * fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00583)))) > edge) discard;
	float pixels = length(fwidth(UV*1000.));
	float tint = COLOR.a < .65 ? silver_portrait(COLOR,UV,VIEW*(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))) : threads(COLOR.rgb,UV,COLOR.a,.24,pixels,VERTEX,NORMAL).r;
	if(abs(COLOR.a-173./255.)<.0017) tint=collar_skin96(vec3(COLOR.r),UV.x/.079,676.-UV.y*1000.,complexion87.x).r;
	float finish91=.91;
	if(abs(palm91.w)>.5) tint=silver_hand91(COLOR,complexion87.x,VERTEX,NORMAL,finish91);
	float grazing = 1.-abs(dot(NORMAL,VIEW));
	ALBEDO = vec3(tint);
	ROUGHNESS = finish91;
	vec3 transport89=street_transport89(COLOR,UV,complexion87.x,footprint89(VERTEX));
	SSS_STRENGTH=transport89.x;
	SSS_TRANSMITTANCE_COLOR=vec4(.38,.38,.38,transport89.y);
	SSS_TRANSMITTANCE_DEPTH=transport89.z;
	float coverage102=footprint89(VERTEX);
	vec2 incoming102=vec2(1.,0.);
	SPECULAR=.0;
	if(COLOR.a<.65){
		float gloss87=.91,shine87=.17;
		surface87(UV,1.-smoothstep(.2,.6,COLOR.a),COLOR.g,VERTEX,VIEW,NORMAL,gloss87,shine87);
		street_head91(UV,COLOR,vec3(1.),VERTEX,ALBEDO,NORMAL,gloss87,shine87);
		incoming102=face_light102(UV,COLOR.g,1.-smoothstep(.2,.6,COLOR.a),
			complexion87.x,coverage102,gaze.z,gloss87,shine87);
		ROUGHNESS=gloss87;
		SPECULAR=.72*shine87;
	}
	EMISSION=COLOR.a<.65 ? vec3(0.) : ALBEDO*(.031+.15*grazing*grazing*grazing);
	if(COLOR.a>.881 && COLOR.a<.932){
		vec3 coat97=strand_frame97(UV,VERTEX,NORMAL,TANGENT,BINORMAL);
		ROUGHNESS=coat97.x;
		SPECULAR=coat97.y*.6;
		ANISOTROPY=coat97.z;
		ANISOTROPY_FLOW=vec2(1.,0.);
		EMISSION=vec3(0.);
	}
	AO=incoming102.x*visibility103(cover103,VERTEX);
	AO_LIGHT_AFFECT=.32+.27*smoothstep(.0,.32,cover103);
	BACKLIGHT=vec3(.044)*incoming102.y;
	if(COLOR.a<.65 && COLOR.g>.64) EMISSION+=silver90(corneal90(UV,gaze.xy,gaze.z,COLOR.g,
		mat3(MODEL_MATRIX)*mat3(head_right,head_up,cross(head_right,head_up)),mat3(INV_VIEW_MATRIX)*VIEW));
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
		person.expression(seconds)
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
	person.gait(distance+sidestep.x, EAST, quiet,time)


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
	person.gait(d+side.dot(run.normalized()),atan2(-dx,1.),quiet,time)


## One skinned surface per figure, including headdress, bundle and footwear.
## Limb chains have a common neutral space for the seam across each bend.
## Independent bone targets
## allow level feet, and two different figures to share a world-space grip.
class Walker extends Skeleton3D:
	var tresses := Hair.Dynamics.new()
	var collar_width97 := 1.
	var breath103 := Vector2.ZERO
	const Digits := preload("res://src/rendering/digits105.gd")
	var fingers105 := [Digits.new(),Digits.new()]
	var load105 := Vector2.ZERO
	var palm105: Array[Basis] = [Digits.EMPTY,Digits.EMPTY]

	func gesture105(j: int, t: float, target: float, quiet: bool, form: int) -> void:
		var frame := Body.Palm.frame(form,2.*j-1.)
		var held := form in [Body.Palm.Form.STOCK,Body.Palm.Form.BUNDLE,Body.Palm.Form.COVER]
		if held:
			frame=get_bone_pose(0 if form==Body.Palm.Form.COVER else 2)*frame
		elif get_bone_count()>=15:
			frame=get_bone_pose(13+j)
		else:
			frame=get_bone_pose(4+2*j)*frame
		var axes := frame.basis.orthonormalized()
		if form==Body.Palm.Form.CLASP:
			# The elbow solvers share a grip centre. Turn the hands into
			# opposed frames on that centre, leaving both wrist ends free.
			var side := 2.*j-1.
			var along := Vector3(.74,-.62,.23).normalized()*side
			var back := Vector3(.33,.56,-.77).slide(along).normalized()*side
			var axis := Basis(along.cross(back),along,back)
			var centre := get_bone_pose(4+2*j)*(Vector3.DOWN*.31)
			fabric.set_shader_parameter(&"clasp109",Transform3D(axis,centre))
			fabric.set_shader_parameter(&"grip_scale109",height)
		var drive: Vector3 = fingers105[j].solve(t,target,axes,quiet)
		fabric.set_shader_parameter(&"curl_left" if j==0 else &"curl_right",drive)
		if form in [Body.Palm.Form.LOOSE,Body.Palm.Form.REACH]:
			var swing: Vector3=fingers105[j].lag108(t,frame,quiet,.0)
			swing.x+=drive.z*12.5
			fabric.set_shader_parameter(&"swing_l108" if j==0 else &"swing_r108",swing)
			fabric.set_shader_parameter(&"rays_l108" if j==0 else &"rays_r108",
					Digits.rays108(form,2.*j-1.,false,frame,drive,swing))
		palm105[j]=axes if held else Digits.EMPTY
		fabric.set_shader_parameter(&"ray_l105" if j==0 else &"ray_r105",frame)
		load105[j]=clampf(.065+drive.x*22.+drive.y*19.+absf(drive.z)*5.,.0,1.)
		if held or form==Body.Palm.Form.CLASP:
			load105[j]=clampf(.46+.32*load105[j]+(.16 if form==Body.Palm.Form.STOCK else .0),.0,1.)

	func breathe103(t: float, phase: float, effort: float, speech: float, child: bool, still: bool, amplitude := 1.) -> float:
		breath103 = preload("res://src/rendering/respiration103.gd").solve(self,t,phase,effort,speech,child,still)*amplitude
		fabric.set_shader_parameter(&"ribs103",Vector3(breath103.x,breath103.y,collar_width97))
		return .0 if still else 1.76*breath103.x-.61*amplitude

	var role := 0
	var opacity := -1.
	var fabric := ShaderMaterial.new()
	var piece := MeshInstance3D.new()
	var running := false
	var escort := false
	var parcel := false
	var height := 1.
	var garment := preload("res://src/rendering/garment86.gd").new()

	func fit(index: int,cloth: Shader,quality: int,mesh: ArrayMesh,person94 := "") -> void:
		role = index
		running = role >= Role.FLEEING
		escort = role == Role.ESCORT or role == Role.REAR
		parcel = role == Role.BUNDLE or role == Role.FLEEING
		height = HEIGHT[role]
		fabric.shader = cloth
		Digits.bind(fabric)
		fabric.set_shader_parameter(&"fibres93",Hair.FIBRES)
		var cast := [8,1,0,3,7,2,6,0,5,1]
		if not escort:
			preload("res://src/rendering/hand_maps91.gd").bind(fabric)
			fabric.set_shader_parameter(&"hand_seed91",float(cast[role]))
		Head.Portrait.bind_skin(fabric, cast[role],person94 if not person94.is_empty() else "village/"+str(index))
		Head.Portrait.Cornea.track(self,fabric)
		var binds := Skin.new()
		for bone in BONE_NAMES:
			var id := add_bone(bone)
			binds.add_bind(id,Transform3D(Basis.IDENTITY,-Body.REST[id]))
		collar_width97 = float(mesh.get_meta(&"neck_width97",1.))
		piece.mesh = mesh
		if mesh.has_meta(&"cut86"):
			garment.tailor(mesh.get_meta(&"cut86"),quality)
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

	# Use the scene clock, so pausing, a checkpoint restore or an editor
	# pose remains reproducible. Brief shifts of focus precede a full blink.
	func expression(time: float, alarm := 0., focus := Vector2.ZERO, wind_clock := INF, default_mood := true) -> void:
		var head := get_bone_pose(1)
		var shoulder := Vector3.ZERO
		var axis := Vector3.RIGHT
		if tresses.braided:
			var body := head.affine_inverse()*get_bone_pose(0)
			shoulder = body*Vector3(.0,.454,.0)
			axis = body.basis.x.normalized()
		var world := global_transform if is_inside_tree() else transform
		tresses.advance(time if wind_clock==INF else wind_clock,world*head,GameState.flag("reduce_motion"),1.,shoulder,axis)
		fabric.set_shader_parameter(&"lock85",head.basis*tresses.locks)
		tresses.bind102(fabric,head.basis)
		if tresses.braided:
			fabric.set_shader_parameter(&"left_mid85",head.basis*tresses.mid[0])
			fabric.set_shader_parameter(&"braid_tip84",head.basis*tresses.tip[0])
			fabric.set_shader_parameter(&"right_mid85",head.basis*tresses.mid[1])
			fabric.set_shader_parameter(&"right_tip85",head.basis*tresses.tip[1])
		var phase := role*.731 + get_index()*.407
		var identity := Locomotion.Gaze.identity(fabric)
		var tension := Head.Portrait.Acting.Mood.alarm(fabric,time,alarm)
		var rest: Vector2 = fabric.get_meta(Locomotion.Gaze.REST,Vector2.ZERO)
		var look := Locomotion.Gaze.street(time,phase+identity,focus,tension,rest,GameState.flag("reduce_motion"))
		fabric.set_shader_parameter("gaze",Vector4(look.x,look.y,look.z,tension))
		if default_mood:
			Head.Portrait.Acting.stage(fabric,time,.0,alarm,.39,phase)

	func _joint(id: int,at: Vector3,axes: Basis) -> void:
		if id==1:
			fabric.set_shader_parameter("head_up",axes.y)
			fabric.set_shader_parameter("head_right",axes.x)
			preload("res://src/rendering/throat97.gd").street(fabric,get_bone_pose(0),collar_width97)
		set_bone_pose_position(id,at)
		set_bone_pose_rotation(id,axes.get_rotation_quaternion())
		if id==1:
			preload("res://src/rendering/throat97.gd").walker104(fabric,self,get_bone_pose(1),breath103)

	func _segment(id: int,start: Vector3,tip: Vector3,length: float) -> void:
		_joint(id,start,Basis(Quaternion(Vector3.DOWN,start.direction_to(tip))))
		set_bone_pose_scale(id,Vector3(1.,start.distance_to(tip)/length,1.))

	func _bend(id: int,start: Vector3,end: Vector3,pole: Vector3,length: float) -> void:
		if id==3 or id==5:
			var chest := get_bone_pose(0).basis.orthonormalized()
			var target := chest.transposed()*(end-start)
			start += chest*preload("res://src/rendering/shoulders102.gd").reach(-1. if id==3 else 1.,target)
		var line := start.direction_to(end)
		var offset := sqrt(maxf(.0004,length*length-.25*start.distance_squared_to(end)))
		var bend := .5*(start+end)+pole.slide(line).normalized()*offset
		_segment(id,start,bend,length)
		_segment(id+1,bend,end,length)

	func _carry(id: int,shoulder: Vector3,side: float,pole: Vector3,form: int) -> void:
		var grip := get_bone_pose(2)*Body.Palm.frame(form,side)
		var wrist := grip*Vector3(0.,-.044,0.)
		var pad := grip.origin
		# Sleeve, cuff and visible wrist share one line. The final wrist
		# segment enters the fleshy heel of the hand, never the object.
		for i in 3:
			_bend(id,shoulder,pad,pole,.31)
			var elbow := get_bone_pose_position(id+1)
			pad = wrist+elbow.direction_to(wrist)*.041

	func gait(distance: float,yaw: float,quiet: bool,clock := -1.) -> void:
		basis = Basis(Vector3.UP,yaw).scaled(Vector3.ONE*height)
		# Feet are driven by distance, so slowing the column changes cadence
		# without scaling either step. The child's catch-up steps are shorter.
		var stride := (2.04 if running else 1.32)+.072*sin(2.84*role)
		if role==Role.GRANDFATHER:
			stride = 1.112
		elif role==Role.CHILD:
			stride = 1.39
		var phase := distance/(height*stride)+role*.381
		var drive := 0. if quiet else 1.
		var support := .35 if running else .544
		var weight := -sin(TAU*(phase+.25-.5*support))*drive
		var dip := cos(2.*TAU*(phase-.037))*drive
		var swing := cos(TAU*phase)
		var breath := breathe103(clock if clock>=.0 else distance,role*1.85,1. if running else .38,.0,
				role in [Role.CHILD,Role.YOUTH],quiet)
		var root := Vector3(weight*(.017 if running else .036),
				(.778 if running else .817)-(.046 if running else .018)*dip,.0)
		var pitch := -.29 if running else (-.23 if role==Role.GRANDFATHER else -.121)
		if escort:
			pitch = -.018
		var twist := (.14 if running else .08)*swing*drive
		var roll := -.034*weight
		var glance := .0
		var chin := .14 if role==Role.CHILD else (-.041 if escort else -.11)
		var load := Vector3(0,.288,-.264)
		var clasp := Vector3.ZERO
		if not quiet:
			# The child looks up first. Their clasp rises a little before the
			# mother answers with a look, without interrupting either gait.
			var ask := smoothstep(14.,14.61,distance)*(1.-smoothstep(16.57,17.36,distance))
			var reply := smoothstep(14.54,15.38,distance)*(1.-smoothstep(17.1,18.12,distance))
			clasp = Vector3(-.019*reply,.036*ask+.009*sin(4.1*distance),.045*ask)
			var glance_back := smoothstep(6.,7.1,distance)*(1.-smoothstep(7.5,8.5,distance))
			glance = -.11*sin(.75*distance+role)
			match role:
				Role.CHILD:
					glance += ask*1.01
					chin += ask*.32
					roll += .054*ask
				Role.MOTHER:
					glance -= 1.03*reply
					chin -= .376*reply
					twist -= .14*reply
					roll -= .082*reply
				Role.LAST:
					glance = 1.32*glance_back
					twist += .43*glance_back
				Role.ESCORT, Role.REAR:
					glance += (-.89 if role==Role.ESCORT else .31)*smoothstep(10.,12.,distance)
				Role.BUNDLE, Role.FLEEING:
					# Draw the bundle closer, then let the weight settle.
					var tuck := smoothstep(12.,12.74,distance)*(1.-smoothstep(13.4,15.74,distance))
					load += Vector3(.012*weight,.057*tuck+.008*dip,.035*tuck)
					chin -= .276*tuck
					pitch -= .076*tuck
			chin += dip*.014+.009*breath
			pitch += .014*sin(TAU*2.*phase)+.009*breath
		var back := Basis.from_euler(Vector3(pitch,twist,roll))
		var pelvis := Basis.from_euler(Vector3(.0,-.092*swing*drive,.037*weight))
		_joint(0,root,back)
		_joint(1,root+back*Vector3(0,.676,-.036),Basis.from_euler(Vector3(chin,glance,roll*.49)))
		_joint(2,root+back*load,back)
		for j in 2:
			var side := 2.*j-1.
			var cycle := fposmod(phase+.5*j,1.)
			var hip := root+pelvis*Vector3(side*.093,.0,.0)
			_step(j,side,cycle,stride,support,hip,drive)
			var effort := cos(TAU*(cycle+.062))*drive
			var width := .181 if escort else .151 if role in [Role.CHILD,Role.YOUTH] else .166
			var shoulder := root+back*Vector3(side*width,.456+.004*breath+.006*effort,.009*effort)
			var hand := root+back*Vector3(side*.224,-.096,-.09)
			if parcel:
				hand = root+back*(load+Vector3(side*.094,-.048,-.147))
			elif escort:
				hand = root+back*Vector3(side*.211,.288+.079*side,-.233)
			elif (role==Role.MOTHER and j==1) or (role==Role.CHILD and j==0):
				hand = (Vector3(.34*side,.819-position.y,.115*side)+clasp)/height
			elif role==Role.GRANDFATHER and j==1:
				hand = root+back*Vector3(-.014,.294,-.186)
			else:
				# Lead with the shoulder. The wrist describes a shallow arc
				# when walking, and recovers high in front when running.
				var drive_arm := cos(TAU*(cycle-.042))*(.67+.33*drive)
				hand.z += drive_arm*(.349 if running else .209)
				hand.x += side*(.017-.031*drive_arm*drive_arm)
				hand.y += .071*drive_arm*drive_arm
				if running:
					hand.y += .212-.155*drive_arm
			var tucked := parcel or escort or (role==Role.GRANDFATHER and j==1)
			var pole := Vector3(side*.51,-.82,.33) if tucked else Vector3(side*.2,0.,1.)
			if escort or parcel:
				_carry(3+j*2,shoulder,side,back*pole,Body.Palm.Form.STOCK if escort else Body.Palm.Form.BUNDLE)
			else:
				_bend(3+j*2,shoulder,hand,back*pole,.31)
			var form := Body.Palm.Form.LOOSE
			if escort or parcel:
				form=Body.Palm.Form.STOCK if escort else Body.Palm.Form.BUNDLE
			elif role==Role.CHILD and j==0 or role==Role.MOTHER and j==1:
				form=Body.Palm.Form.CLASP
			var strain := (.56 if running else .16)+.112*effort+.048*breath
			gesture105(j,clock if clock>=.0 else distance/SPEED,strain,quiet,form)
		if not escort and not parcel:
			# When the load pivot is free, the advancing knee carries
			# the front of the coat while its shoulders stay fixed.
			var travel := .0
			for i in [8,11]:
				var knee := back.transposed()*(get_bone_pose_position(i)-root)
				travel = maxf(travel,-knee.z)
			_joint(2,root+back*Vector3(0.,.0,-maxf(.0,travel-.022)),back)
		garment.dress(self,fabric,clock if clock>=.0 else distance/SPEED,quiet)

	func _step(j: int,side: float,cycle: float,stride: float,support: float,hip: Vector3,drive: float) -> void:
		var foot := Locomotion.shoe(side,cycle,stride,support,1.,float(running),.088,.063,.0,.76+.24*drive)
		_bend(7+3*j,hip,foot.origin,Vector3(.06*side,0.,-1.),.412)
		_joint(9+3*j,foot.origin,foot.basis)


class Pattern extends "res://src/rendering/camp_photographer.gd".Joinery:
	var coat := Color.WHITE
	var scarf := Color.WHITE
	var role := 0
	var guard := false
	var kerchief := false
	var profile := Vector4.ZERO
	var apron := false
	var frame_width := 1.
	var petite := false
	var attachment := 0
	var lid_motion87 := Vector2.ZERO
	var strand102 := Vector2.ZERO
	var finger_side := .0
	var finger107 := Vector2.ZERO
	var cloth_tag := .0
	var lip109 := Vector3.ZERO
	var yoke_weighted := false

	func trunk(p: Vector3) -> Vector3:
		return Body.trunk(p,frame_width,petite)

	func _blend(a: int,b: int,w: float) -> void:
		surface.set_bones(PackedInt32Array([a,b,0,0]))
		surface.set_weights(PackedFloat32Array([1.-w,w,0.,0.]))

	func point(at: Vector3, normal: Vector3, uv: Vector2, c: Color) -> void:
		var tag := Vector2.ZERO
		if attachment==1 and c.a<.65 and c.g>.18 and c.g<.39 and absf(uv.x)<3. and absf(uv.y+42.)<7.:
			if at.z<lip109.z: lip109=at
		if cloth_tag!=.0:
			tag = Vector2(cloth_tag+at.x,at.y)
		elif attachment==0 and at.y<.078:
			tag = Vector2(1.+at.x,at.y)
		if tag.x!=.0 and cloth_tag!=2.:
			# Keep the angular chart independent of the texture and the
			# moving knee. The two sides of a seam share one sector.
			tag.x = roundf(tag.x)+.125*atan2(at.x,-at.z)
			if apron:
				tag.y += 1.
		if attachment==1 and c.a<.65 and uv.y< -103.:
			# Short taper under the jaw. The neckline itself follows
			# the clavicles, so turning the head cannot turn the shirt.
			var low := smoothstep(103.,142.,-uv.y)
			at.x *= 1.-.166*low
			at.z *= 1.-.151*low
			at.y += .007*low
		elif attachment==0:
			if tag==Vector2.ZERO and at.y>.078 and c.a>.68:
				tag.y = 2.+at.y
			# Only the cloth beside the armhole follows the rising
			# shoulder. Restore the root weight on the very next point.
			var w := .19*smoothstep(.109,.176,absf(at.x))
			w *= 1.-smoothstep(.015,.086,absf(at.y-.456))
			if w>0.:
				_blend(0,3 if at.x<0. else 5,w)
			elif yoke_weighted:
				_blend(0,0,0.)
			yoke_weighted = w>0.
		elif attachment>=3 and attachment<=12:
			var y := at.y
			if attachment in [3,5]:
				if y>-.119:
					var outside := at.x*(-1. if attachment==3 else 1.)
					# Let the sleeve cap roll over the humeral head. Holding
					# the lateral crown to the yoke buckles it on a raised arm.
					var arc := smoothstep(-.085,.088,y-.37*outside)
					arc *= .62-.51*smoothstep(-.058,.047,outside)
					# The sign of the posed X coordinate is unreliable for
					# crossed arms. Encode both side and exact yoke weight.
					tag.y = (-3. if attachment==3 else -4.)-arc
					_blend(attachment,0,arc)
				else:
					var elbow := smoothstep(.218,.402,-y-.17*at.z)
					tag = Vector2(4. if attachment==3 else 5.,elbow)
					_blend(attachment,attachment+1,elbow)
			elif attachment in [7,10]:
				var knee := smoothstep(.309,.515,-y+.19*at.z)
				tag = Vector2(6. if attachment==7 else 7.,knee)
				_blend(attachment,attachment+1,knee)
			elif attachment in [8,11]:
				_blend(attachment,attachment+1,smoothstep(.334,.417,-y))
			if finger_side!=.0:
				uv.x = finger_side*(2.+clampf((-y-.31)/.089,0.,1.))
			at += Body.REST[attachment]
		if attachment==0 and absf(c.a-173./255.)<.0017:
			uv.x /= maxf(.01,frame_width)
		if attachment==1 and c.a>.881 and c.a<.932:
			tag = strand102
		# The hand never shares the sleeve's drape chart. Small signed
		# codes round to zero in drape85, including on the held book.
		if finger107.x!=.0:
			tag = finger107
		surface.set_uv2(lid_motion87 if attachment==1 and c.a<.65 else tag)
		super.point(at,normal,uv,c)

	func _tone(tone: float) -> Color:
		return Color(tone,tone,tone)

	# Short spans near the free edge let the rendered cloth follow a
	# bent row. Add only the rows needed below the waistband.
	func sections(rows: Array) -> Array:
		var out := [rows[0]]
		for j in range(1,rows.size()):
			var a: Array = rows[j-1]
			var b: Array = rows[j]
			var steps := ceili((b[0]-a[0])/(.034 if fine else .061)) if a[0]<.074 else 1
			for k in range(1,steps):
				var row := []
				for i in a.size():
					row.append(lerpf(a[i],b[i],float(k)/steps))
				out.append(row)
			out.append(b)
		return out

	func finish_cut() -> ArrayMesh:
		var mesh := surface.commit()
		mesh.set_meta(&"lip109",lip109)
		mesh.set_meta(&"cut86",profile)
		mesh.set_meta(&"neck_width97",frame_width)
		return mesh

	func _clear_hand_chart91() -> void:
		surface.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_HALF)
		surface.set_custom(0,Color(0,0,0,0))

	func _bind(id: int) -> void:
		if count==0:
			_clear_hand_chart91()
		attachment = id
		surface.set_bones(PackedInt32Array([id,0,0,0]))
		surface.set_weights(PackedFloat32Array([1.,0.,0.,0.]))

	func make(index: int,quality: int) -> ArrayMesh:
		role = index
		fine = quality > 0
		guard = role in [Role.ESCORT,Role.REAR]
		kerchief = role in [Role.KERCHIEF,Role.MOTHER,Role.BUNDLE,Role.FLEEING,Role.LAST]
		petite = role in [Role.CHILD,Role.YOUTH]
		frame_width = .864 if petite else .944 if kerchief else 1.
		coat = _tone(CLOTHES[role])
		scarf = _tone(SHAWL[role])
		scarf.a = .713 if kerchief else .789
		coat.a = .86 if not kerchief else 1.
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
			var side := 2.*j-1.
			Body.arm(self,side,coat,false,false,true)
			var grasp := Body.Palm.Form.STOCK if guard else Body.Palm.Form.LOOSE
			if role in [Role.BUNDLE,Role.FLEEING]:
				grasp = Body.Palm.Form.BUNDLE
			elif role==Role.CHILD and j==0 or role==Role.MOTHER and j==1:
				grasp = Body.Palm.Form.CLASP
			Body.hand(self,side,REED if guard else SKIN,grasp,true)
			var legs := coat.darkened(.32)
			legs.a = 1.
			Body.leg(self,side,legs,REED,SOLE,.091 if guard else .216,petite,true)
		return finish_cut()

	# One continuous outline from the skirt to the collar. Pleats project
	# furthest at the hem. A little asymmetry breaks up identical contours.
	func _jacket() -> void:
		var long := kerchief and role!=Role.FLEEING
		var hem := -.334 if long else -.163
		var foot := .252 if long else .207
		profile = Vector4(hem,foot,.224,float(kerchief))
		var loops := [[hem,foot,.224,.018,.012],[hem+.021,foot,.219,.016,.013]]
		if long:
			loops.append([-.166,.226,.199,.008,.01])
		loops.append_array([[-.063,.201,.171,.0,.009],[.034,.186,.157,.0,.004],
			[.092,.173,.147,.0,.003],[.114,.176,.143,.0,.003],[.14,.18,.146,.0,.004],
			[.17,.179,.147,.0,.007],[.195,.18,.151,-.002,.005],[.246,.183,.156,-.006,.004],
			[.299,.187,.163,-.009,.003],[.341,.194,.157,-.009,.003],[.382,.201,.151,-.005,.004],
			[.412,.207,.149,-.005,.003],[.437,.211,.144,-.005,.005],[.476,.216,.13,.0,.002],
			[.501,.211,.121,.0,.002],[.53,.168,.104,.0,.002],[.551,.108,.103,.0,.001],
			[.562,.067,.067,.0,.0]])
		# The facing turns inwards instead of capping the entire skirt
		# with a solid disk that intersects both legs.
		loops.push_front([hem+.008,foot-.012,.212,.018,.012])
		Weave.shape(self,sections(loops),coat,39 if fine else 18,2,Weave.Cut.JACKET,.47*role)
		var trim := coat.darkened(.22)
		rail(Vector3(.011,hem+.008,-.18),Vector3(.011,.09,-.145),.023,.008,trim)
		rail(Vector3(.011,.09,-.145),Vector3(.011,.308,-.17),.022,.008,trim)
		for s: float in [-1.,1.]:
			rail(Vector3(.104*s,.003,-.137),Vector3(.162*s,.104,-.055),.024,.018,trim)
		Weave.tailored_collar(self,trim.darkened(.18),trim)
		var neck := Color(.272,.166,.117,.665) if guard else SKIN
		Body.neck(self,neck)
		tube(Vector3.UP*.493,Vector3.UP*.562,.111,scarf if kerchief else coat,.092,18)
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
			Weave.shoulder_wrap(self,scarf,true)
		elif role==Role.GRANDFATHER:
			egg(Vector3(-.042,.28,-.189),Vector3(.146,.12,.038),REED,Vector3(.23,-.33,.16),13)
			box(Vector3(-.049,.229,-.235),Vector3(.184,.072,.036),SOLE)

	func _profile() -> void:
		var young := role in [Role.YOUTH, Role.CHILD]
		var factor := 1.16 if young else 1.
		var style := 3 if role==Role.CHILD else 2 if role==Role.GRANDFATHER else 1 if guard else 0
		Head.mount(self,style,factor,young,kerchief)
		if guard:
			Hair.new().sew(self,Hair.Style.CROPPED,REED,1.)
			Weave.helmet(self,REED)
			for s: float in [-1.,1.]:
				Weave.chinstrap(self,s,SOLE)
		elif kerchief:
			Hair.new().sew(self,Hair.Style.SCARF,REED,factor)
			Weave.scarf_front(self,scarf,factor,true)
		else:
			var hair := _tone(.275) if role==Role.GRANDFATHER else REED
			Hair.new().sew(self,Hair.Style.GREY if role==Role.GRANDFATHER else Hair.Style.CAP,hair,factor)
			if role==Role.GRANDFATHER:
				_beard(hair)
			else:
				egg(Vector3(.0,.087,.015)*factor,Vector3(.114,.077,.124)*factor,scarf,Vector3(.052,.0,.0),13)
				egg(Vector3(.0,.061,-.092)*factor,Vector3(.09,.013,.072)*factor,scarf.darkened(.29),Vector3(-.211,.0,.0),10)

	func _beard(hair: Color) -> void:
		# Follow the chin. Leave the lips clear for dialogue.
		for j in 8:
			var t := j/7.
			for i in 49:
				var angle := -TAU*i/48.
				var u := sin(angle)
				var side := u*u
				var wave := sin(19.*angle+1.45*t)
				var r := (1.-.54*t*t-.46*pow(t,8))*(1.+.023*wave)
				var p := Vector3(.081*u*r,-.065+.071*side,-.055-.059*r*cos(angle))
				p.y += t*(-.108-.071*side+.008*wave*r)
				p.z -= .043*t+.003*sin(t*PI)
				var normal := Vector3(u,.13-.91*t,-cos(angle)).normalized()
				point(p,normal,Vector2(.055*angle,.112*t),hair.darkened(.14+.11*wave))
				_connect(i,j,49)

	func _connect(i: int,j: int,stride: int) -> void:
		if i and j:
			var v := count-1
			for q: int in [v-stride-1,v-stride,v,v-stride-1,v,v-1]:
				surface.add_index(q)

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
