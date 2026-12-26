extends Node3D
## Visual detail on top of the old collision hulls. No change to nav or AI.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const Studies := preload("res://src/rendering/study_props.gd")
const LIGHT := Color(.54,.46,.39,.66)
const BLACK := Color(.042,.036,.03,.19)
const WOOD := Color(.16,.109,.064,.26)
const START := Vector3(3.64, .75, -37.5)
const SIGNAL := preload("res://assets/audio/sfx/road_signal.ogg")
var spent := false
var time := -1.
var pieces := Joinery.new()
var debris := Node3D.new()
var light := OmniLight3D.new()
var spark := MeshInstance3D.new()
var mist: Array[MeshInstance3D] = []
var signal_sound := AudioStreamPlayer3D.new()
var rng := RandomNumberGenerator.new()


func attach(level: Node3D) -> void:
	name = "OctoberAsh"
	level.add_child(self)
	pieces.prepare(GameState.graphics_quality())
	rng.seed = 11101942
	add_child(debris)
	debris.name = "Foundations"
	pieces.begin()
	for side in [-1, 1]:
		for i in 4:
			if side == -1 and i == 1:
				continue # keep the remembered house clear
			_yard(side, i)
	_notice()
	pieces.end(debris, "Fireplaces")
	if Studies.enabled():
		Studies.rest(debris, "shoe", Vector3(7.31,.05,-40.42), -.27)
		Studies.rest(debris, "messkit", Vector3(-7.09,.05,-35.49), .46)
		Studies.rest(debris, "iron", Vector3(8.13,1.103,-41.), 1.24)
	_make_signal()
	_settings()
	GameState.settings_changed.connect(_settings)


func _settings() -> void:
	debris.visible = GameState.flag("scenery")


func _yard(side: int, index: int) -> void:
	var p := Vector3(7.5*side, 0., -18.-8.*index)
	var flue := p + Vector3(side, 0., .9)
	# Broken limewash and exposed courses below the soot cap. Each row
	# wraps one face only, so the courses on the corners alternate.
	for i in range(10, 37):
		if rng.randf() > .78:
			continue
		var t := rng.randf_range(.155,.344) * (1.-.39*float(i)/37.)
		var lime := Color(t,t*.83,t*.67,.65)
		var rot := Basis(Vector3.UP, PI*.5*(i%4))
		for j in 3:
			var brick := Vector3(-.233+j*.234, i*.116, .35)
			pieces.box(flue+rot*brick,Vector3(.229,.109,.026),lime,rot)
	# Low sills and split logs along the outside edge, not across the path.
	var edge := p + Vector3(2.42*side, .12, 0.)
	var height := rng.randi_range(1,4)
	for i in height:
		var end := edge+Vector3(0., .186*i, rng.randf_range(.36,2.1))
		pieces.tube(edge+Vector3(0.,.186*i,-2.),end,.113,BLACK,.09,9)
		pieces.tube(end,end+Vector3(0.,0.,.012),.076,WOOD,.07,9)
	for t in range(21):
		var spot := p + Vector3(rng.randf_range(-2.51,2.43), .05, rng.randf_range(-2.,2.))
		if absf(spot.x)<5.35:
			continue
		var angle := Basis.from_euler(Vector3(rng.randf_range(-.08,.08),rng.randf_range(-1.,1.),rng.randf_range(-.14,.14)))
		pieces.box(spot, Vector3(rng.randf_range(.11,.52),.06,.12),LIGHT if t%6==1 else BLACK,angle)
	var post := p + Vector3(2.28*side,.0,-1.89)
	pieces.rail(post,post+Vector3(-.36*side,rng.randf_range(.87,2.34),.47),.19,.18,BLACK)
	if index == 2 or (index == 0 and side < 0):
		# A buckled window sash with its mortises open.
		var turn := Basis.from_euler(Vector3(-.26,.53*side,.23))
		var at := p + Vector3(1.48*side, .73, -1.78)
		for x in [-.53, .0, .53]:
			pieces.box(at + turn * Vector3(x,0.,0.),Vector3(.055,1.3,.069),WOOD,turn)
		for y in [-.62,.24,.63]:
			pieces.box(at + turn * Vector3(0.,y,0.),Vector3(1.12,.06,.066),WOOD,turn)


