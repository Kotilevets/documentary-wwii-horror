extends RefCounted

## Shared resources on the material. The draw still owns complexion, weather and age.
const COLOR_MAP := preload("res://assets/textures/cast/hand_color91.png")
const NORMAL_MAP := preload("res://assets/textures/cast/hand_normal91.png")
const MATERIAL_MAP := preload("res://assets/textures/cast/hand_material91.png")

static func bind(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(&"hand_color91", COLOR_MAP)
	mat.set_shader_parameter(&"hand_normal91", NORMAL_MAP)
	mat.set_shader_parameter(&"hand_material91", MATERIAL_MAP)
