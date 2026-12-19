// Integrate only the part of a low mist bank in front of the depth
// sample. Camera motion never moves the pockets themselves. Their inner
// eddies follow the same breeze as the treetops. Values in metres.
instance uniform vec4 hollow_air = vec4(0.0); // drift XZ, density, detail

float mist_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(hash12(cell), hash12(cell + vec2(1.0, 0.0)), f.x),
			mix(hash12(cell + vec2(0.0, 1.0)), hash12(cell + vec2(1.0)), f.x), f.y);
}

float hollow_layer(vec3 eye, vec3 ray, float reach, vec3 centre, vec3 radii) {
	vec3 v = ray / radii;
	vec3 p = (eye - centre) / radii;
	float inv = 1.0 / max(dot(v, v), 0.00001);
	float mid = -dot(p, v) * inv;
	vec3 closest = p + mid * v;
	float falloff = 1.0 - dot(closest, closest);
	if (falloff <= 0.0) {
		return 0.0;
	}
	float radius = sqrt(falloff * inv);
	float near_t = max(0.75, mid - radius);
	float far_t = min(reach, mid + radius);
	if (far_t <= near_t) {
		return 0.0;
	}
	vec3 sample_p = eye + ray * (0.5 * (near_t + far_t));
	vec2 air = sample_p.xz - hollow_air.xy;
	vec2 sheet = air * vec2(0.34, 0.61) + sample_p.y * vec2(-0.74, 1.3);
	float curl = mist_noise(sheet);
	if (hollow_air.w > 0.5) {
		curl = 0.67 * curl + 0.33 * mist_noise(2.81 * sheet + 1.7 * curl);
	}
	float fringe = smoothstep(0.0, 0.72, falloff + 0.56 * (curl - 0.5));
	return (far_t - near_t) * falloff * fringe * (0.21 + curl);
}

float in_hollows(float grey, vec3 eye, vec3 surface) {
	vec3 v = surface - eye;
	float reach = length(v);
	vec3 ray = v / max(0.001, reach);
	if (reach < 0.75 || min(eye.y, surface.y) > 1.4) {
		return grey;
	}
	float column = hollow_layer(eye, ray, reach, vec3(-6.3, 0.17, -23.8), vec3(14.5, 0.97, 6.1));
	column += hollow_layer(eye, ray, reach, vec3(10.8, 0.08, -16.8), vec3(10.8, 0.58, 4.9));
	column += hollow_layer(eye, ray, reach, vec3(-13.8, 0.13, -10.6), vec3(7.1, 0.48, 2.2));
	float veil = min(0.54, 1.0 - exp(-column * hollow_air.z));
	return mix(grey, 0.64, veil);
}
