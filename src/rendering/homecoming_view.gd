extends Node3D
## The sky is over a separate treeline. The burnt street must never stand
## in for Sanniki. The fictional yard first appears after the cut.
const Flight := preload("res://src/rendering/homecoming_flight.gd")
const Yard := preload("res://src/rendering/homecoming_yard.gd")
const Shelter := preload("res://src/rendering/homecoming_shelter.gd")
const School := preload("res://src/rendering/homecoming_school.gd")
const Mark := preload("res://src/rendering/homecoming_mark.gd")
const Rig := preload("res://src/rendering/garrison_leaf.gd")
const Motion := preload("res://src/rendering/motion83.gd")
const Acting := preload("res://src/rendering/performance84.gd")
const ROOM := Vector3(100.,0.,0.)
const HUT := Vector3(5.,0.,-1.)
const SKY_CODE := """
shader_type sky;
float hash(vec2 p){return fract(sin(dot(mod(p,512.),vec2(12.9898,78.233)))*43758.5453);}
float cloud(vec2 p){
	vec2 i=floor(p),u=fract(p);u=u*u*(3.0-2.0*u);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),u.x),u.y);
}
void sky(){
	vec3 dir=EYEDIR;
	float h=max(0.,dir.y);
	vec2 uv=dir.xz/(.12+h)*2.1;
	float f=0.;
	float amp=.57;
	for(int i=0;i<6;i++){
		f+=amp*cloud(uv);
		amp*=.52;
		uv=mat2(vec2(1.59,1.35),vec2(-1.35,1.59))*uv;
	}
	vec3 dusk=mix(vec3(.84,.72,.56),vec3(.11,.223,.326),pow(h,.52));
	vec3 cloudcolor=mix(vec3(1.,.945,.84),vec3(.32,.357,.377),smoothstep(.42,.93,f));
	vec3 c=mix(dusk,cloudcolor,smoothstep(.35,.68,f));
	COLOR=c+vec3(1.,.87,.63)*pow(max(0.,dot(dir,normalize(vec3(-.72,.38,-.6)))),9.)*.58;
}
"""
var camera := Camera3D.new()
var weather := Environment.new()
var day := DirectionalLight3D.new()
var yard := Yard.new()
var school := School.new()
var shelter := Shelter.new()
var flight := Flight.new()
var board := Mark.new()
var notebook := Mark.new()
var neighbor := Rig.Brother.new()
var _distance := 0.
var _motion := 1.


func build() -> void:
	_motion = GameState.motion_scale()
	add_child(camera)
	camera.near = .023
	camera.far = 245.
	camera.current = true
	camera.environment = weather
	var sky := Sky.new()
	var atmosphere := ShaderMaterial.new()
	atmosphere.shader = Shader.new()
	atmosphere.shader.code = SKY_CODE
	sky.sky_material = atmosphere
	weather.sky = sky
	weather.background_mode = Environment.BG_SKY
	weather.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	weather.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	weather.fog_light_color = Color(.762,.726,.657)
	weather.fog_sky_affect = .083
	weather.ssao_enabled = GameState.graphics_quality()>0 and RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless"
	weather.ssao_radius = .38
	weather.ssao_intensity = 1.61
	weather.fog_height = .32
	weather.fog_height_density = .24
	weather.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	weather.tonemap_white = 3.2
	add_child(day)
	day.rotation_degrees = Vector3(-28, -46.,0.)
	day.light_color = Color(1.,.862,.686)
	day.shadow_enabled = GameState.graphics_quality()>0
	day.directional_shadow_max_distance = 31.
	day.shadow_blur = 1.53
	for part in [yard,school,flight]:
		add_child(part)
		part.build()
	school.position = ROOM
	yard.add_child(shelter)
	shelter.position = HUT
	shelter.build()
	yard.add_child(board)
	board.build(false)
	school.add_child(notebook)
	notebook.build(true)
	yard.add_child(neighbor)
	var cloth := Shader.new()
	cloth.code = Rig.Captives.CLOTH.replace("vec3(m)", "vec3(.69,.544,.401)*m")
	var tier := GameState.graphics_quality()
	neighbor.fit(Rig.Captives.PLACES[0][0],cloth,tier,Rig.Captives.Tailor.new().cut(0,tier),"home_neighbor")
	neighbor.extend_rig()
	neighbor.scale = Vector3.ONE*.934
	neighbor.reveal(1.)
	neighbor.position = Vector3(1.72,0.,-.13)
	neighbor.rotation.y = .63
	pose(0,0.,Vector2.ZERO)


