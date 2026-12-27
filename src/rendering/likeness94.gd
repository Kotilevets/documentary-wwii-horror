extends RefCounted
## Independent from a head mesh, voice line, costume or scene instance.
## Cast order follows Portrait.Cast. Values are signed millimetres.
const Support := preload("res://src/rendering/soft94.gd")
# Jaw angle width, cheekbone width, soft hollow at the temple, chin projection.
const FRAME := [
	Vector4(-1.6,1.3,-1.0,.4), Vector4(-2.2,-1.4,.8,1.4), Vector4(.5,2.1,2.4,-1.6),
	Vector4(-1.3,1.8,-1.4,-1.1), Vector4(.7,.5,-1.2,-1.7), Vector4(-2.,-.8,.6,.7),
	Vector4(2.7,.3,1.2,2.6), Vector4(3.1,1.3,1.9,-.6), Vector4(1.,-.7,.45,1.5),
	Vector4(-2.9,-1.6,.6,.4), Vector4(.7,1.6,.9,-.7), Vector4(-1.3,-.6,2.5,1.8),
	Vector4(-1.7,-1.4,-1.,-.35), Vector4(.4,1.5,-.4,1.), Vector4(-1.7,.7,-1.6,-1.3),
	Vector4(-1.2,-1.65,2.3,2.7), Vector4(2.65,.96,-.3,1.8), Vector4(1.7,2.7,1.6,-1.7)
]
# Nasal axis, vertical orbit offset on the right, lateral chin and jaw cant.
const BIAS := [
	Vector4(-.72,.44,.67,-.75), Vector4(.94,-.65,-1.1,.81), Vector4(-1.33,.68,.99,.73),
	Vector4(.45,-.32,-.53,.39), Vector4(-.38,.34,.47,-.37), Vector4(-.71,.42,.68,-.46),
	Vector4(1.48,.63,-1.23,.87), Vector4(-1.21,-.74,1.67,-1.13), Vector4(.84,.59,.65,-.84),
	Vector4(-.66,.47,-1.17,.54), Vector4(-1.13,.53,.9,-.69), Vector4(.88,-.47,-1.4,1.27),
	Vector4(-.47,.34,.55,-.36), Vector4(.6,.22,-.51,-.39), Vector4(.51,-.31,.33,.31),
	Vector4(-1.65,.65,-.96,-.59), Vector4(-.58,-.46,-1.42,.84), Vector4(1.26,.79,1.05,-1.2)
]
# Nostril width, orbit spacing per side, resting arch of the outer brow.
const DETAIL := [
	Vector3(.13,.62,.40),Vector3(-1.1,.38,1.34),Vector3(1.4,-.79,.74),
	Vector3(-.57,.96,.53),Vector3(-.3,-.82,-.6),Vector3(-.69,.32,-.59),
	Vector3(.8,1.08,-1.13),Vector3(1.48,-.91,-.76),Vector3(-.4,.6,-1.27),
	Vector3(-1.03,-.74,.81),Vector3(.34,-.95,.36),Vector3(1.02,1.14,-.38),
	Vector3(.26,-.53,.97),Vector3(-.5,.87,-.47),Vector3(-.75,-.42,.68),
	Vector3(-.34,.83,-1.05),Vector3(.2,-.33,.83),Vector3(1.6,.25,-.68)
]
const SECONDARY := {
	"Девочка":"hamlet_child","Дуня":"dunya","Нюра":"nyura","Сторожиха":"caretaker",
	"Женщина из шалаша":"shelter","Женщина с рынка":"market","Женщина с подводы":"cart"
}

