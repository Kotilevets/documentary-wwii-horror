extends WorldEnvironment
## A private Environment per act. No global shader changes, light scans per
## frame, altered interaction layers or exposure differences between tiers.

const NIGHT := preload("res://src/rendering/shaders/winter_night.gdshader")
const Wear := preload("res://src/rendering/road_wear.gd")
var _density := 0.0
var _act := -1
var _mist_color: Color
var _night: Sky
var _dressed := false
var _lights: Array[OmniLight3D] = []
var _windows: Array[SpotLight3D] = []
var _moon: DirectionalLight3D
var _quality := -1


func _ready() -> void:
	environment = environment.duplicate() as Environment
	_density = environment.fog_density
	_moon = get_parent().get_node_or_null("Moon") as DirectionalLight3D
	var act := GameState.act_index(get_parent().scene_file_path)
	_act = act
	_mist_color = environment.fog_light_color
	if act == 0:
		# The two cut-outs in IzbaA face north and west. Let narrow shafts
		# fall on the boards, past the lamp, without reporting new AI lights.
		_slit(Vector3(-1.5,1.56,3.8), Vector3(-.84,.0,7.19),.66)
		_slit(Vector3(-2.70,1.51,6.),Vector3(1.11,.06,7.23),.53)
		_bounce(Vector3(-2.48, 1.46, 6), Color(0.78, 0.83, 0.92), 0.22, 3.1)
		_bounce(Vector3(-1.35, 1.95, 7.1), Color(1.0, 0.93, 0.84), 0.14, 2.4)
	elif act == 2:
		_slit(Vector3(0,1.61,4.14),Vector3(-.92,0.,7.14),.66,false)
		_bounce(Vector3(-0.74, 1.82, 6.45), Color(1, 0.88, 0.73), 0.17, 3.8)
		_bounce(Vector3(80.65, 1.9, -60.3), Color(0.89, 0.90, 0.9), 0.15, 2.6)
		# Open sky over the depot gate. Keep the unlit sides of the cabs
		# and the metal hoops legible against one another at street level.
		_bounce(Vector3(12.9, 3.45, -70.6), Color.WHITE, 0.84, 7.5)
		_bounce(Vector3(19.2, 2.6, -75.9), Color.WHITE, 0.56, 4.65)
		# A shaded work lamp hanging off the west side of the shed.
		# Its range follows the two other visual-only depot fills.
		_bounce(Vector3(11.62, 2.26, -79.24), Color(1.0,0.96,0.90), 0.79, 3.93)
		_lights.back().name = "CookLamp"
		_bounce(Vector3(15,1.98,-75.65),Color(1.0,0.96,0.90),0.57,3.55)
		_lights.back().name = "LoadingLamp"
		_bounce(Vector3(15,1,-75),Color(1.0,0.94,0.80),0.0,2.24)
		_lights.back().name = "HandLamp"
		_bounce(Vector3(15.61,2.50,-72.84),Color.WHITE,0.57,4.59)
		_lights.back().name = "TailboardFill"
		_bounce(Vector3(0,0.87,-104),Color(1.0,0.93,0.77),0,4.0)
		_lights.back().name = "NorthLights"
		_bounce(Vector3(1.55,2.77,-105.4),Color(1.0,0.93,0.84),0.7,5.5)
		_lights.back().name = "NorthLamp"
		_bounce(Vector3(-4.49,1.96,-93.30),Color(1.0,0.93,0.78),0.73,4.65)
		_lights.back().name = "DispatchLamp"
		_bounce(Vector3(10.31,2.01,-98.44),Color(0.82,0.9,1.0),0,4.51)
		_lights.back().name = "DispatchFill"
		# Reflected sky at the open barrier, separate from stealth lights.
		_bounce(Vector3(0,3.05,-47.34),Color(0.90,0.94,1.0),0.89,5.6)
		_lights.back().name = "GateFill"
		_bounce(Vector3(-4.18,2.38,-50.89),Color(1.0,0.96,0.90),0.84,4.27)
		_lights.back().name = "DoorFill"
	GameState.settings_changed.connect(_refresh)
	_refresh()


func _bounce(at: Vector3, tint: Color, strength: float, reach: float) -> void:
	var glow := OmniLight3D.new()
	glow.set_meta(&"visual_bounce", true)
	glow.name = "Bounce%d" % _lights.size()
	glow.position = at
	glow.light_color = tint
	glow.light_energy = strength
	glow.light_specular = 0.22
	glow.light_volumetric_fog_energy = 0.08
	glow.omni_range = reach
	glow.omni_attenuation = 0.8
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 9.0
	glow.distance_fade_length = 4.0
	add_child(glow)
	_lights.append(glow)