func _aim(at: Vector3, target: Vector3, angle: float, pan: Vector2) -> void:
	camera.position = at
	camera.look_at(target,Vector3.UP)
	camera.rotate_object_local(Vector3.UP,pan.x)
	camera.rotate_object_local(Vector3.RIGHT,pan.y)
	camera.fov = angle


func _waiting(stage: int, t: float) -> void:
	# The woman hears him at the gate, starts to raise a hand and
	# touches her kerchief instead. Her boots stay planted throughout.
	var gate := stage==2
	var walking := stage==3
	var listen := smoothstep(.72,1.48,t) if gate else 1.
	var approach := smoothstep(.0,5.44,t) if walking else (0. if gate else 1.)
	var attend := (smoothstep(4.17,5.42,t) if walking else (0. if gate else 1.))
	var touch := (smoothstep(1.12,2.46,t)-smoothstep(3.39,4.96,t)) if walking else 0.
	var nod := (smoothstep(2.29,2.73,t)-smoothstep(2.73,3.37,t)) if walking else 0.
	var shift := (smoothstep(1.37,3.49,t) if walking else (0. if gate else 1.))*_motion
	var clock := (t if gate else 1.48+t) if stage<4 else 6.92+t
	var hesitate := (smoothstep(.72,1.22,t)-smoothstep(1.41,2.1,t))*_motion if walking else .0
	var release := (smoothstep(3.47,3.98,t)-smoothstep(4.14,5.25,t))*_motion if walking else .0
	var breath := .005*neighbor.breathe103(clock,1.31,.25,.0,false,GameState.flag("reduce_motion"),1.-.86*hesitate)*_motion
	var weight := Vector3(-.007*shift,.876+breath-.009*release,.013-.038*shift+.019*hesitate)
	var turn := 1.55+.78*listen-.32*approach-.39*attend
	var eyes := (smoothstep(.53,.69,t)-listen) if gate else 0.
	var watch := (smoothstep(3.92,4.08,t)-attend) if walking else 0.
	var chin := -.22+.178*listen-.151*nod-.203*attend+.044*hesitate-.039*release
	neighbor.stand(weight,-.084+.034*listen-.046*attend-.02*release,1.58+.18*listen-.156*attend,chin,turn)
	neighbor.expression(clock,0.,Vector2(-1.24*eyes+1.1*watch,-1.6*watch-.48*attend),INF,false)
	# Recognition at the gate. The mouth stays set through the touch at
	# the kerchief and softens only as she lowers her hand.
	var concern := .27+.28*listen+.19*hesitate-.16*release-.24*attend
	var corners := -.11-.08*touch+.05*release+.09*attend
	Acting.stage(neighbor.fabric,clock,corners,concern,.24+.25*listen,1.31,.27*eyes+.13*watch)
	# Rather than reaching for a fixed point on the chest, follow the
	# kerchief knot under her chin throughout the nod. The finger pad is
	# measured in the palm mesh's local coordinates.
	var chest := Transform3D(neighbor.spine,neighbor.hips)
	var head := neighbor.get_bone_pose(1)
	var reach := head.basis*Basis(Vector3.RIGHT,.29)
	var grip := reach*Basis(Vector3.FORWARD,-.25)
	var tip := head*Vector3(.013-.012*nod,-.128,-.134)
	var rest := chest*Vector3(.059+.028*hesitate,.196+breath+.024*hesitate,-.201-.023*hesitate)
	var palm := rest.lerp(tip-grip*Vector3(-.00976,.094,-.013),touch)
	palm += neighbor.spine*Vector3(.076,.023,-.113)*sin(PI*touch)
	neighbor.hold(1,palm,.26+.74*touch,neighbor.spine.slerp(reach,touch))
	var other := chest*Vector3(-.059+.033*touch,.24+breath-.023*release,-.213)
	neighbor.hold(0,other,.26+.21*touch,neighbor.spine)
	neighbor.gesture105(0,clock,.23+.19*hesitate-.16*release,_motion<.5,preload("res://src/rendering/palm87.gd").Form.REACH)
	neighbor.gesture105(1,clock,.25*(1.-touch),_motion<.5,preload("res://src/rendering/palm87.gd").Form.REACH)
	# Lock the middle fingertip to the kerchief at full extension.
	neighbor.fabric.set_shader_parameter(&"curl_right",neighbor.fabric.get_shader_parameter(&"curl_right")*(1.-touch))
	neighbor.garment.dress(neighbor,neighbor.fabric,clock,_motion<.5)


