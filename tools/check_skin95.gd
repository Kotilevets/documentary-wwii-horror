extends Node3D
## Validate the actual packed maps and material includes. On GPU, inject
## known slopes into the frontal chart to isolate their optical response.
const Portrait := preload("res://src/rendering/portrait.gd")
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
const Probe := """
shader_type canvas_item;
render_mode unshaded;
uniform vec3 complexion87;
uniform vec4 cast_eyes;
// The production material reads the beard mask to preserve stubble on the jaw.
uniform vec4 groom88 = vec4(0.);
uniform vec3 sample95;
vec3 surface95(vec2 chart,float px) { return sample95; }
#include "res://src/rendering/shaders/scatter89.gdshaderinc"
#include "res://src/rendering/shaders/head_maps91.gdshaderinc"
void fragment(){
	vec2 p=(UV-.5)*8.+vec2(44.,-11.);
	float age=complexion87.x;
	vec3 head=vec3(p,-99.);
	vec3 skin=vec3(.31,.22,.11);
	vec3 n=vec3(0.,0.,1.);
	float rough=.6;
	float shine=.2;
	head_finish91(head,.25,0.,vec3(-1.),head*.001,skin,n,rough,shine);
	bool safe=abs(length(n)-1.)<.003 && n.z>.84;
	safe=safe && rough>.47 && rough<.83 && shine>.13 && shine<.26;
	safe=safe && distance(skin,vec3(.31,.22,.11))<.001;
	vec2 cheek=finish95(p,age,.6,.1);
	vec2 tip=finish95(vec2(1.,-5.),age,.6,.1);
	safe=safe && cheek.x>tip.x+.12 && cheek.y<tip.y-.056;
	safe=safe && epidermis95(p,.25)>.99 && epidermis95(p,.5)==0.;
	safe=safe && epidermis95(p,.18)==0. && epidermis95(p,.88)==0.;
	safe=safe && epidermis95(vec2(41.,26.),.25)==0. && epidermis95(vec2(0.,-42.),.25)==0.;
	safe=safe && sky_fill95(vec4(.5,.25,.23,.21),p)<.6 && sky_fill95(vec4(.5,.25,.23,.8),p)==1.;
	vec3 diffuse=face_transport89(p,.25,1.,age,1.);
	safe=safe && diffuse.x>.02 && diffuse.x<.067 && diffuse.y<.042;
	safe=safe && face_transport89(vec2(102.,0.),.25,0.,age,1.).y>.59;
	safe=safe && face_transport89(p,.25,1.,age,0.).x==0.;
	safe=safe && face_transport89(p,.81,1.,age,1.).x==0.;
	// Means in the other two channels track slope and film response.
	COLOR=vec4(.5+n.x*.65,safe?1.:0.,rough,1.);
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
		var shader := Shader.new()
		shader.code = cast_shaders[role]
		var uniforms := {}
		for key in shader.get_shader_uniform_list():
			uniforms[str(key.name)] = true
		check(uniforms.has("head_surface91") and uniforms.has("complexion87") and
				uniforms.has("face_chart95") and uniforms.has("face_layout95"),
				"shared skin shader "+role)
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = cast_shaders.father
	for i in Portrait.Cast.size():
		Portrait.bind_skin(skin,i)
		var tex: Texture2D = skin.get_shader_parameter(&"head_surface91")
		var age: Vector3 = skin.get_shader_parameter(&"complexion87")
		check(tex!=null and tex.get_width()==1536 and tex.get_height()==1152 and
				age.x>=.0 and age.x<=1.,"packed head and age "+str(Portrait.Cast.keys()[i]))


func _gpu() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64,64)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var patch := ColorRect.new()
	var probe := ShaderMaterial.new()
	probe.shader = Shader.new()
	probe.shader.code = Probe
	patch.material = probe
	patch.size = Vector2(viewport.size)
	viewport.add_child(patch)
	for face in [Portrait.Cast.GIRL,Portrait.Cast.ELDER]:
		Portrait.bind_skin(probe,face)
		var means: Array[Vector2] = []
		for value: Vector3 in [Vector3(-.12,.0,.51),Vector3(.12,.0,.69)]:
			probe.set_shader_parameter(&"sample95",value)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var image := viewport.get_texture().get_image()
			var rejected := 0
			var sum := Vector2.ZERO
			for y in image.get_height():
				for x in image.get_width():
					var c := image.get_pixel(x,y)
					rejected+=int(c.g<.96)
					sum+=Vector2(c.r,c.b)
			check(rejected==0 and image.get_size()==viewport.size,"GPU skin masks, %d rejected"%rejected)
			means.append(sum/float(viewport.size.x*viewport.size.y))
		var delta := means[1]-means[0]
		check(delta.x>.045 and delta.y>.045,"GPU relief and roughness difference "+str(delta))
	viewport.free()


func _run() -> void:
	guard.begin("Skin95")
	_materials()
	if DisplayServer.get_name()!="headless":
		await _gpu()
	else:
		print("GPU probe requires a rendering device")
	guard.end("Skin95")
	guard.finish(passed,failed)
