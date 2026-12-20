// The same envelope as Act3Layout and Hamlet._command_post, reflected
// in world space. A downward look still sees the eaves above the screen.
// No secondary camera or framebuffer copies on the patrol's sight path.
uniform bool garrison = false;
uniform bool yard_soil = false;
uniform float breach = 0.0;

float post_image(vec2 p, vec3 ray, float sky) {
	float shadow = roof_in_pool(p,ray,vec4(-9.5,-95.0,3.78,4.28),vec2(5.053,1.307));
	float wall = 0.107;
	if (ray.x < -0.02 && p.x > -6.0) {
		float t = (-6.0 - p.x) / ray.x;
		vec2 q = vec2(p.y + 95.0 + ray.z*t, t*ray.y);
		if (q.y < 4.93 && abs(q.x) < 4.0) {
			float row = q.y > 2.51 ? 3.684 : 1.39;
			vec2 frame = vec2(q.x - 2.54 * round(q.x / 2.54), q.y - row);
			vec2 edge = abs(frame);
			float window = (1.0-smoothstep(0.45,0.50,edge.x)) * (1.0-smoothstep(0.65,0.70,edge.y));
			float sash = min(edge.x, min(edge.y,abs(frame.y-0.21)));
			float pane = (0.037 + 0.165 * step(2.5,q.y)) * smoothstep(0.014,0.041,sash);
			if (q.x > 1.4 && q.y < 2.51) { pane *= 0.32; }
			if (q.x < 0.0 && q.x > -0.51 && q.y < 1.60) { pane *= 1.0-breach; }
			float belt = smoothstep(0.04,0.086,abs(q.y-2.51)) * smoothstep(0.33,0.42,q.y);
			wall = mix(0.115 + 0.126*belt,0.021+pane,window);
			float tint = textureLod(field,vec2(q.x*0.058,q.y*0.061),0.7).g;
			wall *= 0.80 + 0.36*tint;
			// Use the original upper hinge as the pivot of the reflected leaf.
			vec2 local = vec2(abs(q.x)-0.516,q.y-1.823);
			float a = q.x > 0.0 ? 0.38*breach : 0.0;
			local = mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)))*local;
			if (local.x > -0.02 && local.x < 0.41 && abs(local.y+0.433) < 0.64) {
				wall = 0.068 + 0.051*tint - 0.044*(1.0-smoothstep(0.025,0.06,abs(abs(local.y+0.433)-0.43)));
			}
			if (edge.x < 0.58 && abs(frame.y + 0.699) < 0.05) { wall *= 0.50; }
		}
	}
	float huts = 0.0;
	if (ray.x < 0.0) {
		for (int i = 0; i < 4; i++) {
			huts = max(huts,roof_in_pool(p,ray,vec4(-9.0,-52.0-10.0*float(i),2.8,3.2),vec2(3.0,1.6)));
		}
	} else {
		huts = max(roof_in_pool(p,ray,vec4(6.5,-52.0,2.8,3.2),vec2(3.0,1.6)),
			roof_in_pool(p,ray,vec4(6.5,-88.0,2.8,3.2),vec2(3.0,1.6)));
	}
	float trees = smoothstep(0.119,0.29,ray.y + 0.16 * textureLod(field,ray.xz * 1.93,0.32).g);
	float reflected = mix(0.36*sky,sky,trees);
	return mix(mix(reflected,0.077,huts),wall,shadow);
}

// The shallow basin below the casement opens into the old wheel track.
// A second, narrower depression collects the stream where it lands.
float yard_depth(vec2 p, vec3 clods, vec3 grit, vec3 pools, vec3 wash) {
	vec2 hollow = (p - vec2(-3.02,-95.51))*vec2(0.68,0.41);
	vec2 drain = (p - vec2(-5.32,-97.62))*vec2(1.97,1.14);
	float lip = 0.31*(pools.g-0.5)+0.21*(clods.b-0.5)+0.14*(grit.g-0.5);
	float basin = 1.0-smoothstep(0.32,1.13,length(hollow)+lip);
	vec2 depot = (p - vec2(16.70,-73.70))*vec2(0.98,1.25);
	basin = max(basin,1.0-smoothstep(0.35,1.08,length(depot)+lip));
	if (abs(p.x-15.0) < 2.12 && abs(p.y+75.82) < 1.18) { return 0.0; }
	float runoff = 1.0-smoothstep(0.26,1.18,length(drain)+lip);
	float dips = 0.45*wash.g+0.32*pools.b+0.16*clods.b+0.07*grit.b;
	float rain = shower.z;
	float low = 0.68 + 0.16*rain + 0.21*(dips-0.5) + 0.07*(grit.r-0.5);
	float street = smoothstep(38.0,48.0,-p.y)*(1.0-smoothstep(107.0,115.0,-p.y));
	return max(dips*0.81 + 0.105*rain, max(low*basin,(low+0.135*breach)*runoff))*street;
}

vec3 gutter_wave(vec2 p) {
	vec2 r = p - vec2(-5.39,-97.62);
	float d = length(r);
	float w = sin(d*87.0-shower.x*21.0)+0.38*sin(d*141.0-shower.x*28.0);
	w *= smoothstep(0.018,0.065,d) * (1.0-smoothstep(0.11,0.56,d));
	return vec3(r*w/max(d,0.01),w)*breach*shower.y;
}
