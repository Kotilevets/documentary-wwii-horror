extends Node3D
## Geometry on actual heads. The graphics probe also executes the collar
## shader over moving cross sections, including the wide open shirt.
const Portrait := preload("res://src/rendering/portrait.gd")
const Shape := preload("res://src/rendering/figure_mesh.gd")
const Bind := preload("res://src/rendering/throat97.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/throat97.gdshaderinc"
void fragment(){
	float theta=UV.x*6.2831853;
	float yaw=1.32*(2.*UV.y-1.);
	float s=sin(yaw), c=cos(yaw);
	mat3 turn=mat3(vec3(c,0.,-s),vec3(0.,1.,0.),vec3(s,0.,c));
	vec3 radial=vec3(sin(theta),0.,-cos(theta));
	vec3 head=turn*radial;
	float t=clamp(UV.y+.035,.0,1.);
	vec3 sample101=.054*mix(head,radial,t)+twist101(head,radial,t,.054);
	bool ok=abs(length(sample101)-.054)<.00001;
	vec3 rim=vec3(0.,-.154,.012)+.055*head;
	vec3 norm=head;
	throat97(rim,norm,vec3(0.,-154.,12.)+55.*radial,turn);
	float inset=open_collar97?smoothstep(.47,.99,-radial.z):0.;
	vec3 target=(collar_frame97*vec4(radial-vec3(0.,.352,.671)*inset,1.)).xyz;
	ok=ok && distance(rim,target)<.000002 && abs(length(norm)-1.)<.0002;
	vec3 jaw=vec3(0.,-.072,.012)+.068*head;
	vec3 lip=jaw;
	throat97(jaw,norm,vec3(0.,-72.,12.)+68.*radial,turn);
	ok=ok && distance(jaw,lip)<.000001;
	// At 112 mm below the pivot a simple cross-fade of a turned
	// cylinder loses up to 21 % of its radius. Measure actual width.
	vec3 middle=vec3(0.,-.112,0.)+.055*head;
	norm=head;
	throat97(middle,norm,vec3(0.,-112.,12.)+55.*radial,turn);
	ok=ok && length(middle.xz)>.046 && length(middle.xz)<.082;
	ok=ok && dot(norm.xz,middle.xz)>.001 && abs(length(norm)-1.)<.0002;
	COLOR=vec4(.0,ok?1.:.0,.0,1.);
}
"""

@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _geometry(style: int, street: bool, narrow: bool) -> void:
	var profile: Array = Shape.SECTIONS.Head.duplicate(true)
	if narrow:
		profile[0] = [-.154,.053,.056,.012]
		profile[1] = [-.114,.044,.056,.008]
	var c := Portrait.Carving.new()
	var mesh := c.build(profile,style,street)
	var data := mesh.surface_get_arrays(0)
	var rows := c._profile
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var width := 56 if street else 128
	var label := "role %d %s "%[style,"small" if narrow else ("street" if street else "near")]
	var peak := .0
	var gap := .0
	var bad := 0
	var support := INF
	for j in range(1,rows.size()-1):
		var y := float(rows[j][0])
		if y>-.085: break
		gap=maxf(gap,y-float(rows[j-1][0]))
		var side := .0
		for i in width:
			var k := j*width+i
			side=maxf(side,p[k].x)
			if p[k].y<=p[k-width].y or not n[k].is_normalized(): bad+=1
			peak=maxf(peak,n[k-width].angle_to(n[k]))
		support=minf(support,side)
	check(gap<(.0071 if street else .00351),label+"max spacing %.2f mm"%(gap*1000.))
	check(bad==0 and peak<.63,label+"ordered, invalid %d, normal turn %.2f degrees"%[bad,rad_to_deg(peak)])
	check(support>(.041 if narrow else .050),label+"neck radius %.2f mm"%(support*1000.))


func _probe() -> void:
	var view := SubViewport.new()
	view.size=Vector2i(256,128)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var patch := ColorRect.new()
	patch.size=Vector2(view.size)
	var mat := ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=PROBE
	mat.set_shader_parameter("collar_frame97",Bind.opening(Vector3(0.,-.154,.0),.055,.055,.075,false))
	patch.material=mat
	view.add_child(patch)
	for opened: bool in [false,true]:
		mat.set_shader_parameter("open_collar97",opened)
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var bad := 0
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x,y)
				if pixel.g<.99 or pixel.r>.01: bad+=1
		check(image.get_size()==view.size and bad==0,"GPU opening %s width, anchors and normals, rejected %d"%[opened,bad])
	view.free()


func _run() -> void:
	guard.begin("Neck101")
	for style in 5:
		_geometry(style,false,false)
		_geometry(style,true,false)
		if style in [0,3]: _geometry(style,false,true)
		await get_tree().process_frame
	if DisplayServer.get_name()!="headless": await _probe()
	guard.end("Neck101")
	guard.finish(passed,failed)
