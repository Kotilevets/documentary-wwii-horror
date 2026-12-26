extends Node3D
## A view west through the small opening in IzbaA. Both yards lie beyond the
## playable ground. There are no new sound walls, cover, collisions or patrol
## targets. The fire draws on the Glinnoe records. Both yards are fictional.

const WEST := [Vector3(-42.,0.,-5.45),Vector3(-37.3,0.,1.3)]
const FOCUS := [Vector3(-38.6,3.54,-5.45),Vector3(-33.9,3.34,1.3)]
const TIMBER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float heat = 0.;
varying vec3 wood;
void vertex(){wood=VERTEX;}
void fragment(){
	float grain = sin(133.*wood.y+2.*sin(4.7*wood.x+wood.z)+sin(9.1*wood.z));
	float cut = COLOR.r;
	float pane = smoothstep(.5,.65,cut);
	float ash = smoothstep(1.7,3.7,wood.y+sin(7.*wood.x+.62*wood.y)*.24);
	ALBEDO = vec3(mix(cut,.02,pane)*(.94+.06*grain)*(1.-.78*ash*heat));
	EMISSION = vec3(pane*heat*(.84+.17*sin(wood.x*3.1)));
	ROUGHNESS = .91;
}
"""

## A soft glow over the yard, turbulent tongues on the eaves and a column
## of smoke leaning with the rain. Each instance has its own width, height,
## seed and stage of ignition. No global shader clock while the game pauses.
const FIRE := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://src/rendering/shaders/film_common.gdshaderinc"
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float seconds = 0.;
uniform float heat = 0.;
varying flat vec3 params;
varying flat float haze;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	float seed=INSTANCE_CUSTOM.x;
	float size_x=length(MODEL_MATRIX[0].xyz);
	float size_y=length(MODEL_MATRIX[1].xyz);
	float kind=INSTANCE_CUSTOM.z;
	float gain=smoothstep(INSTANCE_CUSTOM.y,.98,heat);
	vec3 right=normalize(vec3(INV_VIEW_MATRIX[0].x,.001,INV_VIEW_MATRIX[0].z));
	vec3 up=vec3(.0,1.,.0);
	if(kind>.9){
		float t=fract(seed+seconds*(.18+.09*INSTANCE_CUSTOM.w));
		vec3 gust=vec3(3.4*t*t+.48*t*sin(14.*t+seed*74.),t*(4.2+seed*4.),
				-t*t*1.95+t*sin(9.*t+seed*71.));
		p+=gust;
		gain*=smoothstep(.0,.11,t)*(1.-smoothstep(.41,1.,t));
		up+=vec3(.41,.0,-.17);
	}else if(kind>.3 && kind<.6){
		// The plumes follow the same wind as the cinders.
		up+=vec3(.31+.04*sin(.63*seconds+seed),.0,-.16+.03*sin(.44*seconds));
	}else if(kind<.3){
		float flick=.934+.066*sin(seconds*(3.+seed*1.31)+seed*62.);
		size_y*=mix(.12,1.,gain)*flick;
	}
	haze=exp(-.017*distance(CAMERA_POSITION_WORLD,p));
	params=vec3(seed,gain,kind);
	MODELVIEW_MATRIX=VIEW_MATRIX * mat4(vec4(right*size_x,.0),vec4(up*size_y,.0),
			vec4(INV_VIEW_MATRIX[2].xyz,.0),vec4(p,1.0));
}
void fragment(){
	float seed=params.x;
	float a=params.y;
	float kind=params.z;
	float x=UV.x*2.-1.;
	float y=1.-UV.y;
	float shade=1.;
	if(kind>.9){
		a*=1.-smoothstep(.1,.94,length(vec2(x,2.*y-1.)));
		shade=1.64;
	}else if(kind>.6){
		float f=max(.0,1.-dot(vec2(x,y*2.-1.),vec2(x,y*2.-1.)));
		a*=f*f*f*.31;
		shade=.84;
	}else if(kind>.3){
		vec2 uv=vec2(x*.34-seed,y*.91-seconds*.061);
		float w=texture(clouds,uv).r;
		float detail=texture(clouds,uv*2.7+vec2(.0,seconds*.063)).r;
		float width=.23+.53*y+.17*w;
		float edge=abs(x-.16*(w-.5))+.32*(.51-w)+.15*(.5-detail);
		float smoke=1.-smoothstep(.12*width,width,edge);
		a*=smoke*smoothstep(.0,.16,y)*(1.-smoothstep(.48,1.,y))*(.36+.56*w);
		shade=mix(.025,.16,w*w)+.53*(1.-smoothstep(.02,.31,y));
	}else{
		vec2 uv=vec2(x*.27+seed,y*.34-seconds*.124);
		float w=texture(clouds,uv).r;
		float fine=texture(clouds,uv*2.5+vec2(.1*seed,seconds*.045)).r;
		float curl=.46*(w-.5)+.19*(fine-.5);
		float edge=abs(x+.14*y+curl)*.85+y+.41*(.5-w)+.19*(.5-fine);
		a*=(1.-smoothstep(.55,.95,edge))*smoothstep(.0,.12,y);
		shade=mix(.48,2.52,1.-smoothstep(.12,.79,edge));
	}
	ALBEDO=film_finish(mono_grade(min(1.,sqrt(shade))),SCREEN_UV,FRAGCOORD.xy,TIME);
	ALPHA=a*haze;
}
"""

