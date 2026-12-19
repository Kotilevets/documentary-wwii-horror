// Distance across the two faces of the stove in metres, measured from the
// front corner. A crack runs ahead of the plaster that exposes the brick.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float age = 0.0;

float grit(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.y) * v.z);
}

float rough(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(grit(i), grit(i+vec2(1,0)), f.x),
			mix(grit(i+vec2(0,1)), grit(i+vec2(1)), f.x), f.y);
}

float fissure(vec2 p, vec2 a, vec2 b, float w) {
	vec2 v = b - a;
	float t = clamp(dot(p - a,v) / dot(v,v), 0.0, 1.0);
	return length(p - a - t*v) - mix(w, 0.0007, t);
}

void fragment() {
	vec2 p = UV;
	float sand = rough(p * 331.0);
	float chips = rough(p * 94.0);
	float lumps = rough(p * 24.0);
	float wear = (sand - 0.5) * 0.009 + (chips - 0.5) * 0.029 + (lumps - 0.5) * 0.073;
	// The hairline crosses several grains before changing direction.
	float bend = (lumps - 0.5)*0.047 + (chips - 0.5)*0.009;
	vec2 web = p + vec2(bend, (rough(p*36.0)-0.5)*0.032 + bend * 0.17);
	float hair = fissure(web,vec2(0.16,1.30),vec2(0.32,1.71),0.0043);
	hair = min(hair, fissure(web,vec2(0.235,1.48),vec2(0.105,1.60),0.0025));
	hair = min(hair, fissure(web,vec2(0.28,1.20),vec2(0.63,1.35),0.0041));
	hair = min(hair, fissure(web,vec2(0.52,1.30),vec2(0.58,1.50),0.0023));
	hair = min(hair, fissure(web,vec2(0.14,1.10),vec2(0.34,0.78),0.0039));
	hair = min(hair, fissure(web,vec2(0.34,0.78),vec2(0.22,0.46),0.0027));
	hair = min(hair, fissure(web,vec2(0.234,0.948),vec2(0.54,0.84),0.002));
	hair = min(hair, fissure(web,vec2(-0.02,1.11),vec2(-0.17,0.88),0.0026));
	hair = min(hair, fissure(web,vec2(-0.17,0.88),vec2(-0.09,0.69),0.002));
	hair = min(hair, fissure(web,vec2(0.11,1.25),vec2(-0.22,1.53),0.0034));
	float delay = max(0.0, length(p - vec2(0.12,1.23)) * 0.36 - 0.025);
	float section = length((p - vec2(0.13,1.19)) * vec2(0.79, 1.0)) - 0.14;
	section = min(section, length((p - vec2(0.034,1.30)) * vec2(0.90, 1.0)) - 0.098);
	section = min(section, length((p - vec2(0.199,1.055)) * vec2(1.0, 0.60)) - 0.081);
	section = min(section, length((p - vec2(0.304,1.206)) * vec2(0.72, 1.0)) - 0.054);
	section = min(section, length(p - vec2(0.298,0.855)) - 0.034);
	section += wear + 0.026 * (rough(p*11.0)-0.5);
	float start = 0.052 + delay + smoothstep(1.23,1.45,p.y)*0.44
			+ (1.0-smoothstep(0.85,1.12,p.y))*0.52 + 0.154 * rough(p*17.0);
	section += 0.22 * (1.0 - smoothstep(start-0.09, start+0.07, age));
	float feather = clamp(fwidth(hair), 0.0007, 0.0025);
	if (age < delay || min(hair - feather*0.45, section) > 0.0) {
		discard;
	}
	// The brick face lies a centimetre behind the wash. Intersect the
	// sight line with that plane, limiting the travel at grazing angles.
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec2 slope = p.x < 0.0 ? vec2(-eye.z,eye.y) / max(0.44,-eye.x)
			: eye.xy / max(0.44,-eye.z);
	vec2 brick = p - 0.011 * slope;
	float pits = rough(brick*183.0);
	float stain = rough(brick*31.0);
	vec2 mortar = brick + vec2(0.002*(pits-0.5) + 0.011*(stain-0.5), 0.005*(stain-0.5));
	float row = floor(mortar.y / 0.076);
	vec2 bond = vec2(mortar.x / 0.253 + 0.5*mod(row,2.0) + 0.058, mortar.y / 0.076);
	vec2 joint = (0.5-abs(fract(bond)-0.5))*vec2(0.253,0.076);
	float edge = min(joint.x, joint.y);
	float stone = (0.054 + 0.045*grit(floor(bond))) * (0.35 + 0.56*stain + 0.76*pits);
	float clay = mix(0.165 * (0.4 + pits), stone, smoothstep(0.002,0.006,edge));
	// Fine recess along the lower edge of each course and powdery
	// lime clinging to the rough margins of the break.
	clay *= 0.64 + 0.36 * smoothstep(0.02,0.16,fract(bond.y));
	float bed_edge = section + 0.02*(chips-0.5);
	float tone = mix(clay, 0.015 + 0.032*sand, smoothstep(-0.027,-0.013,bed_edge));
	tone = mix(tone, 0.17 * (0.38 + lumps + sand), smoothstep(-0.013,-0.009,bed_edge));
	tone = mix(tone, 0.47 * (0.51 + sand), smoothstep(-0.006,-0.002,section));
	if (section > 0.0) {
		tone = mix(0.018 + 0.059*sand, 0.27, smoothstep(-feather,feather,hair));
	}
	ALBEDO = vec3(tone);
	ROUGHNESS = 0.99;
}
