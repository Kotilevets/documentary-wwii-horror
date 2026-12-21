extends Node3D
## A writing surface in metres. The top plane, including the joints,
## never rises above y=0. The leaves of the reply belong to the caller.
const Props := preload("res://src/rendering/study_props.gd")
const Wear := preload("res://src/rendering/road_wear.gd")
const Hands := preload("res://src/rendering/plant_hands.gd")
const Tin := preload("res://src/rendering/tin_cup.gd")
const TABLE := """
shader_type spatial;
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap;
uniform float plank;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
float cut(vec2 v,vec2 a,vec2 b){
	vec2 ab=b-a;
	float k=clamp(dot(v-a,ab)/dot(ab,ab),0.,1.);
	return (1.-smoothstep(.00006,.00052,length(v-a-ab*k)))*sin(3.14159*k);
}
void fragment(){
	vec2 v=p+vec2(.0,.104*plank);
	vec2 u=p+vec2(.447,.733)*plank;
	vec3 fleck=texture(fibres,u*11.4).rgb-.5;
	vec3 wash=texture(fibres,u*vec2(.142,.465)).rgb-.5;
	vec2 burl=p-vec2(.207*cos(plank*2.7)+.043*sin(1.7*plank),.019*cos(4.6*plank));
	burl*=vec2(.64,1.);
	burl+=.0013*wash.xy;
	float r=length(burl);
	// The grain divides and rejoins round a small occluded branch.
	float w=p.y+.011*sin(u.x*4.8)+.002*wash.r
			+.014*burl.y*exp(-r*36.)/max(.005,r);
	vec2 flow=vec2(u.x,w+u.y-p.y);
	vec3 grain=texture(fibres,flow*vec2(.32,4.7)).rgb-.5;
	vec3 hair=texture(fibres,flow*vec2(.88,22.)).rgb-.5;
	float ring=.5+.5*sin(1191.*w+sin(u.x*17.)+grain.x*1.6);
	float annulus=1.-smoothstep(.006,.017,r);
	float eye=1.-smoothstep(.004,.006,r+.0007*grain.g);
	float scar=cut(v,vec2(.148,.06),vec2(.22,-.028))+
		cut(v,vec2(.189,.027),vec2(.216,-.013))+
		cut(v,vec2(-.21,-.104),vec2(-.055,-.126))+
		cut(v,vec2(-.151,-.139),vec2(-.078,-.103));
	float stain=abs(length(v-vec2(.207,-.099))-.042+.0012*wash.y);
	float rim=1.-smoothstep(.00047,.0037,stain);
	float edge=.0517-abs(p.y)+.0012*grain.y+.00042*fleck.x;
	float joint=1.-smoothstep(.0,.0027,edge);
	float lip=1.-smoothstep(.0,.0013,abs(edge-.0026));
	float bright=.98+.085*cos(plank*31.7+plank)+.27*wash.z+.26*grain.r+.32*hair.g+
			.13*fleck.r-.17*pow(ring,6.)-.36*eye+(.15*cos(2570.*r)-.19)*annulus;
	bright+=.16*lip-.71*joint-.36*scar-rim*(.25+.32*wash.r);
	// An irregular split on the sun-dried edge of the boards.
	float split=abs(p.y-.034-.0016*sin(u.x*28.)-.001*grain.g);
	bright-=.38*(1.-smoothstep(.0,.0007,split))*smoothstep(.19,.42,abs(p.x));
	ALBEDO=vec3(.243,.138,.071)*max(.072,bright);
	ROUGHNESS=.75+.12*hair.x+.09*wash.g;
	SPECULAR=.21;
}"""
const THREAD := """
shader_type spatial;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
	float outer=step(.0175,length(p.xz))*step(.0098,p.y)*(1.-step(.067,p.y));
	float shade=.64+.49*COLOR.r+.067*sin(5490.*p.y+atan(p.z,p.x));
	ALBEDO=mix(vec3(.35,.188,.072),vec3(.061,.32,.38),outer)*shade;
	ROUGHNESS=.85;
}"""
const CHART := """
shader_type spatial;
uniform sampler2D fibres : repeat_enable,filter_linear_mipmap;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
float ink(float d,float w){return 1.-smoothstep(w,w+.00032,abs(d));}
void fragment(){
	vec3 tooth=texture(fibres,p*12.7).rgb-.5;
	vec3 moss=texture(fibres,p*.59).rgb-.5;
	float trees=smoothstep(.03,.16,moss.r+.06*tooth.y);
	vec3 paper=mix(vec3(.5,.4,.24),vec3(.208,.261,.156),.47*trees);
	vec2 grid=abs(fract(p*38.)-.5)/38.;
	paper*=1.-.2*ink(min(grid.x,grid.y),.00004);
	float road=p.y+.016-.036*sin(p.x*21.)+.003*cos(p.x*98.)+.00008*tooth.x;
	float ford=p.x-.034-.014*sin(81.*p.y)-.004*sin(260.*p.y)+.00034*tooth.y;
	paper=mix(paper,vec3(.072,.201,.226),.88*ink(ford,.0012));
	paper=mix(paper,vec3(.31,.081,.037),.74*ink(road,.00054));
	float contour=abs(fract((length(p-vec2(.086,-.072))+.005*moss.b)*119.)-.5);
	paper*=1.-.19*ink(contour,.057);
	float edge=min(.085-abs(p.x),.064-abs(p.y));
	float fold=p.x-.039+.00034*tooth.y;
	paper*=.97+.19*tooth.r+.12*moss.g-.28*ink(fold,.00038)+.18*ink(fold-.001,.00055);
	paper*=.92-.34*ink(edge-.006,.00032)-.22*ink(edge-.008,.00007);
	ALBEDO=paper;
	ROUGHNESS=.93;
}"""


