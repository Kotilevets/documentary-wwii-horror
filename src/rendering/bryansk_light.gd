extends RefCounted
## Light belongs to the location and time named on each chapter card.
## The azimuth is an art direction choice for these composite maps.
const Weather := preload("res://src/rendering/shaders/sky82.gdshader")
const Grain := preload("res://src/rendering/road_wear.gd")
enum { CLEAR, HAZE, RAIN, EARLY, SUNSET, BLUE, NIGHT }
# Zenith, horizon, cloud, scatter, direct tint, reflected tint, scatter intensity,
# visible disc intensity, diffuse energy. Values express relative exposure.
const LIGHT := [
	["517ba6","e3d5bc","f3ede0","ffdda1","ffe7c0","c8d4e4",.23,4.,.54],
	["738b9c","d5c9b5","d2cdc4","ffdfa2","ffe4c2","cbd1d7",.19,1.2,.56],
	["465873","bec2bf","9a9fa3","c3d6e0","d9e3f2","c8d1d6",.077,.0,.58],
	["566e8d","d7b6a2","ada29c","ffb867","ffc082","bccbdc",.35,1.8,.53],
	["384966","c49779","92847c","fe9553","ffae68","adc3da",.31,.86,.54],
	["152337","657389","414e60","eea37e","a9c5e1","90aec8",.074,.0,.48],
	["0b1425","475873","303e55","c5dafa","aecbea","91abce",.059,1.1,.37]
]
# Sky, altitude, azimuth, direct energy, distance mist, chroma, coverage.
const VILLAGE := [
	[CLEAR,34.,-48.,1.62,.0034,.94,.33],
	[CLEAR,47.,32.,1.59,.0033,.92,.4],
	[SUNSET,15.,57.,1.48,.0045,.98,.44],
	[HAZE,52.,-28.,1.63,.0042,.81,.48],
	[NIGHT,26.,-57.,.64,.0082,.73,.60],
	[RAIN,29.,69.,.78,.008,.71,.93],
	[CLEAR,47.,-31.,1.42,.0045,.76,.53],
	[BLUE,18.,-48.,.63,.0088,.74,.72],
	[RAIN,27.,64.,.74,.008,.75,.73],
	[NIGHT,28.,36.,.58,.009,.67,.59]
]
const ROAD := [
	[HAZE,17.,-47.,1.08,.009,.59,.56],
	[RAIN,26.,38.,.72,.009,.68,.77],
	[HAZE,22.,-62.,1.14,.0055,.71,.55],
	[NIGHT,31.,-51.,.68,.008,.71,.48],
	[HAZE,17.,72.,1.21,.0069,.67,.41],
	[NIGHT,23.,46.,.63,.009,.68,.74],
	[RAIN,28.,-53.,.77,.009,.69,.79],
	[BLUE,16.,42.,.71,.008,.75,.62]
]
const WOODS := [
	[EARLY,12.,-56.,1.15,.011,.78,.62],
	[HAZE,28.,35.,1.32,.0044,.72,.44],
	[SUNSET,9.,61.,1.27,.0066,.79,.53],
	[CLEAR,24.,-48.,1.47,.0049,.78,.52],
	[HAZE,27.,-44.,1.12,.008,.64,.59],
	[BLUE,18.,43.,.63,.0076,.78,.55],
	[BLUE,14.,-41.,.54,.009,.71,.69],
	[RAIN,24.,34.,.79,.005,.67,.74],
	[NIGHT,29.,-57.,.70,.0089,.76,.57]
]
const RETURN := [
	[SUNSET,13.,53.,1.39,.005,.83,.39],
	[RAIN,21.,-61.,.80,.009,.55,.88],
	[EARLY,18.,-39.,1.30,.007,.76,.46],
	[CLEAR,30.,32.,1.51,.004,.91,.33]
]


static func outdoors(env: Environment, sun: DirectionalLight3D, days: Array, leg: int, tier: int) -> void:
	var scene: Array = days[leg]
	var mood: int = scene[0]
	var t: Array = LIGHT[mood]
	var dark := mood in [NIGHT,BLUE]
	sun.rotation_degrees = Vector3(-scene[1],scene[2],0.)
	sun.light_energy = scene[3]
	sun.light_color = Color(t[4])
	sun.light_specular = .45 if dark else .64
	sun.shadow_enabled = tier>0
	sun.shadow_blur = 1.18 if mood!=RAIN else 2.3
	sun.shadow_bias = .039
	# Reserve the first split for conversations even with the long
	# view distance. Blend it into the road before the walker LOD changes.
	sun.shadow_normal_bias = .79 if tier==2 else .96
	sun.directional_shadow_split_1 = .045 if tier==2 else .063
	sun.directional_shadow_split_2 = .163 if tier==2 else .21
	sun.directional_shadow_blend_splits = tier==2
	sun.directional_shadow_max_distance = 99. if tier==2 else 71.
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var m := ShaderMaterial.new()
	m.shader = Weather
	m.set_shader_parameter("field_map",Grain.noise_tile())
	m.set_shader_parameter("axis",sun.global_basis.z.normalized())
	m.set_shader_parameter("drift",Vector2(7.31*leg+3.,9.2*mood-.4*leg))
	for i in 4:
		m.set_shader_parameter(["zenith","horizon","cloud","flash"][i],Color(t[i]))
	m.set_shader_parameter("cover",scene[6])
	m.set_shader_parameter("halo",t[6])
	m.set_shader_parameter("disc",t[7])
	sky.sky_material = m
	env.sky = sky
	env.ambient_light_color = Color(t[5])
	env.ambient_light_energy = t[8]
	env.background_energy_multiplier = 1.
	env.fog_density = scene[4]
	env.fog_height = .67
	env.fog_height_density = .082 if dark else .046
	env.fog_sky_affect = .0
	env.fog_light_color = Color(t[1]).lerp(Color(t[5]),.22 if dark else .25)
	env.fog_light_energy = .66 if dark else .92
	env.fog_sun_scatter = .022 if dark else .073
	env.adjustment_saturation = scene[5]
	env.tonemap_exposure = 1.08 if dark else .99
	env.tonemap_white = 3.2
	var plus := RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless"
	env.ssao_enabled = tier>0 and plus
	env.ssao_radius = .69
	env.ssao_intensity = 1.53
	env.ssao_light_affect = .26
	env.volumetric_fog_enabled = tier==2 and plus and (dark or mood in [RAIN,EARLY])
	env.volumetric_fog_density = .004 if dark else .003
	env.volumetric_fog_length = 49.
	env.volumetric_fog_albedo = Color(t[5])
	env.volumetric_fog_ambient_inject = .092
	env.volumetric_fog_temporal_reprojection_enabled = not GameState.flag("reduce_motion")
