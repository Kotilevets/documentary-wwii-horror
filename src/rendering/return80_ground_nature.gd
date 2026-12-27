extends "res://src/rendering/road78_ground_nature.gd"
## There is one crossing on each north-south lane. Both visits share the
## same banks, right down to the gaps in the reeds beneath the handrails.
const BROOK := 27.
const SURFACE := -.24
const CURRENT := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float current;
uniform float dusk;
varying vec2 p;
void vertex(){ p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment(){
	float t=TIME*current;
	vec2 a=texture(ripples,p*vec2(.159,.679)-t*vec2(.042,.027)).rg;
	vec2 b=texture(ripples,p.yx*vec2(.454,.282)+t*vec2(.025,-.066)).gr;
	float grain=texture(ripples,p*vec2(.524,1.121)-t*vec2(.084,.194)).g;
	float bank=.72;
	if(abs(p.y-27.)<7.){
		float side=p.y-27.-.57*sin(p.x*.143)-.27*cos(p.x*.5);
		float edge=4.+.39*sin(p.x*.21)+.16*cos(p.x*2.26)-abs(side);
		bank=smoothstep(.04,1.47,edge+(grain-.3)*.65);
	}
	vec3 n=vec3(.39*(a.r-b.r),1.,.51*(a.g-b.g));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	vec3 silt=vec3(.091,.071,.044)*(.54+grain*1.14);
	vec3 pool=vec3(.029,.053,.041)*(.51+a.r+b.g);
	vec3 sky=vec3(.184,.231,.254)*(.47+.68*a.g+.63*b.r);
	vec3 light=mix(silt,mix(pool,sky,grazing*.74),bank);
	float glint=smoothstep(.431,.51,a.g*.4+b.r*.31+grain*.29);
	ALBEDO=light*(1.-dusk*.234);
	EMISSION=light*.14+vec3(.44,.419,.361)*glint*bank*grazing;
	ROUGHNESS=.78;
}
"""
var brook := false
var _clearance: Image


func _shader(code: String) -> ShaderMaterial:
	return super._shader(CURRENT if code==WATER else code)


func terrain(owner: Node3D, zone: String, wartime: bool, value: int) -> void:
	brook = zone in ["bridge","class"]
	super.terrain(owner,"haven" if zone=="verge" else ("marsh" if brook else "ash"),wartime,value)
	# September. A few yellow birches are showing through all the green.
	foliage.set_shader_parameter("age",.51)
	grass.set_shader_parameter("age",.62)
	if brook:
		width = 1.53
		_soil.set_shader_parameter("width",width)
		_soil.set_shader_parameter("peat",false)
		_soil.set_shader_parameter("soil",Vector3(.114,.112,.053))
		_soil.set_shader_parameter("track_tint",Vector3(.158,.116,.067))
		_soil.set_shader_parameter("wet",.43)
		water.set_shader_parameter("dusk",.54)
		_plane(Vector3(0,SURFACE,BROOK),Vector2(374,12.6),water)
		for j in 961:
			var x := rng.randf_range(-139.,139.)
			var side := 1. if j%2 else -1.
			var z := _rim(x,side)+side*rng.randf_range(-.71,.19)
			var height := rng.randf_range(.62,2.13)*(.86+.37*sin(x*1.41))
			if absf(fposmod(x,52.)-26.)>5.2:
				_collect(6,Vector3(x,SURFACE-.11,z),Vector3(.94,height,.94),j*2.39)


func _rim(x: float, side: float) -> float:
	return BROOK+side*(4.+.39*sin(x*.21)+.16*cos(x*2.26))+.57*sin(x*.143)+.27*cos(x*.5)


func _plane(p: Vector3, size: Vector2, mat: Material) -> void:
	if not brook or mat!=_soil:
		super._plane(p,size,mat)
		return
	# Lower only the section between the verges. A continuous ripple plane
	# intersects the slope at the two irregular edges, below the bridge.
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()
	for i in 749:
		var x := i*.5-size.x*.5
		var row := PackedVector3Array()
		for s: float in [-1.,1.]:
			var edge := _rim(x,s)
			var line := PackedVector3Array([
				Vector3(x,0,size.y*.5*s), Vector3(x,0,BROOK+s*6.28),
				Vector3(x,SURFACE,edge), Vector3(x,-.95,edge-1.42*s)])
			if s>0:
				line.reverse()
			row.append_array(line)
		if i>0:
			for j in row.size()-1:
				_face(last[j],row[j],row[j+1],last[j+1],Color.WHITE)
		last = row
	_tool.index()
	var carpet := MeshInstance3D.new()
	carpet.mesh = _tool.commit()
	carpet.material_override = mat
	carpet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(carpet)


func wet(p: Vector2, margin := 1.) -> bool:
	return (brook and absf(p.y-BROOK)<6.31*margin) or super.wet(p,margin)


func scatter() -> void:
	# Keep a reference while the grass is being planted. The common
	# scatterer moves the footprints to the GPU before creating tufts.
	_clearance = _contact_map
	super.scatter()
	_clearance = null


func _collect(kind: int, p: Vector3, factor: Vector3, angle: float) -> void:
	if brook and kind!=6 and absf(p.z-BROOK)<6.35:
		return
	if _clearance and kind in [4,5,7]:
		var pixel := Vector2i(p.x*2.+224.,p.z*2.+188.)
		if _clearance.get_pixelv(pixel).r>(.13 if kind==7 else .56):
			return
	super._collect(kind,p,factor,angle)