func pose(stage: int, t: float, pan: Vector2) -> void:
	school.visible = stage>=9
	flight.visible = stage<=1
	yard.visible = not school.visible and not flight.visible
	day.visible = not school.visible
	var dusk := smoothstep(.1,2.1,t) if stage==8 else 0.
	weather.ambient_light_color = Color("b9cad7").lerp(Color("879fbf"),dusk)
	weather.fog_light_color = Color("cec5af").lerp(Color("435575"),dusk)
	weather.background_energy_multiplier = lerpf(1.,.112,dusk)
	day.light_color = Color("ffdbab").lerp(Color("adc4e1"),dusk)
	# Keep the flame in the recess warm as the remaining daylight fails.
	var wick := shelter.get_node("Lamplight") as OmniLight3D
	var embers := shelter.get_node("Embers") as OmniLight3D
	var wavering := (.022*sin(t*4.9)+.013*sin(t*7.7))*_motion*dusk
	wick.light_energy = lerpf(.65,1.13,dusk)+wavering
	embers.light_energy = lerpf(.38,.51,dusk)-wavering*.5
	weather.ambient_light_energy = .49 if school.visible else lerpf(.67,.147,dusk)
	weather.tonemap_exposure = .94 if school.visible else lerpf(.96,.75,dusk)
	weather.fog_enabled = yard.visible
	weather.fog_density = lerpf(.012,.018,dusk) if yard.visible else 0.
	day.light_energy = lerpf(1.38,.13,dusk)
	var u := smoothstep(0.,2.8,t)
	var turn := pan*_motion
	if stage<2:
		var s := t if stage==1 else 0.
		flight.pose(s)
		var dip := smoothstep(4.47,7.36,s)*(1.-smoothstep(7.43,10.45,s))
		var v := Vector3(0.,.788,-1.).lerp(Vector3(.01,2.02,-1.),dip)
		var eye := Vector3(0,0,0)
		_aim(eye,v,57.-8.*dip,turn*.36)
		return
	if stage<=8:
		_waiting(stage,t)
		shelter.cover(1. if stage==8 else clampf(t/3.,0.,1.) if stage==7 else 0.)
	var stove := Vector3(-.523,1.225,1.831)
	var sign_at := Vector3(-.89,1.032,.878)
	var gate := Vector3(0.,1.35,9.)
	var walk := Vector3(0.,1.26,3.07)
	var view := Vector3(-.1,1.17,.085)
	var stop := Vector3(5.47,1.3,2.86)
	var roof := HUT+Vector3(.1,.84,0.)
	var seat := Vector3(0.,1.10,.27)
	var book := Vector3(.026,1.12,-.077)
	var wide := Vector3(0.,1.042,-3.12)
	var page := Vector3(0.,.705,-.34)
	match stage:
		2:
			_aim(gate,view,55.,turn)
		3:
			var p := smoothstep(0.,5.44,t)
			var sway := sin(PI*p)*_motion
			var foot := Vector3(.042*sin(5.04*t),.021*cos(t*10.08),.0)*sway
			_aim(gate.lerp(walk,p)+foot,view,55.,turn)
		4,5:
			var p := u if stage==4 else 1.
			_aim(walk.lerp(stove,p),view.lerp(sign_at,p),lerpf(55.,36.,p),turn*.45)
			if stage==5:
				board.draw_to(clampf(t/3.,0.,1.))
		6,7:
			_aim(stop,roof,53.,turn)
		8:
			var p := smoothstep(.0,3.7,t)
			_aim(stop.lerp(HUT+Vector3(-.116,.746,2.38),p),roof.lerp(HUT+Vector3(.024,.394,.578),p),lerpf(53.,46.,p),turn*.62)
		9,10,11:
			var aside := smoothstep(.02,1.76,t)*(1.-smoothstep(4.46,6.51,t)) if stage==10 else 0.
			_aim(ROOM+seat,ROOM+wide+Vector3(1.32,-.53,0.)*aside*_motion,59.,turn)
		12,13:
			var p := u if stage==12 else 1.
			_aim(ROOM+seat.lerp(book,p),ROOM+wide.lerp(page,p),lerpf(59.,37.,p),turn*.41)
			if stage==13:
				notebook.draw_to(clampf(t/3.,0.,1.))
		_:
			# Leave the textile visible to the left of the witness cards.
			_aim(ROOM+Vector3(.002,1.126,-.155),ROOM+Vector3(.004,.705,-.346),39.,Vector2.ZERO)
