extends Node3D
const Arms := preload("res://src/rendering/arms105.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/arms105.gdshaderinc"
#include "res://src/rendering/shaders/glove105.gdshaderinc"

vec3 point105(vec3 p,float load,bool lower,inout vec3 n){
	section105(p,n,vec3(0.),vec3(0.,0.,1.),vec3(1.,0.,0.),.31,load,lower?.8:0.,lower);
	return p;
}

void fragment(){
	bool lower=UV.y>.5;
	float strength=fract(2.*UV.y);
	float y=.31*UV.x;
	vec3 n=vec3(1.,0.,0.);
	vec3 p=vec3(.054,0.,y);
	vec3 tmp=n;
	vec3 c=point105(vec3(.0,.0,y),strength,lower,tmp);
	vec3 x=point105(p,strength,lower,n);
	vec3 b=point105(vec3(.0,.054,y),strength,lower,tmp);
	vec3 hi=point105(p+vec3(.0,.0,.0001),strength,lower,tmp);
	vec3 lo=point105(p-vec3(.0,.0,.0001),strength,lower,tmp);
	float determinant=dot(cross((x-c)/.054,(b-c)/.054),(hi-lo)/.0002);
	bool ok=abs(determinant-1.)<.003 && abs(dot(n,normalize(hi-lo)))<.003;
	ok=ok && abs(length(n)-1.)<.0002;
	vec3 rim=vec3(.044,.0,.253);
	cuff105(rim,n,vec3(.0),vec3(.0,.0,1.),.31,vec3(.8,.0,.6),strength);
	ok=ok && rim.z<.244 && rim.z>.231 && abs(length(n)-1.)<.0002;
	float side=lower?1.:-1.;
	float a=UV.x*6.283185307;
	vec3 contact=vec3(.013*cos(a),.013*sin(a),.012*(strength-.5));
	float force=press105(contact,side,1.);
	vec3 local=stock_frame105(contact,side);
	vec3 wood=wood105(local.z,side);
	vec2 radial=abs((local.xy-vec2(.0,(wood.z+wood.y)*.5))/vec2(wood.x,(wood.z-wood.y)*.5));
	float k=pow(radial.x,2.8)+pow(radial.y,2.8);
	ok=ok && k>.999 && (force<.99 || k<1.002);
	COLOR=vec4(0.,ok?1.:0.,0.,1.);
}
"""

@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _volume() -> void:
	for low: bool in [true,false]:
		var error := 0.
		var peak := .0
		var valid := true
		for i in 11:
			var last := Arms.contract(.0,i/10.,low)
			var volume := .0
			for j in range(1,601):
				var current := Arms.contract(j/600.,i/10.,low)
				valid = valid and current.x>last.x and current.y>.93
				peak = maxf(peak,current.y)
				volume += (current.x-last.x)*(current.y*current.y+last.y*last.y)*.5
				last = current
			error = maxf(error,absf(volume-1.))
			valid = valid and last.is_equal_approx(Vector2.ONE)
		check(valid and peak>1.055 and error<.00002,"volume and tendon anchors, lower=%s error %.7f"%[low,error])


func _wrist() -> void:
	var valid := true
	var frame := Basis.from_euler(Vector3(.24,.49,-.4))
	for side: float in [-1.,1.]:
		for i in 81:
			var angle := (i-40)*.031
			var palm := Basis(Vector3.BACK*side,Vector3.DOWN,Vector3.RIGHT*side)
			palm = frame*Basis(Vector3.DOWN,angle)*palm
			var grip := Arms.grip(frame,palm,side,1.)
			valid = valid and absf(grip.w-.74*angle)<.0001 and absf(grip.w)<1.
			valid = valid and Vector3(grip.x,grip.y,grip.z).is_equal_approx(palm.y)
		var mesh := Shape._surface("Arm",Shape.SECTIONS.Arm,20,side,4,side)
		var arrays := mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in range(3*20,16*20):
			valid = valid and v[i].is_finite() and n[i].length()>.99
	check(valid,"two hands, axial rotation and folded sleeve normals")


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(128,96)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	patch.material=mat
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99 or pixel.r>.01: bad+=1
	check(image.get_size()==view.size and bad==0,"GPU volume, normals, wrist clearance and grip, rejected %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Arms105")
	_volume()
	_wrist()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Arms105")
	guard.finish(passed,failed)