# Distinct outlines even in a frontal view under the same headscarf.
# Frame, orbital/nasal details, sculpt92, iris reflectance and pupil,
# brow density and freckling. Only used with the corresponding atlas.
const SHARED := {
	"dunya":[Vector4(2.8,2.4,-1.1,-1.3),Vector3(1.13,1.14,-1.23),
		Vector4(.2,-2.36,3.2,-3.96),Vector4(.068,.031,.013,2.52),.90,.19],
	"nyura":[Vector4(-2.2,-1.54,1.2,1.51),Vector3(-1.07,-1.1,1.41),
		Vector4(-3.64,-.42,1.03,1.27),Vector4(.071,.142,.186,2.39),.16,.96],
	"hamlet_child":[Vector4(.51,1.34,.4,-.79),Vector3(.32,.44,.74),
		Vector4(-.91,-1.64,1.72,-2.22),Vector4(.141,.081,.033,2.58),.57,.42],
	"caretaker":[Vector4(2.28,1.19,1.2,-.68),Vector3(.87,-.77,1.12),
		Vector4(.96,.24,.89,1.17),Vector4(.067,.058,.031,2.18),.76,.19],
	"shelter":[Vector4(-1.9,-1.63,.93,-.62),Vector3(-.92,-.71,-.36),
		Vector4(-2.17,1.86,-.51,1.87),Vector4(.072,.129,.117,2.23),.42,.65],
	"market":[Vector4(2.21,1.73,-.84,.93),Vector3(1.12,.93,.12),
		Vector4(.83,-.55,1.6,-1.34),Vector4(.119,.067,.042,2.37),.86,.47],
	"cart":[Vector4(1.58,-.48,.67,1.21),Vector3(.45,1.06,-.81),
		Vector4(.32,.61,-.58,2.1),Vector4(.074,.086,.117,2.34),.75,.28]
}


static func role_key(tag: String, role: String, variant: int) -> String:
	if role=="guard":
		return "lane_guard/"+str(variant)
	return SECONDARY.get(tag,"")


static func apply(material: ShaderMaterial, face: int, role: String, age: float) -> void:
	# In the album Lida is the younger sister of the man in the orchard.
	# Keep her elder texture atlas, with less tissue descent than his.
	if role=="lida" and age>.69:
		age = .66
	var shape: Vector4 = FRAME[face]
	var bias: Vector4 = BIAS[face]
	var detail: Vector3 = DETAIL[face]
	var key := float(face+1)
	if not role.is_empty():
		# A stable key for an extra who shares the maps with the principal.
		# Compute it once, never per frame. Keep the same axes when ageing.
		var rng := RandomNumberGenerator.new()
		rng.seed = role.hash()
		key = rng.randf_range(19.,63.99)
		shape = .54*shape+Vector4(rng.randf_range(-2.3,2.3),rng.randf_range(-1.7,1.7),
				rng.randf_range(-.94,1.56),rng.randf_range(-1.57,1.57))
		var scale := .54+.46*smoothstep(.04,.36,age)
		bias = Vector4(rng.randf_range(-1.36,1.36),rng.randf_range(-.7,.7),
				rng.randf_range(-1.58,1.58),rng.randf_range(-1.18,1.18))*scale
		detail = Vector3(rng.randf_range(-1.04,1.18),rng.randf_range(-1.07,1.07),rng.randf_range(-1.2,1.2))
	if SHARED.has(role):
		var profile: Array = SHARED[role]
		shape = profile[0]
		detail = profile[1]
		material.set_shader_parameter(&"sculpt92",profile[2])
		material.set_shader_parameter(&"iris87",profile[3])
		var groom: Vector4 = material.get_shader_parameter(&"groom88")
		groom.w = profile[4]
		material.set_shader_parameter(&"groom88",groom)
		material.set_shader_parameter(&"complexion87",Vector3(age,float(face)+1.,profile[5]))
	material.set_shader_parameter(&"frame94",shape)
	material.set_shader_parameter(&"bias94",bias)
	material.set_shader_parameter(&"relief94",Vector4(key,detail.x,detail.y,detail.z))
	material.set_shader_parameter(&"support94",Support.profile(age,key))
	material.set_shader_parameter(&"wear_age94",age)
