extends RefCounted
## Two spaces share a moving practical light. Keep the day shaders and
## material library intact so the reader can later revisit the same site.
const Clearing := preload("res://src/rendering/camp_clearing.gd")
const Interior := preload("res://src/rendering/morning_room.gd")
const Lantern := preload("res://src/rendering/rain_lantern.gd")
const Storm := preload("res://src/rendering/rain_storm.gd")
const TABLE := Vector3(.074,.002,.109)
const GRADE := """
shader_type canvas_item;
uniform float ticks;
void fragment(){
	vec3 s=texture(TEXTURE,UV).rgb;
	vec2 p=(UV-vec2(.5,.47))*vec2(1.26,1.);
	float n=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+ticks,vec2(.06711056,.00583715))))-.5;
	float value=dot(s,vec3(.26,.62,.12));
	vec3 c=mix(vec3(value),s,.81)*1.08;
	c*=1.-.52*dot(p,p);
	c+=vec3(.006,.013,.026)*(1.-value)+.016*n;
	COLOR=vec4(c,1.);
}"""
var lamp := Lantern.new()
var room := Interior.new()
var storm: Storm
var camp: Clearing
var outside: SubViewportContainer
var inside := SubViewportContainer.new()
var drop := MeshInstance3D.new()
var moon: DirectionalLight3D
var air: Environment
var _indoor := ShaderMaterial.new()
var _outdoor := ShaderMaterial.new()
var _still := false


func build(f: Control) -> void:
	camp = f.world
	_still = f.still
	outside = f._stage.get_child(0)
	f._viewport(inside,room)
	f._stage.move_child(inside,1)
	outside.hide()
	room.build(inside)
	_indoor.shader = Shader.new()
	_indoor.shader.code = GRADE
	_outdoor.shader = _indoor.shader
	inside.material = _indoor
	outside.material = _outdoor
	for node in room.get_children():
		if node is OmniLight3D:
			node.light_energy *= .22
		elif node is WorldEnvironment:
			node.environment.ambient_light_color = Color("829fca")
			node.environment.ambient_light_energy = .12
	room.morning.light_color = Color("88beff")
	room.add_child(lamp)
	var bead := SphereMesh.new()
	bead.radius = .003
	bead.height = .012
	bead.material = room._emit(Color("acd9fa"),.54)
	drop.mesh = bead
	room.cup.add_child(drop)
	camp.family.boy.hide()
	camp.family.mother.farewell(0.,"",0.,true,0.,true)
	for worker in camp.stations._workers:
		worker.hide()
	if camp.has_node("Cart"):
		camp.get_node("Cart").hide()
	# The pail is stowed against the wall for the night.
	for key in ["Can","CanContact"]:
		if camp.has_node(key):
			camp.get_node(key).position += Vector3(1.94,0,.54)
	_lights()


func _lights() -> void:
	for node in camp.get_children():
		if node is WorldEnvironment:
			air = node.environment
		elif node is DirectionalLight3D:
			moon = node
		elif node is OmniLight3D:
			node.light_energy = 2.24
			node.light_color = Color("ffb568")
			node.omni_range = 4.61
			Lantern.halo(camp,node.position,2.08,1.3)
		elif node is MeshInstance3D and node.mesh is QuadMesh:
			# Retire the white strips of morning mist.
			node.hide()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("396182")
	air.ambient_light_color = Color("799fcc")
	air.ambient_light_energy = .41
	air.tonemap_exposure = .94
	air.fog_light_color = Color("577da1")
	air.fog_light_energy = .53
	air.fog_density = .034
	air.fog_height_density = .022
	air.fog_sun_scatter = .0
	moon.light_color = Color("9bcaff")
	moon.light_energy = .75
	moon.look_at(Vector3(-.72,-.68,-.54))
	# Windows of the dressing tent and the cook fire, now off duty.
	for item: Array in [[Vector3(4.54,1.34,-3.96),1.61],[Vector3(-5.26,.76,-.42),.85]]:
		var fire := OmniLight3D.new()
		fire.position = item[0]
		fire.light_color = Color("ff9856")
		fire.light_energy = item[1]
		fire.omni_range = 3.8
		camp.add_child(fire)


func exit_room() -> void:
	lamp.reparent(camp,false)
	lamp.hand.set_wetness(.79)
	inside.hide()
	outside.show()
	storm = Storm.new()
	camp.add_child(storm)
	storm.lantern = lamp.source
	storm.setup(camp,GameState.graphics_quality()>0)


func shelter(t: float, lift: float, flash: float) -> void:
	var u := 0. if _still else t
	var rise := smoothstep(1.16,3.15,t)
	room.sample(u,rise,.0,_still)
	room.key.light_energy *= .32
	room._coal.light_energy *= .23
	room.morning.light_energy = .52+flash*2.7
	_indoor.set_shader_parameter("ticks",floorf(u*24.))
	var age := t-4.27
	if age>.75:
		age -= 1.41
	drop.visible = not _still and age>=-.265 and age<0.
	if drop.visible:
		drop.position = Vector3(.001,.074+4.9*(.265*.265-pow(.265+age,2.)),-.001)
	for i in room.ripples.size():
		var ring := room.ripples[i]
		var r := clampf((age-.087*i)/.53,0.,1.)
		ring.visible = not _still and r>0. and r<1.
		if ring.visible:
			ring.scale = Vector3(r,1.,r)
			ring.transparency = .095+.905*r
	var take := smoothstep(1.07,2.82,lift)
	var base := TABLE+Vector3(.127,.192,.097)*take
	lamp.set_at(base,-.17,.036*sin(6.*u)*take,smoothstep(.16,1.14,lift),.54,u)
	var eye := Vector3(.087,.367,1.034)
	var aim := Vector3(-.033,.115,.749)
	var angle := 42.
	if t<3.37:
		var wake := smoothstep(1.43,3.32,t) if not _still else 0.
		eye += Vector3(-.051,.18,-.083)*wake
		aim = aim.lerp(Vector3(.082,.123,.224),wake)
	elif t<6.31:
		eye = Vector3(.248,.263,.617)
		aim = Vector3(.497,.102,.288)
		angle = 28.
	else:
		eye = Vector3(-.071,.415,.798)
		aim = Vector3(.071,.21,.125)+Vector3(.095,.18,.07)*take
		angle = 46.
	room.camera.position = eye
	room.camera.look_at(aim)
	room.camera.fov = angle
	room.camera.reset_physics_interpolation()


func weather(clock: float, rain: float, flash: float) -> void:
	var u := 0. if _still else clock
	moon.light_energy = .71+flash*1.25
	air.fog_light_energy = .55+flash*.44
	camp.sample(u*1.87)
	camp._cloth.set_shader_parameter("wind_time",u*1.94)
	_outdoor.set_shader_parameter("ticks",floorf(u*24.))
	storm.sample(u,rain,_still)
