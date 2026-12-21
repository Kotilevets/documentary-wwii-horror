extends Node3D
## The old room had a flat summer view. Cut out the opening in the paper
## so even a low shot sees parallax between the wet glass and the trees.
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const SKY := """
shader_type spatial;
render_mode unshaded;
uniform float hour;
float hash(vec2 p) {
	vec3 a=fract(vec3(p.xyx)*.1031);
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float cloud(vec2 p) {
	vec2 i=floor(p), d=fract(p);
	d=d*d*(3.-2.*d);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),d.x),
		mix(hash(i+vec2(0.,1.)),hash(i+1.),d.x),d.y);
}
void fragment() {
	vec2 p=UV*vec2(15.,10.);
	float n=cloud(p+vec2(hour*.008,0.))+.38*cloud(p*2.7)+.13*cloud(p*7.3);
	vec3 light=mix(vec3(.48,.66,.85),vec3(1.37,1.43,1.39),smoothstep(.19,.57,UV.y));
	light*=.79+.24*n;
	float hill=.514-.085*cloud(vec2(p.x*1.35,1.))-.034*cloud(p*5.)-.013*cloud(p*24.);
	light=mix(light,vec3(.46,.555,.585)+n*.125,smoothstep(hill,hill+.046,UV.y));
	ALBEDO=mix(light,vec3(.285,.33,.31)+.16*cloud(p*7.),smoothstep(hill+.057,hill+.123,UV.y));
}
"""
const TWIGS := """
shader_type spatial;
render_mode unshaded,cull_disabled;
uniform float hour;
varying float mist;
void vertex(){
	mist=smoothstep(2.4,6.1,-VERTEX.z);
	float b=VERTEX.y*.75+VERTEX.x*.71;
	float s=.72*sin(hour*1.4+b)+.23*sin(hour*3.1+VERTEX.z);
	VERTEX.x+=(.011+.012*COLOR.a)*s*smoothstep(.35,2.1,VERTEX.y);
	VERTEX.y+=.007*s*COLOR.a;
}
void fragment(){
	vec3 bark=COLOR.rgb*(.86+.15*cos(49.*UV.x+11.*UV.y));
	ALBEDO=mix(bark,vec3(.74,.82,.87),.108+mist*.704);
}
"""
const RAIN := """
shader_type spatial;
render_mode unshaded,depth_draw_never;
uniform float hour;
uniform float glow;
float hash(vec2 p){
	vec3 a=fract(vec3(p.xyx)*.1031);
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
// Static beads and slow runners. Their paths belong to the glass, not the camera.
vec3 water(vec2 p, float run) {
	float col=floor(p.x);
	float speed=.16+.18*hash(vec2(col,3.8));
	p.y-=run*(hour*speed+.048*sin(hour*2.7+col));
	p.y+=hash(vec2(col,1.35))*9.;
	vec2 id=floor(p);
	float n=hash(id);
	vec2 d=fract(p)-.5;
	d.y+=.5*(hash(id+7.13)-.5);
	d.x+=mix(.69*(hash(id+4.)-.5),.44*(hash(vec2(col,1.7))-.5)+.043*sin(6.28*p.y),run);
	float radius=.048+.116*n*n;
	d/=radius;
	float trail=(1.-smoothstep(.14,.41,abs(d.x)))*smoothstep(.0,1.3,-d.y)*run;
	d.y*=mix(1.,2.8,run);
	float r=length(d);
	float inside=1.-smoothstep(.7,1.,r);
	float shine=1.-smoothstep(.11,.41,length(d-vec2(-.21,.38)));
	return vec3(shine,inside*(.47-.43*d.y),trail)*smoothstep(.26,.46,n);
}
void fragment(){
	vec2 p=UV*vec2(1.105,1.);
	vec3 drops=water(p*57.,0.)+water(p*vec2(29.,5.),1.);
	vec2 corner=min(UV,1.-UV);
	float bloom=1.-smoothstep(.0,.117,min(corner.x,corner.y));
	float halo=1.-smoothstep(.0,.185,length((UV-vec2(.788,.578))*vec2(1.,.79)));
	float reflection=.128*glow*halo*halo;
	float shade=drops.y*.68;
	float shine=.76*drops.x+.1*drops.z;
	float haze=.03+.27*bloom;
	float a=max(.001,shade+shine+haze+reflection);
	ALBEDO=(vec3(.11,.159,.18)*shade+vec3(1.84,1.96,2.04)*shine+
		vec3(.743,.818,.864)*haze+vec3(1.95,.89,.24)*reflection)/a;
	ALPHA=min(.78,a);
}
"""

