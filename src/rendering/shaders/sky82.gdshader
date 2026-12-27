shader_type sky;
render_mode disable_fog;

// Thin distant cirrus over a lower, broken layer. Only the viewpoint
// changes. Reading a page or pausing never advances cloud or shadow time.
uniform sampler2D field_map : repeat_enable, filter_linear_mipmap;
uniform vec3 axis;
uniform vec2 drift;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 cloud : source_color;
uniform vec3 flash : source_color;
uniform float cover;
uniform float halo;
uniform float disc;

float mass(vec2 p) {
	vec2 shift = texture(field_map, p * .0049).rg - .5;
	vec2 u = (p + shift * .94) / 128.;
	vec3 a = texture(field_map, u).rgb;
	vec3 b = texture(field_map, u*2.39+vec2(.31,.08)).rgb;
	float c = texture(field_map, u*6.37+.34).g;
	float d = texture(field_map, u*15.13+.5).r;
	return dot(a,vec3(.39,.075,.08)) + dot(b.rb,vec2(.23,.079)) + c*.101 + d*.045;
}
void sky() {
	vec3 v = EYEDIR;
	float y = max(v.y,0.);
	float edge = exp(-y*6.2);
	float gap = distance(axis,v);
	vec2 uv = (mat2(vec2(.82,-.5724),vec2(.5724,.82))*v.xz) / (.153+y);
	vec2 low = uv*vec2(4.2,6.1)+drift;
	float grey = mass(low);
	float thick = smoothstep(.44,.69,grey+.28*(cover-.5));
	float forward = exp(-gap*3.1);
	vec3 sky = mix(zenith,horizon,edge);
	vec3 haze = flash*(.11+.78*forward*forward);
	float high = mass(uv*vec2(1.63,9.3)+drift.yx);
	sky = mix(sky,cloud,.24*smoothstep(.35,.76,high)*(1.-edge));
	vec3 bottom = mix(horizon,cloud,.36+.56*(1.-edge));
	float fringe = smoothstep(.14,.66,thick)*(1.-smoothstep(.64,.99,thick));
	sky = mix(sky,bottom*(.69+.55*(1.-grey)),thick*(1.-.53*edge));
	float light = halo * (.3+.7*(1.-thick));
	sky += light*(haze + .51*forward*fringe*flash + 2.67*flash*exp(-gap*19.));
	sky += disc*flash*(1.-smoothstep(.006,.009,gap))*(1.-.94*thick);
	sky = mix(sky,horizon,smoothstep(.02,.16,-v.y));
	if(AT_CUBEMAP_PASS) {
		sky = min(sky,vec3(.77))*.39;
	}
	COLOR = sky;
}
