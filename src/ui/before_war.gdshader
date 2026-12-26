shader_type canvas_item;
render_mode unshaded;

// A single positive print, with space for the story above the lower rebate.
uniform float time = 0.0;
uniform float reveal = 1.0;
uniform float exposure = 1.0;
uniform bool reading = false;
void fragment() {
	vec3 original = texture(TEXTURE, UV).rgb;
	vec2 p = (UV-.5)*vec2(1.2,1.0);
	float light = dot(original,vec3(.299,.587,.114));
	float y = smoothstep(-.085,1.115,light);
	vec3 paper = vec3(.042,.035,.026) + vec3(1.03,.944,.793)*y;
	paper = mix(paper,original,.19);
	paper *= 1.04 - .46*smoothstep(.04,.77,dot(p,p));
	paper *= (.39+.61*smoothstep(0.,.223,UV.y))*(1.-.94*smoothstep(.66,.972,UV.y));
	if (reading) {
		paper *= .075+.57*smoothstep(.54,.91,UV.x);
	}
	float grain = fract(52.982 * fract(dot(FRAGCOORD.xy+floor(time*18.),vec2(.06711056,.00583715))))-.5;
	COLOR = vec4(max(vec3(.012), (paper*exposure+grain*.043)*reveal),1.);
}