func _slit(at: Vector3, focus: Vector3, energy: float, window := true) -> void:
	var lamp := SpotLight3D.new()
	lamp.name = "SkySpill%d"%_windows.size()
	lamp.set_meta(&"visual_bounce", true)
	lamp.position = at
	lamp.basis = Basis.looking_at(focus-at)
	lamp.spot_range = at.distance_to(focus)+1.2
	lamp.spot_attenuation = .45
	lamp.spot_angle = 19. if window else 25.
	lamp.spot_angle_attenuation = .76
	lamp.light_color = Color("abc8eb")
	lamp.light_energy = energy
	lamp.light_specular = .11
	lamp.light_volumetric_fog_energy = .41
	lamp.shadow_enabled = true
	lamp.shadow_bias = .026
	lamp.shadow_normal_bias = .51
	lamp.shadow_blur = 1.53
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 8.
	lamp.distance_fade_length = 4.
	if window:
		# Soft penumbra of the dividing bars. No projected image asset.
		var mask := Image.create_empty(96,96,false,Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var p := Vector2(absf(x-47.5),absf(y-47.5))
				var edge := 1.-smoothstep(.72,1.,maxf(p.x/41.,p.y/31.))
				var frame := .21+.79*smoothstep(1.,4.7,minf(p.x,p.y))
				mask.set_pixel(x,y,Color.WHITE*Color(1.,1.,1.,edge*frame))
		mask.generate_mipmaps()
		lamp.light_projector = ImageTexture.create_from_image(mask)
	add_child(lamp)
	_windows.append(lamp)


func _sky() -> Sky:
	if _night == null:
		var material := ShaderMaterial.new()
		material.shader = NIGHT
		material.set_shader_parameter(&"cloud_map", Wear.noise_tile())
		material.set_shader_parameter(&"moon_dir", _moon.global_basis.z.normalized())
		material.set_shader_parameter(&"weather", Vector2(0.12 + 0.28 * _act, 0.15 * _act))
		material.set_shader_parameter(&"horizon", [0.077, 0.104, 0.085][_act])
		_night = Sky.new()
		_night.radiance_size = Sky.RADIANCE_SIZE_128
		_night.process_mode = Sky.PROCESS_MODE_QUALITY
		_night.sky_material = material
	return _night


func _refresh() -> void:
	var quality := GameState.graphics_quality()
	environment.volumetric_fog_temporal_reprojection_enabled = not GameState.flag("reduce_motion")
	var dressed := _act in [0, 1, 2] and _moon != null and GameState.flag("scenery")
	if quality == _quality and dressed == _dressed:
		return
	_quality = quality
	_dressed = dressed
	var detail := quality == 2 and RenderingServer.get_current_rendering_method() == "forward_plus" \
			and DisplayServer.get_name() != "headless"
	var env := environment
	env.background_mode = Environment.BG_SKY if dressed else Environment.BG_COLOR
	env.sky = _sky() if dressed else null
	# A low bank over the road separates the chimneys from the trees.
	env.fog_light_color = [Color("353b46"),Color("475260"),Color("404751")][_act] if dressed else _mist_color
	env.fog_sky_affect = 0.0 if dressed else 1.0
	env.fog_height = .37 if dressed else 0.0
	env.fog_height_density = [.21,.38,.28][_act] if dressed else 0.0
	env.ssao_enabled = detail or (quality==1 and dressed and RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless")
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.49
	env.ssr_enabled = detail
	env.ssr_max_steps = 32
	# Keep the existing distance mist. Volumetric scattering replaces a
	# fraction of it on Forward+ so that dense night scenes stay readable.
	env.volumetric_fog_enabled = detail
	env.volumetric_fog_density = .006
	env.volumetric_fog_albedo = Color(0.65, 0.65, 0.67)
	env.volumetric_fog_length = 39.0
	env.volumetric_fog_ambient_inject = 0.22
	env.fog_density = _density * (0.78 if detail else 1.0) * (.71 if dressed else 1.)
	if _moon != null:
		_moon.directional_shadow_max_distance = [32.0, 65.0, 96.0][quality]
		_moon.shadow_blur = [1.,1.24,1.54][quality]
		if dressed:
			_moon.light_energy = [.50,.48,.46][_act]
			_moon.light_color = Color("aec7ec")
		else:
			_moon.light_energy = .35 if _act==0 else .30
			_moon.light_color = Color(.75,.8,.9)
	for spot in _windows:
		spot.visible = dressed and quality>0
	for glow in _lights:
		glow.visible = quality != 0 and (glow.name not in [&"CookLamp",&"GateFill",&"DoorFill",&"LoadingLamp",&"HandLamp",&"TailboardFill",&"NorthLights",&"NorthLamp",&"DispatchLamp",&"DispatchFill"] or dressed)
