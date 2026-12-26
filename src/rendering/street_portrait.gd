extends RefCounted
## Keep a single skinned surface, the same bind poses and the same material
## as the coat. Each portrait is carved once. No MeshInstances per feature.
const Figure := preload("res://src/rendering/figure_mesh.gd")
const Portrait := preload("res://src/rendering/portrait.gd")
static var _heads: Dictionary = {}

# Rest-space UV is in millimetres. Alpha below .65 tags the face and
# interpolates the front mask. Green identifies skin, hair and the cornea.
# Blue stores the vertical travel to the shared eyelid seam.
const MOTION := """
uniform vec4 gaze = vec4(0.);
uniform float speech = 0.;
uniform vec3 head_up = vec3(0.,1.,0.);
void vertex(){
	if (COLOR.a < .65) {
		float closure=(COLOR.b-.50196)*.016;
		float exposed=1.-smoothstep(.15,.6,COLOR.a);
		float x=abs(UV.x);
		float line=UV.y+42.+.035*UV.x+.0025*x*x;
		float lip=(1.-smoothstep(13.,38.,x))*(1.-smoothstep(-2.,1.,line));
		float jaw=max(lip,1.-smoothstep(-91.,-61.,UV.y));
		float brow=smoothstep(32.,43.,UV.y)*(1.-smoothstep(49.,64.,UV.y));
		float rise=.0038*brow*(1.-smoothstep(20.,56.,x))*gaze.w;
		VERTEX+=head_up*(closure*gaze.z+exposed*(rise-.0126*speech*jaw));
	}
}
float portrait(vec4 paint,vec2 uv) {
	float exposed=1.-smoothstep(.15,.6,paint.a);
	if(paint.g>.64) {
		vec2 eye=uv-gaze.xy;
		float r=length(eye);
		float tint=.018+.109*smoothstep(2.6,3.7,r)*(1.-smoothstep(4.9,6.,r));
		float glint=1.-smoothstep(.29,1.72,length(eye-vec2(2.,1.52)));
		float white=.5-.26*smoothstep(5.,16.,abs(uv.x));
		float ball=mix(tint,white,smoothstep(6.,6.73,r));
		return mix(ball+.55*glint,.046,smoothstep(.48,.92,gaze.z));
	}
	if(paint.g>.39) return paint.r;
	float x=abs(uv.x);
	float line=uv.y+42.+.035*uv.x+.0025*x*x;
	float open=(1.-smoothstep(14.,31.,x))*(1.-smoothstep(.66,1.84,abs(line)));
	float warm=smoothstep(24.,48.,x)*(1.-smoothstep(9.,26.,abs(uv.y+2.)));
	float socket=1.-smoothstep(4.,22.,length(vec2((x-42.)*.75,uv.y-24.)));
	float tint=paint.r*(1.-exposed*(.11*warm+.31*socket));
	return mix(tint,.021,exposed*open*(.54+.45*smoothstep(0.,.21,speech)));
}
"""


static func mount(batch: RefCounted, style: int, size: float, child: bool, shawl: bool) -> void:
	if not _heads.has(style):
		var carving := Portrait.Carving.new()
		_heads[style] = carving.build(Figure.SECTIONS.Head,style,true).surface_get_arrays(0)
	var data: Array = _heads[style]
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var eye: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var travel: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var first: int = batch.count
	for i in points.size():
		var p := points[i]
		var tone := tones[i]
		var front := smoothstep(.045,.087,-p.z)
		var luminance := .401 + (tone.r-tone.g)*(.241 if child or shawl else .29)
		var shape := p
		var jaw := 1.-smoothstep(-.094,-.022,p.y)
		var lid := 1.-smoothstep(.005,.022,absf(p.y-.026))
		var cheek := front*smoothstep(.018,.048,absf(p.x))*(1.-smoothstep(.004,.037,absf(p.y+.006)))
		shape.x *= .91-(.092 if child or shawl else .012)*jaw+.068*cheek
		shape.y = p.y*(.875 if child else .949)-.012
		shape.y += (.35 if child else .134)*lid*(p.y-.026)*front
		shape.z += .003*jaw-.004*cheek
		if child or shawl:
			shape.z += (.005 if child else .003)*front*(1.-smoothstep(.006,.023,absf(p.x))) \
					*(1.-smoothstep(.005,.035,absf(p.y+.006)))
		if tone.b > .39 and tone.b < .65:
			luminance = .057 if style != 2 else .155 + .048*tone.r
		var uv := eye[i]*1000. if tone.b>.65 else Vector2(p.x,p.y)*1000.
		var shift := travel[i].x*size*(1.22 if child else 1.083)
		var ink := Color(luminance,tone.b,.50196+shift/.016,.6-.49*front)
		batch.point(shape*size,normals[i],uv,ink)
	for index in ids:
		batch.surface.add_index(first+index)
