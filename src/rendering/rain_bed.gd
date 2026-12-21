extends Node3D
## This node is added to a completed seed bed. The same ribbon, twig and
## planted soil stay in view as the trench empties and the bank is raised.
const Bed := preload("res://src/rendering/seed_bed.gd")
const Hands := preload("res://src/rendering/plant_hands.gd")
const KNOT := Vector3(-.011,.209,.008)
const WATER := """
shader_type spatial;
render_mode cull_disabled;
uniform float drained;
uniform float reach;
uniform float seconds;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 p;
void vertex(){
	p = VERTEX.xz;
	float across = p.x+.154+.20*p.y+.014*sin(p.y*11.);
	// Water follows the bed downhill, rising no higher than the lip.
	float level = min(.083-.022*drained,VERTEX.y+.022-.03*drained);
	float fringe = smoothstep(.75,1.,length((p+vec2(.03,.0))*vec2(4.2,4.7)));
	float rim = min(fringe,smoothstep(.014,.057,abs(across)));
	VERTEX.y = level-.031*rim;
}
void fragment(){
	float grit = texture(dirt,p*2.4).r;
	float d = p.x+.154+.20*p.y+.014*sin(11.*p.y);
	float rim = length((p+vec2(.03+.114*drained,0.))*vec2(4.2,4.7));
	float pool = rim+drained*1.3;
	float lane = abs(d)*23.+smoothstep(reach-.04,reach+.018,p.y);
	float edge = min(pool,lane)+.09*sin(p.y*74.+sin(113.*p.x))-.48*grit;
	if(edge>1. || abs(p.y)>.565) discard;
	// Expanding fronts from drops on the still pool. Farther downslope
	// break the reflection into glints travelling with the current.
	vec2 grid = p*8.7;
	vec2 cell = floor(grid);
	float seed = fract(dot(cell,vec2(.4375,.703125))+cell.x*cell.y*.171875+.23828125);
	vec2 delta = fract(grid)-vec2(.31+.36*seed,.65-.3*seed);
	float age = fract(seconds*.96+seed);
	float wave = length(delta)-age*.43;
	float ring = (1.-smoothstep(.0,.027,abs(wave)))*(1.-age)*smoothstep(0.,.03,age);
	float shadow = (1.-smoothstep(.0,.061,abs(wave+.048)))*(1.-age);
	float line = sin(317.*d+1.8*sin(75.*p.y-17.*seconds)+sin(35.*p.x+4.*seconds));
	float glint = smoothstep(.84,1.,line)*smoothstep(.12,.78,sin(33.*p.y-9.*seconds));
	// The mesh dips through the soil at the banks. Keep that geometry
	// out of the reflection: only falling drops and the stream bend it.
	float running = (.11+.89*drained)*(1.-smoothstep(.01,.055,abs(d)));
	vec2 ripple = delta*(ring-shadow*.6)/max(.017,length(delta));
	vec2 tilt = .094*ripple+.024*running*vec2(line,sin(63.*p.y-7.*seconds));
	mat4 local_view = VIEW_MATRIX*MODEL_MATRIX;
	NORMAL = normalize(mat3(local_view)*vec3(tilt.x,1.,tilt.y));
	vec3 reflected = reflect(-VIEW,NORMAL);
	vec3 flame = (local_view*vec4(-.411,.169,-.054,1.)).xyz;
	float amber = pow(max(.0,dot(reflected,normalize(flame-VERTEX))),6.);
	float skim = pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),2.);
	float crest = .21*ring+.14*glint*running;
	vec3 sky = mix(vec3(.026,.055,.079),vec3(.11,.184,.25),skim);
	vec3 water = sky*(1.-.43*shadow)+vec3(.6,.78,.9)*crest;
	ALBEDO = water;
	EMISSION = water*.32+vec3(.185,.103,.038)*amber;
	ROUGHNESS = .46;
	SPECULAR = .087;
	ALPHA = (.61+.17*skim+.14*ring+.07*running)*(1.-smoothstep(.72,1.,edge));
}"""
var _bed: Bed
var _hands := Hands.new()
var _stream := ShaderMaterial.new()
var _tails: MeshInstance3D


