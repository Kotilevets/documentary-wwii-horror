extends "res://src/rendering/road78_ground_nature.gd"
## Wet silt, pine needles, orchard soil and the scraped road surface.
const MILLPOND := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float current;
varying vec2 p;
void vertex() { p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment() {
	float t=TIME*current;
	vec2 first=texture(ripples,p*vec2(.13,.52)+t*vec2(.046,.029)).rg;
	vec2 second=texture(ripples,p.yx*vec2(.128,.561)+t*vec2(-.017,.082)).gr;
	float fleck=texture(ripples,p*.76).g;
	// Distance to the local shoreline in metres, independent of pool size.
	float bank=UV.x+.43*(fleck-.31)+.052*(first.r+second.y);
	if (bank<.07) discard;
	float wet=smoothstep(.04,.77,bank);
	vec3 wave=vec3(.39*(first.x-second.y),1.,.51*(second.x-first.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(wave,0.)).xyz);
	float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),.0,1.),3.);
	vec3 deep=vec3(.035,.047,.034)*(.57+.86*first.g+.94*second.y);
	vec3 reflected=vec3(.19,.213,.221)*(.57+.52*first.x+.45*second.y);
	vec3 silt=vec3(.094,.071,.042)*(.31+1.26*fleck);
	ALBEDO=mix(silt,mix(deep,reflected,.62*fresnel),wet);
	EMISSION=reflected*wet*fresnel*.118;
	ROUGHNESS=mix(.81,.196+.157*first.g,wet);
	SPECULAR=.61;
}
"""
const GROUND_COLORS := {
	"camp":[Vector3(.082,.068,.036),Vector3(.134,.093,.051),.39,1.02],
	"mill":[Vector3(.078,.076,.044),Vector3(.141,.094,.047),.63,1.63],
	"school":[Vector3(.114,.112,.049),Vector3(.163,.129,.072),.29,1.37],
	"market":[Vector3(.098,.087,.063),Vector3(.128,.102,.069),.48,2.18],
}


func terrain(owner: Node3D, zone: String, wartime: bool, value: int) -> void:
	# Initialise the shared terrain with a flat substrate. The market
	# roadway sits flush with the ground, unlike the railway in Act II.
	super.terrain(owner,"haven" if zone=="camp" else "ash",wartime,value)
	site = zone
	if zone=="mill":
		water = _shader(MILLPOND)
		water.set_shader_parameter("ripples",preload("res://assets/textures/procedural/foliage_albedo.png"))
		water.set_shader_parameter("current",.0 if GameState.flag("reduce_motion") else 1.)
	var colors: Array = GROUND_COLORS[zone]
	width = colors[3]
	_soil.set_shader_parameter("width",width)
	_soil.set_shader_parameter("soil",colors[0])
	_soil.set_shader_parameter("track_tint",colors[1])
	_soil.set_shader_parameter("wet",colors[2])
	_soil.set_shader_parameter("railway",zone=="market")


func _collect(kind: int, p: Vector3, factor: Vector3, angle: float) -> void:
	if site=="market" and absf(p.z+76.)<6.12:
		return
	if kind>=4 and kind<10:
		if site=="mill":
			if kind!=6 and wet(Vector2(p.x,p.z),.96):
				return
			if p.distance_to(Vector3(-34,0,-6.65))<3.36:
				return
		elif site=="market":
			factor.y *= .49
			if kind==4 and absf(p.z)<26.:
				return
		elif site=="school":
			factor.y *= .81
	if site=="mill" and kind>=10 and p.z< -82. and p.z> -98.:
		return
	super._collect(kind,p,factor,angle)


func pond(at: Vector3, span: Vector2, height: float) -> void:
	# Two rings follow the shore. Interpolating the actual width of the
	# muddy edge avoids giant stretches along the major axis of a long pool.
	var rim := PackedVector3Array()
	var inner := PackedVector3Array()
	var count := clampi(ceili(span.length()*8.),96,320)
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_normal(Vector3.UP)
	for i in count:
		var a := i*TAU/count
		var n := Vector3(cos(a),0,sin(a))
		var edge := Vector3(n.x*span.x,0,n.z*span.y)
		var noise := .081*sin(a*5.+at.x)+.041*sin(a*9.+at.z)+.037*sin(a*23.)+.016*sin(a*41.)
		edge += n*noise*minf(8.,minf(span.y,span.x))
		rim.append(edge)
		inner.append(edge-n*1.55)
		if i%2==0:
			var p := edge+at+n*rng.randf_range(-.31,.47)
			_collect(6,p,Vector3(.88,rng.randf_range(.41,1.37),.88),i*2.39)
	for i in count:
		var j := (i+1)%count
		for point in [Vector3.ZERO,inner[i],inner[j],inner[i],inner[j],rim[j],
				inner[i],rim[j],rim[i]]:
			var depth := .0 if point==rim[i] or point==rim[j] else 1.55
			_tool.set_uv(Vector2(depth,0))
			_tool.add_vertex(point)
	_tool.index()
	var surface := MeshInstance3D.new()
	surface.mesh = _tool.commit()
	surface.material_override = water
	surface.position = at+Vector3.UP*height
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)
