extends RefCounted
## The sitter's eye is on the other side of the tripod. A single world and
## camera keep the wind and tree line continuous as the print changes hands.
const Plate := preload("res://src/rendering/album_plate.gd")
const Writer := preload("res://src/rendering/photo_inscription.gd")
const Man := preload("res://src/rendering/camp_photographer.gd")
const Props := preload("res://src/rendering/study_props.gd")
const DARKROOM := """
shader_type canvas_item;
uniform float time;
uniform float memory;
uniform float iris;
void fragment(){
	vec3 c=texture(TEXTURE,UV).rgb;
	vec2 d=(UV-.5)*vec2(1.33,1.);
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy)+time,vec2(.06711056,.00583715))))-.5;
	float y=dot(c,vec3(.25,.64,.11));
	vec3 lifted=c*vec3(1.04,1.02,.957)+vec3(.018,.028,.031);
	vec3 toned=mix(vec3(y),lifted,.93);
	toned=mix(toned,toned*vec3(1.041,1.014,.967),smoothstep(.26,.91,y));
	toned=(toned-.38)*1.127+.38;
	vec3 silver=mix(vec3(.092,.083,.074),vec3(1.06,1.019,.894),smoothstep(.035,.982,y));
	toned=mix(toned,mix(silver,toned,.32),memory);
	float r=length(d);
	float gate=1.-smoothstep(.9-iris,1.05-iris,r);
	COLOR=vec4((toned*(1.-(.39+.28*memory)*r*r)+(.012+.027*memory)*grain)*gate,1.);
}"""
var plate := Plate.new()
var man := Man.new()
var past := Node3D.new()
var _key := OmniLight3D.new()
var _filter := ShaderMaterial.new()
var _still := false
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO
var _lens := 30.
var _ready_view := false


func build(world: Plate.Clearing, screen: SubViewportContainer, quality: int, plot: int, still: bool) -> void:
	_still = still
	plate.build(world,screen,quality,plot)
	plate.print_card.inscribe(Writer.texture())
	_filter = plate.light.filter
	_filter.shader = Shader.new()
	_filter.shader.code = DARKROOM
	past.name = "AtTheTripod"
	past.position = Vector3(.0,.0,-.96)
	world.add_child(past)
	past.add_child(man)
	man.build(quality)
	Props.rest(past,"case",Vector3(.699,.004,-.12),.41)
	Props.rest(past,"flask",Vector3(.466,.005,.014),-.14)
	past.add_child(_key)
	_key.light_color = Color("ffe4c0")
	_key.light_energy = 1.18
	_key.light_specular = .61
	_key.omni_range = 3.51
	_key.omni_attenuation = 1.18
	_key.position = Vector3(-1.04,2.38,1.11)
	past.hide()


func light(memory: bool, iris: float) -> void:
	_filter.set_shader_parameter("memory",1. if memory else .0)
	_filter.set_shader_parameter("iris",iris if not _still else .0)
	plate.tree.visible = not memory
	past.visible = memory


func friends(t: float, mouth: float, reply: float, shift: float, turn: Vector2) -> void:
	plate.pair.reply = reply
	plate.pose(t,1.,1.,.0,mouth,_still)
	var eye := Vector3(lerpf(.23,-.27,shift),1.098,2.023)
	var aim := Vector3(lerpf(-.085,.085,shift)+turn.x,1.145-turn.y,.215)
	plate.frame(eye,aim,24.3,t,.128)


func print_at(t: float, flipped: float, distance: float, offset: Vector2, tilt: Vector2) -> void:
	plate.pose(t,1.,1.,.0,.0,_still)
	var face := plate.pair.card_pose()
	plate.pair.turn_print(flipped)
	plate.print_card.transform = plate.pair.card_pose()
	var target := face.origin+face.basis*Vector3(offset.x,offset.y,.0)
	var eye := target+face.basis*Vector3(tilt.x,tilt.y,distance)
	plate.frame(eye,target,32.,t,.14,face.basis.y)


func camera_at(t: float, eye: Vector3, aim: Vector3, angle: float, dt := .0) -> void:
	var blend := 1. if not _ready_view or dt<=.0 or _still else 1.-exp(-dt*6.4)
	_ready_view = true
	_eye = _eye.lerp(eye,blend)
	_aim = _aim.lerp(aim,blend)
	_lens = lerpf(_lens,angle,blend)
	var cam := plate.camera
	cam.global_transform = past.global_transform*Transform3D(Basis.looking_at(_aim-_eye,Vector3.UP),_eye)
	cam.fov = _lens
	cam.reset_physics_interpolation()
	plate.light.sample(t,false,_eye.distance_to(_aim)+.151,.119)


func detail(t: float, selected: int, delta: float, turn: Vector2) -> void:
	var eye: Vector3 = [Vector3(-.913,1.27,.47),Vector3(-.141,1.567,.581),Vector3(.379,1.378,.571)][selected]
	var aim: Vector3 = [man.release_tip(),man.bird_center(),Man.LENS][selected]
	camera_at(t,eye,aim+Vector3(turn.x,-turn.y,.0)*.26,23.1,delta)
