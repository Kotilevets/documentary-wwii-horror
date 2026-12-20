shader_type spatial;
render_mode unshaded, shadows_disabled;

// A moving shadow on the back of a curtain, in metres relative to the
// existing sash. The same profile passes through the light in the hall.
uniform sampler2D flecks : repeat_enable, filter_linear_mipmap;
instance uniform vec4 figure = vec4(-1.0, 0.0, 0.0, 1.0);
instance uniform bool hall = false;
// Lamp intensity and vertical displacement below the sill, in metres.
instance uniform vec2 lamp_and_drop = vec2(1.0, 0.0);
varying vec2 point;
varying vec3 inside;

float oval(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x,r.y);
}

float segment(vec2 p, vec2 a, vec2 b, float radius) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p-a,d) / dot(d,d), 0.0, 1.0)) - radius;
}

float square(vec2 p, vec2 sides) {
	vec2 d = abs(p) - sides;
	return min(max(d.x,d.y),0.0) + length(max(d,vec2(0.0)));
}

void vertex() {
	point = VERTEX.xy;
	inside = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX);
}

void fragment() {
	vec2 p = point;
	vec2 view = clamp(inside.xy / max(0.25,inside.z),vec2(-1.4),vec2(1.4));
	vec3 grain = texture(flecks, p * vec2(0.16,0.12)).rgb;
	float folds = sin(p.x*46.0 + 1.9*sin(9.0*p.x) + 0.24*p.y);
	float crease = 0.5 + 0.5*cos(p.x*109.0 + 0.31*folds);
	if (hall) { p.y -= 0.482; }
	p -= view * (hall ? 0.27 : 0.044);
	p.y += lamp_and_drop.y;
	p.x = (p.x-figure.x)*sign(figure.w);
	bool peak = abs(figure.w) > 1.5;
	vec2 head = p - vec2(0.038 + 0.028*figure.y,0.067 - 0.026*figure.y);
	head.y += head.x * (0.09+0.29*figure.y);
	// Skull, brow, bridge, lips and coat collar.
	float shade = oval(head,vec2(0.098,0.128));
	shade = min(shade,segment(head,vec2(-0.02,-0.047),vec2(0.066,-0.098),0.039));
	shade = min(shade,segment(head,vec2(0.075,0.016),vec2(0.099,-0.039),0.015));
	shade = min(shade,oval(head-vec2(0.092,-0.068),vec2(0.015,0.014)));
	shade = min(shade,segment(p,vec2(0.019,0.02),vec2(-0.019,-0.126),0.085));
	shade = min(shade,segment(p,vec2(-0.093,-0.034),vec2(0.043,-0.081),0.050));
	shade = min(shade,oval(p-vec2(-0.082,-0.167),vec2(0.149,0.123)));
	shade = min(shade,oval(p-vec2(-0.078,-0.304),vec2(0.235,0.216)));
	// The longer view through the door shows the hem and the stride.
	// Keep the load-bearing foot planted while the other one swings.
	float step_phase = 5.18 * figure.x;
	float sway = sin(step_phase);
	float coat = -0.084 + 0.021*sin(5.1*p.y);
	float hem = -0.87 + sway*0.04;
	shade = min(shade,segment(p,vec2(-0.05,-0.23),vec2(coat,-0.66),0.178));
	shade = min(shade,square(p-vec2(coat,-0.647),vec2(0.218-0.112*(p.y+0.65),0.225+0.085*(p.x-coat)*sway)));
	if (hall) {
		for (int k = 0; k < 2; k++) {
			float leg = k == 0 ? 1.0 : -1.0;
			float swing = leg * sway;
			float flex = max(0.0,cos(step_phase)*leg);
			vec2 boot = vec2(-0.08+0.319*swing,-1.426 + 0.092*flex + 0.066*swing*swing);
			vec2 knee = vec2(-0.039 + 0.151*swing + 0.116*flex, -1.032 + 0.045*flex);
			shade = min(shade, segment(p, vec2(coat,hem+0.17), knee, 0.103));
			shade = min(shade, segment(p, knee, boot, 0.067));
			shade = min(shade, segment(p, boot, boot+vec2(0.131,-0.026), 0.057));
		}
		vec2 cuff = vec2(-0.212 - 0.21*sway,-0.728+0.084*abs(sway));
		shade = min(shade,segment(p,vec2(-0.116,-0.181),cuff,0.076));
		shade = min(shade,oval(p-cuff+vec2(0.0,0.073),vec2(0.053,0.096)));
	}
	if (peak) {
		shade = min(shade,oval(head-vec2(-0.013,0.102),vec2(0.128,0.052)));
		shade = min(shade,segment(head,vec2(-0.094,0.062),vec2(0.142,0.046),0.016));
	} else {
		shade = min(shade,oval(head-vec2(-0.011,0.059),vec2(0.121,0.116)));
		shade = min(shade,segment(head,vec2(-0.132,0.016),vec2(0.125,0.046),0.016));
	}
	// The cup traces an arc around the elbow and tips at the mouth.
	float lift = figure.z;
	vec2 elbow = vec2(0.072+0.10*lift,-0.427+0.092*lift);
	vec2 wrist = mix(vec2(0.296,-0.306),vec2(0.183,-0.082),lift);
	wrist.x += 0.051*sin(3.14159*lift);
	shade = min(shade,segment(p,vec2(-0.096,-0.163),elbow,0.080));
	shade = min(shade,segment(p,elbow,wrist,0.056));
	vec2 mug = p-wrist-vec2(-0.026,0.033);
	mug.x += mug.y * (0.68*lift);
	shade = min(shade,square(mug,vec2(0.049,0.058)));
	shade = min(shade,square(mug-vec2(0.0,0.057),vec2(0.056,0.006)));
	shade = min(shade,abs(length(mug-vec2(0.059,0.0))-0.034)-0.007);
	float blur = (hall ? 0.023 : 0.012) + fwidth(shade)*0.7;
	float body = 1.0 - smoothstep(-blur,blur,shade);
	vec2 q = point;
	float value;
	if (hall) {
		vec2 recess = q - view * 0.46;
		float beam = exp(-1.58 * length(recess - vec2(0.26,0.49)));
		float boards = smoothstep(0.45,0.49,abs(fract(recess.y*6.4)-0.5));
		value = (0.004 + 0.169*beam) * (1.0-0.31*boards) * (1.0-0.96*body);
	} else {
		float rim = smoothstep(0.26,0.41,abs(q.x)) + smoothstep(0.19,0.31,abs(q.y));
		float weave = texture(flecks,q*vec2(0.94,1.56)).b;
		float cloth = 0.137 + 0.016*folds + 0.008*crease + 0.009*weave;
		float glow = cloth * (1.0 - 0.29*rim) * (1.0 - 0.86*body);
		float moisture = texture(flecks,q*vec2(0.74,0.063)).g;
		float light = smoothstep(-0.26,0.16,q.y - 0.23 * view.y);
		value = glow + 0.027 * light * grain.r + 0.021 * max(0.0,moisture - 0.58);
	}
	float unlit = hall ? 0.001 : 0.0017 + 0.0024 * grain.r;
	ALBEDO = vec3(mix(unlit, value, lamp_and_drop.x) * (0.87 + 0.24 * grain.g));
}
