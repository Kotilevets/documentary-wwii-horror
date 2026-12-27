extends Node3D
## Ambient motion, visible observations and their sounds for Act III.
## Nothing here owns input, damage, collision layers or persistent state.
const Convoy := preload("res://src/rendering/approach79_life_convoy.gd")
const Wheel := preload("res://src/rendering/approach79_life_mill.gd")
const Mix := preload("res://src/rendering/approach79_life_audio.gd")
const Tools := preload("res://src/rendering/study_props.gd")
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const COALS := Vector3(32.,.188,-6.)
const LAMP := Vector3(83.78,2.127,-7.2)
const NOTICE := Vector3(31.9,1.3,-5.29)
const TIMBER := Color(.163,.098,.049,.19)
const IRON := Color(.072,.066,.059,.418)
const SHEET := """
shader_type spatial;
render_mode cull_disabled;
uniform float wind;
uniform float clock;
void vertex(){
	float t = UV.y;
	float u = UV.x;
	float bow = t * t * (.055 + wind * .29);
	VERTEX.z += bow * (.849+.22*sin(t*9.-clock*4.+u*2.7));
	VERTEX.y += t*t*wind*.14;
	VERTEX.x += .048*t*t*wind*sin(clock*7.7+t*4.);
}
void fragment(){
	vec2 p = UV;
	float row = floor(p.y*31.);
	float age = fract(52.982*fract(dot(floor(p*713.),vec2(.06711,.00583))));
	float stain = .33+age*.042+.037*cos(51.*p.x+sin(28.*p.y));
	float right = .967-.016*mod(row,7.);
	if (p.y>.24 && p.y<.76 && p.x>.131 && p.x<right && fract(p.y*31.)<.47) stain*=.34;
	if (p.y>.074 && p.y<.141 && p.x>.24 && p.x<.76) stain*=.19;
	if (abs(length((p-vec2(.714,.834))*vec2(.78,1.))-.061)<.006) stain*=.38;
	if (p.y>.934+abs(p.x-.33)*.11+.017*sin(p.x*52.)) discard;
	ALBEDO=vec3(1.,.844,.616)*stain;
	ROUGHNESS=.943;
}
"""
var first_pass := .0
var _convoy: Convoy
var _mill: Wheel
var _audio: Mix
var _weather: Autumn
var _hook: Node3D
var _light: OmniLight3D
var _sheet: ShaderMaterial
var _moving := true
var _phase := .0


# The same drifts, sparks and falling leaves can follow different sources.
class Autumn extends "res://src/rendering/road78_life.gd":
	func install(zone: String, leg: int, seed_value: int, quality: int) -> void:
		_rng.seed = seed_value
		_moving = not GameState.flag("reduce_motion")
		_late = leg in [2,5,6,8]
		if _moving:
			_fall(quality,false)
		match zone:
			"camp":
				_embers(COALS,true)
				_smoke(self,COALS,4.87,1.83,.166)
				_smoke(self,Vector3(-34.,2.9,66.),5.76,2.54,.188)
			"school":
				_smoke(self,Vector3(33.,4.78,67.),6.11,2.16,.194)
			"market":
				_smoke(self,Vector3(-89.,.53,64.9),1.75,1.47,.062)


	func tick(clock: float) -> void:
		if not _moving:
			return
		for mat in _clocked:
			mat.set_shader_parameter(&"seconds",clock)
		if _light:
			_light.light_energy=1.457+.134*sin(14.72*clock)+.11*sin(26.*clock)


func build(zone: String, leg: int, seed_value: int) -> void:
	for child in get_children():
		child.free()
	_moving = not GameState.flag("reduce_motion")
	_convoy = null
	_mill = null
	_hook = null
	_light = null
	_sheet = null
	first_pass = .0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value+8237*leg
	_phase = rng.randf_range(.0,TAU)
	var quality := GameState.graphics_quality()
	_weather = Autumn.new()
	add_child(_weather)
	_weather.install(zone,leg,rng.randi(),quality)
	match zone:
		"camp":
			_lantern(quality)
		"mill":
			_mill = Wheel.new()
			add_child(_mill)
			_mill.build(rng,quality,_moving)
		"market":
			_convoy = Convoy.new()
			add_child(_convoy)
			_convoy.build(leg,rng)
			first_pass = _convoy.first
		"school":
			_notice(quality)
	_audio = Mix.new()
	add_child(_audio)
	_audio.install(zone,rng.randi(),vehicles().size(),NOTICE if zone=="school" else COALS)