func _notice() -> void:
	# Two remnants of an earlier bill, deliberately no forged official text.
	var at := Vector3(15,1.45,-31.929)
	pieces.box(at, Vector3(.84,1.19,.062), WOOD)
	for i in 6:
		pieces.box(at+Vector3(-.352+i*.141,0.,.04),Vector3(.136,1.17,.029),Color(.27,.204,.128,.3))
	for i in 12:
		var side := -1. if i%2==0 else 1.
		var tab := at + Vector3(side*rng.randf_range(.216,.31),rng.randf_range(-.43,.44),.059+.0007*i)
		pieces.box(tab, Vector3(rng.randf_range(.086,.172),rng.randf_range(.046,.175),.003),
				Color(.39,.362,.297,.63),Basis(Vector3.BACK, rng.randf_range(-.4,.4)))
	for x in [-.29,.29]:
		for y in [-.44,.44]:
			pieces.tube(at+Vector3(x,y,.067),at+Vector3(x,y,.082),.014,BLACK)
	pieces.rail(Vector3(15.,.085,-32.),Vector3(15.73,.062,-31.5),.071,.066,WOOD)


func shape_bread(parent: Node3D) -> void:
	pieces.begin()
	pieces.egg(Vector3.ZERO,Vector3(.054,.039,.084), Color(.255,.145,.07,.63))
	pieces.egg(Vector3(0,.019,0),Vector3(.05,.022,.079), Color(.76,.658,.505,.63))
	pieces.end(parent, "Bread")


func _make_signal() -> void:
	light.light_color = Color(.99,.867,.723)
	light.omni_range = 31.
	light.omni_attenuation = 1.5
	light.light_energy = 0.
	light.shadow_enabled = false
	add_child(light)
	spark.mesh = SphereMesh.new()
	spark.scale = Vector3.ONE*.353
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.,.945,.8)
	spark.material_override = hot
	spark.hide()
	add_child(spark)
	# A soft-edged trail. One continuous rise and fade, no strobe.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform float gain = 0.;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment(){
	float r=length(UV-.5)*2.;
	ALBEDO=vec3(.947,.87,.72);
	float alpha=gain*pow(max(0.,1.-r),2.);
	// Dither before the opaque depth / perception pass, including against sky.
	if (fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715)))) >= alpha) { discard; }
}
"""
	for i in 26:
		var puff := MeshInstance3D.new()
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var card := QuadMesh.new()
		card.size = Vector2.ONE*(8.6 if i == 0 else .91 + i*.047)
		puff.mesh = card
		var vapour := ShaderMaterial.new()
		vapour.shader = shader
		puff.material_override = vapour
		puff.hide()
		add_child(puff)
		mist.append(puff)
	signal_sound.stream = SIGNAL
	signal_sound.unit_size = 27.
	signal_sound.volume_db = -4.
	signal_sound.bus = Sfx.WORLD_BUS
	signal_sound.position = START
	add_child(signal_sound)


func _arc(t: float) -> Vector3:
	return START + Vector3(.42*t, minf(t,1.74)*12. - 2.67*minf(t,1.74)**2 - maxf(0.,t-1.74)*1.15, -.77*t)


func advance(delta: float, watching: bool, pos: Vector3) -> void:
	if not spent and watching and pos.z < -2. and pos.z > -22.:
		spent = true
		time = 0.
		signal_sound.play()
	if time < 0.:
		return
	time += delta
	var fade := smoothstep(.0,.63,time) * (1.-smoothstep(3.16,6.2,time))
	light.position = _arc(time)
	spark.position = light.position
	spark.visible = time < 5.85
	light.light_energy = fade * 11.6
	for i in mist.size():
		var lag := time if i == 0 else (i-1)*.063
		var active := time - lag
		mist[i].position = _arc(lag) + Vector3(.45*active,.14*active,sin(lag*12.)*.046)
		mist[i].visible = active >= 0. and fade > .0
		if mist[i].visible:
			mist[i].material_override.set_shader_parameter("gain",fade*(.96 if i == 0 else .22*(1.-smoothstep(.39,4.,active))))
	if time >= 6.21:
		time = -1.