func _ready() -> void:
	_bed = get_parent() as Bed
	_tails = _bed._stake.get_node("Ribbon")
	var flow := MeshInstance3D.new()
	flow.name = "Runoff"
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(.82,1.15)
	sheet.subdivide_width = 85
	sheet.subdivide_depth = 87
	_stream.shader = Shader.new()
	_stream.shader.code = WATER
	_stream.set_shader_parameter("dirt",Bed.SOIL)
	var grid := sheet.get_mesh_arrays()
	var vertices: PackedVector3Array = grid[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		vertices[i].y = _bed._surface(Vector2(p.x,p.z))
	grid[Mesh.ARRAY_VERTEX] = vertices
	var stream := ArrayMesh.new()
	stream.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,grid)
	flow.mesh = stream
	flow.material_override = _stream
	flow.extra_cull_margin = .13
	flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flow)
	add_child(_hands)
	_hands.sample("dig",0.,true)
	_hands._left.set_wetness(.88)
	_hands._right.set_wetness(.88)
	sample(0.,0.,0.,0.,true)


func sample(drain: float, bank: float, straighten: float, clock: float, still: bool) -> void:
	var seconds := 0. if still else clock
	var first := smoothstep(.19,.397,drain)
	var second := smoothstep(.482,.731,drain)
	var cut := .51*first+.49*second
	var raised := .61*smoothstep(.22,.448,bank)+.39*smoothstep(.57,.731,bank)
	_bed._soil.set_shader_parameter("repair",Vector3(cut,raised,1.))
	_stream.set_shader_parameter("drained",smoothstep(.498,.94,drain))
	_stream.set_shader_parameter("reach",.119+.456*second)
	_stream.set_shader_parameter("seconds",seconds)
	_marker(straighten,seconds)
	_earth(cut,bank,still)
	_impacts(drain,seconds,still)
	if drain>0. and drain<1.:
		_scrape(drain,cut)
	elif bank>0. and bank<1.:
		_press(bank)
	elif straighten>0. and straighten<1.:
		_adjust(straighten)
	else:
		_hands.hide()


# The close-up drops and the rings in the flooded patch share one clock.
# Binary fractions keep the phases identical on the CPU and in the shader.
func _impacts(drain: float, seconds: float, still: bool) -> void:
	var drops := _bed._drops
	drops.visible = not still and drain<.89
	if not drops.visible:
		return
	var mm := drops.multimesh
	var level := .083-.022*smoothstep(.498,.94,drain)
	for i in mm.instance_count:
		var cell := Vector2(i%4-2,floorf(i*.25)-2.)
		var seed := fposmod(cell.dot(Vector2(.4375,.703125))+cell.x*cell.y*.171875+.23828125,1.)
		var p := (cell+Vector2(.31+.36*seed,.65-.3*seed))/8.7
		var age := (fposmod(seconds*.96+seed+.24,1.)-.24)/.96
		var height := maxf(0.,-4.9*age*(.5+age))
		var spray := clampf(age/.14,0.,1.)
		height += .027*sin(PI*spray)
		p += .036*spray*Vector2.from_angle(27.*seed)
		var strength := .001+(1.-smoothstep(.63,.89,drain))*(1.-smoothstep(.1,.14,age))
		var size := Vector3(.0015,.003+.04*maxf(0.,-age),.0015)*strength
		mm.set_instance_transform(i,Transform3D(Basis.from_scale(size),Vector3(p.x,level+height,p.y)))


func _arms(left: bool, right: bool, tool := false) -> void:
	_hands.show()
	_hands._chip.visible = tool
	_hands._right.wrist.visible = right
	_hands._right.sleeve.visible = right
	_hands._mirror.visible = left


# Reuse the crumbs already in the bed. The blade leaves them to the
# right of the cut, and the heel of the palm carries them toward the mound.
func _earth(cut: float, bank: float, still: bool) -> void:
	var scatter := _bed._clods
	scatter.visible = not still and cut>.01 and bank<.80
	if not scatter.visible:
		return
	var mm := scatter.multimesh
	for i in mm.instance_count:
		var along := .163+.51*i/mm.instance_count
		var z := -.185+.575*along
		var toss := smoothstep(along-.06,along+.146,cut)
		var push := smoothstep(.24,.467,bank) if z<.043 else smoothstep(.565,.791,bank)
		var x := -.154-.20*z-.014*sin(11.*z)
		x += (.084+.023*cos(i*2.4))*toss+.058*push
		var y := .064+.029*toss+.062*sin(toss*PI)+.017*push+.017*sin(push*PI)
		var scale_by := (.001+toss*(1.-push))*(1.+.53*sin(3.4*i))
		var shape := Basis.from_scale(Vector3(.008,.005,.006)*scale_by)
		mm.set_instance_transform(i,Transform3D(shape,Vector3(x,y,z)))