func vehicles() -> Array[Node3D]:
	if _convoy:
		return _convoy.trucks
	return []


func rolling() -> bool:
	return _convoy!=null and _convoy.passing


func pose(clock: float, camera_at: Vector3, active: bool) -> void:
	_weather.tick(clock)
	if _convoy:
		_convoy.pose(clock,camera_at)
	if _mill:
		_mill.pose(clock)
	var gust := smoothstep(.49,1.22,sin(.581*clock+_phase)+.36*cos(2.2*clock))
	if _sheet and _moving:
		_sheet.set_shader_parameter(&"clock",clock)
		_sheet.set_shader_parameter(&"wind",gust)
	if _hook and _moving:
		_hook.rotation.z = (.022+.073*gust)*sin(4.139*clock+_phase)
		_hook.rotation.x = .023*cos(3.43*clock)
		_light.light_energy = 1.24+.126*sin(11.62*clock)
	_audio.tick(clock,camera_at,active,_convoy,_mill,gust)


func _lantern(quality: int) -> void:
	var w := Joinery.new()
	w.prepare(quality)
	w.begin()
	var high := LAMP+Vector3(.54,.0,.0)
	w.rail(high*Vector3(1.,.0,1.),high+Vector3.UP*.13,.091,.114,TIMBER)
	w.rail(high+Vector3.RIGHT*.185,LAMP-Vector3.RIGHT*.094,.058,.068,TIMBER)
	w.rail(high-Vector3.UP*.4,high-Vector3.RIGHT*.352,.062,.047,TIMBER)
	w.end(self,"Strut")
	_hook = Node3D.new()
	_hook.position = LAMP
	add_child(_hook)
	w.begin()
	w.tube(Vector3.ZERO,Vector3.DOWN*.142,.008,IRON)
	var lamp := Tools.place(_hook,"lantern",Vector3.DOWN*.516,.19)
	if lamp:
		lamp.visibility_range_end = 63.
	else:
		w.tube(Vector3.DOWN*.44,Vector3.DOWN*.259,.085,Color(.874,.53,.112,.798))
		w.tube(Vector3.DOWN*.515,Vector3.DOWN*.438,.106,IRON)
		w.tube(Vector3.DOWN*.264,Vector3.DOWN*.132,.099,IRON,.029)
	w.end(_hook,"Bracket")
	_light = OmniLight3D.new()
	_light.position = Vector3(.0,-.353,.04)
	_light.omni_range = 4.971
	_light.light_color = Color(1.,.642,.317)
	_light.light_energy = 1.24
	_hook.add_child(_light)


func _notice(quality: int) -> void:
	var w := Joinery.new()
	w.prepare(quality)
	w.begin()
	var board := Node3D.new()
	board.position = Vector3(32.,.0,-5.46)
	board.rotation.y = -.25
	add_child(board)
	var centre := Vector3(-.056,1.3,.19)
	var pin := centre+Vector3.UP*.251
	w.tube(pin+Vector3.FORWARD*.057,pin+Vector3.BACK*.029,.017,IRON)
	w.end(board,"Posting")
	var paper := MeshInstance3D.new()
	var page := QuadMesh.new()
	page.size = Vector2(.399,.557)
	page.subdivide_width = 15
	page.subdivide_depth = 20
	paper.mesh = page
	paper.position = centre
	_sheet = ShaderMaterial.new()
	_sheet.shader = Shader.new()
	_sheet.shader.code = SHEET
	paper.material_override = _sheet
	paper.extra_cull_margin = .45
	board.add_child(paper)