var intensity := Vector2.ZERO
var _story: InvasionSequence
var _wind := .0
var _moving := true
var _sky: Array[Node3D] = []
var _fires: Array[ShaderMaterial] = []
var _houses: Array[ShaderMaterial] = []
var _pools: Array[OmniLight3D] = []
var _embers: Array[MultiMeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
static var _texture: ImageTexture


func fire_points() -> Array[Vector3]:
	return [to_global(FOCUS[0]),to_global(FOCUS[1])]


func attach(level: Node3D) -> void:
	name = "VillageFire"
	_story = level.get_node("Invasion") as InvasionSequence
	level.add_child(self)
	if not _texture:
		var noise := FastNoiseLite.new()
		noise.seed = 92542
		noise.frequency = .032
		noise.fractal_octaves = 4
		var field := noise.get_seamless_image(192,192)
		field.generate_mipmaps()
		_texture = ImageTexture.create_from_image(field)
	_rng.seed = 2593
	var timber := Shader.new()
	timber.code = TIMBER
	var fire := Shader.new()
	fire.code = FIRE
	for i in 2:
		var yard := Node3D.new()
		yard.name = "FarFarm" if i==0 else "NearFarm"
		add_child(yard)
		yard.position = WEST[i]
		yard.rotation.y = PI*.5
		var house := House.new()
		var boards := ShaderMaterial.new()
		boards.shader = timber
		house.build(yard,i,boards)
		_houses.append(boards)
		var sky := Node3D.new()
		sky.name = "RoofFire"
		yard.add_child(sky)
		_sky.append(sky)
		var mat := ShaderMaterial.new()
		mat.shader = fire
		# BasePass replaces the opaque image at priority 100.
		mat.render_priority = 101
		mat.set_shader_parameter("clouds",_texture)
		_fires.append(mat)
		_ignite(i,sky,mat)
		var glow := OmniLight3D.new()
		glow.set_meta(&"visual_bounce",true)
		glow.position = Vector3(.1,2.66,4.35)
		glow.omni_range = 7.5
		glow.omni_attenuation = .78
		glow.light_specular = .0
		glow.light_volumetric_fog_energy = .12
		glow.shadow_enabled = false
		sky.add_child(glow)
		_pools.append(glow)
	GameState.settings_changed.connect(_refresh)
	_refresh()
	# The level chooses start, retry or skip after attaching this node.
	_sync.call_deferred()


func _refresh() -> void:
	_moving = not GameState.flag("reduce_motion")
	for embers in _embers:
		embers.visible = _moving and GameState.flag("scenery") and GameState.graphics_quality()>0
	_paint()


func _process(delta: float) -> void:
	if _moving:
		_wind += delta
	_sync()


func _sync() -> void:
	if _story.beat==InvasionSequence.Beat.PROLOGUE and _story.prologue_time>.0:
		var t := 25.*(1.-clampf(_story._timer/_story.prologue_time,.0,1.))
		intensity = Vector2(smoothstep(15.,19.,t),smoothstep(20.3,25.,t))
	else:
		intensity = Vector2.ONE
	_paint()


func _paint() -> void:
	for i in 2:
		var level := intensity[i]
		_sky[i].visible = level>.001
		var heat := Flicker.light(level,.13,_wind,2.41*i) if _moving else level
		_pools[i].light_energy = heat*3.2
		_houses[i].set_shader_parameter("heat",heat)
		_fires[i].set_shader_parameter("heat",level)
		_fires[i].set_shader_parameter("seconds",_wind if _moving else .0)


func _ignite(i: int, parent: Node3D, mat: ShaderMaterial) -> void:
	var plumes := []
	var sparks := []
	var crest := 4.12 if i==0 else 3.92
	# Distant smoke, then the glow at the eaves and separate tongues in
	# front of the wooden gable. The window frames occlude the lit panes.
	_add(plumes,Vector3(.32,crest-.8,.95),8.,12.6,.41,.13)
	_add(plumes,Vector3(1.4,2.32,2.52),5.41,8.35,.41,.31)
	_add(plumes,Vector3(.0,-1.7,3.62),11.,11.1,.71,.01)
	_add(plumes,Vector3(-.84,1.4,3.57),4.4,4.18,.71,.06)
	for j in 14:
		var x := -.03+(j-6.5)*.37
		var h := crest-absf(x)*.52
		var delay := .39*absf(x)/2.56
		_add(plumes,Vector3(x,h-.63,3.28),_rng.randf_range(.68,1.25),_rng.randf_range(1.42,3.34),.1,delay)
	for j in 8:
		var x := -2.04+j*.575
		_add(plumes,Vector3(x,crest-.45,_rng.randf_range(-2.2,2.6)),1.57,_rng.randf_range(1.33,3.78),.1,.41)
	for j in 6:
		_add(plumes,Vector3(-2.61,2.1,j-2.25),1.02,_rng.randf_range(.81,2.16),.1,.53)
	for j in 54:
		_add(sparks,Vector3(_rng.randf_range(-2.3,2.3),crest-.51,_rng.randf_range(-1.,3.12)),
				_rng.randf_range(.018,.054),_rng.randf_range(.074,.141),1.,.19)
	_batch(parent,mat,plumes,"SmokeAndFlame")
	_embers.append(_batch(parent,mat,sparks,"RisingEmbers"))


func _add(group: Array, foot: Vector3, w: float, h: float, kind: float, delay: float) -> void:
	group.append([Transform3D(Basis.from_scale(Vector3(w,h,1.)),foot),Color(_rng.randf(),delay,kind,_rng.randf())])


func _batch(parent: Node3D, mat: ShaderMaterial, parts: Array, label: String) -> MultiMeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.center_offset = Vector3(.0,.5,.0)
	mesh.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = parts.size()
	for i in parts.size():
		batch.set_instance_transform(i,parts[i][0])
		batch.set_instance_custom_data(i,parts[i][1])
	batch.custom_aabb = AABB(Vector3(-9,-2,-7),Vector3(18,19,17))
	var piece := MultiMeshInstance3D.new()
	piece.name = label
	piece.multimesh = batch
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(piece)
	return piece


class House:
	extends "res://src/rendering/hamlet.gd"

	func build(yard: Node3D, index: int, mat: ShaderMaterial) -> void:
		var label := "WestYard%d"%index
		_place(yard,label,Vector3.ZERO,117.,_farm.bind(index))
		var building := yard.get_node(label) as MeshInstance3D
		building.material_override = mat

	func _farm(index: int) -> void:
		var ridge := 1.42 if index==0 else 1.22
		var dx := 2.64 if index==0 else 2.43
		var length := 2.8
		for i in 12:
			var y := (i+.5)*.225
			var grain := .062+.009*((i*13)%5)
			var cap := .41 if i%2 else .0
			for side in [-1.,1.]:
				var s := float(side)
				_board(Vector3(.0,y,s*length),Vector3(dx*2.+cap,.211,.185),grain)
				_board(Vector3(s*dx,y,.0),Vector3(.191,.211,length*2.+.41-cap),grain*.82)
		var width := dx+.29
		var depth := length+.37
		_gable(width,depth,2.7,ridge,.24)
		_chimney(Vector3(1.37,.0,-1.45),4.59)
		var pitch := atan2(ridge,width)
		var rafter := Vector2(width,ridge).length()
		for side in [-1.,1.]:
			var s := float(side)
			for j in 22:
				var x := width*((j+.5)/11.-1.)
				var h := ridge*(1.-absf(x)/width)
				_board(Vector3(x,2.7+h*.5,s*(length+.057)),Vector3(width/11.-.008,h,.077),TIMBER)
				_board(Vector3(s*width*.5,2.71+ridge*.5,depth*((j+.5)/11.-1.)),
						Vector3(rafter+.18,.113,depth/11.-.006),.039+.006*(j%4),Basis(Vector3.BACK,-s*pitch))
			_window(Vector3(s*1.14,1.44,length+.091),.0,true,.93)
			for j in 2:
				_window(Vector3(s*(dx+.091),1.44,1.26-j*2.52),s*PI*.5,true,.84)
		# Two split-rail hurdles at different angles, broken where the road
		# comes through. The frontmost rail is still west of the boundary.
		var sign_x := 1. if index==0 else -1.
		for i in 6:
			var x := (i-2.5)*1.31
			var lean := .012*(i-2.)
			_board(Vector3(x,.66,4.2+lean),Vector3(.128,1.36,.134),TIMBER,Basis(Vector3.BACK,lean))
			if i==5 or i==index+1:
				continue
			for y in [.49,.98]:
				_board(Vector3(x+.655,y,4.123),Vector3(1.48,.105,.07),EDGE,Basis(Vector3.BACK,lean))
		_wheel(Vector3(sign_x*2.95,.57,4.29),.14)