func _scrape(t: float, cut: float) -> void:
	_arms(false,true,true)
	var enter := 1.-smoothstep(0.,.19,t)
	var leave := smoothstep(.73,.978,t)
	var lift := sin(PI*smoothstep(.397,.482,t))
	var z := -.185+.575*cut-.027*lift
	var x := -.154-.20*z-.014*sin(11.*z)
	var y := _bed._surface(Vector2(x,z))-.019+.063*lift
	var blade := _hands._chip
	blade.position = Vector3(x,y,z)+Vector3(.64,.08,.55)*enter+Vector3(.33,.096,.46)*leave
	blade.position.y += .141*sin(enter*PI)+.038*sin(leave*PI)
	blade.basis = Basis(Vector3.BACK,-.32)*Basis(Vector3.RIGHT,.31-.45*cut)*Basis(Vector3.UP,1.43)
	# Turn the cutting edge across the run. The hand stays on the right.
	var grip := blade.transform.translated_local(Vector3(0,.154,0))
	grip.basis *= Basis(Vector3.UP,-1.43)
	_hands._grip(grip)


func _press(t: float) -> void:
	_arms(true,false)
	var away := 1.-smoothstep(0.,.22,t)+smoothstep(.757,1.,t)
	var back := smoothstep(.45,.57,t)
	var push := smoothstep(.22,.448,t)-back+smoothstep(.57,.731,t)
	var hand := _hands._left
	hand.pose(Vector4(.15,.18,.21,.27)-Vector4.ONE*.106*push,.31,.26)
	var wrist := hand.wrist
	wrist.basis = Basis(Vector3.UP,1.04)*Basis(Vector3.RIGHT,-.154-.047*push)
	wrist.position = Vector3(.283-.124*push,.134+.017*push+.064*sin(PI*back),.055+.109*back)
	wrist.position += Vector3(.39,.054,.57)*away
	hand.aim_sleeve(wrist.position+Vector3(.21,.013,.47))


func _marker(t: float, seconds: float) -> void:
	var lean := 1.-smoothstep(.217,.468,t)
	var set_down := smoothstep(.42,.5,t)
	var post := _bed._stake
	post.position = Bed.STAKE+Vector3.UP*.013*(1.-set_down)
	post.basis = Basis(Vector3.BACK,-.528*lean)*Basis(Vector3.RIGHT,.27*lean)
	# The soaked tails cling to the stick. His left fingers tease them
	# out from the knot, slide to the end and let go.
	var untwist := smoothstep(.536,.713,t)
	var flick := smoothstep(.71,.79,t)
	var swing := .548*(1.-untwist)-.23*untwist*(1.-flick)
	swing += .042*sin(3.*seconds)*flick
	var shape := Basis(Vector3.BACK,swing)*Basis(Vector3.RIGHT,-.14*(1.-untwist))
	_tails.transform = Transform3D(shape,KNOT-shape*KNOT)


func _adjust(t: float) -> void:
	var left := t>.365 and t<.94
	_arms(left,true)
	var away := 1.-smoothstep(.0,.217,t)+smoothstep(.763,1.,t)
	var release := 1.-smoothstep(.152,.224,t)+smoothstep(.718,.811,t)
	var post := _bed._stake.transform
	var hold := post.translated_local(Vector3(0,.132,0))
	hold.origin += Vector3(.39,.04,.447)*away
	_hands._grip(hold,release)
	if not left:
		return
	var reach := 1.-smoothstep(.365,.536,t)+smoothstep(.719,.94,t)
	var slide := .31+.66*smoothstep(.536,.713,t)
	var at := KNOT+Vector3(-.105*slide,-.014*slide-.063*slide*slide,.013*sin(slide*8.)+.033*slide)
	at = post*(_tails.transform*at)
	var hand := _hands._left
	hand.pose(Vector4(.544,.61,.68,.727)-Vector4(.341,.187,.143,.114)*reach,.563-.324*reach,.16)
	var wrist := hand.wrist
	wrist.basis = Basis(Vector3.UP,1.14)*Basis(Vector3.BACK,-.36)
	var tip := wrist.get_bone_global_pose(3)*Vector3(.0,-.009,-.015)
	wrist.position = Vector3(-at.x,at.y,at.z)-wrist.basis*tip
	wrist.position += Vector3(.45,-.012,.4)*reach
	hand.aim_sleeve(wrist.position+Vector3(.23,-.106,.475))
