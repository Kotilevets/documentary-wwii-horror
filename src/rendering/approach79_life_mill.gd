extends Node3D
## Twelve weathered paddles. The entering float drives both the splash
## and the audio cue. A small acceleration changes the interval each turn.
const AXLE := Vector3(-34.,2.2,-6.65)
const EDGE := Vector3(-35.18,.047,-6.65)
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const IRON := Color(.075,.067,.058,.461)
const OAK := Color(.171,.104,.057,.21)
const DARK := Color(.083,.048,.025,.21)
const FOAM := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float phase;
varying flat float alpha;
varying flat float ripple;
void vertex(){
	vec4 k = INSTANCE_CUSTOM;
	ripple = step(k.x,.057);
	float side = step(.58,k.x);
	float t = fract(phase+k.y*.193-side*.45);
	vec3 p = MODEL_MATRIX[3].xyz+vec3(side*2.35,0.,(k.z-.5)*1.3);
	float speed = mix(1.,-1.,side);
	float h = (1.72+k.w*2.12)*t-5.83*t*t;
	float motion = t*(.84+k.w*.52);
	p.x += mix((-.87+1.43*k.z)*speed*t,motion,ripple);
	p.y += max(0.,h)*(1.-ripple);
	p.z += (k.y-.5)*(.24+t*.641)*(1.-ripple);
	float d = mix(.017+.022*k.x,.119+1.57*t,ripple);
	float opacity = mix(smoothstep(.0,.062,h)*.61,(1.-t)*.27,ripple);
	alpha = opacity*smoothstep(0.,.041,t);
	vec3 right = mix(INV_VIEW_MATRIX[0].xyz,vec3(1.,.0,.0),ripple);
	vec3 up = mix(INV_VIEW_MATRIX[1].xyz,vec3(.0,.0,1.),ripple);
	VERTEX = p + (right*VERTEX.x+up*VERTEX.y)*d;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment(){
	float r = length(2.*UV-1.);
	float v = mix(r,abs(r-.82)*9.,ripple);
	ALBEDO = vec3(.33,.37,.38);
	ALPHA = alpha*(1.-smoothstep(.19,.91,v));
}
"""
var rotor := Node3D.new()
var beats := .0
var _foam: ShaderMaterial
var _moving := true
var _offset := .0


func build(rng: RandomNumberGenerator, quality: int, moving: bool) -> void:
	_moving=moving
	_offset=rng.randf_range(.0,TAU)
	var w := Joinery.new()
	w.prepare(quality)
	rotor.position = AXLE
	add_child(rotor)
	w.begin()
	w.tube(Vector3(.0,.0,-2.16),Vector3(.0,.0,.919),.215,OAK,.21,16)
	w.tube(Vector3(.0,.0,-.8),Vector3(.0,.0,.8),.328,DARK,.328,16)
	w.tube(Vector3(.0,.0,.91),Vector3(.0,.0,1.1),.115,IRON)
	for i in 12:
		var frame := Basis(Vector3.BACK,TAU*i/12.)
		var tone := OAK.lerp(DARK,.63*rng.randf())
		# Two cupped planks on each bucket, kept inside the 2.48 m race.
		for k in 2:
			var seat := frame.y*(2.127+.221*k)-frame.x*k*.042
			w.box(seat,Vector3(.095,.219,1.425),tone,frame*Basis(Vector3.BACK,.175))
		for s: float in [-1.,1.]:
			var spoke := frame.z*.574*s
			w.box(spoke+frame.y*1.204,Vector3(.136,1.986,.118),tone,frame)
			w.rail(spoke+frame.y*1.64,spoke+frame.y*2.085+frame.x*.348,.108,.103,DARK)
			w.box(spoke+frame.y*2.09,Vector3(.159,.066,.195),IRON,frame)
			w.tube(frame.y*2.075+frame.z*.619*s,frame.y*2.075+frame.z*.705*s,.041,IRON,.034,9)
			for k in 2:
				var turn := frame*Basis(Vector3.BACK,TAU*(k+.5)/24.)
				var foot := spoke+turn.y*2.032
				w.box(foot,Vector3(.542,.227,.152),tone,turn)
				w.box(foot+turn.z*.083*s,Vector3(.546,.071,.015),IRON,turn)
	w.end(rotor,"OakAndPaddles")
	if moving:
		var spray := MultiMeshInstance3D.new()
		spray.name = "Spray"
		spray.position = EDGE
		spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spray.visibility_range_end = 48.
		spray.visibility_range_end_margin = 3.
		_foam = ShaderMaterial.new()
		_foam.shader = Shader.new()
		_foam.shader.code = FOAM
		spray.material_override = _foam
		var drops := MultiMesh.new()
		drops.mesh = QuadMesh.new()
		drops.transform_format = MultiMesh.TRANSFORM_3D
		drops.use_custom_data = true
		drops.instance_count = 64 + 46 * quality
		drops.custom_aabb = AABB(Vector3(-2.,-.16,-2.),Vector3(6.,1.64,4.))
		for i in drops.instance_count:
			drops.set_instance_transform(i,Transform3D.IDENTITY)
			drops.set_instance_custom_data(i,Color(float(i)/drops.instance_count,rng.randf(),rng.randf(),rng.randf()))
		spray.multimesh = drops
		add_child(spray)


func pose(clock: float) -> void:
	var phase := _offset + .469*clock + .077*sin(.539*clock+_offset)
	beats = (phase - acos((.027 - AXLE.y) / 2.48)) * 12. / TAU
	if _moving:
		rotor.rotation.z = phase
		_foam.set_shader_parameter(&"phase",beats)
