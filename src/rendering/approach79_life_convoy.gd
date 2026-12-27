extends Node3D
## These lorries share the running gear and suspension of the garrison
## truck. The painted fleet marks are part of the fictional assignment.
const Lorry := preload("res://src/rendering/field_lorry.gd")
const Plume := preload("res://src/rendering/garrison_vapour.gd")
const Props := preload("res://src/rendering/study_props.gd")
const Joinery := preload("res://src/rendering/camp_photographer.gd").Joinery
const MIST := """
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
varying flat float facing;
void vertex(){
	vec3 p = MODEL_MATRIX[3].xyz;
	vec3 ray = normalize(-MODEL_MATRIX[2].xyz-.124*MODEL_MATRIX[1].xyz);
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz-p);
	facing = smoothstep(-.59,.66,dot(eye,ray));
	vec3 up = normalize(cross(eye,ray)+vec3(.0,.0001,.0));
	float along = UV.y;
	VERTEX = p + ray*(10.*along) + (UV.x-.5)*up*(.098+along*2.41);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}
void fragment(){
	float edge = 1.-smoothstep(.0,.48,abs(UV.x-.5));
	ALBEDO=vec3(1.,.744,.427);
	ALPHA = (.052+.318*facing)*edge*exp(-UV.y*4.81)*smoothstep(.0,.019,UV.y);
}
"""
const SPEED := 7.1
const FLEET := [4,7,2,5]
const COVER := [Color(.53,.58,.52),Color(.82,.77,.62),Color(.47,.52,.56),Color(.61,.53,.44)]
const SEGMENTS := {4:[1,2,3,5],7:[0,1,2],2:[0,1,3,4,6],5:[0,2,3,5,6]}
var trucks: Array[Node3D] = []
var first := .0
var period := .0
var passing := false
var axis := Vector3.RIGHT
var _gaps: Array[float] = []
var _fumes: Array[Plume] = []
var _lights: Array[SpotLight3D] = []
var _moving := true
var _night := false


func build(leg: int, rng: RandomNumberGenerator) -> void:
	first = rng.randf_range(18.,21.)
	period = rng.randf_range(91.,112.)
	_moving = not GameState.flag("reduce_motion")
	_night = leg!=4
	axis = Vector3.LEFT if leg==4 else Vector3.RIGHT
	var pos := .0
	var quality := GameState.graphics_quality()
	var works := Joinery.new()
	works.prepare(quality)
	for i in (4 if leg==7 else 3):
		var truck := Lorry.new()
		truck.name = "Lorry%d"%FLEET[i]
		truck.set_meta(&"number",FLEET[i])
		truck.rotation.y = -axis.x*PI*.5
		add_child(truck)
		trucks.append(truck)
		_gaps.append(pos)
		pos += rng.randf_range(15.7,20.2)
		var tarp := truck.body.get_node("LorryHood") as MeshInstance3D
		tarp.material_override.albedo_color = COVER[i]
		_mark(works,truck,FLEET[i])
		_lamps(truck)
		var vapour := Plume.new(Plume.Kind.EXHAUST,float(i))
		vapour.position = Vector3(-.55,.47,2.77)
		vapour.visible = _moving
		truck.add_child(vapour)
		_fumes.append(vapour)
		Props.contact(truck,"Underbody",Vector3.ZERO,Vector2(2.45,6.51))
	pose(.0,Vector3.ZERO)


func _mark(w: Joinery, truck: Lorry, digit: int) -> void:
	# Hand-painted board. The stencils face out on both doors so the
	# silhouette reads the same on the eastbound and westbound journeys.
	w.begin()
	for side: float in [-1.,1.]:
		var origin := Vector3(.905*side,1.22,-1.02)
		var b := Basis(Vector3.UP,side*PI*.5)
		w.box(origin,Vector3(.484,.522,.023),Color(.023,.026,.021,.9),b)
		for p: float in [-1.,1.]:
			w.box(origin+b*Vector3(.202*p,.224,.015),Vector3(.031,.029,.012),Color(.19,.178,.166,.41),b)
		for line: int in SEGMENTS[digit]:
			var horizontal := line in [0,3,6]
			var x := 0. if horizontal else (.114 if line in [1,2] else -.114)
			var y: float = [.192,.096,-.096,.0,-.096,.096,-.192][line]
			var size := Vector3(.281,.05,.006) if horizontal else Vector3(.051,.194,.006)
			w.box(origin+b*Vector3(x,y,.014),size,Color(.916,.86,.682,.84),b)
	w.end(truck.body,"FleetMark")


func _lamps(truck: Lorry) -> void:
	var strip := BoxMesh.new()
	strip.size = Vector3(.202,.032,.011)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1.,.72,.4)
	mat.emission_energy_multiplier = 2.4 if _night else 1.7
	strip.material = mat
	var haze := QuadMesh.new()
	var volume := ShaderMaterial.new()
	volume.shader = Shader.new()
	volume.shader.code = MIST
	haze.material = volume
	for side: float in [-1.,1.]:
		var slit := MeshInstance3D.new()
		slit.mesh = strip
		slit.position = Vector3(side*.71,1.187,-2.631)
		slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		truck.body.add_child(slit)
		var beam := MeshInstance3D.new()
		beam.mesh = haze
		beam.position = slit.position
		beam.extra_cull_margin = 11.
		beam.visibility_range_end = 63.
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		truck.body.add_child(beam)
	# A single overlapping patch on the road, clear of the bumper.
	var pool := SpotLight3D.new()
	pool.position = Vector3(.0,1.18,-2.86)
	pool.light_color = Color(1.,.816,.533)
	pool.light_energy = 7.73 if _night else 3.19
	pool.spot_angle = 19.
	pool.spot_range = 17.
	pool.rotation.x = -.184
	pool.shadow_enabled = false
	truck.body.add_child(pool)
	_lights.append(pool)


func pose(clock: float, eye: Vector3) -> void:
	var head := SPEED * (fposmod(clock-first+27.,period)-27.)
	passing = false
	for i in trucks.size():
		var truck: Lorry = trucks[i]
		var at := head - _gaps[i]
		truck.position = Vector3(axis.x*at,.017,-76.)
		truck.visible = absf(at)<173.
		passing = passing or absf(at)<=97.
		if not truck.visible:
			continue
		var d := eye.distance_squared_to(truck.position)
		_lights[i].visible = d < 73.*73.
		truck.pose(at,SPEED if _moving else .0)
		if _moving and d < 36.*36.:
			_fumes[i].pose(clock,SPEED)
