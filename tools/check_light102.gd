extends Node3D
## Bind every face path, then measure radiance and transmission on a known
## plane in an otherwise black room. No artist textures in the probe.
var cast_shaders := {
	"street":preload("res://src/rendering/neighbours77.gd").FABRIC,
	"village":preload("res://src/rendering/village_people.gd").Cloth,
	"column":preload("res://src/rendering/road_captives.gd").CLOTH,
	"patrol":preload("res://src/rendering/shaders/enemy_body.gdshader").code,
	"reflection":preload("res://src/rendering/shaders/reflected_face.gdshader").code,
	"father":preload("res://src/rendering/fishing_father.gd").FACE,
	"family":preload("res://src/rendering/lida_family.gd").Relative.FAMILY_FACE,
	"camp":preload("res://src/rendering/camp_mother.gd").FACE_ADULT,
	"courier":preload("res://src/rendering/courier_actor.gd").FACE,
	"boy":preload("res://src/rendering/courier_boy.gd").FACE,
	"dugout":preload("res://src/rendering/dugout_commander.gd").FACE,
	"orchard":preload("res://src/rendering/orchard_friend.gd").FACE,
}
const PROBE := """
shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/epidermis95.gdshaderinc"
#include "res://src/rendering/shaders/face_light102.gdshaderinc"
void fragment(){
	float gloss=.62,shine=.2;
	vec2 mm=UV.x<.33 ? vec2(37.,31.) : (UV.x<.66 ? vec2(53.,7.) : vec2(103.,20.));
	vec2 light102=face_light102(mm,.25,1.,.51,1.,0.,gloss,shine);
	ALBEDO=vec3(.31,.18,.13);
	AO=light102.x;
	AO_LIGHT_AFFECT=.32;
	BACKLIGHT=vec3(.112,.029,.016)*light102.y;
	ROUGHNESS=gloss;
	SPECULAR=shine;
}
"""
const MASK := """
shader_type canvas_item;
render_mode unshaded;
#include "res://src/rendering/shaders/epidermis95.gdshaderinc"
#include "res://src/rendering/shaders/face_light102.gdshaderinc"
void fragment(){
	float r=.63,s=.21;
	vec2 p=(UV-.5)*250.;
	vec2 neutral=vec2(1.,0.);
	bool ok=face_light102(p,.84,1.,.3,1.,0.,r,s)==neutral;
	ok=ok && face_light102(p,.11,1.,.2,1.,0.,r,s)==neutral;
	ok=ok && face_light102(p,.25,1.,.2,0.,0.,r,s)==neutral;
	ok=ok && abs(r-.63)<.001 && abs(s-.21)<.001;
	vec2 socket=vec2(37.,31.);
	float shut=face_light102(socket,.25,1.,.7,1.,1.,r,s).x;
	float open_lid=face_light102(socket,.25,1.,.7,1.,0.,r,s).x;
	ok=ok && shut>open_lid+.04;
	r=.63;s=.21;
	vec2 value=face_light102(p,.25,1.,UV.x,1.,UV.y,r,s);
	ok=ok && value.x>=.48 && value.x<=1. && value.y>=0. && value.y<=1.;
	ok=ok && r>.51 && r<.72 && s>.10 && s<=.415;
	COLOR=vec4(value.x,ok?1.:0.,value.y,1.);
}
"""
@onready var guard = $RunGuard
var passed := 0
var failed := 0


func _ready() -> void:
	if guard.first_start():
		_run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func _materials() -> void:
	for role in cast_shaders:
		var sh := Shader.new()
		sh.code = cast_shaders[role]
		var live: bool = role!="reflection"
		var cfg: bool = sh.code.contains("face_light102(") and sh.code.contains("AO_LIGHT_AFFECT=")==live
		var ready102 := false
		for k in sh.get_shader_uniform_list():
			if k.name==&"head_surface91":
				ready102 = true
		check(cfg and ready102, "linked "+role)
	for role in ["street","village","column"]:
		check(cast_shaders[role].contains("EMISSION=COLOR.a<.65 ? vec3(0.)"), "no garment fill on "+role)


func _capture(vp: SubViewport) -> Image:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


func _gpu() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(128,128)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var rect := ColorRect.new()
	rect.size = Vector2(vp.size)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = MASK
	rect.material = m
	vp.add_child(rect)
	var mask := await _capture(vp)
	var bad := 0
	for y in 128:
		for x in 128:
			bad += int(mask.get_pixel(x,y).g<.97)
	check(bad==0, "age, blink, response bounds, eye/oral/LOD bypass, rejected %d"%bad)
	rect.free()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.
	cam.position = Vector3.BACK
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	cam.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	vp.add_child(cam)
	var light := DirectionalLight3D.new()
	light.light_energy = 0.
	vp.add_child(light)
	var card := MeshInstance3D.new()
	card.mesh = QuadMesh.new()
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = PROBE
	card.material_override = material
	vp.add_child(card)
	var dark := await _capture(vp)
	check(dark.get_pixel(64,64).v<.012 and dark.get_pixel(106,64).v<.012, "skin in darkness")
	light.light_energy = 2.
	var lit := await _capture(vp)
	var cheek := lit.get_pixel(64,64)
	var orbit := lit.get_pixel(21,64)
	check(cheek.r>.3 and cheek.r>orbit.r+.01,"cheek and orbit "+str(cheek)+" / "+str(orbit))
	light.rotation.y = PI
	var reverse := await _capture(vp)
	var ear := reverse.get_pixel(106,64)
	check(ear.r>ear.g+.02 and ear.r>reverse.get_pixel(64,64).r+.04, "lit ear rim "+str(ear))
	vp.free()


func _run() -> void:
	guard.begin("Light102")
	_materials()
	if DisplayServer.get_name()!="headless":
		await _gpu()
	else:
		print("GPU probe requires a rendering device")
	guard.end("Light102")
	guard.finish(passed,failed)
