extends RefCounted
## Only the visible role is loaded. Godot retains the resource while a
## material uses it and shares it between simultaneous views of that role.
const ROOT := "res://assets/textures/cast/faces95/"


static func key_for(base: String, role: String) -> String:
	if role.is_empty():
		return "cast_"+base
	if role in ["kolya","lida","lida_brother"] and base in ["miller","elder","neighbour"]:
		return role+"_later"
	return role.replace("/","_")


static func bind(mat: ShaderMaterial, base: String, role: String) -> void:
	var key := key_for(base,role)
	var path := ROOT+key+".png"
	if not ResourceLoader.exists(path):
		# Editor previews can use a role outside the campaign. Do not retain
		# the previous actor's face when a material is reassigned.
		push_warning("No facial chart for "+key+" using "+base)
		path = ROOT+"cast_"+base+".png"
	var chart := load(path) as Texture2D
	mat.set_shader_parameter(&"face_chart95",chart)
	mat.set_shader_parameter(&"face_layout95",Vector2(chart.get_height(),0. if role.is_empty() else 1.))
	# A stable strand phase for the hairline, also when the head ages.
	mat.set_shader_parameter(&"hair_seed96",float(key.trim_suffix("_later").hash()%4093))