func _paint(code: String, grain := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	if grain:
		mat.set_shader_parameter("fibres",Wear.noise_tile())
	return mat


func _put(shape: Mesh, point: Vector3, paint: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = shape
	visual.material_override = paint
	visual.position = point
	add_child(visual)
	return visual


func build(quality: int) -> void:
	var board := BoxMesh.new()
	board.size = Vector3(1.14,.043,.1034)
	var oak := _paint(TABLE,true)
	for j in range(-3,4):
		var side := oak.duplicate() as ShaderMaterial
		side.set_shader_parameter("plank",float(j))
		_put(board,Vector3(0,-.0215,.104*j),side)
	_mug()
	_thread()
	_chart()
	_chip(Vector3(.092,0,-.133),.24,.94)
	_chip(Vector3(.124,0,-.128),2.64,.72)
	if quality>0:
		_chip(Vector3(.113,0,-.154),1.6,.41)


func _mug() -> void:
	var at := Vector3(.218,0,-.147)
	var mug := Props.place(self,"mug",at+Vector3(.0025,0,-.0026),-PI*.5)
	if mug==null:
		var maker := Tin.Ware.new()
		maker._place(self,"StockCup",at,16.,maker.tin)
		mug = get_node("StockCup")
		mug.scale = Vector3.ONE*.818
	mug.material_override = _paint(Hands.ENAMEL)
	mug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Props.contact(self,"CupContact",at,Vector2(.115,.115))
	var top := CylinderMesh.new()
	top.top_radius = .0421
	top.bottom_radius = .0421
	top.height = .001
	var tea := StandardMaterial3D.new()
	tea.albedo_color = Color("472613")
	tea.roughness = .14
	_put(top,at+Vector3.UP*.054,tea)


func _thread() -> void:
	var start := Vector3(-.223,.024,-.146)
	var reel := Props.place(self,"spool",start,.24)
	if reel==null:
		return
	reel.rotate_object_local(Vector3.BACK,-PI*.5)
	reel.material_override = _paint(THREAD)
	reel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	Props.contact(self,"ReelContact",(reel.transform*Vector3(0,.038,0)).slide(Vector3.UP),
			Vector2(.122,.063),.24)
	# Tangent at the underside of the winding, a lazy loop and a loose end.
	var centres: Array[Vector3] = [reel.transform*Vector3(.0197,.039,.004),
			Vector3(-.17,.001,-.137),Vector3(-.132,.001,-.129),
			Vector3(-.092,.001,-.143),Vector3(-.081,.001,-.162),
			Vector3(-.107,.001,-.166),Vector3(-.113,.001,-.152),
			Vector3(-.095,.0024,-.14),Vector3(-.067,.001,-.137),Vector3(-.049,.001,-.145)]
	var strand := SurfaceTool.new()
	strand.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 6
	const STEPS := 10
	for i in range(centres.size()-1):
		var a := centres[i]
		var b := centres[i+1]
		var prev := centres[maxi(i-1,0)]
		var after := centres[mini(i+2,centres.size()-1)]
		for j in STEPS:
			var u := float(j)/STEPS
			var point := a.cubic_interpolate(b,prev,after,u)
			var along := point.direction_to(a.cubic_interpolate(b,prev,after,u+.001))
			var side := along.cross(Vector3.UP).normalized()
			for k in SIDES:
				var normal := side.rotated(along,TAU*k/SIDES)
				strand.set_normal(normal)
				strand.add_vertex(point+.00068*normal)
			var base := (i*STEPS+j)*SIDES
			if base>0:
				for k in SIDES:
					var a0 := base+k
					var a1 := base+(k+1)%SIDES
					for idx: int in [a0-SIDES,a0,a1,a1,a1-SIDES,a0-SIDES]:
						strand.add_index(idx)
	var dye := StandardMaterial3D.new()
	dye.albedo_color = Color("57a8b8")
	dye.roughness = .91
	dye.cull_mode = BaseMaterial3D.CULL_DISABLED
	_put(strand.commit(),Vector3.ZERO,dye)


func _chart() -> void:
	var sheet := BoxMesh.new()
	sheet.size = Vector3(.17,.00076,.128)
	var map_ink := _paint(CHART,true)
	for j in 3:
		var at := Vector3(-.299+.001*j,.0004+.00077*j,-.025-.001*j)
		_put(sheet,at,map_ink).rotation.y = .176+.018*j
	Props.contact(self,"FoldContact",Vector3(-.298,-.0037,-.026),Vector2(.242,.192),.19)


func _chip(at: Vector3, yaw: float, size: float) -> void:
	# Curls left by the blade. Keep the line of blue lacquer on the
	# scalloped edge distinct from the streak of graphite on the thin side.
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	wood.roughness = .88
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ACROSS := [0.,.11,.17,.48,.84,.89,1.]
	const PAINT := ["52402a","bf8951","d1a26d","e1b580","dbab70","36557a","294866"]
	for j in 37:
		var t := j/36.
		var curl := -1.5+3.7*t
		var r := .0084+.0007*cos(28.*t)
		var width := .0058*pow(maxf(.0,sin(PI*t)),.54)
		var normal := Vector3(-sin(curl),.75*cos(curl),.66)
		for k in ACROSS.size():
			var u: float = ACROSS[k]
			var radius := r+width*(u-.5)
			var point := Vector3(radius*sin(curl),.00019+radius*(1.-cos(curl)),width*u+.002*t)
			strip.set_normal(normal.normalized())
			strip.set_color(Color(PAINT[k]).srgb_to_linear()*(.91+.084*cos(29.*t)))
			strip.add_vertex(point)
			if k and j:
				var idx := j*ACROSS.size()+k
				var last := idx-ACROSS.size()
				for n: int in [last-1,last,idx,idx,idx-1,last-1]:
					strip.add_index(n)
	var shaving := _put(strip.commit(),at,wood)
	shaving.rotation.y = yaw
	shaving.scale = Vector3.ONE*size
	Props.contact(self,"SliverContact",at-Vector3.UP*.0037,Vector2(.023,.011)*size,yaw)
