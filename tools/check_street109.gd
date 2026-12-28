extends Node3D
const Family := preload("res://src/rendering/village_people.gd")
const Road := preload("res://src/rendering/road_captives.gd")
const Wall := preload("res://src/rendering/garrison_leaf.gd")
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/digits105.gdshaderinc"
#include "res://src/rendering/shaders/street_sweep108.gdshaderinc"
#include "res://src/rendering/shaders/street_touch109.gdshaderinc"
void fragment(){
	float side=UV.x>.5?1.:-1.;
	vec3 f=vec3(.0,.0,-1.), up=vec3(.0,1.,.0);
	vec3 p=vec3(-.0092*side,.0254,.012), n=-f;
	vec3 rest=p;
	flex109(p,n,side,vec2(UV.y));
	bool ok=p.z>=rest.z && p.z<.0157 && (UV.y<.92 || p.z>.015);
	vec3 pad=vec3(-.016*side,-.017,-.015);
	n=f;
	flex109(pad,n,side,vec2(1.));
	ok=ok && pad.z<-.0176 && abs(pad.x)<.014;
	vec3 a=vec3(.0,.028,-.019);
	n=f;
	float shade=clasp_skin109(a,n,mat4(1.),side);
	ok=ok && shade>.31 && abs(a.z-.0017*side-.00014)<.00001;
	vec3 lip=vec3(.0);
	float cheek=hush109(lip,n,f,up,.0,true);
	ok=ok && cheek>.35 && lip.z>.001 && lip.z<.0014;
	vec3 tip=vec3(.0,.0,.002);
	n=-f;
	float touch=hush109(tip,n,f,up,.0,false);
	ok=ok && touch>.25 && tip.z<.00094 && tip.z>.00089;
	vec3 far=vec3(.09,.0,.0);
	float away=hush109(far,n,f,up,.0,true);
	ok=ok && away==.0 && abs(far.x-.09)<.00001;
	vec3 finger=vec3(.006,.039,.0);
	n=vec3(1.,.0,.0);
	float press=exchange109(finger,n,1.);
	ok=ok && finger.x<.003 && press>.33;
	vec3 shirt=vec3(.003,.039,.0);
	float fold=weave109(shirt,n,true);
	ok=ok && shirt.x<.001 && fold>.24;
	COLOR=vec4((p.z-rest.z)*275.,ok?1.:.0,1.,1.);
}
"""
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start(): _run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)


func _walk() -> void:
	var shader := Shader.new()
	shader.code=Family.Cloth
	var pair: Array[Family.Walker]=[]
	for role: int in [Family.Role.MOTHER,Family.Role.CHILD]:
		var actor := Family.Walker.new()
		add_child(actor)
		actor.fit(role,shader,0,Family.Pattern.new().make(role,0))
		pair.append(actor)
	var gap := .0
	var orientation := 1.
	for k in 40:
		var d := 12.+.2*k
		for actor in pair:
			actor.position=Vector3(d+Family.OFFSET[actor.role],.013,Family.LANE[actor.role])
			actor.gait(d,Family.EAST,false)
		var a: Transform3D=pair[0].fabric.get_shader_parameter(&"clasp109")
		var b: Transform3D=pair[1].fabric.get_shader_parameter(&"clasp109")
		gap=maxf(gap,pair[0].to_global(a.origin).distance_to(pair[1].to_global(b.origin)))
		orientation=minf(orientation,-a.basis.z.dot(b.basis.z))
	check(gap<.0001 and orientation>.999,"opposed clasp during the answering glance, gap %f"%gap)
	check(pair[1].fabric.get_shader_parameter(&"grip_scale109")<.7,"child scale reaches shader")
	for actor in pair: actor.free()


func _wall() -> void:
	var wall := Wall.new()
	wall.attach(self)
	var child := wall._younger
	var local: Vector3=child.piece.mesh.get_meta(&"lip109")
	check(local.z<-.07 and local.z>-.2 and absf(local.y+.056)<.021,"fitted lip roll %s"%local)
	var error := .0
	for k in 13:
		var t := 1.18+.04*k
		wall.pose(t,t,.0,k/12.)
		var target: Vector4=child.fabric.get_shader_parameter(&"lip109")
		var aim := child.get_bone_pose(1)*Vector3(.0,local.y,local.z)
		error=maxf(error,aim.distance_to(Vector3(target.x,target.y,target.z))+absf(target.w-1.))
	check(error<.0001,"tracking lip through turn and speech")
	for t: float in [2.83,.07]:
		wall.pose(t,t)
		var pressure: Vector4=child.fabric.get_shader_parameter(&"lip109")
		check(pressure.w==.0,"no lingering contact at %f"%t)
	wall.free()


func _road() -> void:
	var road := Road.new()
	road.attach(self)
	for t: float in [2.76,3.54,4.24,2.1]:
		road.pose(t,t)
		var error := .0
		for j in 2:
			var a := road._people[j]
			var b := road._people[1-j]
			var copy: PackedVector4Array=a.fabric.get_shader_parameter(&"partner109")
			if copy.size()!=20:
				error=1.
				continue
			for i in 20:
				var p := copy[i]
				var q := b.offered109[i]
				error=maxf(error,a.to_global(Vector3(p.x,p.y,p.z)).distance_to(b.to_global(Vector3(q.x,q.y,q.z))))
				error=maxf(error,absf(p.w*a.height-q.w*b.height))
		check(error<.00005,"transfer positions and radii at %f, error %f"%[t,error])
	road.free()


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
	var rays := PackedVector4Array()
	for i in 5:
		for j in 4: rays.append(Vector4(.01+.017*i,.026*j,.0,.009))
	mat.set_shader_parameter(&"rays_l108",rays)
	mat.set_shader_parameter(&"partner109",rays)
	mat.set_shader_parameter(&"clasp109",Transform3D.IDENTITY)
	mat.set_shader_parameter(&"lip109",Vector4(.0,.0,.0,1.))
	mat.set_shader_parameter(&"index109",Vector3(.0,.0,-.0067))
	patch.material=mat
	view.add_child(patch)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var bad := 0
	var varied := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			if pixel.g<.99 or pixel.b<.1: bad+=1
			if pixel.r>.47: varied+=1
	check(image.get_size()==view.size and bad==0 and varied>1000 and varied<12000,
		"GPU flexion, palm, lips, other hand and garment, %d rejected, %d varied"%[bad,varied])
	view.free()


func _run() -> void:
	guard.begin("Street109")
	_walk()
	await get_tree().process_frame
	_wall()
	await get_tree().process_frame
	_road()
	if DisplayServer.get_name()!="headless": await _gpu()
	guard.end("Street109")
	guard.finish(passed,failed)
