extends Node3D
const Digits := preload("res://src/rendering/digits105.gd")
const Palm := preload("res://src/rendering/palm87.gd")
const Cuff := preload("res://src/player/cuff105.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/digits105.gdshaderinc"
uniform vec3 tips105[10];

vec3 move105(vec3 p,int i,int joint,float tag,vec3 drive,inout vec3 n){
	p.x*=sign(tag);
	fingers105(p,n,vec4(.0,.0,float(joint),float(i+1)),tag,drive);
	return p;
}
void fragment(){
	int row=int(floor(UV.y*20.));
	bool reach=row>=10;
	int i=row%5;
	float tag=(reach?4.:2.)*((row/5)%2==0?1.:-1.);
	vec3 drive=vec3(.018,.014,.0)*UV.x;
	int g=(reach?5:0)+i;
	vec3 tip=tips105[g];
	vec3 n=vec3(.0,.0,1.);
	vec3 p=move105(tip,i,3,tag,drive,n);
	bool ok=abs(length(n)-1.)<.0002 && (UV.x<.9 || p.z<tip.z-.003);
	for(int j=2;j>=0;j--){
		vec3 anchor=hinges105[3*g+j];
		n=vec3(.0,.0,1.);
		vec3 next=move105(anchor,i,j,tag,drive,n);
		ok=ok && abs(distance(next,p)-distance(anchor,tip))<.00002;
		p=next;
		tip=anchor;
	}
	COLOR=vec4(.0,ok?1.:.0,.0,1.);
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


func _response() -> void:
	var fast := Digits.new()
	var slow := Digits.new()
	for arm in [fast,slow]:
		arm.solve(.0,.0,Basis.IDENTITY,false)
	for i in 12: fast.solve((i+1)/120.,.9,Basis.IDENTITY,false)
	for i in 3: slow.solve((i+1)/30.,.9,Basis.IDENTITY,false)
	check(is_equal_approx(fast.slow,slow.slow) and is_equal_approx(fast.fast,slow.fast) and fast.fast>fast.slow,"different delays, 30 and 120 fps")
	var twist := Basis(Vector3.RIGHT,.16)
	var pulse := fast.solve(.12,.2,twist,false)
	check(absf(pulse.z)>.0001 and pulse==fast.solve(.12,.2,twist,false),"inertial flex, stable on pause")
	check(fast.solve(.08,.2,twist,false).z==.0 and fast.solve(.11,.2,Basis.IDENTITY,true).z==.0,"seek and reduced motion")


func _handoff() -> void:
	var adult := Palm.capsules(Palm.Form.BREAD,-1.,false)
	var left := Palm.capsules(Palm.Form.BREAD,-1.,true)
	var right := Palm.capsules(Palm.Form.BREAD,1.,true)
	var gap := INF
	for pair in [[adult,left,.975],[adult,right,.975],[left,right,.756]]:
		for i in 15:
			if i%3==2: continue
			for j in 15:
				if j%3==2: continue
				var ends := Geometry3D.get_closest_points_between_segments(
						pair[0][i],pair[0][i+1],pair[1][j],pair[1][j+1])
				# Use the larger, proximal radius along each entire segment.
				var a: float = (.0125 if i>=12 else .0104-.00042*floori(i/3.))*pair[2]
				var b := (.0125 if j>=12 else .0104-.00042*floori(j/3.))*.756
				gap=minf(gap,ends[0].distance_to(ends[1])-a-b)
	check(gap>.0005,"three hands on the same bread, pad clearance %.2f mm"%(gap*1000.))


func _wool() -> void:
	var hand := HandRig.new()
	hand.mount(self)
	var other := HandRig.new()
	other.mount(self,hand)
	var mesh := hand.sleeve.mesh
	check(mesh==other.sleeve.mesh and mesh.get_blend_shape_count()==4,"four shared cloth morphs")
	var p := Vector3(.032,.0,.01)
	var left := Cuff.offset(p,Cuff.Mode.RADIAL)
	var right := Cuff.offset(Vector3(-p.x,.0,p.z),Cuff.Mode.RADIAL)
	check(left.z<-.01 and right.z>.01 and Cuff.offset(Vector3.BACK*.32,Cuff.Mode.LOAD)==Vector3.ZERO,"opposing edge shifts, fixed elbow")
	hand.wrist.rotation.y=.72
	hand.aim_sleeve(Vector3.BACK*.3)
	hand.pose(Vector4(.63,.77,.81,.94),.82,.3)
	hand._sample_pads()
	check(hand.effort105>.61 and hand.sleeve.get_blend_shape_value(Cuff.Mode.RADIAL)>.5 and other.sleeve.get_blend_shape_value(Cuff.Mode.RADIAL)==.0,"flexors and independent cuffs")
	hand.wrist.rotation=Vector3.ZERO
	hand.aim_sleeve(Vector3.BACK*.3)
	hand.touch_axis(Vector3.FORWARD*.012,Vector3.RIGHT,.03,1.)
	var lift := hand.sleeve.get_blend_shape_value(Cuff.Mode.GATHER)
	hand.pose(Vector4.ZERO,.0,.0)
	hand._sample_pads()
	check(lift>.8 and hand.sleeve.get_blend_shape_value(Cuff.Mode.GATHER)==.0 and hand.effort105<.01,"shaft clearance and complete release")
	var valid := true
	for i in 81:
		hand.aim_sleeve(Vector3(0.,cos(i*.1),sin(i*.1)))
		valid=valid and hand.sleeve.basis.is_finite() and hand.sleeve.basis.z.angle_to(hand.wrist.basis.z)<1.171
	check(valid,"bounded wrist at vertical and reversed elbows")


func _gpu() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(128,100)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	Digits.bind(mat)
	var tips := PackedVector3Array()
	for form in [Palm.Form.LOOSE,Palm.Form.REACH]:
		for i in 5: tips.append(Palm.path(i,1.,form)[3])
	mat.set_shader_parameter(&"tips105",tips)
	mat.set_shader_parameter(&"ray_l105",Transform3D.IDENTITY)
	mat.set_shader_parameter(&"ray_r105",Transform3D.IDENTITY)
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
	check(image.get_size()==view.size and bad==0,"GPU phalanx lengths, mirrored closure and normals, rejected %d"%bad)
	view.free()


func _run() -> void:
	guard.begin("Grasp105")
	_response()
	_wool()
	_handoff()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Grasp105")
	guard.finish(passed,failed)
