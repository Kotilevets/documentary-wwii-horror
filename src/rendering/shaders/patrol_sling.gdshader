shader_type spatial;
render_mode cull_disabled;
#include "res://src/rendering/shaders/chthonic_shape.gdshaderinc"
uniform vec3 chord;
instance uniform vec3 bow = vec3(0.0, -0.196, 0.0);
instance uniform bool feared = false;

void vertex() {
	float t = UV.y;
	float u = 4.0 * t * (1.0 - t);
	// A slack strap under its own weight. The end loops stay flat in
	// their metal keepers even when the centre twists into the stride.
	vec3 tangent = normalize(chord + bow * 4.0 * (1.0 - 2.0*t));
	vec3 width = normalize(cross(bow, chord));
	float twist = 0.64 * u;
	vec3 face = width * cos(twist) + cross(tangent, width) * sin(twist);
	vec3 across = normalize(mix(vec3(1.,0.,0.), face, u));
	VERTEX += u * bow + (across - vec3(1.,0.,0.)) * (UV.x - 0.5) * 0.03;
	NORMAL = normalize(cross(tangent, across));
	VERTEX = feared ? creature_vertex(VERTEX, MODEL_MATRIX, TIME) :
			dix_distort(VERTEX, MODEL_MATRIX, distortion_strength(), TIME);
}

void fragment() {
	float rim = abs(UV.x - 0.5);
	float loop = 1.0 - smoothstep(0.051, 0.055, min(UV.y, 1.0 - UV.y));
	float detail = 1.0 - smoothstep(0.002, 0.009, fwidth(UV.y));
	float stitches = (1.0 - smoothstep(0.014, 0.034, abs(rim - 0.373))) *
			smoothstep(-0.62, -0.23, sin(UV.y * 536.0));
	float edge = smoothstep(0.425, 0.49, rim);
	float buckle = 1.0 - smoothstep(0.012, 0.018, abs(UV.y - 0.15));
	buckle *= max(smoothstep(0.345, 0.429, rim), smoothstep(0.006, 0.01, abs(UV.y-0.15)));
	float leather = 0.085 + edge * 0.06 + detail * stitches * 0.081 - loop * 0.034;
	ALBEDO = vec3(mix(leather, 0.32, buckle));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = mix(0.62 - edge * 0.17, 0.29, buckle);
	METALLIC = 0.76 * buckle;
}
