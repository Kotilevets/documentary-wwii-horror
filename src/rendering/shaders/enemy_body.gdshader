// Enemy body, helmet, greatcoat: dark matte cloth with distortion.
shader_type spatial;

#include "res://src/rendering/shaders/enemy_distort.gdshaderinc"

uniform vec3 albedo : source_color = vec3(0.16, 0.16, 0.15);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;

// The same surface is used on the patrol, the interview and the peripheral
// silhouette. Only parts fitted by FigureMesh receive a nonzero fabric tag.
instance uniform float fabric = 0.0;
instance uniform vec4 joint = vec4(0.0);
instance uniform vec2 ankles = vec2(0.0);
varying vec3 rest_position;
varying vec3 rest_normal;

vec2 pitch(vec2 yz, float a) {
	float s = sin(a);
	float c = cos(a);
	return mat2(vec2(c,s),vec2(-s,c)) * yz;
}

void vertex() {
	rest_position = VERTEX;
	rest_normal = NORMAL;
	if (fabric == 3.0) {
		// 125 mm ankle, 500 mm knee. Foot and thigh follow different
		// rotations, but each hinge has exactly one transformed centre.
		vec2 ankle = vec2(-0.125, 0.0);
		vec2 knee = vec2(0.25, 0.0);
		float boot = 1.0 - smoothstep(-0.15, -0.077, VERTEX.y);
		float thigh = smoothstep(0.16, 0.32, VERTEX.y);
		vec2 lower = pitch(VERTEX.yz - ankle, mix(joint.x, joint.y, boot));
		vec2 upper = pitch(knee - ankle, joint.x) + pitch(VERTEX.yz - knee, joint.z);
		VERTEX.yz = ankle + mix(lower, upper, thigh);
		NORMAL.yz = pitch(NORMAL.yz, mix(mix(joint.x, joint.y, boot), joint.z, thigh));
	} else if (fabric == 4.0) {
		vec2 pivot = vec2(0.012, 0.023);
		float hinge = joint.x * (1.0 - smoothstep(-0.054, 0.071, VERTEX.y));
		VERTEX.yz = pivot + pitch(VERTEX.yz - pivot, hinge);
		NORMAL.yz = pitch(NORMAL.yz, hinge);
	} else if (fabric == 2.0) {
		// In the visual's vertical plane, drape the front over the nearer
		// knee. The rear clears the trailing calf even as its heel rises.
		float level = VERTEX.y + 0.975;
		vec2 w = 1.0 - smoothstep(joint.zw + 0.047, vec2(0.907), vec2(level));
		vec2 knee = joint.xy * w;
		float side = smoothstep(-0.19, 0.19, VERTEX.x);
		float near_z = min(min(knee.x, knee.y), 0.0);
		float far_z = max(max(knee.x, knee.y), 0.0);
		float spread = far_z - near_z;
		float edge = 1.0 - smoothstep(0.49, 0.83, level);
		float front = near_z + 0.14 * (mix(knee.x, knee.y, side) - near_z);
		float back = max(far_z, max(ankles.x, ankles.y) * edge);
		float depth = smoothstep(-0.091, 0.124, VERTEX.z);
		// The free edge hangs from a raised knee towards the calf.
		float highest = max(joint.z, joint.w);
		float tuck = 0.28 * smoothstep(0.54, 0.68, highest) * (1.0-smoothstep(0.45,0.65,level));
		VERTEX.z += mix((front - 0.18 * spread) * (1.0-tuck), back, depth);
		VERTEX.x *= 1.0 + 0.34 * spread;
		VERTEX.y += edge * (0.18 * abs(front) * (1.0-depth) + 0.04 * back);
		NORMAL.yz = pitch(NORMAL.yz, (1.0-depth) * near_z * 1.16);
	}
	VERTEX = dix_distort(VERTEX, MODEL_MATRIX, distortion_strength(), TIME);
}

float grain(vec3 p) {
	p = fract(p * vec3(0.1031, 0.103, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 base = albedo * (1.0 + COLOR.r - COLOR.g);
	float finish = roughness_value;
	vec3 p = rest_position;
	float span = max(length(dFdx(p)), length(dFdy(p)));
	float detail = 1.0 - smoothstep(0.0014, 0.005, span);
	float fleck = grain(floor(516.0 * p)) - 0.5;
	float nap = grain(floor(197.0 * p)) - 0.5;
	if (fabric == 1.0) {
		// Eye UVs are in metres from the iris centre in rest space.
		if (COLOR.b > 0.665) {
			float pupil = length(UV);
			float iris = 1.0 - smoothstep(0.0058, 0.0068, pupil);
			float spot = 1.0 - smoothstep(0.00036, 0.00135, distance(UV,vec2(-0.0022,0.0024)));
			float value = mix(0.56, 0.145, iris);
			value *= mix(0.055, 1.0, smoothstep(0.0028, 0.0035, pupil));
			base = albedo * (value + 1.12 * spot * detail);
			finish = 0.23;
		} else {
			float beard = smoothstep(0.008, 0.056, -p.y) * smoothstep(0.018, 0.072, -p.z);
			base *= 1.0 + detail * (0.11 * nap + (0.11 + 0.43 * beard) * fleck);
			finish = 0.69 + beard * 0.12;
		}
	} else if (fabric > 1.5) {
		bool metal = COLOR.b > 0.88;
		bool leather = (fabric == 4.0 && p.y < -0.240) || (fabric == 3.0 && p.y < 0.11) || (fabric == 2.0 && p.y >= 0.043 && p.y <= 0.091);
		if (metal || fabric == 6.0) {
			base *= 1.0 + 0.22 * nap * detail;
			finish = metal ? 0.35 : 0.51;
		} else if (leather) {
			float crease = sin(p.y * 263.0 + sin(48.0*p.x) + 1.3*sin(p.z*52.0));
			base *= (1.28 + 0.13 * crease + 0.35 * nap * detail);
			finish = 0.49 + 0.1 * crease;
		} else if (fabric != 7.0 || COLOR.g > 0.78) {
			// Woven twill in local space, with the fine grain filtered out
			// before a thread becomes smaller than its pixel footprint.
			float u = p.x + 0.79 * p.z;
			float line = u + p.y * 0.67;
			float weave = sin(2370.0 * line) * (1.0 - smoothstep(0.0003, 0.0017, span));
			float fold = 0.062 * sin(89.0 * u + 2.65 * sin(8.5*p.y));
			fold += 0.068 * sin(76.0*p.y + 2.5 * sin(u*30.0)) * (1.0 - abs(rest_normal.y));
			float gain = 1.27 + 0.073*weave + detail*(0.30 * nap + 0.39 * fleck);
			base *= gain + fold;
			finish = 0.92;
		}
	}
	ALBEDO = base;
	ROUGHNESS = finish;
}