var _wood := Joinery.new()
var _glass := ShaderMaterial.new()
var _random := RandomNumberGenerator.new()


func build(wall: MeshInstance3D, sky: MeshInstance3D, rich: bool) -> void:
	_random.seed = 16877
	_open_window(wall)
	var view := sky.mesh as QuadMesh
	view.size = Vector2(18., 11.)
	(view.material as ShaderMaterial).shader.code = SKY
	sky.position = Vector3(-1.9,1.5,-8.5)
	_wood.prepare(int(rich))
	_wood.finish.shader.code = TWIGS
	_wood.begin()
	for i in 7:
		var foot := Vector3(-4.3+i*.82, -.59, -5.3-_random.randf())
		_bough(foot, Vector3(_random.randf_range(-.39,.39),1.2,.0),.083,3)
	_bough(Vector3(-2.39,-.15,-3.12), Vector3(.195,1.045,.0),.113,4)
	_bough(Vector3(.13,-.25,-3.56), Vector3(-.263,1.09,.0),.095,4)
	_wood.end(self,"LateOrchard")
	($LateOrchard as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.57,1.422)
	_glass.shader = Shader.new()
	_glass.shader.code = RAIN
	sheet.material = _glass
	var pane := MeshInstance3D.new()
	pane.name = "Raindrops"
	pane.mesh = sheet
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.position = Vector3(-.935,1.528,-1.518)
	add_child(pane)


func _open_window(wall: MeshInstance3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(wall.mesh.surface_get_material(0))
	# All four strips share the original wallpaper coordinates.
	for strip: Rect2 in [Rect2(-2.7,-.03,.98,2.88), Rect2(-.15,-.03,2.85,2.88),
			Rect2(-1.72,-.03,1.57,.856), Rect2(-1.72,2.232,1.57,.618)]:
		for corner: Vector2 in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
			var xy := strip.position+corner*strip.size
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(.5+xy.x/5.4,(2.85-xy.y)/2.88))
			st.add_vertex(Vector3(xy.x,xy.y-wall.position.y,0.))
	wall.mesh = st.commit()


func _bough(p: Vector3, direction: Vector3, width: float, depth: int) -> void:
	var bark := Color(.044,.037,.031,.0)
	var a := p
	var turn := _random.randf_range(-.205,.205)
	var span := direction
	for i in 3:
		span = span.rotated(Vector3.BACK,turn+_random.randf_range(-.14,.14))
		var b := a+span/3.
		_wood.tube(a,b,width*(1.-.12*i),bark,width*(.88-.12*i),8)
		if depth and i>0:
			var bend := _random.randf_range(.45,1.11)*(-1. if i==1 else 1.)
			var fork := span.rotated(Vector3.BACK,bend).rotated(Vector3.UP,_random.randf_range(-.41,.41))
			_bough(b,fork*_random.randf_range(.43,.71),width*.44,depth-1)
		elif not depth and _random.randf()<.33:
			_leaf(b)
		a = b
	if depth:
		_bough(a,span*.722,width*.61,depth-1)


func _leaf(at: Vector3) -> void:
	var shade := Color(.50,.147,.009,1.).lerp(Color(1.34,.859,.067,1.),_random.randf())
	var axis := Vector3.DOWN.rotated(Vector3.BACK,_random.randf_range(-1.7,1.7))
	var side := axis.cross(Vector3.BACK)*_random.randf_range(.009,.028)
	var mid := at+axis*.033
	var end := mid+axis*.052
	var ridge := mid+Vector3.BACK*.008
	_wood.face(at,mid-side,end,ridge,shade)
	_wood.face(at,ridge,end,mid+side,shade.darkened(.19))


func sample(t: float) -> void:
	_wood.finish.set_shader_parameter("hour",t)
	_glass.set_shader_parameter("hour",t)


func reflect_lamp(power: float) -> void:
	_glass.set_shader_parameter("glow",power)
