extends MeshInstance3D
## A small, gently bowed silver print, positive normal on the emulsion.
const GROUP := preload("res://assets/textures/ui/camp_print.png")
const PAPER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D negative:source_color,filter_linear_mipmap_anisotropic;
void vertex(){
	VERTEX.z+=.0031*sin(UV.x*3.14159)*(.67+.33*UV.y);
	VERTEX.z+=.00095*sin(UV.y*4.4+.22);
	NORMAL=normalize(vec3(-.065*cos(3.14159*UV.x),.04*cos(4.4*UV.y+.22),1.));
}
void fragment(){
	vec2 edge=min(UV,vec2(1.)-UV)*vec2(150.,100.);
	if(edge.x<.49+.42*cos(UV.y*251.33)||edge.y<.49+.42*cos(UV.x*377.))discard;
	float grain=fract(52.982*fract(dot(floor(UV*vec2(1411.,918.)),vec2(.06711,.00583))))-.5;
	float margin=min(edge.x,edge.y);
	vec3 paper=vec3(.86,.74,.56)*(.85+.15*smoothstep(.22,5.,margin));
	if(FRONT_FACING && margin>4.1){
		vec3 photo=texture(negative,(UV-.5)*vec2(1.058,1.089)+.5).rgb;
		paper=paper*(photo*.944+.022);
	}
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ALBEDO=paper*(.86+.069*grain);
	EMISSION=paper*.22;
	ROUGHNESS=.72;
	SPECULAR=.12;
}"""


func _ready() -> void:
	var surface := QuadMesh.new()
	surface.size = Vector2(.15,.10)
	surface.subdivide_width = 32
	surface.subdivide_depth = 20
	var stock := ShaderMaterial.new()
	stock.shader = Shader.new()
	stock.shader.code = PAPER
	stock.set_shader_parameter("negative",GROUP)
	surface.material = stock
	mesh = surface
	name = "SilverPrint"
